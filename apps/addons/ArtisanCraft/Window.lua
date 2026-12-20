-- ArtisanCraft: main window (title bar, profession rail, header, toolbar, recipe list, detail panel).
local AC = ArtisanCraft
local C, W, Data, L = AC.C, AC.W, AC.Data, AC.Logic

local WIDTH, HEIGHT = 980, 620
local TITLE_H, HEADER_H, TOOLBAR_H, RAIL_W, LIST_W = 40, 62, 40, 64, 330
local ROW_H = 30

local frame                      -- ArtisanCraftFrame
local listRows, listData = {}, {}
local detail, header, toolbar, rail, info
local railButtons = {}
local scanTip

AC.entries = {}                  -- last trade skill scan
AC.qty = 1

local function settings() return ArtisanCraftSettings end

-- Regions have no SetShown in 3.3.5.
local function shown(region, on)
    if on then region:Show() else region:Hide() end
end

------------------------------------------------------------------------------------------------------------
-- Title bar
------------------------------------------------------------------------------------------------------------
local function buildTitleBar(f)
    local bar = W.Panel(f, C.titlebar)
    bar:SetPoint("TOPLEFT", 2, -2)
    bar:SetPoint("TOPRIGHT", -2, -2)
    bar:SetHeight(TITLE_H)
    local sep = W.HLine(bar)
    sep:SetPoint("BOTTOMLEFT")
    sep:SetPoint("BOTTOMRIGHT")
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local p, _, rp, x, y = f:GetPoint()
        settings().pos = { p, rp, x, y }
    end)

    local title = W.Text(bar, "GameFontNormalLarge", C.gold)
    title:SetPoint("LEFT", 14, 0)
    title:SetText("Professions")

    f.tabProf = W.Tab(bar, "By profession", 110, 26)
    f.tabProf:SetPoint("LEFT", title, "RIGHT", 16, 0)
    f.tabProf:SetScript("OnClick", function() AC.SetView("profession") end)
    f.tabSlot = W.Tab(bar, "By item slot", 100, 26)
    f.tabSlot:SetPoint("LEFT", f.tabProf, "RIGHT", 4, 0)
    f.tabSlot:SetScript("OnClick", function() AC.SetView("slot") end)

    -- primary slot pips
    f.slotLabel = W.Text(bar, "GameFontHighlightSmall", C.muted)
    f.slotLabel:SetPoint("LEFT", f.tabSlot, "RIGHT", 16, 0)
    f.slotLabel:SetText("Primary slots")
    f.pips = {}
    for i = 1, 6 do
        local p = W.Panel(bar, C.gold)
        p:SetWidth(9)
        p:SetHeight(9)
        p:SetPoint("LEFT", f.slotLabel, "RIGHT", 6 + (i - 1) * 12, 0)
        f.pips[i] = p
    end
    f.slotText = W.Text(bar, "GameFontHighlightSmall", C.muted)

    f.planTitle = W.Text(bar, "GameFontHighlightSmall", C.muted, "RIGHT")
    f.planTitle:SetPoint("RIGHT", -48, 0)

    local close = W.Button(bar, "X", 24, 24)
    close:SetPoint("RIGHT", -10, 0)
    close:SetScript("OnClick", function() AC.Hide() end)
end

function AC.UpdateSlots()
    if not frame then return end
    local level = UnitLevel("player") or 1
    local slots, nextLevel = L.SlotInfo(level)
    local used = 0
    for skill in pairs(AC.learned or {}) do
        if Data.IsPrimary(skill) then used = used + 1 end
    end
    local shown = math.max(slots, 1)
    if nextLevel then shown = shown + 1 end
    for i, p in ipairs(frame.pips) do
        if i <= shown then
            p:Show()
            if i <= used then W.Backdrop(p, C.gold) else W.Backdrop(p, { 0, 0, 0, 0 }, C.border) end
        else
            p:Hide()
        end
    end
    frame.slotText:ClearAllPoints()
    frame.slotText:SetPoint("LEFT", frame.pips[shown], "RIGHT", 8, 0)
    local text = used .. " / " .. slots
    if nextLevel then
        local nth = ({ "1st", "2nd", "3rd" })[slots + 1] or ((slots + 1) .. "th")
        text = text .. " · " .. nth .. " at level " .. nextLevel
    end
    frame.slotText:SetText(text)
