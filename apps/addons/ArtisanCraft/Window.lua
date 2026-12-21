-- ArtisanCraft: main window in the stock trade skill look (portrait frame, profession side tabs, header band,
-- recipe list, detail with reagent buttons, bottom button bar, "By profession" / "By item slot" tabs).
local AC = ArtisanCraft
local W, Data, L = AC.W, AC.Data, AC.Logic
local COL = AC.COLOR
local IN = W.INNER

local WIDTH, HEIGHT = 960, 620
local LIST_W, ROW_H = 340, 20
local TAB_STEP = 44                  -- side tab spacing (spell book: 32 px tab + gap)

local frame                          -- ArtisanCraftFrame
local listRows, listData = {}, {}
local detail, header, toolbar, info, list, bar
local railButtons = {}
local scanTip

AC.entries = {}                      -- last trade skill scan
AC.qty = 1
AC.collapsed = {}                    -- collapsed list groups, by label

local function settings() return ArtisanCraftSettings end

-- Regions have no SetShown in 3.3.5.
local function shown(region, on)
    if on then region:Show() else region:Hide() end
end

local GROUPS = { { "source", "Source" }, { "category", "Category" }, { "slot", "Item slot" } }

------------------------------------------------------------------------------------------------------------
-- Portrait and title
------------------------------------------------------------------------------------------------------------
function AC.UpdatePortrait()
    if not frame then return end
    local skill = AC.currentSkill
    if settings().view ~= "slot" and skill then
        SetPortraitToTexture(frame.portrait:GetName(), AC.ICON[skill] or AC.ICON_UNKNOWN)
        frame.titleText:SetText(AC.tradeOpen and AC.tradeName or Data.SkillName(skill))
    else
        SetPortraitTexture(frame.portrait, "player")
        frame.titleText:SetText(settings().view == "slot" and "Crafted Gear by Item Slot" or "Professions")
    end
end

function AC.UpdateSlots()
    if not frame then return end
    local level = UnitLevel("player") or 1
    local slots, nextLevel = L.SlotInfo(level)
    local used = 0
    for skill in pairs(AC.learned or {}) do
        if Data.IsPrimary(skill) then used = used + 1 end
    end
    local text = "Primary professions: " .. AC.ColorText(COL.white, used .. " / " .. slots)
    if nextLevel then
        local nth = ({ "1st", "2nd", "3rd" })[slots + 1] or ((slots + 1) .. "th")
        text = text .. "  (" .. nth .. " at level " .. nextLevel .. ")"
    end
    frame.slotText:SetText(text)
end

------------------------------------------------------------------------------------------------------------
-- Profession side tabs (spell book skill line tab look, on the right edge)
------------------------------------------------------------------------------------------------------------
-- A CheckButton dressed like SpellBookSkillLineTabTemplate; secure when the tab casts a profession spell.
local function sideTab(name, secure)
    local b = CreateFrame("CheckButton", name, frame, secure and "SecureActionButtonTemplate" or nil)
    b:SetWidth(32)
    b:SetHeight(32)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    bg:SetWidth(64)
    bg:SetHeight(64)
    bg:SetPoint("TOPLEFT", -3, 11)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetNormalTexture(b.icon)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints()
    local checked = b:CreateTexture(nil, "OVERLAY")
    checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    checked:SetBlendMode("ADD")
    checked:SetAllPoints()
    b:SetCheckedTexture(checked)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function railButton(i)
    local b = railButtons[i]
    if b then return b end
    b = sideTab("ArtisanCraftSkillTab" .. i, true)
    b:RegisterForClicks("AnyUp")
    b:HookScript("OnClick", function(self)
        AC.pendingSkill = self.skill
        self:SetChecked(self.skill == AC.currentSkill)
        if not self:GetAttribute("type") then
            AC.SetView("profession")
            AC.ShowInfo(self.skill)
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Data.SkillName(self.skill), 1, 1, 1)
        local s = AC.learned[self.skill]
        if s then GameTooltip:AddLine(L.RankName(s.max) .. "  " .. s.rank .. " / " .. s.max, 1, 0.82, 0) end
        if not self:GetAttribute("type") then
            GameTooltip:AddLine("Gathering profession: no crafting window", 0.5, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)
    railButtons[i] = b
    return b
end

-- Learned professions from the skill lines: AC.learned[skill] = {rank, max, index}.
function AC.ReadSkillLines()
    local names = {}
    for skill, s in pairs(Data.Skills()) do
        names[Data.str(s[1])] = skill                 -- English (RecipeDB)
        names[Data.SkillName(skill)] = skill          -- client locale
    end
    AC.learned = AC.learned and AC.wipe(AC.learned) or {}
    local i = 1
    while i <= GetNumSkillLines() do
        local _, isHeader, isExpanded = GetSkillLineInfo(i)
        if isHeader and not isExpanded then ExpandSkillHeader(i) end
        i = i + 1
    end
    for j = 1, GetNumSkillLines() do
        local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(j)
        local skill = not isHeader and names[name]
        if skill then AC.learned[skill] = { rank = rank + (modifier or 0), max = maxRank, index = j } end
    end
    return AC.learned
