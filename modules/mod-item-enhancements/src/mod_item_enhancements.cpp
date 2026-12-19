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
 * Tiered item enhancements + upgrade kits (design/features/item-enhancements.md, upgrade-kits.md).
 *
 * Applying a kit:
 *   Every kit item casts spell 47101 ("Test Riding Crop Enchant": 4 s cast, any-item target, enchant 3288
 *   has no effects, unused by any item). spell_item_enhancement_kit validates the target in OnCheckCast
 *   (re-run by the core when the cast finishes) and, on hit, prevents the enchant effect and advances the
 *   item's step. The cast consumes one kit through the item's spell charge; steps 3 and 4 take the
 *   second kit here.
 *
 * Storage:
 *   characters.custom_item_enhancement (item_guid -> step), fully cached at world init after an orphan
 *   sweep. A step change is written in one transaction with the player's inventory and gold, so a crash
 *   can neither keep the kits nor lose the step. A destroyed item only leaves the cache; its row goes
 *   with the orphan sweep at the next start (item guids are never reused while the server runs).
 *   world.custom_upgrade_kit maps kit entry -> line, tier, kind.
 *
 * Stats (no enchant or gem slot is used):
 *   - item stats:    OnPlayerApplyItemModsBefore scales every positive stat value
 *   - random stats:  OnPlayerApplyEnchantmentItemModsBefore scales the stat effects of the random
 *                    property / suffix enchants (PROP_ENCHANTMENT_SLOT_0-4)
 *   - weapon damage: OnPlayerApplyWeaponDamage scales min/max (set semantics, removal resets to 0)
 *   - armor / block: OnPlayerCustomScalingStatValueBefore, once per equip (the hook also fires from
 *                    _ApplyWeaponDamage, so an "applied" flag per slot swallows the repeat)
 *   The bonus applied per slot is recorded on the player and the removal subtracts exactly that, so a
 *   step change, a config reload or a deleted cache row can never leave stats behind.
 */

#include "AllItemScript.h"
#include "Bag.h"
#include "Chat.h"
#include "CommandScript.h"
#include "Config.h"
#include "DatabaseEnv.h"
#include "Item.h"
#include "Log.h"
#include "ObjectMgr.h"
#include "Player.h"
#include "PlayerScript.h"
#include "ScriptMgr.h"
#include "SpellScript.h"
#include "SpellScriptLoader.h"
#include "StringConvert.h"
#include "StringFormat.h"
#include "Tokenize.h"
#include "WorldScript.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <mutex>
#include <shared_mutex>
#include <string>
#include <unordered_map>

using namespace Acore::ChatCommands;

namespace
{
    constexpr uint8 MAX_STEP = 8;
    constexpr uint8 MAX_REGULAR_STEP = 4;
    constexpr uint8 MAX_KIT_TIER = 11;
    constexpr uint8 MAX_PROP_SLOTS = PROP_ENCHANTMENT_SLOT_4 - PROP_ENCHANTMENT_SLOT_0 + 1;

    // Tooltip tag: a text-only SpellItemEnchantment (world.spellitemenchantment_dbc + client patch) per step and
    // item kind, stored in the item's last random-property slot, which no random property and one random
    // suffix use. Kind k, step N is TAG_ENCHANT_FIRST + k * MAX_STEP + N - 1. The text carries the default
    // percent curves, so a config change to the curves needs new records too.
    constexpr EnchantmentSlot TAG_ENCHANT_SLOT = PROP_ENCHANTMENT_SLOT_4;
    constexpr uint32 TAG_ENCHANT_FIRST = 100000;

    enum TagKind : uint8
    {
        TAG_WEAPON = 0, // "+X% stats, +Y% damage"
        TAG_ARMOR  = 1, // "+X% stats, +Y% armor" (armor and shields)
        TAG_OTHER  = 2, // "+X% stats"
        MAX_TAG_KIND
    };
    constexpr char const* DEFAULT_STEP_PERCENTS = "5,10,16,22,26,32,40,48";
    constexpr char const* DEFAULT_WEAPON_DAMAGE_PERCENTS = "3,5,8,11,15,19,24,30";
    constexpr char const* DEFAULT_ARMOR_PERCENTS = "3,5,8,11,13,16,20,24";
    constexpr char const* PLAYER_DATA_KEY = "mod-item-enhancements";

    enum KitLine : uint8
    {
        LINE_PLATING   = 0, // Blacksmithing: mail, plate
        LINE_HONING    = 1, // Blacksmithing: metal melee weapons
        LINE_STITCHING = 2, // Tailoring: cloth (incl. every cloak)
        LINE_TANNING   = 3, // Leatherworking: leather, mail
        LINE_JOINERY   = 4, // Woodworking: bows, staves, thrown, crossbows, wands, shields
        LINE_TINKER    = 5, // Engineering: guns, Engineering-only gear (goggles)
        LINE_SETTING   = 6, // Jewelcrafting: neck, rings, trinkets
        LINE_BINDING   = 7, // Inscription: held-in-off-hand, relics
        MAX_KIT_LINE
    };

    enum KitKind : uint8
    {
        KIT_REGULAR  = 0,
        KIT_GODLY    = 1,
        KIT_MYTHICAL = 2,
        MAX_KIT_KIND
    };

    std::array<char const*, MAX_KIT_LINE> const LINE_NAMES =
        { "Plating", "Honing", "Stitching", "Tanning", "Joinery", "Tinker", "Setting", "Binding" };

    std::array<char const*, MAX_STEP + 1> const STEP_LABELS =
        { "base", "Superior", "Superior+", "Masterful", "Masterful+", "Godly", "Godly+", "Mythical", "Mythical+" };

