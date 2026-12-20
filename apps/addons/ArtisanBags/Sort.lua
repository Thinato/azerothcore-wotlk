-- ArtisanBags: bag sorting. 3.3.5 has no SortBags(), so items are moved one at a time with
-- PickupContainerItem. Each step rescans the bags, recomputes the target layout and does one move; the
-- next step waits until nothing is locked and the cursor is empty.
-- Plan, NextMove and Fits are pure (positions in, decision out) so the offline harness can test them.

local ns = ArtisanBags
local Sort = {}
ns.Sort = Sort

local band = bit and bit.band

-- Group order: materials first (this is a crafting server), then recipes, consumables, gear, the rest.
-- Grey items always go last.
local CLASS_ORDER = {
    trade = 1, reagent = 2, gem = 3, recipe = 4, consumable = 5, weapon = 6, armor = 7, glyph = 8,
    container = 9, quiver = 10, projectile = 11, quest = 12, misc = 13,
}

local function Rank(it)
    if it.quality == 0 then
        return 99
    end
    return CLASS_ORDER[it.classKey or ""] or 50
end

-- Total order: class, subclass, quality desc, item level desc, name, stack count desc, item string.
-- It must be total so the target stays the same between steps.
function Sort.Less(a, b)
    local ra, rb = Rank(a), Rank(b)
    if ra ~= rb then
        return ra < rb
    end
    if a.subclass ~= b.subclass then
        return a.subclass < b.subclass
    end
    local qa, qb = a.quality or -1, b.quality or -1
    if qa ~= qb then
        return qa > qb
    end
    if a.ilvl ~= b.ilvl then
        return a.ilvl > b.ilvl
    end
    if a.name ~= b.name then
        return a.name < b.name
    end
    if a.count ~= b.count then
        return a.count > b.count
    end
    return a.str < b.str
end

-- Can item go into a bag of this family? Family 0 is a normal bag (or the backpack / bank slots).
function Sort.Fits(item, bagFamily)
    if not bagFamily or bagFamily == 0 then
        return true
    end
    if item.isBag or not band then
        return false
    end
    return band(item.family or 0, bagFamily) ~= 0
end

