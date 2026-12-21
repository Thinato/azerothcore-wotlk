-- ArtisanBags: the window. One factory builds both the bag window and the bank window, in the stock 3.3.5
-- look: the trade skill frame art stretched to the grid (portrait, title bar, grey header band, dark inner
-- panel, bottom bar), UIPanelButtons, an InputBoxTemplate search box, TabButtonTemplate filter tabs, a real
-- money frame. Item buttons are Blizzard's own templates (ContainerFrameItemButtonTemplate, and
-- BankItemButtonGenericTemplate for bank slots), parented to one frame per bag whose ID is the bag ID, so clicks,
-- drags, splitting, use, selling and tooltips all run Blizzard code.

local ns = ArtisanBags

local SIZE, GAP = 37, 4
local STEP = SIZE + GAP
local LEFT, RIGHT = 18, 20          -- grid margins inside the frame (inner panel inset + 8)
local GRID_TOP = 92                 -- inner panel top (84) + 8
local FOOTER_H = 37                 -- bag slot row inside the inner panel
local BOTTOM = 31 + 8               -- bottom bar (31) + margin
local TABS_LEFT = 62                -- filter tabs start right of the portrait ring

-- Frame skin ------------------------------------------------------------------------------------------------
-- The trade skill window art cut into nine pieces so it stretches to any size (same cut as ArtisanCraft).
local TL = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopLeft"     -- 256 x 256
local TR = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopRight"    -- 128 x 256
local BL = "Interface\\TradeSkillFrame\\UI-TradeSkill-BotLeft"         -- 256 x 256
local BR = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-BotRight"    -- 128 x 256
local PIECES = {
    { TL, 256, 0, 0, 100, 120, { "TOPLEFT", -10, 13 } },
    { TL, 256, 100, 0, 250, 120, { "TOPLEFT", 90, 13 }, { "TOPRIGHT", -33, 13 } },
    { TR, 128, 60, 0, 128, 120, { "TOPRIGHT", 35, 13 } },
    { TL, 256, 0, 120, 24, 250, { "TOPLEFT", -10, -107 }, { "BOTTOMLEFT", -10, 63 } },
    { TL, 256, 24, 120, 250, 250, { "TOPLEFT", 14, -107 }, { "BOTTOMRIGHT", -13, 63 } },
    { TR, 128, 80, 120, 128, 250, { "TOPRIGHT", 35, -107 }, { "BOTTOMRIGHT", 35, 63 } },
    { BL, 256, 0, 120, 94, 256, { "BOTTOMLEFT", -10, -73 } },
    { BL, 256, 188, 120, 250, 256, { "BOTTOMLEFT", 84, -73 }, { "BOTTOMRIGHT", -73, -73 } },
    { BR, 128, 20, 120, 128, 256, { "BOTTOMRIGHT", 35, -73 } },
}

local function Skin(f)
    for _, p in ipairs(PIECES) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetTexture(p[1])
        t:SetTexCoord(p[3] / p[2], p[5] / p[2], p[4] / 256, p[6] / 256)
        local a, b = p[7], p[8]
        t:SetPoint(a[1], f, a[1], a[2], a[3])
        if b then
            t:SetPoint(b[1], f, b[1], b[2], b[3])
        end
        if not b or a[2] == b[2] then t:SetWidth(p[5] - p[3]) end
        if not b or a[3] == b[3] then t:SetHeight(p[6] - p[4]) end
    end
end

local function ShowTip(self)
    if self.tip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tip, 1, 1, 1)
        GameTooltip:Show()
    end
end

local function HideTip()
    GameTooltip:Hide()
end

-- Red UIPanelButtonTemplate button.
local function MakeButton(parent, name, text, width)
    local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    b:SetHeight(22)
    b:SetWidth(width or 80)
    b:SetText(text)
    b:SetScript("OnEnter", ShowTip)
    b:SetScript("OnLeave", HideTip)
    return b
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
    -- Stock slot look: the classic empty bag slot behind the icon, the template's UI-Quickslot2 frame on top,
    -- and a quality glow.
    b.abSlot = b:CreateTexture(nil, "BACKGROUND")
    b.abSlot:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    b.abSlot:SetAllPoints(b)
    b.abGlow = b:CreateTexture(nil, "OVERLAY")
    b.abGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.abGlow:SetBlendMode("ADD")
    b.abGlow:SetAlpha(0.7)
    b.abGlow:SetWidth(67)
    b.abGlow:SetHeight(67)
    b.abGlow:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.abGlow:Hide()
    list[slot] = b
    return b
end

function Window:Precreate(bag, count)
    for slot = 1, count do
        self:GetButton(bag, slot)
    end
end

