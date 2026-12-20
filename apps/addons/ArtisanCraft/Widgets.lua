-- ArtisanCraft: flat widgets in the sketch's style (dark fill, thin gold-brown border, default WoW fonts).
local AC = ArtisanCraft
local C = AC.C
local W = {}
AC.W = W

local WHITE = "Interface\\Buttons\\WHITE8X8"

function W.Backdrop(f, bg, edge, size)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = size or 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    if edge then
        f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
    else
        f:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

function W.Panel(parent, bg, edge, size)
    local f = CreateFrame("Frame", nil, parent)
    W.Backdrop(f, bg, edge, size)
    return f
end

function W.Fill(parent, color, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(color[1], color[2], color[3], color[4] or 1)
    return t
end

-- 1px separator line.
function W.HLine(parent, color)
    local t = W.Fill(parent, color or C.line, "BORDER")
    t:SetHeight(1)
    return t
end

function W.VLine(parent, color)
    local t = W.Fill(parent, color or C.line, "BORDER")
    t:SetWidth(1)
    return t
end

function W.Text(parent, font, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

-- Flat button: fill, border, label; hover lightens the border.
function W.Button(parent, label, width, height, template)
    local b = CreateFrame("Button", nil, parent, template)
    b:SetWidth(width or 100)
    b:SetHeight(height or 26)
    W.Backdrop(b, C.button, C.border)
    b.label = W.Text(b, "GameFontHighlightSmall", C.text, "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(label or "")
    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3])
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        local e = self.edge or C.border
        self:SetBackdropBorderColor(e[1], e[2], e[3])
        GameTooltip:Hide()
    end)
    function b:SetLabel(text) self.label:SetText(text) end
    function b:SetColors(bg, edge, textColor)
        self.edge = edge
        W.Backdrop(self, bg, edge)
        if textColor then self.label:SetTextColor(textColor[1], textColor[2], textColor[3]) end
    end
    function b:SetEnabledLook(on)
        if on then self:Enable(); self:SetAlpha(1) else self:Disable(); self:SetAlpha(0.45) end
    end
    return b
end

-- Tab button (title bar view tabs, segmented "Group by").
function W.Tab(parent, label, width, height)
    local b = W.Button(parent, label, width, height)
    function b:SetSelected(on)
        self.selected = on
        if on then
            self:SetColors(C.tabOn, C.gold, C.textWhite)
        else
            self:SetColors(C.tabOff, C.line, C.muted)
        end
    end
    return b
end

-- Checkbox with a label in the sketch's soft text color.
function W.Check(parent, label, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetWidth(22)
    cb:SetHeight(22)
    cb.text = W.Text(cb, "GameFontHighlightSmall", C.soft)
    cb.text:SetPoint("LEFT", cb, "RIGHT", 0, 1)
    cb.text:SetText(label)
    cb:SetHitRectInsets(0, -cb.text:GetStringWidth() - 4, 0, 0)
    cb:SetScript("OnClick", function(self)
        if onClick then onClick(self:GetChecked() and true or false) end
    end)
    return cb
end

-- Rounded-look pill (status / source badges).
function W.Pill(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetHeight(16)
    W.Backdrop(p, C.pillPlain)
    p.text = W.Text(p, "GameFontHighlightSmall", C.gold, "CENTER")
    p.text:SetPoint("CENTER")
    function p:Set(text, bg, fg, edge)
        self.text:SetText(text)
        self.text:SetTextColor(fg[1], fg[2], fg[3])
        W.Backdrop(self, bg, edge)
        self:SetWidth(self.text:GetStringWidth() + 14)
    end
    return p
end

-- Icon square with a quality-colored border.
function W.Icon(parent, size)
    local f = CreateFrame("Button", nil, parent)
    f:SetWidth(size)
    f:SetHeight(size)
    W.Backdrop(f, C.inset, C.line)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    function f:Set(texture, edge)
        self.tex:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        local e = edge or C.line
        self:SetBackdropBorderColor(e[1], e[2], e[3])
    end
    return f
end
