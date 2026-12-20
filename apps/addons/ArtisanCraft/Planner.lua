-- ArtisanCraft: "By item slot" view (gear planner across every profession).
local AC = ArtisanCraft
local C, W, Data, L = AC.C, AC.W, AC.Data, AC.Logic

local ROW_H = 26
local NAV_W = 180
local COLS = { { "ITEM", 0.30 }, { "PROFESSION", 0.15 }, { "ITEM LEVEL", 0.09 }, { "SKILL", 0.11 },
    { "STATUS", 0.17 }, { "RECIPE SOURCE", 0.18 } }

local view, nav, rows, cards
local navButtons = {}
local tableRows = {}
local current = { slot = "Chest", data = {} }

local function settings() return ArtisanCraftSettings end

local STATUS_LOOK = {
    [1] = { C.pillGreen, C.pillGreenText },
    [2] = { C.pillGold, C.pillGoldText },
    [3] = { C.pillPlain, C.gold },
    [4] = { C.pillRed, C.pillRedText },
}

-- Planner context from the live game state.
function AC.PlannerContext()
    local s = settings()
    local ctx = {
        class = select(2, UnitClass("player")), level = UnitLevel("player") or 1, window = s.levelWindow or 5,
        skills = {}, known = (ArtisanCraftChar and ArtisanCraftChar.known) or {}, equipped = {},
        onlyUpgrades = s.onlyUpgrades, onlyMine = s.onlyMine,
    }
    for skill, v in pairs(AC.learned or AC.ReadSkillLines()) do ctx.skills[skill] = v.rank end
    for slot = 1, 18 do
        local link = GetInventoryItemLink("player", slot)
        if link then
            local _, _, _, ilvl = GetItemInfo(link)
            ctx.equipped[slot] = ilvl or 1
        else
            ctx.equipped[slot] = false
        end
    end
    return ctx
end

local function navButton(i)
    local b = navButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, nav)
    b:SetHeight(22)
    b:SetPoint("LEFT", 10, 0)
    b:SetPoint("RIGHT", -10, 0)
    b.bg = W.Fill(b, C.tabOn, "BACKGROUND")
    b.bg:SetAllPoints()
    b.mark = W.Fill(b, C.gold, "ARTWORK")
    b.mark:SetPoint("TOPLEFT")
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetWidth(3)
    local hl = W.Fill(b, C.rowHover, "HIGHLIGHT")
    hl:SetAllPoints()
    b.text = W.Text(b, "GameFontHighlightSmall", C.soft)
    b.text:SetPoint("LEFT", 10, 0)
    b.count = W.Text(b, "GameFontHighlightSmall", C.faint, "RIGHT")
    b.count:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function(self)
        current.slot = self.slot
        AC.RefreshPlanner()
    end)
    navButtons[i] = b
    return b
end

local function buildNav(parent)
    nav = W.Panel(parent, C.rail)
    nav:SetPoint("TOPLEFT")
    nav:SetPoint("BOTTOMLEFT")
    nav:SetWidth(NAV_W)
    local sep = W.VLine(nav)
    sep:SetPoint("TOPRIGHT")
    sep:SetPoint("BOTTOMRIGHT")
    local y, i = -12, 0
    for _, grp in ipairs(L.PLANNER_SLOTS) do
        local lab = W.Text(nav, "GameFontDisableSmall", C.faint)
        lab:SetPoint("TOPLEFT", 18, y)
        lab:SetText(grp.group:upper())
        y = y - 16
        for _, slot in ipairs(grp.slots) do
            i = i + 1
            local b = navButton(i)
            b.slot = slot
            b.text:SetText(slot)
            b:SetPoint("TOP", nav, "TOP", 0, y)
            y = y - 24
        end
        y = y - 10
    end
end

local function makeTableRow(parent, i, widths)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    local line = W.HLine(r, AC.hex("2e261a"))
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    local hl = W.Fill(r, C.rowHover, "HIGHLIGHT")
    hl:SetAllPoints()
    r.cells = {}
    local x = 0
    for c = 1, #COLS do
        local fs = W.Text(r, "GameFontHighlightSmall", C.text)
        fs:SetPoint("LEFT", x + 10, 0)
        fs:SetWidth(widths[c] - 14)
        fs:SetHeight(ROW_H)
        r.cells[c] = fs
        x = x + widths[c]
    end
    r.pill = W.Pill(r)
    r.pill:SetPoint("LEFT", r.cells[5], "LEFT", -2, 0)
    r:SetScript("OnEnter", function(self)
        if self.row then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.row.item.id)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if self.row and IsModifiedClick() then
            local _, link = GetItemInfo(self.row.item.id)
            if link then HandleModifiedItemClick(link) end
        end
    end)
    return r
