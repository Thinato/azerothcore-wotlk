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
 * Milestone gates (design/features/milestone-gates.md).
 *
 * A profession skill cannot pass a gate (100, 200, ...) until that gate's quest is rewarded, and it
 * cannot pass the expansion cap of the character's level (<58 -> 350, 58-67 -> 700, >=68 -> 1000).
 *
 *   allowed = min(first gate whose quest is not rewarded, expansionCap(level))
 *   max     = OwnMax ? allowed : min(stock rank max, allowed), never below the current value
 *
 * Enforcement is the skill's max value itself (the PLAYER_SKILL_VALUE update field). The core's
 * skill-up code (Player::UpdateSkillPro) never raises a value past max, so crafting, gathering and
 * every other skill-up source stop at the gate, and the client shows the gated max. The max is
 * rewritten after every Player::SetSkill (trainer rank, new profession, GM .setskill) through
 * OnPlayerSetSkill, and recomputed on login, level change and gate-quest completion.
 *
 * Gate state is read from the quest log (GetQuestRewardStatus), so no extra table is needed.
 * Gate quest id = QuestBase + prof * 10 + (gate / 100 - 1); prof index per id-ranges.md.
 *
 * Coexists with mod-profession-xp: this module never touches the skill-up gain, it only lowers max.
 * mod-profession-xp already pays no XP at max, so a gated skill gives no repeatable XP.
 */

#include "Chat.h"
#include "Config.h"
#include "DBCStores.h"
#include "Log.h"
#include "ObjectMgr.h"
#include "Player.h"
#include "PlayerScript.h"
#include "QuestDef.h"
#include "SpellMgr.h"
#include "StringConvert.h"
#include "StringFormat.h"
#include "Tokenize.h"
#include "WorldScript.h"
#include <algorithm>
#include <array>
#include <limits>
#include <map>
#include <set>
#include <string>
#include <vector>

namespace
{
    constexpr char const* DEFAULT_GATES = "100,200";
    constexpr char const* DEFAULT_EXCLUDED = "356,185,129";
    constexpr char const* DEFAULT_EXPANSION_CAPS = "1:350,58:700,68:1000";
    constexpr char const* DEFAULT_GATE_TEXT =
        "Your {0} is gated at {1}. Complete '{2}' for a {0} trainer to advance further.";
    constexpr char const* DEFAULT_EXPANSION_TEXT = "Your {0} is capped at {1} until you reach level {2}.";
    constexpr char const* DEFAULT_UNLOCK_TEXT = "Your {0} can now advance to {1}.";

    constexpr uint32 NO_CAP = std::numeric_limits<uint16>::max();

    struct GatedSkill
    {
        uint32 SkillId;
        uint32 ProfIndex;           // design/id-ranges.md profession index
        char const* Name;
    };

    // Woodcutting (900) and Woodworking (901) are planned skill lines; they are inert until they exist.
    constexpr std::array<GatedSkill, 16> GATED_SKILLS =
    { {
        { 186, 0, "Mining" },
        { 182, 1, "Herbalism" },
        { 393, 2, "Skinning" },
        { 900, 3, "Woodcutting" },
        { 356, 4, "Fishing" },
        { 164, 5, "Blacksmithing" },
        { 165, 6, "Leatherworking" },
        { 197, 7, "Tailoring" },
        { 901, 8, "Woodworking" },
        { 202, 9, "Engineering" },
        { 755, 10, "Jewelcrafting" },
        { 333, 11, "Enchanting" },
        { 171, 12, "Alchemy" },
        { 773, 13, "Inscription" },
        { 185, 14, "Cooking" },
        { 129, 15, "First Aid" }
    } };

    struct MilestoneGatesConfig
    {
        bool Enable = true;
        bool OwnMax = false;
        uint32 QuestBase = 100000;
        std::vector<uint32> Gates;                      // sorted ascending
        std::vector<uint32> ExcludedSkills;             // no gates, still expansion-capped
        bool ExpansionEnable = true;
        std::map<uint8, uint32> ExpansionCaps;          // min level -> cap
        bool MessageEnable = true;
        std::string GateText = DEFAULT_GATE_TEXT;
        std::string ExpansionText = DEFAULT_EXPANSION_TEXT;
        std::string UnlockText = DEFAULT_UNLOCK_TEXT;
    };

    MilestoneGatesConfig sCfg;

