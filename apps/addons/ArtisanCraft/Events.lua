-- ArtisanCraft: events, Blizzard trade skill replacement, recipe capture and slash commands.
local AC = ArtisanCraft
local L = AC.Logic

local ev = CreateFrame("Frame", "ArtisanCraftEvents")
AC.events = ev

local function copyDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then dst[k] = v end
    end
end

-- Show every recipe: clear the default trade skill filters and expand all headers.
local function clearFilters()
    if SetTradeSkillItemNameFilter then SetTradeSkillItemNameFilter("") end
    if SetTradeSkillSubClassFilter then SetTradeSkillSubClassFilter(0, 1, 1) end
    if SetTradeSkillInvSlotFilter then SetTradeSkillInvSlotFilter(0, 1, 1) end
    if SetTradeSkillItemLevelFilter then SetTradeSkillItemLevelFilter(0, 0) end
    if TradeSkillOnlyShowMakeable then TradeSkillOnlyShowMakeable(false) end
    if TradeSkillOnlyShowSkillUps then TradeSkillOnlyShowSkillUps(false) end
    ExpandTradeSkillSubClass(0)
end

-- Scan the open trade skill, remember its recipes per character and refresh the window.
function AC.Scan()
    AC.entries = L.ScanTradeSkill()
    local name, rank, maxRank = GetTradeSkillLine()
    AC.tradeName, AC.tradeRank, AC.tradeMax = name, rank, maxRank
    local skill = L.DetectSkill(AC.entries, name)
    AC.currentSkill = skill or AC.pendingSkill
    local linked = IsTradeSkillLinked and IsTradeSkillLinked()
    if skill and not linked then
        local known = ArtisanCraftChar.known
        known[skill] = known[skill] or {}
        local set = AC.wipe(known[skill])
        for _, e in ipairs(AC.entries) do
            if e.spell then set[e.spell] = true end
        end
        ArtisanCraftChar.scanned = ArtisanCraftChar.scanned or {}
        ArtisanCraftChar.scanned[skill] = time and time() or 0
    end
    -- keep the selection (by spell) across rescans
    local sel
    for _, e in ipairs(AC.entries) do
        if AC.selectedSpell and e.spell == AC.selectedSpell then sel = e break end
    end
    if not sel then
        for _, e in ipairs(AC.entries) do sel = e break end
    end
    AC.selected = sel
    AC.selectedSpell = sel and sel.spell
end

local function refreshAll()
    if not AC.IsShown() then return end
    AC.Scan()
    AC.UpdateHeader()
    AC.RefreshList()
    AC.UpdateDetail()
end

-- Throttled rescan (TRADE_SKILL_UPDATE and BAG_UPDATE come in bursts).
local pending, elapsed, closeTimer = false, 0, nil
ev:SetScript("OnUpdate", function(self, dt)
    if pending then
        elapsed = elapsed + dt
        if elapsed > 0.15 then
            pending = false
            if AC.tradeOpen then refreshAll() end
        end
    end
    if closeTimer then
        closeTimer = closeTimer - dt
        if closeTimer <= 0 then
            closeTimer = nil
            -- no new trade skill opened in the meantime: the window goes away with it
            if not AC.tradeOpen and AC.openedByTrade then
                AC.openedByTrade = false
                AC.Hide()
            elseif not AC.tradeOpen and AC.IsShown() then
                AC.ShowInfo(nil)
            end
        end
    end
end)

local function schedule()
    pending, elapsed = true, 0
end

local function onTradeShow()
    AC.tradeOpen = true
    closeTimer = nil
    AC.CreateWindow()
    clearFilters()
    local wasShown = AC.IsShown()
    if not wasShown then AC.openedByTrade = true end
    AC.InfoPanel():Hide()
    AC.Scan()
    if not wasShown then
        AC.Show("profession")
    else
        AC.SetView("profession")
        AC.UpdateRail()
        refreshAll()
    end
end

