-- Offline harness for ArtisanBags (not loaded by the game). Stubs just enough of the 3.3.5 API to load
-- every file of the AddOn, then tests the filter view and the sorter on fake bags, applying each move
-- with game-like rules (stack merge, swap, special-bag restrictions).
-- Run from anywhere:  lua5.1 apps/addons/tools/test_artisanbags.lua

local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local addonDir = here .. "/../ArtisanBags/"

-- Widget stub: unknown CamelCase methods are no-ops returning nil; names, shown state, scripts and events are
-- tracked so the harness can log in, open the windows and fire events.
local NUMERIC = { GetStringWidth = 50, GetWidth = 50, GetHeight = 50, GetEffectiveScale = 1, GetLeft = 100,
    GetRight = 600, GetTop = 700, GetBottom = 100, GetTextWidth = 50 }
local eventFrames = {}
local function Stub(name)
    local o = { _name = name, _shown = true, _scripts = {} }
    local methods = {
        GetName = function(self) return self._name end,
        Show = function(self)
            if not self._shown then
                self._shown = true
                if self._scripts.OnShow then self._scripts.OnShow(self) end
            end
        end,
        Hide = function(self)
            if self._shown then
                self._shown = false
                if self._scripts.OnHide then self._scripts.OnHide(self) end
            end
        end,
        IsShown = function(self) return self._shown end,
        SetScript = function(self, k, fn) self._scripts[k] = fn end,
        RegisterEvent = function(self, e) eventFrames[self] = true end,
        CreateTexture = function(_, name) return Stub(name) end,
        CreateFontString = function() return Stub() end,
        GetNormalTexture = function() return Stub() end,
        IsOwned = function() return false end,
        SetText = function(self, t) self._text = t end,
        GetText = function(self) return self._text end,
        SetTexture = function(self, t) self._texture = t end,
        SetVertexColor = function(self, r, g, b) self._color = { r, g, b } end,
        SetInventoryItem = function() return false end,
    }
    return setmetatable(o, {
        __index = function(_, k)
            if methods[k] then return methods[k] end
            if NUMERIC[k] then return function() return NUMERIC[k] end end
            -- Widget methods are CamelCase; lowercase keys are the AddOn's own fields and stay nil.
            if type(k) == "string" and k:match("^%u") then return function() return nil end end
            return nil
        end,
    })
end
local function FireEvent(event, ...)
    for f in pairs(eventFrames) do
        if f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
    end
end

-- Regions that FrameXML templates create as "$parent<Suffix>" globals.
local TEMPLATE_CHILDREN = { "Text", "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled",
    "HighlightTexture", "IconTexture", "Count", "NormalTexture", "Cooldown", "GoldButton", "SilverButton",
    "CopperButton" }
local templatesUsed = {}
CreateFrame = function(_, name, _, template)
    local f = Stub(name)
    if name then _G[name] = f end
    if template then
        templatesUsed[template] = true
        if name then
            for _, suffix in ipairs(TEMPLATE_CHILDREN) do _G[name .. suffix] = Stub(name .. suffix) end
        end
    end
    return f
end
UIParent = Stub("UIParent")
GameTooltip = Stub("GameTooltip")
BankFrame = Stub("BankFrame")
MainMenuBarBackpackButton = Stub("MainMenuBarBackpackButton")
StaticPopupDialogs = {}
ITEM_QUALITY_COLORS = { [2] = { r = 0.1, g = 1, b = 0 }, [3] = { r = 0, g = 0.4, b = 1 } }
for _, fn in ipairs({ "PlaySound", "StaticPopup_Hide", "StaticPopup_Show", "SetItemButtonCount",
    "SetItemButtonDesaturated", "ContainerFrame_UpdateCooldown", "CloseBankFrame", "PickupContainerItem",
    "ClearCursor", "HideUIPanel", "PutItemInBag", "PutItemInBackpack", "PickupBagFromSlot", "PurchaseSlot",
    "SetItemButtonTextureVertexColor", "PanelTemplates_TabResize", "PanelTemplates_DeselectTab",
    "SetPortraitTexture" }) do
    _G[fn] = function() end