    // Gate quest ids that are missing from the world DB (filled at startup and on config reload).
    // Their gates are skipped, so a missing quest never blocks a profession for good.
    std::set<uint32> sMissingGateQuests;

    // Skill whose max ApplyCap is rewriting (0 = none), so the re-entered OnPlayerSetSkill for that
    // skill does not act (or message) a second time. thread_local: maps may update on several threads.
    thread_local uint32 sCappingSkill = 0;

    // Result of the cap computation for one skill.
    struct SkillCap
    {
        uint32 Cap = NO_CAP;        // min(gate cap, expansion cap)
        uint32 Gate = 0;            // blocking gate (0 = none)
        uint32 GateQuest = 0;
        uint32 ExpansionCap = NO_CAP;
    };

    std::vector<uint32> ParseUIntList(std::string const& value, char const* option)
    {
        std::vector<uint32> list;

        for (std::string_view entry : Acore::Tokenize(value, ',', false))
        {
            std::string const token = Acore::String::Trim(std::string(entry));
            if (Optional<uint32> number = Acore::StringTo<uint32>(token))
                list.push_back(*number);
            else
                LOG_ERROR("module", "mod-milestone-gates: ignoring invalid entry '{}' in {}", token, option);
        }

        return list;
    }

    std::map<uint8, uint32> ParseExpansionCaps(std::string value)
    {
        std::map<uint8, uint32> result;
        std::erase(value, ' ');

        for (std::string_view entry : Acore::Tokenize(value, ',', false))
        {
            std::vector<std::string_view> pair = Acore::Tokenize(entry, ':', false);
            Optional<uint8> level = pair.size() == 2 ? Acore::StringTo<uint8>(pair[0]) : std::nullopt;
            Optional<uint32> cap = pair.size() == 2 ? Acore::StringTo<uint32>(pair[1]) : std::nullopt;
            if (!level || !cap || !*cap || *cap >= NO_CAP)
            {
                LOG_ERROR("module", "mod-milestone-gates: invalid MilestoneGates.ExpansionCap.Schedule entry '{}'",
                    entry);
                return { };
            }

            result[*level] = *cap;
        }

        return result;
    }

    void LoadConfig()
    {
        sCfg.Enable = sConfigMgr->GetOption<bool>("MilestoneGates.Enable", true);
        sCfg.OwnMax = sConfigMgr->GetOption<bool>("MilestoneGates.OwnMax", false);
        sCfg.QuestBase = sConfigMgr->GetOption<uint32>("MilestoneGates.QuestBase", 100000);

        std::string const gates = sConfigMgr->GetOption<std::string>("MilestoneGates.Gates", DEFAULT_GATES);
        sCfg.Gates.clear();
        for (uint32 gate : ParseUIntList(gates, "MilestoneGates.Gates"))
        {
            // Gate quest ids only exist for multiples of 100 in 100..900 (g = 0..8).
            if (gate < 100 || gate > 900 || gate % 100)
            {
                LOG_ERROR("module", "mod-milestone-gates: ignoring invalid gate {} in MilestoneGates.Gates", gate);
                continue;
            }

            sCfg.Gates.push_back(gate);
        }
        std::sort(sCfg.Gates.begin(), sCfg.Gates.end());
        sCfg.Gates.erase(std::unique(sCfg.Gates.begin(), sCfg.Gates.end()), sCfg.Gates.end());

        sCfg.ExcludedSkills = ParseUIntList(
            sConfigMgr->GetOption<std::string>("MilestoneGates.ExcludedSkills", DEFAULT_EXCLUDED),
            "MilestoneGates.ExcludedSkills");

        sCfg.ExpansionEnable = sConfigMgr->GetOption<bool>("MilestoneGates.ExpansionCap.Enable", true);
        sCfg.ExpansionCaps = ParseExpansionCaps(
            sConfigMgr->GetOption<std::string>("MilestoneGates.ExpansionCap.Schedule", DEFAULT_EXPANSION_CAPS));
        if (sCfg.ExpansionCaps.empty())
        {
            LOG_ERROR("module", "mod-milestone-gates: empty/invalid expansion cap schedule, falling back to '{}'",
                DEFAULT_EXPANSION_CAPS);
            sCfg.ExpansionCaps = ParseExpansionCaps(DEFAULT_EXPANSION_CAPS);
        }

        sCfg.MessageEnable = sConfigMgr->GetOption<bool>("MilestoneGates.Message.Enable", true);
        sCfg.GateText = sConfigMgr->GetOption<std::string>("MilestoneGates.Message.Gate", DEFAULT_GATE_TEXT);
        sCfg.ExpansionText = sConfigMgr->GetOption<std::string>("MilestoneGates.Message.Expansion",
            DEFAULT_EXPANSION_TEXT);
        sCfg.UnlockText = sConfigMgr->GetOption<std::string>("MilestoneGates.Message.Unlock", DEFAULT_UNLOCK_TEXT);
    }

