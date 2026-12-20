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
 * Profession salvage (design/features/salvage.md).
 *
 * Spells 105000-105003 (spell_dbc + skilllineability_dbc, auto-learned with the profession):
 *   Salvage Metal (Blacksmithing), Salvage Leather (Leatherworking), Salvage Cloth (Tailoring),
 *   Salvage Parts (Engineering). Each is a 2 s cast with a single SPELL_EFFECT_DUMMY and no implicit
 *   target; the spell's Targets field is TARGET_FLAG_ITEM, so the client asks for an item and the core
 *   keeps it as the explicit item target. No core effect logic runs for a dummy without targets and
 *   nothing calls UpdateCraftSkill, so salvage never gives skill-ups or crafting XP.
 *
 * spell_salvage validates the item in OnCheckCast (re-run by the core when the cast finishes), including a
 * worst-case bag-space check, so every refusal happens before anything is rolled. OnEffectHit re-checks,
 * rolls the yield, destroys the item, stores what fits and mails the rest, all saved in one transaction.
 * Once rolled, a salvage is never refused, so a player cannot recast for a better roll.
 *
 * Vendor, quest, recipe and loot data are cached at world init: restart after changing them (.reload is
 * not enough).
 */

#include "Chat.h"
#include "Config.h"
#include "DatabaseEnv.h"
#include "DBCStores.h"
#include "Item.h"
#include "Log.h"
#include "Mail.h"
#include "ObjectMgr.h"
#include "Player.h"
#include "QuestDef.h"
#include "Random.h"
#include "ScriptMgr.h"
#include "Spell.h"
#include "SpellInfo.h"
#include "SpellMgr.h"
#include "SpellScript.h"
#include "SpellScriptLoader.h"
#include "StringConvert.h"
#include "StringFormat.h"
#include "Tokenize.h"
#include "WorldScript.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <map>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace
{
    constexpr uint8 MAX_TIER = 7;
    constexpr uint32 MAX_SALVAGE_QUALITY = ITEM_QUALITY_EPIC;

    enum SalvageProfession : uint8
    {
        PROF_BLACKSMITHING  = 0,
        PROF_LEATHERWORKING = 1,
        PROF_TAILORING      = 2,
        PROF_ENGINEERING    = 3,
        MAX_SALVAGE_PROF
    };

    // Crate families (profession-crates.md) whose rare pools the professions roll on.
    enum CrateFamily : uint8
    {
        CRATE_MINER   = 0,
        CRATE_SKINNER = 1,
        CRATE_TAILOR  = 2,
        MAX_CRATE_FAMILY
    };

    constexpr uint32 CRATE_ENTRY_BASE = 100000; // crate entry = 100000 + family * 10 + tier

    struct ProfessionInfo
    {
        uint32 SpellId;
        uint32 Skill;
        uint8 CrateFamily;
        char const* Name;
        char const* SpellName;
        char const* ConfigKey;
        char const* Targets;
    };

    std::array<ProfessionInfo, MAX_SALVAGE_PROF> const PROFESSIONS =
    {{
        { 105000, SKILL_BLACKSMITHING,  CRATE_MINER,   "Blacksmithing",  "Salvage Metal",
            "Salvage.Blacksmithing.Enable",  "metal melee weapons, mail, plate and shields" },
        { 105001, SKILL_LEATHERWORKING, CRATE_SKINNER, "Leatherworking", "Salvage Leather",
            "Salvage.Leatherworking.Enable", "leather and mail armor" },
        { 105002, SKILL_TAILORING,      CRATE_TAILOR,  "Tailoring",      "Salvage Cloth",
            "Salvage.Tailoring.Enable",      "cloth armor and cloaks" },
        { 105003, SKILL_ENGINEERING,    CRATE_MINER,   "Engineering",    "Salvage Parts",
            "Salvage.Engineering.Enable",    "guns, crossbows and Engineering gear" },
    }};

    // Base materials per profession and tier (index tier - 1). Each unit of the yield picks one listed
    // entry at random; 0 = no second entry. Tiers follow the crate bands (T1-T5 Classic, T6 TBC, T7 WotLK).
    using MaterialList = std::array<uint32, 2>;
    std::array<std::array<MaterialList, MAX_TIER>, MAX_SALVAGE_PROF> const BASE_MATERIALS =
    {{
        // Blacksmithing: Copper, Bronze, Iron, Mithril, Thorium, Fel Iron / Adamantite, Cobalt / Saronite Bar
        {{ { 2840, 0 }, { 2841, 0 }, { 3575, 0 }, { 3860, 0 }, { 12359, 0 }, { 23445, 23446 }, { 36916, 36913 } }},
        // Leatherworking: Light, Medium, Heavy, Thick, Rugged, Knothide, Borean Leather
        {{ { 2318, 0 }, { 2319, 0 }, { 4234, 0 }, { 4304, 0 }, { 8170, 0 }, { 21887, 0 }, { 33568, 0 } }},
        // Tailoring: Linen, Wool, Silk, Mageweave, Runecloth, Netherweave, Frostweave Cloth
        {{ { 2589, 0 }, { 2592, 0 }, { 4306, 0 }, { 4338, 0 }, { 14047, 0 }, { 21877, 0 }, { 33470, 0 } }},
        // Engineering: the tier's bar or part (Handful of Copper Bolts, Whirring Bronze Gizmo, Iron Strut,
        // Unstable Trigger, Thorium Widget, Handful of Fel Iron Bolts, Handful of Cobalt Bolts)
        {{ { 2840, 4359 }, { 2841, 4375 }, { 3575, 4387 }, { 3860, 10560 }, { 12359, 15994 }, { 23445, 23783 },
            { 36916, 39681 } }},
    }};

    // Upper-inclusive level ceilings of tiers 1-6 (quest-reward-rework.md "Level -> crate tier"); above is T7.
    std::array<uint32, MAX_TIER - 1> const TIER_MAX_LEVEL = { 15, 30, 40, 50, 60, 70 };

    // Items without a level requirement: ItemLevel follows the level bands up to the Classic ceiling, then
    // jumps per expansion (TBC leveling / dungeon gear 66-115, WotLK above).
    constexpr uint32 CLASSIC_MAX_ITEM_LEVEL = 65;
    constexpr uint32 TBC_MAX_ITEM_LEVEL = 115;

    constexpr uint32 POSTMASTER_ENTRY = 34337;

    constexpr char const* DEFAULT_TIER_MIN_SKILL = "1,75,150,200,250,300,350";

    struct CountRange
    {
        uint32 Min = 0;
        uint32 Max = 0;
    };

    struct SalvageConfig
    {
        bool Enable = true;
        std::array<bool, MAX_SALVAGE_PROF> ProfessionEnable = { };
        std::array<CountRange, MAX_SALVAGE_QUALITY + 1> Count = { };
        std::array<float, MAX_SALVAGE_QUALITY + 1> RareChance = { };
        uint32 LargeItemBonus = 1;
        float CraftedReturnRatio = 0.25f;
        bool CraftedMatchRecipes = true;
        bool ExcludeTokenVendorItems = true;
        bool ExcludeRepeatableQuestRewards = true;
        std::array<uint32, MAX_TIER> TierMinSkill = { };
    };

    SalvageConfig sConf;

    // Written at world init only, read-only afterwards.
    std::unordered_set<uint32> sMoneyVendorItems; // sold for money (ExtendedCost 0)
    std::unordered_set<uint32> sTokenVendorItems; // sold for honor / arena points / tokens (ExtendedCost > 0)
    std::unordered_set<uint32> sRepeatableQuestRewards; // reward or choice items of repeatable/daily/weekly quests
    std::unordered_map<uint32, uint32> sRecipeMainReagent; // crafted gear entry -> main reagent count per item

    struct RareEntry
    {
        uint32 Item;
        float Weight;
    };
    std::array<std::array<std::vector<RareEntry>, MAX_TIER>, MAX_CRATE_FAMILY> sRarePools;

    // Exactly `count` comma-separated unsigned integers; spaces around values are allowed.
    bool ParseUIntList(std::string const& value, std::size_t count, std::vector<uint32>& out)
    {
        out.clear();
        for (std::string_view token : Acore::Tokenize(value, ',', true))
        {
            Optional<uint32> number = Acore::StringTo<uint32>(Acore::String::Trim(std::string(token)));
            if (!number)
                return false;

            out.push_back(*number);
        }

        return out.size() == count;
    }

    // Reads a list option; any parse error falls back to the default for the whole option.
    std::vector<uint32> LoadUIntList(char const* option, char const* defaultValue, std::size_t count)
    {
        std::string const value = sConfigMgr->GetOption<std::string>(option, defaultValue);
        std::vector<uint32> out;
        if (!ParseUIntList(value, count, out))
        {
            LOG_ERROR("module", "mod-salvage: {} needs {} comma-separated numbers, got \"{}\". "
                "Using the default \"{}\".", option, count, value, defaultValue);
            ParseUIntList(defaultValue, count, out);
        }

        return out;
    }

    CountRange LoadCount(char const* option, char const* defaultValue)
    {
        std::vector<uint32> const values = LoadUIntList(option, defaultValue, 2);
        uint32 const min = std::max<uint32>(1, std::min(values[0], values[1]));
        return { min, std::max(min, std::max(values[0], values[1])) };
    }

    void LoadConfig()
    {
        sConf.Enable = sConfigMgr->GetOption<bool>("Salvage.Enable", true);
        for (uint8 i = 0; i < MAX_SALVAGE_PROF; ++i)
            sConf.ProfessionEnable[i] = sConfigMgr->GetOption<bool>(PROFESSIONS[i].ConfigKey, true);

        sConf.Count[ITEM_QUALITY_POOR] = { 0, 0 };
        sConf.Count[ITEM_QUALITY_NORMAL] = LoadCount("Salvage.Count.Common", "1,1");
        sConf.Count[ITEM_QUALITY_UNCOMMON] = LoadCount("Salvage.Count.Uncommon", "1,2");
        sConf.Count[ITEM_QUALITY_RARE] = LoadCount("Salvage.Count.Rare", "2,3");
        sConf.Count[ITEM_QUALITY_EPIC] = LoadCount("Salvage.Count.Epic", "3,4");
        sConf.LargeItemBonus = sConfigMgr->GetOption<uint32>("Salvage.LargeItemBonus", 1);

        sConf.RareChance[ITEM_QUALITY_POOR] = 0.0f;
        sConf.RareChance[ITEM_QUALITY_NORMAL] = sConfigMgr->GetOption<float>("Salvage.RareChance.Common", 0.0f);
        sConf.RareChance[ITEM_QUALITY_UNCOMMON] = sConfigMgr->GetOption<float>("Salvage.RareChance.Uncommon", 3.0f);
        sConf.RareChance[ITEM_QUALITY_RARE] = sConfigMgr->GetOption<float>("Salvage.RareChance.Rare", 6.0f);
        sConf.RareChance[ITEM_QUALITY_EPIC] = sConfigMgr->GetOption<float>("Salvage.RareChance.Epic", 10.0f);

        sConf.CraftedReturnRatio = std::clamp(sConfigMgr->GetOption<float>("Salvage.Crafted.ReturnRatio", 0.25f),
            0.0f, 1.0f);
        sConf.CraftedMatchRecipes = sConfigMgr->GetOption<bool>("Salvage.Crafted.MatchRecipeProducts", true);
        sConf.ExcludeTokenVendorItems = sConfigMgr->GetOption<bool>("Salvage.ExcludeTokenVendorItems", true);
        sConf.ExcludeRepeatableQuestRewards = sConfigMgr->GetOption<bool>("Salvage.ExcludeRepeatableQuestRewards",
            true);

        std::vector<uint32> const skills = LoadUIntList("Salvage.TierMinSkill", DEFAULT_TIER_MIN_SKILL, MAX_TIER);
        std::copy(skills.begin(), skills.end(), sConf.TierMinSkill.begin());
    }

    void LoadVendorItems()
    {
        sMoneyVendorItems.clear();
        sTokenVendorItems.clear();

        auto add = [](uint32 item, uint32 extendedCost)
        {
            (extendedCost ? sTokenVendorItems : sMoneyVendorItems).insert(item);
        };

        // Reference vendor lists (negative item) are rows of npc_vendor themselves, so their items are here too.
        if (QueryResult result = WorldDatabase.Query("SELECT DISTINCT `item`, `ExtendedCost` FROM `npc_vendor` "
            "WHERE `item` > 0"))
        {
            do
            {
                Field* fields = result->Fetch();
                add(uint32(fields[0].Get<int32>()), fields[1].Get<uint32>());
            } while (result->NextRow());
        }

        if (QueryResult result = WorldDatabase.Query("SELECT DISTINCT `item`, `ExtendedCost` "
            "FROM `game_event_npc_vendor`"))
        {
            do
            {
                Field* fields = result->Fetch();
                add(fields[0].Get<uint32>(), fields[1].Get<uint32>());
            } while (result->NextRow());
        }
    }

    void LoadRepeatableQuestRewards()
    {
        sRepeatableQuestRewards.clear();

        for (auto const& [id, quest] : sObjectMgr->GetQuestTemplates())
        {
            if (!quest->IsRepeatable() && !quest->IsDailyOrWeekly() && !quest->IsMonthly())
                continue;

            for (uint32 item : quest->RewardItemId)
                if (item)
                    sRepeatableQuestRewards.insert(item);

            for (uint32 item : quest->RewardChoiceItemId)
                if (item)
                    sRepeatableQuestRewards.insert(item);
        }
    }

    bool IsCraftingProfessionSpell(uint32 spellId)
    {
        SkillLineAbilityMapBounds bounds = sSpellMgr->GetSkillLineAbilityMapBounds(spellId);
        for (auto itr = bounds.first; itr != bounds.second; ++itr)
            if (SkillLineEntry const* skill = sSkillLineStore.LookupEntry(itr->second->SkillLine))
                if (skill->categoryId == SKILL_CATEGORY_PROFESSION || skill->categoryId == SKILL_CATEGORY_SECONDARY)
                    return true;

        return false;
    }

    // Every weapon / armor piece a profession spell creates, with the smallest "main reagent" count over its
    // recipes. Main reagent = the reagent with the largest count (bars, leather, cloth), ignoring reagents a
    // vendor sells for money (thread, flux, vials), so cheap vendor goods never define the cap.
    // Needs LoadVendorItems() first.
    void LoadRecipeProducts()
    {
        sRecipeMainReagent.clear();

        for (uint32 id = 0; id < sSpellMgr->GetSpellInfoStoreSize(); ++id)
        {
            SpellInfo const* spellInfo = sSpellMgr->GetSpellInfo(id);
            if (!spellInfo || !IsCraftingProfessionSpell(id))
                continue;

            uint32 mainReagent = 0;
            for (uint8 i = 0; i < MAX_SPELL_REAGENTS; ++i)
                if (spellInfo->Reagent[i] > 0 && !sMoneyVendorItems.count(uint32(spellInfo->Reagent[i])))
                    mainReagent = std::max(mainReagent, spellInfo->ReagentCount[i]);

            for (SpellEffectInfo const& effect : spellInfo->Effects)
            {
                if ((effect.Effect != SPELL_EFFECT_CREATE_ITEM && effect.Effect != SPELL_EFFECT_CREATE_ITEM_2) ||
                    !effect.ItemType)
                    continue;

                ItemTemplate const* proto = sObjectMgr->GetItemTemplate(effect.ItemType);
                if (!proto || (proto->Class != ITEM_CLASS_WEAPON && proto->Class != ITEM_CLASS_ARMOR))
                    continue;

                uint32 const created = uint32(std::max(1, effect.BasePoints + 1));
                uint32 const perItem = mainReagent / created;

                auto itr = sRecipeMainReagent.find(effect.ItemType);
                if (itr == sRecipeMainReagent.end())
                    sRecipeMainReagent[effect.ItemType] = perItem;
                else
                    itr->second = std::min(itr->second, perItem);
            }
        }
    }

    // Rare pools = the GroupId 1 rows of the Miner's, Skinner's and Tailor's crates, weighted by Chance.
    void LoadRarePools()
    {
        for (auto& family : sRarePools)
            for (auto& pool : family)
                pool.clear();

        QueryResult result = WorldDatabase.Query("SELECT `Entry`, `Item`, `Chance` FROM `item_loot_template` "
            "WHERE `Entry` BETWEEN {} AND {} AND `GroupId` = 1 AND `Reference` = 0 AND `Chance` > 0",
            CRATE_ENTRY_BASE + 1, CRATE_ENTRY_BASE + (MAX_CRATE_FAMILY - 1) * 10 + MAX_TIER);
        if (!result)
        {
            LOG_WARN("module", "mod-salvage: no crate rare pools in `item_loot_template`, salvage rolls no rares.");
            return;
        }

        uint32 count = 0;
        do
        {
            Field* fields = result->Fetch();
            uint32 const offset = fields[0].Get<uint32>() - CRATE_ENTRY_BASE;
            uint32 const family = offset / 10;
            uint32 const tier = offset % 10;
            uint32 const item = fields[1].Get<uint32>();
            if (family >= MAX_CRATE_FAMILY || !tier || tier > MAX_TIER || !sObjectMgr->GetItemTemplate(item))
                continue;

            sRarePools[family][tier - 1].push_back({ item, fields[2].Get<float>() });
            ++count;
        } while (result->NextRow());

        LOG_INFO("module", "mod-salvage: loaded {} crate rare pool entries.", count);
    }

    void CheckMaterials()
    {
        for (auto const& profession : BASE_MATERIALS)
            for (MaterialList const& list : profession)
                for (uint32 entry : list)
                    if (entry && !sObjectMgr->GetItemTemplate(entry))
                        LOG_ERROR("module", "mod-salvage: base material {} does not exist.", entry);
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

    // Same exclusions as mod-item-enhancements' IsGloballyExcluded, so kits and salvage agree on what gear is.
    bool IsGloballyExcluded(ItemTemplate const* proto)
    {
        if (proto->Class != ITEM_CLASS_WEAPON && proto->Class != ITEM_CLASS_ARMOR)
            return true;

        if (proto->InventoryType == INVTYPE_BODY || proto->InventoryType == INVTYPE_TABARD)
            return true;

        if (proto->Class == ITEM_CLASS_WEAPON && (proto->SubClass == ITEM_SUBCLASS_WEAPON_FISHING_POLE ||
            proto->SubClass == ITEM_SUBCLASS_WEAPON_MISC))
            return true;

        if (proto->Quality == ITEM_QUALITY_HEIRLOOM || proto->ScalingStatDistribution)
            return true;

        return !HasScalableStats(proto);
    }

    // Kit lines of mod-item-enhancements: Blacksmithing = Honing (metal melee weapons) + Plating (mail, plate)
    // + shields, Leatherworking = Tanning, Tailoring = Stitching, Engineering = Tinker + crossbows.
    bool IsProfessionTarget(ItemTemplate const* proto, uint8 profession)
    {
        bool const weapon = proto->Class == ITEM_CLASS_WEAPON;
        bool const armor = proto->Class == ITEM_CLASS_ARMOR;

        switch (profession)
        {
            case PROF_BLACKSMITHING:
                if (armor)
                    return proto->SubClass == ITEM_SUBCLASS_ARMOR_MAIL ||
                        proto->SubClass == ITEM_SUBCLASS_ARMOR_PLATE || proto->SubClass == ITEM_SUBCLASS_ARMOR_SHIELD;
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
            case PROF_LEATHERWORKING:
                return armor && (proto->SubClass == ITEM_SUBCLASS_ARMOR_LEATHER ||
                    proto->SubClass == ITEM_SUBCLASS_ARMOR_MAIL);
            case PROF_TAILORING:
                return armor && proto->SubClass == ITEM_SUBCLASS_ARMOR_CLOTH;
            case PROF_ENGINEERING:
                return (weapon && (proto->SubClass == ITEM_SUBCLASS_WEAPON_GUN ||
                    proto->SubClass == ITEM_SUBCLASS_WEAPON_CROSSBOW)) || proto->RequiredSkill == SKILL_ENGINEERING;
            default:
                return false;
        }
    }

    uint8 GetTierForLevel(uint32 level)
    {
        for (uint8 i = 0; i < TIER_MAX_LEVEL.size(); ++i)
            if (level <= TIER_MAX_LEVEL[i])
                return i + 1;

        return MAX_TIER;
    }

    // Tier from the item's level band: RequiredLevel, or for items without a level requirement the ItemLevel
    // mapped per expansion (ItemLevel <= 65 by the level bands but at most T5, 66-115 T6, above T7).
    uint8 GetItemTier(ItemTemplate const* proto)
    {
        if (proto->RequiredLevel)
            return GetTierForLevel(proto->RequiredLevel);

        if (proto->ItemLevel <= CLASSIC_MAX_ITEM_LEVEL)
            return std::min<uint8>(GetTierForLevel(proto->ItemLevel), 5);

        return proto->ItemLevel <= TBC_MAX_ITEM_LEVEL ? 6 : MAX_TIER;
    }

    bool IsLargeItem(ItemTemplate const* proto)
    {
        switch (proto->InventoryType)
        {
            case INVTYPE_2HWEAPON:
            case INVTYPE_CHEST:
            case INVTYPE_ROBE:
            case INVTYPE_LEGS:
                return true;
            default:
                return false;
        }
    }

    std::string ItemLink(uint32 entry)
    {
        ItemTemplate const* proto = sObjectMgr->GetItemTemplate(entry);
        if (!proto)
            return Acore::StringFormat("item {}", entry);

        uint32 const color = ItemQualityColors[std::min<uint32>(proto->Quality, MAX_ITEM_QUALITY - 1)];
        return Acore::StringFormat("|c{:08x}|Hitem:{}:0:0:0:0:0:0:0:0|h[{}]|h|r", color, entry, proto->Name1);
    }

    struct SalvagePlan
    {
        uint8 Tier = 0;
        CountRange Count;
        float RareChance = 0.0f; // 0 when the pool is empty or the item is crafted
    };

    // Worst case of the roll: every listed material of the tier takes all Count.Max units, plus one new slot for
    // a rare. The salvaged item's own slot counts as free (it is always in the backpack or a normal bag).
    bool HasSpaceForWorstCase(Player* player, MaterialList const& materials, uint32 count, bool rare)
    {
        uint32 newSlots = rare ? 1 : 0;
        for (uint32 entry : materials)
        {
            ItemTemplate const* proto = entry ? sObjectMgr->GetItemTemplate(entry) : nullptr;
            if (!proto)
                continue;

            ItemPosCountVec dest;
            uint32 noSpace = 0;
            InventoryResult const result = player->CanStoreNewItem(NULL_BAG, NULL_SLOT, dest, entry, count, &noSpace);
            if (result != EQUIP_ERR_OK && result != EQUIP_ERR_INVENTORY_FULL)
                return false;

            for (ItemPosCount const& pos : dest)
                if (!player->GetItemByPos(pos.pos))
                    ++newSlots;

            if (result == EQUIP_ERR_INVENTORY_FULL)
            {
                uint32 const stack = std::max<uint32>(1, proto->GetMaxStackSize());
                uint32 const missing = noSpace ? noSpace : count;
                newSlots += (missing + stack - 1) / stack;
            }
        }

        return newSlots <= player->GetFreeInventorySpace() + 1;
    }

    // Checks one salvage, bag space included. On failure fills `error` with a player-facing reason.
    SpellCastResult ValidateSalvage(Player* player, uint8 profession, Item const* item, SalvagePlan& plan,
        std::string& error)
    {
        ProfessionInfo const& info = PROFESSIONS[profession];

        if (!item)
        {
            error = "Select the item to salvage.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (item->GetOwnerGUID() != player->GetGUID())
        {
            error = "You can only salvage your own items.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (item->IsEquipped() || !Player::IsInventoryPos(item->GetPos()))
        {
            error = "The item must be in your bags (not equipped, not in the bank).";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (item->IsInTrade())
        {
            error = "Take the item out of the trade window first.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (item->GetCount() > 1)
        {
            error = "Stacked items cannot be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        ItemTemplate const* proto = item->GetTemplate();
        if (!proto || IsGloballyExcluded(proto))
        {
            error = "Only weapons and armor can be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (proto->Quality < ITEM_QUALITY_NORMAL)
        {
            error = "Poor quality items cannot be salvaged. Sell them to a vendor.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (proto->Quality > MAX_SALVAGE_QUALITY)
        {
            error = "Legendary and artifact items cannot be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (proto->HasFlag(ITEM_FLAG_CONJURED) || proto->Duration || proto->Bonding == BIND_QUEST_ITEM ||
            proto->Bonding == BIND_QUEST_ITEM1 || proto->StartQuest)
        {
            error = "Quest, conjured and temporary items cannot be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (item->IsRefundable())
        {
            error = "This item can still be refunded. Return it to the vendor instead.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        // Engineering-only gear takes Salvage Parts and nothing else (same rule as Tinker kits).
        if (proto->RequiredSkill == SKILL_ENGINEERING && profession != PROF_ENGINEERING)
        {
            error = "Engineering gear can only be broken down with Salvage Parts.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (!IsProfessionTarget(proto, profession))
        {
            error = Acore::StringFormat("{} works on {}.", info.SpellName, info.Targets);
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (sMoneyVendorItems.count(proto->ItemId) ||
            (sConf.ExcludeTokenVendorItems && sTokenVendorItems.count(proto->ItemId)))
        {
            error = "Items sold by vendors cannot be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (sConf.ExcludeRepeatableQuestRewards && sRepeatableQuestRewards.count(proto->ItemId))
        {
            error = "Rewards of repeatable, daily and weekly quests cannot be salvaged.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        plan.Tier = GetItemTier(proto);
        uint32 const needed = sConf.TierMinSkill[plan.Tier - 1];
        uint32 const skill = player->GetPureSkillValue(info.Skill);
        if (skill < needed)
        {
            error = Acore::StringFormat("Salvaging tier {} items needs {} {} (you have {}).", plan.Tier, info.Name,
                needed, skill);
            return SPELL_FAILED_LOW_CASTLEVEL;
        }

        plan.Count = sConf.Count[proto->Quality];
        if (IsLargeItem(proto))
        {
            plan.Count.Min += sConf.LargeItemBonus;
            plan.Count.Max += sConf.LargeItemBonus;
        }

        bool const poolEmpty = sRarePools[info.CrateFamily][plan.Tier - 1].empty();
        plan.RareChance = poolEmpty ? 0.0f : sConf.RareChance[proto->Quality];

        // Crafted: signed by a player, or (by default) the product of a known profession recipe.
        auto recipe = sRecipeMainReagent.find(proto->ItemId);
        bool const signedByPlayer = !item->GetGuidValue(ITEM_FIELD_CREATOR).IsEmpty();
        if (signedByPlayer || (sConf.CraftedMatchRecipes && recipe != sRecipeMainReagent.end()))
        {
            if (recipe == sRecipeMainReagent.end())
            {
                error = "This item was made by a spell that is not a known recipe and cannot be salvaged.";
                return SPELL_FAILED_BAD_TARGETS;
            }

            uint32 const cap = uint32(std::floor(float(recipe->second) * sConf.CraftedReturnRatio + 0.0001f));
            if (!cap)
            {
                error = Acore::StringFormat("Crafted items return at most {}% of their recipe's main reagent ({}), "
                    "which rounds down to nothing for this item.",
                    int32(std::lround(sConf.CraftedReturnRatio * 100.0f)), recipe->second);
                return SPELL_FAILED_BAD_TARGETS;
            }

            plan.Count.Min = std::min(plan.Count.Min, cap);
            plan.Count.Max = std::min(plan.Count.Max, cap);
            plan.RareChance = 0.0f;
        }

        if (!plan.Count.Max)
        {
            error = "This item would return nothing.";
            return SPELL_FAILED_BAD_TARGETS;
        }

        if (!HasSpaceForWorstCase(player, BASE_MATERIALS[profession][plan.Tier - 1], plan.Count.Max,
            plan.RareChance > 0.0f))
        {
            // No spell error reads "bags full"; the client's red "Inventory is full." says it instead.
            error = "Not enough bag space for the materials this item could give.";
            player->SendEquipError(EQUIP_ERR_INVENTORY_FULL, nullptr);
            return SPELL_FAILED_DONT_REPORT;
        }

        return SPELL_CAST_OK;
    }

    uint32 RollRare(uint8 profession, uint8 tier)
    {
        std::vector<RareEntry> const& pool = sRarePools[PROFESSIONS[profession].CrateFamily][tier - 1];
        float total = 0.0f;
        for (RareEntry const& entry : pool)
            total += entry.Weight;

        if (total <= 0.0f)
            return 0;

        float roll = frand(0.0f, total);
        for (RareEntry const& entry : pool)
        {
            if (roll < entry.Weight)
                return entry.Item;
            roll -= entry.Weight;
        }

        return pool.back().Item;
    }

    // Sends materials that did not fit by Postmaster mail, inside the caller's transaction.
    void MailOverflow(Player* player, std::map<uint32, uint32> const& overflow, CharacterDatabaseTransaction trans)
    {
        std::vector<Item*> items;
        for (auto const& [entry, amount] : overflow)
        {
            ItemTemplate const* proto = sObjectMgr->GetItemTemplate(entry);
            if (!proto)
                continue;

            uint32 left = amount;
            uint32 const stack = std::max<uint32>(1, proto->GetMaxStackSize());
            while (left)
            {
                uint32 const count = std::min(left, stack);
                if (Item* item = Item::CreateItem(entry, count, player))
                {
                    item->SaveToDB(trans);
                    items.push_back(item);
                }
                left -= count;
            }
        }

        for (std::size_t i = 0; i < items.size(); i += MAX_MAIL_ITEMS)
        {
            MailDraft draft("Salvaged materials", "These materials did not fit in your bags.");
            for (std::size_t j = i; j < items.size() && j < i + MAX_MAIL_ITEMS; ++j)
                draft.AddItem(items[j]);

            draft.SendMailTo(trans, MailReceiver(player, player->GetGUID().GetCounter()),
                MailSender(MAIL_CREATURE, POSTMASTER_ENTRY));
        }
    }

    int8 GetProfession(uint32 spellId)
    {
        for (uint8 i = 0; i < MAX_SALVAGE_PROF; ++i)
            if (PROFESSIONS[i].SpellId == spellId)
                return int8(i);

        return -1;
    }
}

class spell_salvage : public SpellScript
{
    PrepareSpellScript(spell_salvage);

    SpellCastResult CheckCast()
    {
        Player* player = GetCaster()->ToPlayer();
        int8 const profession = GetProfession(GetSpellInfo()->Id);
        if (!player || profession < 0)
            return SPELL_FAILED_BAD_TARGETS;

        if (!sConf.Enable || !sConf.ProfessionEnable[profession])
        {
            ChatHandler(player->GetSession()).SendSysMessage("Salvage is disabled.");
            return SPELL_FAILED_DONT_REPORT;
        }

        SalvagePlan plan;
        std::string error;
        SpellCastResult const result = ValidateSalvage(player, uint8(profession), GetExplTargetItem(), plan, error);
        if (result != SPELL_CAST_OK)
            ChatHandler(player->GetSession()).SendSysMessage(error);

        return result;
    }

    void HandleSalvage(SpellEffIndex effIndex)
    {
        PreventHitDefaultEffect(effIndex);

        Player* player = GetCaster()->ToPlayer();
        Item* item = GetExplTargetItem();
        int8 const profession = GetProfession(GetSpellInfo()->Id);
        if (!player || !item || profession < 0 || !sConf.Enable || !sConf.ProfessionEnable[profession])
            return;

        ChatHandler chat(player->GetSession());

        // CheckCast already ran when the cast finished; this only guards against a change in between. It runs
        // before the roll, so no outcome can be refused once known.
        SalvagePlan plan;
        std::string error;
        if (ValidateSalvage(player, uint8(profession), item, plan, error) != SPELL_CAST_OK)
        {
            chat.SendSysMessage(error);
            return;
        }

        std::map<uint32, uint32> outputs;
        MaterialList const& materials = BASE_MATERIALS[profession][plan.Tier - 1];
        uint32 const count = urand(plan.Count.Min, plan.Count.Max);
        for (uint32 i = 0; i < count; ++i)
            ++outputs[materials[1] && urand(0, 1) ? materials[1] : materials[0]];

        if (plan.RareChance > 0.0f && roll_chance_f(plan.RareChance))
            if (uint32 rare = RollRare(uint8(profession), plan.Tier))
                ++outputs[rare];

        if (outputs.empty())
            return;

        std::string const salvaged = ItemLink(item->GetEntry());
        player->DestroyItem(item->GetBagSlot(), item->GetSlot(), true);
        // The spell still holds the item pointer, and the save below deletes the item: resolve the target
        // again from its guid so nothing can reach the freed item.
        GetSpell()->m_targets.Update(GetCaster());

        std::string received;
        std::map<uint32, uint32> overflow;
        for (auto const& [entry, amount] : outputs)
        {
            received += Acore::StringFormat("{}{}x {}", received.empty() ? "" : ", ", amount, ItemLink(entry));

            // Partial fit (INVENTORY_FULL with no_space_count) still fills `dest` with what fits.
            uint32 noSpace = 0;
            ItemPosCountVec dest;
            InventoryResult const result = player->CanStoreNewItem(NULL_BAG, NULL_SLOT, dest, entry, amount, &noSpace);
            uint32 fits = 0;
            if (result == EQUIP_ERR_OK || result == EQUIP_ERR_INVENTORY_FULL)
                for (ItemPosCount const& pos : dest)
                    fits += pos.count;
            fits = std::min(fits, amount);

            if (fits && !dest.empty())
                if (Item* stored = player->StoreNewItem(dest, entry, true))
                    player->SendNewItem(stored, fits, true, false);

            if (fits < amount)
                overflow[entry] = amount - fits;
        }

        // Item removal, stored materials and mailed overflow are saved (or lost) together.
        CharacterDatabaseTransaction trans = CharacterDatabase.BeginTransaction();
        player->SaveInventoryAndGoldToDB(trans);
        if (!overflow.empty())
            MailOverflow(player, overflow, trans);
        CharacterDatabase.CommitTransaction(trans);

        chat.PSendSysMessage("You salvage {}: {}.", salvaged, received);
        if (!overflow.empty())
            chat.SendSysMessage("Some materials did not fit in your bags and were sent to your mailbox.");
    }

    void Register() override
    {
        OnCheckCast += SpellCheckCastFn(spell_salvage::CheckCast);
        OnEffectHit += SpellEffectFn(spell_salvage::HandleSalvage, EFFECT_0, SPELL_EFFECT_DUMMY);
    }
};

class mod_salvage_world : public WorldScript
{
public:
    mod_salvage_world() :
        WorldScript("mod_salvage_world", { WORLDHOOK_ON_AFTER_CONFIG_LOAD, WORLDHOOK_ON_BEFORE_WORLD_INITIALIZED })
    {
    }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        LoadConfig();
    }

    // Runs after item templates, quests, spells, vendors and loot are loaded and before the realm accepts
    // logins. These caches are not rebuilt by .reload commands; restart the worldserver after changing them.
    void OnBeforeWorldInitialized() override
    {
        CheckMaterials();
        LoadVendorItems();
        LoadRepeatableQuestRewards();
        LoadRecipeProducts();
        LoadRarePools();
        LOG_INFO("module", "mod-salvage: excluded {} money-vendor, {} token-vendor and {} repeatable-quest items; "
            "{} craftable gear entries capped.", sMoneyVendorItems.size(), sTokenVendorItems.size(),
            sRepeatableQuestRewards.size(), sRecipeMainReagent.size());
    }
};

void AddSC_mod_salvage()
{
    RegisterSpellScript(spell_salvage);
    new mod_salvage_world();
}
