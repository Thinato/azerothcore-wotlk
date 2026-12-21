-- Offline harness for ArtisanCraft: stubs enough of the WoW 3.3.5 API to load the AddOn (TOC order), fakes an open
-- Blacksmithing window and checks grouping, search, recipe capture, status computation and the gear planner.
--
--   lua5.1 apps/addons/tools/harness.lua            (from the repo root)
local ROOT = (arg and arg[0] or ""):match("^(.-)/?tools/harness%.lua$") or "apps/addons"
if ROOT == "" then ROOT = "." end
local ADDON = ROOT .. "/ArtisanCraft/"

local failures, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        failures = failures + 1
        print("FAIL: " .. msg)
    end
end

------------------------------------------------------------------------------------------------------------
-- Widget mock
------------------------------------------------------------------------------------------------------------
local eventFrames = {}
local Mock = {}
local function newMock(kind, name)
    local o = { kind = kind, name = name, shown = (kind ~= "Frame" or true), scripts = {}, attrs = {}, w = 0, h = 0,
        text = "", events = {} }
    if name then _G[name] = o end
    return setmetatable(o, Mock)
end
local methods = {}
Mock.__index = function(t, k)
    local m = methods[k]
    if m then return m end
    if type(k) == "string" and k:match("^%u") then
        return function() return nil end       -- any other method is a no-op
    end
    return nil
end
function methods:CreateTexture() return newMock("Texture") end
function methods:CreateFontString() return newMock("FontString") end
function methods:SetScript(s, f) self.scripts[s] = f end
function methods:GetScript(s) return self.scripts[s] end
function methods:HookScript(s, f)
    local old = self.scripts[s]
    self.scripts[s] = function(...) if old then old(...) end f(...) end
end
function methods:SetWidth(w) self.w = w end
function methods:SetHeight(h) self.h = h end
function methods:GetWidth() return self.w > 0 and self.w or 300 end
function methods:GetHeight() return self.h > 0 and self.h or 20 end
function methods:GetStringWidth() return #self.text * 6 end
function methods:GetStringHeight() return 14 end
function methods:SetText(t) self.text = t ~= nil and tostring(t) or "" end
function methods:GetText() return self.text end
function methods:Show() self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown end
function methods:SetChecked(v) self.checked = v and 1 or nil end
function methods:GetChecked() return self.checked end
function methods:SetAttribute(k, v) self.attrs[k] = v end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:GetFrameLevel() return 1 end
function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function methods:GetTextColor() return 1, 1, 1 end
function methods:NumLines() return 0 end
function methods:RegisterEvent(e) self.events[e] = true eventFrames[self] = true end
function methods:Click()
    if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end
end

function methods:GetName() return self.name end
function methods:GetNormalTexture() return newMock("Texture") end
function methods:GetCheckedTexture() return newMock("Texture") end

-- Regions that FrameXML templates create as "$parent<Suffix>" globals.
local TEMPLATE_CHILDREN = { "Text", "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled",
    "HighlightTexture", "IconTexture", "Count", "Name", "NameFrame", "NormalTexture", "Stock", "Cooldown", "Button",
    "ScrollBar", "GoldButton", "SilverButton", "CopperButton" }
local templatesUsed = {}
function CreateFrame(kind, name, parent, template)
    local f = newMock(kind, name)
    f.parent = parent
    f.template = template
    f.shown = true
    if template then
        for t in template:gmatch("[^,%s]+") do templatesUsed[t] = (templatesUsed[t] or 0) + 1 end
        if name then
            for _, suffix in ipairs(TEMPLATE_CHILDREN) do newMock("Region", name .. suffix) end
        end
    end
    return f