end

------------------------------------------------------------------------------------------------------------
-- Profession rail
------------------------------------------------------------------------------------------------------------
local function railButton(i)
    local b = railButtons[i]
    if b then return b end
    b = W.Button(rail, "", 50, 40, "SecureActionButtonTemplate")
    b.label:ClearAllPoints()
    b.label:SetPoint("TOP", 0, -6)
    b.label:SetFontObject("GameFontNormal")
    b.skillText = W.Text(b, "GameFontHighlightSmall", C.muted, "CENTER")
    b.skillText:SetPoint("BOTTOM", 0, 5)
    b:RegisterForClicks("AnyUp")
    b:HookScript("OnClick", function(self)
        AC.pendingSkill = self.skill
        if not self:GetAttribute("type") then AC.ShowInfo(self.skill) end
    end)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Data.SkillName(self.skill), 1, 1, 1)
        local s = AC.learned[self.skill]
        if s then GameTooltip:AddLine(s.rank .. " / " .. s.max, C.muted[1], C.muted[2], C.muted[3]) end
        if not self:GetAttribute("type") then
            GameTooltip:AddLine("Gathering profession: no crafting window", C.faint[1], C.faint[2], C.faint[3])
        end
        GameTooltip:Show()
    end)
    railButtons[i] = b
    return b
end

