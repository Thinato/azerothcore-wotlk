-- ArtisanCraft: frame-free logic (trade skill scan, grouping, search, gear planner). Exercised by the offline
-- harness in apps/addons/tools/harness.lua.
local AC = ArtisanCraft
local Data = AC.Data
local L = {}
AC.Logic = L

-- InventoryType -> item slot label (recipe list "Item slot" grouping and the gear planner).
L.INVTYPE_SLOT = {
    [1] = "Head", [2] = "Ring and neck", [3] = "Shoulder", [5] = "Chest", [20] = "Chest", [6] = "Waist",
    [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring and neck", [12] = "Trinket",
    [13] = "Main hand", [21] = "Main hand", [17] = "Two-hand", [14] = "Shield and off-hand",
    [22] = "Shield and off-hand", [23] = "Shield and off-hand", [16] = "Back", [15] = "Ranged and relic",
    [25] = "Ranged and relic", [26] = "Ranged and relic", [28] = "Ranged and relic",
}
L.PLANNER_SLOTS = {
    { group = "Armor", slots = { "Head", "Shoulder", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Back" } },
    { group = "Weapons and more", slots = { "Main hand", "Two-hand", "Shield and off-hand", "Ranged and relic",
        "Ring and neck", "Trinket" } },
}
-- Equipped inventory slots compared by "Only upgrades".
L.INVTYPE_EQUIP = {
    [1] = { 1 }, [2] = { 2 }, [3] = { 3 }, [5] = { 5 }, [20] = { 5 }, [6] = { 6 }, [7] = { 7 }, [8] = { 8 },
    [9] = { 9 }, [10] = { 10 }, [11] = { 11, 12 }, [12] = { 13, 14 }, [16] = { 15 }, [13] = { 16 }, [21] = { 16 },
    [17] = { 16 }, [14] = { 17 }, [22] = { 17 }, [23] = { 17 }, [15] = { 18 }, [25] = { 18 }, [26] = { 18 },
    [28] = { 18 },
}

-- Highest armor subclass per class (1 cloth, 2 leather, 3 mail, 4 plate); level 40 upgrades.
local ARMOR = {
    WARRIOR = { 3, 4 }, PALADIN = { 3, 4 }, DEATHKNIGHT = { 4, 4 }, HUNTER = { 2, 3 }, SHAMAN = { 2, 3 },
    ROGUE = { 2, 2 }, DRUID = { 2, 2 }, MAGE = { 1, 1 }, PRIEST = { 1, 1 }, WARLOCK = { 1, 1 },
}
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9, DEATHKNIGHT = 10 }
local function set(...)
    local t = {}
    for i = 1, select("#", ...) do t[select(i, ...)] = true end
    return t
end
-- Weapon subclass -> classes that can use it.
local WEAPON = {
    [0] = set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "SHAMAN", "DEATHKNIGHT"),
    [1] = set("WARRIOR", "PALADIN", "HUNTER", "SHAMAN", "DEATHKNIGHT"),
    [2] = set("WARRIOR", "HUNTER", "ROGUE"),
    [3] = set("WARRIOR", "HUNTER", "ROGUE"),
    [4] = set("WARRIOR", "PALADIN", "ROGUE", "PRIEST", "SHAMAN", "DRUID", "DEATHKNIGHT"),
    [5] = set("WARRIOR", "PALADIN", "SHAMAN", "DRUID", "DEATHKNIGHT"),
    [6] = set("WARRIOR", "PALADIN", "HUNTER", "DRUID", "DEATHKNIGHT"),
    [7] = set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "MAGE", "WARLOCK", "DEATHKNIGHT"),
    [8] = set("WARRIOR", "PALADIN", "HUNTER", "DEATHKNIGHT"),
    [10] = set("WARRIOR", "HUNTER", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"),
    [13] = set("WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "DRUID"),
    [15] = set("WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"),
    [16] = set("WARRIOR", "HUNTER", "ROGUE"),
    [18] = set("WARRIOR", "HUNTER", "ROGUE"),
    [19] = set("PRIEST", "MAGE", "WARLOCK"),
}
local ARMOR_NAMES = { "cloth", "leather", "mail", "plate" }

function L.ArmorRange(classToken, level)
    local a = ARMOR[classToken] or { 4, 4 }
    local top = (level or 1) >= 40 and a[2] or a[1]
    if top == 1 then return "cloth only" end
    return "cloth to " .. ARMOR_NAMES[top]
end

-- Can this class wear / wield the item (class 2 weapon, class 4 armor)?
function L.CanWear(classToken, level, it)
    if not it then return false end
    if it.class == 4 then
        local sub = it.subclass
        if sub == 0 or it.invType == 16 then return true end          -- misc, cloaks
        if sub >= 1 and sub <= 4 then
            local a = ARMOR[classToken] or { 4, 4 }
            return sub <= ((level or 1) >= 40 and a[2] or a[1])
        end
        if sub == 6 then return SHIELD[classToken] or false end
        if sub >= 7 and sub <= 10 then return RELIC[classToken] == sub end
        return false
    elseif it.class == 2 then
        local w = WEAPON[it.subclass]
        if not w then return true end
        return w[classToken] or false
    end
    return false
end

-- Required level of an item; crafted TBC/WotLK gear often has none, so estimate it from the item level.
function L.ItemLevelReq(it)
    if it.reqLevel and it.reqLevel > 0 then return it.reqLevel end
    local ilvl = it.ilvl or 1
    if ilvl <= 65 then return math.max(1, ilvl - 5) end
    if ilvl <= 115 then return math.min(70, 58 + math.floor((ilvl - 65) * 12 / 50)) end
    if ilvl <= 200 then return math.min(80, 68 + math.floor((ilvl - 115) * 12 / 85)) end
    return 80
end

-- Primary profession slots: unlocked count and the level of the next unlock.
function L.SlotInfo(level)
    local slots, nextLevel = 0, nil
    for _, s in ipairs(AC.SLOT_SCHEDULE) do
        if level >= s[1] then slots = s[2] elseif not nextLevel then nextLevel = s[1] end
    end
    return slots, nextLevel
end

-- Milestone gate text for the header: gates every 100 skill (mod-milestone-gates); the expansion clamp holds the
-- max at 350 below level 58 and at 700 below level 68.
function L.NextGate(rank, maxRank, level)
    rank, maxRank, level = rank or 0, maxRank or 0, level or 1
    if rank >= 1000 then return "Mastery" end
    if maxRank > 0 and rank >= maxRank and maxRank % 100 == 0 then
        return maxRank .. " · gate quest at your trainer"
    end
    local gate = (math.floor(rank / 100) + 1) * 100
    if gate > maxRank and maxRank == 350 and level < 58 then return "350 cap · level 58 lifts it" end
    if gate > maxRank and maxRank == 700 and level < 68 then return "700 cap · level 68 lifts it" end
    return gate .. " · gate quest"
end

-- Rank label of a skill max.
function L.RankName(maxRank)
    if maxRank <= 75 then return "Apprentice" end
    if maxRank <= 150 then return "Journeyman" end
    if maxRank <= 225 then return "Expert" end
    if maxRank <= 300 then return "Artisan" end
    if maxRank <= 375 then return "Master" end
    if maxRank <= 450 then return "Grand Master" end
    return "Grand Master+"
end

------------------------------------------------------------------------------------------------------------
-- Trade skill scan. `api` defaults to the game globals; the harness passes fakes.
------------------------------------------------------------------------------------------------------------
local function G(api, name) return (api and api[name]) or _G[name] end

function L.ScanTradeSkill(api)
    local entries = {}
    local num = G(api, "GetNumTradeSkills")() or 0
    local category = ""
    for i = 1, num do
        local name, kind, numAvailable = G(api, "GetTradeSkillInfo")(i)
        if kind == "header" then
            category = name or ""
        elseif name then
            local e = {
                index = i, name = name, difficulty = kind, numAvailable = numAvailable or 0, category = category,
                spell = AC.SpellFromLink(G(api, "GetTradeSkillRecipeLink")(i)),
                icon = G(api, "GetTradeSkillIcon")(i),
                itemLink = G(api, "GetTradeSkillItemLink")(i),
                reagentNames = {},
            }
            e.record = Data.Recipe(e.spell)
            local nr = G(api, "GetTradeSkillNumReagents")(i) or 0
            for j = 1, nr do
                local rname = G(api, "GetTradeSkillReagentInfo")(i, j)
                if rname then e.reagentNames[#e.reagentNames + 1] = rname:lower() end
            end
            entries[#entries + 1] = e
        end
    end
    return entries
end

-- Skill line of the open trade skill: majority of the recipes' RecipeDB skill lines, else by name.
function L.DetectSkill(entries, name)
    local votes, best, bestN = {}, nil, 0
    for _, e in ipairs(entries) do
        local r = e.record
        if r then
            votes[r.skill] = (votes[r.skill] or 0) + 1
            if votes[r.skill] > bestN then best, bestN = r.skill, votes[r.skill] end
        end
    end
    if best then return best end
    if name then
        for skill in pairs(Data.Skills()) do
            if Data.SkillName(skill) == name then return skill end
        end
    end
    return nil
end

function L.SlotOf(e)
    local r = e.record
    local it = r and Data.Item(r.item)
    if it then return L.INVTYPE_SLOT[it.invType] or (it.class == 2 and "Weapons" or "Not equippable") end
    if e.itemLink and GetItemInfo then
        local equipLoc = select(9, GetItemInfo(e.itemLink))
        if equipLoc and equipLoc ~= "" then return _G[equipLoc] or equipLoc end
    end
    return "Not equippable"
end

function L.Matches(e, text)
    if not text or text == "" then return true end
    text = text:lower()
    if e.name:lower():find(text, 1, true) then return true end
    for _, rn in ipairs(e.reagentNames) do
        if rn:find(text, 1, true) then return true end
    end
    return false
end

-- Build the visible list: { {header=true, label, count}, entry, entry, ... }.
-- opts: groupBy ("source"|"category"|"slot"), search, haveFirst, skillOnly, kitsOnly
function L.BuildList(entries, opts)
    opts = opts or {}
    local order, groups = {}, {}
    local fixed = opts.groupBy == "source" and AC.SOURCE_GROUPS or nil
    if fixed then
        for _, g in ipairs(fixed) do order[#order + 1] = g; groups[g] = {} end
    end
    for _, e in ipairs(entries) do
        local keep = L.Matches(e, opts.search)
        if keep and opts.skillOnly and e.difficulty == "trivial" then keep = false end
        if keep and opts.kitsOnly and not Data.IsUpgradeKit(e.record) then keep = false end
        if keep then
            local key
            if opts.groupBy == "category" then key = e.category ~= "" and e.category or "Other"
            elseif opts.groupBy == "slot" then key = L.SlotOf(e)
            else key = Data.SourceGroup(e.record) end
            if not groups[key] then order[#order + 1] = key; groups[key] = {} end
            local g = groups[key]
            g[#g + 1] = e
        end
    end
    local out = {}
    for _, key in ipairs(order) do
        local g = groups[key]
        if #g > 0 then
            if opts.haveFirst then
                -- stable: craftable first, original order otherwise
                local pos = {}
                for i, e in ipairs(g) do pos[e] = i end
                table.sort(g, function(a, b)
                    local ca, cb = a.numAvailable > 0, b.numAvailable > 0
                    if ca ~= cb then return ca end
                    return pos[a] < pos[b]
                end)
            end
            out[#out + 1] = { header = true, label = key, count = #g }
            for _, e in ipairs(g) do out[#out + 1] = e end
        end
    end
    return out
end

------------------------------------------------------------------------------------------------------------
-- Gear planner.
-- ctx: { class = "WARRIOR", level = 20, window = 5, skills = {[skill] = rank}, known = {[skill] = {[spell]=true}},
--        equipped = {[invSlot] = ilvl or false}, onlyUpgrades, onlyMine }
------------------------------------------------------------------------------------------------------------
L.STATUS_KNOWN, L.STATUS_LOW, L.STATUS_RECIPE, L.STATUS_NOPROF = 1, 2, 3, 4

function L.Status(r, ctx)
    local rank = ctx.skills[r.skill]
    if not rank then return L.STATUS_NOPROF, "Profession not learned" end
    local known = ctx.known[r.skill]
    if known and known[r.spell] then return L.STATUS_KNOWN, "Known · can craft" end
    if rank < r.req then return L.STATUS_LOW, "Skill too low (" .. rank .. ")" end
    return L.STATUS_RECIPE, "Recipe needed"
end

-- Item level of what is worn for an item's inventory type (lowest of rings / trinkets); nil = empty slot.
function L.EquippedLevel(invType, ctx)
    local slots = L.INVTYPE_EQUIP[invType]
    if not slots then return nil end
    local low
    for _, s in ipairs(slots) do
        local v = ctx.equipped[s]
        if not v then return nil end
        if not low or v < low then low = v end
    end
    return low
end

local function byStatus(a, b)
    if a.status ~= b.status then return a.status < b.status end
    if a.item.ilvl ~= b.item.ilvl then return a.item.ilvl > b.item.ilvl end
    return a.item.id < b.item.id
end

-- Planner rows of every slot in one pass: { [slot label] = rows }, each sorted by status, then item level
-- (highest first).
function L.PlannerBuckets(ctx)
    local buckets, seen = {}, {}
    local lo, hi = ctx.level - (ctx.window or 5), ctx.level + (ctx.window or 5)
    for skill, list in pairs(Data.AllSkills()) do
        if not ctx.onlyMine or ctx.skills[skill] then
            for _, r in ipairs(list) do
                local it = r.item > 0 and Data.Item(r.item)
                local slot = it and L.INVTYPE_SLOT[it.invType]
                if slot and not seen[r.item] and L.CanWear(ctx.class, ctx.level, it) then
                    local req = L.ItemLevelReq(it)
                    if req >= lo and req <= hi then
                        local worn = L.EquippedLevel(it.invType, ctx)
                        if not ctx.onlyUpgrades or not worn or it.ilvl > worn then
                            seen[r.item] = true
                            local st, label = L.Status(r, ctx)
                            local rows = buckets[slot]
                            if not rows then rows = {}; buckets[slot] = rows end
                            rows[#rows + 1] = { recipe = r, item = it, status = st, statusLabel = label, worn = worn,
                                reqLevel = req }
                        end
                    end
                end
            end
        end
    end
    for _, rows in pairs(buckets) do table.sort(rows, byStatus) end
    return buckets
end

function L.PlannerRows(slot, ctx)
    return L.PlannerBuckets(ctx)[slot] or {}
end

-- Bottom cards: best known craftable row, and a BoE row from a profession the player lacks.
function L.PlannerCards(rows)
    local best, boe
    for _, row in ipairs(rows) do
        if row.status == L.STATUS_KNOWN and (not best or row.item.ilvl > best.item.ilvl) then best = row end
        if row.status == L.STATUS_NOPROF and row.item.bind ~= 1 and not boe then boe = row end
    end
    return best, boe
end