end
local portrait, selectedTab, moneyShown, moneyColor
SetPortraitToTexture = function(tex, path) portrait = { tex, path } end
SetItemButtonTexture = function(b, t) b._itemTexture = t end
PanelTemplates_SelectTab = function(tab) selectedTab = tab end
MoneyFrame_SetType = function(f, t) f._moneyType = t end
MoneyFrame_Update = function(name, money) moneyShown = { name, money } end
SetMoneyFrameColor = function(_, color) moneyColor = color end
for _, fn in ipairs({ "ToggleBackpack", "ToggleBag", "OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack",
    "OpenAllBags", "CloseAllBags" }) do
    _G[fn] = function() error("stock " .. fn .. " should not be called for player bags") end
end
GetInventoryItemTexture = function() return nil end
ContainerIDToInventoryID = function(bag) return 19 + bag end
GetNumBankSlots = function() return 2, false end
GetBankSlotCost = function() return 100000 end
GetMoney = function() return 124806 end
UISpecialFrames = {}
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("  [chat] " .. m) end }
NUM_BAG_SLOTS = 4
KEYRING_CONTAINER = -2
hooksecurefunc = function() end
InCombatLockdown = function() return false end
CursorHasItem = function() return false end
GetAuctionItemClasses = function()
    return "Weapon", "Armor", "Container", "Consumable", "Glyph", "Trade Goods", "Projectile", "Quiver",
        "Recipe", "Gem", "Miscellaneous", "Quest"
end
bit = {
    band = function(a, b)
        local r, p = 0, 1
        while a > 0 and b > 0 do
            if a % 2 == 1 and b % 2 == 1 then r = r + p end
            a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
        end
        return r
    end,
}

-- Fake item database: id -> name, quality, ilvl, class, subclass, maxStack, equipLoc, family.
local DB = {
    [2770]  = { "Copper Ore", 1, 10, "Trade Goods", "Metal & Stone", 20, "", 1024 },
    [2840]  = { "Copper Bar", 1, 10, "Trade Goods", "Metal & Stone", 20, "", 1024 },
    [2589]  = { "Linen Cloth", 1, 5, "Trade Goods", "Cloth", 20, "", 0 },
    [765]   = { "Silverleaf", 1, 5, "Trade Goods", "Herb", 20, "", 32 },
    [2447]  = { "Peacebloom", 1, 5, "Trade Goods", "Herb", 20, "", 32 },
    [100100] = { "Rough Timber", 2, 10, "Trade Goods", "Other", 20, "", 0 },
    [5498]  = { "Small Lustrous Pearl", 2, 20, "Gem", "Simple", 20, "", 0 },
    [2553]  = { "Recipe: Elixir of Minor Agility", 2, 10, "Recipe", "Alchemy", 1, "", 0 },
    [118]   = { "Minor Healing Potion", 1, 5, "Consumable", "Potion", 5, "", 0 },
    [159]   = { "Refreshing Spring Water", 1, 5, "Consumable", "Food & Drink", 20, "", 0 },
    [2488]  = { "Gladius", 1, 7, "Weapon", "One-Handed Swords", 1, "INVTYPE_WEAPON", 0 },
    [6125]  = { "Brawler's Pants", 1, 5, "Armor", "Cloth", 1, "INVTYPE_LEGS", 0 },
    [15005] = { "Primal Batskin Bracers", 3, 30, "Armor", "Leather", 1, "INVTYPE_WRIST", 0 },
    [3300]  = { "Rabbit's Foot", 0, 1, "Miscellaneous", "Junk", 5, "", 0 },
    [2934]  = { "Ruined Leather Scraps", 0, 1, "Trade Goods", "Leather", 10, "", 0 },
    [4496]  = { "Small Brown Pouch", 1, 5, "Container", "Bag", 1, "INVTYPE_BAG", 0 },
    [22250] = { "Herb Pouch", 2, 60, "Container", "Herb Bag", 1, "INVTYPE_BAG", 32 },
    [9999]  = { "Uncached Thing", 1, 1, "Miscellaneous", "Junk", 1, "", 0, uncached = true },
}

local function Link(id)
    local d = DB[id]
    return string.format("|cffffffff|Hitem:%d:0:0:0:0:0:0:0:80|h[%s]|h|r", id, d[1])
end