-- Replace Blizzard_TradeSkillUI's show function: UIParent calls TradeSkillFrame_Show on TRADE_SKILL_SHOW.
local function hookBlizzard()
    if AC.hooked then return end
    if not TradeSkillFrame_Show then
        LoadAddOn("Blizzard_TradeSkillUI")
    end
    if not TradeSkillFrame_Show then return end
    AC.hooked = true
    AC.blizzardShow = TradeSkillFrame_Show
    TradeSkillFrame_Show = function(...)
        if ArtisanCraftSettings.useBlizzard then
            return AC.blizzardShow(...)
        end
        -- our window handles it from the TRADE_SKILL_SHOW event
    end
end

ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "ArtisanCraft" then
        ArtisanCraftSettings = ArtisanCraftSettings or {}
        copyDefaults(ArtisanCraftSettings, AC.DEFAULTS)
        ArtisanCraftChar = ArtisanCraftChar or {}
        ArtisanCraftChar.known = ArtisanCraftChar.known or {}
    elseif event == "PLAYER_LOGIN" then
        hookBlizzard()
    elseif event == "TRADE_SKILL_SHOW" then
        if ArtisanCraftSettings.useBlizzard then return end
        hookBlizzard()
        onTradeShow()
    elseif event == "TRADE_SKILL_CLOSE" then
        if not AC.tradeOpen then return end
        AC.tradeOpen = false
        AC.tradeName = nil
        if AC.IsShown() then closeTimer = 0.25 end
    elseif event == "TRADE_SKILL_UPDATE" or event == "BAG_UPDATE" then
        if AC.tradeOpen and AC.IsShown() then schedule() end
    elseif event == "SKILL_LINES_CHANGED" then
        if AC.IsShown() then
            AC.UpdateRail()
            AC.UpdateHeader()
            AC.RefreshPlanner()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if AC.hideAfterCombat then
            AC.hideAfterCombat = nil
            AC.Hide()
        end
        if AC.railDirty and AC.IsShown() then
            AC.UpdateRail()
            AC.UpdateHeader()
        end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP" then
        if AC.IsShown() then AC.RefreshPlanner() AC.UpdateSlots() end
    end
end)

for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_UPDATE",
    "BAG_UPDATE", "SKILL_LINES_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do
    ev:RegisterEvent(e)
end

------------------------------------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------------------------------------
SLASH_ARTISANCRAFT1 = "/acraft"
SLASH_ARTISANCRAFT2 = "/artisancraft"
SlashCmdList["ARTISANCRAFT"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S*)%s*(.*)$")
    local s = ArtisanCraftSettings
    if cmd == "" then
        AC.Toggle()
    elseif cmd == "planner" or cmd == "slot" then
        AC.Show("slot")
    elseif cmd == "blizzard" then
        s.useBlizzard = not s.useBlizzard
        AC.Print(s.useBlizzard and "Using the Blizzard trade skill window." or "Using the ArtisanCraft window.")
        if AC.tradeOpen then CloseTradeSkill() end
    elseif cmd == "scale" then
        local v = tonumber(arg)
        if v and v >= 0.5 and v <= 1.5 then
            s.scale = v
            if AC.Frame() then AC.Frame():SetScale(v) end
            AC.Print("Scale " .. v)
        else
            AC.Print("Usage: /acraft scale 0.5-1.5 (now " .. (s.scale or 1) .. ")")
        end
    elseif cmd == "reset" then
        s.pos = nil
        s.scale = 1
        local f = AC.Frame()
        if f then
            f:ClearAllPoints()
            f:SetPoint("CENTER")
            f:SetScale(1)
        end
        AC.Print("Window position and scale reset.")
    else
        AC.Print("/acraft - toggle the window")
        AC.Print("/acraft planner - open the gear planner (by item slot)")
        AC.Print("/acraft blizzard - toggle the Blizzard trade skill window instead")
        AC.Print("/acraft scale <0.5-1.5> - window scale")
        AC.Print("/acraft reset - reset position and scale")
    end
end
