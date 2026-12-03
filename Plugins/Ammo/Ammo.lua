-- Plugins/Ammo/Ammo.lua: ammunition (#66), a block of its own as in Titan,
-- for hunters, warriors and rogues only.
--
-- The ranged slot decides the kind: a bow or crossbow shoots arrows, a gun
-- bullets, a thrown weapon is its own ammunition; a wand or nothing: no block.
-- The figure is coloured yellow under the class's "low" threshold and red
-- under "critical" (settable per class, GlassPanelAmmoDB).
--
-- A thrown weapon on Forever doesn't stack: it has durability and wears down
-- as you throw it (seen in game, a rogue, 2026-11-21). When the ranged slot's
-- GetInventoryItemDurability reads, the figure is that durability, "cur/max",
-- yellow under 30% of the maximum and red under 10% (the class thresholds are
-- counts, so they don't apply). Without durability, the equipped stack as
-- before.
--
-- Forever (70338): UnitUsesAmmo(unit) is new in this build, and Blizzard's
-- paper doll shows CharacterAmmoSlot only when it's true
-- (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua:1499); it counts the slot
-- with GetInventoryItemCount("player", slot) (:2149). INVSLOT_AMMO = 0,
-- INVSLOT_RANGED = 18 (Blizzard_FrameXMLBase/Constants.lua). Item classes from
-- ItemConstantsDocumentation (Weapon 2: Bows 2, Guns 3, Thrown 16, Crossbow
-- 18; Projectile 6). The projectile subclasses have no enum: Arrow 2 and
-- Bullet 3 are the item data's values (Vanilla), unmeasured here.
--
-- MEASURED on 70338 (a hunter, 2026-10-12): GetInventoryItemCount on the
-- ammo slot totals that ammo across the bags (Vanilla): 1,100 for six quiver
-- stacks, the figure Blizzard's bag window shows on its ammo slot.
-- MEASURED on 1.60.1 (a rogue, 2026-11-22, #177; by hand, /run, out of
-- combat): with a thrown weapon equipped, GetInventoryItemCount("player", 18)
-- is 1 and GetInventoryItemDurability(18) is 178, 200 (plain numbers). Each
-- throw costs 1 point (two throws: 176/200), and the block showed 176/200 in
-- white. docs/FOREVER-PROBE.md has the readings.
-- UNMEASURED on the client: what UnitUsesAmmo says for warriors and rogues;
-- whether the ranged slot's count includes the same weapon in the bags (then
-- "Equipped" and "In your bags" in the tooltip count those stacks twice; no
-- spare was at hand); durability in combat. Tools\AmmoProbe measures them
-- (/fp steps ammo thrown). When a slot's
-- count can't be read, the same item is counted in the bags instead (the
-- thrown figure then carries a grey "?").
--
-- C_Item.GetItemInfoInstant may return nothing for an item the client hasn't
-- seen yet: that item is pending, not definite. Its data is requested (only
-- while the client says it isn't cached, once per id, on our own frame that
-- listens only while one of ours is pending: Reagents' and GearScore's way)
-- and the block rescans when it arrives. Meanwhile: an unresolved ranged
-- weapon shows no block; an unresolved bag item leaves the count unsure
-- (grey "?"); equipped ammo of unknown kind is counted (the slot) with a
-- grey "?", never called the wrong kind.
--
-- No ammo equipped, or the wrong kind for the weapon: the matching
-- projectiles in the bags are counted, with a red "!" (you can't shoot until
-- you equip them). Every number through API.Plain: unknown is a grey "?".
--
-- The alert (#130, the plugin option, off by default): once when the count
-- turns yellow and once when it turns red, after combat, through
-- API.LevelAlert; a restock arms it again. Only a sure count is heard (an
-- unsure one may be short); a new kind (another weapon) or new thresholds
-- start a new baseline.

GlassPanel = GlassPanel or {}
local API, Glass = GlassPanel.API, GlassPanel.Glass
local P = API.Plain

local AMMO_SLOT = rawget(_G, "INVSLOT_AMMO") or 0
local RANGED_SLOT = rawget(_G, "INVSLOT_RANGED") or 18

local IC = Enum and Enum.ItemClass or {}
local WS = Enum and Enum.ItemWeaponSubclass or {}
local WEAPON, PROJECTILE = IC.Weapon or 2, IC.Projectile or 6
local ARROW, BULLET = 2, 3   -- projectile subclasses (no enum on the client)

-- The weapon subclasses that take ammo, and which.
local KIND_OF_WEAPON = {
    [WS.Bows or 2] = "arrow",
    [WS.Crossbow or 18] = "arrow",
    [WS.Guns or 3] = "bullet",
    [WS.Thrown or 16] = "thrown",
}
local KIND_OF_PROJECTILE = { [ARROW] = "arrow", [BULLET] = "bullet" }
local KIND_NAME = { arrow = "Arrows", bullet = "Bullets", thrown = "Thrown" }
local KIND_NOUN = { arrow = "arrows", bullet = "bullets", thrown = "throwing weapons" }

-- Who carries ammo, and when the figure turns yellow (low) and red (critical).
local DEFAULTS = {
    HUNTER = { low = 600, critical = 200 },
    WARRIOR = { low = 100, critical = 40 },
    ROGUE = { low = 100, critical = 40 },
}
local CLASS_NAME = { HUNTER = "Hunter", WARRIOR = "Warrior", ROGUE = "Rogue" }

local function db()
    local d = rawget(_G, "GlassPanelAmmoDB")
    if type(d) ~= "table" then
        d = {}
        GlassPanelAmmoDB = d
    end
    if type(d.thresholds) ~= "table" then d.thresholds = {} end
    return d
end

local function playerClass()
    local ok, _, class = pcall(UnitClass, "player")
    class = ok and P(class) or nil
    return type(class) == "string" and class or nil
end

-- This class's thresholds: the saved ones when they hold up, else the defaults.
local function thresholds(class)
    local def = DEFAULTS[class]
    if not def then return nil end
    local t = db().thresholds[class]
    if type(t) == "table" and type(t.low) == "number" and type(t.critical) == "number"
        and t.critical >= 0 and t.critical < t.low then
        return t.low, t.critical
    end
    return def.low, def.critical
end

-- Two typed values -> low, critical; or nil and why. Whole numbers, 0 or
-- more, critical below low.
local function validate(lowText, critText)
    local low, crit = tonumber(lowText), tonumber(critText)
    if not low or not crit or low ~= math.floor(low) or crit ~= math.floor(crit) then
        return nil, nil, "Enter whole numbers."
    end
    if low < 0 or crit < 0 then return nil, nil, "Numbers can't be negative." end
    if crit >= low then return nil, nil, "Critical must be below low." end
    return low, crit
end

-- The cache, rebuilt at most once per repaint after an event (a bag walk).
-- kind: "arrow" | "bullet" | "thrown" | nil (no block). count: nil = unknown.
local state = { kind = nil }
local stale = true

local alert = API.LevelAlert("ammo", function()
    local d = rawget(_G, "GlassPanelAmmoDB")
    return type(d) == "table" and d.alert == true
end)

local function setThresholds(class, low, crit)
    if low == nil then db().thresholds[class] = nil
    else db().thresholds[class] = { low = low, critical = crit } end
    -- New thresholds aren't the count running low: a new baseline, taken from
    -- a fresh scan on this repaint (not the next count change, which would
    -- then be swallowed as the baseline).
    alert.Reset()
    stale = true
    GlassPanel.Refresh("ammo")
end

-- Fine (0), low (1: yellow) or critical (2: red), strictly below each.
local function levelOf(count, class)
    local low, crit = thresholds(class)
    if count < crit then return 2 end
    if count < low then return 1 end
    return 0
end

-- A thrown weapon's durability: yellow under 30% of its maximum, red under 10%.
local THROWN_LOW, THROWN_CRITICAL = 0.30, 0.10
local function levelFor(s)
    if s.durability then
        local f = s.durability / s.maxDurability
        if f < THROWN_CRITICAL then return 2 end
        if f < THROWN_LOW then return 1 end
        return 0
    end
    return levelOf(s.count, s.class)
end

--------------------------------------------------------------------------------
-- Item data loads late: an unresolved id is requested while the client says
-- it isn't cached, once (an answered id is never requested again: no request
-- loop), on our own frame, which listens only while one of ours is pending
-- (the load events fire for every item). An arrival rescans.
--------------------------------------------------------------------------------