end

local function card(parent, title)
    local c = W.Panel(parent, C.card, C.line)
    c:SetHeight(50)
    c.title = W.Text(c, "GameFontNormalSmall", C.gold)
    c.title:SetPoint("TOPLEFT", 12, -9)
    c.title:SetText(title)
    c.text = W.Text(c, "GameFontHighlightSmall", C.text)
    c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -6)
    c.text:SetPoint("RIGHT", -12, 0)
    return c
end

function AC.CreatePlanner(body)
    view = CreateFrame("Frame", nil, body)
    view:SetAllPoints()
    buildNav(view)

    local main = CreateFrame("Frame", nil, view)
    main:SetPoint("TOPLEFT", NAV_W + 20, -16)
    main:SetPoint("BOTTOMRIGHT", -20, 14)
    view.main = main

    view.title = W.Text(main, "GameFontNormalHuge", C.textHi)
    view.title:SetPoint("TOPLEFT")
    view.desc = W.Text(main, "GameFontHighlightSmall", C.muted)
    view.desc:SetPoint("TOPLEFT", view.title, "BOTTOMLEFT", 0, -6)
    view.desc:SetPoint("RIGHT", main, "RIGHT", -300, 0)
    view.desc:SetHeight(28)
    view.desc:SetJustifyV("TOP")

    view.mine = W.Check(main, "Only my professions", function(on)
        settings().onlyMine = on
        AC.RefreshPlanner()
    end)
    view.mine:SetPoint("TOPRIGHT", -112, 0)
    view.upg = W.Check(main, "Only upgrades", function(on)
        settings().onlyUpgrades = on
        AC.RefreshPlanner()
    end)
    view.upg:SetPoint("RIGHT", view.mine, "LEFT", -96, 0)
    view.window = W.Button(main, "Levels ±5", 90, 22)
    view.window:SetPoint("TOPRIGHT", 0, 0)
    view.window.tooltip = "Level window around your level (click to change)"
    view.window:SetScript("OnClick", function()
        local steps = { 3, 5, 10, 20, 80 }
        local cur = settings().levelWindow or 5
        local nxt = steps[1]
        for k, v in ipairs(steps) do if v == cur then nxt = steps[k + 1] or steps[1] end end
        settings().levelWindow = nxt
        AC.RefreshPlanner()
    end)

    -- table
    local tbl = W.Panel(main, C.tabOff, C.line)
    tbl:SetPoint("TOPLEFT", 0, -56)
    tbl:SetPoint("BOTTOMRIGHT", 0, 62)
    view.tbl = tbl
    local width = body:GetWidth() > 0 and (body:GetWidth() - NAV_W - 40) or 736
    local widths = {}
    for c, col in ipairs(COLS) do widths[c] = math.floor((width - 24) * col[2]) end
    local head = CreateFrame("Frame", nil, tbl)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(26)
    local hline = W.HLine(head, C.border)
    hline:SetPoint("BOTTOMLEFT")
    hline:SetPoint("BOTTOMRIGHT")
    local x = 0
    for c, col in ipairs(COLS) do
        local fs = W.Text(head, "GameFontDisableSmall", C.muted)
        fs:SetPoint("LEFT", x + 10, 0)
        fs:SetText(col[1])
        x = x + widths[c]
    end
    local holder = CreateFrame("Frame", nil, tbl)
    holder:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    holder:SetPoint("BOTTOMRIGHT", -24, 1)
    local scroll = CreateFrame("ScrollFrame", "ArtisanCraftPlannerScroll", tbl, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", holder, "TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, AC.UpdatePlannerRows)
    end)
    view.scroll = scroll
    local n = 13
    for i = 1, n do tableRows[i] = makeTableRow(holder, i, widths) end
    view.empty = W.Text(holder, "GameFontDisable", C.faint, "CENTER")
    view.empty:SetPoint("CENTER")

    -- cards
    cards = {}
    cards.best = card(main, "BEST YOU CAN CRAFT NOW")
    cards.best:SetPoint("BOTTOMLEFT")
    cards.best:SetPoint("RIGHT", main, "CENTER", -6, 0)
    cards.ask = card(main, "ASK A CRAFTER")
    cards.ask:SetPoint("BOTTOMRIGHT")
    cards.ask:SetPoint("LEFT", main, "CENTER", 6, 0)
    return view