end
UIParent = newMock("Frame", "UIParent")
GameTooltip = newMock("GameTooltip", "GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) end }
UISpecialFrames = {}
tinsert, tremove = table.insert, table.remove
SlashCmdList = {}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function time() return 1000 end

local function fire(event, ...)
    for f in pairs(eventFrames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
local function tick(dt)
    for f in pairs(eventFrames) do
        if f.scripts.OnUpdate then f.scripts.OnUpdate(f, dt) end
    end
end

------------------------------------------------------------------------------------------------------------
-- Game state fakes
------------------------------------------------------------------------------------------------------------
local player = { level = 18, class = "WARRIOR", combat = false }
function UnitLevel() return player.level end
function UnitClass() return "Warrior", player.class end
function UnitName() return "Rish" end
function InCombatLockdown() return player.combat end
function IsShiftKeyDown() return false end
function IsModifiedClick() return false end
function HandleModifiedItemClick() end
function ChatEdit_InsertLink() end

local SPELLS = { [2018] = "Blacksmithing", [2575] = "Mining", [2656] = "Smelting", [3908] = "Tailoring",
    [2550] = "Cooking", [3273] = "First Aid", [2108] = "Leatherworking", [105000] = "Salvage Metal",
    [2366] = "Herbalism", [8613] = "Skinning", [7620] = "Fishing" }
local knownSpells = { [105000] = true }
function GetSpellInfo(x)
    if type(x) == "number" then return SPELLS[x] end
    for id, n in pairs(SPELLS) do if n == x and knownSpells[id] then return n end end
    return nil
end
function IsSpellKnown(id) return knownSpells[id] or false end

local skillLines = {
    { "Professions", true, true },
    { "Blacksmithing", false, nil, 120, 0, 0, 150 },
    { "Mining", false, nil, 131, 0, 0, 150 },
    { "Secondary Skills", true, true },
    { "Cooking", false, nil, 40, 0, 0, 75 },
}
function GetNumSkillLines() return #skillLines end
function GetSkillLineInfo(i) return unpack(skillLines[i]) end
function ExpandSkillHeader() end

local equipped = { [5] = "item:2470" }
function GetInventoryItemLink(_, slot) return equipped[slot] end
local itemCache = { [2470] = { "Reinforced Leather Vest", 2, 20 } }
function GetItemInfo(x)
    local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
    local c = id and itemCache[id]
    if c then return c[1], "item:" .. id, c[2], c[3], 15, "Armor", "Leather", 1, "INVTYPE_CHEST", "" end
    return nil
end

-- Fake Blacksmithing window: headers + recipes (spell, name, difficulty, numAvailable, reagents).
local trade = {
    { header = "Weapons" },
    { spell = 104000, name = "Chanting Blade", diff = "medium", n = 1,
        reagents = { { "Bronze Bar", 9, 8 }, { "Ragefire Ember", 4, 3 } } },
    { spell = 110153, name = "Cruel Barb", diff = "optimal", n = 0,
        reagents = { { "Bronze Bar", 9, 5 }, { "Defias Doubloon", 0, 3 } } },
    { header = "Armor" },
    { spell = 7817, name = "Rough Bronze Boots", diff = "easy", n = 1,
        reagents = { { "Bronze Bar", 9, 6 }, { "Weak Flux", 6, 6 } } },
    { spell = 2660, name = "Rough Sharpening Stone", diff = "trivial", n = 4, reagents = { { "Rough Stone", 8, 1 } } },
    { spell = 101000, name = "Copper Plating Kit", diff = "optimal", n = 2, reagents = { { "Copper Bar", 16, 4 } } },
}
local tradeOpen = false
function GetNumTradeSkills() return tradeOpen and #trade or 0 end
function GetTradeSkillInfo(i)
    local t = trade[i]
    if t.header then return t.header, "header", 0, true end
    return t.name, t.diff, t.n
end
function GetTradeSkillRecipeLink(i)
    local t = trade[i]
    return t.spell and ("|cffffd000|Henchant:" .. t.spell .. "|h[" .. t.name .. "]|h|r")
end
function GetTradeSkillIcon() return "Interface\\Icons\\INV_Sword_04" end
function GetTradeSkillItemLink() return nil end
function GetTradeSkillNumReagents(i) return trade[i].reagents and #trade[i].reagents or 0 end
function GetTradeSkillReagentInfo(i, j)
    local r = trade[i].reagents[j]
    return r[1], "tex", r[3], r[2]
end
local REAGENT_IDS = { ["Bronze Bar"] = 2841, ["Ragefire Ember"] = 100606 }
function GetTradeSkillReagentItemLink(i, j)
    local id = REAGENT_IDS[trade[i].reagents[j][1]]
    return id and ("|Hitem:" .. id .. ":0|h[x]|h")
end
function GetTradeSkillTools() return "Anvil", 1, "Blacksmith Hammer", nil end
function GetTradeSkillLine() return "Blacksmithing", 120, 150 end
function IsTradeSkillLinked() return false end
function ExpandTradeSkillSubClass() end
function SetTradeSkillItemNameFilter() end
function SetTradeSkillSubClassFilter() end
function SetTradeSkillInvSlotFilter() end
function TradeSkillOnlyShowMakeable() end
function SelectTradeSkill() end
local crafted = {}
function DoTradeSkill(i, n) crafted[#crafted + 1] = { i, n } end
function CloseTradeSkill()
    if tradeOpen then
        tradeOpen = false
        fire("TRADE_SKILL_CLOSE")
    end
end
local blizzardShown = 0
function LoadAddOn(name)
    if name == "Blizzard_TradeSkillUI" then
        TradeSkillFrame_Show = function() blizzardShown = blizzardShown + 1 end
    end
end
-- FrameXML helpers used by the native widgets.
local portraits = {}
function SetPortraitToTexture(tex, path) portraits[#portraits + 1] = { tex, path } end
function SetPortraitTexture(tex, unit) portraits[#portraits + 1] = { tex, unit } end
function PlaySound() end
local selectedTab
function PanelTemplates_TabResize() end
function PanelTemplates_SelectTab(tab) selectedTab = tab end
function PanelTemplates_DeselectTab() end
function WhoFrameColumn_SetWidth(f, w) f:SetWidth(w) end
local dropdownText = {}
function UIDropDownMenu_SetWidth() end
function UIDropDownMenu_Initialize(f, init) f.initialize = init end
function UIDropDownMenu_CreateInfo() return {} end
local menuButtons = {}
function UIDropDownMenu_AddButton(info) menuButtons[#menuButtons + 1] = info end
function UIDropDownMenu_SetSelectedValue(f, v) f.selectedValue = v end
function UIDropDownMenu_SetText(f, t) dropdownText[f] = t end
function SetItemButtonTexture(b, t) b.itemTexture = t end
function SetItemButtonCount(b, n) b.itemCount = n end
function SetItemButtonTextureVertexColor() end
ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 },
    [2] = { r = 0.1, g = 1, b = 0 }, [3] = { r = 0, g = 0.4, b = 1 }, [4] = { r = 0.6, g = 0.2, b = 1 } }
local SLOT_IDS = { HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, BackSlot = 15, ChestSlot = 5, WristSlot = 9,
    HandsSlot = 10, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8, Finger0Slot = 11, Trinket0Slot = 13,
    MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18 }
function GetInventorySlotInfo(name)
    return assert(SLOT_IDS[name], "unknown slot " .. tostring(name)),
        "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. name:gsub("Slot$", ""):gsub("0$", "")
end
function GetInventoryItemTexture(_, slot) return slot == 5 and "Interface\\Icons\\INV_Chest_Leather_01" or nil end
function GetTradeSkillNumMade() return 1, 1 end
function FauxScrollFrame_Update() end
function FauxScrollFrame_GetOffset() return 0 end
function FauxScrollFrame_OnVerticalScroll() end

------------------------------------------------------------------------------------------------------------
-- Load the AddOn in TOC order
------------------------------------------------------------------------------------------------------------
local toc = assert(io.open(ADDON .. "ArtisanCraft.toc")):read("*a")
for line in toc:gmatch("[^\r\n]+") do
    if not line:match("^##") and line:match("%S") then
        local path = ADDON .. line:gsub("\\", "/")
        local chunk, err = loadfile(path)
        assert(chunk, err)
        chunk()
    end
end
local AC = ArtisanCraft
local Data, L = AC.Data, AC.Logic
fire("ADDON_LOADED", "ArtisanCraft")
fire("PLAYER_LOGIN")
check(AC.hooked, "TradeSkillFrame_Show is hooked")

------------------------------------------------------------------------------------------------------------
-- RecipeDB spot checks
------------------------------------------------------------------------------------------------------------
local chant = Data.Recipe(104000)
check(chant and chant.kind == "B" and chant.srcA == "Ragefire Chasm", "Chanting Blade: boss recipe, Ragefire Chasm")
check(chant and chant.item == 14151 and chant.req == 90 and chant.skill == 164, "Chanting Blade item/req/skill")
check(chant and Data.Item(14151) and Data.Item(14151).invType == 13, "Chanting Blade is one-hand")
local barb = Data.Recipe(110153)
check(barb and barb.kind == "B" and barb.srcA == "Deadmines", "Cruel Barb: Deadmines")
check(Data.SourceBadge(barb) == "Boss recipe · Deadmines", "Cruel Barb badge")
local boots = Data.Recipe(7817)
check(boots and boots.kind == "T" and boots.req == 95 and boots.yellow == 125 and boots.grey == 155,
    "Rough Bronze Boots: trainer, 95/125/155")
check(boots and boots.green == 140, "green threshold is the midpoint")
check(boots and #boots.reagents == 2 and boots.reagents[1][1] == 2841 and boots.reagents[1][2] == 6, "boots reagents")
local tier
for _, r in ipairs(Data.RecipesForSkill(164)) do
    if r.flags % 4 >= 2 then tier = r break end
end
check(tier and tier.kind == "V" and tier.srcB ~= "", "a tier recipe has a vendor source")
if tier then
    print(("tier sample: spell %d -> %s (%s)"):format(tier.spell, Data.Item(tier.item).name, Data.SourceBadge(tier)))
end
check(Data.ReagentHint(100606) == "Ragefire Chasm bosses", "Ragefire Ember hint")
check(Data.ReagentHint(100600) == "Any Classic dungeon boss", "Relic Shard hint")
check(Data.ReagentHint(2841):find("Mining") ~= nil, "Bronze Bar hint: made by Mining (smelting)")
check(Data.IsUpgradeKit(Data.Recipe(101000)), "upgrade kit recipe flagged")
local total = 0
for _, list in pairs(Data.AllSkills()) do total = total + #list end
check(total > 12000, "RecipeDB has > 12000 recipes (" .. total .. ")")

------------------------------------------------------------------------------------------------------------
-- Open the trade skill
------------------------------------------------------------------------------------------------------------
tradeOpen = true
TradeSkillFrame_Show()           -- what UIParent does: must not show the Blizzard frame
check(blizzardShown == 0, "Blizzard frame suppressed")
fire("TRADE_SKILL_SHOW")
check(AC.IsShown(), "window shown on TRADE_SKILL_SHOW")
check(AC.currentSkill == 164, "skill line detected as Blacksmithing")
check(#AC.entries == 5, "5 recipes scanned")
check(ArtisanCraftChar.known[164] and ArtisanCraftChar.known[164][104000], "known recipes saved per character")
check(AC.selected and AC.selected.spell == 104000, "first recipe selected")
check(AC.learned[164] and AC.learned[164].rank == 120, "skill lines read")

-- grouping
local function labels(list)
    local out = {}
    for _, e in ipairs(list) do if e.header then out[#out + 1] = e.label .. ":" .. e.count end end
    return table.concat(out, ",")
end
local bySource = L.BuildList(AC.entries, { groupBy = "source" })
check(labels(bySource) == "Boss recipes:2,Trainer:3", "group by source: " .. labels(bySource))
local byCat = L.BuildList(AC.entries, { groupBy = "category" })
check(labels(byCat) == "Weapons:2,Armor:3", "group by category: " .. labels(byCat))
local bySlot = L.BuildList(AC.entries, { groupBy = "slot" })
check(labels(bySlot):find("Main hand:2") and labels(bySlot):find("Feet:1"), "group by slot: " .. labels(bySlot))
-- search by name and reagent
check(labels(L.BuildList(AC.entries, { groupBy = "source", search = "boots" })) == "Trainer:1", "search by name")
check(labels(L.BuildList(AC.entries, { groupBy = "source", search = "doubloon" })) == "Boss recipes:1",
    "search by reagent")
-- toggles
check(labels(L.BuildList(AC.entries, { groupBy = "source", skillOnly = true })) == "Boss recipes:2,Trainer:2",
    "gives skill only hides trivial")
local hf = L.BuildList(AC.entries, { groupBy = "category", haveFirst = true })
check(hf[2].spell == 104000 and hf[3].spell == 110153, "have materials first keeps craftable first")
check(labels(L.BuildList(AC.entries, { groupBy = "source", kitsOnly = true })) == "Trainer:1", "upgrade kits filter")

-- UI wiring: list, detail, create
AC.RefreshList()
AC.UpdateDetail()
AC.qty = 1
AC.Select(AC.entries[1])
DoTradeSkill(AC.selected.index, AC.qty)
check(crafted[1] and crafted[1][1] == 2 and crafted[1][2] == 1, "create calls DoTradeSkill(index, n)")
check(not AC.InfoPanel():IsShown(), "info panel hidden while a trade skill is open")

------------------------------------------------------------------------------------------------------------
-- Gear planner
------------------------------------------------------------------------------------------------------------
local ctx = {
    class = "WARRIOR", level = 18, window = 5, skills = { [164] = 120, [186] = 131 }, known = ArtisanCraftChar.known,
    equipped = {}, onlyUpgrades = false, onlyMine = false,
}
for s = 1, 18 do ctx.equipped[s] = false end
check(select(1, L.Status(chant, ctx)) == L.STATUS_KNOWN, "status: known")
ctx.known = { [164] = { [104000] = true } }
check(select(1, L.Status(barb, ctx)) == L.STATUS_RECIPE, "status: recipe needed (120 >= 120)")
ctx.skills[164] = 100
local st, label = L.Status(barb, ctx)
check(st == L.STATUS_LOW and label == "Skill too low (100)", "status: skill too low")
ctx.skills[164] = 120
ctx.known = ArtisanCraftChar.known
local lw
for _, r in ipairs(Data.RecipesForSkill(165)) do lw = r break end
check(select(1, L.Status(lw, ctx)) == L.STATUS_NOPROF, "status: profession not learned")

check(L.CanWear("WARRIOR", 39, { class = 4, subclass = 3, invType = 5 }), "warrior wears mail")
check(not L.CanWear("WARRIOR", 39, { class = 4, subclass = 4, invType = 5 }), "no plate before 40")
check(L.CanWear("WARRIOR", 40, { class = 4, subclass = 4, invType = 5 }), "plate at 40")
check(not L.CanWear("MAGE", 60, { class = 4, subclass = 2, invType = 5 }), "mage cannot wear leather")
check(L.CanWear("MAGE", 60, { class = 4, subclass = 1, invType = 16 }), "cloaks for everyone")
check(not L.CanWear("MAGE", 60, { class = 4, subclass = 6, invType = 14 }), "mage cannot use shields")
check(not L.CanWear("PRIEST", 20, { class = 2, subclass = 7, invType = 13 }), "priest cannot use swords")
check(L.CanWear("ROGUE", 20, { class = 2, subclass = 15, invType = 13 }), "rogue uses daggers")

local buckets = L.PlannerBuckets(ctx)
local mh = buckets["Main hand"] or {}
local found
for _, row in ipairs(mh) do if row.recipe.spell == 104000 then found = row end end
check(found and found.status == L.STATUS_KNOWN, "Chanting Blade in Main hand, known")
for slot, rows in pairs(buckets) do
    for _, row in ipairs(rows) do
        local req = L.ItemLevelReq(row.item)
        if req < 13 or req > 23 then check(false, "level window violated: " .. row.item.name .. " " .. req) break end
        if not L.CanWear("WARRIOR", 18, row.item) then check(false, "unwearable row " .. row.item.name) break end
        if L.INVTYPE_SLOT[row.item.invType] ~= slot then check(false, "wrong slot " .. row.item.name) break end
    end
    for i = 2, #rows do
        if rows[i - 1].status > rows[i].status then check(false, "rows not sorted by status in " .. slot) break end
    end
end
-- only my professions
ctx.onlyMine = true
for _, rows in pairs(L.PlannerBuckets(ctx)) do
    for _, row in ipairs(rows) do
        if not ctx.skills[row.recipe.skill] then check(false, "onlyMine leaked " .. row.item.name) break end
    end
end
ctx.onlyMine = false
-- only upgrades: wearing ilvl 20 chest hides chest items of ilvl <= 20
ctx.onlyUpgrades = true
ctx.equipped[5] = 20
for _, row in ipairs(L.PlannerBuckets(ctx)["Chest"] or {}) do
    if row.item.ilvl <= 20 then check(false, "onlyUpgrades kept " .. row.item.name) break end
end
ctx.equipped[5] = false
local chestCount = #(L.PlannerBuckets(ctx)["Chest"] or {})
check(chestCount > 0, "empty chest slot: everything is an upgrade (" .. chestCount .. ")")
local best = L.PlannerCards(mh)
check(best and best.status == L.STATUS_KNOWN, "best craftable card is a known recipe")
check(L.NextGate(120, 200, 18) == "200 · gate quest", "next gate")
check(L.NextGate(100, 100, 18):find("gate quest at your trainer") ~= nil, "gate at cap")
check(L.NextGate(350, 350, 40):find("level 58") ~= nil, "expansion clamp")
local slots, nextLevel = L.SlotInfo(18)
check(slots == 2 and nextLevel == 20, "slot schedule")

-- planner UI
AC.SetView("slot")
AC.RefreshPlanner()
check(selectedTab == _G.ArtisanCraftFrameTab2, "By item slot selects the second bottom tab")
check(portraits[#portraits][2] == "player", "planner shows the player portrait")
check(_G.ArtisanCraftPlannerSlot1.itemTexture:find("Slot%-Head") ~= nil, "empty head slot shows its paper-doll picture")
check(_G.ArtisanCraftPlannerSlot5.itemTexture == "Interface\\Icons\\INV_Chest_Leather_01",
    "chest slot shows the equipped item icon")
_G.ArtisanCraftPlannerSlot1:Click()
check(_G.ArtisanCraftPlannerSlot1.selected.shown and not _G.ArtisanCraftPlannerSlot5.selected.shown,
    "clicking the head slot selects it")
_G.ArtisanCraftPlannerSlot5:Click()
AC.SetView("profession")
check(selectedTab == _G.ArtisanCraftFrameTab1, "By profession selects the first bottom tab")
check(portraits[#portraits][2] == "Interface\\Icons\\Trade_BlackSmithing", "Blacksmithing portrait icon")
check(_G.ArtisanCraftSkillTab1 and _G.ArtisanCraftSkillTab1.icon.text ~= nil, "profession side tab created")
check(_G.ArtisanCraftSkillTab1:GetAttribute("spell") == "Blacksmithing", "side tab casts the profession")
-- group by drop-down and collapsible headers
check(dropdownText[_G.ArtisanCraftGroupDropDown] == "Source", "Group by drop-down shows Source")
for k in pairs(menuButtons) do menuButtons[k] = nil end
_G.ArtisanCraftGroupDropDown.initialize()
check(#menuButtons == 3 and menuButtons[1].checked, "Group by menu lists 3 options, Source checked")
menuButtons[2].func({ value = "category" })
check(ArtisanCraftSettings.groupBy == "category" and dropdownText[_G.ArtisanCraftGroupDropDown] == "Category",
    "picking Category regroups")
ArtisanCraftSettings.groupBy = "source"
AC.UpdateToolbar()
AC.collapsed["Boss recipes"] = true
AC.RefreshList()
local function upvalue(fn, wanted)
    for i = 1, 60 do
        local name, value = debug.getupvalue(fn, i)
        if not name then return nil end
        if name == wanted then return value end
    end
end
local rowsShown = #upvalue(AC.UpdateList, "listData")
check(rowsShown == 5, "collapsed group keeps its header, hides its 2 recipes (" .. rowsShown .. " rows)")
AC.collapsed["Boss recipes"] = nil
AC.RefreshList()
-- reagent buttons: count "have /need" like the stock window
AC.Select(AC.entries[1])
check(_G.ArtisanCraftReagent1Count.text == "9 /8" and _G.ArtisanCraftReagent1Name.text == "Bronze Bar",
    "reagent button shows have /need and the name")
check(_G.ArtisanCraftReagent2.from.text == "Ragefire Chasm bosses", "reagent hint under the name")

------------------------------------------------------------------------------------------------------------
-- Close, fallback, slash
------------------------------------------------------------------------------------------------------------
CloseTradeSkill()
tick(0.3)
check(not AC.IsShown(), "window closes after TRADE_SKILL_CLOSE")
SlashCmdList.ARTISANCRAFT("")
check(AC.IsShown(), "/acraft opens the window without a trade skill")
check(AC.InfoPanel():IsShown(), "info panel when nothing is open")
SlashCmdList.ARTISANCRAFT("")
check(not AC.IsShown(), "/acraft toggles it closed")
SlashCmdList.ARTISANCRAFT("blizzard")
tradeOpen = true
TradeSkillFrame_Show()
check(blizzardShown == 1, "fallback shows the Blizzard frame")
fire("TRADE_SKILL_SHOW")
check(not AC.IsShown(), "fallback: our window stays closed")
SlashCmdList.ARTISANCRAFT("blizzard")
SlashCmdList.ARTISANCRAFT("scale 0.9")
check(ArtisanCraftSettings.scale == 0.9, "scale setting")

for _, t in ipairs({ "UIPanelButtonTemplate", "UICheckButtonTemplate", "InputBoxTemplate", "ItemButtonTemplate",
    "LargeItemButtonTemplate", "CharacterFrameTabButtonTemplate", "UIDropDownMenuTemplate", "UIPanelCloseButton",
    "WhoFrameColumnHeaderTemplate", "FauxScrollFrameTemplate", "SecureActionButtonTemplate" }) do
    check(templatesUsed[t], "native template used: " .. t)
end

print(("%d checks, %d failures"):format(checks, failures))
os.exit(failures == 0 and 0 or 1)