-- The shared loader (API.ItemLoader, #74). An answer rescans.
local loader = API.ItemLoader("Ammo", function()
    stale = true
    GlassPanel.Refresh("ammo")
end)
local request = loader.Request

--------------------------------------------------------------------------------
-- Reading the client
--------------------------------------------------------------------------------

-- id -> classID, subClassID, icon; classID nil while the client has nothing
-- for the item (requested) or it can't be read. An item's class never
-- changes: a full answer is kept for the session, so a bag walk doesn't look
-- every item up again. Nothing unresolved is kept.
local classOf = {}
local function itemClass(id)
    local k = classOf[id]
    if k then return k.class, k.sub, k.icon end
    local ok, _, _, _, _, icon, classID, subClassID = pcall(C_Item.GetItemInfoInstant, id)
    if ok then
        classID, subClassID, icon = P(classID), P(subClassID), P(icon)
    else
        classID, subClassID, icon = nil, nil, nil
    end
    if classID == nil or subClassID == nil then
        request(id)
    else
        classOf[id] = { class = classID, sub = subClassID, icon = icon }
    end
    return classID, subClassID, icon
end

local function itemName(id)
    local ok, name = pcall(C_Item.GetItemNameByID, id)
    name = ok and P(name) or nil
    return type(name) == "string" and name ~= "" and name or nil
end

local function equippedID(slot)
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    id = ok and P(id) or nil
    return type(id) == "number" and id or nil
end

local function slotCount(slot)
    local ok, n = pcall(GetInventoryItemCount, "player", slot)
    n = ok and P(n) or nil
    return type(n) == "number" and n or nil
end

-- What the bags hold: match(id) -> true to count it, nil while it can't tell
-- (an unresolved item). Returns the count and whether some slot couldn't be
-- read or told apart (the count may then be short).
local BI = Enum and Enum.BagIndex or {}
local function bagCount(match)
    local total, unsure = 0, false
    for bag = BI.Backpack or 0, BI.Bag_4 or 4 do
        local slots = P(C_Container.GetContainerNumSlots(bag))
        if slots == nil then
            unsure = true
        else
            for slot = 1, slots do
                local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if not ok or API.IsSecret(info) then
                    unsure = true
                elseif type(info) == "table" then
                    local id, n = P(info.itemID), P(info.stackCount)
                    if type(id) ~= "number" or type(n) ~= "number" then
                        unsure = true
                    else
                        local m = match(id)
                        if m == nil then
                            unsure = true
                        elseif m then
                            total = total + n
                        end
                    end
                end
            end
        end
    end
    return total, unsure
end

-- The client's own gate for the ammo slot (70338+). Only a plain false
-- counts: absent, throwing or unreadable leaves the weapon to decide.
local function clientSaysNoAmmo()
    local f = rawget(_G, "UnitUsesAmmo")
    if type(f) ~= "function" then return false end
    local ok, uses = pcall(f, "player")
    return ok and P(uses) == false
end

-- id -> "arrow" | "bullet" | false (not a projectile); nil while unresolved.
local function projectileKind(id)
    local c, sub = itemClass(id)
    if c == nil or (c == PROJECTILE and sub == nil) then return nil end
    return c == PROJECTILE and KIND_OF_PROJECTILE[sub] or false
end

local function build()
    local s = { class = playerClass() }
    if not (s.class and DEFAULTS[s.class]) then return s end
    s.weapon = equippedID(RANGED_SLOT)
    if not s.weapon then return s end
    -- An unresolved weapon (requested) is pending: no block until it loads.
    local classID, subClassID = itemClass(s.weapon)
    if classID ~= WEAPON then return s end
    local kind = KIND_OF_WEAPON[subClassID]
    if not kind then return s end
    if kind ~= "thrown" and clientSaysNoAmmo() then return s end
    s.kind = kind

    if kind == "thrown" then
        s.spare, s.spareUnsure = bagCount(function(id) return id == s.weapon end)
        -- Forever: durability, when the slot has it (current, maximum; nil without).
        local okD, rawCur, rawMax = pcall(GetInventoryItemDurability, RANGED_SLOT)
        local cur, max = nil, nil
        if okD then cur, max = P(rawCur), P(rawMax) end
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            s.count, s.durability, s.maxDurability = cur, cur, max
            return s
        end
        s.count = slotCount(RANGED_SLOT)
        if s.count == nil then
            -- The stack can't be read: what the bags hold, marked unsure.
            s.count, s.fromBags, s.unsure = s.spare, true, true
        end
        return s
    end

    s.ammo = equippedID(AMMO_SLOT)
    if s.ammo then
        local ak = projectileKind(s.ammo)
        s.ammoKind = ak or nil
        -- The right kind, or a kind not known yet (the slot is the client's
        -- own: counted, marked unsure): the slot.
        if ak == kind or ak == nil then
            if ak == nil then s.ammoUnknown, s.unsure = true, true end
            s.count = slotCount(AMMO_SLOT)
            if s.count == nil then
                local n, unsure = bagCount(function(id) return id == s.ammo end)
                if not unsure then s.count = n end
            end
            return s
        end
        s.wrong = true
    end
    -- Nothing usable equipped: what the bags hold of the right kind.
    s.missing = true
    s.count, s.unsure = bagCount(function(id)
        local k = projectileKind(id)
        if k == nil then return nil end
        return k == kind
    end)
    return s
end

-- After a fresh scan: the alert hears a sure count only. A thrown weapon whose
-- durability has been read this baseline is heard by its durability only: a
-- read that falls back to the stack count (1) is for the bar, never a
-- "critical" crossing (#178 review). The first durability reading after
-- counts starts a new baseline (a count and a durability aren't one scale).
local alertKind, alertDurable
local function report(s)
    if s.kind ~= alertKind then
        alertKind, alertDurable = s.kind, false
        alert.Reset()
    end
    if not s.kind or s.count == nil or s.unsure then return end
    if s.durability and not alertDurable then
        alertDurable = true
        alert.Reset()
    elseif not s.durability and alertDurable then
        return
    end
    local l = levelFor(s)
    if s.durability then
        alert.Set(l, "Thrown weapon " .. (l == 2 and "nearly broken" or "wearing down") .. ": "
            .. s.durability .. "/" .. s.maxDurability .. " durability.")
        return
    end
    alert.Set(l, "Ammo " .. (l == 2 and "critical" or "low") .. ": "
        .. BreakUpLargeNumbers(s.count) .. " " .. KIND_NOUN[s.kind] .. " left.")
end

-- A scan that throws keeps the last good state and stays stale (tried again
-- on the next repaint), as Durability's does.
local function current()
    if stale then
        local ok, s = pcall(build)
        if ok then
            state, stale = s, false
            report(s)
        else
            API.Fail("ammo:scan", s)
        end
    end
    return state
end

local COLOUR = { [0] = "ffffff", [1] = "ffd200", [2] = "ff4040" }
local function colour(s) return COLOUR[levelFor(s)] end

local UNSURE = "|cff888888?|r"
local WARN = "|cffff4040!|r"

--------------------------------------------------------------------------------
-- The thresholds window: low and critical for the player's class.
--------------------------------------------------------------------------------

local win

local function numberBox(label, y)
    local text = Glass.Font(win, 12, "LEFT")
    text:SetPoint("TOPLEFT", win.hint, "BOTTOMLEFT", 0, y)
    text:SetText(label)
    local box = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    box:SetSize(80, 20)
    box:SetPoint("LEFT", text, "LEFT", 150, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(5)
    box:SetScript("OnEscapePressed", function() win:Hide() end)
    return box
end

local function fillWindow()
    local low, crit = thresholds(win.class)
    win.low:SetText(tostring(low))
    win.critical:SetText(tostring(crit))
    win.status:SetText("")
end

local function save()
    local low, crit, err = validate(win.low:GetText(), win.critical:GetText())
    if not low then
        win.status:SetText("|cffff4040" .. err .. "|r")
        return false
    end
    setThresholds(win.class, low, crit)
    win.status:SetText("Saved.")
    return true
end

local function openWindow()
    local class = playerClass()
    if not DEFAULTS[class] then
        API.Print("Ammo thresholds are for hunters, warriors and rogues.")
        return
    end
    if not win then
        win = API.Window("GlassPanelAmmoWindow", 340, 190)
        win.low = numberBox("Low (yellow) below", -12)
        win.critical = numberBox("Critical (red) below", -40)
        win.low:SetScript("OnEnterPressed", function() save() end)
        win.critical:SetScript("OnEnterPressed", function() save() end)
        win.status = Glass.Font(win, 11, "LEFT")
        win.status:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 40)
        win.save = API.Button(win, "Save", 80, function() save() end)
        win.save:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -108, 10)
        win.reset = API.Button(win, "Defaults", 90, function()
            setThresholds(win.class, nil)
            fillWindow()
        end)
        win.reset:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 10)
        win.close = API.Button(win, "Close", 90, function() win:Hide() end)
        win.close:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 10)
    end
    win.class = class
    win.title:SetText("Ammo warnings: " .. CLASS_NAME[class])
    local def = DEFAULTS[class]
    win.hint:SetText("The count turns yellow below low and red below critical. Defaults: "
        .. def.low .. " and " .. def.critical .. ".")
    fillWindow()
    win:Show()