    GatedSkill const* FindGatedSkill(uint32 skillId)
    {
        auto itr = std::find_if(GATED_SKILLS.begin(), GATED_SKILLS.end(), [skillId](GatedSkill const& skill)
        {
            return skill.SkillId == skillId;
        });

        return itr != GATED_SKILLS.end() ? &*itr : nullptr;
    }

    // Reverse of the gate quest id formula; nullptr when the quest is not a configured gate quest.
    GatedSkill const* FindSkillForGateQuest(uint32 questId)
    {
        if (questId < sCfg.QuestBase)
            return nullptr;

        uint32 const offset = questId - sCfg.QuestBase;
        uint32 const gate = (offset % 10 + 1) * 100;
        if (std::find(sCfg.Gates.begin(), sCfg.Gates.end(), gate) == sCfg.Gates.end())
            return nullptr;

        uint32 const profIndex = offset / 10;
        auto itr = std::find_if(GATED_SKILLS.begin(), GATED_SKILLS.end(), [profIndex](GatedSkill const& skill)
        {
            return skill.ProfIndex == profIndex;
        });

        return itr != GATED_SKILLS.end() ? &*itr : nullptr;
    }

    bool IsExcluded(uint32 skillId)
    {
        return std::find(sCfg.ExcludedSkills.begin(), sCfg.ExcludedSkills.end(), skillId) !=
            sCfg.ExcludedSkills.end();
    }

    uint32 GetGateQuest(GatedSkill const& skill, uint32 gate)
    {
        return sCfg.QuestBase + skill.ProfIndex * 10 + (gate / 100 - 1);
    }

    uint32 GetExpansionCap(uint8 level)
    {
        if (!sCfg.ExpansionEnable)
            return NO_CAP;

        // Below the lowest listed level the schedule does not apply.
        auto itr = sCfg.ExpansionCaps.upper_bound(level);
        if (itr == sCfg.ExpansionCaps.begin())
            return NO_CAP;

        return std::prev(itr)->second;
    }

    // Level at which the expansion cap next rises (0 = never).
    uint8 GetNextExpansionLevel(uint8 level)
    {
        auto itr = sCfg.ExpansionCaps.upper_bound(level);
        return itr != sCfg.ExpansionCaps.end() ? itr->first : 0;
    }

    SkillCap ComputeCap(Player const* player, GatedSkill const& skill)
    {
        SkillCap result;
        result.ExpansionCap = GetExpansionCap(player->GetLevel());
        result.Cap = result.ExpansionCap;

        if (IsExcluded(skill.SkillId))
            return result;

        for (uint32 gate : sCfg.Gates)
        {
            uint32 const questId = GetGateQuest(skill, gate);
            if (sMissingGateQuests.contains(questId) || player->GetQuestRewardStatus(questId))
                continue;

            if (gate < result.Cap)
            {
                result.Cap = gate;
                result.Gate = gate;
                result.GateQuest = questId;
            }

            break;
        }

        return result;
    }

    // Max granted by the profession rank spells the player knows (Apprentice 75 ... Grand Master 450).
    // Read from the spells, not the skill field, because the field holds the gated value.
    uint32 GetStockMax(Player const* player, uint32 skillId, uint32 fallback)
    {
        uint32 stockMax = 0;

        for (uint32 spellId : sSpellMgr->GetSkillRankSpells(skillId))
            if (player->HasSpell(spellId))
                if (SpellLearnSkillNode const* node = sSpellMgr->GetSpellLearnSkill(spellId))
                    stockMax = std::max<uint32>(stockMax, node->maxvalue);

        // No rank spell (e.g. GM .setskill): the caller decides.
        return stockMax ? stockMax : fallback;
    }

