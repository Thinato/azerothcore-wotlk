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
 * Revival haste: a player who comes back to life inside a dungeon or raid, away from the corpse, gets
 * Spirit's Haste (spell 100103, +150% run speed for 60 s) for the run back through the cleared part of
 * the instance.
 *
 * The usual case is the ghost run: the player releases, runs from the graveyard to the entrance and is
 * resurrected on entering the instance (WorldSession::HandleMoveWorldportAck), at the entrance, while the
 * corpse is still deeper inside. Reclaiming the corpse (within CORPSE_RECLAIM_RADIUS, 39 yards) stays
 * below the default MinDistance of 40 yards, so it gets nothing. Resurrections without a released corpse
 * (resurrect spells before release, soulstone, reincarnation) have no corpse location and get nothing.
 *
 * The buff is removed when the player enters combat (BreakOnCombat), so it cannot be used to skip fights,
 * and when the player arrives on another map or instance.
 */

#include "Config.h"
#include "DataMap.h"
#include "Log.h"
#include "Map.h"
#include "Player.h"
#include "PlayerScript.h"
#include "SpellMgr.h"
#include "WorldScript.h"

namespace
{
    struct RevivalHasteConfig
    {
        bool Enable = true;
        uint32 SpellId = 100103;
        float MinDistance = 40.0f;
        bool BreakOnCombat = true;
    };

    RevivalHasteConfig sHasteCfg;

    constexpr char const* REVIVAL_HASTE_KEY = "mod_content_scaling_revival_haste";

    // Instance the buff was given in. A relog inside the instance starts without it and keeps the buff.
    struct RevivalHasteData : public DataMap::Base
    {
        uint32 InstanceId = 0;
    };
}

class mod_content_scaling_revival_haste_world : public WorldScript
{
public:
    mod_content_scaling_revival_haste_world() : WorldScript("mod_content_scaling_revival_haste_world", {
        WORLDHOOK_ON_AFTER_CONFIG_LOAD
    }) { }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        sHasteCfg.Enable = sConfigMgr->GetOption<bool>("ContentScaling.RevivalHaste.Enable", true);
        sHasteCfg.SpellId = sConfigMgr->GetOption<uint32>("ContentScaling.RevivalHaste.SpellId", 100103);
        sHasteCfg.MinDistance = sConfigMgr->GetOption<float>("ContentScaling.RevivalHaste.MinDistance", 40.0f);
        sHasteCfg.BreakOnCombat = sConfigMgr->GetOption<bool>("ContentScaling.RevivalHaste.BreakOnCombat", true);

        if (!sHasteCfg.SpellId)
            sHasteCfg.Enable = false;
    }
};

class mod_content_scaling_revival_haste_player : public PlayerScript
{
public:
    mod_content_scaling_revival_haste_player() : PlayerScript("mod_content_scaling_revival_haste_player", {
        PLAYERHOOK_ON_PLAYER_RESURRECT,
        PLAYERHOOK_ON_PLAYER_ENTER_COMBAT,
        PLAYERHOOK_ON_MAP_CHANGED
    }) { }

    // Runs at the end of Player::ResurrectPlayer: the player is alive, the ghost aura is gone and the corpse
    // location is still set (the callers spawn bones / remove the corpse only after ResurrectPlayer returns).
    void OnPlayerResurrect(Player* player, float /*restorePercent*/, bool& /*applySickness*/) override
    {
        if (!sHasteCfg.Enable)
            return;

        // Map::IsDungeon() is true for 5-man and raid instances only, never for battlegrounds or arenas.
        Map* map = player->GetMap();
        if (!map || !map->IsDungeon())
            return;

        WorldLocation const corpse = player->GetCorpseLocation();
        if (corpse.GetMapId() != player->GetMapId())
            return;

        if (player->GetExactDist(&corpse) <= sHasteCfg.MinDistance)
            return;

        if (sHasteCfg.BreakOnCombat && player->IsInCombat())
            return;

        if (!sSpellMgr->GetSpellInfo(sHasteCfg.SpellId))
        {
            LOG_ERROR("module", "mod-content-scaling: ContentScaling.RevivalHaste.SpellId {} does not exist",
                sHasteCfg.SpellId);
            return;
        }

        player->CastSpell(player, sHasteCfg.SpellId, true);
        player->CustomData.GetDefault<RevivalHasteData>(REVIVAL_HASTE_KEY)->InstanceId = map->GetInstanceId();
    }

    void OnPlayerEnterCombat(Player* player, Unit* /*enemy*/) override
    {
        if (sHasteCfg.Enable && sHasteCfg.BreakOnCombat)
            player->RemoveAurasDueToSpell(sHasteCfg.SpellId);
    }

    // Called when the player is added to a map: teleports, ghost entering an instance, login.
    void OnPlayerMapChanged(Player* player) override
    {
        if (!sHasteCfg.Enable || !player->HasAura(sHasteCfg.SpellId))
            return;

        Map* map = player->GetMap();
        RevivalHasteData const* data = player->CustomData.Get<RevivalHasteData>(REVIVAL_HASTE_KEY);
        bool const sameInstance = map && map->IsDungeon() && (!data || data->InstanceId == map->GetInstanceId());
        if (!sameInstance)
            player->RemoveAurasDueToSpell(sHasteCfg.SpellId);
    }
};

void AddSC_mod_content_scaling_revival_haste()
{
    new mod_content_scaling_revival_haste_world();
    new mod_content_scaling_revival_haste_player();
}
