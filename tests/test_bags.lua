-- The Bags plugin (#13).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local function tooltip()
    local b = block("bags").widget
    b._scripts.OnEnter(b)
    return GameTooltip._lines
end
local function has(pattern)
    for _, l in ipairs(tooltip()) do if l:find(pattern, 1, true) then return l end end
end

-- Used/total over normal bags; special bags listed apart, not counted.
WoW.bags = {
    [0] = { slots = 16, free = 4, family = 0, name = "Backpack" },
    [1] = { slots = 14, free = 0, family = 0, name = "Linen Bag" },
    [2] = { slots = 18, free = 10, family = 1, name = "Quiver" },   -- special
}
loadAddon()
eq(textOf("bags"), "|cffffd20026/30|r", "26 used of 30 normal slots, yellow at 87%")
check(has("Backpack\t12/16"), "backpack listed")
check(has("Free\t4"), "free normal slots")
check(has("Quiver\t8/18"), "quiver listed apart")
check(has("Special bags (not counted)"), "special section")

-- Updates on BAG_UPDATE_DELAYED; colours by fill.
WoW.bags[1].free = 14
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffffffff12/30|r", "white with room")
WoW.bags[0].free, WoW.bags[1].free = 0, 1
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffff404029/30|r", "red when nearly full")

-- The reagent slot (bag 5) counts as special, as in TitanBag.
WoW.bags[5] = { slots = 20, free = 20, family = 0, name = "Reagent Bag" }
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffff404029/30|r", "bag 5 not counted")
check(has("Reagent Bag	0/20"), "but listed under the special bags")
WoW.bags[5] = nil

-- The click (#201): Blizzard's own buttons, through a secure cover laid over
-- the block while it's hovered. Never ToggleAllBags from our code.
do
    local BLIZZ = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot",
                    "CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot" }
    local made = {}
    for _, n in ipairs(BLIZZ) do made[n] = rawget(_G, n); rawset(_G, n, made[n] or CreateFrame("Button", nil, UIParent)) end
    local b, cover = block("bags").widget, block("bags")._test.cover
    b._rect = { 100, 700, 80, 20 }
    WoW.cvars.combinedBags = true
    WoW.enter(b)
    local c = cover()
    check(c and c:IsShown(), "hover: the cover is up")
    check(c._protected, "a secure button")
    eq(c:GetParent(), UIParent, "on UIParent, never on the bar")
    for _, p in ipairs(c._points or {}) do eq(p[2], UIParent, "anchored to UIParent only") end
    eq(c.l .. "," .. c.b .. "," .. c.w .. "," .. c.h, "100,700,80,20", "over the block")

    local n = #WoW.secureActions
    WoW.click(c, "LeftButton", true)
    eq(#WoW.secureActions, n, "nothing on the press")
    WoW.click(c, "LeftButton", false)
    eq(WoW.secureActions[#WoW.secureActions].macrotext, "/click MainMenuBarBackpackButton", "combined bag: the backpack button")
    n = #WoW.secureActions
    WoW.click(c, "RightButton", false)
    eq(#WoW.secureActions, n, "right-click does nothing")

    -- The hover is the block's: its tooltip, and it goes with the mouse.
    WoW.leave(b); WoW.enter(c)
    eq(GameTooltip:GetOwner(), b, "the block's tooltip")
    check(GameTooltip:IsShown(), "shown")
    -- A repaint moves the block: the cover follows.
    b._rect = { 140, 700, 90, 20 }
    WoW.tick()
    eq(c.l .. "," .. c.w, "140,90", "follows the block")
    WoW.leave(c)
    check(not c:IsShown() and not GameTooltip:IsShown(), "leaving takes both away")

    -- Separate bags: the others first, the backpack last (it closes them all).
    -- [nomod]: with any modifier held, one or several, only the backpack.
    WoW.cvars.combinedBags = false
    WoW.enter(b)
    local all = "/click [nomod] CharacterReagentBag0Slot\n/click [nomod] CharacterBag3Slot\n"
        .. "/click [nomod] CharacterBag2Slot\n/click [nomod] CharacterBag1Slot\n"
        .. "/click [nomod] CharacterBag0Slot\n/click MainMenuBarBackpackButton"
    WoW.click(c, "LeftButton", false)
    eq(WoW.secureActions[#WoW.secureActions].macrotext, all, "separate bags: every button")
    n = #WoW.secureActions
    WoW.shift = true
    rawset(_G, "IsControlKeyDown", function() return true end)
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "ctrl-shift: still a click")
    eq(WoW.secureActions[#WoW.secureActions].macrotext, all, "the same macro, [nomod] picks")
    rawset(_G, "IsControlKeyDown", nil)
    WoW.shift = false

    -- An item on the cursor: Blizzard's buttons would put it in a bag.
    WoW.cursorItem = true
    local lines
    n, lines = #WoW.secureActions, #WoW.chat
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n, "holding an item: nothing is clicked")
    eq(#WoW.chat, lines + 1, "and it says why")
    WoW.cursorItem = nil
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "put down: clicks again, same hover")

    -- A drag still moves the block, and its release opens nothing.
    local starts, stops = 0, 0
    local start, stop = b._scripts.OnDragStart, b._scripts.OnDragStop
    b._scripts.OnDragStart = function() starts = starts + 1 end
    b._scripts.OnDragStop = function() stops = stops + 1 end
    n = #WoW.secureActions
    c._scripts.OnDragStart(c)
    WoW.leave(c)
    check(c:IsShown(), "kept up during the drag: it gets the drop")
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n, "the release isn't a click")
    c._scripts.OnDragStop(c)
    eq(starts .. "," .. stops, "1,1", "the bar's drag, start and stop")
    check(not c:IsShown(), "down after the drop")
    WoW.enter(b)
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "clicks again on the next hover")

    -- Combat starts mid-drag: the drag ends, and a fresh cover is laid down
    -- before the lockdown, for the whole fight.
    c._scripts.OnDragStart(c)
    WoW.fire("PLAYER_REGEN_DISABLED")
    eq(stops, 2, "the drag is ended")
    check(c:IsShown(), "the cover is laid down")
    WoW.leave(c)
    check(c:IsShown(), "and stays, already before the lockdown is on")
    WoW.combat = true
    n = #WoW.secureActions
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "the click works in combat")
    -- An item held in combat goes back to its slot before the click.
    WoW.cursorItem = true
    local heldAtClick
    local act = c._scripts.OnClick
    c._scripts.OnClick = function(...) heldAtClick = CursorHasItem(); return act(...) end
    WoW.click(c, "LeftButton", false)
    c._scripts.OnClick = act
    eq(heldAtClick, false, "held in combat: the cursor is empty when Blizzard's button is clicked")
    WoW.cursorItem = nil
    WoW.enter(c)
    eq(GameTooltip:GetOwner(), b, "so does the tooltip")
    WoW.leave(c)
    check(c:IsShown(), "leaving keeps it: it can't come back")
    c._scripts.OnDragStart(c); c._scripts.OnDragStop(c)
    eq(starts .. "," .. stops, "2,2", "no drag from it in combat")
    b._rect = { 200, 700, 90, 20 }
    WoW.tick()
    eq(c.l, 140, "the block moved: the cover can't follow")
    WoW.combat = false
    b._mouseOver = true
    WoW.fire("PLAYER_REGEN_ENABLED")
    check(c:IsShown(), "still hovered after combat: up")
    eq(c.l, 200, "back over the block")
    WoW.leave(c)
    b._mouseOver = nil
    WoW.fire("PLAYER_REGEN_DISABLED")   -- never hovered this time
    check(c:IsShown(), "laid down without a hover")
    WoW.fire("PLAYER_REGEN_ENABLED")
    check(not c:IsShown(), "gone after the fight")
    b._scripts.OnDragStart, b._scripts.OnDragStop = start, stop

    -- No cover in combat (a /reload in a fight): the block's click says so.
    WoW.combat = true
    WoW.enter(b)
    check(not c:IsShown(), "can't be laid down during the lockdown")
    WoW.tick(1)
    local said = #WoW.chat
    b._scripts.OnClick(b, "LeftButton")
    eq(#WoW.chat, said + 1, "the click says so")
    b._scripts.OnClick(b, "RightButton")
    eq(#WoW.chat, said + 1, "a right-click doesn't")
    WoW.combat = false

    -- The click was off (an item held) when the fight started: on again.
    WoW.enter(b)
    WoW.cursorItem = true
    WoW.click(c, "LeftButton", false)
    WoW.cursorItem = nil
    WoW.fire("PLAYER_REGEN_DISABLED"); WoW.combat = true
    n = #WoW.secureActions
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "held an item before the fight: the click works in it")
    WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED")

    -- A fresh session whose very first click is in combat (seen in game: the
    -- cover took the click and did nothing).
    loadAddon()
    b, cover = block("bags").widget, block("bags")._test.cover
    b._rect = { 100, 700, 80, 20 }
    WoW.tick()
    WoW.fire("PLAYER_REGEN_DISABLED"); WoW.combat = true
    c = cover()
    check(c and c:IsShown(), "fresh session: covered at the start of the fight")
    n = #WoW.secureActions
    WoW.click(c, "LeftButton", false)
    eq(#WoW.secureActions, n + 1, "the first click ever, in combat, works")
    WoW.combat = false; WoW.fire("PLAYER_REGEN_ENABLED")

    -- No backpack button, or a rect that can't be read: no cover.
    rawset(_G, "MainMenuBarBackpackButton", nil)
    WoW.enter(b)
    check(not c:IsShown(), "no Blizzard button: no cover")
    rawset(_G, "MainMenuBarBackpackButton", CreateFrame("Button", nil, UIParent))
    b._rect = nil
    WoW.enter(b)
    check(not c:IsShown(), "no rect: no cover")
    eq(WoW.bagToggles, 0, "ToggleAllBags is never called")
    eq(#(WoW.blocked or {}), 0, "nothing protected was touched in combat")
    for _, name in ipairs(BLIZZ) do rawset(_G, name, made[name]) end
end

-- One bag's free count secret: left out AND flagged, never a smaller total
-- passed off as the whole.
WoW.bags = { [0] = { slots = 16, free = "secret", family = 0 }, [1] = { slots = 14, free = 4, family = 0 } }
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffffffff10/14|r|cff888888?|r", "partial: marked unsure")
check(has("1 bag(s) can't be read right now"), "tooltip says why")

-- A secret family: normal or special is unknown, so the bag isn't counted as normal.
WoW.bags = { [0] = { slots = 16, free = 8, family = 0 }, [2] = { slots = 18, free = 10, family = "secret" } }
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffffffff8/16|r|cff888888?|r", "secret family: left out and flagged, not counted as normal")

-- A secret slot count: an unreadable bag, not an empty slot.
WoW.bags = { [0] = { slots = 16, free = 4, family = 0 }, [1] = { slots = "secret", free = 2, family = 0 } }
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cffffd20012/16|r|cff888888?|r", "secret slot count: flagged")
check(has("1 bag(s) can't be read right now"), "and explained")

-- Every bag unreadable: "hidden".
WoW.bags = { [0] = { slots = 16, free = "secret", family = 0 } }
WoW.fire("BAG_UPDATE_DELAYED"); WoW.tick()
eq(textOf("bags"), "|cff888888hidden|r", "nothing readable: hidden")

check(next(GlassPanel.failures) == nil, "no failures")
done("test_bags")
