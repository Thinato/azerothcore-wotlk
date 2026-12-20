-- ArtisanBags: replaces the stock bag functions, takes over the bank, handles events and /abags.

local ns = ArtisanBags

local NUM_PLAYER_BAGS = NUM_BAG_SLOTS or 4
local orig = {}

local function IsPlayerBag(id)
    return type(id) == "number" and id >= 0 and id <= NUM_PLAYER_BAGS
end

local function IsBankBag(id)
    return type(id) == "number" and (id == -1 or (id > NUM_PLAYER_BAGS and id <= NUM_PLAYER_BAGS + 7))
end

-- auto = opened by a merchant, the mailbox, the bank... and closed again by them (like OpenBackpack).
function ns.ShowBags(auto)
    local w = ns.bagsWin
    if w:IsShown() then
        return true
    end
    w:Show()
    w.autoOpened = auto and true or nil
    return false
end

function ns.ToggleBags()
    local w = ns.bagsWin
    if w:IsShown() then
        w:Hide()
    else
        ns.ShowBags(false)
    end
end

function ns.AutoCloseBags()
    local w = ns.bagsWin
    if w:IsShown() and w.autoOpened then
        w:Hide()
    end
end

-- Keep the micro-bar backpack and bag buttons highlighted while the window is open.
function ns.UpdateBagButtonChecks()
    local shown = ns.bagsWin and ns.bagsWin:IsShown() and 1 or nil
    if MainMenuBarBackpackButton then
        MainMenuBarBackpackButton:SetChecked(shown)
    end
    for i = 0, 3 do
        local b = _G["CharacterBag" .. i .. "Slot"]
        if b then
            b:SetChecked(shown)
        end
    end
end

local function InstallHooks()
    for _, fn in ipairs({ "ToggleBackpack", "ToggleBag", "OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack",
        "OpenAllBags", "CloseAllBags" }) do
        orig[fn] = _G[fn]
    end

    ToggleBackpack = function()
        ns.ToggleBags()
    end

    ToggleBag = function(id)
        if IsPlayerBag(id) then
            ns.ToggleBags()
        elseif IsBankBag(id) and ns.atBank then
            ns.bankWin:Show()
        else
            return orig.ToggleBag(id) -- keyring
        end
    end

    OpenBag = function(id)
        if IsPlayerBag(id) then
            ns.ShowBags(false)
        elseif IsBankBag(id) and ns.atBank then
            ns.bankWin:Show()
        else
            return orig.OpenBag(id)
        end
    end

    CloseBag = function(id)
        if IsPlayerBag(id) or IsBankBag(id) then
            return -- the combined windows close as a whole
        end
        return orig.CloseBag(id)
    end

    -- MerchantFrame keeps the return value and calls CloseBackpack on close only if it was not open before.
    OpenBackpack = function()
        if ns.ShowBags(true) then
            return 1
        end
        return nil
    end

    CloseBackpack = function()
        ns.AutoCloseBags()
    end

    -- Bound to "Open All Bags": toggles, or opens with forceOpen.
    OpenAllBags = function(forceOpen)
        if forceOpen then
            ns.ShowBags(true)
        else
            ns.ToggleBags()
        end
    end

    -- UIParent calls this (securecall) when a center panel opens; stock behavior closes all bags.
    CloseAllBags = function()
        ns.bagsWin:Hide()
        if orig.CloseBag then
            orig.CloseBag(KEYRING_CONTAINER or -2)
        end
    end

    -- The stock buttons recompute their checked state from ContainerFrames; correct it afterwards.
    if BackpackButton_UpdateChecked then
        hooksecurefunc("BackpackButton_UpdateChecked", ns.UpdateBagButtonChecks)
    end
    if BagSlotButton_UpdateChecked then
        hooksecurefunc("BagSlotButton_UpdateChecked", ns.UpdateBagButtonChecks)
    end

    -- Safety net: if anything still opens a stock container frame for our bags, hide it and show ours.
    if ContainerFrame_GenerateFrame then
        hooksecurefunc("ContainerFrame_GenerateFrame", function(frame, size, id)
            if IsPlayerBag(id) then
                frame:Hide()
                ns.ShowBags(false)
            elseif IsBankBag(id) and ns.atBank then
                frame:Hide()
                ns.bankWin:Show()
            end
        end)
    end

    -- Take the bank over: the stock BankFrame never shows (its OnHide would call CloseBankFrame), and our
    -- window handles BANKFRAME_OPENED / BANKFRAME_CLOSED instead.
    if BankFrame then
        BankFrame:UnregisterAllEvents()
        if BankFrame:IsShown() then
            HideUIPanel(BankFrame)
        end
    end
