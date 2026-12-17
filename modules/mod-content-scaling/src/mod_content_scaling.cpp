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
 * Fixed content scaling for a small-population server. NO dynamic scaling: every number is a
 * constant from the config, chosen per content category (5-man normal/heroic, 10/20/25/40-man raid)
 * or per map override. Player count and player level never enter any formula.
 *
 * 1. Health: applied in OnCreatureSelectLevel, i.e. at the end of Creature::SelectLevel(), which the
 *    core runs on spawn (UpdateEntry) and on every respawn. The base health stat modifier is scaled
 *    too, so later UpdateMaxHealth() recalculations, evade (SetFullHealth) and respawn keep the scaled
 *    value. SelectLevel always restarts from the template, so the factor never compounds.
 *    NPC-summoned guardians are re-scaled once in OnCreatureAddWorld (Guardian::InitStats resets health).
 * 2. Damage: UnitScript damage hooks (melee, direct spell, periodic). A creature's spell damage comes
 *    from fixed spell base points, not from its base weapon damage, so a hook is the only single place
 *    that scales both melee and spells consistently.
 *       - scaled NPC -> player side (players, pets, charmed units): melee / spell multiplier
 *       - scaled NPC -> scaled NPC (escorts, Medivh, NPC heals): health multiplier, which keeps
 *         NPC-vs-NPC fights at stock proportions
 * 3. Raid size cap: OnPlayerCanEnterMap refuses raid entry for groups larger than the cap.
 * 4. Global timed reset: every N hours (wall clock aligned) all instance saves are reset with the
 *    core's own calls (InstanceMap::Reset(INSTANCE_RESET_GLOBAL) + InstanceSaveMgr::UnbindAllFor),
 *    the same pair Player::ResetInstances uses. An instance with players inside skips the tick and
 *    resets once empty, at most GraceMinutes later. Manual reset (CMSG_RESET_INSTANCES) is refused,
 *    and the first kill in an instance binds everyone inside permanently, so neither a difficulty
 *    change nor group join/leave can give a fresh copy before the timer.
 */

