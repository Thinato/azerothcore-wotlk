-- ArtisanCraft: "By item slot" view (gear planner across every profession). Paper-doll slot buttons on the
-- left, a Who-list style table on the right.
local AC = ArtisanCraft
local W, Data, L = AC.W, AC.Data, AC.Logic
local COL = AC.COLOR
local IN = W.INNER

local ROW_H = 20
local NAV_W = 112
local COLS = { { "Item", 0.30 }, { "Profession", 0.15 }, { "Item level", 0.09 }, { "Skill", 0.11 },
    { "Status", 0.17 }, { "Recipe source", 0.18 } }

-- Slot buttons like the character window: left column, right column, weapons below. Each maps an inventory
-- slot (picture and equipped item) to a planner bucket label.
local SLOTS = {
    { "HeadSlot", "Head" }, { "NeckSlot", "Ring and neck" }, { "ShoulderSlot", "Shoulder" }, { "BackSlot", "Back" },
    { "ChestSlot", "Chest" }, { "WristSlot", "Wrist" },
    { "HandsSlot", "Hands" }, { "WaistSlot", "Waist" }, { "LegsSlot", "Legs" }, { "FeetSlot", "Feet" },
    { "Finger0Slot", "Ring and neck" }, { "Trinket0Slot", "Trinket" },
    { "MainHandSlot", "Main hand" }, { "MainHandSlot", "Two-hand" }, { "SecondaryHandSlot", "Shield and off-hand" },
    { "RangedSlot", "Ranged and relic" },
}

local STATUS_COLOR = {
    [1] = COL.green,
    [2] = { 1.0, 0.5, 0.25 },
    [3] = COL.gold,
    [4] = { 0.9, 0.3, 0.3 },
}

local view, cards
local slotButtons = {}
local tableRows = {}
local current = { slot = "Chest", data = {}, buckets = {} }

local function settings() return ArtisanCraftSettings end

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

local function slotTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GetInventoryItemLink("player", self.invSlot) and GameTooltip:SetInventoryItem("player", self.invSlot)) then
        GameTooltip:SetText(self.label, 1, 1, 1)
    end
    local n = current.buckets[self.label] and #current.buckets[self.label] or 0
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(self.label .. ": " .. n .. " craftable pieces", 1, 0.82, 0)
    GameTooltip:Show()
end

local function buildSlots(parent)
    local x0, y0 = IN.left + 14, -IN.top - 12
    for i, def in ipairs(SLOTS) do
        local b = W.ItemButton(parent, "ArtisanCraftPlannerSlot" .. i)
        local id, empty = GetInventorySlotInfo(def[1])
        b.invSlot, b.empty, b.label = id, empty, def[2]
        local col, row
        if i <= 6 then col, row = 0, i - 1
        elseif i <= 12 then col, row = 1, i - 7
        else col, row = (i - 13) % 2, 6 + math.floor((i - 13) / 2) end
        b:SetPoint("TOPLEFT", parent, "TOPLEFT", x0 + col * 45, y0 - row * 43 - (row >= 6 and 12 or 0))
        b.selected = b:CreateTexture(nil, "OVERLAY")
        b.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.selected:SetBlendMode("ADD")
        b.selected:SetAllPoints()
        b.selected:Hide()
        b:SetScript("OnClick", function(self)
            local link = GetInventoryItemLink("player", self.invSlot)
            if link and IsModifiedClick() then HandleModifiedItemClick(link) return end
            current.slot = self.label
            AC.RefreshPlanner()
        end)
        b:SetScript("OnEnter", slotTooltip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slotButtons[i] = b
    end
end

local function updateSlots()
    for _, b in ipairs(slotButtons) do
        local tex = GetInventoryItemTexture("player", b.invSlot)
        SetItemButtonTexture(b, tex or b.empty)
        local link = tex and GetInventoryItemLink("player", b.invSlot)
        W.SetGlow(b, link and select(3, GetItemInfo(link)))
        local n = current.buckets[b.label] and #current.buckets[b.label] or 0
        if n == 0 then b.count:SetText(""); b.count:Hide() else b.count:SetText(n); b.count:Show() end
        if b.label == current.slot then b.selected:Show() else b.selected:Hide() end
    end
end

local function makeTableRow(parent, i, widths)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetWidth(16)
    r.icon:SetHeight(16)
    r.icon:SetPoint("LEFT", 6, 0)
    r.cells = {}
    local x = 0
    for c = 1, #COLS do
        local fs = W.Text(r, "GameFontHighlightSmall")
        local pad = c == 1 and 26 or 8
        fs:SetPoint("LEFT", x + pad, 0)
        fs:SetWidth(widths[c] - pad - 4)
        fs:SetHeight(ROW_H)
        r.cells[c] = fs
        x = x + widths[c]
    end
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
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(36)
    c.title = W.Text(c, "GameFontNormalSmall")
    c.title:SetPoint("TOPLEFT", 10, -6)
    c.title:SetText(title)
    c.text = W.Text(c, "GameFontHighlightSmall")
    c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3)
    c.text:SetPoint("RIGHT", -10, 0)
    return c