local function railLabel(i)
    rail.labels = rail.labels or {}
    local t = rail.labels[i]
    if not t then
        t = W.Text(rail, "GameFontDisableSmall", C.faint, "CENTER")
        rail.labels[i] = t
    end
    return t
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
        local name, isHeader, isExpanded = GetSkillLineInfo(i)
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
    for _, t in ipairs(rail.labels or {}) do t:Hide() end
    for _, b in ipairs(railButtons) do b:Hide() end
    local y, n, li = -10, 0, 0
    for gi, list in ipairs({ prim, sec }) do
        if #list > 0 then
            li = li + 1
            local lab = railLabel(li)
            lab:SetText(gi == 1 and "PRIMARY" or "SECONDARY")
            lab:ClearAllPoints()
            lab:SetPoint("TOP", rail, "TOP", 0, y)
            lab:Show()
            y = y - 14
            for _, skill in ipairs(list) do
                n = n + 1
                local b = railButton(n)
                b.skill = skill
                b:ClearAllPoints()
                b:SetPoint("TOP", rail, "TOP", 0, y)
                b:SetLabel(AC.ABBR[skill] or Data.SkillName(skill):sub(1, 2))
                b.skillText:SetText(AC.learned[skill].rank)
                local cast = Data.SkillCastSpell(skill)
                local spellName = cast > 0 and GetSpellInfo(cast)
                if spellName then
                    b:SetAttribute("type", "spell")
                    b:SetAttribute("spell", spellName)
                else
                    b:SetAttribute("type", nil)
                    b:SetAttribute("spell", nil)
                end
                local on = skill == AC.currentSkill
                b:SetColors(on and C.tabOn or C.card, on and C.gold or C.line, C.textHi)
                b:Show()
                y = y - 44
            end
            y = y - 4
        end
    end
    local missing = {}
    for skill in pairs(Data.Skills()) do
        if not AC.learned[skill] then missing[#missing + 1] = skill end
    end
    table.sort(missing)
    AC.unlearned = missing
    rail.more:SetLabel("+" .. #missing)
    if #missing > 0 then rail.more:Show() else rail.more:Hide() end
    AC.UpdateSlots()
end

local function buildRail(body)
    rail = W.Panel(body, C.rail)
    rail:SetPoint("TOPLEFT")
    rail:SetPoint("BOTTOMLEFT")
    rail:SetWidth(RAIL_W)
    local sep = W.VLine(rail)
    sep:SetPoint("TOPRIGHT")
    sep:SetPoint("BOTTOMRIGHT")

    local more = W.Button(rail, "+0", 50, 40)
    more:SetPoint("BOTTOM", 0, 10)
    more:SetColors({ 0, 0, 0, 0 }, C.border, C.muted)
    more.label:ClearAllPoints()
    more.label:SetPoint("TOP", 0, -6)
    more.label:SetFontObject("GameFontNormal")
    local sub = W.Text(more, "GameFontDisableSmall", C.muted, "CENTER")
    sub:SetPoint("BOTTOM", 0, 5)
    sub:SetText("not learned")
    more:SetScript("OnClick", function() AC.ToggleUnlearned() end)
    rail.more = more

    -- popup listing professions that are not learned
    local pop = W.Panel(body, C.card, C.border)
    pop:SetFrameLevel(body:GetFrameLevel() + 20)
    pop:SetPoint("BOTTOMLEFT", more, "BOTTOMRIGHT", 8, 0)
    pop:SetWidth(220)
    pop:Hide()
    pop.title = W.Text(pop, "GameFontNormalSmall", C.gold)
    pop.title:SetPoint("TOPLEFT", 10, -8)
    pop.title:SetText("NOT LEARNED")
    pop.body = W.Text(pop, "GameFontHighlightSmall", C.text)
    pop.body:SetPoint("TOPLEFT", 10, -24)
    pop.body:SetWidth(200)
    pop.body:SetJustifyV("TOP")
    rail.pop = pop
end

function AC.ToggleUnlearned()
    local pop = rail.pop
    if pop:IsShown() then pop:Hide(); return end
    local lines = {}
    for _, skill in ipairs(AC.unlearned or {}) do
        local n = #Data.RecipesForSkill(skill)
        lines[#lines + 1] = Data.SkillName(skill) .. AC.ColorText(C.faint, n > 0 and ("  " .. n .. " recipes") or "")
    end
    local level = UnitLevel("player") or 1
    local slots = L.SlotInfo(level)
    local used = 0
    for skill in pairs(AC.learned) do if Data.IsPrimary(skill) then used = used + 1 end end
    lines[#lines + 1] = " "
    lines[#lines + 1] = AC.ColorText(C.muted, used < slots and "You have a free primary slot: visit a trainer."
        or "All primary slots are in use.")
    pop.body:SetText(table.concat(lines, "\n"))
    pop:SetHeight(pop.body:GetStringHeight() + 34)
    pop:Show()
end

------------------------------------------------------------------------------------------------------------
-- Header
------------------------------------------------------------------------------------------------------------
local function buildHeader(content)
    header = CreateFrame("Frame", nil, content)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_H)
    local sep = W.HLine(header)
    sep:SetPoint("BOTTOMLEFT")
    sep:SetPoint("BOTTOMRIGHT")

    header.name = W.Text(header, "GameFontNormalHuge", C.textHi)
    header.name:SetPoint("TOPLEFT", 18, -10)
    header.rank = W.Text(header, "GameFontHighlight", C.muted)
    header.rank:SetPoint("BOTTOMLEFT", header.name, "BOTTOMRIGHT", 10, 1)

    local barBg = W.Panel(header, C.inset, C.line)
    barBg:SetPoint("TOPLEFT", header.name, "BOTTOMLEFT", 0, -8)
    barBg:SetWidth(300)
    barBg:SetHeight(12)
    header.fill = W.Fill(barBg, C.bar, "ARTWORK")
    header.fill:SetPoint("TOPLEFT", 1, -1)
    header.fill:SetPoint("BOTTOMLEFT", 1, 1)
    header.fill:SetWidth(1)
    header.barBg = barBg
    header.skill = W.Text(header, "GameFontHighlightSmall", C.text)
    header.skill:SetPoint("LEFT", barBg, "RIGHT", 10, 0)
    header.gate = W.Text(header, "GameFontHighlightSmall", C.muted)
    header.gate:SetPoint("LEFT", header.skill, "RIGHT", 12, 0)

    header.kits = W.Button(header, "Upgrade kits", 100, 30)
    header.kits:SetPoint("RIGHT", -18, 0)
    header.kits.tooltip = "Show only upgrade-kit recipes"
    header.kits:SetScript("OnClick", function()
        AC.kitsOnly = not AC.kitsOnly
        AC.RefreshList()
        AC.UpdateHeader()
    end)
    header.salvage = W.Button(header, "Salvage", 120, 30, "SecureActionButtonTemplate")
    header.salvage:SetPoint("RIGHT", header.kits, "LEFT", -8, 0)
    header.salvage:RegisterForClicks("AnyUp")
    header.salvage.tooltip = "Salvage an item from your bags into crafting materials"
end

local function setBar(rank, maxRank)
    local w = header.barBg:GetWidth() - 2
    local pct = (maxRank and maxRank > 0) and math.min(1, rank / maxRank) or 0
    header.fill:SetWidth(math.max(1, w * pct))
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
        header.name:SetText("Professions")
        header.rank:SetText("Pick a profession on the left")
        header.skill:SetText("")
        header.gate:SetText("")
        setBar(0, 1)
    else
        header.name:SetText(name)
        header.rank:SetText(L.RankName(maxRank or 0))
        header.skill:SetText((rank or 0) .. " / " .. (maxRank or 0))
        header.gate:SetText("Next gate: " .. L.NextGate(rank, maxRank, UnitLevel("player")))
        setBar(rank or 0, maxRank or 1)
    end
    -- salvage (secure; attributes only out of combat)
    if not InCombatLockdown() then
        local sid = skill and AC.SALVAGE[skill]
        local sname = sid and GetSpellInfo(sid)
        local known = sname and (IsSpellKnown and IsSpellKnown(sid) or GetSpellInfo(sname))
        if known then
            header.salvage:SetAttribute("type", "spell")
            header.salvage:SetAttribute("spell", sname)
            header.salvage:SetLabel(sname)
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
    if hasKits then header.kits:Show() else header.kits:Hide(); AC.kitsOnly = false end
    if AC.kitsOnly then header.kits:SetColors(C.tabOn, C.gold, C.textWhite)
    else header.kits:SetColors(C.button, C.border, C.text) end
end

------------------------------------------------------------------------------------------------------------
-- Toolbar
------------------------------------------------------------------------------------------------------------
local function buildToolbar(content)
    toolbar = CreateFrame("Frame", nil, content)
    toolbar:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    toolbar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
    toolbar:SetHeight(TOOLBAR_H)
    local sep = W.HLine(toolbar)
    sep:SetPoint("BOTTOMLEFT")
    sep:SetPoint("BOTTOMRIGHT")

    local box = CreateFrame("EditBox", "ArtisanCraftSearch", toolbar)
    W.Backdrop(box, C.field, C.line)
    box:SetPoint("LEFT", 18, 0)
    box:SetWidth(210)
    box:SetHeight(26)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetTextInsets(8, 8, 0, 0)
    box:SetTextColor(C.text[1], C.text[2], C.text[3])
    local ph = W.Text(box, "GameFontDisableSmall", C.faint)
    ph:SetPoint("LEFT", 9, 0)
    ph:SetText("Search recipes or reagents")
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self)
        local t = self:GetText()
        if t == "" then ph:Show() else ph:Hide() end
        AC.search = t
        AC.RefreshList()
    end)
    toolbar.search = box

    local gl = W.Text(toolbar, "GameFontHighlightSmall", C.muted)
    gl:SetPoint("LEFT", box, "RIGHT", 16, 0)
    gl:SetText("Group by")
    toolbar.group = {}
    local prev
    for _, o in ipairs({ { "source", "Source", 62 }, { "category", "Category", 70 }, { "slot", "Item slot", 70 } }) do
        local b = W.Tab(toolbar, o[2], o[3], 24)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", -1, 0) else b:SetPoint("LEFT", gl, "RIGHT", 6, 0) end
        b:SetScript("OnClick", function()
            settings().groupBy = o[1]
            AC.UpdateToolbar()
            AC.RefreshList()
        end)
        b.key = o[1]
        toolbar.group[#toolbar.group + 1] = b
        prev = b
    end
    toolbar.have = W.Check(toolbar, "Have materials first", function(on)
        settings().haveFirst = on
        AC.RefreshList()
    end)
    toolbar.have:SetPoint("LEFT", prev, "RIGHT", 14, 0)
    toolbar.skillUp = W.Check(toolbar, "Gives skill only", function(on)
        settings().skillOnly = on
        AC.RefreshList()
    end)
    toolbar.skillUp:SetPoint("LEFT", toolbar.have.text, "RIGHT", 12, -1)
end

function AC.UpdateToolbar()
    for _, b in ipairs(toolbar.group) do
        b:SetSelected(b.key == settings().groupBy)
        if b.selected then b:SetColors(C.border, C.border, C.textWhite) else b:SetColors(C.card, C.border, C.soft) end
    end
    toolbar.have:SetChecked(settings().haveFirst)
    toolbar.skillUp:SetChecked(settings().skillOnly)
end

------------------------------------------------------------------------------------------------------------
-- Recipe list
------------------------------------------------------------------------------------------------------------
local list

local function rowOnClick(self)
    local e = self.entry
    if not e or e.header then return end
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
    b:SetPoint("TOPLEFT", 0, -4 - (i - 1) * ROW_H)
    b:SetPoint("RIGHT", list, "RIGHT", -22, 0)
    b.bg = W.Fill(b, C.rowSel, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:Hide()
    b.mark = W.Fill(b, C.gold, "ARTWORK")
    b.mark:SetPoint("TOPLEFT")
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetWidth(3)
    b.mark:Hide()
    local hl = W.Fill(b, C.rowHover, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetAlpha(0.8)
    b.icon = W.Icon(b, 24)
    b.icon:EnableMouse(false)
    b.icon:SetPoint("LEFT", 14, 0)
    b.name = W.Text(b, "GameFontHighlightSmall")
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, 1)
    b.name:SetPoint("RIGHT", -54, 0)
    b.meta = W.Text(b, "GameFontDisableSmall", C.faint)
    b.meta:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 8, -1)
    b.meta:SetPoint("RIGHT", -54, 0)
    b.count = W.Text(b, "GameFontHighlightSmall", C.text, "RIGHT")
    b.count:SetPoint("RIGHT", -8, 0)
    -- header look
    b.hLabel = W.Text(b, "GameFontNormalSmall", C.gold)
    b.hLabel:SetPoint("BOTTOMLEFT", 14, 6)
    b.hLine = W.HLine(b)
    b.hLine:SetPoint("LEFT", b.hLabel, "RIGHT", 8, 0)
    b.hLine:SetPoint("RIGHT", -40, 0)
    b.hCount = W.Text(b, "GameFontDisableSmall", C.faint, "RIGHT")
    b.hCount:SetPoint("BOTTOMRIGHT", -10, 6)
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
            shown(b.icon, not isHeader)
            for _, k in ipairs({ "name", "meta", "count" }) do shown(b[k], not isHeader) end
            for _, k in ipairs({ "hLabel", "hLine", "hCount" }) do shown(b[k], isHeader) end
            if isHeader then
                b.hLabel:SetText(e.label:upper())
                b.hCount:SetText(e.count)
                b.bg:Hide()
                b.mark:Hide()
                b:EnableMouse(false)
            else
                b:EnableMouse(true)
                local d = AC.DIFF[e.difficulty] or AC.DIFF.trivial
                b.name:SetText(e.name)
                b.name:SetTextColor(d.color[1], d.color[2], d.color[3])
                b.meta:SetText(metaText(e))
                local it = e.record and Data.Item(e.record.item)
                b.icon:Set(e.icon, it and AC.QUALITY[it.quality])
                if e.numAvailable > 0 then
                    b.count:SetText("[" .. e.numAvailable .. "]")
                    b.count:SetTextColor(C.text[1], C.text[2], C.text[3])
                else
                    b.count:SetText("missing")
                    b.count:SetTextColor(C.missing[1], C.missing[2], C.missing[3])
                end
                local sel = AC.selected and AC.selected.index == e.index
                shown(b.bg, sel)
                shown(b.mark, sel)
            end
        end
    end
end

local function buildList(area)
    list = CreateFrame("Frame", nil, area)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    list:SetWidth(LIST_W)
    local sep = W.VLine(list)
    sep:SetPoint("TOPRIGHT")
    sep:SetPoint("BOTTOMRIGHT")
    local scroll = CreateFrame("ScrollFrame", "ArtisanCraftListScroll", list, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, AC.UpdateList)
    end)
    list.scroll = scroll
    local rows = math.floor((HEIGHT - TITLE_H - HEADER_H - TOOLBAR_H - 16) / ROW_H)
    for i = 1, rows do makeRow(i) end
end

function AC.RefreshList()
    if not frame or not frame:IsShown() then return end
    local s = settings()
    listData = L.BuildList(AC.entries, {
        groupBy = s.groupBy, search = AC.search, haveFirst = s.haveFirst, skillOnly = s.skillOnly,
        kitsOnly = AC.kitsOnly,
    })
    AC.UpdateList()
end

------------------------------------------------------------------------------------------------------------
-- Detail panel
------------------------------------------------------------------------------------------------------------
local MAX_LINES, MAX_REAGENTS = 9, 8

local function reagentCard(parent, j)
    local b = CreateFrame("Button", nil, parent)
    W.Backdrop(b, C.card, C.line)
    b:SetHeight(42)
    b.icon = W.Icon(b, 30)
    b.icon:EnableMouse(false)
    b.icon:SetPoint("LEFT", 6, 0)
    b.name = W.Text(b, "GameFontHighlightSmall", C.text)
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -2)
    b.name:SetPoint("RIGHT", -50, 0)
    b.from = W.Text(b, "GameFontDisableSmall", C.faint)
    b.from:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 8, 2)
    b.from:SetPoint("RIGHT", -50, 0)
    b.have = W.Text(b, "GameFontHighlightSmall", C.good, "RIGHT")
    b.have:SetPoint("RIGHT", -8, 0)
    b.j = j
    b:SetScript("OnEnter", function(self)
        if AC.selected then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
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

local function buildDetail(area)
    detail = CreateFrame("Frame", nil, area)
    detail:SetPoint("TOPLEFT", LIST_W, 0)
    detail:SetPoint("BOTTOMRIGHT")

    detail.icon = W.Icon(detail, 48)
    detail.icon:SetPoint("TOPLEFT", 20, -16)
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

    detail.badge = W.Pill(detail)
    detail.badge:SetPoint("TOPRIGHT", -20, -16)
    detail.badge:EnableMouse(true)
    detail.badge:SetScript("OnEnter", function(self)
        local r = AC.selected and AC.selected.record
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(Data.SourceBadge(r), C.gold[1], C.gold[2], C.gold[3])
        if r.srcB ~= "" then GameTooltip:AddLine(r.srcB, 1, 1, 1, true) end
        if r.recipeItem > 0 then
            GameTooltip:AddLine("Recipe: " .. Data.ItemName(r.recipeItem), C.muted[1], C.muted[2], C.muted[3])
        end
        GameTooltip:Show()
    end)
    detail.badge:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detail.diff = W.Text(detail, "GameFontHighlightSmall", C.text, "RIGHT")
    detail.diff:SetPoint("TOPRIGHT", detail.badge, "BOTTOMRIGHT", 0, -6)

    detail.name = W.Text(detail, "GameFontNormalLarge", C.text)
    detail.name:SetPoint("TOPLEFT", detail.icon, "TOPRIGHT", 14, 0)
    detail.name:SetPoint("RIGHT", detail, "RIGHT", -180, 0)
    detail.lines = {}
    for i = 1, MAX_LINES do
        local t = W.Text(detail, "GameFontHighlightSmall", C.text)
        t:SetPoint("TOPLEFT", detail.name, "BOTTOMLEFT", 0, -4 - (i - 1) * 14)
        t:SetPoint("RIGHT", detail, "RIGHT", -24, 0)
        detail.lines[i] = t
    end

    detail.rTitle = W.Text(detail, "GameFontNormalSmall", C.gold)
    detail.rTitle:SetText("REAGENTS")
    detail.reagents = {}
    for j = 1, MAX_REAGENTS do detail.reagents[j] = reagentCard(detail, j) end

    -- bottom bar
    local bottom = CreateFrame("Frame", nil, detail)
    bottom:SetPoint("BOTTOMLEFT", 20, 14)
    bottom:SetPoint("BOTTOMRIGHT", -20, 14)
    bottom:SetHeight(34)
    local sep = W.HLine(bottom)
    sep:SetPoint("TOPLEFT", 0, 10)
    sep:SetPoint("TOPRIGHT", 0, 10)
    detail.tools = W.Text(bottom, "GameFontHighlightSmall", C.muted)
    detail.tools:SetPoint("LEFT")
    detail.tools:SetPoint("RIGHT", bottom, "RIGHT", -330, 0)

    detail.create = W.Button(bottom, "Create", 84, 32)
    detail.create:SetPoint("RIGHT")
    detail.create:SetColors(C.create, C.createEdge, C.textWhite)
    detail.create:SetScript("OnClick", function()
        if AC.selected then DoTradeSkill(AC.selected.index, AC.qty) end
    end)
    detail.createAll = W.Button(bottom, "Create all", 84, 32)
    detail.createAll:SetPoint("RIGHT", detail.create, "LEFT", -8, 0)
    detail.createAll:SetScript("OnClick", function()
        local e = AC.selected
        if e and e.numAvailable > 0 then
            AC.qty = e.numAvailable
            AC.UpdateDetail()
            DoTradeSkill(e.index, e.numAvailable)
        end
    end)
    local plus = W.Button(bottom, "+", 28, 32)
    plus:SetPoint("RIGHT", detail.createAll, "LEFT", -10, 0)
    local qtyBox = W.Panel(bottom, C.field, C.border)
    qtyBox:SetWidth(40)
    qtyBox:SetHeight(32)
    qtyBox:SetPoint("RIGHT", plus, "LEFT", 1, 0)
    detail.qty = W.Text(qtyBox, "GameFontHighlight", C.text, "CENTER")
    detail.qty:SetPoint("CENTER")
    local minus = W.Button(bottom, "-", 28, 32)
    minus:SetPoint("RIGHT", qtyBox, "LEFT", 1, 0)
    plus:SetScript("OnClick", function()
        AC.qty = math.min(999, AC.qty + (IsShiftKeyDown() and 10 or 1))
        detail.qty:SetText(AC.qty)
    end)
    minus:SetScript("OnClick", function()
        AC.qty = math.max(1, AC.qty - (IsShiftKeyDown() and 10 or 1))
        detail.qty:SetText(AC.qty)
    end)
    detail.qty:SetText(AC.qty)
    detail.bottom = bottom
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
        return
    end
    detail:Show()
    local r = e.record
    local link = GetTradeSkillItemLink(e.index)
    local quality = link and select(3, GetItemInfo(link))
    local it = r and Data.Item(r.item)
    quality = quality or (it and it.quality) or 1
    local qc = AC.QUALITY[quality] or C.text
    detail.icon:Set(e.icon, qc)
    detail.name:SetText(e.name)
    detail.name:SetTextColor(qc[1], qc[2], qc[3])

    local lines = tooltipLines(e.index)
    local shown = 0
    for i = 1, MAX_LINES do
        local t = detail.lines[i]
        local l = lines[i]
        if l then
            t:SetText(l[1])
            t:SetTextColor(l[2], l[3], l[4])
            t:Show()
            shown = i
        else
            t:Hide()
        end
    end

    detail.badge:Set(Data.SourceBadge(r), C.rowHover, C.gold, C.border)
    local d = AC.DIFF[e.difficulty] or AC.DIFF.trivial
    detail.diff:SetText(d.label)
    detail.diff:SetTextColor(d.color[1], d.color[2], d.color[3])

    -- reagents grid (2 columns)
    local top = -16 - math.max(48, 18 + shown * 14) - 18
    detail.rTitle:ClearAllPoints()
    detail.rTitle:SetPoint("TOPLEFT", 20, top)
    local nr = GetTradeSkillNumReagents(e.index) or 0
    local dw = detail:GetWidth()
    local colW = ((dw and dw > 100) and dw or (WIDTH - 4 - RAIL_W - LIST_W)) / 2 - 24
    for j = 1, MAX_REAGENTS do
        local card = detail.reagents[j]
        if j <= nr then
            local name, texture, need, have = GetTradeSkillReagentInfo(e.index, j)
            local rlink = GetTradeSkillReagentItemLink(e.index, j)
            local rid = AC.ItemFromLink(rlink)
            if not name and rid then name = Data.ItemName(rid) end
            local col, row = (j - 1) % 2, math.floor((j - 1) / 2)
            card:ClearAllPoints()
            card:SetWidth(colW)
            card:SetPoint("TOPLEFT", detail, "TOPLEFT", 20 + col * (colW + 8), top - 16 - row * 48)
            card.icon:Set(texture)
            card.name:SetText(name or "?")
            card.from:SetText(rid and Data.ReagentHint(rid) or "")
            card.have:SetText((have or 0) .. " / " .. (need or 0))
            local ok = (have or 0) >= (need or 0)
            local c = ok and C.good or C.bad
            card.have:SetTextColor(c[1], c[2], c[3])
            card:Show()
        else
            card:Hide()
        end
    end

    -- tools and spell focus
    local tools = { GetTradeSkillTools(e.index) }
    local parts = {}
    for i = 1, #tools, 2 do
        local name, has = tools[i], tools[i + 1]
        if name then parts[#parts + 1] = AC.ColorText(has and C.muted or C.bad, name) end
    end
    detail.tools:SetText(#parts > 0 and ("Requires: " .. table.concat(parts, ", ")) or "Requires: nothing")

    detail.qty:SetText(AC.qty)
    local canMake = e.numAvailable > 0 and not (IsTradeSkillLinked and IsTradeSkillLinked())
    detail.create:SetEnabledLook(canMake)
    detail.createAll:SetEnabledLook(canMake)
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
-- Info panel (gathering professions, nothing open)
------------------------------------------------------------------------------------------------------------
local function buildInfo(area)
    info = W.Panel(area, C.page)
    info:SetAllPoints()
    info:SetFrameLevel(area:GetFrameLevel() + 10)
    info.title = W.Text(info, "GameFontNormalLarge", C.textHi)
    info.title:SetPoint("TOPLEFT", 24, -24)
    info.body = W.Text(info, "GameFontHighlight", C.muted)
    info.body:SetPoint("TOPLEFT", info.title, "BOTTOMLEFT", 0, -12)
    info.body:SetWidth(520)
    info.body:SetJustifyV("TOP")
    info.planner = W.Button(info, "Open gear planner", 150, 30)
    info.planner:SetPoint("TOPLEFT", info.body, "BOTTOMLEFT", 0, -16)
    info.planner:SetScript("OnClick", function() AC.SetView("slot") end)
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
        info.body:SetText("Click a profession on the left to open it. Gathering professions have no crafting " ..
            "window; the gear planner shows what every profession can make for your item slots.")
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
    W.Backdrop(frame, C.page, C.border, 2)
    local pos = settings().pos
    if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER") end
    frame:SetScale(settings().scale or 1)
    frame:Hide()
    tinsert(UISpecialFrames, "ArtisanCraftFrame")

    buildTitleBar(frame)
    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", 2, -2 - TITLE_H)
    body:SetPoint("BOTTOMRIGHT", -2, 2)
    frame.body = body

    local prof = CreateFrame("Frame", nil, body)
    prof:SetAllPoints()
    frame.profView = prof
    buildRail(prof)
    local content = CreateFrame("Frame", nil, prof)
    content:SetPoint("TOPLEFT", RAIL_W, 0)
    content:SetPoint("BOTTOMRIGHT")
    buildHeader(content)
    buildToolbar(content)
    local area = CreateFrame("Frame", nil, content)
    area:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT")
    area:SetPoint("BOTTOMRIGHT")
    buildList(area)
    buildDetail(area)
    buildInfo(area)

    frame.slotView = AC.CreatePlanner(body)
    frame.slotView:Hide()

    frame:SetScript("OnHide", function()
        if rail.pop then rail.pop:Hide() end
        AC.openedByTrade = false
        if AC.tradeOpen then CloseTradeSkill() end
    end)
    AC.UpdateToolbar()
    return frame
end

function AC.SetView(view)
    settings().view = view
    local slot = view == "slot"
    frame.tabProf:SetSelected(not slot)
    frame.tabSlot:SetSelected(slot)
    if slot then
        frame.profView:Hide()
        frame.slotView:Show()
        frame.slotLabel:Hide()
        frame.slotText:Hide()
        for _, p in ipairs(frame.pips) do p:Hide() end
        frame.planTitle:Show()
        AC.RefreshPlanner()
    else
        frame.slotView:Hide()
        frame.profView:Show()
        frame.slotLabel:Show()
        frame.slotText:Show()
        frame.planTitle:Hide()
        AC.UpdateSlots()
    end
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
