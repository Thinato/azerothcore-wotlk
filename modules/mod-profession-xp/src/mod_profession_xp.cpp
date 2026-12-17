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
 * Crafting & gathering XP.
 *
 * Every craft / gather that runs the core's skill-up roll awards character XP:
 *
 *   xp = Fraction * XPForLevel(Leff) * LevelsPerSkillPoint(refSkill) * ColorMult
 *
 *   refSkill  = the recipe's / node's yellow threshold (TrivialSkillLineRankLow, RedLevel + 25)
 *   Leff      = min(SkillToLevel(refSkill), playerLevel), clamped to [1, MaxPlayerLevel - 1]
 *   ColorMult = orange / yellow / green / gray multiplier, same thresholds the core uses for the roll
 *
 * With ColorMult equal to the core's skill-up chance per color, the expected XP per *skill point* is
 * the same whatever color the player crafts, so leveling one profession in its level band yields
 * about `Fraction` of the XP of the levels that skill range spans. When the skill is at its current
 * maximum (rank cap or absolute cap) no skill-up is possible and ColorMult is capped by
 * CappedSkillMultiplier (default 0), which removes every repeatable XP source.
 *
 * Kill XP is scaled by Kill.Multiplier in OnPlayerGiveXP (XPSOURCE_KILL only; quests untouched).
 *
 * Each skill point pays at most once per character: a per-skill high-water mark (highest value ever
 * reached) is kept in the Player settings store (source "mod-profession-xp", index = skill line id),
 * which is loaded with the character and saved in the same transaction as its skills. XP is paid only
 * while the current value is >= the mark, so unlearning and relearning a profession pays nothing until
 * the skill is back above its old peak. Needs worldserver EnablePlayerSettings = 1; without it the mark
 * cannot persist, so profession XP is disabled (fail closed) and an error is logged at startup.
 */

#include "Config.h"
#include "DBCStores.h"
#include "Log.h"
#include "ObjectMgr.h"
#include "Player.h"
#include "PlayerScript.h"
#include "StringConvert.h"
#include "Tokenize.h"
#include "World.h"
#include "WorldScript.h"
#include <algorithm>
#include <cmath>
#include <string>
#include <utility>
#include <vector>

namespace
{
    constexpr char const* DEFAULT_SKILL_TO_LEVEL = "1:1,300:60,375:70,450:80";
    constexpr char const* DEFAULT_GATHERING_SKILLS = "182,186,393";
    constexpr char const* HIGH_WATER_SETTING_SOURCE = "mod-profession-xp";

    // Gathering colors are built from the node's required skill (core: Player::UpdateGatherSkill).
    constexpr uint32 GATHER_YELLOW_OFFSET = 25;
    constexpr uint32 GATHER_GREEN_OFFSET = 50;
    constexpr uint32 GATHER_GRAY_OFFSET = 100;

    struct SkillLevelPoint
    {
        float Skill;
        float Level;
    };

    struct ProfessionXPConfig
    {
        bool Enable = true;

        bool CraftingEnable = true;
        float CraftingFraction = 0.15f;
        float SecondaryRatio = 0.35f;

        bool GatheringEnable = true;
        float GatheringRatio = 0.5f;
        std::vector<uint32> GatheringSkills;

        bool FishingEnable = false;
        float FishingRatio = 0.25f;

        float ColorOrange = 1.0f;
        float ColorYellow = 0.75f;
        float ColorGreen = 0.25f;
        float ColorGray = 0.0f;
        float CappedSkillMultiplier = 0.0f;

        bool KillEnable = true;
        float KillMultiplier = 0.5f;

        float MaxLevelCopperPerXP = 0.0f;

        // Mirrors of worldserver SkillChance.MiningSteps / SkinningSteps (0 = off).
        uint32 MiningSteps = 0;
        uint32 SkinningSteps = 0;

        // False when EnablePlayerSettings = 0: high-water marks cannot persist, so no profession XP.
        bool HighWaterPersistent = false;

        std::vector<SkillLevelPoint> SkillToLevel;
    };

    ProfessionXPConfig sConf;