GetItemInfo = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local d = id and DB[id]
    if not d or d.uncached then return nil end
    return d[1], Link(id), d[2], d[3], 1, d[4], d[5], d[6], d[7], "icon"
end
GetItemFamily = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    return id and DB[id] and DB[id][8] or 0
end

-- Fake bags: bags[bag] = { family, size, slots = { [slot] = { id, count } } }.
local bags
GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end
GetContainerNumFreeSlots = function(bag)
    local b = bags[bag]
    if not b then return 0, 0 end
    local free = 0
    for s = 1, b.size do if not b.slots[s] then free = free + 1 end end
    return free, b.family
end
GetContainerItemInfo = function(bag, slot)
    local it = bags[bag] and bags[bag].slots[slot]
    if not it then return nil end
    return "icon", it[2], false, -1, nil
end
GetContainerItemLink = function(bag, slot)
    local it = bags[bag] and bags[bag].slots[slot]
    return it and Link(it[1]) or nil
end

for _, f in ipairs({ "Core.lua", "Items.lua", "Sort.lua", "Frame.lua", "Hooks.lua" }) do
    local chunk = assert(loadfile(addonDir .. f))
    chunk()
end
local ns = ArtisanBags

local failures = 0
local function check(cond, msg)
    if cond then
        print("  ok   " .. msg)
    else
        failures = failures + 1
        print("  FAIL " .. msg)
    end
end

-- Game-like move: merge onto the same stackable item, else swap; special bags refuse what does not fit.
local function familyOf(bag) return bags[bag].family end
local function fitsBag(it, bag)
    local fam = familyOf(bag)
    if fam == 0 then return true end
    local d = DB[it[1]]
    if d[7] == "INVTYPE_BAG" then return false end
    return bit.band(d[8], fam) ~= 0
end
local function ApplyMove(positions, move)
    local fp, tp = positions[move.from], positions[move.to]
    local A = bags[fp.bag].slots[fp.slot]
    local B = bags[tp.bag].slots[tp.slot]
    assert(A, "move from an empty slot")
    local max = DB[A[1]][6]
    if B and B[1] == A[1] and max > 1 and B[2] < max then
        local n = math.min(A[2], max - B[2])
        B[2] = B[2] + n
        A[2] = A[2] - n
        if A[2] == 0 then bags[fp.bag].slots[fp.slot] = nil end
        return
    end
    assert(fitsBag(A, tp.bag), "illegal move into a special bag")
    assert(not B or fitsBag(B, fp.bag), "illegal swap out of a special bag")
    bags[fp.bag].slots[fp.slot], bags[tp.bag].slots[tp.slot] = B, A
end

local function Totals()
    local t = {}
    for _, b in pairs(bags) do
        for s = 1, b.size do
            local it = b.slots[s]
            if it then t[it[1]] = (t[it[1]] or 0) + it[2] end
        end
    end
    return t
end

local function RunSort(bagList, label)
    local before = Totals()
    local moves, err = 0, nil
    while true do
        local positions = ns.ScanPositions(bagList)
        local move, e = ns.Sort.NextMove(positions)
        if not move then err = e break end
        if os.getenv("TRACE") then
            local f, t = positions[move.from], positions[move.to]
            print(string.format("    move %d:%d (%s) -> %d:%d (%s)%s", f.bag, f.slot,
                f.item.name .. "x" .. f.item.count,
                t.bag, t.slot, t.item and (t.item.name .. "x" .. t.item.count) or "-", move.merge and " merge" or ""))
        end
        ApplyMove(positions, move)
        moves = moves + 1
        if moves > 2000 then err = "runaway" break end
    end
    check(err == nil, label .. ": finished without error (" .. moves .. " moves"
        .. (err and (", " .. err) or "") .. ")")
    local after = Totals()
    local same = true
    for id, n in pairs(before) do if after[id] ~= n then same = false end end
    for id, n in pairs(after) do if before[id] ~= n then same = false end end
    check(same, label .. ": item totals unchanged")

    local positions = ns.ScanPositions(bagList)
    local target = ns.Sort.Plan(positions)
    local ok = true
    for i, p in ipairs(positions) do
        if (p.item and p.item.key or false) ~= target[i] then ok = false end
    end
    check(ok, label .. ": final layout equals the plan")
    ok = true
    for _, p in ipairs(positions) do
        if p.item and p.family ~= 0 and not ns.Sort.Fits(p.item, p.family) then ok = false end
    end
    check(ok, label .. ": special bags hold only fitting items")
    ok = true
    local partials = {}
    for _, p in ipairs(positions) do
        local it = p.item
        if it and it.maxStack > 1 and it.count < it.maxStack then
            if partials[it.str] then ok = false end
            partials[it.str] = true
        end
    end
    check(ok, label .. ": at most one partial stack per item")
    return positions