    // Tag colors: Superior green, Masterful blue, Godly purple, Mythical orange.
    std::array<char const*, MAX_STEP + 1> const STEP_COLORS =
        { "ffffff", "1eff00", "1eff00", "0070dd", "0070dd", "a335ee", "a335ee", "ff8000", "ff8000" };

    // Kit tier ceilings (upgrade-kits.md "Kit tiers"): an item belongs to the first tier whose
    // RequiredLevel and ItemLevel ceilings it fits under.
    std::array<uint32, MAX_KIT_TIER> const TIER_MAX_REQUIRED_LEVEL = { 15, 30, 40, 50, 60, 65, 70, 70, 75, 80, 80 };
    std::array<uint32, MAX_KIT_TIER> const TIER_MAX_ITEM_LEVEL = { 25, 40, 50, 60, 92, 115, 128, 164, 187, 219, 284 };

    struct KitInfo
    {
        uint8 Line;
        uint8 Tier;
        uint8 Kind;
    };

    struct EnhancementInfo
    {
        uint8 Step;
        uint8 Line;
        uint8 Tier;
    };

    using StepPercents = std::array<float, MAX_STEP + 1>;

    struct EnhancementConfig
    {
        bool Enable = true;
        StepPercents Percent = { };
        StepPercents WeaponDamagePercent = { };
        StepPercents ArmorPercent = { };
        int32 MinGain = 1;
    };

    EnhancementConfig sConf;

    std::unordered_map<uint32, KitInfo> sKits; // written at world init only
    std::unordered_map<uint32, EnhancementInfo> sEnhancements; // item guid counter -> step
    std::shared_mutex sEnhancementsLock; // hooks run on map update threads

    // Bonus added to one stat effect of a random property / suffix enchant.
    struct PropStatBonus
    {
        uint32 StatType = 0;
        int32 Bonus = 0;
    };

    // Bonus currently applied to one equipment slot, so the removal is exact.
    struct SlotBonus
    {
        bool ArmorApplied = false;
        int32 Armor = 0;
        UnitModifierFlatType ArmorModType = BASE_VALUE;
        int32 Block = 0;
        std::array<int32, MAX_ITEM_PROTO_STATS> Stat = { };
        std::array<std::array<PropStatBonus, MAX_SPELL_ITEM_ENCHANTMENT_EFFECTS>, MAX_PROP_SLOTS> Prop = { };
    };

    class PlayerEnhancementData : public DataMap::Base
    {
    public:
        std::array<SlotBonus, EQUIPMENT_SLOT_END> Slots;
    };

    PlayerEnhancementData* GetPlayerData(Player* player)
    {
        return player->CustomData.GetDefault<PlayerEnhancementData>(PLAYER_DATA_KEY);
    }

    // Reads a list of 8 cumulative percents (steps 1-8) into fractions; index 0 is the base item.
    void LoadPercents(char const* option, char const* defaultValue, StepPercents& out)
    {
        std::string const percents = sConfigMgr->GetOption<std::string>(option, defaultValue);
        std::vector<std::string_view> tokens = Acore::Tokenize(percents, ',', false);
        if (tokens.size() != MAX_STEP)
        {
            LOG_ERROR("module", "mod-item-enhancements: {} needs {} values, got {}. Using the default.", option,
                MAX_STEP, tokens.size());
            tokens = Acore::Tokenize(defaultValue, ',', false);
        }

        out[0] = 0.0f;
        for (uint8 i = 0; i < MAX_STEP; ++i)
        {
            Optional<float> value = Acore::StringTo<float>(tokens[i]);
            out[i + 1] = value ? std::max(0.0f, *value) / 100.0f : 0.0f;
        }
    }

    void LoadConfig()
    {
        sConf.Enable = sConfigMgr->GetOption<bool>("ItemEnhancements.Enable", true);
        sConf.MinGain = std::max(0, sConfigMgr->GetOption<int32>("ItemEnhancements.MinGainPerStat", 1));
        LoadPercents("ItemEnhancements.StepPercents", DEFAULT_STEP_PERCENTS, sConf.Percent);
        LoadPercents("ItemEnhancements.WeaponDamagePercents", DEFAULT_WEAPON_DAMAGE_PERCENTS,
            sConf.WeaponDamagePercent);
        LoadPercents("ItemEnhancements.ArmorPercents", DEFAULT_ARMOR_PERCENTS, sConf.ArmorPercent);
    }

    void LoadKits()
    {
        sKits.clear();

        QueryResult result = WorldDatabase.Query("SELECT `item_entry`, `line`, `tier`, `kind` "
            "FROM `custom_upgrade_kit`");
        if (!result)
        {
            LOG_WARN("module", "mod-item-enhancements: world table `custom_upgrade_kit` is empty or missing, "
                "no upgrade kit will work.");
            return;
        }

        do
        {
            Field* fields = result->Fetch();
            uint32 const entry = fields[0].Get<uint32>();
            uint8 const line = fields[1].Get<uint8>();
            uint8 const tier = fields[2].Get<uint8>();
            uint8 const kind = fields[3].Get<uint8>();

            if (line >= MAX_KIT_LINE || !tier || tier > MAX_KIT_TIER || kind >= MAX_KIT_KIND)
            {
                LOG_ERROR("module", "mod-item-enhancements: `custom_upgrade_kit` row for item {} has an invalid "
                    "line {}, tier {} or kind {}. Skipped.", entry, line, tier, kind);
                continue;
            }

            if (!sObjectMgr->GetItemTemplate(entry))
            {
                LOG_ERROR("module", "mod-item-enhancements: `custom_upgrade_kit` references missing item {}. Skipped.",
                    entry);
                continue;
            }

            sKits[entry] = { line, tier, kind };
        } while (result->NextRow());

        LOG_INFO("module", "mod-item-enhancements: loaded {} upgrade kits.", sKits.size());
    }