-- Glow color: quest items yellow, green quality and better in their color; nil for no glow.
local function GlowColor(item)
    if not item then
        return nil
    end
    if item.classKey == "quest" then
        return 1, 0.82, 0
    end
    local q = item.quality
    if q and q >= 2 then
        local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if col then
            return col.r, col.g, col.b
        end
    end
    return nil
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
    else
        if cooldown then
            cooldown:Hide()
        end
        b.hasItem = nil
    end
    local r, g, bl = GlowColor(texture and p.item)
    if r then
        b.abGlow:SetVertexColor(r, g, bl)
        b.abGlow:Show()
    else
        b.abGlow:Hide()
    end
    if GameTooltip:IsOwned(b) and b.UpdateTooltip then
        b:UpdateTooltip()
    end
end

-- Footer bag buttons (equip and swap bags by click or drag) ------------------------------------------

local function BagSlotTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if self.bag == 0 then
        GameTooltip:SetText(BACKPACK_TOOLTIP or "Backpack", 1, 1, 1)
    elseif self.locked then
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
    if self.bag == 0 then
        if CursorHasItem() then
            PutItemInBackpack()
        end
    elseif not self.locked and CursorHasItem() then
        PutItemInBag(self.invSlot)
    end
end

local function BagSlotPickup(self)
    if self.bag ~= 0 and not self.locked then
        PickupBagFromSlot(self.invSlot)
    end
end

-- Native bag slot look: an ItemButtonTemplate with the bag icon (or the empty bag slot picture) and the slot
-- count in the corner.
function Window:MakeBagSlot(bag, index)
    local name = self:GetName() .. "Bag" .. index
    local b = CreateFrame("Button", name, self, "ItemButtonTemplate")
    b.win = self
    b.bag = bag
    b.invSlot = bag ~= 0 and ContainerIDToInventoryID(bag) or nil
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
        local tex
        if b.bag == 0 then
            tex = "Interface\\Buttons\\Button-Backpack-Up"
        else
            tex = GetInventoryItemTexture("player", b.invSlot) or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
        end
        SetItemButtonTexture(b, tex)
        if b.locked then
            SetItemButtonTextureVertexColor(b, 1, 0.1, 0.1)
        else
            SetItemButtonTextureVertexColor(b, 1, 1, 1)
        end
        local size = GetContainerNumSlots(b.bag) or 0
        local count = _G[b:GetName() .. "Count"]
        if size > 0 then
            count:SetText(size)
            count:Show()
        else
            count:Hide()
        end
        if GameTooltip:IsOwned(b) then
            BagSlotTooltip(b)
        end
    end
    if self.isBank then
        local numSlots, full = GetNumBankSlots()
        if full then
            self.buy:Hide()
            self.cost:Hide()
        else
            local cost = GetBankSlotCost(numSlots)
            self.buy.cost = cost
            MoneyFrame_Update(self.cost:GetName(), cost)
            SetMoneyFrameColor(self.cost:GetName(), GetMoney() >= cost and "white" or "red")
            self.buy:Show()
            self.cost:Show()
        end
    end
end

-- Layout and refresh ----------------------------------------------------------------------------------