    std::vector<SkillLevelPoint> ParseSkillToLevel(std::string const& value)
    {
        std::vector<SkillLevelPoint> points;

        for (std::string_view entry : Acore::Tokenize(value, ',', false))
        {
            std::vector<std::string_view> pair = Acore::Tokenize(entry, ':', false);
            Optional<uint32> skill = pair.size() == 2 ? Acore::StringTo<uint32>(pair[0]) : std::nullopt;
            Optional<uint32> level = pair.size() == 2 ? Acore::StringTo<uint32>(pair[1]) : std::nullopt;

            if (!skill || !level || !*level)
                return {};

            // Skill must be strictly increasing, level non-decreasing.
            if (!points.empty() && (float(*skill) <= points.back().Skill || float(*level) < points.back().Level))
                return {};

            points.push_back({ float(*skill), float(*level) });
        }

        if (points.size() < 2)
            return {};

        return points;
    }

    std::vector<uint32> ParseSkillList(std::string value, char const* option)
    {
        std::vector<uint32> skills;
        std::erase(value, ' ');

        for (std::string_view entry : Acore::Tokenize(value, ',', false))
        {
            if (Optional<uint32> skill = Acore::StringTo<uint32>(entry))
                skills.push_back(*skill);
            else
                LOG_ERROR("module.profession_xp", "{}: invalid skill id '{}', ignored.", option, entry);
        }

        return skills;
    }

    // Returns { equivalent character level, character levels per skill point } for a skill value.
    std::pair<float, float> SkillToLevel(uint32 skillValue)
    {
        std::vector<SkillLevelPoint> const& points = sConf.SkillToLevel;
        float const skill = float(skillValue);

        for (std::size_t i = 1; i < points.size(); ++i)
        {
            SkillLevelPoint const& lo = points[i - 1];
            SkillLevelPoint const& hi = points[i];
            float const slope = (hi.Level - lo.Level) / (hi.Skill - lo.Skill);

            if (skill <= lo.Skill)
                return { lo.Level, slope };

            if (skill <= hi.Skill)
                return { lo.Level + (skill - lo.Skill) * slope, slope };
        }

        // Past the last breakpoint: level clamps, XP per point keeps the last segment's rate.
        SkillLevelPoint const& lo = points[points.size() - 2];
        SkillLevelPoint const& hi = points.back();
        return { hi.Level, (hi.Level - lo.Level) / (hi.Skill - lo.Skill) };
    }

    // Mirrors Player::SkillGainChance's thresholds so XP color always matches the skill-up roll.
    float ColorMultiplier(uint32 current, uint32 gray, uint32 green, uint32 yellow, uint32 maxSkill)
    {
        float mult = sConf.ColorOrange;

        if (current >= gray)
            mult = sConf.ColorGray;
        else if (current >= green)
            mult = sConf.ColorGreen;
        else if (current >= yellow)
            mult = sConf.ColorYellow;

        // No skill-up is possible at the current cap, so no color may pay more than the capped rate.
        if (maxSkill && current >= maxSkill)
            mult = std::min(mult, sConf.CappedSkillMultiplier);

        return mult;
    }

    uint32 ComputeXP(Player const* player, uint32 refSkill, float fraction, float colorMult)
    {
        if (fraction <= 0.0f || colorMult <= 0.0f)
            return 0;

        auto [refLevel, levelsPerPoint] = SkillToLevel(refSkill);

        uint32 const maxLevel = sWorld->getIntConfig(CONFIG_MAX_PLAYER_LEVEL);
        uint32 effLevel = std::min<uint32>(uint32(refLevel), player->GetLevel());
        effLevel = std::clamp<uint32>(effLevel, 1, std::max<uint32>(1, maxLevel - 1));

        float const xp = fraction * float(sObjectMgr->GetXPForLevel(uint8(effLevel))) * levelsPerPoint * colorMult;
        return uint32(std::lround(xp));
    }

