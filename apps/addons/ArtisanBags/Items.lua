-- ArtisanBags: item data, categories, bag scanning and the filtered grid view.
-- ScanPositions is the only function here that reads the WoW API; Categorize and BuildView are pure.

local ns = ArtisanBags

-- Item class names. GetItemInfo returns localized names; GetAuctionItemClasses lists them in this order
-- on a 3.3.5 client. The enUS names are always accepted too. "Reagent" is not an auction class.
local CLASS_KEYS = { "weapon", "armor", "container", "consumable", "glyph", "trade", "projectile", "quiver",
    "recipe", "gem", "misc", "quest" }
local CLASS_ENUS = { "Weapon", "Armor", "Container", "Consumable", "Glyph", "Trade Goods", "Projectile", "Quiver",
    "Recipe", "Gem", "Miscellaneous", "Quest" }
local classMap

local function BuildClassMap()
    classMap = { Reagent = "reagent" }
    for i, key in ipairs(CLASS_KEYS) do
        classMap[CLASS_ENUS[i]] = key
    end
    if GetAuctionItemClasses then
        local loc = { GetAuctionItemClasses() }
        for i, key in ipairs(CLASS_KEYS) do
            if loc[i] then
                classMap[loc[i]] = key
            end
        end
    end
end

function ns.ClassKey(class)
    if not classMap then
        BuildClassMap()
    end
    return classMap[class or ""]
end

function ns.ItemString(link)
    return link and link:match("|H(item:[^|]+)|h")
end

function ns.ItemID(link)
    return link and tonumber(link:match("item:(%-?%d+)"))
end

local function LinkName(link)
    return link and link:match("|h%[(.-)%]|h")
end

-- GetItemInfo results by item string. Uncached items (GetItemInfo returned nil) are not stored, so they are
-- looked up again on the next refresh; ns.pendingInfo tells the caller to schedule one.
local cache = {}

function ns.GetItemData(link)
    local str = ns.ItemString(link) or link
    local d = cache[str]
    if d then
        return d
    end
    local name, _, quality, ilvl, _, class, subclass, maxStack, equipLoc = GetItemInfo(link)
    if not name then
        ns.pendingInfo = true
        return {
            str = str, id = ns.ItemID(link), name = LinkName(link) or "", ilvl = 0, class = "", subclass = "",
            maxStack = 1, equipLoc = "", family = 0, uncached = true,
        }
    end
    local classKey = ns.ClassKey(class)
    d = {
        str = str,
        id = ns.ItemID(link),
        name = name,
        quality = quality,
        ilvl = ilvl or 0,
        class = class or "",
        classKey = classKey,
        subclass = subclass or "",
        maxStack = maxStack or 1,
        equipLoc = equipLoc or "",
        family = (GetItemFamily and GetItemFamily(link)) or 0,
        -- Containers report the family they hold, not one they fit in: treat them as plain items.
        isBag = equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_QUIVER" or classKey == "container"
            or classKey == "quiver",
    }
    cache[str] = d
    return d
end

-- One category per item, matching the filter buttons. Grey quality wins, so grey gear counts as junk.
function ns.Categorize(item)
    if item.quality == 0 then
        return "junk"
    end
    local k = item.classKey
    -- Materials: Trade Goods, Reagent and Gem. The server's custom mats (ids 100000+) are Trade Goods too.
    if k == "trade" or k == "reagent" or k == "gem" then
        return "mat"
    elseif k == "weapon" or k == "armor" then
        return "gear"
    elseif k == "recipe" then
        return "recipe"
    elseif k == "consumable" then
        return "use"
    end
    return nil
end

-- An item as the sorter and the grid see it: the cached item data plus this slot's count.
function ns.MakeItem(link, count, containerQuality)
    local d = ns.GetItemData(link)
    count = count or 1
    local quality = d.quality
    if quality == nil and containerQuality and containerQuality >= 0 then
        quality = containerQuality -- GetContainerItemInfo quality is often -1 in 3.3.5; only a fallback
    end
    local item = {
        link = link,
        str = d.str,
        key = d.str .. "#" .. count,
        id = d.id,
        count = count,
        name = d.name,
        quality = quality,
        ilvl = d.ilvl,
        class = d.class,
        classKey = d.classKey,
        subclass = d.subclass,
        maxStack = d.maxStack,
        family = d.family,
        isBag = d.isBag,
    }
    item.category = ns.Categorize(item)
    return item
end

-- Every slot of the given bags in display order: { bag, slot, family, item = nil|item }.
-- Also returns whether any slot is locked (an item in flight).
function ns.ScanPositions(bags)
    local positions, anyLocked = {}, false
    for _, bag in ipairs(bags) do
        local size = GetContainerNumSlots(bag) or 0
        if size > 0 then
            local family = 0
            if bag > 0 then
                local _, bagType = GetContainerNumFreeSlots(bag)
                family = bagType or 0
            end
            for slot = 1, size do
                local _, count, locked, quality = GetContainerItemInfo(bag, slot)
                local link = GetContainerItemLink(bag, slot)
                if locked then
                    anyLocked = true
                end
                positions[#positions + 1] = {
                    bag = bag,
                    slot = slot,
                    family = family,
                    item = link and ns.MakeItem(link, count, quality) or nil,
                }
            end
        end
    end
    return positions, anyLocked
end

ns.FILTERS = {
    { key = "all", label = "All" },
    { key = "mat", label = "Materials" },
    { key = "gear", label = "Gear" },
    { key = "recipe", label = "Recipes" },
    { key = "use", label = "Consumables" },
    { key = "junk", label = "Junk" },
}

-- Decide which slots the grid shows and which are dimmed.
--   filter "all", or mode "dim": every slot in real order (empty ones included), non-matches dimmed.
--   other filters in mode "hide": only matching items, in slot order (the grid collapses).
-- Search dims non-matching items (name, case-insensitive, plain text). hoverBag dims other bags.
-- Returns the view list { pos, dim } and the per-filter item counts.
function ns.BuildView(positions, filter, search, mode, hoverBag)
    local counts = { all = 0, mat = 0, gear = 0, recipe = 0, use = 0, junk = 0 }
    for _, p in ipairs(positions) do
        local it = p.item
        if it then
            counts.all = counts.all + 1
            if it.category then
                counts[it.category] = counts[it.category] + 1
            end
        end
    end

    search = (search or ""):lower():match("^%s*(.-)%s*$")
    local view = {}
    for _, p in ipairs(positions) do
        local it = p.item
        local match = filter == "all" or (it ~= nil and it.category == filter)
        local found = search == "" or (it ~= nil and it.name:lower():find(search, 1, true) ~= nil)
        local other = hoverBag ~= nil and p.bag ~= hoverBag
        if filter == "all" or mode == "dim" then
            view[#view + 1] = { pos = p, dim = (not match) or (not found) or other }
        elseif match then
            view[#view + 1] = { pos = p, dim = (not found) or other }
        end
    end
    return view, counts
end
