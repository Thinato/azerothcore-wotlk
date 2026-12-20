-- ArtisanBags: the window. One factory builds both the bag window and the bank window.
-- Item buttons are Blizzard's own templates (ContainerFrameItemButtonTemplate, and
-- BankItemButtonGenericTemplate for bank slots), parented to one frame per bag whose ID is the bag ID,
-- so clicks, drags, splitting, use, selling and tooltips all run Blizzard code.

local ns = ArtisanBags
local C = ns.COLORS

local SIZE, GAP, PAD = 37, 4, 14
local STEP = SIZE + GAP
local MIN_INNER = 420
local CHIP_H, CHIP_GAP = 22, 6
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }
local PANEL = {
    bgFile = WHITE,
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function rgb(c)
    return c[1], c[2], c[3]
end

local function Flat(frame, bg, edge)
    frame:SetBackdrop(FLAT)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], 1)
    frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
end

local function ShowTip(self)
    if self.tip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tip, 1, 1, 1)
        GameTooltip:Show()
    end
end

-- Flat button in the sketch's style: #2a2116 fill, #6b5530 edge that turns gold on hover.
local function MakeButton(parent, text, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(CHIP_H)
    Flat(b, C.button, C.border)
    b.edge = C.border
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetTextColor(rgb(C.text))
    fs:SetText(text)
    b.label = fs
    b:SetWidth(width or math.floor(fs:GetStringWidth() + 20))
    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(rgb(C.gold))
        ShowTip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(rgb(self.edge))
        GameTooltip:Hide()
    end)
    return b
end

local function SetChip(chip, on)
    chip.edge = on and C.gold or C.line
    chip:SetBackdropColor(rgb(on and C.chipOn or C.chip))
    chip:SetBackdropBorderColor(rgb(chip.edge))
    chip.label:SetTextColor(rgb(on and C.bright or C.chipText))
end

local Window = {}

-- Item buttons ---------------------------------------------------------------------------------------

function Window:GetButton(bag, slot)
    local list = self.buttons[bag]
    if not list then
        list = {}
        self.buttons[bag] = list
    end
    local b = list[slot]
    if b then
        return b
    end
    local parent = self.containers[bag]
    local template = bag == -1 and "BankItemButtonGenericTemplate" or "ContainerFrameItemButtonTemplate"
    b = CreateFrame("Button", parent:GetName() .. "Item" .. slot, parent, template)
    b:SetID(slot)
    b:Hide()
    -- Flat slot look: 1px edge (quality color) behind the icon, dark fill when the slot is empty.
    local normal = b:GetNormalTexture()
    if normal then
        normal:SetAlpha(0)
    end
    b.abEdge = b:CreateTexture(nil, "BACKGROUND")
    b.abEdge:SetPoint("TOPLEFT", -1, 1)
    b.abEdge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.abEdge:SetTexture(WHITE)
    b.abFill = b:CreateTexture(nil, "BORDER")
    b.abFill:SetAllPoints(b)
    b.abFill:SetTexture(WHITE)
    b.abFill:SetVertexColor(rgb(C.slot))
    list[slot] = b
    return b
end

function Window:Precreate(bag, count)
    for slot = 1, count do
        self:GetButton(bag, slot)
    end
end

local function EdgeColor(item)
    if not item then
        return rgb(C.button)
    end
    if item.classKey == "quest" then
        return rgb(C.quest)
    end
    local q = item.quality
    if q == 0 then
        return rgb(C.junk)
    elseif q and q >= 2 then
        local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if col then
            return col.r, col.g, col.b
        end
    end
    return rgb(C.text)
end

local function UpdateButton(b, p)
    local bag, slot = p.bag, p.slot
    local texture, count, locked, _, readable = GetContainerItemInfo(bag, slot)
    SetItemButtonTexture(b, texture)
    SetItemButtonCount(b, count)
    SetItemButtonDesaturated(b, locked, 0.5, 0.5, 0.5)
    b.readable = readable
    local cooldown = _G[b:GetName() .. "Cooldown"]
    if texture then
        if cooldown then
            ContainerFrame_UpdateCooldown(bag, b)
        end
        b.hasItem = 1
        b.abFill:Hide()
    else
        if cooldown then
            cooldown:Hide()
        end
        b.hasItem = nil
        b.abFill:Show()
    end
    b.abEdge:SetVertexColor(EdgeColor(p.item))
    if GameTooltip:IsOwned(b) and b.UpdateTooltip then
        b:UpdateTooltip()
    end
end

-- Footer bag buttons (equip and swap bags by click or drag) ------------------------------------------