    // Logs and records gate quests missing from the world DB; their gates are skipped by ComputeCap.
    void ValidateGateQuests()
    {
        sMissingGateQuests.clear();

        for (GatedSkill const& skill : GATED_SKILLS)
        {
            // Planned skill lines (Woodcutting, Woodworking) are inert until they exist.
            if (IsExcluded(skill.SkillId) || !sSkillLineStore.LookupEntry(skill.SkillId))
                continue;

            for (uint32 gate : sCfg.Gates)
            {
                uint32 const questId = GetGateQuest(skill, gate);
                if (sObjectMgr->GetQuestTemplate(questId))
                    continue;

                LOG_ERROR("module", "mod-milestone-gates: gate quest {} ({} gate {}) does not exist; "
                    "the gate is skipped", questId, skill.Name, gate);
                sMissingGateQuests.insert(questId);
            }
        }
    }

    void SendGateMessage(Player* player, GatedSkill const& skill, SkillCap const& cap)
    {
        if (!sCfg.MessageEnable)
            return;

        ChatHandler handler(player->GetSession());

        if (cap.Gate && cap.Gate == cap.Cap)
        {
            Quest const* quest = sObjectMgr->GetQuestTemplate(cap.GateQuest);
            std::string const title = quest ? quest->GetTitle() : Acore::StringFormat("gate quest {}", cap.GateQuest);
            handler.SendSysMessage(Acore::StringFormat(sCfg.GateText, skill.Name, cap.Gate, title));
        }
        else if (cap.ExpansionCap == cap.Cap)
        {
            if (uint8 nextLevel = GetNextExpansionLevel(player->GetLevel()))
                handler.SendSysMessage(Acore::StringFormat(sCfg.ExpansionText, skill.Name, cap.Cap, nextLevel));
        }
    }

    // Rewrites the skill's max so it respects the gates; returns the cap that was applied.
    SkillCap ApplyCap(Player* player, GatedSkill const& skill)
    {
        SkillCap const cap = ComputeCap(player, skill);

        uint16 const value = player->GetPureSkillValue(skill.SkillId);
        uint16 const currentMax = player->GetPureMaxSkillValue(skill.SkillId);
        if (!value || !currentMax)
            return cap;

        // Excluded skills have no gates to own, so even with OwnMax they keep the stock rank max
        // (still clamped by the expansion cap below).
        bool const ownMax = sCfg.OwnMax && !IsExcluded(skill.SkillId) && cap.Cap != NO_CAP;
        // Without a rank spell (GM-set skill) the max follows the cap, so a turn-in still raises it.
        uint32 const base = ownMax ? cap.Cap :
            GetStockMax(player, skill.SkillId, cap.Cap != NO_CAP ? cap.Cap : currentMax);
        uint32 target = std::min(base, cap.Cap);

        // Never take away skill a character already has (grandfathered characters, GM-set values).
        target = std::max<uint32>(target, value);

        if (target != currentMax)
        {
            LOG_DEBUG("module", "mod-milestone-gates: player {} skill {} max {} -> {} (gate {}, expansion cap {})",
                player->GetGUID().ToString(), skill.SkillId, currentMax, target, cap.Gate, cap.ExpansionCap);

            sCappingSkill = skill.SkillId;
            player->SetSkill(uint16(skill.SkillId), player->GetSkillStep(uint16(skill.SkillId)), value, uint16(target));
            sCappingSkill = 0;
        }

        return cap;
    }

    bool IsAtCap(Player const* player, uint32 skillId)
    {
        uint16 const value = player->GetPureSkillValue(skillId);
        return value && value >= player->GetPureMaxSkillValue(skillId);
    }

    // Module disabled: give back the stock rank max that an earlier enabled run lowered. The core
    // (Player::_addSpell) only raises a max when a new rank's max is higher, and the next rank needs
    // more skill than a gated max allows, so without this a lowered max would stay forever.
    // Only raises, never lowers (GM-raised maxes are kept).
    void RestoreStockMax(Player* player)
    {
        for (GatedSkill const& skill : GATED_SKILLS)
        {
            if (!player->HasSkill(skill.SkillId))
                continue;

            uint16 const value = player->GetPureSkillValue(skill.SkillId);
            uint16 const currentMax = player->GetPureMaxSkillValue(skill.SkillId);
            uint32 const stockMax = GetStockMax(player, skill.SkillId, currentMax);
            if (!value || stockMax <= currentMax)
                continue;

            LOG_DEBUG("module", "mod-milestone-gates: disabled, restoring player {} skill {} max {} -> {}",
                player->GetGUID().ToString(), skill.SkillId, currentMax, stockMax);
            player->SetSkill(uint16(skill.SkillId), player->GetSkillStep(uint16(skill.SkillId)), value,
                uint16(stockMax));
        }
    }

