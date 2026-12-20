-- ArtisanBags: shared namespace, saved settings, colors and small helpers.
-- A global table is used as the namespace so every file (and the offline harness) can reach it.

ArtisanBags = ArtisanBags or {}
local ns = ArtisanBags

ns.BAG_IDS = { 0, 1, 2, 3, 4 }
ns.BANK_IDS = { -1, 5, 6, 7, 8, 9, 10, 11 }
ns.MAX_SLOTS = 36 -- MAX_CONTAINER_ITEMS in 3.3.5

-- Colors from the design sketch (Bags.dc.html), as 0..1 RGB.
ns.COLORS = {
    bg       = { 0.090, 0.075, 0.055 }, -- #17130e panel
    border   = { 0.420, 0.333, 0.188 }, -- #6b5530 panel and button edge
    gold     = { 0.910, 0.765, 0.416 }, -- #e8c36a title, hover edge
    text     = { 0.914, 0.878, 0.800 }, -- #e9e0cc
    muted    = { 0.702, 0.651, 0.557 }, -- #b3a68e slot count, footer label
    dim      = { 0.553, 0.506, 0.439 }, -- #8d8170 filter counts, placeholder
    button   = { 0.165, 0.129, 0.086 }, -- #2a2116 button fill, empty slot edge
    line     = { 0.239, 0.192, 0.133 }, -- #3d3122 separators, idle chip edge
    well     = { 0.063, 0.051, 0.035 }, -- #100d09 search box
    slot     = { 0.071, 0.059, 0.043 }, -- #120f0b empty slot fill
    chip     = { 0.122, 0.098, 0.071 }, -- #1f1912 idle filter chip
    chipOn   = { 0.227, 0.180, 0.114 }, -- #3a2e1d active filter chip
    bright   = { 1.000, 0.953, 0.863 }, -- #fff3dc active chip text
    chipText = { 0.839, 0.796, 0.706 }, -- #d6cbb4 idle chip text
    bagEdge  = { 0.290, 0.235, 0.157 }, -- #4a3c28 footer bag buttons
    junk     = { 0.616, 0.616, 0.616 }, -- #9d9d9d
    quest    = { 1.000, 0.820, 0.000 },
}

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
        DEFAULT_CHAT_FRAME:AddMessage("|cffe8c36aArtisanBags|r: " .. tostring(msg))
    end
end

-- "12 g 48 s 06 c" with the coin letters colored like the sketch.
function ns.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local g = math.floor(copper / 10000)
    local s = math.floor(copper / 100) % 100
    local c = copper % 100
    local G, S, C = "|cffe8c36a g|r", "|cffc9c9c9 s|r", "|cffc98a4f c|r"
    if g > 0 then
        return string.format("%d%s %02d%s %02d%s", g, G, s, S, c, C)
    elseif s > 0 then
        return string.format("%d%s %02d%s", s, S, c, C)
    end
    return string.format("%d%s", c, C)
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
