/*
 * This file is part of the AzerothCore Project. See AUTHORS file for Copyright information
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT
 * ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
 * FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for
 * more details.
 *
 * You should have received a copy of the GNU General Public License along
 * with this program. If not, see <http://www.gnu.org/licenses/>.
 */

/*
 * Profession-slot system.
 *
 * The core gates primary professions with a single per-player counter, the "free primary profession
 * points" (PLAYER_CHARACTER_POINTS2). The trainer refuses a rank-1 primary profession when it is 0,
 * and the client reads the same field for its trainer UI. Stock code seeds it from
 * MaxPrimaryTradeSkill and decrements/increments it on learn/unlearn.
 *
 * This module owns that counter: free = max(0, slotsForLevel - primaryProfessionsKnown). It is
 * recomputed after every point where the core touches it (login, level change, primary skill line
 * added/removed), so our value always lands last and MaxPrimaryTradeSkill cannot fight it.
 */

#include "Chat.h"
#include "Config.h"
#include "DBCStores.h"
#include "Log.h"
#include "Player.h"
#include "PlayerScript.h"
#include "SpellInfo.h"
#include "SpellMgr.h"
#include "StringConvert.h"
#include "StringFormat.h"
#include "Tokenize.h"
#include "WorldScript.h"
#include <algorithm>
#include <array>
#include <map>
#include <string>
#include <vector>

namespace
{
    constexpr char const* DEFAULT_SCHEDULE = "1:1,5:2,20:3,40:4,60:5,80:6";
    constexpr char const* DEFAULT_ANNOUNCE = "You can now learn another profession ({}/{}).";

    // Apprentice skill spells (SPELL_EFFECT_SKILL, rank 1) - the spell a trainer's "Apprentice X" teaches.
    enum StartingSpells : uint32
    {
        SPELL_HERB_GATHERING = 2366,    // skill 182 Herbalism
        SPELL_MINING         = 2575,    // skill 186 Mining
        SPELL_SKINNING       = 8613     // skill 393 Skinning
    };

    // Gathering tools handed out with the starting profession (starting zones have no tool vendor).
    enum StartingTools : uint32
    {
        ITEM_MINING_PICK    = 2901,
        ITEM_SKINNING_KNIFE = 7005
    };

    uint32 GetToolForStartingSpell(uint32 spellId)
    {
        switch (spellId)
        {
            case SPELL_MINING:   return ITEM_MINING_PICK;
            case SPELL_SKINNING: return ITEM_SKINNING_KNIFE;
            default:             return 0;  // Herbalism needs no tool
        }
    }

    struct ProfessionSlotsConfig
    {
        bool Enable = true;
        bool StartingProfessionEnable = true;
        bool StartingToolEnable = true;
        bool Announce = true;
        std::string AnnounceText = DEFAULT_ANNOUNCE;
        std::map<uint8, uint32> Schedule;               // min level -> total primary slots
        uint32 MaxSlots = 0;
        std::array<uint32, MAX_CLASSES> StartingSpell = { };
    };

    ProfessionSlotsConfig sCfg;

    std::map<uint8, uint32> ParseSchedule(std::string schedule)
    {
        std::map<uint8, uint32> result;
        std::erase(schedule, ' ');

        for (std::string_view entry : Acore::Tokenize(schedule, ',', false))
        {
            std::vector<std::string_view> pair = Acore::Tokenize(entry, ':', false);
            Optional<uint8> level = pair.size() == 2 ? Acore::StringTo<uint8>(pair[0]) : std::nullopt;
            Optional<uint32> slots = pair.size() == 2 ? Acore::StringTo<uint32>(pair[1]) : std::nullopt;
            if (!level || !slots)
            {
                LOG_ERROR("module", "mod-profession-slots: invalid ProfessionSlots.Schedule entry '{}'", entry);
                return { };
            }

            result[*level] = *slots;
        }

        return result;
    }