    void ApplyAll(Player* player, bool remind)
    {
        for (GatedSkill const& skill : GATED_SKILLS)
        {
            if (!player->HasSkill(skill.SkillId))
                continue;

            SkillCap const cap = ApplyCap(player, skill);
            if (remind && IsAtCap(player, skill.SkillId) &&
                player->GetPureMaxSkillValue(skill.SkillId) == cap.Cap)
                SendGateMessage(player, skill, cap);
        }
    }
}

class mod_milestone_gates_world : public WorldScript
{
public:
    mod_milestone_gates_world() : WorldScript("mod_milestone_gates_world", {
        WORLDHOOK_ON_AFTER_CONFIG_LOAD,
        WORLDHOOK_ON_STARTUP
    }) { }

    // On a reload the quest templates are loaded already, so re-check the (possibly new) gate list.
    void OnAfterConfigLoad(bool reload) override
    {
        LoadConfig();
        if (reload)
            ValidateGateQuests();
    }

    void OnStartup() override
    {
        ValidateGateQuests();
    }
};

class mod_milestone_gates_player : public PlayerScript
{
public:
    mod_milestone_gates_player() : PlayerScript("mod_milestone_gates_player", {
        PLAYERHOOK_ON_LOGIN,
        PLAYERHOOK_ON_LEVEL_CHANGED,
        PLAYERHOOK_ON_SET_SKILL,
        PLAYERHOOK_ON_UPDATE_SKILL,
        PLAYERHOOK_ON_PLAYER_COMPLETE_QUEST
    }) { }

    // Skills, spells and rewarded quests are all loaded by now; reminds about skills sitting at a gate.
    void OnPlayerLogin(Player* player) override
    {
        if (!sCfg.Enable)
        {
            RestoreStockMax(player);
            return;
        }

        ApplyAll(player, true);
    }

    // Expansion cap follows level: reaching 58 / 68 lifts it with no other action.
    void OnPlayerLevelChanged(Player* player, uint8 /*oldLevel*/) override
    {
        if (!sCfg.Enable)
            return;

        ApplyAll(player, false);
    }

    // Fires at the end of Player::SetSkill: new profession, trainer rank (Journeyman ... Grand Master),
    // GM .setskill / .learn. The core has just written its own max; replace it with the gated one.
    void OnPlayerSetSkill(Player* player, uint32 skillId, uint32 /*value*/, uint32 /*max*/, uint32 /*step*/,
        uint32 newValue) override
    {
        // While loading, rewarded quests may not be known yet; OnPlayerLogin applies the caps.
        if (!sCfg.Enable || skillId == sCappingSkill || !newValue || player->GetSession()->PlayerLoading())
            return;

        GatedSkill const* skill = FindGatedSkill(skillId);
        if (!skill)
            return;

        SkillCap const cap = ApplyCap(player, *skill);

        // E.g. a new rank bought while gated: tell the player why the max did not move.
        if (IsAtCap(player, skillId) && player->GetPureMaxSkillValue(skillId) == cap.Cap)
            SendGateMessage(player, *skill, cap);
    }

    // Fires after a skill-up (Player::UpdateSkillPro). Message once, on the skill-up that reaches the gate.
    void OnPlayerUpdateSkill(Player* player, uint32 skillId, uint32 value, uint32 max, uint32 /*step*/,
        uint32 newValue) override
    {
        if (!sCfg.Enable || value >= max || newValue < max)
            return;

        GatedSkill const* skill = FindGatedSkill(skillId);
        if (!skill)
            return;

        SkillCap const cap = ComputeCap(player, *skill);
        if (max == cap.Cap)
            SendGateMessage(player, *skill, cap);
    }

    // RewardQuest marks the quest rewarded before this hook, so the new cap is already visible.
    void OnPlayerCompleteQuest(Player* player, Quest const* quest) override
    {
        if (!sCfg.Enable || !quest)
            return;

        GatedSkill const* skill = FindSkillForGateQuest(quest->GetQuestId());
        if (!skill || !player->HasSkill(skill->SkillId))
            return;

        ApplyCap(player, *skill);

        if (sCfg.MessageEnable)
            ChatHandler(player->GetSession()).SendSysMessage(Acore::StringFormat(sCfg.UnlockText, skill->Name,
                player->GetPureMaxSkillValue(skill->SkillId)));
    }
};

void AddSC_mod_milestone_gates()
{
    new mod_milestone_gates_world();
    new mod_milestone_gates_player();
}