end

function AC.CreatePlanner(parent)
    view = CreateFrame("Frame", nil, parent)
    view:SetAllPoints()

    -- header band: slot title, description, filters
    view.title = W.Text(view, "GameFontNormalLarge")
    view.title:SetPoint("TOPLEFT", 70, -26)
    view.desc = W.Text(view, "GameFontHighlightSmall")
    view.desc:SetPoint("TOPLEFT", 70, -50)
    view.desc:SetPoint("RIGHT", view, "RIGHT", -16, 0)
    view.desc:SetHeight(28)
    view.desc:SetJustifyV("TOP")

    view.window = W.Button(view, "Levels ±5", 96)
    view.window:SetPoint("TOPRIGHT", -16, -24)
    view.window.tooltip = "Level window around your level (click to change)"
    view.window:SetScript("OnClick", function()
        local steps = { 3, 5, 10, 20, 80 }
        local cur = settings().levelWindow or 5
        local nxt = steps[1]
        for k, v in ipairs(steps) do if v == cur then nxt = steps[k + 1] or steps[1] end end
        settings().levelWindow = nxt
        AC.RefreshPlanner()
    end)
    view.mine = W.Check(view, "Only my professions", function(on)
        settings().onlyMine = on
        AC.RefreshPlanner()
    end)
    view.mine:SetPoint("RIGHT", view.window, "LEFT", -128, 0)
    view.upg = W.Check(view, "Only upgrades", function(on)
        settings().onlyUpgrades = on
        AC.RefreshPlanner()
    end)
    view.upg:SetPoint("RIGHT", view.mine, "LEFT", -96, 0)

    buildSlots(view)

    -- table: Who-list column headers over an inset list
    local left = IN.left + NAV_W
    local width = (parent:GetWidth() or 0) > 0 and (parent:GetWidth() - left - IN.right - 8) or 826
    local widths = {}
    for c, col in ipairs(COLS) do widths[c] = math.floor((width - 30) * col[2]) end
    local x = left
    for c, col in ipairs(COLS) do
        local h = CreateFrame("Button", "ArtisanCraftPlannerColumn" .. c, view, "WhoFrameColumnHeaderTemplate")
        h:SetPoint("TOPLEFT", view, "TOPLEFT", x, -IN.top - 6)
        WhoFrameColumn_SetWidth(h, widths[c] + (c == 1 and 4 or 0))
        h:SetText(col[1])
        h:SetScript("OnClick", nil)
        x = x + widths[c] + (c == 1 and 4 or 0)
    end
    local tbl = W.Inset(view)
    tbl:SetPoint("TOPLEFT", view, "TOPLEFT", left, -IN.top - 30)
    tbl:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -IN.right - 8, IN.bottom + 52)
    view.tbl = tbl
    local holder = CreateFrame("Frame", nil, tbl)
    holder:SetPoint("TOPLEFT", 4, -5)
    holder:SetPoint("BOTTOMRIGHT", -30, 5)
    local scroll = CreateFrame("ScrollFrame", "ArtisanCraftPlannerScroll", tbl, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", holder, "TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, ROW_H, AC.UpdatePlannerRows)
    end)
    view.scroll = scroll
    local rows = math.floor((parent:GetHeight() - IN.top - IN.bottom - 30 - 52 - 10) / ROW_H)
    if rows < 1 then rows = 18 end
    for i = 1, rows do tableRows[i] = makeTableRow(holder, i, widths) end
    view.empty = W.Text(holder, "GameFontDisable", "CENTER")
    view.empty:SetPoint("CENTER")

    -- cards under the table
    cards = {}
    local box = W.Inset(view)
    box:SetPoint("TOPLEFT", tbl, "BOTTOMLEFT", 0, -6)
    box:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -IN.right - 8, IN.bottom + 6)
    cards.best = card(box, "Best you can craft now")
    cards.best:SetPoint("TOPLEFT")
    cards.best:SetPoint("RIGHT", box, "CENTER", -6, 0)
    cards.ask = card(box, "Ask a crafter")
    cards.ask:SetPoint("TOPRIGHT")
    cards.ask:SetPoint("LEFT", box, "CENTER", 6, 0)
    return view