    void LoadConfig()
    {
        sCfg.Enable = sConfigMgr->GetOption<bool>("ProfessionSlots.Enable", true);
        sCfg.StartingProfessionEnable = sConfigMgr->GetOption<bool>("ProfessionSlots.StartingProfession.Enable", true);
        sCfg.StartingToolEnable = sConfigMgr->GetOption<bool>("ProfessionSlots.StartingTool.Enable", true);
        sCfg.Announce = sConfigMgr->GetOption<bool>("ProfessionSlots.Announce.Enable", true);
        sCfg.AnnounceText = sConfigMgr->GetOption<std::string>("ProfessionSlots.Announce.Text", DEFAULT_ANNOUNCE);

        sCfg.Schedule = ParseSchedule(sConfigMgr->GetOption<std::string>("ProfessionSlots.Schedule", DEFAULT_SCHEDULE));
        if (sCfg.Schedule.empty())
        {
            LOG_ERROR("module", "mod-profession-slots: empty/invalid schedule, falling back to '{}'", DEFAULT_SCHEDULE);
            sCfg.Schedule = ParseSchedule(DEFAULT_SCHEDULE);
        }

        sCfg.MaxSlots = 0;
        for (auto const& [level, slots] : sCfg.Schedule)
            sCfg.MaxSlots = std::max(sCfg.MaxSlots, slots);

        auto loadStartingSpell = [](Classes playerClass, char const* className, uint32 defaultSpell)
        {
            sCfg.StartingSpell[playerClass] = sConfigMgr->GetOption<uint32>(
                Acore::StringFormat("ProfessionSlots.StartingSpell.{}", className), defaultSpell);
        };

        sCfg.StartingSpell.fill(0);
        loadStartingSpell(CLASS_WARRIOR, "Warrior", SPELL_MINING);
        loadStartingSpell(CLASS_PALADIN, "Paladin", SPELL_MINING);
        loadStartingSpell(CLASS_HUNTER, "Hunter", SPELL_SKINNING);
        loadStartingSpell(CLASS_ROGUE, "Rogue", SPELL_SKINNING);
        loadStartingSpell(CLASS_PRIEST, "Priest", SPELL_HERB_GATHERING);
        loadStartingSpell(CLASS_DEATH_KNIGHT, "DeathKnight", 0);
        loadStartingSpell(CLASS_SHAMAN, "Shaman", SPELL_SKINNING);
        loadStartingSpell(CLASS_MAGE, "Mage", SPELL_HERB_GATHERING);
        loadStartingSpell(CLASS_WARLOCK, "Warlock", SPELL_HERB_GATHERING);
        // Woodcutting does not exist yet; Druids fall back to Herbalism (fits the nature theme).
        loadStartingSpell(CLASS_DRUID, "Druid", SPELL_HERB_GATHERING);
    }

    uint32 GetSlotsForLevel(uint8 level)
    {
        auto itr = sCfg.Schedule.upper_bound(level);
        if (itr == sCfg.Schedule.begin())
            return 0;

        return std::prev(itr)->second;
    }

    // Primary = SkillLine category SKILL_CATEGORY_PROFESSION (11). Built lazily: DBC stores are not
    // loaded yet when OnAfterConfigLoad first runs.
    std::vector<uint32> const& GetPrimaryProfessionSkills()
    {
        static std::vector<uint32> const skills = []()
        {
            std::vector<uint32> list;
            for (uint32 i = 0; i < sSkillLineStore.GetNumRows(); ++i)
                if (SkillLineEntry const* entry = sSkillLineStore.LookupEntry(i))
                    if (IsPrimaryProfessionSkill(entry->id))
                        list.push_back(entry->id);
            return list;
        }();

        return skills;
    }

    uint32 CountPrimaryProfessions(Player const* player)
    {
        auto const& skills = GetPrimaryProfessionSkills();
        return uint32(std::count_if(skills.begin(), skills.end(), [player](uint32 skill)
        {
            return player->HasSkill(skill);
        }));
    }

