-- ArtisanBags: shared namespace, saved settings and small helpers.
-- A global table is used as the namespace so every file (and the offline harness) can reach it.

ArtisanBags = ArtisanBags or {}
local ns = ArtisanBags

ns.BAG_IDS = { 0, 1, 2, 3, 4 }
ns.BANK_IDS = { -1, 5, 6, 7, 8, 9, 10, 11 }
ns.MAX_SLOTS = 36 -- MAX_CONTAINER_ITEMS in 3.3.5

local DEFAULTS = {
    columns = 12,
    scale = 1,
    filterMode = "hide", -- "hide": a filter collapses the grid to matches; "dim": keeps every slot, dims the rest
}

function ns.InitDB()
    if type(ArtisanBagsDB) ~= "table" then
        ArtisanBagsDB = {}
    end
    local db = ArtisanBagsDB
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then
            db[k] = v
        end
    end
    if type(db.pos) ~= "table" then
        db.pos = {}
    end
    ns.db = db
    return db
end

function ns.ResetDB()
    local db = ns.db
    for k, v in pairs(DEFAULTS) do
        db[k] = v
    end
    db.pos = {}
end

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100ArtisanBags|r: " .. tostring(msg))
    end
end

-- Once-per-frame refresh queue: events only mark windows dirty, the driver redraws them on the next frame.
local driver = CreateFrame("Frame")
driver:Hide()
local dirty = {}
local timers = {}

function ns.MarkDirty(win)
    if win then
        dirty[win] = true
        driver:Show()
    end
end

function ns.MarkAllDirty()
    ns.MarkDirty(ns.bagsWin)
    ns.MarkDirty(ns.bankWin)
end

-- Run fn once after delay seconds (3.3.5 has no C_Timer).
function ns.After(delay, fn)
    timers[#timers + 1] = { t = delay, fn = fn }
    driver:Show()
end

driver:SetScript("OnUpdate", function(self, elapsed)
    for win in pairs(dirty) do
        dirty[win] = nil
        win:Refresh()
    end
    local i = 1
    while i <= #timers do
        local tm = timers[i]
        tm.t = tm.t - elapsed
        if tm.t <= 0 then
            table.remove(timers, i)
            tm.fn()
        else
            i = i + 1
        end
    end
    if not next(dirty) and #timers == 0 then
        self:Hide()
    end
end)