end

local function itemIcon(id)
    local tex = select(10, GetItemInfo(id))
    return tex or (GetItemIcon and GetItemIcon(id)) or AC.ICON_UNKNOWN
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
            r.icon:SetTexture(itemIcon(it.id))
            r.cells[1]:SetText(Data.ItemName(it.id))
            W.SetColor(r.cells[1], AC.QualityColor(it.quality))
            r.cells[2]:SetText(Data.SkillName(rec.skill))
            r.cells[3]:SetText(it.ilvl)
            local rank = AC.learned and AC.learned[rec.skill] and AC.learned[rec.skill].rank
            if rank and rank < rec.req then
                r.cells[4]:SetText(rec.req .. AC.ColorText(COL.grey, " / " .. rank))
            else
                r.cells[4]:SetText(rec.req)
            end
            r.cells[5]:SetText(row.statusLabel)
            W.SetColor(r.cells[5], STATUS_COLOR[row.status] or COL.white)
            r.cells[6]:SetText(Data.SourceShort(rec))
            W.SetColor(r.cells[6], COL.light)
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
    current.buckets = L.PlannerBuckets(ctx)
    current.data = current.buckets[current.slot] or {}
    updateSlots()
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
            desc = desc .. " Equipped now: " .. AC.ColorText(AC.QualityColor(q), name) .. ", item level " .. ilvl .. "."
        end
    end
    view.desc:SetText(desc)
    view.upg:SetChecked(s.onlyUpgrades)
    view.mine:SetChecked(s.onlyMine)
    view.window:SetText("Levels ±" .. ctx.window)

    local best, boe = L.PlannerCards(current.data)
    if best then
        local delta = best.worn and (best.item.ilvl - best.worn) or nil
        cards.best.text:SetText(AC.ColorText(AC.QualityColor(best.item.quality), Data.ItemName(best.item.id)) ..
            (delta and delta > 0 and (" · +" .. delta .. " item level over what you wear") or
             (best.worn and "" or " · fills an empty slot")))
    else
        cards.best.text:SetText(AC.ColorText(COL.grey,
            "Nothing known yet. Open your professions once to sync recipes."))
    end
    if boe then
        cards.ask.text:SetText(Data.SkillName(boe.recipe.skill) .. " pieces are BoE: post a request in trade chat.")
    else
        cards.ask.text:SetText(AC.ColorText(COL.grey, "Every piece here comes from your professions."))
    end
    AC.Frame().planTitle:SetText("Showing gear " .. (UnitName("player") or "you") .. " can wear: " ..
        AC.ColorText(COL.white, (UnitClass("player")) .. " · " .. L.ArmorRange(ctx.class, ctx.level)))
    AC.UpdatePlannerRows()
end