    void LoadEnhancements()
    {
        // Item guids are handed out from MAX(guid) + 1 at startup, so the row of a deleted top-guid item
        // would attach itself to the next new item. Sweep orphans before any item can be created.
        CharacterDatabase.DirectExecute("DELETE e FROM `custom_item_enhancement` e LEFT JOIN `item_instance` i "
            "ON i.`guid` = e.`item_guid` WHERE i.`guid` IS NULL");

        std::unique_lock<std::shared_mutex> lock(sEnhancementsLock);
        sEnhancements.clear();

        QueryResult result = CharacterDatabase.Query("SELECT `item_guid`, `step`, `kit_line`, `kit_tier` "
            "FROM `custom_item_enhancement`");
        if (!result)
            return;

        do
        {
            Field* fields = result->Fetch();
            uint8 const step = std::min<uint8>(fields[1].Get<uint8>(), MAX_STEP);
            if (step)
                sEnhancements[fields[0].Get<uint32>()] = { step, fields[2].Get<uint8>(), fields[3].Get<uint8>() };
        } while (result->NextRow());

        LOG_INFO("module", "mod-item-enhancements: loaded {} enhanced items.", sEnhancements.size());
    }

    KitInfo const* FindKit(uint32 entry)
    {
        auto itr = sKits.find(entry);
        return itr != sKits.end() ? &itr->second : nullptr;
    }

    EnhancementInfo GetEnhancement(ObjectGuid const& itemGuid)
    {
        std::shared_lock<std::shared_mutex> lock(sEnhancementsLock);
        auto itr = sEnhancements.find(itemGuid.GetCounter());
        return itr != sEnhancements.end() ? itr->second : EnhancementInfo{ 0, 0, 0 };
    }

    uint8 GetStep(Item const* item)
    {
        return item ? GetEnhancement(item->GetGUID()).Step : 0;
    }

    // Cache only: the item's own deletion is saved later with the inventory, so deleting the row now
    // would lose the step if the server stopped before that save. The startup sweep removes the row.
    void EraseEnhancement(ObjectGuid const& itemGuid)
    {
        std::unique_lock<std::shared_mutex> lock(sEnhancementsLock);
        sEnhancements.erase(itemGuid.GetCounter());
    }

    // Item on an equipment slot whose stats are being (un)applied right now.
    Item* GetEquippedItem(Player* player, uint8 slot, uint32 entry)
    {
        Item* item = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        return item && item->GetEntry() == entry ? item : nullptr;
    }

    // The floor grows by MinGain every two steps (1,1,2,2,3,3,4,4 x MinGain) so every step adds
    // something on low-level gear, but never more than doubles the base value.
    int32 ComputeBonus(int32 base, uint8 step, StepPercents const& percents)
    {
        if (base <= 0 || !step || step > MAX_STEP || percents[step] <= 0.0f)
            return 0;

        int32 const bonus = int32(std::lround(float(base) * percents[step]));
        int32 const floor = std::min(base, sConf.MinGain * ((step + 1) / 2));
        return std::max(bonus, floor);
    }

    uint8 GetItemTier(ItemTemplate const* proto)
    {
        for (uint8 i = 0; i < MAX_KIT_TIER; ++i)
            if (proto->RequiredLevel <= TIER_MAX_REQUIRED_LEVEL[i] && proto->ItemLevel <= TIER_MAX_ITEM_LEVEL[i])
                return i + 1;

        return MAX_KIT_TIER;
    }

    // Expansion whose catalysts can take this item past Masterful+: 0 Classic, 1 TBC, 2 WotLK, -1 none.
    // upgrade-kits.md "Eligibility": Classic RequiredLevel 60 (T5 band), TBC RequiredLevel 70 with
    // ItemLevel 100 up to the T8 ceiling, WotLK RequiredLevel 80. Northrend leveling gear (RequiredLevel
    // 70-79 above the TBC ceiling) is not endgame for any expansion.
    int8 GetEndgameExpansion(ItemTemplate const* proto)
    {
        if (proto->RequiredLevel >= 80)
            return 2;
        if (proto->RequiredLevel == 70 && proto->ItemLevel >= 100 && proto->ItemLevel <= TIER_MAX_ITEM_LEVEL[7])
            return 1;
        if (proto->RequiredLevel == 60 && proto->ItemLevel <= TIER_MAX_ITEM_LEVEL[4])
            return 0;
        return -1;
    }

    int8 GetCatalystExpansion(uint8 tier)
    {
        return tier <= 5 ? 0 : (tier <= 8 ? 1 : 2);
    }

    bool HasScalableStats(ItemTemplate const* proto)
    {
        if (proto->Armor || proto->Block || proto->RandomProperty || proto->RandomSuffix)
            return true;

        for (uint8 i = 0; i < MAX_ITEM_PROTO_DAMAGES; ++i)
            if (proto->Damage[i].DamageMax > 0.0f)
                return true;

        for (uint8 i = 0; i < proto->StatsCount && i < MAX_ITEM_PROTO_STATS; ++i)
            if (proto->ItemStat[i].ItemStatValue > 0)
                return true;

        return false;
    }