    void UpdateFreeProfessionSlots(Player* player)
    {
        uint32 const slots = GetSlotsForLevel(player->GetLevel());
        uint32 const known = CountPrimaryProfessions(player);
        uint32 const freeSlots = slots > known ? slots - known : 0;

        if (player->GetFreePrimaryProfessionPoints() != freeSlots)
            player->SetFreePrimaryProfessions(uint16(freeSlots));
    }
}

class mod_profession_slots_world : public WorldScript
{
public:
    mod_profession_slots_world() : WorldScript("mod_profession_slots_world", {WORLDHOOK_ON_AFTER_CONFIG_LOAD}) { }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        LoadConfig();
    }
};

class mod_profession_slots_player : public PlayerScript
{
public:
    mod_profession_slots_player() : PlayerScript("mod_profession_slots_player", {
        PLAYERHOOK_ON_LOGIN,
        PLAYERHOOK_ON_FIRST_LOGIN,
        PLAYERHOOK_ON_LEVEL_CHANGED,
        PLAYERHOOK_ON_SET_SKILL
    }) { }

    // Runs before OnPlayerFirstLogin; overrides the core's MaxPrimaryTradeSkill-based value set at load.
    void OnPlayerLogin(Player* player) override
    {
        if (!sCfg.Enable)
            return;

        UpdateFreeProfessionSlots(player);
    }

    void OnPlayerFirstLogin(Player* player) override
    {
        if (!sCfg.Enable || !sCfg.StartingProfessionEnable)
            return;

        uint8 const playerClass = player->getClass();
        uint32 const spellId = playerClass < MAX_CLASSES ? sCfg.StartingSpell[playerClass] : 0;
        if (!spellId || CountPrimaryProfessions(player))
            return;

        SpellInfo const* spellInfo = sSpellMgr->GetSpellInfo(spellId);
        if (!spellInfo || !spellInfo->IsPrimaryProfessionFirstRank())
        {
            LOG_ERROR("module", "mod-profession-slots: starting spell {} for class {} is not a rank-1 primary "
                "profession spell, skipping", spellId, playerClass);
            return;
        }

        // Same end state as a trainer's "Apprentice X": learns the skill spell, which adds the skill
        // line at 1/75 and its ability spells (e.g. Find Minerals). The resulting SetSkill re-runs
        // UpdateFreeProfessionSlots via OnPlayerSetSkill.
        player->learnSpell(spellId);

        if (sCfg.StartingToolEnable)
            if (uint32 const toolId = GetToolForStartingSpell(spellId))
                if (!player->HasItemCount(toolId, 1, true))
                    player->AddItem(toolId, 1);
    }

    void OnPlayerLevelChanged(Player* player, uint8 oldLevel) override
    {
        if (!sCfg.Enable)
            return;

        UpdateFreeProfessionSlots(player);

        uint32 const oldSlots = GetSlotsForLevel(oldLevel);
        uint32 const newSlots = GetSlotsForLevel(player->GetLevel());
        if (sCfg.Announce && newSlots > oldSlots)
            ChatHandler(player->GetSession()).SendSysMessage(
                Acore::StringFormat(sCfg.AnnounceText, newSlots, sCfg.MaxSlots));
    }

    // Fires at the end of Player::SetSkill, i.e. after the core's own free-point bookkeeping in
    // addSpell/removeSpell. Only react when a primary skill line is added (value 0) or removed
    // (newValue 0); covers trainers, the unlearn button, and GM .learn/.unlearn/.setskill.
    void OnPlayerSetSkill(Player* player, uint32 skillId, uint32 value, uint32 /*max*/, uint32 /*step*/,
        uint32 newValue) override
    {
        if (!sCfg.Enable)
            return;

        if ((value && newValue) || !IsPrimaryProfessionSkill(skillId))
            return;

        UpdateFreeProfessionSlots(player);
    }
};

void AddSC_mod_profession_slots()
{
    new mod_profession_slots_world();
    new mod_profession_slots_player();
}
