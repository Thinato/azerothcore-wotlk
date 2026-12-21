-- ArtisanCraft: unified profession window. Shared namespace, constants and small helpers.
ArtisanCraft = ArtisanCraft or {}
local AC = ArtisanCraft

AC.VERSION = "1.0.0"

-- Blizzard font colors (r, g, b in 0..1), as in FrameXML's NORMAL_FONT_COLOR and friends.
AC.COLOR = {
    gold   = { 1.0, 0.82, 0.0 },
    white  = { 1.0, 1.0, 1.0 },
    light  = { 0.8, 0.8, 0.8 },
    grey   = { 0.5, 0.5, 0.5 },
    red    = { 1.0, 0.1, 0.1 },
    green  = { 0.1, 1.0, 0.1 },
}

-- Trade skill difficulty colors (Blizzard_TradeSkillUI's TradeSkillTypeColor) and labels.
AC.DIFF = {
    optimal = { color = { 1.00, 0.50, 0.25 }, label = "Orange: always gives skill" },
    medium  = { color = { 1.00, 1.00, 0.00 }, label = "Yellow: usually gives skill" },
    easy    = { color = { 0.25, 0.75, 0.25 }, label = "Green: rarely gives skill" },
    trivial = { color = { 0.50, 0.50, 0.50 }, label = "Grey: no skill" },
}

-- Item quality color as an {r, g, b} list (the client's ITEM_QUALITY_COLORS).
function AC.QualityColor(quality)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if c then return { c.r, c.g, c.b } end
    return AC.COLOR.white
end

-- Profession spells: their localized names match the skill line names (used to map GetSkillLineInfo names to
-- skill line ids on any locale). Custom lines without a client spell fall back to the RecipeDB name.
AC.NAME_SPELL = {
    [164] = 2018, [165] = 2108, [171] = 2259, [186] = 2575, [197] = 3908, [202] = 4036,
    [333] = 7411, [393] = 8613, [755] = 25229, [773] = 45357, [185] = 2550, [129] = 3273, [356] = 7620,
}
-- Profession icons (stock 3.3.5 icons) for the side tabs and the portrait.
AC.ICON = {
    [164] = "Interface\\Icons\\Trade_BlackSmithing", [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [171] = "Interface\\Icons\\Trade_Alchemy", [182] = "Interface\\Icons\\Trade_Herbalism",
    [186] = "Interface\\Icons\\Trade_Mining", [197] = "Interface\\Icons\\Trade_Tailoring",
    [202] = "Interface\\Icons\\Trade_Engineering", [333] = "Interface\\Icons\\Trade_Engraving",
    [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", [755] = "Interface\\Icons\\INV_Misc_Gem_01",
    [773] = "Interface\\Icons\\INV_Inscription_Tradeskill01", [900] = "Interface\\Icons\\INV_TradeskillItem_03",
    [901] = "Interface\\Icons\\INV_TradeskillItem_01", [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", [356] = "Interface\\Icons\\Trade_Fishing",
}
AC.ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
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
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100ArtisanCraft|r: " .. tostring(msg))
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