#include "AllCreatureScript.h"
#include "Chat.h"
#include "Config.h"
#include "Creature.h"
#include "DBCStores.h"
#include "DataMap.h"
#include "DatabaseEnv.h"
#include "GameTime.h"
#include "Group.h"
#include "InstanceSaveMgr.h"
#include "Log.h"
#include "Map.h"
#include "MapMgr.h"
#include "Opcodes.h"
#include "Player.h"
#include "PlayerScript.h"
#include "ServerScript.h"
#include "SpellInfo.h"
#include "StringConvert.h"
#include "StringFormat.h"
#include "TemporarySummon.h"
#include "Tokenize.h"
#include "UnitScript.h"
#include "WorldPacket.h"
#include "WorldScript.h"
#include "WorldSession.h"
#include "WorldSessionMgr.h"
#include "WorldState.h"
#include <algorithm>
#include <array>
#include <functional>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace
{
    enum ScaleCategory : uint8
    {
        CATEGORY_DUNGEON_NORMAL,
        CATEGORY_DUNGEON_HEROIC,
        CATEGORY_RAID10_NORMAL,
        CATEGORY_RAID10_HEROIC,
        CATEGORY_RAID20,
        CATEGORY_RAID25_NORMAL,
        CATEGORY_RAID25_HEROIC,
        CATEGORY_RAID40,
        MAX_SCALE_CATEGORY
    };

    struct Scale
    {
        float Health = 1.0f;
        float Melee = 1.0f;
        float Spell = 1.0f;
    };

    struct CategoryDefaults
    {
        char const* Key;
        Scale Default;
    };

    // Starting numbers; reasoning in design/features/content-scaling.md.
    constexpr std::array<CategoryDefaults, MAX_SCALE_CATEGORY> CATEGORY_DEFAULTS =
    {{
        { "Dungeon.Normal", { 0.35f, 0.50f, 0.50f } },
        { "Dungeon.Heroic", { 0.30f, 0.40f, 0.40f } },
        { "Raid10.Normal",  { 0.50f, 0.45f, 0.45f } },
        { "Raid10.Heroic",  { 0.45f, 0.40f, 0.40f } },
        { "Raid20",         { 0.30f, 0.40f, 0.40f } },
        { "Raid25.Normal",  { 0.20f, 0.30f, 0.30f } },
        { "Raid25.Heroic",  { 0.18f, 0.27f, 0.27f } },
        { "Raid40",         { 0.15f, 0.25f, 0.25f } }
    }};

    constexpr uint8 ANY_DIFFICULTY = 0xFF;
    constexpr uint32 UPDATE_INTERVAL_MS = 1000;
    constexpr float MAX_MULTIPLIER = 10.0f;
    constexpr time_t EVICT_RETRY_SECONDS = 30;
    constexpr char const* SCALED_HEALTH_KEY = "mod_content_scaling.health";

    struct ContentScalingConfig
    {
        bool Enable = true;
        std::array<Scale, MAX_SCALE_CATEGORY> Categories = { };
        std::unordered_map<uint32, Scale> MapOverrides;     // MakeOverrideKey(mapId, difficulty) -> scale
        std::unordered_set<uint32> ExcludedEntries;
        std::unordered_set<uint32> NeverScaleSpells;
        bool ScaleCreatureHealing = true;

        uint32 RaidSizeCap = 5;

        bool ResetEnable = true;
        uint32 ResetInterval = 4 * HOUR;
        uint32 ResetOffset = 0;
        std::vector<uint32> ResetWarnings;                  // seconds before reset, descending
        uint32 ResetGrace = HOUR;                           // seconds; 0 = occupied instances reset at the tick
        uint32 ResetGraceWarning = 10 * MINUTE;
        bool ResetAnnounce = true;
        bool DisableManualReset = true;
        bool BindOnFirstKill = true;
        uint32 ResetWorldStateId = 100001;
    };

    ContentScalingConfig sCfg;

    constexpr uint32 MakeOverrideKey(uint32 mapId, uint8 difficulty)
    {
        return (mapId << 8) | difficulty;
    }

    // Health must be > 0 and damage >= 0 (false otherwise); values above MAX_MULTIPLIER are clamped.
    bool ValidateScale(Scale& scale, std::string_view name)
    {
        if (!(scale.Health > 0.0f) || !(scale.Melee >= 0.0f) || !(scale.Spell >= 0.0f))
            return false;

        if (scale.Health > MAX_MULTIPLIER || scale.Melee > MAX_MULTIPLIER || scale.Spell > MAX_MULTIPLIER)
        {
            LOG_WARN("module", "mod-content-scaling: multipliers for {} above {} are clamped", name, MAX_MULTIPLIER);
            scale.Health = std::min(scale.Health, MAX_MULTIPLIER);
            scale.Melee = std::min(scale.Melee, MAX_MULTIPLIER);
            scale.Spell = std::min(scale.Spell, MAX_MULTIPLIER);
        }

        return true;
    }

    // "mapId:difficulty:health:melee:spell" entries, comma separated; difficulty "*" = all.
    void ParseMapOverrides(std::string overrides)
    {
        sCfg.MapOverrides.clear();
        std::erase(overrides, ' ');

        for (std::string_view entry : Acore::Tokenize(overrides, ',', false))
        {
            std::vector<std::string_view> fields = Acore::Tokenize(entry, ':', false);
            if (fields.size() != 5)
            {
                LOG_ERROR("module", "mod-content-scaling: invalid ContentScaling.MapOverrides entry '{}'", entry);
                continue;
            }

            Optional<uint32> mapId = Acore::StringTo<uint32>(fields[0]);
            Optional<uint8> difficulty = fields[1] == "*" ? ANY_DIFFICULTY : Acore::StringTo<uint8>(fields[1]);
            Optional<float> health = Acore::StringTo<float>(fields[2]);
            Optional<float> melee = Acore::StringTo<float>(fields[3]);
            Optional<float> spell = Acore::StringTo<float>(fields[4]);
            Scale scale;
            if (health && melee && spell)
                scale = { *health, *melee, *spell };

            if (!mapId || !difficulty || !health || !melee || !spell
                || !ValidateScale(scale, Acore::StringFormat("ContentScaling.MapOverrides entry '{}'", entry)))
            {
                LOG_ERROR("module", "mod-content-scaling: invalid ContentScaling.MapOverrides entry '{}'", entry);
                continue;
            }

            sCfg.MapOverrides[MakeOverrideKey(*mapId, *difficulty)] = scale;
        }
    }

    void ParseIdList(std::string ids, std::unordered_set<uint32>& out, char const* option)
    {
        out.clear();
        std::erase(ids, ' ');

        for (std::string_view token : Acore::Tokenize(ids, ',', false))
        {
            if (Optional<uint32> id = Acore::StringTo<uint32>(token))
                out.insert(*id);
            else
                LOG_ERROR("module", "mod-content-scaling: invalid {} value '{}'", option, token);
        }
    }

    void ParseWarnings(std::string warnings)
    {
        sCfg.ResetWarnings.clear();
        std::erase(warnings, ' ');

        for (std::string_view token : Acore::Tokenize(warnings, ',', false))
        {
            Optional<uint32> minutes = Acore::StringTo<uint32>(token);
            if (!minutes || !*minutes || *minutes * MINUTE >= sCfg.ResetInterval)
            {
                LOG_ERROR("module", "mod-content-scaling: invalid ContentScaling.Reset.WarningMinutes value '{}'",
                    token);
                continue;
            }

            sCfg.ResetWarnings.push_back(*minutes * MINUTE);
        }

        std::sort(sCfg.ResetWarnings.begin(), sCfg.ResetWarnings.end(), std::greater<uint32>());
        sCfg.ResetWarnings.erase(std::unique(sCfg.ResetWarnings.begin(), sCfg.ResetWarnings.end()),
            sCfg.ResetWarnings.end());
    }

    void LoadConfig()
    {
        sCfg.Enable = sConfigMgr->GetOption<bool>("ContentScaling.Enable", true);

        for (uint8 i = 0; i < MAX_SCALE_CATEGORY; ++i)
        {
            CategoryDefaults const& def = CATEGORY_DEFAULTS[i];
            Scale& scale = sCfg.Categories[i];
            scale.Health = sConfigMgr->GetOption<float>(
                Acore::StringFormat("ContentScaling.{}.Health", def.Key), def.Default.Health);
            scale.Melee = sConfigMgr->GetOption<float>(
                Acore::StringFormat("ContentScaling.{}.MeleeDamage", def.Key), def.Default.Melee);
            scale.Spell = sConfigMgr->GetOption<float>(
                Acore::StringFormat("ContentScaling.{}.SpellDamage", def.Key), def.Default.Spell);

            if (!ValidateScale(scale, Acore::StringFormat("ContentScaling.{}", def.Key)))
            {
                LOG_ERROR("module", "mod-content-scaling: invalid multipliers for ContentScaling.{}, using defaults",
                    def.Key);
                scale = def.Default;
            }
        }

        ParseMapOverrides(sConfigMgr->GetOption<std::string>("ContentScaling.MapOverrides", ""));
        ParseIdList(sConfigMgr->GetOption<std::string>("ContentScaling.ExcludeEntries", "27692,27755,27756,30161"),
            sCfg.ExcludedEntries, "ContentScaling.ExcludeEntries");
        ParseIdList(sConfigMgr->GetOption<std::string>("ContentScaling.NeverScaleSpells", ""),
            sCfg.NeverScaleSpells, "ContentScaling.NeverScaleSpells");
        sCfg.ScaleCreatureHealing = sConfigMgr->GetOption<bool>("ContentScaling.ScaleCreatureHealing", true);

        sCfg.RaidSizeCap = sConfigMgr->GetOption<uint32>("ContentScaling.RaidSizeCap", 5);

        sCfg.ResetEnable = sConfigMgr->GetOption<bool>("ContentScaling.Reset.Enable", true);
        uint32 hours = sConfigMgr->GetOption<uint32>("ContentScaling.Reset.IntervalHours", 4);
        hours = std::clamp<uint32>(hours, 1, 168);
        sCfg.ResetInterval = hours * HOUR;
        sCfg.ResetOffset = (sConfigMgr->GetOption<uint32>("ContentScaling.Reset.OffsetMinutes", 0) * MINUTE)
            % sCfg.ResetInterval;
        ParseWarnings(sConfigMgr->GetOption<std::string>("ContentScaling.Reset.WarningMinutes", "15,5,1"));
        sCfg.ResetGrace = sConfigMgr->GetOption<uint32>("ContentScaling.Reset.GraceMinutes", 60) * MINUTE;
        sCfg.ResetGraceWarning = sConfigMgr->GetOption<uint32>("ContentScaling.Reset.GraceWarningMinutes", 10) * MINUTE;
        if (sCfg.ResetGrace >= sCfg.ResetInterval)
        {
            LOG_WARN("module", "mod-content-scaling: ContentScaling.Reset.GraceMinutes ({}) must be below the reset "
                "interval ({} min), using {}", sCfg.ResetGrace / MINUTE, sCfg.ResetInterval / MINUTE,
                sCfg.ResetInterval / MINUTE - 1);
            sCfg.ResetGrace = sCfg.ResetInterval - MINUTE;
        }
        if (sCfg.ResetGraceWarning > sCfg.ResetGrace)
        {
            LOG_WARN("module", "mod-content-scaling: ContentScaling.Reset.GraceWarningMinutes ({}) must not exceed "
                "GraceMinutes ({}), using {}", sCfg.ResetGraceWarning / MINUTE, sCfg.ResetGrace / MINUTE,
                sCfg.ResetGrace / MINUTE);
            sCfg.ResetGraceWarning = sCfg.ResetGrace;
        }
        sCfg.ResetAnnounce = sConfigMgr->GetOption<bool>("ContentScaling.Reset.Announce", true);
        sCfg.DisableManualReset = sConfigMgr->GetOption<bool>("ContentScaling.Reset.DisableManualReset", true);
        sCfg.BindOnFirstKill = sConfigMgr->GetOption<bool>("ContentScaling.Reset.BindOnFirstKill", true);
        sCfg.ResetWorldStateId = sConfigMgr->GetOption<uint32>("ContentScaling.Reset.WorldStateId", 100001);
    }

    // ---------------------------------------------------------------------------------------------
    // Scaling helpers
    // ---------------------------------------------------------------------------------------------

    ScaleCategory GetCategory(Map const* map)
    {
        bool heroic = map->IsHeroic();
        if (!map->IsRaid())
            return heroic ? CATEGORY_DUNGEON_HEROIC : CATEGORY_DUNGEON_NORMAL;

        // Raid size comes from MapDifficulty.dbc (same source as the core's player cap), so classic
        // 40/20-man raids that use difficulty 0 are told apart from 10-man raids.
        MapDifficulty const* mapDiff = GetMapDifficultyData(map->GetId(), map->GetDifficulty());
        uint32 maxPlayers = mapDiff && mapDiff->maxPlayers ? mapDiff->maxPlayers : map->GetEntry()->maxPlayers;

        if (maxPlayers >= 40)
            return CATEGORY_RAID40;
        if (maxPlayers >= 25)
            return heroic ? CATEGORY_RAID25_HEROIC : CATEGORY_RAID25_NORMAL;
        if (maxPlayers >= 20)
            return CATEGORY_RAID20;
        return heroic ? CATEGORY_RAID10_HEROIC : CATEGORY_RAID10_NORMAL;
    }

    // Constant multipliers for a map, or nullptr when the map is not scaled.
    Scale const* GetScale(Map const* map)
    {
        if (!sCfg.Enable || !map || !map->IsDungeon())
            return nullptr;

        if (!sCfg.MapOverrides.empty())
        {
            auto itr = sCfg.MapOverrides.find(MakeOverrideKey(map->GetId(), uint8(map->GetDifficulty())));
            if (itr == sCfg.MapOverrides.end())
                itr = sCfg.MapOverrides.find(MakeOverrideKey(map->GetId(), ANY_DIFFICULTY));
            if (itr != sCfg.MapOverrides.end())
                return &itr->second;
        }

        return &sCfg.Categories[GetCategory(map)];
    }

    // An instance NPC that belongs to the content (not to a player).
    bool IsScalableCreature(Creature const* creature)
    {
        if (creature->IsPet() || creature->IsControlledByPlayer() || creature->GetCharmerOrOwnerGUID().IsPlayer())
            return false;

        // Player guardians, totems and minions: the owner GUID is set only after SelectLevel, but the
        // summoner GUID is known from construction. Plain summons (quest/escort NPCs) stay scaled.
        if (TempSummon const* summon = creature->ToTempSummon())
            if (summon->GetSummonerGUID().IsPlayer() && creature->HasUnitTypeMask(UNIT_MASK_MINION | UNIT_MASK_GUARDIAN
                | UNIT_MASK_TOTEM | UNIT_MASK_PUPPET | UNIT_MASK_CONTROLLABLE_GUARDIAN))
                return false;

        // Player-ridden vehicles keep stock health: spell-click ones (Ulduar siege engines, ...) and ones a
        // player summons directly (Oculus / Eye of Eternity drakes have no spell click).
        if (creature->IsVehicle())
        {
            if (creature->HasNpcFlag(UNIT_NPC_FLAG_SPELLCLICK))
                return false;
            if (TempSummon const* summon = creature->ToTempSummon())
                if (summon->GetSummonerGUID().IsPlayer())
                    return false;
        }

        return !sCfg.ExcludedEntries.contains(creature->GetEntry())
            && !sCfg.ExcludedEntries.contains(creature->GetOriginalEntry());
    }

    // Scale of the map when `unit` is a scaled instance NPC, else nullptr.
    Scale const* GetCreatureScale(Unit const* unit)
    {
        if (!unit || !unit->IsCreature())
            return nullptr;

        Scale const* scale = GetScale(unit->FindMap());
        if (!scale || !IsScalableCreature(unit->ToCreature()))
            return nullptr;

        return scale;
    }

    // Multiplier for damage dealt by `attacker` to `target`, or 1.0 when unscaled.
    float GetDamageMultiplier(Unit const* target, Unit const* attacker, bool melee)
    {
        if (!target || !sCfg.Enable)
            return 1.0f;

        Scale const* scale = GetCreatureScale(attacker);
        if (!scale)
            return 1.0f;

        if (target->IsControlledByPlayer())
            return melee ? scale->Melee : scale->Spell;

        if (GetCreatureScale(target))
            return scale->Health;

        return 1.0f;
    }

    // Spell of a player-side DoT whose caster is gone (despawned NPC, trap): the map decides the scale.
    float GetCasterlessPeriodicMultiplier(Unit const* target)
    {
        if (!target || !target->IsControlledByPlayer())
            return 1.0f;

        Scale const* scale = GetScale(target->FindMap());
        return scale ? scale->Spell : 1.0f;
    }

    // Damage the core already derived from the target's (possibly scaled) max health, or listed spells.
    bool IsUnscaledDamageSpell(SpellInfo const* spellInfo)
    {
        return spellInfo && (sCfg.NeverScaleSpells.contains(spellInfo->Id)
            || spellInfo->HasAura(SPELL_AURA_PERIODIC_DAMAGE_PERCENT));
    }

    // Heals the core derives from max health, or from leech damage that was already scaled.
    bool IsUnscaledHealSpell(SpellInfo const* spellInfo)
    {
        return spellInfo && (sCfg.NeverScaleSpells.contains(spellInfo->Id)
            || spellInfo->HasEffect(SPELL_EFFECT_HEAL_PCT)
            || spellInfo->HasEffect(SPELL_EFFECT_HEAL_MAX_HEALTH)
            || spellInfo->HasEffect(SPELL_EFFECT_HEALTH_LEECH)
            || spellInfo->HasAura(SPELL_AURA_OBS_MOD_HEALTH)
            || spellInfo->HasAura(SPELL_AURA_PERIODIC_LEECH));
    }

    template<typename T>
    void ApplyMultiplier(T& amount, float multiplier)
    {
        if (multiplier == 1.0f || !(amount > 0))
            return;

        if (multiplier <= 0.0f)
        {
            amount = 0;
            return;
        }

        amount = std::max<T>(1, T(float(amount) * multiplier + 0.5f));
    }

    // Create health the module last set on a guardian, to detect a later overwrite by the core.
    struct ScaledHealth : public DataMap::Base
    {
        uint32 Value = 0;
    };

    // Scales create health, its base stat modifier, max and current health from the current create health.
    void ApplyHealthScale(Creature* creature, float multiplier)
    {
        uint32 health = std::max<uint32>(1, uint32(float(creature->GetCreateHealth()) * multiplier + 0.5f));
        creature->SetCreateHealth(health);
        creature->SetStatFlatModifier(UNIT_MOD_HEALTH, BASE_VALUE, float(health));
        creature->SetMaxHealth(health);
        creature->SetHealth(health);
        creature->ResetPlayerDamageReq();

        if (creature->HasUnitTypeMask(UNIT_MASK_GUARDIAN))
            creature->CustomData.GetDefault<ScaledHealth>(SCALED_HEALTH_KEY)->Value = health;
    }

    // ---------------------------------------------------------------------------------------------
    // Global timed reset
    // ---------------------------------------------------------------------------------------------

    time_t LastResetBoundary(time_t now)
    {
        if (now < time_t(sCfg.ResetOffset))
            return 0;

        return ((now - sCfg.ResetOffset) / sCfg.ResetInterval) * sCfg.ResetInterval + sCfg.ResetOffset;
    }

    std::vector<uint32> LoadInstanceIds()
    {
        // InstanceSaveMgr keeps every save in memory but has no public iterator; the `instance` table is
        // the same set (rows are written on save creation and removed on save deletion).
        // Raw query on purpose: CharacterDatabase has no prepared "all instance ids" statement and a module
        // cannot add one without a core change. It runs once per reset tick on the world thread.
        std::vector<uint32> instanceIds;
        if (QueryResult result = CharacterDatabase.Query("SELECT id FROM instance"))
        {
            do
            {
                instanceIds.push_back(result->Fetch()[0].Get<uint32>());
            } while (result->NextRow());
        }

        return instanceIds;
    }

    // Loaded instance map when non-GM players are inside, else nullptr. GMs never delay a reset.
    InstanceMap* FindOccupiedMap(uint32 mapId, uint32 instanceId)
    {
        Map* map = sMapMgr->FindMap(mapId, instanceId);
        return map && map->GetPlayersCountExceptGMs() ? map->ToInstanceMap() : nullptr;
    }

    // Same calls as Player::ResetInstances: discard the map (players are moved out), drop its saved
    // data, remove every bind. UnbindAllFor may delete the save: it must not be used afterwards.
    // Returns false when players are still inside (their teleport out is processed later).
    bool ResetInstance(InstanceSave* save)
    {
        bool empty = true;
        uint32 instanceId = save->GetInstanceId();
        if (Map* map = sMapMgr->FindMap(save->GetMapId(), instanceId))
            if (InstanceMap* instanceMap = map->ToInstanceMap())
                empty = instanceMap->Reset(INSTANCE_RESET_GLOBAL);

        sInstanceSaveMgr->DeleteInstanceSavedData(instanceId);
        sInstanceSaveMgr->UnbindAllFor(save);
        return empty;
    }

    // Refresh the raid-info panel, as InstanceSaveMgr::Update() does after a core global reset.
    void SendRaidInfoToAll()
    {
        for (auto const& [accountId, session] : sWorldSessionMgr->GetAllSessions())
            if (Player* player = session->GetPlayer())
                player->SendRaidInfo();
    }

    void SendResetWarning(uint32 secondsLeft)
    {
        // With grace on, occupied instances do not reset at the tick, so the client's per-instance
        // "resets in N minutes" message would be wrong for exactly the players who see it.
        if (!sCfg.ResetGrace)
        {
            sMapMgr->DoForAllMaps([secondsLeft](Map* map)
            {
                if (map->IsDungeon() && map->HavePlayers())
                    if (InstanceMap* instanceMap = map->ToInstanceMap())
                        instanceMap->SendResetWarnings(secondsLeft);
            });
        }

        if (!sCfg.ResetAnnounce)
            return;

        uint32 minutes = std::max<uint32>(1, secondsLeft / MINUTE);
        std::string text = Acore::StringFormat("All dungeons and raids reset in {} minute{}.", minutes,
            minutes == 1 ? "" : "s");
        if (sCfg.ResetGrace)
            text += Acore::StringFormat(" Instances with players inside reset once empty, at most {} minutes later.",
                sCfg.ResetGrace / MINUTE);

        sWorldSessionMgr->SendServerMessage(SERVER_MSG_STRING, text);
    }

    class ResetScheduler
    {
    public:
        void Init(bool catchUp)
        {
            time_t now = GameTime::GetGameTime().count();
            time_t boundary = LastResetBoundary(now);

            // A boundary passed while the server was down: reset once now (nobody is online yet).
            if (catchUp && time_t(sWorldState->getWorldState(sCfg.ResetWorldStateId)) < boundary)
            {
                Tick(now);
                sWorldState->setWorldState(sCfg.ResetWorldStateId, uint64(boundary));
            }

            Schedule(boundary + sCfg.ResetInterval, now);
        }

        void Update(uint32 diff)
        {
            _timer += diff;
            if (_timer < UPDATE_INTERVAL_MS)
                return;
            _timer = 0;

            time_t now = GameTime::GetGameTime().count();
            if (now >= _nextReset)
            {
                Tick(now);
                sWorldState->setWorldState(sCfg.ResetWorldStateId, uint64(_nextReset));
                Schedule(LastResetBoundary(now) + sCfg.ResetInterval, now);
                return;
            }

            if (_nextWarning < sCfg.ResetWarnings.size()
                && now >= _nextReset - time_t(sCfg.ResetWarnings[_nextWarning]))
            {
                SendResetWarning(uint32(_nextReset - now));
                ++_nextWarning;
            }

            UpdatePending(now);
        }

    private:
        struct PendingReset
        {
            uint32 MapId = 0;
            time_t Deadline = 0;
            bool Warned = false;
            bool Evicting = false;      // reset done, players still being moved out
            time_t NextRetry = 0;
        };

        // After a reset with players still inside: keep tracking the map until they are out.
        void TrackEviction(uint32 instanceId, uint32 mapId, time_t now)
        {
            PendingReset& pending = _pending[instanceId];
            pending.MapId = mapId;
            pending.Evicting = true;
            pending.NextRetry = now + EVICT_RETRY_SECONDS;
        }

        // Global tick: empty instances reset now; occupied ones wait for empty or the grace deadline.
        void Tick(time_t now)
        {
            uint32 resetCount = 0;
            uint32 deferredCount = 0;
            for (uint32 instanceId : LoadInstanceIds())
            {
                InstanceSave* save = sInstanceSaveMgr->GetInstanceSave(instanceId);
                if (!save)
                    continue;

                uint32 mapId = save->GetMapId();
                if (sCfg.ResetGrace && FindOccupiedMap(mapId, instanceId))
                {
                    // Keep an earlier deadline if the instance was still pending from the previous tick.
                    _pending.try_emplace(instanceId, PendingReset{ mapId, now + time_t(sCfg.ResetGrace) });
                    ++deferredCount;
                    continue;
                }

                _pending.erase(instanceId);
                if (!ResetInstance(save))
                    TrackEviction(instanceId, mapId, now);
                ++resetCount;
            }

            SendRaidInfoToAll();
            LOG_INFO("module", "mod-content-scaling: global instance reset, {} instance(s) reset, {} occupied deferred",
                resetCount, deferredCount);
        }

        void UpdatePending(time_t now)
        {
            bool anyReset = false;
            for (auto itr = _pending.begin(); itr != _pending.end();)
            {
                uint32 instanceId = itr->first;
                PendingReset& pending = itr->second;
                InstanceMap* occupiedMap = FindOccupiedMap(pending.MapId, instanceId);

                // Already reset: the save is gone, the discarded map waits for its players to leave. Repeat
                // the teleport out now and then in case it failed (RepopAtGraveyard is deferred).
                if (pending.Evicting)
                {
                    if (!occupiedMap)
                    {
                        itr = _pending.erase(itr);
                        continue;
                    }

                    if (now >= pending.NextRetry)
                    {
                        LOG_WARN("module", "mod-content-scaling: players still inside reset instance {} (map {}), "
                            "moving them out again", instanceId, pending.MapId);
                        occupiedMap->Reset(INSTANCE_RESET_GLOBAL);
                        pending.NextRetry = now + EVICT_RETRY_SECONDS;
                    }

                    ++itr;
                    continue;
                }

                InstanceSave* save = sInstanceSaveMgr->GetInstanceSave(instanceId);
                if (!save)
                {
                    itr = _pending.erase(itr);
                    continue;
                }

                if (!occupiedMap || now >= pending.Deadline)
                {
                    anyReset = true;
                    if (ResetInstance(save))
                        itr = _pending.erase(itr);
                    else
                    {
                        pending.Evicting = true;
                        pending.NextRetry = now + EVICT_RETRY_SECONDS;
                        ++itr;
                    }
                    continue;
                }

                if (!pending.Warned && now >= pending.Deadline - time_t(sCfg.ResetGraceWarning))
                {
                    occupiedMap->SendResetWarnings(uint32(pending.Deadline - now));
                    pending.Warned = true;
                }

                ++itr;
            }

            if (anyReset)
                SendRaidInfoToAll();
        }

        void Schedule(time_t nextReset, time_t now)
        {
            _nextReset = nextReset;
            _nextWarning = 0;

            // Do not replay warnings whose time already passed (startup / config reload).
            while (_nextWarning < sCfg.ResetWarnings.size()
                && now >= _nextReset - time_t(sCfg.ResetWarnings[_nextWarning]))
                ++_nextWarning;

            LOG_INFO("module", "mod-content-scaling: next global instance reset in {} s", uint32(_nextReset - now));
        }

        uint32 _timer = 0;
        time_t _nextReset = 0;
        std::size_t _nextWarning = 0;
        std::unordered_map<uint32, PendingReset> _pending;  // instanceId -> deferred reset
    };

    ResetScheduler sResetScheduler;
}