    // Targeting rule 1 (upgrade-kits.md): items no kit line can touch.
    bool IsGloballyExcluded(ItemTemplate const* proto)
    {
        if (proto->Class != ITEM_CLASS_WEAPON && proto->Class != ITEM_CLASS_ARMOR)
            return true; // bags, quivers, ammo, consumables (Tinker consumables are not in v1)

        if (proto->InventoryType == INVTYPE_BODY || proto->InventoryType == INVTYPE_TABARD)
            return true;

        if (proto->Class == ITEM_CLASS_WEAPON && (proto->SubClass == ITEM_SUBCLASS_WEAPON_FISHING_POLE ||
            proto->SubClass == ITEM_SUBCLASS_WEAPON_MISC))
            return true;

        if (proto->Quality == ITEM_QUALITY_HEIRLOOM || proto->ScalingStatDistribution)
            return true;

        return !HasScalableStats(proto);
    }

    bool IsLineTarget(ItemTemplate const* proto, uint8 line)
    {
        bool const weapon = proto->Class == ITEM_CLASS_WEAPON;
        bool const armor = proto->Class == ITEM_CLASS_ARMOR;

        switch (line)
        {
            case LINE_PLATING:
                return armor && (proto->SubClass == ITEM_SUBCLASS_ARMOR_MAIL ||
                    proto->SubClass == ITEM_SUBCLASS_ARMOR_PLATE);
            case LINE_HONING:
                if (!weapon)
                    return false;
                switch (proto->SubClass)
                {
                    case ITEM_SUBCLASS_WEAPON_AXE:
                    case ITEM_SUBCLASS_WEAPON_AXE2:
                    case ITEM_SUBCLASS_WEAPON_MACE:
                    case ITEM_SUBCLASS_WEAPON_MACE2:
                    case ITEM_SUBCLASS_WEAPON_POLEARM:
                    case ITEM_SUBCLASS_WEAPON_SWORD:
                    case ITEM_SUBCLASS_WEAPON_SWORD2:
                    case ITEM_SUBCLASS_WEAPON_FIST:
                    case ITEM_SUBCLASS_WEAPON_DAGGER:
                        return true;
                    default:
                        return false;
                }
            case LINE_STITCHING:
                return armor && proto->SubClass == ITEM_SUBCLASS_ARMOR_CLOTH;
            case LINE_TANNING:
                return armor && (proto->SubClass == ITEM_SUBCLASS_ARMOR_LEATHER ||
                    proto->SubClass == ITEM_SUBCLASS_ARMOR_MAIL);
            case LINE_JOINERY:
                // Rule 4: never ammo (class 6 is excluded globally) and never anything that stacks.
                if (proto->GetMaxStackSize() > 1)
                    return false;
                if (armor)
                    return proto->SubClass == ITEM_SUBCLASS_ARMOR_SHIELD ||
                        proto->SubClass == ITEM_SUBCLASS_ARMOR_BUCKLER;
                if (!weapon)
                    return false;
                switch (proto->SubClass)
                {
                    case ITEM_SUBCLASS_WEAPON_BOW:
                    case ITEM_SUBCLASS_WEAPON_STAFF:
                    case ITEM_SUBCLASS_WEAPON_THROWN:
                    case ITEM_SUBCLASS_WEAPON_CROSSBOW:
                    case ITEM_SUBCLASS_WEAPON_WAND:
                        return true;
                    default:
                        return false;
                }
            case LINE_TINKER:
                return (weapon && proto->SubClass == ITEM_SUBCLASS_WEAPON_GUN) ||
                    proto->RequiredSkill == SKILL_ENGINEERING;
            case LINE_SETTING:
                return armor && proto->SubClass == ITEM_SUBCLASS_ARMOR_MISC && (proto->InventoryType == INVTYPE_NECK ||
                    proto->InventoryType == INVTYPE_FINGER || proto->InventoryType == INVTYPE_TRINKET);
            case LINE_BINDING:
                if (!armor)
                    return false;
                if (proto->SubClass == ITEM_SUBCLASS_ARMOR_MISC)
                    return proto->InventoryType == INVTYPE_HOLDABLE;
                return proto->SubClass == ITEM_SUBCLASS_ARMOR_LIBRAM || proto->SubClass == ITEM_SUBCLASS_ARMOR_IDOL ||
                    proto->SubClass == ITEM_SUBCLASS_ARMOR_TOTEM || proto->SubClass == ITEM_SUBCLASS_ARMOR_SIGIL;
            default:
                return false;
        }
    }

    struct ApplyPlan
    {
        uint8 NextStep = 0;
        uint32 KitCount = 0;
    };