end

function AC.UpdateRail()
    if not frame then return end
    if InCombatLockdown() then AC.railDirty = true; return end
    AC.railDirty = nil
    AC.ReadSkillLines()
    local prim, sec = {}, {}
    for skill in pairs(AC.learned) do
        if Data.IsPrimary(skill) then prim[#prim + 1] = skill else sec[#sec + 1] = skill end
    end
    table.sort(prim)
    table.sort(sec)
    for _, b in ipairs(railButtons) do b:Hide() end
    local y, n = -50, 0
    for _, group in ipairs({ prim, sec }) do
        for _, skill in ipairs(group) do
            n = n + 1
            local b = railButton(n)
            b.skill = skill
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, y)
            b.icon:SetTexture(AC.ICON[skill] or AC.ICON_UNKNOWN)
            local cast = Data.SkillCastSpell(skill)
            local spellName = cast > 0 and GetSpellInfo(cast)
            if spellName then
                b:SetAttribute("type", "spell")
                b:SetAttribute("spell", spellName)
            else
                b:SetAttribute("type", nil)
                b:SetAttribute("spell", nil)
            end
            b:SetChecked(skill == AC.currentSkill and settings().view ~= "slot")
            b:Show()
            y = y - TAB_STEP
        end
        if #group > 0 then y = y - 10 end
    end
    local missing = {}
    for skill in pairs(Data.Skills()) do
        if not AC.learned[skill] then missing[#missing + 1] = skill end
    end
    table.sort(missing)
    AC.unlearned = missing
    local more = frame.moreTab
    more:ClearAllPoints()
    more:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, y)
    shown(more, #missing > 0)
    AC.UpdateSlots()
end

-- Tooltip of the "not learned" tab.
function AC.ToggleUnlearned()
    local more = frame.moreTab
    if GameTooltip:IsOwned(more) then GameTooltip:Hide() return end
    GameTooltip:SetOwner(more, "ANCHOR_RIGHT")
    GameTooltip:SetText(#(AC.unlearned or {}) .. " professions not learned", 1, 1, 1)
    for _, skill in ipairs(AC.unlearned or {}) do
        local n = #Data.RecipesForSkill(skill)
        GameTooltip:AddDoubleLine(Data.SkillName(skill), n > 0 and (n .. " recipes") or "", 1, 0.82, 0, 0.5, 0.5, 0.5)
    end
    local slots = L.SlotInfo(UnitLevel("player") or 1)
    local used = 0
    for skill in pairs(AC.learned) do if Data.IsPrimary(skill) then used = used + 1 end end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(used < slots and "You have a free primary slot: visit a trainer."
        or "All primary slots are in use.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

local function buildMoreTab()
    local more = sideTab("ArtisanCraftSkillTabMore", false)
    more.icon:SetTexture(AC.ICON_UNKNOWN)
    more:SetScript("OnEnter", function() AC.ToggleUnlearned() end)
    more:SetScript("OnClick", function(self) self:SetChecked(false) end)
    frame.moreTab = more
end

------------------------------------------------------------------------------------------------------------
-- Header band: rank bar, next gate, salvage
------------------------------------------------------------------------------------------------------------
local function buildHeader(parent)
    header = CreateFrame("Frame", nil, parent)
    header:SetPoint("TOPLEFT", 66, -22)
    header:SetPoint("TOPRIGHT", -12, -22)
    header:SetHeight(26)

    header.rank = W.Text(header, "GameFontNormalSmall")
    header.rank:SetPoint("LEFT", 0, 0)
    header.rank:SetWidth(88)

    -- the trade skill rank bar (TradeSkillRankFrame)
    local sb = CreateFrame("StatusBar", nil, header)
    sb:SetWidth(230)
    sb:SetHeight(14)
    sb:SetPoint("LEFT", header.rank, "RIGHT", 6, 0)
    sb:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    sb:SetStatusBarColor(0.25, 0.25, 0.75)
    sb:SetMinMaxValues(0, 1)
    sb:SetValue(0)
    local bg = sb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(1, 1, 1, 0.2)
    local border = sb:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder")
    border:SetWidth(239)
    border:SetHeight(27)
    border:SetPoint("LEFT", -5, 0)
    header.skill = W.Text(sb, "GameFontHighlightSmall", "CENTER")
    header.skill:SetPoint("CENTER", 0, 1)
    header.bar = sb

    header.gate = W.Text(header, "GameFontHighlightSmall")
    header.gate:SetPoint("LEFT", sb, "RIGHT", 14, 0)

    header.salvage = W.Button(header, "Salvage", 130, 22, "SecureActionButtonTemplate")
    header.salvage:SetPoint("RIGHT", 0, 0)
    header.salvage:RegisterForClicks("AnyUp")
    header.salvage.tooltip = "Salvage an item from your bags into crafting materials"
end

function AC.UpdateHeader()
    if not header then return end
    local skill = AC.currentSkill
    local name, rank, maxRank
    if AC.tradeOpen and AC.tradeName then
        name, rank, maxRank = AC.tradeName, AC.tradeRank, AC.tradeMax
    elseif skill and AC.learned and AC.learned[skill] then
        name, rank, maxRank = Data.SkillName(skill), AC.learned[skill].rank, AC.learned[skill].max
    end
    if not name then
        header.rank:SetText("")
        header.skill:SetText("")
        header.gate:SetText("Pick a profession tab on the right.")
        header.bar:SetMinMaxValues(0, 1)
        header.bar:SetValue(0)
    else
        header.rank:SetText(L.RankName(maxRank or 0))
        header.skill:SetText((rank or 0) .. " / " .. (maxRank or 0))
        header.gate:SetText("Next gate: " .. AC.ColorText(COL.white, L.NextGate(rank, maxRank, UnitLevel("player"))))
        header.bar:SetMinMaxValues(0, math.max(1, maxRank or 1))
        header.bar:SetValue(rank or 0)
    end
    -- salvage (secure; attributes only out of combat)
    if not InCombatLockdown() then
        local sid = skill and AC.SALVAGE[skill]
        local sname = sid and GetSpellInfo(sid)
        local known = sname and (IsSpellKnown and IsSpellKnown(sid) or GetSpellInfo(sname))
        if known then
            header.salvage:SetAttribute("type", "spell")
            header.salvage:SetAttribute("spell", sname)
            header.salvage:SetText(sname)
            header.salvage:Show()
        else
            header.salvage:SetAttribute("type", nil)
            header.salvage:Hide()
        end
    end
    local hasKits = false
    for _, r in ipairs(skill and Data.RecipesForSkill(skill) or {}) do
        if Data.IsUpgradeKit(r) then hasKits = true; break end
    end
    if not hasKits then AC.kitsOnly = false end
    shown(toolbar.kits, hasKits)
    toolbar.kits:SetChecked(AC.kitsOnly)
    AC.UpdatePortrait()
end

------------------------------------------------------------------------------------------------------------
-- Toolbar (second row of the band): search, Group by drop-down, filters
------------------------------------------------------------------------------------------------------------
local function groupLabel(key)
    for _, o in ipairs(GROUPS) do if o[1] == key then return o[2] end end
    return GROUPS[1][2]
end

local function initGroupMenu()
    for _, o in ipairs(GROUPS) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = o[2]
        info.value = o[1]
        info.checked = settings().groupBy == o[1]
        info.func = function(self)
            settings().groupBy = self.value
            AC.UpdateToolbar()
            AC.RefreshList()
        end
        UIDropDownMenu_AddButton(info)
    end
end

local function buildToolbar(parent)
    toolbar = CreateFrame("Frame", nil, parent)
    toolbar:SetPoint("TOPLEFT", 70, -52)
    toolbar:SetPoint("TOPRIGHT", -12, -52)
    toolbar:SetHeight(26)

    toolbar.search = W.SearchBox(toolbar, "ArtisanCraftSearch", 170, "Search recipes or reagents", function(text)
        AC.search = text
        AC.RefreshList()
    end)
    toolbar.search:SetPoint("LEFT", 6, 0)

    local gl = W.Text(toolbar, "GameFontNormalSmall")
    gl:SetPoint("LEFT", toolbar.search, "RIGHT", 14, 0)
    gl:SetText("Group by:")
    local dd = CreateFrame("Frame", "ArtisanCraftGroupDropDown", toolbar, "UIDropDownMenuTemplate")
    dd:SetPoint("LEFT", gl, "RIGHT", -12, -2)
    UIDropDownMenu_SetWidth(dd, 80)
    UIDropDownMenu_Initialize(dd, initGroupMenu)
    toolbar.group = dd

    toolbar.have = W.Check(toolbar, "Have materials first", function(on)
        settings().haveFirst = on
        AC.RefreshList()
    end)
    toolbar.have:SetPoint("LEFT", dd, "RIGHT", -6, 2)
    toolbar.skillUp = W.Check(toolbar, "Gives skill only", function(on)
        settings().skillOnly = on
        AC.RefreshList()
    end)
    toolbar.skillUp:SetPoint("LEFT", toolbar.have.text, "RIGHT", 10, -1)
    toolbar.kits = W.Check(toolbar, "Upgrade kits only", function(on)
        AC.kitsOnly = on
        AC.RefreshList()
    end)
    toolbar.kits.tooltip = "Show only upgrade-kit recipes"
    toolbar.kits:SetPoint("LEFT", toolbar.skillUp.text, "RIGHT", 10, -1)
end

function AC.UpdateToolbar()
    UIDropDownMenu_SetSelectedValue(toolbar.group, settings().groupBy)
    UIDropDownMenu_SetText(toolbar.group, groupLabel(settings().groupBy))
    toolbar.have:SetChecked(settings().haveFirst)
    toolbar.skillUp:SetChecked(settings().skillOnly)
end

------------------------------------------------------------------------------------------------------------
-- Recipe list
------------------------------------------------------------------------------------------------------------
local function rowOnClick(self)
    local e = self.entry
    if not e then return end
    if e.header then
        AC.collapsed[e.label] = not AC.collapsed[e.label] or nil
        AC.RefreshList()
        return
    end
    if IsModifiedClick("CHATLINK") then
        local link = GetTradeSkillRecipeLink(e.index)
        if link then ChatEdit_InsertLink(link) end
        return
    end
    AC.Select(e)
end

local function makeRow(i)
    local b = CreateFrame("Button", nil, list)
    b:SetHeight(ROW_H)
    b:SetPoint("TOPLEFT", list, "TOPLEFT", 8, -6 - (i - 1) * ROW_H)
    b:SetPoint("RIGHT", list.scroll, "RIGHT", 0, 0)
    -- selection: the trade skill list's highlight bar tinted with the difficulty color
    b.sel = b:CreateTexture(nil, "BACKGROUND")
    b.sel:SetTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
    b.sel:SetAllPoints()
    b.sel:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetWidth(18)
    b.icon:SetHeight(18)
    b.icon:SetPoint("LEFT", 2, 0)
    b.meta = W.Text(b, "GameFontDisableSmall", "RIGHT")
    b.meta:SetWidth(100)
    b.meta:SetPoint("RIGHT", -4, 0)
    b.name = W.Text(b, "GameFontNormal")
    b.name:SetHeight(ROW_H)
    b.name:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
    b.name:SetPoint("RIGHT", b.meta, "LEFT", -4, 0)
    -- header look: plus / minus button and the group label (ClassTrainerSkillButtonTemplate)
    b.expand = b:CreateTexture(nil, "ARTWORK")
    b.expand:SetWidth(16)
    b.expand:SetHeight(16)
    b.expand:SetPoint("LEFT", 3, 0)
    b.hLabel = W.Text(b, "GameFontNormal")
    b.hLabel:SetPoint("LEFT", b.expand, "RIGHT", 4, 0)
    b.hCount = W.Text(b, "GameFontDisableSmall", "RIGHT")
    b.hCount:SetPoint("RIGHT", -4, 0)
    b:SetScript("OnClick", rowOnClick)
    b:SetScript("OnEnter", function(self)
        local e = self.entry
        if e and not e.header then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetTradeSkillItem(e.index)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    listRows[i] = b
    return b
end

local function metaText(e)
    if settings().groupBy == "source" then
        return L.SlotOf(e)
    end
    return Data.SourceBadge(e.record)
end

function AC.UpdateList()
    if not list then return end
    local n = #listData
    local visible = #listRows
    FauxScrollFrame_Update(list.scroll, n, visible, ROW_H)
    local offset = FauxScrollFrame_GetOffset(list.scroll)
    for i = 1, visible do
        local b = listRows[i]
        local e = listData[i + offset]
        b.entry = e
        if not e then
            b:Hide()
        else
            b:Show()
            local isHeader = e.header and true or false
            for _, k in ipairs({ "icon", "name", "meta" }) do shown(b[k], not isHeader) end
            for _, k in ipairs({ "expand", "hLabel", "hCount" }) do shown(b[k], isHeader) end
            if isHeader then
                b.expand:SetTexture(AC.collapsed[e.label] and "Interface\\Buttons\\UI-PlusButton-Up"
                    or "Interface\\Buttons\\UI-MinusButton-Up")
                b.hLabel:SetText(e.label)
                b.hCount:SetText(e.count)
                b.sel:Hide()
            else
                local d = AC.DIFF[e.difficulty] or AC.DIFF.trivial
                b.name:SetText(e.numAvailable > 0 and (e.name .. " [" .. e.numAvailable .. "]") or e.name)
                W.SetColor(b.name, d.color)
                b.meta:SetText(metaText(e))
                b.icon:SetTexture(e.icon or AC.ICON_UNKNOWN)
                local sel = AC.selected and AC.selected.index == e.index
                b.sel:SetVertexColor(d.color[1], d.color[2], d.color[3])
                shown(b.sel, sel)
            end
        end
    end
end

local function buildList(parent)
    list = W.Inset(parent)
    list:SetPoint("TOPLEFT", IN.left + 6, -IN.top - 6)
    list:SetPoint("BOTTOMLEFT", IN.left + 6, IN.bottom + 6)
    list:SetWidth(LIST_W)
    local scroll = CreateFrame("ScrollFrame", "ArtisanCraftListScroll", list, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", -30, 6)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, AC.UpdateList)
    end)
    list.scroll = scroll
    local rows = math.floor((HEIGHT - IN.top - IN.bottom - 24) / ROW_H)
    for i = 1, rows do makeRow(i) end
end

-- Collapsed groups keep their header (with the count) and drop their recipes.
function AC.RefreshList()
    if not frame or not frame:IsShown() then return end
    local s = settings()
    local full = L.BuildList(AC.entries, {
        groupBy = s.groupBy, search = AC.search, haveFirst = s.haveFirst, skillOnly = s.skillOnly,
        kitsOnly = AC.kitsOnly,
    })
    listData = {}
    local skip = false
    for _, e in ipairs(full) do
        if e.header then
            skip = AC.collapsed[e.label]
            listData[#listData + 1] = e
        elseif not skip then
            listData[#listData + 1] = e
        end
    end
    AC.UpdateList()
end

------------------------------------------------------------------------------------------------------------
-- Detail panel
------------------------------------------------------------------------------------------------------------
local MAX_LINES, MAX_REAGENTS = 9, 8

-- Reagent button: LargeItemButtonTemplate (icon, count, quest item name frame) widened, with a hint line.
local function reagentButton(parent, j)
    local name = "ArtisanCraftReagent" .. j
    local b = CreateFrame("Button", name, parent, "LargeItemButtonTemplate")
    b.icon = _G[name .. "IconTexture"]
    b.count = _G[name .. "Count"]
    b.name = _G[name .. "Name"]
    -- the 128 px name frame stretched in three slices so the box follows the button width
    _G[name .. "NameFrame"]:Hide()
    local file = "Interface\\QuestFrame\\UI-QuestItemNameFrame"
    local left = b:CreateTexture(nil, "BACKGROUND")
    left:SetTexture(file)
    left:SetTexCoord(0, 0.1875, 0, 1)
    left:SetWidth(24)
    left:SetHeight(64)
    left:SetPoint("LEFT", b.icon, "RIGHT", -10, 0)
    local right = b:CreateTexture(nil, "BACKGROUND")
    right:SetTexture(file)
    right:SetTexCoord(0.8125, 1, 0, 1)
    right:SetWidth(24)
    right:SetHeight(64)
    right:SetPoint("RIGHT", b, "RIGHT", 10, 0)
    local mid = b:CreateTexture(nil, "BACKGROUND")
    mid:SetTexture(file)
    mid:SetTexCoord(0.1875, 0.8125, 0, 1)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    b.frameParts = { left, mid, right }
    b.name:ClearAllPoints()
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -4)
    b.name:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    b.name:SetHeight(14)
    b.from = W.Text(b, "GameFontDisableSmall")
    b.from:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3)
    b.from:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    b.from:SetHeight(12)
    b.j = j
    b:SetScript("OnEnter", function(self)
        if AC.selected then
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:SetTradeSkillItem(AC.selected.index, self.j)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if AC.selected then
            local link = GetTradeSkillReagentItemLink(AC.selected.index, self.j)
            if link then HandleModifiedItemClick(link) end
        end
    end)
    return b
end

local function buildDetail(parent)
    detail = CreateFrame("Frame", nil, parent)
    detail:SetPoint("TOPLEFT", list, "TOPRIGHT", 12, -2)
    detail:SetPoint("BOTTOMRIGHT", -IN.right - 8, IN.bottom + 6)

    detail.icon = W.ItemButton(detail, "ArtisanCraftDetailIcon")
    detail.icon:SetPoint("TOPLEFT", 2, -2)
    detail.icon:SetScript("OnEnter", function(self)
        if AC.selected then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetTradeSkillItem(AC.selected.index)
            GameTooltip:Show()
        end
    end)
    detail.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detail.icon:SetScript("OnClick", function()
        if AC.selected then HandleModifiedItemClick(GetTradeSkillItemLink(AC.selected.index)) end
    end)

    detail.diff = W.Text(detail, "GameFontHighlightSmall", "RIGHT")
    detail.diff:SetPoint("TOPRIGHT", 0, -4)
    detail.name = W.Text(detail, "GameFontNormalLarge")
    detail.name:SetPoint("TOPLEFT", detail.icon, "TOPRIGHT", 10, -1)
    detail.name:SetPoint("RIGHT", detail.diff, "LEFT", -10, 0)
    detail.name:SetHeight(16)
    detail.tools = W.Text(detail, "GameFontHighlightSmall")
    detail.tools:SetPoint("TOPLEFT", detail.name, "BOTTOMLEFT", 0, -3)
    detail.tools:SetPoint("RIGHT", detail, "RIGHT", 0, 0)
    -- source line (hover for the bosses and the recipe item)
    local badge = CreateFrame("Button", nil, detail)
    badge:SetHeight(14)
    badge:SetPoint("TOPLEFT", detail.tools, "BOTTOMLEFT", 0, -3)
    badge:SetPoint("RIGHT", detail, "RIGHT", 0, 0)
    badge.text = W.Text(badge, "GameFontNormalSmall")
    badge.text:SetPoint("LEFT")
    badge:SetScript("OnEnter", function(self)
        local r = AC.selected and AC.selected.record
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(Data.SourceBadge(r), 1, 0.82, 0)
        if r.srcB ~= "" then GameTooltip:AddLine(r.srcB, 1, 1, 1, true) end
        if r.recipeItem > 0 then
            GameTooltip:AddLine("Recipe: " .. Data.ItemName(r.recipeItem), 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    badge:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detail.badge = badge

    detail.lines = {}
    for i = 1, MAX_LINES do
        local t = W.Text(detail, "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", 4, -58 - (i - 1) * 13)
        t:SetPoint("RIGHT", detail, "RIGHT", -4, 0)
        detail.lines[i] = t
    end

    detail.rTitle = W.Text(detail, "GameFontNormalSmall")
    detail.rTitle:SetText("Reagents:")
    detail.reagents = {}
    for j = 1, MAX_REAGENTS do detail.reagents[j] = reagentButton(detail, j) end
end

-- Bottom button bar: Create All, the quantity stepper and Create (like TradeSkillFrame).
local function buildBar(parent)
    bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("BOTTOMLEFT", 10, 8)
    bar:SetPoint("BOTTOMRIGHT", -8, 8)
    bar:SetHeight(22)

    bar.create = W.Button(bar, CREATE or "Create", 80)
    bar.create:SetPoint("RIGHT", 0, 0)
    bar.create:SetScript("OnClick", function()
        if AC.selected then DoTradeSkill(AC.selected.index, AC.qty) end
    end)
    local inc = CreateFrame("Button", nil, bar)
    inc:SetWidth(23)
    inc:SetHeight(22)
    inc:SetPoint("RIGHT", bar.create, "LEFT", -3, 0)
    inc:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    inc:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
    inc:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled")
    inc:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    local qty = CreateFrame("EditBox", "ArtisanCraftQuantity", bar, "InputBoxTemplate")
    qty:SetWidth(30)
    qty:SetHeight(20)
    qty:SetPoint("RIGHT", inc, "LEFT", -2, 0)
    qty:SetAutoFocus(false)
    qty:SetNumeric(true)
    qty:SetMaxLetters(3)
    qty:SetJustifyH("CENTER")
    qty:SetScript("OnTextChanged", function(self)
        local v = tonumber(self:GetText())
        if v and v > 0 then AC.qty = v end
    end)
    qty:SetScript("OnEditFocusLost", function(self) self:SetText(AC.qty) end)
    qty:SetScript("OnEnterPressed", qty.ClearFocus)
    local dec = CreateFrame("Button", nil, bar)
    dec:SetWidth(23)
    dec:SetHeight(22)
    dec:SetPoint("RIGHT", qty, "LEFT", -6, 0)
    dec:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    dec:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    dec:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Disabled")
    dec:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    inc:SetScript("OnClick", function()
        AC.qty = math.min(999, AC.qty + (IsShiftKeyDown() and 10 or 1))
        qty:SetText(AC.qty)
    end)
    dec:SetScript("OnClick", function()
        AC.qty = math.max(1, AC.qty - (IsShiftKeyDown() and 10 or 1))
        qty:SetText(AC.qty)
    end)
    inc.tooltip, dec.tooltip = "Shift: 10 more", "Shift: 10 less"
    bar.createAll = W.Button(bar, CREATE_ALL or "Create All", 80)
    bar.createAll:SetPoint("RIGHT", dec, "LEFT", -3, 0)
    bar.createAll:SetScript("OnClick", function()
        local e = AC.selected
        if e and e.numAvailable > 0 then
            AC.qty = e.numAvailable
            AC.UpdateDetail()
            DoTradeSkill(e.index, e.numAvailable)
        end
    end)
    qty:SetText(AC.qty)
    detail.qty = qty
    detail.create = bar.create
    detail.createAll = bar.createAll
end

-- Tooltip lines of the selected recipe (read from a hidden scanning tooltip).
local function tooltipLines(index)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "ArtisanCraftScanTip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    scanTip:SetTradeSkillItem(index)
    local out = {}
    for i = 2, scanTip:NumLines() do
        local left = _G["ArtisanCraftScanTipTextLeft" .. i]
        local right = _G["ArtisanCraftScanTipTextRight" .. i]
        local lt = left and left:GetText()
        local rt = right and right:IsShown() and right:GetText()
        if lt and lt ~= "" and lt ~= " " then
            local r, g, b = left:GetTextColor()
            out[#out + 1] = { (rt and rt ~= "") and (lt .. "  ·  " .. rt) or lt, r, g, b }
        end
    end
    scanTip:Hide()
    return out
end

function AC.UpdateDetail()
    if not detail then return end
    local e = AC.selected
    if not e then
        detail:Hide()
        bar.create:Disable()
        bar.createAll:Disable()
        return
    end
    detail:Show()
    local r = e.record
    local link = GetTradeSkillItemLink(e.index)
    local quality = link and select(3, GetItemInfo(link))
    local it = r and Data.Item(r.item)
    quality = quality or (it and it.quality) or 1
    local qc = AC.QualityColor(quality)
    SetItemButtonTexture(detail.icon, e.icon)
    local minMade, maxMade = 1, 1
    if GetTradeSkillNumMade then minMade, maxMade = GetTradeSkillNumMade(e.index) end
    if maxMade and maxMade > 1 then
        detail.icon.count:SetText(minMade == maxMade and minMade or (minMade .. "-" .. maxMade))
        detail.icon.count:Show()
    else
        detail.icon.count:Hide()
    end
    W.SetGlow(detail.icon, quality)
    detail.name:SetText(e.name)
    W.SetColor(detail.name, qc)

    -- tools and spell focus, missing ones in red (as the stock "Requires:" line)
    local tools = { GetTradeSkillTools(e.index) }
    local parts = {}
    for i = 1, #tools, 2 do
        local name, has = tools[i], tools[i + 1]
        if name then parts[#parts + 1] = AC.ColorText(has and COL.white or COL.red, name) end
    end
    detail.tools:SetText(AC.ColorText(COL.gold, REQUIRES_LABEL or "Requires:") .. " " ..
        (#parts > 0 and table.concat(parts, ", ") or AC.ColorText(COL.grey, "nothing")))
    detail.badge.text:SetText(Data.SourceBadge(r))

    local lines = tooltipLines(e.index)
    local shownLines = 0
    for i = 1, MAX_LINES do
        local t = detail.lines[i]
        local l = lines[i]
        if l then
            t:SetText(l[1])
            t:SetTextColor(l[2], l[3], l[4])
            t:Show()
            shownLines = i
        else
            t:Hide()
        end
    end

    local d = AC.DIFF[e.difficulty] or AC.DIFF.trivial
    detail.diff:SetText(d.label)
    W.SetColor(detail.diff, d.color)

    -- reagents (2 columns)
    local top = -58 - shownLines * 13 - 10
    detail.rTitle:ClearAllPoints()
    detail.rTitle:SetPoint("TOPLEFT", 2, top)
    local nr = GetTradeSkillNumReagents(e.index) or 0
    local dw = detail:GetWidth()
    local colW = math.floor(((dw and dw > 100) and dw or (WIDTH - LIST_W - 60)) / 2) - 6
    for j = 1, MAX_REAGENTS do
        local b = detail.reagents[j]
        if j <= nr then
            local name, texture, need, have = GetTradeSkillReagentInfo(e.index, j)
            local rlink = GetTradeSkillReagentItemLink(e.index, j)
            local rid = AC.ItemFromLink(rlink)
            if not name and rid then name = Data.ItemName(rid) end
            need, have = need or 0, have or 0
            local col, row = (j - 1) % 2, math.floor((j - 1) / 2)
            b:ClearAllPoints()
            b:SetWidth(colW)
            b:SetPoint("TOPLEFT", detail, "TOPLEFT", 2 + col * (colW + 12), top - 16 - row * 46)
            SetItemButtonTexture(b, texture)
            b.name:SetText(name or "?")
            b.from:SetText(rid and Data.ReagentHint(rid) or "")
            b.count:SetText((have >= 100 and "*" or have) .. " /" .. need)
            if have < need then
                SetItemButtonTextureVertexColor(b, 0.5, 0.5, 0.5)
                W.SetColor(b.name, COL.grey)
                for _, p in ipairs(b.frameParts) do p:SetVertexColor(0.5, 0.5, 0.5) end
            else
                SetItemButtonTextureVertexColor(b, 1, 1, 1)
                W.SetColor(b.name, COL.white)
                for _, p in ipairs(b.frameParts) do p:SetVertexColor(1, 1, 1) end
            end
            b:Show()
        else
            b:Hide()
        end
    end

    detail.qty:SetText(AC.qty)
    local canMake = e.numAvailable > 0 and not (IsTradeSkillLinked and IsTradeSkillLinked())
    if canMake then bar.create:Enable() bar.createAll:Enable() else bar.create:Disable() bar.createAll:Disable() end
end

function AC.Select(e)
    if AC.selected ~= e then AC.qty = 1 end
    AC.selected = e
    AC.selectedSpell = e and e.spell
    if e and SelectTradeSkill then SelectTradeSkill(e.index) end
    AC.UpdateList()
    AC.UpdateDetail()
end

------------------------------------------------------------------------------------------------------------
-- Info panel (gathering professions, nothing open): replaces the list and the detail
------------------------------------------------------------------------------------------------------------
local function buildInfo(parent)
    info = CreateFrame("Frame", nil, parent)
    info:SetPoint("TOPLEFT", IN.left + 20, -IN.top - 20)
    info:SetPoint("BOTTOMRIGHT", -IN.right - 20, IN.bottom + 20)
    info.title = W.Text(info, "GameFontNormalLarge")
    info.title:SetPoint("TOPLEFT", 0, 0)
    info.body = W.Text(info, "GameFontHighlight")
    info.body:SetPoint("TOPLEFT", info.title, "BOTTOMLEFT", 0, -12)
    info.body:SetWidth(540)
    info.body:SetJustifyV("TOP")
    info.planner = W.Button(info, "Open gear planner", 150)
    info.planner:SetPoint("TOPLEFT", info.body, "BOTTOMLEFT", 0, -16)
    info.planner:SetScript("OnClick", function() AC.SetView("slot") end)
    info:SetScript("OnShow", function()
        list:Hide()
        detail:Hide()
        bar:Hide()
    end)
    info:SetScript("OnHide", function()
        list:Show()
        bar:Show()
        AC.UpdateDetail()
    end)
    info:Hide()
end

function AC.ShowInfo(skill)
    AC.currentSkill = skill
    AC.tradeName = nil
    AC.entries = {}
    AC.selected = nil
    AC.RefreshList()
    AC.UpdateDetail()
    AC.UpdateHeader()
    AC.UpdateRail()
    if not skill then
        info.title:SetText("No profession window is open")
        info.body:SetText("Click a profession tab on the right to open it. Gathering professions have no crafting " ..
            "window; the gear planner (\"By item slot\" below) shows what every profession can make for your " ..
            "item slots.")
    else
        local s = AC.learned[skill]
        info.title:SetText(Data.SkillName(skill))
        local n = #Data.RecipesForSkill(skill)
        local text = s and (s.rank .. " / " .. s.max .. "   ·   Next gate: " ..
            L.NextGate(s.rank, s.max, UnitLevel("player"))) or ""
        if n == 0 then
            text = text .. "\n\nGathering profession: there is no crafting window. Gather to raise your skill; the " ..
                "materials feed every crafting profession."
        else
            text = text .. "\n\nThis profession has no crafting window on your client yet."
        end
        info.body:SetText(text)
    end
    info:Show()
end

------------------------------------------------------------------------------------------------------------
-- Frame
------------------------------------------------------------------------------------------------------------
local function viewTab(i, text, view)
    local t = CreateFrame("Button", "ArtisanCraftFrameTab" .. i, frame, "CharacterFrameTabButtonTemplate")
    t:SetText(text)
    t:SetScript("OnShow", function(self) PanelTemplates_TabResize(self, 0) end)
    t:SetScript("OnClick", function()
        PlaySound("igCharacterInfoTab")
        AC.SetView(view)
    end)
    PanelTemplates_TabResize(t, 0)
    return t
end

function AC.CreateWindow()
    if frame then return frame end
    frame = CreateFrame("Frame", "ArtisanCraftFrame", UIParent)
    frame:SetWidth(WIDTH)
    frame:SetHeight(HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    W.Skin(frame, function()
        local p, _, rp, x, y = frame:GetPoint()
        settings().pos = { p, rp, x, y }
    end)
    frame.closeButton:SetScript("OnClick", function() AC.Hide() end)
    local pos = settings().pos
    if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER") end
    frame:SetScale(settings().scale or 1)
    frame:Hide()
    tinsert(UISpecialFrames, "ArtisanCraftFrame")

    -- title bar right side: primary slots (profession view) or the planner's class line
    frame.slotText = W.Text(frame, "GameFontNormalSmall", "RIGHT")
    frame.slotText:SetPoint("TOPRIGHT", -36, -6)
    frame.planTitle = W.Text(frame, "GameFontNormalSmall", "RIGHT")
    frame.planTitle:SetPoint("TOPRIGHT", -36, -6)

    frame.tabProf = viewTab(1, "By profession", "profession")
    frame.tabProf:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
    frame.tabSlot = viewTab(2, "By item slot", "slot")
    frame.tabSlot:SetPoint("LEFT", frame.tabProf, "RIGHT", -16, 0)
    buildMoreTab()

    local prof = CreateFrame("Frame", nil, frame)
    prof:SetAllPoints()
    frame.profView = prof
    buildHeader(prof)
    buildToolbar(prof)
    buildList(prof)
    buildDetail(prof)
    buildBar(prof)
    buildInfo(prof)

    frame.slotView = AC.CreatePlanner(frame)
    frame.slotView:Hide()

    frame:SetScript("OnShow", function() PlaySound("igCharacterInfoOpen") end)
    frame:SetScript("OnHide", function()
        PlaySound("igCharacterInfoClose")
        AC.openedByTrade = false
        if AC.tradeOpen then CloseTradeSkill() end
    end)
    AC.UpdateToolbar()
    return frame
end

function AC.SetView(view)
    settings().view = view
    local slot = view == "slot"
    if slot then
        PanelTemplates_SelectTab(frame.tabSlot)
        PanelTemplates_DeselectTab(frame.tabProf)
        frame.profView:Hide()
        frame.slotView:Show()
        frame.slotText:Hide()
        frame.planTitle:Show()
        AC.RefreshPlanner()
    else
        PanelTemplates_SelectTab(frame.tabProf)
        PanelTemplates_DeselectTab(frame.tabSlot)
        frame.slotView:Hide()
        frame.profView:Show()
        frame.slotText:Show()
        frame.planTitle:Hide()
        AC.UpdateSlots()
    end
    for _, b in ipairs(railButtons) do b:SetChecked(not slot and b.skill == AC.currentSkill) end
    AC.UpdatePortrait()
end

function AC.Show(view)
    AC.CreateWindow()
    if InCombatLockdown() then AC.Print("Cannot open the window in combat.") return end
    frame:Show()
    AC.UpdateRail()
    AC.SetView(view or (AC.tradeOpen and "profession") or settings().view or "profession")
    if AC.tradeOpen then
        info:Hide()
    else
        AC.ShowInfo(nil)
    end
    AC.UpdateHeader()
    AC.RefreshList()
    AC.UpdateDetail()
end

function AC.Hide()
    if not frame then return end
    if InCombatLockdown() then AC.hideAfterCombat = true return end
    frame:Hide()
end

function AC.Toggle()
    if frame and frame:IsShown() then AC.Hide() else AC.Show() end
end

function AC.IsShown()
    return frame and frame:IsShown()
end

function AC.Frame() return frame end
function AC.InfoPanel() return info end