end

-- Events ----------------------------------------------------------------------------------------------

local events = CreateFrame("Frame")

local handlers = {}

function handlers.PLAYER_LOGIN()
    ns.InitDB()
    ns.bagsWin = ns.CreateWindow("bags")
    ns.bankWin = ns.CreateWindow("bank")
    -- Pre-create the bag item buttons so nothing is created later (e.g. in combat) for normal bags.
    ns.bagsWin:Precreate(0, math.max(16, GetContainerNumSlots(0) or 0))
    for bag = 1, NUM_PLAYER_BAGS do
        ns.bagsWin:Precreate(bag, ns.MAX_SLOTS)
    end
    InstallHooks()
    for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED", "UNIT_INVENTORY_CHANGED",
        "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
        "PLAYER_MONEY", "BAG_CLOSED", "PLAYER_REGEN_DISABLED" }) do
        events:RegisterEvent(e)
    end
    pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED") -- later clients only
end

function handlers.BAG_UPDATE(bag)
    if IsPlayerBag(bag) then
        ns.MarkDirty(ns.bagsWin)
    elseif IsBankBag(bag) then
        ns.MarkDirty(ns.bankWin)
    else
        ns.MarkAllDirty()
    end
end

function handlers.UNIT_INVENTORY_CHANGED(unit)
    if unit == "player" then
        ns.MarkAllDirty()
    end
end

function handlers.PLAYERBANKSLOTS_CHANGED()
    ns.MarkDirty(ns.bankWin)
end
handlers.PLAYERBANKBAGSLOTS_CHANGED = handlers.PLAYERBANKSLOTS_CHANGED

function handlers.PLAYER_MONEY()
    ns.MarkAllDirty() -- money text, and the buy-slot price color
end

function handlers.BANKFRAME_OPENED()
    ns.atBank = true
    if not ns.bankWin.precreated then
        ns.bankWin.precreated = true
        ns.bankWin:Precreate(-1, GetContainerNumSlots(-1) or 28)
        for bag = NUM_PLAYER_BAGS + 1, NUM_PLAYER_BAGS + 7 do
            ns.bankWin:Precreate(bag, GetContainerNumSlots(bag) or 0)
        end
    end
    ns.bankWin:Show()
    ns.ShowBags(true)
end

function handlers.BANKFRAME_CLOSED()
    ns.atBank = false -- before hiding, so OnHide does not call CloseBankFrame again
    ns.bankWin:Hide()
    ns.AutoCloseBags()
end

function handlers.PLAYER_REGEN_DISABLED()
    if ns.Sort.IsRunning() then
        ns.Sort.Stop("entered combat.")
    end
end

local function Default()
    ns.MarkAllDirty()
end

events:SetScript("OnEvent", function(self, event, ...)
    local h = handlers[event] or Default
    h(...)
end)
events:RegisterEvent("PLAYER_LOGIN")

-- Slash command -----------------------------------------------------------------------------------------

local function ApplyLayout()
    ns.bagsWin:RestorePosition()
    ns.bankWin:RestorePosition()
    ns.MarkAllDirty()
end

SLASH_ARTISANBAGS1 = "/abags"
SlashCmdList["ARTISANBAGS"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    local db = ns.db
    if cmd == "" then
        ns.ToggleBags()
    elseif cmd == "columns" or cmd == "cols" then
        local n = tonumber(arg)
        if n and n >= 6 and n <= 24 then
            db.columns = math.floor(n)
            ns.MarkAllDirty()
            ns.Print("columns set to " .. db.columns)
        else
            ns.Print("usage: /abags columns 6-24 (now " .. db.columns .. ")")
        end
    elseif cmd == "scale" then
        local x = tonumber(arg)
        if x and x >= 0.5 and x <= 2 then
            db.scale = x
            ApplyLayout()
            ns.Print("scale set to " .. x)
        else
            ns.Print("usage: /abags scale 0.5-2 (now " .. db.scale .. ")")
        end
    elseif cmd == "filter" and (arg == "hide" or arg == "dim") then
        db.filterMode = arg
        ns.MarkAllDirty()
        ns.Print("filters now " .. (arg == "hide" and "hide" or "dim") .. " non-matching items")
    elseif cmd == "reset" then
        ns.ResetDB()
        ApplyLayout()
        ns.Print("position, columns, scale and filter mode reset")
    else
        ns.Print("/abags - toggle bags; /abags columns N; /abags scale X; /abags filter hide|dim; /abags reset")
    end
end