    void Award(Player* player, uint32 xp, char const* source, uint32 skillId, uint32 refSkill)
    {
        if (!xp)
            return;

        LOG_DEBUG("module.profession_xp", "Player {} gets {} {} XP (skill {}, ref skill {})",
            player->GetGUID().ToString(), xp, source, skillId, refSkill);

        if (player->GetLevel() >= sWorld->getIntConfig(CONFIG_MAX_PLAYER_LEVEL))
        {
            if (sConf.MaxLevelCopperPerXP > 0.0f)
                if (int32 copper = int32(std::lround(float(xp) * sConf.MaxLevelCopperPerXP)))
                    player->ModifyMoney(copper);

            return;
        }

        player->GiveXP(xp, nullptr);
    }

    bool IsCraftingSkillLine(uint32 skillLine)
    {
        SkillLineEntry const* entry = sSkillLineStore.LookupEntry(skillLine);
        return entry &&
            (entry->categoryId == SKILL_CATEGORY_PROFESSION || entry->categoryId == SKILL_CATEGORY_SECONDARY);
    }

    bool IsSecondarySkillLine(uint32 skillLine)
    {
        SkillLineEntry const* entry = sSkillLineStore.LookupEntry(skillLine);
        return entry && entry->categoryId == SKILL_CATEGORY_SECONDARY;
    }

    bool IsGatheringSkill(uint32 skillId)
    {
        return std::find(sConf.GatheringSkills.begin(), sConf.GatheringSkills.end(), skillId) !=
            sConf.GatheringSkills.end();
    }

    // Skills whose points can pay XP, and therefore carry a high-water mark.
    bool IsTrackedSkill(uint32 skillId)
    {
        return IsCraftingSkillLine(skillId) || IsGatheringSkill(skillId);
    }

    void RaiseHighWater(Player* player, uint32 skillId, uint32 value)
    {
        if (value > player->GetPlayerSetting(HIGH_WATER_SETTING_SOURCE, skillId).value)
            player->UpdatePlayerSetting(HIGH_WATER_SETTING_SOURCE, skillId, value);
    }

    // True if `current` has not been paid before (>= the highest value ever reached); raises the mark.
    bool CheckHighWater(Player* player, uint32 skillId, uint32 current)
    {
        bool const pays = current >= player->GetPlayerSetting(HIGH_WATER_SETTING_SOURCE, skillId).value;
        RaiseHighWater(player, skillId, current);
        return pays;
    }

    void LoadConfig()
    {
        sConf.Enable = sConfigMgr->GetOption<bool>("ProfessionXP.Enable", true);

        sConf.CraftingEnable = sConfigMgr->GetOption<bool>("ProfessionXP.Crafting.Enable", true);
        sConf.CraftingFraction = sConfigMgr->GetOption<float>("ProfessionXP.Crafting.Fraction", 0.15f);
        sConf.SecondaryRatio = std::max(0.0f, sConfigMgr->GetOption<float>("ProfessionXP.Secondary.Ratio", 0.35f));

        sConf.GatheringEnable = sConfigMgr->GetOption<bool>("ProfessionXP.Gathering.Enable", true);
        sConf.GatheringRatio = sConfigMgr->GetOption<float>("ProfessionXP.Gathering.Ratio", 0.5f);
        sConf.GatheringSkills = ParseSkillList(
            sConfigMgr->GetOption<std::string>("ProfessionXP.Gathering.Skills", DEFAULT_GATHERING_SKILLS),
            "ProfessionXP.Gathering.Skills");

        sConf.FishingEnable = sConfigMgr->GetOption<bool>("ProfessionXP.Fishing.Enable", false);
        sConf.FishingRatio = sConfigMgr->GetOption<float>("ProfessionXP.Fishing.Ratio", 0.25f);

        sConf.ColorOrange = sConfigMgr->GetOption<float>("ProfessionXP.Color.Orange", 1.0f);
        sConf.ColorYellow = sConfigMgr->GetOption<float>("ProfessionXP.Color.Yellow", 0.75f);
        sConf.ColorGreen = sConfigMgr->GetOption<float>("ProfessionXP.Color.Green", 0.25f);
        sConf.ColorGray = sConfigMgr->GetOption<float>("ProfessionXP.Color.Gray", 0.0f);
        sConf.CappedSkillMultiplier = sConfigMgr->GetOption<float>("ProfessionXP.CappedSkillMultiplier", 0.0f);

        sConf.KillEnable = sConfigMgr->GetOption<bool>("ProfessionXP.Kill.Enable", true);
        sConf.KillMultiplier = std::max(0.0f, sConfigMgr->GetOption<float>("ProfessionXP.Kill.Multiplier", 0.5f));

        sConf.MaxLevelCopperPerXP = sConfigMgr->GetOption<float>("ProfessionXP.MaxLevel.CopperPerXP", 0.0f);

        sConf.MiningSteps = sWorld->getIntConfig(CONFIG_SKILL_CHANCE_MINING_STEPS);
        sConf.SkinningSteps = sWorld->getIntConfig(CONFIG_SKILL_CHANCE_SKINNING_STEPS);

        sConf.HighWaterPersistent = sWorld->getBoolConfig(CONFIG_PLAYER_SETTINGS_ENABLED);
        if (sConf.Enable && !sConf.HighWaterPersistent)
            LOG_ERROR("module.profession_xp", "EnablePlayerSettings is 0 in worldserver.conf: per-skill "
                "high-water marks cannot be saved, so crafting / gathering / fishing XP is DISABLED. "
                "Set EnablePlayerSettings = 1.");

        std::string const skillToLevel =
            sConfigMgr->GetOption<std::string>("ProfessionXP.SkillToLevel", DEFAULT_SKILL_TO_LEVEL);
        sConf.SkillToLevel = ParseSkillToLevel(skillToLevel);
        if (sConf.SkillToLevel.empty())
        {
            LOG_ERROR("module.profession_xp", "ProfessionXP.SkillToLevel \"{}\" is invalid, using \"{}\".",
                skillToLevel, DEFAULT_SKILL_TO_LEVEL);
            sConf.SkillToLevel = ParseSkillToLevel(DEFAULT_SKILL_TO_LEVEL);
        }
    }
}