local function BagSlotTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if self.locked then
        GameTooltip:SetText(BANK_BAG_PURCHASE or "Purchasable bank bag slot", 1, 1, 1)
    elseif not GameTooltip:SetInventoryItem("player", self.invSlot) then
        GameTooltip:SetText(EQUIP_CONTAINER or "Equip Container", 1, 1, 1)
    end
    GameTooltip:Show()
end

-- Hovering a bag button dims every slot of the other bags.
local function BagSlotEnter(self)
    self.win.hoverBag = self.bag
    ns.MarkDirty(self.win)
    BagSlotTooltip(self)
end

local function BagSlotLeave(self)
    self.win.hoverBag = nil
    ns.MarkDirty(self.win)
    GameTooltip:Hide()
end

local function BagSlotPut(self)
    if not self.locked and CursorHasItem() then
        PutItemInBag(self.invSlot)
    end
end

local function BagSlotPickup(self)
    if not self.locked then
        PickupBagFromSlot(self.invSlot)
    end
end

function Window:MakeBagSlot(bag)
    local b = CreateFrame("Button", nil, self.footer)
    b:SetWidth(26)
    b:SetHeight(26)
    Flat(b, C.button, C.bagEdge)
    b.win = self
    b.bag = bag
    b.invSlot = ContainerIDToInventoryID(bag)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", -1, 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(b.icon)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", BagSlotPut)
    b:SetScript("OnReceiveDrag", BagSlotPut)
    b:SetScript("OnDragStart", BagSlotPickup)
    b:SetScript("OnEnter", BagSlotEnter)
    b:SetScript("OnLeave", BagSlotLeave)
    return b
end