end

local function Names(positions, bag)
    local out = {}
    for _, p in ipairs(positions) do
        if p.bag == bag then out[#out + 1] = p.item and (p.item.name .. "x" .. p.item.count) or "-" end
    end
    return table.concat(out, ", ")
end

print("Filters and search")
bags = {
    [0] = { family = 0, size = 16, slots = {
        [1] = { 2488, 1 }, [2] = { 2770, 12 }, [3] = { 3300, 3 }, [5] = { 2553, 1 }, [6] = { 118, 4 },
        [7] = { 765, 5 }, [9] = { 100100, 7 }, [10] = { 5498, 1 }, [11] = { 6125, 1 }, [12] = { 2934, 2 },
        [13] = { 9999, 1 },
    } },
    [1] = { family = 0, size = 6, slots = { [2] = { 2589, 20 } } },
}
local positions = ns.ScanPositions({ 0, 1, 2, 3, 4 })
check(#positions == 22, "22 slots scanned across bags 0 and 1")
local view, counts = ns.BuildView(positions, "all", "", "hide")
check(#view == 22, "All shows every slot including empty ones")
check(counts.all == 12 and counts.mat == 5 and counts.gear == 2 and counts.recipe == 1 and counts.use == 1
    and counts.junk == 2, string.format("counts all=%d mat=%d gear=%d recipe=%d use=%d junk=%d", counts.all,
    counts.mat, counts.gear, counts.recipe, counts.use, counts.junk))
view = ns.BuildView(positions, "mat", "", "hide")
check(#view == 5 and view[1].pos.slot == 2 and view[5].pos.bag == 1,
    "Materials (hide) collapses to 5 items in slot order")
view = ns.BuildView(positions, "mat", "", "dim")
local dimmed = 0
for _, v in ipairs(view) do if v.dim then dimmed = dimmed + 1 end end
check(#view == 22 and dimmed == 17, "Materials (dim) keeps 22 slots, dims 17")
view = ns.BuildView(positions, "all", "COPPER", "hide")
dimmed = 0
for _, v in ipairs(view) do if not v.dim then dimmed = dimmed + 1 end end
check(dimmed == 1, "search is case-insensitive and dims the rest")
view = ns.BuildView(positions, "all", "uncached", "hide")
dimmed = 0
for _, v in ipairs(view) do if not v.dim then dimmed = dimmed + 1 end end
check(dimmed == 1 and ns.pendingInfo, "uncached items are searchable by link name and flag a retry")
view = ns.BuildView(positions, "all", "", "hide", 1)
dimmed = 0
for _, v in ipairs(view) do if not v.dim then dimmed = dimmed + 1 end end
check(dimmed == 6, "hovering bag 1 leaves only its 6 slots bright")

print("Sort: mixed bags with an herb bag and partial stacks")
bags = {
    [0] = { family = 0, size = 16, slots = {
        [1] = { 3300, 3 }, [2] = { 2770, 7 }, [3] = { 765, 4 }, [4] = { 2488, 1 }, [6] = { 2770, 15 },
        [7] = { 2553, 1 }, [8] = { 118, 2 }, [9] = { 118, 4 }, [10] = { 15005, 1 }, [11] = { 765, 20 },
        [12] = { 2447, 3 }, [14] = { 2589, 20 }, [15] = { 4496, 1 }, [16] = { 159, 20 },
    } },
    [1] = { family = 32, size = 4, slots = { [1] = { 2447, 9 }, [3] = { 765, 2 } } }, -- herb pouch
    [2] = { family = 0, size = 6, slots = { [1] = { 2840, 5 }, [2] = { 2934, 2 }, [5] = { 6125, 1 } } },
}
positions = RunSort({ 0, 1, 2, 3, 4 }, "bags")
print("    bag0: " .. Names(positions, 0))
print("    herb: " .. Names(positions, 1))
print("    bag2: " .. Names(positions, 2))
check(positions[17].item and positions[17].item.subclass == "Herb", "herb pouch starts with herbs")
local last
for _, p in ipairs(positions) do if p.item and p.family == 0 then last = p.item end end
check(last and last.quality == 0, "grey items sorted last")

print("Sort: full bags (no empty slot) and an herb bag too small for all herbs")
bags = {
    [0] = { family = 0, size = 4, slots = {
        [1] = { 765, 20 }, [2] = { 2488, 1 }, [3] = { 2447, 20 }, [4] = { 2770, 20 },
    } },
    [1] = { family = 32, size = 1, slots = { [1] = { 765, 20 } } },
}
RunSort({ 0, 1, 2, 3, 4 }, "full")

print("Sort: bank container -1 plus a bank bag")
bags = {
    [-1] = { family = 0, size = 28, slots = {
        [3] = { 2488, 1 }, [5] = { 2770, 3 }, [20] = { 2770, 4 }, [28] = { 5498, 1 },
    } },
    [5] = { family = 0, size = 8, slots = { [1] = { 3300, 1 }, [8] = { 2553, 1 } } },
}
RunSort(ns.BANK_IDS, "bank")

print("Sort: 400 random layouts (herb and mining bags, some completely full)")
math.randomseed(12340)
local ids = {}
for id, d in pairs(DB) do if not d.uncached then ids[#ids + 1] = id end end
table.sort(ids)
local randomFail = 0
local savedCheck = check
for n = 1, 400 do
    bags = {
        [0] = { family = 0, size = 16, slots = {} },
        [1] = { family = (n % 3 == 0) and 32 or 0, size = 4 + n % 9, slots = {} },
        [2] = { family = 0, size = 6 + n % 5, slots = {} },
        [3] = { family = (n % 4 == 0) and 1024 or 0, size = 2 + n % 7, slots = {} },
    }
    local density = (n % 2 == 0) and 1.0 or 0.7
    for _, bag in ipairs({ 0, 1, 2, 3 }) do
        local b = bags[bag]
        for s = 1, b.size do
            if math.random() < density then
                local id
                repeat
                    id = ids[math.random(#ids)]
                until fitsBag({ id }, bag)
                b.slots[s] = { id, math.random(1, DB[id][6]) }
            end
        end
    end
    local fails = failures
    check = function(c, m) if not c then failures = failures + 1 print("  FAIL random #" .. n .. ": " .. m) end end
    RunSort({ 0, 1, 2, 3 }, "random")
    check = savedCheck
    if failures > fails then randomFail = randomFail + 1 end
end
check(randomFail == 0, "400 random layouts sorted legally (" .. randomFail .. " failed)")

print("Window smoke test (login, open, filter, bank, slash)")
bags = {
    [0] = { family = 0, size = 16, slots = { [1] = { 2488, 1 }, [2] = { 2770, 12 }, [3] = { 15005, 1 } } },
    [1] = { family = 32, size = 4, slots = { [1] = { 765, 3 } } },
    [-1] = { family = 0, size = 28, slots = { [1] = { 3300, 1 } } },
}
local ok, err = pcall(function()
    FireEvent("PLAYER_LOGIN")
    check(ns.bagsWin ~= nil and ns.bankWin ~= nil, "both windows created at login")
    ToggleBackpack()
    check(ns.bagsWin:IsShown(), "ToggleBackpack opens the combined window")
    ns.bagsWin.filter = "gear"
    ns.bagsWin:Refresh()
    local shown = 0
    for _, list in pairs(ns.bagsWin.buttons) do
        for _, b in pairs(list) do if b._shown then shown = shown + 1 end end
    end
    check(shown == 2, "gear filter shows 2 buttons (got " .. shown .. ")")
    ns.bagsWin.filter = "all"
    ns.bagsWin:Refresh()
    shown = 0
    for _, list in pairs(ns.bagsWin.buttons) do
        for _, b in pairs(list) do if b._shown then shown = shown + 1 end end
    end
    check(shown == 20, "All shows all 20 slots (got " .. shown .. ")")
    check(selectedTab == ArtisanBagsFrameTab1 and ArtisanBagsFrameTab1._text:find("^All") ~= nil,
        "the All filter tab is selected and labelled with its count")
    check(ArtisanBagsFrameTab1._text:find("4") and ArtisanBagsFrameTab2._text == "Materials"
        and ArtisanBagsFrameTab2.count == 2, "selected tab shows its count, the others keep it for the tooltip")
    check(portrait and portrait[1] == "ArtisanBagsFramePortrait" and portrait[2]:find("Button%-Backpack") ~= nil,
        "bag window portrait is the backpack")
    check(ArtisanBagsFrameBag1._itemTexture:find("Button%-Backpack") ~= nil
        and ArtisanBagsFrameBag2._itemTexture:find("Slot%-Bag") ~= nil,
        "footer shows the backpack and empty bag slot pictures")
    check(ArtisanBagsFrameMoneyFrame ~= nil, "money frame created (SmallMoneyFrameTemplate)")
    local bracers = ArtisanBagsContainer0Item3
    check(bracers.abGlow._shown and bracers.abGlow._color[3] == 1, "blue item gets a blue quality glow")
    check(not ArtisanBagsContainer0Item2.abGlow._shown, "white item has no glow")
    check(not ArtisanBagsContainer0Item5.abGlow._shown, "empty slot has no glow")
    ArtisanBagsFrameTab3._scripts.OnClick(ArtisanBagsFrameTab3)
    check(ns.bagsWin.filter == "gear", "clicking the Gear tab sets the filter")
    ns.bagsWin.filter = "all"
    ns.bagsWin:Refresh()
    ToggleBackpack()
    check(not ns.bagsWin:IsShown(), "ToggleBackpack closes it")
    local was = OpenBackpack()
    check(ns.bagsWin:IsShown() and not was, "OpenBackpack (merchant) opens it and reports it was closed")
    CloseBackpack()
    check(not ns.bagsWin:IsShown(), "CloseBackpack closes what the merchant opened")
    ToggleBackpack()
    OpenBackpack()
    CloseBackpack()
    check(ns.bagsWin:IsShown(), "CloseBackpack leaves a manually opened window open")
    FireEvent("BANKFRAME_OPENED")
    check(ns.atBank and ns.bankWin:IsShown(), "BANKFRAME_OPENED shows the bank window")
    FireEvent("BAG_UPDATE", 0)
    FireEvent("PLAYERBANKSLOTS_CHANGED", 1)
    FireEvent("BANKFRAME_CLOSED")
    check(not ns.atBank and not ns.bankWin:IsShown(), "BANKFRAME_CLOSED hides it")
    SlashCmdList.ARTISANBAGS("columns 10")
    check(ns.db.columns == 10, "/abags columns 10")
    SlashCmdList.ARTISANBAGS("scale 1.2")
    SlashCmdList.ARTISANBAGS("filter dim")
    SlashCmdList.ARTISANBAGS("reset")
    check(ns.db.columns == 12 and ns.db.scale == 1 and ns.db.filterMode == "hide", "/abags reset")
    ns.bagsWin:Refresh()
    ns.bankWin:Show()
    ns.bankWin:Refresh()
    check(ArtisanBagsBankFrameCostMoneyFrame._moneyType == "STATIC" and moneyShown[2] == 100000
        and moneyColor == "white", "bank slot price in a static money frame")
    ns.bankWin:Hide()
    for _, t in ipairs({ "UIPanelButtonTemplate", "InputBoxTemplate", "TabButtonTemplate", "ItemButtonTemplate",
        "SmallMoneyFrameTemplate", "UIPanelCloseButton", "ContainerFrameItemButtonTemplate",
        "BankItemButtonGenericTemplate" }) do
        check(templatesUsed[t], "native template used: " .. t)
    end
end)
check(ok, "window code ran without Lua errors" .. (ok and "" or (": " .. tostring(err))))

print(failures == 0 and "ALL PASSED" or (failures .. " FAILURE(S)"))
os.exit(failures == 0 and 0 or 1)