class mod_content_scaling_world : public WorldScript
{
public:
    mod_content_scaling_world() : WorldScript("mod_content_scaling_world", {
        WORLDHOOK_ON_AFTER_CONFIG_LOAD,
        WORLDHOOK_ON_STARTUP,
        WORLDHOOK_ON_UPDATE
    }) { }

    void OnAfterConfigLoad(bool reload) override
    {
        LoadConfig();

        // Config reload changes the interval/offset: recompute the next reset, never reset early.
        if (reload && _started && sCfg.ResetEnable)
            sResetScheduler.Init(false);
    }

    void OnStartup() override
    {
        _started = true;
        if (sCfg.ResetEnable)
            sResetScheduler.Init(true);
    }

    void OnUpdate(uint32 diff) override
    {
        if (_started && sCfg.ResetEnable)
            sResetScheduler.Update(diff);
    }

private:
    bool _started = false;
};

class mod_content_scaling_creature : public AllCreatureScript
{
public:
    mod_content_scaling_creature() : AllCreatureScript("mod_content_scaling_creature") { }

    // End of Creature::SelectLevel(): runs on spawn and on every respawn, after the core set health
    // from the template. Health and its base stat modifier are rescaled from that fresh value.
    void OnCreatureSelectLevel(CreatureTemplate const* /*cinfo*/, Creature* creature) override
    {
        Scale const* scale = GetCreatureScale(creature);
        if (!scale || scale->Health == 1.0f)
            return;

        ApplyHealthScale(creature, scale->Health);
    }