function Window:UpdateFooter()
    local numBankSlots = self.isBank and GetNumBankSlots() or 0
    for _, b in ipairs(self.bagSlots) do
        b.locked = self.isBank and (b.bag - 4) > numBankSlots
        local tex = GetInventoryItemTexture("player", b.invSlot)
        b.icon:SetTexture(tex or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        if b.locked then
            b.icon:SetVertexColor(1, 0.1, 0.1)
        else
            b.icon:SetVertexColor(1, 1, 1)
        end
        local size = GetContainerNumSlots(b.bag) or 0
        b.count:SetText(size > 0 and size or "")
        if GameTooltip:IsOwned(b) then
            BagSlotTooltip(b)
        end
    end
    if self.isBank then
        local numSlots, full = GetNumBankSlots()
        if full then
            self.buy:Hide()
        else
            local cost = GetBankSlotCost(numSlots)
            self.buy.cost = cost
            self.buy.label:SetText("Buy slot  " .. ns.FormatMoney(cost))
            self.buy:SetWidth(math.floor(self.buy.label:GetStringWidth() + 20))
            if GetMoney() >= cost then
                self.buy.label:SetTextColor(rgb(C.text))
            else
                self.buy.label:SetTextColor(1, 0.3, 0.3)
            end
            self.buy:Show()
        end
    else
        self.money:SetText(ns.FormatMoney(GetMoney()))
    end
end

-- Layout and refresh ----------------------------------------------------------------------------------

-- Flow the search box and filter chips into rows; returns the y offset below the last row.
function Window:LayoutChips(inner, counts)
    local x, y = 0, 44
    local function place(w, frame)
        if x > 0 and x + w > inner then
            x = 0
            y = y + CHIP_H + CHIP_GAP
        end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", self, "TOPLEFT", PAD + x, -y)
        x = x + w + CHIP_GAP
    end
    place(self.searchFrame:GetWidth(), self.searchFrame)
    for _, chip in ipairs(self.chips) do
        chip.label:SetText(chip.text .. " |cff8d8170" .. (counts[chip.key] or 0) .. "|r")
        chip:SetWidth(math.floor(chip.label:GetStringWidth() + 18))
        SetChip(chip, self.filter == chip.key)
        place(chip:GetWidth(), chip)
    end
    return y + CHIP_H
end

function Window:Refresh()
    if not self:IsShown() then
        return
    end
    local db = ns.db
    ns.pendingInfo = false
    local positions = ns.ScanPositions(self.bags)
    local view, counts = ns.BuildView(positions, self.filter, self.search, db.filterMode, self.hoverBag)

    local cols = db.columns
    local inner = math.max(cols * STEP - GAP, MIN_INNER)
    self:SetWidth(inner + 2 * PAD)

    local gridTop = self:LayoutChips(inner, counts) + 10
    self.grid:ClearAllPoints()
    self.grid:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -gridTop)
    self.grid:SetWidth(cols * STEP - GAP)

    for _, list in pairs(self.buttons) do
        for _, b in pairs(list) do
            b.abUsed = nil
        end
    end
    for i, v in ipairs(view) do
        local p = v.pos
        local b = self:GetButton(p.bag, p.slot)
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", self.grid, "TOPLEFT", col * STEP, -row * STEP)
        UpdateButton(b, p)
        b:SetAlpha(v.dim and 0.25 or 1)
        b.abUsed = true
        b:Show()
    end
    for _, list in pairs(self.buttons) do
        for _, b in pairs(list) do
            if not b.abUsed and b:IsShown() then
                b:Hide()
            end
        end
    end

    local rows = math.max(1, math.ceil(#view / cols))
    local gridH = rows * STEP - GAP
    self.grid:SetHeight(gridH)
    if #view == 0 then
        self.empty:Show()
    else
        self.empty:Hide()
    end
    self:SetHeight(gridTop + gridH + 54)

    self.slotsText:SetText(string.format("%d / %d slots", counts.all, #positions))
    self:UpdateFooter()

    if ns.pendingInfo and not self.infoRetry then
        -- Some item had no cached info yet (GET_ITEM_INFO_RECEIVED does not exist in 3.3.5): retry soon.
        self.infoRetry = true
        ns.After(1, function()
            self.infoRetry = nil
            ns.MarkDirty(self)
        end)
    end
end

-- Position: the bag window grows up from its bottom-right corner, the bank window down from its top-left.
function Window:SavePosition()
    local s, us = self:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local w, h = UIParent:GetWidth() * us / s, UIParent:GetHeight() * us / s
    local pos
    if self.isBank then
        pos = { "TOPLEFT", self:GetLeft(), self:GetTop() - h }
    else
        pos = { "BOTTOMRIGHT", self:GetRight() - w, self:GetBottom() }
    end
    ns.db.pos[self.kind] = pos
    self:ClearAllPoints()
    self:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
end

function Window:RestorePosition()
    self:SetScale(ns.db.scale)
    self:ClearAllPoints()
    local pos = ns.db.pos[self.kind]
    if pos then
        self:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
    elseif self.isBank then
        self:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -110)
    else
        self:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 110)
    end
end

function Window:StartSort()
    if self.isBank and not ns.atBank then
        return
    end
    local started = ns.Sort.Start(self.bags, function()
        self.sortBtn.label:SetText("Sort")
        ns.MarkDirty(self)
    end)
    if started then
        self.sortBtn.label:SetText("Sorting...")
    end
end

-- Construction ---------------------------------------------------------------------------------------

function ns.CreateWindow(kind)
    local isBank = kind == "bank"
    local name = isBank and "ArtisanBagsBankFrame" or "ArtisanBagsFrame"
    local f = CreateFrame("Frame", name, UIParent)
    for k, v in pairs(Window) do
        f[k] = v
    end
    f.kind = kind
    f.isBank = isBank
    f.bags = isBank and ns.BANK_IDS or ns.BAG_IDS
    f.filter = "all"
    f.search = ""
    f.buttons = {}
    f.containers = {}

    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop(PANEL)
    f:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.97)
    f:SetBackdropBorderColor(rgb(C.border))
    f:SetWidth(MIN_INNER + 2 * PAD)
    f:SetHeight(300)
    table.insert(UISpecialFrames, name) -- Escape closes it

    -- Header: drag handle, title, slot count, buttons.
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", 0, 0)
    header:SetHeight(40)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        f:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        f:SavePosition()
    end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -14)
    title:SetTextColor(rgb(C.gold))
    title:SetText(isBank and "Bank" or "Bags")

    f.slotsText = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.slotsText:SetPoint("LEFT", title, "RIGHT", 10, 0)
    f.slotsText:SetTextColor(rgb(C.muted))

    local close = MakeButton(header, "X", CHIP_H)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -10)
    close.tip = CLOSE or "Close"
    close:SetScript("OnClick", function()
        f:Hide()
    end)

    local anchor = close
    if not isBank then
        local bank = MakeButton(header, "Bank")
        bank:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
        bank.tip = "Show or hide the bank (at a banker)"
        bank:SetScript("OnClick", function()
            if ns.atBank and ns.bankWin then
                if ns.bankWin:IsShown() then
                    ns.bankWin:Hide()
                else
                    ns.bankWin:Show()
                end
            else
                ns.Print("Visit a banker to open your bank.")
            end
        end)
        f.bankBtn = bank
        anchor = bank
    end
    local sort = MakeButton(header, "Sort", 70)
    sort:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
    sort.tip = isBank and "Sort the bank" or "Sort your bags"
    sort:SetScript("OnClick", function()
        f:StartSort()
    end)
    f.sortBtn = sort

    -- Search box: dims items whose name does not contain the text.
    local search = CreateFrame("EditBox", name .. "Search", f)
    search:SetWidth(150)
    search:SetHeight(CHIP_H)
    search:SetAutoFocus(false)
    search:SetMaxLetters(40)
    search:SetFontObject(GameFontHighlightSmall)
    search:SetTextInsets(8, 8, 0, 0)
    Flat(search, C.well, C.line)
    local hint = search:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", 8, 0)
    hint:SetTextColor(rgb(C.dim))
    hint:SetText(SEARCH or "Search")
    local function UpdateHint(self)
        if self:GetText() == "" and not self.focused then
            hint:Show()
        else
            hint:Hide()
        end
    end
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnEditFocusGained", function(self)
        self.focused = true
        UpdateHint(self)
    end)
    search:SetScript("OnEditFocusLost", function(self)
        self.focused = nil
        UpdateHint(self)
    end)
    search:SetScript("OnTextChanged", function(self)
        UpdateHint(self)
        f.search = self:GetText()
        ns.MarkDirty(f)
    end)
    f.searchFrame = search -- f.search holds the text

    -- Filter chips.
    f.chips = {}
    for _, flt in ipairs(ns.FILTERS) do
        local chip = MakeButton(f, flt.label)
        chip.key = flt.key
        chip.text = flt.label
        chip:SetScript("OnClick", function(self)
            f.filter = self.key
            ns.MarkDirty(f)
        end)
        f.chips[#f.chips + 1] = chip
    end

    -- Grid anchor and one parent frame per bag (its ID is what the item button templates read).
    f.grid = CreateFrame("Frame", nil, f)
    f.grid:SetWidth(1)
    f.grid:SetHeight(1)
    for _, bag in ipairs(f.bags) do
        local cname = "ArtisanBagsContainer" .. (bag == -1 and "Bank" or bag)
        local c = CreateFrame("Frame", cname, f)
        c:SetID(bag)
        c:SetAllPoints(f.grid)
        f.containers[bag] = c
    end
    f.empty = f.grid:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.empty:SetPoint("CENTER", f.grid, "CENTER", 0, 0)
    f.empty:SetText("Nothing here")
    f.empty:Hide()

    -- Footer: separator, bag slots, money (bags) or buy-slot button (bank).
    local footer = CreateFrame("Frame", nil, f)
    footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 10)
    footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 10)
    footer:SetHeight(26)
    f.footer = footer
    local sep = footer:CreateTexture(nil, "ARTWORK")
    sep:SetTexture(WHITE)
    sep:SetVertexColor(rgb(C.line))
    sep:SetHeight(1)
    sep:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, 8)
    sep:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 8)
    local label = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", footer, "LEFT", 0, 0)
    label:SetTextColor(rgb(C.muted))
    label:SetText("Bags")

    f.bagSlots = {}
    local prev = label
    local first, last = 1, 4
    if isBank then
        first, last = 5, 11
    end
    for bag = first, last do
        local b = f:MakeBagSlot(bag)
        b:SetPoint("LEFT", prev, "RIGHT", prev == label and 10 or 4, 0)
        f.bagSlots[#f.bagSlots + 1] = b
        prev = b
    end

    if isBank then
        local buy = MakeButton(footer, "Buy slot")
        buy:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
        buy.tip = "Buy the next bank bag slot"
        buy:SetScript("OnClick", function(self)
            PlaySound("igMainMenuOption")
            -- The stock confirmation reads its price from BankFrame.nextSlotCost.
            if BankFrame then
                BankFrame.nextSlotCost = self.cost
            end
            if StaticPopupDialogs and StaticPopupDialogs["CONFIRM_BUY_BANK_SLOT"] then
                StaticPopup_Show("CONFIRM_BUY_BANK_SLOT")
            else
                PurchaseSlot()
            end
        end)
        f.buy = buy
    else
        f.money = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.money:SetPoint("RIGHT", footer, "RIGHT", 0, 0)
        f.money:SetTextColor(rgb(C.text))
    end

    f:SetScript("OnShow", function(self)
        PlaySound("igBackPackOpen")
        self:Refresh()
        if ns.UpdateBagButtonChecks then
            ns.UpdateBagButtonChecks()
        end
    end)
    f:SetScript("OnHide", function(self)
        PlaySound("igBackPackClose")
        self.searchFrame:ClearFocus()
        self.hoverBag = nil
        if self.isBank then
            if ns.Sort.IsRunning() and ns.Sort.active.bags == self.bags then
                ns.Sort.Stop("the bank was closed.")
            end
            StaticPopup_Hide("CONFIRM_BUY_BANK_SLOT")
            if ns.atBank then
                CloseBankFrame() -- hiding the bank window ends the bank session, like the stock frame
            end
        else
            self.autoOpened = nil
        end
        if ns.UpdateBagButtonChecks then
            ns.UpdateBagButtonChecks()
        end
    end)

    f:RestorePosition()
    return f
end
