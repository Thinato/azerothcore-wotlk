-- ArtisanCraft: lazy access to the generated RecipeDB (Data/RecipeDB.lua).
local AC = ArtisanCraft
local Data = {}
AC.Data = Data

local DB = ArtisanCraftDB
local S = DB.S

local recipes        -- spell -> record
local bySkill        -- skill line -> { record, ... }
local items          -- item id -> info
local createdBy      -- item id -> skill line of a recipe that makes it

local KIND_GROUP = { B = "Boss recipes", W = "World drops", T = "Trainer", A = "Trainer" }

local function str(i)
    i = tonumber(i)
    return (i and i > 0) and S[i] or ""
end
Data.str = str

local function split(line, sep)
    local out, n = {}, 0
    for field in (line .. sep):gmatch("(.-)" .. sep) do
        n = n + 1
        out[n] = field
    end
    return out
end

local function parseItems()
    items = {}
    for line in DB.items:gmatch("[^\n]+") do
        local f = split(line, ";")
        local id = tonumber(f[1])
        items[id] = {
            id = id, name = str(f[2]), quality = tonumber(f[3]), invType = tonumber(f[4]),
            class = tonumber(f[5]), subclass = tonumber(f[6]), ilvl = tonumber(f[7]),
            reqLevel = tonumber(f[8]), bind = tonumber(f[9]),
        }
    end
end

local function parseRecipes()
    recipes, bySkill, createdBy = {}, {}, {}
    for skill, block in pairs(DB.recipes) do
        local list = {}
        bySkill[skill] = list
        for line in block:gmatch("[^\n]+") do
            local f = split(line, ";")
            local r = {
                spell = tonumber(f[1]), item = tonumber(f[2]), req = tonumber(f[3]), yellow = tonumber(f[4]),
                grey = tonumber(f[5]), kind = f[6], srcA = str(f[7]), srcB = str(f[8]),
                recipeItem = tonumber(f[9]), flags = tonumber(f[10]) or 0, skill = skill,
                reagents = {}, totems = {}, focus = str(f[13]), tools = {},
            }
            r.green = math.floor((r.yellow + r.grey) / 2)
            for id, n in (f[11] or ""):gmatch("(%d+)%*(%d+)") do
                r.reagents[#r.reagents + 1] = { tonumber(id), tonumber(n) }
            end
            for id in (f[12] or ""):gmatch("%d+") do r.totems[#r.totems + 1] = tonumber(id) end
            for id in (f[14] or ""):gmatch("%d+") do r.tools[#r.tools + 1] = str(id) end
            recipes[r.spell] = r
            list[#list + 1] = r
            if r.item > 0 and not createdBy[r.item] then createdBy[r.item] = skill end
        end
    end
end

function Data.Load()
    if not recipes then
        parseItems()
        parseRecipes()
    end
end

function Data.Recipe(spell)
    Data.Load()
    return spell and recipes[spell]
end

function Data.RecipesForSkill(skill)
    Data.Load()
    return bySkill[skill] or {}
end

function Data.AllSkills()
    Data.Load()
    return bySkill
end

function Data.Item(id)
    Data.Load()
    return id and items[id]
end

-- Item name: client cache first, RecipeDB second.
function Data.ItemName(id)
    local name = GetItemInfo(id)
    if name then return name end
    local it = Data.Item(id)
    return it and it.name ~= "" and it.name or ("item:" .. tostring(id))
end

function Data.SkillName(skill)
    local s = DB.skills[skill]
    local spell = AC.NAME_SPELL[skill]
    local loc = spell and GetSpellInfo(spell)
    return loc or (s and str(s[1])) or ("Skill " .. tostring(skill))
end

function Data.SkillCastSpell(skill)
    local s = DB.skills[skill]
    return s and s[2] or 0
end

function Data.IsPrimary(skill)
    local s = DB.skills[skill]
    return s and s[3] == 1
end

function Data.Skills()
    return DB.skills
end

-- Group label of a recipe for "Group by: Source".
function Data.SourceGroup(r)
    return (r and KIND_GROUP[r.kind]) or "Other"
end

-- Source badge text ("Boss recipe · Ragefire Chasm").
function Data.SourceBadge(r)
    if not r then return "Unknown source" end
    local k = r.kind
    if k == "B" then return "Boss recipe" .. (r.srcA ~= "" and (" · " .. r.srcA) or "") end
    if k == "W" then return "World drop recipe" .. (r.srcB ~= "" and (" · " .. r.srcB) or "") end
    if k == "T" then return "Trainer" end
    if k == "A" then return "Learned with skill" end
    if k == "V" then
        if r.flags % 4 >= 2 then return "Tier set · " .. (r.srcB ~= "" and r.srcB or "vendor") end
        return "Vendor" .. (r.srcB ~= "" and (" · " .. r.srcB) or "")
    end
    if k == "Q" then return "Quest" .. (r.srcB ~= "" and (" · " .. r.srcB) or "") end
    if k == "D" then return "Drop · " .. (r.srcB ~= "" and r.srcB or r.srcA) end
    return r.srcA ~= "" and r.srcA or "Unknown source"
end

-- Short source text for the gear planner ("Ragefire Chasm bosses").
function Data.SourceShort(r)
    if not r then return "" end
    local k = r.kind
    if k == "B" then return r.srcA ~= "" and (r.srcA .. " bosses") or "Boss drop" end
    if k == "W" then return r.srcB ~= "" and ("World drop, " .. r.srcB) or "World drop" end
    if k == "T" then return "Trainer" end
    if k == "A" then return "Learned with skill" end
    if k == "V" and r.flags % 4 >= 2 then return "Tier vendor" .. (r.srcB ~= "" and (" (" .. r.srcB .. ")") or "") end
    return Data.SourceBadge(r)
end

-- Where to get a reagent: RecipeDB hint, else the profession that makes it.
function Data.ReagentHint(id)
    local h = DB.hints[id]
    if h then return str(h) end
    Data.Load()
    local skill = createdBy[id]
    if skill then
        if skill == 186 then return Data.SkillName(186) .. " · smelting" end
        return Data.SkillName(skill)
    end
    return ""
end

function Data.IsUpgradeKit(r)
    return r and r.flags % 2 == 1
end