    // NPC-summoned guardians: Guardian::InitStats -> InitStatsForLevel runs after SelectLevel and sets
    // create health again from pet/creature stats. Re-scale once, only if the value is no longer the one
    // the module set (an owner-less guardian skips InitStatsForLevel and keeps its scaled health).
    void OnCreatureAddWorld(Creature* creature) override
    {
        if (!creature->HasUnitTypeMask(UNIT_MASK_GUARDIAN))
            return;

        Scale const* scale = GetCreatureScale(creature);
        if (!scale || scale->Health == 1.0f)
            return;

        ScaledHealth const* scaled = creature->CustomData.Get<ScaledHealth>(SCALED_HEALTH_KEY);
        if (scaled && scaled->Value == creature->GetCreateHealth())
            return;

        ApplyHealthScale(creature, scale->Health);
    }
};

class mod_content_scaling_unit : public UnitScript
{
public:
    mod_content_scaling_unit() : UnitScript("mod_content_scaling_unit", true, {
        UNITHOOK_MODIFY_MELEE_DAMAGE,
        UNITHOOK_MODIFY_SPELL_DAMAGE_TAKEN,
        UNITHOOK_MODIFY_PERIODIC_DAMAGE_AURAS_TICK,
        UNITHOOK_MODIFY_HEAL_RECEIVED,
        UNITHOOK_ON_UNIT_DEATH
    }) { }