-- Target layout: target[i] = item key expected in positions[i], or false for an empty slot.
-- Items that fit a special (profession) bag fill it first, in sorted order; everything else fills the
-- normal slots in sorted order. Returns nil, reason if the items cannot be placed.
function Sort.Plan(positions)
    local items = {}
    for _, p in ipairs(positions) do
        if p.item then
            items[#items + 1] = p.item
        end
    end
    table.sort(items, Sort.Less)

    local target = {}
    local special, normal = {}, {}
    for i, p in ipairs(positions) do
        target[i] = false
        if p.family and p.family ~= 0 then
            special[#special + 1] = i
        else
            normal[#normal + 1] = i
        end
    end

    local taken = {}
    local rest = {}
    for _, it in ipairs(items) do
        local placed = false
        for _, i in ipairs(special) do
            if not taken[i] and Sort.Fits(it, positions[i].family) then
                taken[i] = true
                target[i] = it.key
                placed = true
                break
            end
        end
        if not placed then
            rest[#rest + 1] = it
        end
    end

    if #rest > #normal then
        return nil, "not enough room in normal bags"
    end
    for n, it in ipairs(rest) do
        target[normal[n]] = it.key
    end
    return target
end

-- The next single move, as { from = index, to = index, merge = bool }, or nil when the bags are sorted.
-- Returns nil, reason when it cannot continue.
function Sort.NextMove(positions)
    -- 1. Merge partial stacks of the same item: the later stack goes onto the first one.
    local partial = {}
    for i, p in ipairs(positions) do
        local it = p.item
        if it and it.maxStack > 1 and it.count < it.maxStack then
            local first = partial[it.str]
            if first then
                return { from = i, to = first, merge = true }
            end
            partial[it.str] = i
        end
    end

    -- 2. Walk the slots in order; fix the first slot that does not hold its target item.
    local target, err = Sort.Plan(positions)
    if not target then
        return nil, err
    end
    local function key(i)
        local it = positions[i].item
        return it and it.key or false
    end
    local stuck = false
    for p = 1, #positions do
        local want = target[p]
        if want and key(p) ~= want then
            local here = positions[p].item
            -- Swap in a matching item from a slot that is not already right, if the item now in p may go
            -- where that one comes from. Every slot before p is right, except slots meant to end up empty
            -- (a special bag with spare room), which may still hold an item.
            for q = 1, #positions do
                if q ~= p and key(q) == want and key(q) ~= target[q] then
                    if not here or Sort.Fits(here, positions[q].family) then
                        return { from = q, to = p }
                    end
                end
            end
            -- Otherwise park the item in p in an empty slot it fits in (a later one, or an earlier slot
            -- meant to stay empty), then retry.
            if here then
                for e = 1, #positions do
                    if e ~= p and not positions[e].item and (e > p or not target[e])
                        and Sort.Fits(here, positions[e].family) then
                        return { from = p, to = e }
                    end
                end
            end
            -- Stuck here (e.g. full bags and a profession bag): fix a later slot first, which frees a
            -- way for this one.
            stuck = true
        end
    end
    if stuck then
        return nil, "no legal move"
    end
    return nil
end

-- Runtime driver ------------------------------------------------------------------------------------

local STEP_DELAY = 0.05
local LOCK_TIMEOUT = 5

local runner = CreateFrame("Frame")
runner:Hide()

function Sort.IsRunning()
    return Sort.active ~= nil
end

-- onDone(reason) is called when sorting ends; reason is nil on success.
function Sort.Start(bags, onDone)
    if Sort.active then
        return false
    end
    if InCombatLockdown() then
        ns.Print("Can't sort in combat.")
        return false
    end
    if CursorHasItem() then
        ns.Print("Put down the item on your cursor first.")
        return false
    end
    local positions = ns.ScanPositions(bags)
    Sort.active = {
        bags = bags,
        onDone = onDone,
        elapsed = STEP_DELAY,
        waited = 0,
        steps = 0,
        maxSteps = #positions * 3 + 50,
        repeats = 0,
    }
    runner:Show()
    return true
end

function Sort.Stop(reason)
    local a = Sort.active
    Sort.active = nil
    runner:Hide()
    if reason then
        ns.Print("Sorting stopped: " .. reason)
    end
    if a and a.onDone then
        a.onDone(reason)
    end
end

runner:SetScript("OnUpdate", function(self, elapsed)
    local a = Sort.active
    if not a then
        self:Hide()
        return
    end
    if InCombatLockdown() then
        Sort.Stop("entered combat.")
        return
    end
    a.elapsed = a.elapsed + elapsed
    if a.elapsed < STEP_DELAY then
        return
    end
    local dt = a.elapsed
    a.elapsed = 0
    -- Our own moves never leave anything on the cursor, so an item there was picked up by the player.
    if CursorHasItem() then
        Sort.Stop("an item was picked up.")
        return
    end
    local positions, locked = ns.ScanPositions(a.bags)
    if locked then
        a.waited = a.waited + dt
        if a.waited > LOCK_TIMEOUT then
            Sort.Stop("items stayed locked too long.")
        end
        return
    end
    a.waited = 0

    local move, err = Sort.NextMove(positions)
    if not move then
        Sort.Stop(err)
        return
    end
    a.steps = a.steps + 1
    if a.steps > a.maxSteps then
        Sort.Stop("too many moves.")
        return
    end
    local sig = move.from .. ">" .. move.to
    if sig == a.lastSig then
        a.repeats = a.repeats + 1
        if a.repeats >= 3 then
            Sort.Stop("a move keeps failing.")
            return
        end
    else
        a.repeats = 0
    end
    a.lastSig = sig

    local from, to = positions[move.from], positions[move.to]
    PickupContainerItem(from.bag, from.slot)
    PickupContainerItem(to.bag, to.slot)
    if CursorHasItem() then
        ClearCursor() -- the drop was refused; put the item back
    end
end)
