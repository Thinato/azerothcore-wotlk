-- ArtisanCraft: native 3.3.5 widgets. Only stock textures and FrameXML templates (UIPanelButtonTemplate,
-- UICheckButtonTemplate, InputBoxTemplate, ItemButtonTemplate, UIPanelCloseButton).
local AC = ArtisanCraft
local W = {}
AC.W = W

local count = 0
-- Unique global name: most templates name their regions "$parent...", so a named frame is needed.
function W.Name(kind)
    count = count + 1
    return "ArtisanCraft" .. kind .. count
end

-- Portrait frame skin -------------------------------------------------------------------------------------
-- The trade skill window art (UI-ClassTrainer-TopLeft/TopRight, UI-TradeSkill-BotLeft, UI-ClassTrainer-BotRight)
-- cut into nine pieces so it stretches to any size. Frame coordinates: the title bar's top edge is y = 0, the
-- grey header band spans y -21..-82, the dark inner panel W.INNER, the bottom button bar is centred at y = 19
-- above the bottom edge. The portrait ring sticks out above and left of the frame like the stock windows.
local TL = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopLeft"     -- 256 x 256
local TR = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopRight"    -- 128 x 256
local BL = "Interface\\TradeSkillFrame\\UI-TradeSkill-BotLeft"         -- 256 x 256
local BR = "Interface\\ClassTrainerFrame\\UI-ClassTrainer-BotRight"    -- 128 x 256
-- file, texture width, source x0, y0, x1, y1 (pixels), then two anchors { point, x, y } (one anchor + size when
-- the piece does not stretch on that axis).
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
W.INNER = { left = 10, top = 84, right = 12, bottom = 31 }   -- dark inner panel insets

-- Builds the skin on f and adds f.portrait (texture, named), f.titleText, f.closeButton and a drag handle on the
-- title bar. onDragStop runs after a move.
function W.Skin(f, onDragStop)
    local name = f:GetName()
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
    f.portrait = f:CreateTexture(name .. "Portrait", "BACKGROUND")
    f.portrait:SetWidth(60)
    f.portrait:SetHeight(60)
    f.portrait:SetPoint("TOPLEFT", -3, 7)

    f.titleText = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f.titleText:SetPoint("TOP", 15, -4)

    f.closeButton = CreateFrame("Button", name .. "CloseButton", f, "UIPanelCloseButton")
    f.closeButton:SetPoint("TOPRIGHT", 6, 5)

    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT", 60, 0)
    drag:SetPoint("TOPRIGHT", -30, 0)
    drag:SetHeight(22)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() f:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        if onDragStop then onDragStop() end
    end)
end

-- Text and controls -----------------------------------------------------------------------------------------
function W.Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

function W.SetColor(fs, c)
    fs:SetTextColor(c[1], c[2], c[3])
end

local function showTooltip(self)
    if self.tooltip then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end
end

local function hideTooltip()
    GameTooltip:Hide()
end

-- Red panel button (UIPanelButtonTemplate). template adds e.g. SecureActionButtonTemplate.
function W.Button(parent, label, width, height, template)
    local b = CreateFrame("Button", W.Name("Button"), parent,
        template and ("UIPanelButtonTemplate, " .. template) or "UIPanelButtonTemplate")
    b:SetWidth(width or 80)
    b:SetHeight(height or 22)
    b:SetText(label or "")
    b:SetScript("OnEnter", showTooltip)
    b:SetScript("OnLeave", hideTooltip)
    return b
end

-- UICheckButtonTemplate with its label; onClick(checked).
function W.Check(parent, label, onClick)
    local name = W.Name("Check")
    local cb = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    cb:SetWidth(24)
    cb:SetHeight(24)
    cb.text = _G[name .. "Text"]
    cb.text:SetText(label)
    cb:SetHitRectInsets(0, -(cb.text:GetStringWidth() + 4), 0, 0)
    cb:SetScript("OnClick", function(self)
        PlaySound(self:GetChecked() and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
        if onClick then onClick(self:GetChecked() and true or false) end
    end)
    cb:SetScript("OnEnter", showTooltip)
    cb:SetScript("OnLeave", hideTooltip)
    return cb
end

-- InputBoxTemplate with the magnifier icon and a grey placeholder; onChange(text).
function W.SearchBox(parent, name, width, placeholder, onChange)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetWidth(width)
    box:SetHeight(20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(16, 4, 0, 0)
    local icon = box:CreateTexture(nil, "OVERLAY")
    icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    icon:SetWidth(14)
    icon:SetHeight(14)
    icon:SetPoint("LEFT", 0, -1)
    icon:SetVertexColor(0.6, 0.6, 0.6)
    local hint = W.Text(box, "GameFontDisableSmall")
    hint:SetPoint("LEFT", 17, 0)
    hint:SetText(placeholder)
    local function update(self)
        if self:GetText() == "" and not self.focused then hint:Show() else hint:Hide() end
    end
    box:SetScript("OnEditFocusGained", function(self)
        self.focused = true
        update(self)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self.focused = nil
        self:HighlightText(0, 0)
        update(self)
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnTextChanged", function(self)
        update(self)
        if onChange then onChange(self:GetText()) end
    end)
    return box
end

-- Inset with the tooltip border, used around lists.
function W.Inset(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0, 0, 0, 0.5)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    return f
end

-- Item slot button (ItemButtonTemplate: icon, count, UI-Quickslot2 frame) with a quality glow.
function W.ItemButton(parent, name)
    local b = CreateFrame("Button", name or W.Name("Item"), parent, "ItemButtonTemplate")
    b.icon = _G[b:GetName() .. "IconTexture"]
    b.count = _G[b:GetName() .. "Count"]
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.glow:SetBlendMode("ADD")
    b.glow:SetWidth(67)
    b.glow:SetHeight(67)
    b.glow:SetPoint("CENTER")
    b.glow:Hide()
    return b
end

-- Quality border: green and better (and quest items when quest is set) glow in their color.
function W.SetGlow(b, quality, quest)
    if quest then
        b.glow:SetVertexColor(1, 0.82, 0)
        b.glow:SetAlpha(0.7)
        b.glow:Show()
    elseif quality and quality >= 2 then
        local c = AC.QualityColor(quality)
        b.glow:SetVertexColor(c[1], c[2], c[3])
        b.glow:SetAlpha(0.7)
        b.glow:Show()
    else
        b.glow:Hide()
    end
end