    void ModifyMeleeDamage(Unit* target, Unit* attacker, uint32& damage) override
    {
        ApplyMultiplier(damage, GetDamageMultiplier(target, attacker, true));
    }

    void ModifySpellDamageTaken(Unit* target, Unit* attacker, int32& damage, SpellInfo const* spellInfo) override
    {
        if (IsUnscaledDamageSpell(spellInfo))
            return;

        ApplyMultiplier(damage, GetDamageMultiplier(target, attacker, false));
    }

    void ModifyPeriodicDamageAurasTick(Unit* target, Unit* attacker, uint32& damage,
        SpellInfo const* spellInfo) override
    {
        // The core also passes periodic heals through this hook; heals are handled in ModifyHealReceived.
        // Percent-of-max-health ticks are computed from the target's own pool before this hook.
        if (!sCfg.Enable || (spellInfo && spellInfo->IsPositive()) || IsUnscaledDamageSpell(spellInfo))
            return;

        float multiplier = attacker ? GetDamageMultiplier(target, attacker, false)
            : GetCasterlessPeriodicMultiplier(target);
        ApplyMultiplier(damage, multiplier);
    }

    // NPC heals on scaled NPCs shrink with their health pool. The condition is symmetric on purpose:
    // Unit::HealBySpell passes (healer, target) in swapped order compared with the aura tick call.
    // Percent heals and leech heals are already relative to scaled values.
    void ModifyHealReceived(Unit* target, Unit* healer, uint32& heal, SpellInfo const* spellInfo) override
    {
        if (!sCfg.ScaleCreatureHealing || IsUnscaledHealSpell(spellInfo))
            return;

        Scale const* scale = GetCreatureScale(target);
        if (scale && GetCreatureScale(healer))
            ApplyMultiplier(heal, scale->Health);
    }