    // Checks one kit application. On failure fills `error` with a player-facing reason.
    SpellCastResult ValidateApplication(Player* player, Item const* kit, KitInfo const& info, Item const* target,
        ApplyPlan& plan, std::string& error)
    {
        if (!target)
        {
            error = "Select the item to enhance.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (target->GetOwnerGUID() != player->GetGUID())
        {
            error = "You can only enhance your own items.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        ItemTemplate const* proto = target->GetTemplate();
        if (!proto || IsGloballyExcluded(proto))
        {
            error = "This item cannot be enhanced.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        // Rule 2: Engineering-only gear takes Tinker kits and nothing else.
        if (proto->RequiredSkill == SKILL_ENGINEERING && info.Line != LINE_TINKER)
        {
            error = "Engineering gear only accepts Tinker kits.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (!IsLineTarget(proto, info.Line))
        {
            error = Acore::StringFormat("{} kits cannot enhance this item.", LINE_NAMES[info.Line]);
            return SPELL_FAILED_BAD_TARGETS;
        }

        uint8 const step = GetStep(target);
        if (step >= MAX_STEP)
        {
            error = "This item is already Mythical+.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        plan.NextStep = step + 1;

        if (info.Kind == KIT_REGULAR)
        {
            if (plan.NextStep > MAX_REGULAR_STEP)
            {
                error = "This item is Masterful+. Going further needs a Godly Catalyst.";
                return SPELL_FAILED_BAD_TARGETS;
            }

            uint8 const itemTier = GetItemTier(proto);
            if (info.Tier < itemTier)
            {
                error = Acore::StringFormat("This kit is tier {}; the item needs a tier {} kit or better.",
                    info.Tier, itemTier);
                return SPELL_FAILED_HIGHLEVEL;
            }

            // Steps 1-2 take one kit, steps 3-4 take two (upgrade-kits.md cost curve).
            plan.KitCount = plan.NextStep <= 2 ? 1 : 2;
        }
        else
        {
            uint8 const firstStep = info.Kind == KIT_GODLY ? 5 : 7;
            if (plan.NextStep < firstStep || plan.NextStep > firstStep + 1)
            {
                error = info.Kind == KIT_GODLY ? "A Godly Catalyst needs a Masterful+ or Godly item." :
                    "A Mythical Catalyst needs a Godly+ or Mythical item.";
                return SPELL_FAILED_BAD_TARGETS;
            }

            int8 const itemExpansion = GetEndgameExpansion(proto);
            if (itemExpansion < 0)
            {
                error = "Only expansion-endgame items (level 60, 70 or 80) can become Godly or Mythical.";
                return SPELL_FAILED_BAD_TARGETS;
            }

            if (itemExpansion > GetCatalystExpansion(info.Tier))
            {
                error = "This catalyst is from an earlier expansion than the item.";
                return SPELL_FAILED_HIGHLEVEL;
            }

            plan.KitCount = 1;
        }

        uint32 const owned = player->GetItemCount(kit->GetEntry());
        if (owned < plan.KitCount)
        {
            error = Acore::StringFormat("The next step ({}) needs {} of this kit; you have {}.",
                STEP_LABELS[plan.NextStep], plan.KitCount, owned);
            return SPELL_FAILED_NEED_MORE_ITEMS;
        }

        return SPELL_CAST_OK;
    }

    // Any other stack of `entry` in the backpack or bags.
    Item* FindOtherStack(Player* player, uint32 entry, Item const* skip)
    {
        for (uint8 i = INVENTORY_SLOT_ITEM_START; i < INVENTORY_SLOT_ITEM_END; ++i)
            if (Item* item = player->GetItemByPos(INVENTORY_SLOT_BAG_0, i))
                if (item != skip && item->GetEntry() == entry)
                    return item;

        for (uint8 i = INVENTORY_SLOT_BAG_START; i < INVENTORY_SLOT_BAG_END; ++i)
            if (Bag* bag = player->GetBagByPos(i))
                for (uint32 j = 0; j < bag->GetBagSize(); ++j)
                    if (Item* item = bag->GetItemByPos(uint8(j)))
                        if (item != skip && item->GetEntry() == entry)
                            return item;

        return nullptr;
    }

    // Takes `count` kits without ever destroying `castItem`: the spell still owns that pointer and takes
    // its own charge from it in TakeCastItem().
    bool ConsumeExtraKits(Player* player, Item* castItem, uint32 count)
    {
        while (count)
        {
            Item* source = castItem->GetCount() > count ? castItem :
                FindOtherStack(player, castItem->GetEntry(), castItem);
            if (!source)
                return false;

            uint32 const before = count;
            player->DestroyItemCount(source, count, true); // lowers `count` by what it destroyed
            if (count == before)
                return false;
        }

        return true;
    }

    bool IsTagEnchant(uint32 enchantId)
    {
        return enchantId >= TAG_ENCHANT_FIRST && enchantId < TAG_ENCHANT_FIRST + MAX_TAG_KIND * MAX_STEP;
    }

    TagKind GetTagKind(ItemTemplate const* proto)
    {
        if (proto->Class == ITEM_CLASS_WEAPON)
            return TAG_WEAPON;

        return (proto->Armor || proto->Block) ? TAG_ARMOR : TAG_OTHER;
    }

    // Writes the tooltip tag of a step into the item (saved with the inventory). Leaves the slot alone if a
    // random suffix uses it: the step still works, the tooltip just has no tag.
    void SyncTag(Item* item, uint8 step)
    {
        uint32 const current = item->GetEnchantmentId(TAG_ENCHANT_SLOT);
        if (current && !IsTagEnchant(current))
            return;

        uint32 const wanted = step ?
            TAG_ENCHANT_FIRST + GetTagKind(item->GetTemplate()) * MAX_STEP + std::min(step, MAX_STEP) - 1 : 0;
        if (current != wanted)
            item->SetEnchantment(TAG_ENCHANT_SLOT, wanted, 0, 0);
    }

    void SyncTags(Player* player)
    {
        auto sync = [](Item* item)
        {
            if (item)
                SyncTag(item, GetStep(item));
        };

        for (uint8 slot = EQUIPMENT_SLOT_START; slot < BANK_SLOT_BAG_END; ++slot)
            sync(player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot));

        for (uint8 slot = KEYRING_SLOT_START; slot < CURRENCYTOKEN_SLOT_END; ++slot)
            sync(player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot));

        auto syncBag = [&sync, player](uint8 bagSlot)
        {
            if (Bag* bag = player->GetBagByPos(bagSlot))
                for (uint32 i = 0; i < bag->GetBagSize(); ++i)
                    sync(bag->GetItemByPos(uint8(i)));
        };

        for (uint8 bagSlot = INVENTORY_SLOT_BAG_START; bagSlot < INVENTORY_SLOT_BAG_END; ++bagSlot)
            syncBag(bagSlot);

        for (uint8 bagSlot = BANK_SLOT_BAG_START; bagSlot < BANK_SLOT_BAG_END; ++bagSlot)
            syncBag(bagSlot);
    }

    // Changes the step of an item in memory, re-applying its mods if it is worn so stats follow at once.
    // SaveStep() persists it.
    void SetStep(Player* player, Item* item, uint8 step, uint8 line, uint8 tier)
    {
        bool const reapply = item->IsEquipped() && item->GetOwnerGUID() == player->GetGUID();
        uint8 const slot = item->GetSlot();

        if (reapply)
            player->_ApplyItemMods(item, slot, false);

        uint32 const guid = item->GetGUID().GetCounter();
        {
            std::unique_lock<std::shared_mutex> lock(sEnhancementsLock);
            if (step)
                sEnhancements[guid] = { step, line, tier };
            else
                sEnhancements.erase(guid);
        }

        SyncTag(item, step);

        if (reapply)
            player->_ApplyItemMods(item, slot, true);
    }

    // Writes a step together with the owner's inventory and gold, so the kits it took and the step it
    // gave are saved (or lost) together.
    void SaveStep(Player* owner, ObjectGuid const& itemGuid, uint8 step, uint8 line, uint8 tier,
        ObjectGuid const& appliedBy)
    {
        CharacterDatabaseTransaction trans = CharacterDatabase.BeginTransaction();
        owner->SaveInventoryAndGoldToDB(trans);

        if (step)
            trans->Append("REPLACE INTO `custom_item_enhancement` (`item_guid`, `step`, `kit_line`, `kit_tier`, "
                "`applied_by`) VALUES ({}, {}, {}, {}, {})", itemGuid.GetCounter(), step, line, tier,
                appliedBy.GetCounter());
        else
            trans->Append("DELETE FROM `custom_item_enhancement` WHERE `item_guid` = {}", itemGuid.GetCounter());

        CharacterDatabase.CommitTransaction(trans);
    }

    std::string FormatStep(uint8 step)
    {
        step = std::min(step, MAX_STEP);
        return Acore::StringFormat("|cff{}{}|r (step {}/{}, +{}% stats)", STEP_COLORS[step], STEP_LABELS[step], step,
            MAX_STEP, int32(std::lround(sConf.Percent[step] * 100.0f)));
    }
}

class spell_item_enhancement_kit : public SpellScript
{
    PrepareSpellScript(spell_item_enhancement_kit);

    SpellCastResult CheckCast()
    {
        Player* player = GetCaster()->ToPlayer();
        Item* kit = GetCastItem();
        KitInfo const* info = kit ? FindKit(kit->GetEntry()) : nullptr;
        if (!player || !info)
            return SPELL_FAILED_BAD_TARGETS; // the borrowed spell does nothing outside a kit

        if (!sConf.Enable)
        {
            ChatHandler(player->GetSession()).SendSysMessage("Item enhancements are disabled.");
            return SPELL_FAILED_DONT_REPORT;
        }

        ApplyPlan plan;
        std::string error;
        SpellCastResult const result = ValidateApplication(player, kit, *info, GetExplTargetItem(), plan, error);
        if (result != SPELL_CAST_OK)
            ChatHandler(player->GetSession()).SendSysMessage(error);

        return result;
    }

    void HandleApply(SpellEffIndex effIndex)
    {
        PreventHitDefaultEffect(effIndex);

        Player* player = GetCaster()->ToPlayer();
        Item* kit = GetCastItem();
        Item* target = GetHitItem();
        KitInfo const* info = kit ? FindKit(kit->GetEntry()) : nullptr;
        if (!player || !info || !target || !sConf.Enable)
            return;

        // CheckCast already ran when the cast finished; this only guards against a change in between.
        ApplyPlan plan;
        std::string error;
        if (ValidateApplication(player, kit, *info, target, plan, error) != SPELL_CAST_OK)
        {
            ChatHandler(player->GetSession()).SendSysMessage(error);
            return;
        }

        // The cast itself takes one kit (spell charge -1) after this handler.
        if (plan.KitCount > 1 && !ConsumeExtraKits(player, kit, plan.KitCount - 1))
            return;

        SetStep(player, target, plan.NextStep, info->Line, info->Tier);
        _saveItem = target->GetGUID();
        _saveStep = plan.NextStep;
        _saveLine = info->Line;
        _saveTier = info->Tier;

        ChatHandler(player->GetSession()).PSendSysMessage("{} is now {}.", target->GetTemplate()->Name1,
            FormatStep(plan.NextStep));
    }

    // Spell 47101 has no travel time, so this runs after the core took the cast item's charge
    // (Spell::handle_immediate -> TakeCastItem): the saved inventory has every kit already consumed.
    void SaveApplied()
    {
        if (!_saveStep)
            return;

        if (Player* player = GetCaster()->ToPlayer())
            SaveStep(player, _saveItem, _saveStep, _saveLine, _saveTier, player->GetGUID());

        _saveStep = 0;
    }

    void Register() override
    {
        OnCheckCast += SpellCheckCastFn(spell_item_enhancement_kit::CheckCast);
        OnEffectHitTarget += SpellEffectFn(spell_item_enhancement_kit::HandleApply, EFFECT_0,
            SPELL_EFFECT_ENCHANT_ITEM);
        AfterCast += SpellCastFn(spell_item_enhancement_kit::SaveApplied);
    }

    ObjectGuid _saveItem;
    uint8 _saveStep = 0;
    uint8 _saveLine = 0;
    uint8 _saveTier = 0;
};

class mod_item_enhancements_player : public PlayerScript
{
public:
    mod_item_enhancements_player() :
        PlayerScript("mod_item_enhancements_player",
        {
            PLAYERHOOK_ON_CUSTOM_SCALING_STAT_VALUE_BEFORE,
            PLAYERHOOK_ON_APPLY_ITEM_MODS_BEFORE,
            PLAYERHOOK_ON_APPLY_ENCHANTMENT_ITEM_MODS_BEFORE,
            PLAYERHOOK_ON_APPLY_WEAPON_DAMAGE,
            PLAYERHOOK_ON_LOGIN
        })
    {
    }

    // Adds or fixes tooltip tags on items enhanced before tags existed or changed while offline.
    void OnPlayerLogin(Player* player) override
    {
        SyncTags(player);
    }

    // Fires at the top of _ApplyItemBonuses (once per equip / unequip) and again from _ApplyWeaponDamage
    // for main hand, off hand and ranged slots. Used for armor and shield block value.
    void OnPlayerCustomScalingStatValueBefore(Player* player, ItemTemplate const* proto, uint8 slot, bool apply,
        uint32& /*CustomScalingStatValue*/) override
    {
        if (!proto || slot >= EQUIPMENT_SLOT_END)
            return;

        SlotBonus& bonus = GetPlayerData(player)->Slots[slot];

        if (!apply)
        {
            if (!bonus.ArmorApplied)
                return;

            if (bonus.Armor)
                player->HandleStatFlatModifier(UNIT_MOD_ARMOR, bonus.ArmorModType, float(bonus.Armor), false);
            if (bonus.Block)
                player->HandleBaseModFlatValue(SHIELD_BLOCK_VALUE, float(bonus.Block), false);

            bonus.ArmorApplied = false;
            bonus.Armor = 0;
            bonus.Block = 0;
            return;
        }

        if (bonus.ArmorApplied)
            return; // repeat call from _ApplyWeaponDamage

        bonus.ArmorApplied = true;

        if (!sConf.Enable)
            return;

        uint8 const step = GetStep(GetEquippedItem(player, slot, proto->ItemId));
        if (!step)
            return;

        // Same base and modifier type as Player::_ApplyItemBonuses.
        int32 armor = int32(proto->Armor);
        if (armor && proto->ArmorDamageModifier)
            armor -= int32(proto->ArmorDamageModifier);

        bonus.ArmorModType = TOTAL_VALUE;
        if (proto->Class == ITEM_CLASS_ARMOR)
        {
            switch (proto->SubClass)
            {
                case ITEM_SUBCLASS_ARMOR_CLOTH:
                case ITEM_SUBCLASS_ARMOR_LEATHER:
                case ITEM_SUBCLASS_ARMOR_MAIL:
                case ITEM_SUBCLASS_ARMOR_PLATE:
                case ITEM_SUBCLASS_ARMOR_SHIELD:
                    bonus.ArmorModType = BASE_VALUE;
                    break;
                default:
                    break;
            }
        }

        bonus.Armor = ComputeBonus(armor, step, sConf.ArmorPercent);
        bonus.Block = ComputeBonus(int32(proto->Block), step, sConf.ArmorPercent);

        if (bonus.Armor)
            player->HandleStatFlatModifier(UNIT_MOD_ARMOR, bonus.ArmorModType, float(bonus.Armor), true);
        if (bonus.Block)
            player->HandleBaseModFlatValue(SHIELD_BLOCK_VALUE, float(bonus.Block), true);
    }

    // Fires once per item stat (non-scaling items) on every apply and removal.
    void OnPlayerApplyItemModsBefore(Player* player, uint8 slot, bool apply, uint8 itemProtoStatNumber,
        uint32 /*statType*/, int32& val) override
    {
        if (slot >= EQUIPMENT_SLOT_END || itemProtoStatNumber >= MAX_ITEM_PROTO_STATS)
            return;

        int32& applied = GetPlayerData(player)->Slots[slot].Stat[itemProtoStatNumber];

        if (!apply)
        {
            val += applied;
            applied = 0;
            return;
        }

        applied = 0;
        if (!sConf.Enable || val <= 0)
            return;

        Item* item = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        applied = ComputeBonus(val, GetStep(item), sConf.Percent);
        val += applied;
    }

    // Fires for every ITEM_ENCHANTMENT_TYPE_STAT effect of every enchant slot of an equipped item, on
    // apply and removal. Only the random property / suffix slots are scaled; the bonus is recorded per
    // equipment slot, enchant slot and stat type, so the removal gives back exactly what was added.
    void OnPlayerApplyEnchantmentItemModsBefore(Player* player, Item* item, EnchantmentSlot slot, bool apply,
        uint32 statType, uint32& amount) override
    {
        if (!item || slot < PROP_ENCHANTMENT_SLOT_0 || slot > PROP_ENCHANTMENT_SLOT_4 ||
            item->GetSlot() >= EQUIPMENT_SLOT_END)
            return;

        std::array<PropStatBonus, MAX_SPELL_ITEM_ENCHANTMENT_EFFECTS>& effects =
            GetPlayerData(player)->Slots[item->GetSlot()].Prop[slot - PROP_ENCHANTMENT_SLOT_0];

        // Removal gives back the recorded bonus; an apply first drops a stale record of the same stat.
        for (PropStatBonus& effect : effects)
        {
            if (effect.Bonus && effect.StatType == statType)
            {
                if (!apply)
                    amount += uint32(effect.Bonus);
                effect = { };
                break;
            }
        }

        if (!apply || !sConf.Enable)
            return;

        int32 const bonus = ComputeBonus(int32(amount), GetStep(item), sConf.Percent);
        if (!bonus)
            return;

        for (PropStatBonus& effect : effects)
        {
            if (!effect.Bonus)
            {
                effect = { statType, bonus };
                amount += uint32(bonus);
                return;
            }
        }
    }

    // Only fires on apply; the removal resets the slot's weapon damage to zero, so nothing to undo.
    void OnPlayerApplyWeaponDamage(Player* player, uint8 slot, ItemTemplate const* proto, float& minDamage,
        float& maxDamage, uint8 /*damageIndex*/) override
    {
        if (!sConf.Enable || !proto || slot >= EQUIPMENT_SLOT_END)
            return;

        uint8 const step = GetStep(GetEquippedItem(player, slot, proto->ItemId));
        if (!step)
            return;

        float const mult = 1.0f + sConf.WeaponDamagePercent[step];
        minDamage *= mult;
        maxDamage *= mult;
    }
};

class mod_item_enhancements_item : public AllItemScript
{
public:
    mod_item_enhancements_item() : AllItemScript("mod_item_enhancements_item") { }

    // Player::DestroyItem: the item is gone for good. Its stats are removed afterwards from the recorded
    // slot bonus, so dropping the row first is safe. Items deleted elsewhere (mail expiry, character
    // deletion) are swept at the next startup.
    bool CanItemRemove(Player* /*player*/, Item* item) override
    {
        EraseEnhancement(item->GetGUID());
        return true;
    }
};

class mod_item_enhancements_world : public WorldScript
{
public:
    mod_item_enhancements_world() :
        WorldScript("mod_item_enhancements_world",
            { WORLDHOOK_ON_AFTER_CONFIG_LOAD, WORLDHOOK_ON_BEFORE_WORLD_INITIALIZED })
    {
    }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        LoadConfig();
    }

    // Runs after item templates and before the realm accepts logins.
    void OnBeforeWorldInitialized() override
    {
        LoadKits();
        LoadEnhancements();
    }
};

class mod_item_enhancements_commands : public CommandScript
{
public:
    mod_item_enhancements_commands() : CommandScript("mod_item_enhancements_commands") { }

    ChatCommandTable GetCommands() const override
    {
        static ChatCommandTable enhanceCommandTable =
        {
            { "info", HandleEnhanceInfoCommand, SEC_PLAYER,     Console::No },
            { "set",  HandleEnhanceSetCommand,  SEC_GAMEMASTER, Console::No }
        };

        static ChatCommandTable commandTable =
        {
            { "enhance", enhanceCommandTable }
        };

        return commandTable;
    }

    // .enhance info - lists the enhancement step of every equipped or carried (backpack, bags) item of the
    // selected player (or self).
    static bool HandleEnhanceInfoCommand(ChatHandler* handler)
    {
        Player* player = handler->GetSession()->GetPlayer();
        if (handler->GetSession()->GetSecurity() >= SEC_GAMEMASTER)
            if (Player* selected = handler->getSelectedPlayer())
                player = selected;

        uint32 shown = 0;
        auto show = [&](Item const* item, std::string const& where)
        {
            if (!item)
                return;

            EnhancementInfo const info = GetEnhancement(item->GetGUID());
            if (!info.Step)
                return;

            handler->PSendSysMessage("[{}] {}: {}", where, item->GetTemplate()->Name1, FormatStep(info.Step));
            ++shown;
        };

        for (uint8 slot = EQUIPMENT_SLOT_START; slot < EQUIPMENT_SLOT_END; ++slot)
            show(player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot), Acore::StringFormat("slot {}", slot));

        for (uint8 slot = INVENTORY_SLOT_ITEM_START; slot < INVENTORY_SLOT_ITEM_END; ++slot)
            show(player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot), "backpack");

        for (uint8 bagSlot = INVENTORY_SLOT_BAG_START; bagSlot < INVENTORY_SLOT_BAG_END; ++bagSlot)
            if (Bag* bag = player->GetBagByPos(bagSlot))
                for (uint32 j = 0; j < bag->GetBagSize(); ++j)
                    show(bag->GetItemByPos(uint8(j)),
                        Acore::StringFormat("bag {}", bagSlot - INVENTORY_SLOT_BAG_START + 1));

        if (!shown)
            handler->PSendSysMessage("{} has no enhanced items equipped or in bags.", player->GetName());

        return true;
    }

