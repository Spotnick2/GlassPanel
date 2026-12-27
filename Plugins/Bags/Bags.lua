-- Plugins/Bags/Bags.lua: bag space (#13), like the TBC Titan bar's
-- "Bags: 45/74" (used / total). Left-click toggles all bags,
-- through a secure button (#201).
--
-- Only normal bags count towards the number on the bar: special bags
-- (quivers, ammo pouches, soul bags, herb bags...) hold one kind of item, so
-- their free slots aren't space you can use. C_Container.GetContainerNumFreeSlots'
-- second return is the bag family, 0 for a normal bag. They're listed apart in
-- the tooltip. The reagent bag slot counts as special when it exists, as in
-- TitanBag. Bag ids come from Enum.BagIndex: they already moved once on
-- Forever (porting guide, "Bag IDs all moved").
--
-- Honest over plausible: a bag whose free count or family can't be read is
-- left out AND flagged, so the figure shows a grey "?" (the real count
-- differs) instead of a smaller total passed off as the whole.

GlassPanel = GlassPanel or {}
local API = GlassPanel.API
local P = API.Plain

local BI = Enum and Enum.BagIndex or {}
local FIRST = BI.Backpack or 0
local LAST_NORMAL = BI.Bag_4 or 4
local REAGENT = BI.ReagentBag   -- nil when the client has no reagent slot

-- The cache: bags = { { bag, name, slots, used, special } }; used/total over
-- readable normal bags (nil: none readable); unreadable = bags left out.
local state = { bags = {}, used = nil, total = nil, unreadable = 0 }

local function scanBag(bag, out)
    local rawSlots = C_Container.GetContainerNumSlots(bag)
    -- Secrecy first (comparing a secret, even with nil, throws): a secret
    -- slot count is a bag we can't read, not an empty slot.
    if API.IsSecret(rawSlots) then
        out.unreadable = out.unreadable + 1
        return
    end
    local slots = rawSlots
    if not (slots and slots > 0) then return end   -- no bag in that slot
    local rawFree, rawFamily = C_Container.GetContainerNumFreeSlots(bag)
    local free, family = P(rawFree), P(rawFamily)
    -- A family that came back but can't be read: normal or special is
    -- unknown, so the bag can't be counted either way. (API.IsSecret, not
    -- `rawFamily ~= nil`: the family is an optional return.)
    if free == nil or API.IsSecret(rawFamily) then
        out.unreadable = out.unreadable + 1
        return
    end
    local special = (family ~= nil and family ~= 0) or bag == REAGENT
    local name = P(C_Container.GetBagName(bag))
    out.bags[#out.bags + 1] = { bag = bag, name = type(name) == "string" and name or ("Bag " .. bag),
                                slots = slots, used = slots - free, special = special }
    if not special then
        out.used, out.total = out.used + slots - free, out.total + slots
    end
end

local function scan()
    local out = { bags = {}, used = 0, total = 0, unreadable = 0 }
    for bag = FIRST, LAST_NORMAL do scanBag(bag, out) end
    if REAGENT then scanBag(REAGENT, out) end
    state.bags, state.unreadable = out.bags, out.unreadable
    if out.total > 0 then state.used, state.total = out.used, out.total else state.used, state.total = nil, nil end
end

-- White while there's room, yellow from 75% full, red from 90%.
local function colour(used, total)
    local f = used / total
    if f >= 0.9 then return "ff4040" end
    if f >= 0.75 then return "ffd200" end
    return "ffffff"
end

local UNSURE = "|cff888888?|r"

--------------------------------------------------------------------------------
-- The click (#201)
--------------------------------------------------------------------------------

-- ToggleAllBags called from addon code taints Blizzard's bag windows until
-- /reload, and using an item from them is then blocked in our name
-- (ADDON_ACTION_FORBIDDEN on UseContainerItem). So Blizzard's own bag buttons
-- open them, clicked by a secure button laid over the block while the mouse is
-- on it. The cover sits on UIParent at the block's coordinates: parented or
-- anchored to the bar, it would make the bar protected and freeze its layout
-- in combat (Professions' palette has the same rule).
--
-- A protected frame can't be placed, moved or hidden in combat, so the cover is
-- laid down just before the lockdown and stays there for the whole fight. If
-- the bar shifts meanwhile it's a little off until the fight ends. Where there's
-- no cover (a /reload in combat), the block's own click only says so. It never
-- calls ToggleAllBags instead: blocked potions in a fight are the worst time
-- for the taint.
local cover
local fighting   -- set at PLAYER_REGEN_DISABLED, just before the lockdown

-- Blizzard's backpack button toggles everything with the combined bag. With
-- separate bags each button toggles its own, and the backpack's closes them all
-- when it's open: clicked last, one macro opens every bag or closes every bag.
-- With any modifier held only the backpack is clicked ([nomod] on the others):
-- the open-all-bags modifier makes each button toggle all the bags.
local BACKPACK = "MainMenuBarBackpackButton"
local OTHERS = { "CharacterReagentBag0Slot", "CharacterBag3Slot", "CharacterBag2Slot",
                 "CharacterBag1Slot", "CharacterBag0Slot" }
local function macro()
    if not rawget(_G, BACKPACK) then return nil end
    local lines = {}
    if not C_CVar.GetCVarBool("combinedBags") then
        for _, name in ipairs(OTHERS) do
            if rawget(_G, name) then lines[#lines + 1] = "/click [nomod] " .. name end
        end
    end
    lines[#lines + 1] = "/click " .. BACKPACK
    return table.concat(lines, "\n")
end

-- The block's rect in UIParent's units, or nil when it can't be read.
local function place(widget)
    local l, b, w, h = widget:GetRect()
    l, b, w, h = P(l), P(b), P(w), P(h)
    local ws, us = P(widget:GetEffectiveScale()), P(UIParent:GetEffectiveScale())
    if not (l and b and w and h and ws and us and us > 0) then return nil end
    local s = ws / us
    return l * s, b * s, w * s, h * s
end

local function moveCover(l, b, w, h)
    cover.l, cover.b, cover.w, cover.h = l, b, w, h
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
    cover:SetSize(w, h)
end

-- The cover hands the block what it takes from it: the hover and the drag.
local function forward(script)
    local widget = cover.widget
    local fn = widget and widget:GetScript(script)
    if fn then fn(widget) end
end

local function hideCover()
    if not (cover and cover:IsShown()) or fighting or InCombatLockdown() then return end
    -- A hidden frame may never get its OnDragStop: end the bar's drag here.
    if cover.dragging then
        cover.dragging = nil
        forward("OnDragStop")
    end
    cover:Hide()
end

local function buildCover()
    local c = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    c:Hide()
    c:RegisterForClicks("LeftButtonUp")
    c:SetAttribute("useOnKeyDown", false)   -- act on the release, whatever "cast on key down" says
    -- Two clicks must not reach Blizzard's buttons: the release that ends a
    -- drag, and one with an item on the cursor (they'd put it in the bag).
    -- In combat the click can't be turned off: the item goes back to its slot
    -- first instead (ClearCursor), and the bags open.
    c:SetScript("PreClick", function()
        local held = P(CursorHasItem())
        if InCombatLockdown() then
            if held then ClearCursor() end
            return
        end
        c:SetAttribute("*type1", not (c.dragged or held) and "macro" or nil)
        if held and not c.dragged then
            API.Print("Bags: put down the item you're holding first.")
        end
    end)
    c:RegisterForDrag("LeftButton")
    local hl = c:CreateTexture(nil, "HIGHLIGHT")   -- the bar's hover: the block no longer gets the mouse
    hl:SetAllPoints(c)
    hl:SetColorTexture(1, 1, 1, 0.08)
    c:SetScript("OnEnter", function()
        -- In combat the block may have gone from under the cover.
        if c.widget:IsVisible() then forward("OnEnter") end
    end)
    c:SetScript("OnLeave", function()
        forward("OnLeave")
        if not c.dragging then hideCover() end
    end)
    c:SetScript("OnDragStart", function()
        if fighting or InCombatLockdown() then return end   -- the cover couldn't follow the block
        c.dragging, c.dragged = true, true   -- dragged: until the next hover
        forward("OnDragStart")
    end)
    c:SetScript("OnDragStop", function()
        if not c.dragging then return end
        c.dragging = nil
        forward("OnDragStop")
        hideCover()
    end)
    -- Follow the block while hovered: a repaint can move or hide it.
    c:SetScript("OnUpdate", function()
        if c.dragging or InCombatLockdown() then return end
        local l, b, w, h = place(c.widget)
        if not (l and c.widget:IsVisible()) then return hideCover() end
        if l ~= c.l or b ~= c.b or w ~= c.w or h ~= c.h then moveCover(l, b, w, h) end
    end)
    return c
end

local function showCover(widget)
    if fighting or InCombatLockdown() or (cover and cover:IsShown()) then return end
    local text = macro()
    local l, b, w, h = place(widget)
    if not (text and l) then return end
    cover = cover or buildCover()
    cover.widget = widget
    cover.dragged = nil
    -- Here, not only in PreClick: that can't set it in combat.
    cover:SetAttribute("*type1", "macro")
    cover:SetAttribute("*macrotext1", text)
    cover:SetFrameStrata(widget:GetFrameStrata())
    cover:SetFrameLevel(widget:GetFrameLevel() + 20)   -- over the block's labels (+10)
    moveCover(l, b, w, h)
    cover:Show()
end

local block = GlassPanel.RegisterBlock({
    id = "bags",
    label = "Bags",
    icon = "Interface\\Icons\\INV_Misc_Bag_08",
    side = "right",
    order = 120,   -- right lane, left of durability
    events = { "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
               "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
    onEvent = function(self, event)
        local widget = self.widget
        if event == "PLAYER_REGEN_DISABLED" then
            -- The lockdown starts right after this event: a fresh cover (one
            -- already up may have its click off), then hands off it.
            hideCover()
            if widget and widget:IsVisible() then showCover(widget) end
            fighting = true
        elseif event == "PLAYER_REGEN_ENABLED" then
            fighting = nil
            hideCover()
            if widget and widget:IsVisible() and P(widget:IsMouseOver()) then showCover(widget) end
        else
            scan()
        end
    end,
    onInit = function() scan() end,
    text = function()
        if not state.total then
            if state.unreadable > 0 then return "|cff888888hidden|r" end
            return nil
        end
        local t = "|cff" .. colour(state.used, state.total) .. state.used .. "/" .. state.total .. "|r"
        if state.unreadable > 0 then t = t .. UNSURE end
        return t
    end,
    tooltip = function(_, tt)
        tt:AddLine("Bags")
        local specials = 0
        for _, b in ipairs(state.bags) do
            if not b.special then
                tt:AddDoubleLine(b.name, b.used .. "/" .. b.slots, 1, 1, 1, 1, 1, 1)
            else
                specials = specials + 1
            end
        end
        if state.total then
            tt:AddDoubleLine("Free", tostring(state.total - state.used), 1, 0.82, 0, 1, 1, 1)
        end
        if state.unreadable > 0 then
            tt:AddLine(state.unreadable .. " bag(s) can't be read right now and aren't counted.", 0.7, 0.7, 0.7, true)
        end
        if specials > 0 then
            tt:AddLine(" ")
            tt:AddLine("Special bags (not counted)", 1, 0.82, 0)
            for _, b in ipairs(state.bags) do
                if b.special then tt:AddDoubleLine(b.name, b.used .. "/" .. b.slots, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8) end
            end
        end
        tt:AddLine(" ")
        tt:AddLine("Left-click: open or close your bags", 0.3, 1, 0.3)
    end,
    onEnter = function(_, widget) showCover(widget) end,
    -- Only when there's no cover to take the click.
    onClick = function(_, button)
        if button ~= "LeftButton" then return end
        API.Print("Bags: this click can't open your bags right now. Use your bag key.")
    end,
})

if block then block._test = { cover = function() return cover end } end