    // The first player-side kill in any dungeon or raid binds everyone inside permanently (the core does
    // this only on heroic/raid boss kills). A permanent bind sets InstanceSave::CanReset() to false, which
    // blocks the difficulty-change reset, and group join/leave only drops temporary binds, so only the
    // global timer frees the instance. Later kills re-bind anyone who entered unbound since.
    void OnUnitDeath(Unit* unit, Unit* killer) override
    {
        if (!sCfg.ResetEnable || !sCfg.BindOnFirstKill || !killer)
            return;

        Creature* creature = unit->ToCreature();
        if (!creature || !creature->GetInstanceId() || creature->IsControlledByPlayer())
            return;

        if (!killer->GetCharmerOrOwnerPlayerOrPlayerItself())
            return;

        InstanceMap* instanceMap = creature->GetMap()->ToInstanceMap();
        if (!instanceMap || !instanceMap->IsDungeon())
            return;

        InstanceSave* save = sInstanceSaveMgr->GetInstanceSave(instanceMap->GetInstanceId());
        if (!save)
            return;

        bool allBound = !save->CanReset();
        if (allBound)
        {
            for (auto const& ref : instanceMap->GetPlayers())
            {
                Player* player = ref.GetSource();
                if (!player || player->IsGameMaster())
                    continue;

                InstancePlayerBind const* bind = sInstanceSaveMgr->PlayerGetBoundInstance(player->GetGUID(),
                    save->GetMapId(), save->GetDifficulty());
                if (!bind || !bind->perm)
                {
                    allBound = false;
                    break;
                }
            }
        }

        if (!allBound)
            instanceMap->PermBindAllPlayers();
    }
};