end

--------------------------------------------------------------------------------
-- The block
--------------------------------------------------------------------------------

local block = GlassPanel.RegisterBlock({
    id = "ammo",
    label = "Ammo",
    icon = "Interface\\Icons\\INV_Ammo_Arrow_02",   -- "Ammo: " like Bags' caption; which ammo: the tooltip
    side = "right",
    order = 118,
    events = { "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED",
               "UPDATE_INVENTORY_DURABILITY" },   -- a throw wears a thrown weapon down
    unitEvents = { UNIT_INVENTORY_CHANGED = "player" },
    onEvent = function() stale = true end,
    -- nil hides the block: not a class that shoots, or no weapon that takes ammo.
    text = function()
        local s = current()
        if not s.kind then return nil end
        local t
        if s.count == nil then t = UNSURE
        elseif s.durability then
            t = "|cff" .. colour(s) .. s.durability .. "|r|cff888888/" .. s.maxDurability .. "|r"
        else t = "|cff" .. colour(s) .. BreakUpLargeNumbers(s.count) .. "|r" end
        if s.count ~= nil and s.unsure then t = t .. UNSURE end
        if s.missing then t = t .. WARN end
        return t
    end,
    tooltip = function(_, tt)
        local s = current()
        tt:AddLine("Ammo")
        if not s.kind then
            tt:AddLine("No ranged weapon that takes ammo.", 0.7, 0.7, 0.7)
            return
        end
        tt:AddDoubleLine("Weapon", itemName(s.weapon) or "?", 1, 0.82, 0, 1, 1, 1)
        if s.kind == "thrown" and s.durability then
            local pct = math.floor(100 * s.durability / s.maxDurability + 0.5)
            tt:AddDoubleLine("Durability", s.durability .. " / " .. s.maxDurability .. " (" .. pct .. "%)",
                1, 0.82, 0, 1, 1, 1)
            if s.spare and s.spare > 0 then
                tt:AddDoubleLine("Spares in your bags", BreakUpLargeNumbers(s.spare), 1, 0.82, 0, 1, 1, 1)
            end
            if s.spareUnsure then
                tt:AddLine("Some bag slots can't be read right now and aren't counted.", 0.7, 0.7, 0.7, true)
            end
            tt:AddLine(" ")
            tt:AddLine("Yellow below " .. (100 * THROWN_LOW) .. "%, red below " .. (100 * THROWN_CRITICAL)
                .. "% durability. Each throw wears it down.", 0.7, 0.7, 0.7, true)
            return
        elseif s.kind == "thrown" then
            if s.fromBags then
                tt:AddLine("The equipped stack can't be read right now: the count is what your bags hold.",
                    0.7, 0.7, 0.7, true)
            else
                tt:AddDoubleLine("Equipped", s.count and BreakUpLargeNumbers(s.count) or "?", 1, 0.82, 0, 1, 1, 1)
            end
            if s.spare and s.spare > 0 then
                tt:AddDoubleLine("In your bags", BreakUpLargeNumbers(s.spare), 1, 0.82, 0, 1, 1, 1)
            end
            if s.spareUnsure then
                tt:AddLine("Some bag slots can't be read right now and aren't counted.", 0.7, 0.7, 0.7, true)
            end
        else
            if s.ammo then
                tt:AddDoubleLine("Equipped", itemName(s.ammo) or "?", 1, 0.82, 0, 1, 1, 1)
            end
            tt:AddDoubleLine(KIND_NAME[s.kind], s.count and BreakUpLargeNumbers(s.count) or "?", 1, 0.82, 0, 1, 1, 1)
            if s.wrong then
                tt:AddLine("The equipped ammo doesn't fit this weapon: equip " .. KIND_NAME[s.kind]:lower()
                    .. ". The count is what your bags hold.", 1, 0.25, 0.25, true)
            elseif s.missing then
                tt:AddLine("No ammo equipped. The count is what your bags hold.", 1, 0.25, 0.25, true)
            end
            if s.ammoUnknown then
                tt:AddLine("The equipped ammo's kind isn't known yet.", 0.7, 0.7, 0.7, true)
            elseif s.unsure then
                tt:AddLine("Some bag slots can't be read right now and aren't counted.", 0.7, 0.7, 0.7, true)
            end
        end
        local low, crit = thresholds(s.class)
        tt:AddLine(" ")
        tt:AddLine("Yellow below " .. low .. ", red below " .. crit .. ".", 0.7, 0.7, 0.7)
        tt:AddLine("Left-click: set the warnings", 0.3, 1, 0.3)
    end,
    onClick = function(_, button) if button == "LeftButton" then openWindow() end end,
    options = {
        { label = "Set ammo warnings...", run = openWindow,
          note = "When the count turns yellow and red, for your class." },
        { label = "Alert when it runs low",
          note = "Once, with a sound, when the count turns yellow and when it turns red; after combat.",
          get = function() return db().alert == true end,
          set = function(on) db().alert = on and true or nil end },
    },
})

if block then
    block._test = { validate = validate, thresholds = thresholds, window = function() return win end,
                    state = current, save = save,
                    pending = function() return loader.pending end, answered = function() return loader.answered end }
end