end

local function quality(it)
    local q = AC.QUALITY[it.quality] or C.text
    return q
end

function AC.UpdatePlannerRows()
    if not view then return end
    local data = current.data
    local visible = #tableRows
    FauxScrollFrame_Update(view.scroll, #data, visible, ROW_H)
    local offset = FauxScrollFrame_GetOffset(view.scroll)
    for i = 1, visible do
        local r = tableRows[i]
        local row = data[i + offset]
        r.row = row
        if not row then
            r:Hide()
        else
            local it, rec = row.item, row.recipe
            local q = quality(it)
            r.cells[1]:SetText(Data.ItemName(it.id))
            r.cells[1]:SetTextColor(q[1], q[2], q[3])
            r.cells[2]:SetText(Data.SkillName(rec.skill))
            r.cells[3]:SetText(it.ilvl)
            local rank = AC.learned and AC.learned[rec.skill] and AC.learned[rec.skill].rank
            if rank and rank < rec.req then
                r.cells[4]:SetText(rec.req .. AC.ColorText(C.faint, " / " .. rank))
            else
                r.cells[4]:SetText(rec.req)
            end
            r.cells[5]:SetText("")
            local look = STATUS_LOOK[row.status]
            r.pill:Set(row.statusLabel, look[1], look[2])
            r.cells[6]:SetText(Data.SourceShort(rec))
            r.cells[6]:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r:Show()
        end
    end
    if #data == 0 then view.empty:SetText("Nothing craftable for this slot in your level window.") view.empty:Show()
    else view.empty:Hide() end
end

function AC.RefreshPlanner()
    if not view or not view:IsShown() then return end
    local s = settings()
    local ctx = AC.PlannerContext()
    local buckets = L.PlannerBuckets(ctx)
    current.data = buckets[current.slot] or {}
    for _, b in ipairs(navButtons) do
        local on = b.slot == current.slot
        local n = buckets[b.slot] and #buckets[b.slot] or 0
        b.count:SetText(n)
        if on then b.bg:Show(); b.mark:Show() else b.bg:Hide(); b.mark:Hide() end
        local tc = on and C.textWhite or C.soft
        b.text:SetTextColor(tc[1], tc[2], tc[3])
        local cc = on and C.gold or C.faint
        b.count:SetTextColor(cc[1], cc[2], cc[3])
    end
    view.title:SetText(current.slot)
    local lo, hi = math.max(1, ctx.level - ctx.window), ctx.level + ctx.window
    local desc = "Everything any profession can make for this slot, levels " .. lo .. "–" .. hi .. "."
    local invForSlot
    for inv, label in pairs(L.INVTYPE_SLOT) do
        if label == current.slot and L.INVTYPE_EQUIP[inv] then invForSlot = inv; break end
    end
    local eq = invForSlot and L.INVTYPE_EQUIP[invForSlot][1]
    local link = eq and GetInventoryItemLink("player", eq)
    if link then
        local name, _, q, ilvl = GetItemInfo(link)
        if name then
            desc = desc .. " Equipped now: " .. AC.ColorText(AC.QUALITY[q] or C.text, name) ..
                ", item level " .. ilvl .. "."
        end
    end
    view.desc:SetText(desc)
    view.upg:SetChecked(s.onlyUpgrades)
    view.mine:SetChecked(s.onlyMine)
    view.window:SetLabel("Levels ±" .. ctx.window)

    local best, boe = L.PlannerCards(current.data)
    if best then
        local delta = best.worn and (best.item.ilvl - best.worn) or nil
        cards.best.text:SetText(AC.ColorText(quality(best.item), Data.ItemName(best.item.id)) ..
            (delta and delta > 0 and (" · +" .. delta .. " item level over what you wear") or
             (best.worn and "" or " · fills an empty slot")))
    else
        cards.best.text:SetText(AC.ColorText(C.faint, "Nothing known yet. Open your professions once to sync recipes."))
    end
    if boe then
        cards.ask.text:SetText(Data.SkillName(boe.recipe.skill) .. " pieces are BoE: post a request in trade chat.")
    else
        cards.ask.text:SetText(AC.ColorText(C.faint, "Every piece here comes from your professions."))
    end
    AC.Frame().planTitle:SetText("Showing gear " .. (UnitName("player") or "you") .. " can wear: " ..
        AC.ColorText(C.text, (UnitClass("player")) .. " · " .. L.ArmorRange(ctx.class, ctx.level)))
    AC.UpdatePlannerRows()
end