class mod_profession_xp_world : public WorldScript
{
public:
    mod_profession_xp_world() : WorldScript("mod_profession_xp_world", { WORLDHOOK_ON_AFTER_CONFIG_LOAD }) { }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        LoadConfig();
    }
};

class mod_profession_xp_player : public PlayerScript
{
public:
    mod_profession_xp_player() :
        PlayerScript("mod_profession_xp_player",
        {
            PLAYERHOOK_ON_UPDATE_CRAFTING_SKILL,
            PLAYERHOOK_ON_UPDATE_GATHERING_SKILL,
            PLAYERHOOK_ON_UPDATE_FISHING_SKILL,
            PLAYERHOOK_ON_UPDATE_SKILL,
            PLAYERHOOK_ON_LOGIN,
            PLAYERHOOK_ON_GIVE_EXP
        })
    {
    }

    // Seeds the high-water marks of characters that leveled professions before the mark existed.
    void OnPlayerLogin(Player* player) override
    {
        if (!sConf.Enable || !sConf.HighWaterPersistent)
            return;

        for (uint32 skillId = 1; skillId < sSkillLineStore.GetNumRows(); ++skillId)
            if (player->HasSkill(skillId) && IsTrackedSkill(skillId))
                RaiseHighWater(player, skillId, player->GetPureSkillValue(skillId));
    }

    // Every skill-up (craft, gather, fishing) raises the mark to the new value right away, so the last
    // point earned before an unlearn is covered too.
    void OnPlayerUpdateSkill(Player* player, uint32 skillId, uint32 /*value*/, uint32 /*max*/, uint32 /*step*/,
        uint32 newValue) override
    {
        if (!sConf.Enable || !sConf.HighWaterPersistent || !IsTrackedSkill(skillId))
            return;

        RaiseHighWater(player, skillId, newValue);
    }