-- Filter tabs sit on the inner panel's top edge; the selected one shows its item count (every tab's count is in
-- its tooltip). Returns the x where the last tab ends.
function Window:UpdateTabs(counts)
    local right = TABS_LEFT
    for _, tab in ipairs(self.tabs) do
        tab.count = counts[tab.key] or 0
        if self.filter == tab.key then
            tab:SetText(tab.text .. " |cff808080" .. tab.count .. "|r")
        else
            tab:SetText(tab.text)
        end
        PanelTemplates_TabResize(tab, 0)
        local hl = _G[tab:GetName() .. "HighlightTexture"]
        hl:SetWidth(tab:GetTextWidth() + 31)
        if self.filter == tab.key then
            PanelTemplates_SelectTab(tab)
        else
            PanelTemplates_DeselectTab(tab)
        end
        right = right + tab:GetWidth()
    end
    return right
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
    local gridW = cols * STEP - GAP
    local tabsRight = self:UpdateTabs(counts)
    local width = math.max(gridW + LEFT + RIGHT, tabsRight + 16, self.minWidth)
    self:SetWidth(width)
    self.grid:SetWidth(gridW)
    -- a window wider than the grid (few columns) centres the grid
    self.grid:SetPoint("TOPLEFT", self, "TOPLEFT", LEFT + math.floor((width - gridW - LEFT - RIGHT) / 2), -GRID_TOP)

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
    self:SetHeight(GRID_TOP + gridH + 10 + FOOTER_H + BOTTOM)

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
        self.sortBtn:SetText("Sort")
        ns.MarkDirty(self)
    end)
    if started then
        self.sortBtn:SetText("Sorting...")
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
    f:SetWidth(420)
    f:SetHeight(300)
    table.insert(UISpecialFrames, name) -- Escape closes it
    Skin(f)

    -- Portrait: the backpack (bags) or the banker (bank), drawn under the frame's portrait ring.
    f.portrait = f:CreateTexture(name .. "Portrait", "BACKGROUND")
    f.portrait:SetWidth(60)
    f.portrait:SetHeight(60)
    f.portrait:SetPoint("TOPLEFT", -3, 7)
    if not isBank then
        SetPortraitToTexture(f.portrait:GetName(), "Interface\\Buttons\\Button-Backpack-Up")
    end

    -- Title bar: drag handle, title, close button.
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT", 60, 0)
    drag:SetPoint("TOPRIGHT", -30, 0)
    drag:SetHeight(22)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        f:StartMoving()
    end)
    drag:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        f:SavePosition()
    end)
    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", 15, -4)
    title:SetText(isBank and "Bank" or "Bags")
    local close = CreateFrame("Button", name .. "CloseButton", f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 6, 5)
    close:SetScript("OnClick", function()
        f:Hide()
    end)

    -- Header band, first row: search box, Sort, Bank.
    local search = CreateFrame("EditBox", name .. "Search", f, "InputBoxTemplate")
    search:SetWidth(150)
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 76, -26)
    search:SetAutoFocus(false)
    search:SetMaxLetters(40)
    search:SetTextInsets(16, 4, 0, 0)
    local icon = search:CreateTexture(nil, "OVERLAY")
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    icon:SetWidth(14)
    icon:SetHeight(14)
    icon:SetPoint("LEFT", 0, -1)
    icon:SetVertexColor(0.6, 0.6, 0.6)
    local hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", 17, 0)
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
        self:HighlightText(0, 0)
        UpdateHint(self)
    end)
    search:SetScript("OnTextChanged", function(self)
        UpdateHint(self)
        f.search = self:GetText()
        ns.MarkDirty(f)
    end)
    f.searchFrame = search -- f.search holds the text

    local anchor
    if not isBank then
        local bank = MakeButton(f, name .. "BankButton", "Bank", 60)
        bank:SetPoint("TOPRIGHT", -14, -25)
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
    local sort = MakeButton(f, name .. "SortButton", "Sort", 80)
    if anchor then
        sort:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    else
        sort:SetPoint("TOPRIGHT", -14, -25)
    end
    sort.tip = isBank and "Sort the bank" or "Sort your bags"
    sort:SetScript("OnClick", function()
        f:StartSort()
    end)
    f.sortBtn = sort
    -- search box (150) + gap + Sort (80) + Bank (60) must fit next to the portrait
    f.minWidth = isBank and 360 or 420

    -- Header band, second row: filter tabs on the inner panel's top edge (the friends list tab look).
    f.tabs = {}
    local prev
    for i, flt in ipairs(ns.FILTERS) do
        local tab = CreateFrame("Button", name .. "Tab" .. i, f, "TabButtonTemplate")
        tab.key = flt.key
        tab.text = flt.label
        if prev then
            tab:SetPoint("LEFT", prev, "RIGHT", 0, 0)
        else
            tab:SetPoint("BOTTOMLEFT", f, "TOPLEFT", TABS_LEFT, -86)
        end
        tab:SetScript("OnClick", function(self)
            PlaySound("igMainMenuOptionCheckBoxOn")
            f.filter = self.key
            ns.MarkDirty(f)
        end)
        tab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.text .. ": " .. (self.count or 0) .. " items", 1, 1, 1)
            GameTooltip:Show()
        end)
        tab:SetScript("OnLeave", HideTip)
        f.tabs[i] = tab
        prev = tab
    end

    -- Grid anchor and one parent frame per bag (its ID is what the item button templates read).
    f.grid = CreateFrame("Frame", nil, f)
    f.grid:SetPoint("TOPLEFT", f, "TOPLEFT", LEFT, -GRID_TOP)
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

    -- Bag slots (inside the inner panel, under the grid): backpack and bags 1-4, or bank bags 5-11.
    f.bagSlots = {}
    local first, last = 0, 4
    if isBank then
        first, last = 5, 11
    end
    for bag = first, last do
        local b = f:MakeBagSlot(bag, #f.bagSlots + 1)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", LEFT + #f.bagSlots * STEP, BOTTOM)
        f.bagSlots[#f.bagSlots + 1] = b
    end

    -- Bottom bar: slot count on the left; money (bags) or slot price and Buy slot (bank) on the right.
    f.slotsText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.slotsText:SetPoint("LEFT", f, "BOTTOMLEFT", LEFT, 19)
    if isBank then
        local buy = MakeButton(f, name .. "BuyButton", BANKSLOTPURCHASE or "Purchase", 90)
        buy:SetPoint("BOTTOMRIGHT", -10, 8)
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
        local cost = CreateFrame("Frame", name .. "CostMoneyFrame", f, "SmallMoneyFrameTemplate")
        cost:SetPoint("RIGHT", buy, "LEFT", 4, 0)
        MoneyFrame_SetType(cost, "STATIC")
        f.cost = cost
    else
        local money = CreateFrame("Frame", name .. "MoneyFrame", f, "SmallMoneyFrameTemplate")
        money:SetPoint("RIGHT", f, "BOTTOMRIGHT", -4, 19)
        f.money = money
    end

    f:SetScript("OnShow", function(self)
        PlaySound("igBackPackOpen")
        if self.isBank then
            SetPortraitTexture(self.portrait, "npc")
        end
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