class mod_content_scaling_player : public PlayerScript
{
public:
    mod_content_scaling_player() : PlayerScript("mod_content_scaling_player", {
        PLAYERHOOK_CAN_ENTER_MAP
    }) { }

    bool OnPlayerCanEnterMap(Player* player, MapEntry const* entry, InstanceTemplate const* /*instance*/,
        MapDifficulty const* /*mapDiff*/, bool /*loginCheck*/) override
    {
        if (!sCfg.RaidSizeCap || !entry || !entry->IsRaid() || player->IsGameMaster())
            return true;

        Group* group = player->GetGroup();
        if (!group || group->GetMembersCount() <= sCfg.RaidSizeCap)
            return true;

        ChatHandler(player->GetSession()).SendNotification(Acore::StringFormat(
            "Raids allow at most {} players. Your group has {}.", sCfg.RaidSizeCap, group->GetMembersCount()));
        return false;
    }
};

class mod_content_scaling_server : public ServerScript
{
public:
    mod_content_scaling_server() : ServerScript("mod_content_scaling_server", {
        SERVERHOOK_CAN_PACKET_RECEIVE
    }) { }

    bool CanPacketReceive(WorldSession* session, WorldPacket const& packet) override
    {
        if (packet.GetOpcode() != CMSG_RESET_INSTANCES || !sCfg.ResetEnable || !sCfg.DisableManualReset)
            return true;

        if (session && session->GetPlayer())
            ChatHandler(session).SendNotification("Instances reset automatically. Manual reset is disabled.");
        return false;
    }
};

void AddSC_mod_content_scaling()
{
    new mod_content_scaling_world();
    new mod_content_scaling_creature();
    new mod_content_scaling_unit();
    new mod_content_scaling_player();
    new mod_content_scaling_server();
}