    // Fires once per successful craft (Player::UpdateCraftSkill), for every color including gray,
    // before the skill-up roll. Stack size / extra-item procs do not repeat it.
    void OnPlayerUpdateCraftingSkill(Player* player, SkillLineAbilityEntry const* skill, uint32 currentLevel,
        uint32& /*gain*/) override
    {
        if (!sConf.Enable || !sConf.HighWaterPersistent || !sConf.CraftingEnable || !skill || !currentLevel)
            return;

        // Abilities without trivial ranks (profession rank spells, Prospecting, Milling) have no color.
        uint32 const gray = skill->TrivialSkillLineRankHigh;
        uint32 const yellow = skill->TrivialSkillLineRankLow;
        if (!gray || !IsCraftingSkillLine(skill->SkillLine))
            return;

        if (!CheckHighWater(player, skill->SkillLine, currentLevel))
            return;

        // Cooking / First Aid cost no profession slot, so they pay a reduced share.
        float fraction = sConf.CraftingFraction;
        if (IsSecondarySkillLine(skill->SkillLine))
            fraction *= sConf.SecondaryRatio;

        float const mult = ColorMultiplier(currentLevel, gray, (gray + yellow) / 2, yellow,
            player->GetPureMaxSkillValue(skill->SkillLine));
        Award(player, ComputeXP(player, yellow, fraction, mult), "crafting", skill->SkillLine, yellow);
    }

    // Fires once per node (the core allows one skill-up per node until it respawns) and once per skin.
    // Also fires for Lockpicking, Prospecting and Milling, which GatheringSkills filters out.
    void OnPlayerUpdateGatheringSkill(Player* player, uint32 skillId, uint32 currentLevel, uint32 gray, uint32 green,
        uint32 yellow, uint32& /*gain*/) override
    {
        if (!sConf.Enable || !sConf.HighWaterPersistent || !sConf.GatheringEnable || !currentLevel)
            return;

        if (!IsGatheringSkill(skillId) || !CheckHighWater(player, skillId, currentLevel))
            return;

        float mult = ColorMultiplier(currentLevel, gray, green, yellow, player->GetPureMaxSkillValue(skillId));

        // Mirror the core's SkillChance.MiningSteps / SkinningSteps halving (chance >> current / steps) so
        // XP per skill point stays color- and skill-independent when those are enabled.
        uint32 const steps = skillId == SKILL_MINING ? sConf.MiningSteps :
            (skillId == SKILL_SKINNING ? sConf.SkinningSteps : 0);
        if (steps)
            mult = std::ldexp(mult, -int32(currentLevel / steps));

        float const fraction = sConf.CraftingFraction * sConf.GatheringRatio;
        Award(player, ComputeXP(player, yellow, fraction, mult), "gathering", skillId, yellow);
    }

    // Fires on every bobber click in time. XP only for a real catch (not junk), colored by the zone's
    // fishing skill with the same +25/+50/+100 bands as gathering.
    bool OnPlayerUpdateFishingSkill(Player* player, int32 /*skill*/, int32 zoneSkill, int32 chance, int32 roll) override
    {
        if (!sConf.Enable || !sConf.HighWaterPersistent || !sConf.FishingEnable || zoneSkill <= 0 || chance < roll)
            return true;

        uint32 const current = player->GetPureSkillValue(SKILL_FISHING);
        if (!current || !CheckHighWater(player, SKILL_FISHING, current))
            return true;

        uint32 const base = uint32(zoneSkill);
        uint32 const yellow = base + GATHER_YELLOW_OFFSET;
        float const mult = ColorMultiplier(current, base + GATHER_GRAY_OFFSET, base + GATHER_GREEN_OFFSET, yellow,
            player->GetPureMaxSkillValue(SKILL_FISHING));
        float const fraction = sConf.CraftingFraction * sConf.GatheringRatio * sConf.FishingRatio;
        Award(player, ComputeXP(player, yellow, fraction, mult), "fishing", SKILL_FISHING, yellow);

        return true; // never block the core's fishing skill-up
    }

    void OnPlayerGiveXP(Player* /*player*/, uint32& amount, Unit* /*victim*/, uint8 xpSource) override
    {
        if (!sConf.Enable || !sConf.KillEnable || xpSource != XPSOURCE_KILL)
            return;

        amount = uint32(std::lround(float(amount) * sConf.KillMultiplier));
    }
};

void AddSC_mod_profession_xp()
{
    new mod_profession_xp_world();
    new mod_profession_xp_player();
}
