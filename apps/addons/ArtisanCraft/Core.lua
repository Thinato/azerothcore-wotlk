-- ArtisanCraft: unified profession window. Shared namespace, constants and small helpers.
ArtisanCraft = ArtisanCraft or {}
local AC = ArtisanCraft

AC.VERSION = "1.0.0"

-- Colors from the design sketch (r, g, b in 0..1).
local function hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end
AC.hex = hex

AC.C = {
    page      = hex("17130e"),
    border    = hex("6b5530"),
    inset     = hex("2a2116"),
    titlebar  = hex("1f1912"),
    line      = hex("3d3122"),
    rail      = hex("14100c"),
    field     = hex("100d09"),
    card      = hex("1f1912"),
    text      = hex("e9e0cc"),
    textHi    = hex("f3e6c4"),
    textWhite = hex("fff3dc"),
    muted     = hex("b3a68e"),
    faint     = hex("8d8170"),
    soft      = hex("d6cbb4"),
    gold      = hex("e8c36a"),
    tabOn     = hex("3a2e1d"),
    tabOff    = hex("1a150f"),
    rowSel    = hex("2f261a"),
    rowHover  = hex("2c2419"),
    bar       = hex("4f8f3a"),
    button    = hex("2a2116"),
    create    = hex("8a2a1a"),
    createEdge = hex("c9a24f"),
    good      = hex("7fd27f"),
    bad       = hex("e08a7c"),
    missing   = hex("d9776a"),
    pillRed   = hex("3a1f1a"), pillRedText = hex("e8a093"),
    pillGold  = hex("3a2e1d"), pillGoldText = hex("f2d34b"),
    pillGreen = hex("1f2f1b"), pillGreenText = hex("7fd27f"),
    pillPlain = hex("2c2419"),
}

-- Trade skill difficulty colors and labels.
AC.DIFF = {
    optimal = { color = hex("ff8a4c"), label = "Orange: always gives skill" },
    medium  = { color = hex("f2d34b"), label = "Yellow: usually gives skill" },
    easy    = { color = hex("52c75a"), label = "Green: rarely gives skill" },
    trivial = { color = hex("9a9a9a"), label = "Grey: no skill" },
}

-- Item quality colors (sketch palette; 5+ fall back to the game's table).
AC.QUALITY = {
    [0] = hex("9d9d9d"), [1] = hex("e9e0cc"), [2] = hex("3ddc3d"), [3] = hex("4aa3ff"), [4] = hex("c27cff"),
    [5] = hex("ff8000"), [6] = hex("e6cc80"), [7] = hex("e6cc80"),
}

-- Profession spells: their localized names match the skill line names (used to map GetSkillLineInfo names to
-- skill line ids on any locale). Custom lines without a client spell fall back to the RecipeDB name.
AC.NAME_SPELL = {
    [164] = 2018, [165] = 2108, [171] = 2259, [186] = 2575, [197] = 3908, [202] = 4036,
    [333] = 7411, [393] = 8613, [755] = 25229, [773] = 45357, [185] = 2550, [129] = 3273, [356] = 7620,
}
-- Short labels for the rail.
AC.ABBR = {
    [164] = "BS", [165] = "LW", [171] = "AL", [182] = "HB", [186] = "MI", [197] = "TA", [202] = "EN",
    [333] = "EC", [393] = "SK", [755] = "JC", [773] = "IN", [900] = "WC", [901] = "WW", [185] = "CO",
    [129] = "FA", [356] = "FI",
}
-- Salvage ability per profession (mod-salvage).
AC.SALVAGE = { [164] = 105000, [165] = 105001, [197] = 105002, [202] = 105003 }
-- Primary profession slots by level (mod-profession-slots default ProfessionSlots.Schedule).
AC.SLOT_SCHEDULE = { { 1, 1 }, { 5, 2 }, { 20, 3 }, { 40, 4 }, { 60, 5 }, { 80, 6 } }

AC.SOURCE_GROUPS = { "Boss recipes", "World drops", "Trainer", "Other" }

-- Small helpers ------------------------------------------------------------------------------------------
AC.wipe = wipe or function(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

function AC.ColorText(c, text)
    return string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, text)
end

function AC.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe8c36aArtisanCraft|r: " .. tostring(msg))
end

-- Spell id from a trade skill recipe link ("|Henchant:7817|h[...]|h").
function AC.SpellFromLink(link)
    if not link then return nil end
    local id = link:match("enchant:(%d+)") or link:match("spell:(%d+)")
    return id and tonumber(id)
end

function AC.ItemFromLink(link)
    if not link then return nil end
    local id = link:match("item:(%d+)")
    return id and tonumber(id)
end

-- Saved variables defaults.
AC.DEFAULTS = {
    useBlizzard = false,
    scale = 1.0,
    groupBy = "source",
    haveFirst = true,
    skillOnly = false,
    onlyUpgrades = true,
    onlyMine = false,
    levelWindow = 5,
    view = "profession",
}