    // .enhance set <equipment slot 0-18> <step 0-8> - testing helper, ignores kit rules.
    static bool HandleEnhanceSetCommand(ChatHandler* handler, uint8 slot, uint8 step)
    {
        Player* player = handler->getSelectedPlayerOrSelf();
        if (!player)
            return false;

        if (slot >= EQUIPMENT_SLOT_END || step > MAX_STEP)
        {
            handler->SendErrorMessage("Usage: .enhance set <equipment slot 0-18> <step 0-8>");
            return false;
        }

        Item* item = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        if (!item)
        {
            handler->SendErrorMessage("No item in that equipment slot.");
            return false;
        }

        EnhancementInfo const old = GetEnhancement(item->GetGUID());
        SetStep(player, item, step, old.Line, old.Tier);
        SaveStep(player, item->GetGUID(), step, old.Line, old.Tier, handler->GetSession()->GetPlayer()->GetGUID());
        handler->PSendSysMessage("{} is now {}.", item->GetTemplate()->Name1, FormatStep(step));
        return true;
    }
};

void AddSC_mod_item_enhancements()
{
    RegisterSpellScript(spell_item_enhancement_kit);
    new mod_item_enhancements_player();
    new mod_item_enhancements_item();
    new mod_item_enhancements_world();
    new mod_item_enhancements_commands();
}
