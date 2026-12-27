-- The Durability plugin (#12).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local function tooltip()
    local b = block("durability").widget
    b._scripts.OnEnter(b)
    return GameTooltip._lines
end
local function has(pattern)
    for _, l in ipairs(tooltip()) do if l:find(pattern, 1, true) then return l end end
end

-- Lowest durability, coloured, with the total repair cost.
WoW.gear = {
    [1] = { cur = 50, max = 50, cost = 0 },
    [5] = { cur = 97, max = 100, cost = 2500 },
    [16] = { cur = 20, max = 100, cost = 4504 },   -- 20%: damaged (yellow)
}
loadAddon()
eq(textOf("durability"), "|cffffd20020%|r (" .. GlassPanel.API.CoinText(7004) .. ")", "lowest %, yellow, total cost")
check(has("Chest\t|cff40ff4097/100 (97%)|r"), "damaged chest listed (fallback label, colour)")
check(has("Main Hand\t|cffffd20020/100 (20%)|r"), "damaged main hand listed")
check(not has("Head\t"), "undamaged items not listed")
check(has("Repair cost\t" .. GlassPanel.API.CoinText(7004)), "total in the tooltip")

-- Repairs (at a merchant) update it: fully repaired shows 100% and no cost.
for _, g in pairs(WoW.gear) do g.cur, g.cost = g.max, 0 end
WoW.fire("MERCHANT_CLOSED"); WoW.tick()
eq(textOf("durability"), "|cff40ff40100%|r", "fully repaired: no cost shown")
check(has("Everything is fully repaired."), "tooltip says so")

-- A broken item is red.
WoW.gear[8] = { cur = 0, max = 60, cost = 900 }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
check(textOf("durability"):find("^|cffff40400%%|r"), "broken: red 0%")

-- Localized slot names are used when the client has them.
rawset(_G, "FEETSLOT", "Pieds")
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
check(has("Pieds\t"), "localized slot name")
rawset(_G, "FEETSLOT", nil)

-- No repairCost in the tooltip data (or no C_TooltipInfo): durability only.
WoW.gear = { [5] = { cur = 40, max = 100 } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4040%|r", "unknown cost: not shown")
check(has("Repair cost unknown here."), "tooltip says the cost is unknown")
WoW.noTooltipInfo = true
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4040%|r", "tooltip data throwing: still durability")
WoW.noTooltipInfo = false

-- Secret reads: that item is skipped, nothing throws.
WoW.gear = { [5] = { cur = "secret", max = 100, cost = 10 }, [7] = { cur = 80, max = 100, cost = "secret" } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4080%|r|cff888888?|r", "a secret item: the figure is marked unsure, the cost unknown")
check(has("1 item(s) can't be read right now"), "tooltip says why")
check(has("Repair cost unknown here."), "no partial total shown as the total")

-- A secret cost that keeps its number type (as on the client): unknown, not added.
WoW.MarkSecret(4321)
WoW.gear = { [5] = { cur = 50, max = 100, cost = 4321 } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4050%|r", "secret-but-number cost treated as unknown")

-- One item unreadable, another damaged with a plain cost: the total is
-- unknown, never the partial sum shown as the total.
WoW.gear = { [5] = { cur = "secret", max = 100, cost = 500 }, [7] = { cur = 50, max = 100, cost = 100 } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4050%|r|cff888888?|r", "no cost shown next to an unsure figure")
check(has("Repair cost unknown here."), "tooltip: cost unknown")

-- Every item unreadable: "hidden", not "nothing has durability".
WoW.gear = { [5] = { cur = "secret", max = "secret" } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff888888hidden|r", "all secret: hidden")

-- A secret tooltip-data table: the cost is unknown, nothing throws.
WoW.gear = { [5] = { cur = 50, max = 100, cost = 99, tipSecret = true } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
eq(textOf("durability"), "|cff40ff4050%|r", "secret tooltip data: durability, no cost")

-- Rounded down: 99.5% isn't "100%", and above zero is never the broken "0%".
WoW.gear = { [5] = { cur = 199, max = 200, cost = 12 } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
check(textOf("durability"):find("^|cff40ff4099%%|r"), "99.5% shows 99%")
WoW.gear = { [5] = { cur = 1, max = 250, cost = 12 } }
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
check(textOf("durability"):find("^|cffffd200<1%%|r"), "0.4% shows <1%, yellow, not broken red")

-- A burst of events is one scan, and only damaged items cost a tooltip read.
WoW.gear = { [1] = { cur = 50, max = 50, cost = 0 }, [5] = { cur = 40, max = 100, cost = 5 },
             [7] = { cur = 60, max = 60, cost = 0 } }
WoW.tooltipReads = 0
for _ = 1, 15 do WoW.fire("PLAYER_EQUIPMENT_CHANGED", 5, true) end
WoW.tick()
eq(WoW.tooltipReads, 1, "15 events, one scan, one read (only the damaged chest)")

-- A scan that throws is recorded and retried, not marked fresh with old data.
WoW.gear = { [5] = { cur = 30, max = 100, cost = 5 } }
local realDur = GetInventoryItemDurability
GetInventoryItemDurability = function() error("client hiccup") end
WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
check(GlassPanel.failures["durability:scan"], "failed scan recorded")
GetInventoryItemDurability = realDur
GlassPanel.failures["durability:scan"] = nil
GlassPanel.Refresh("durability"); WoW.tick()
check(textOf("durability"):find("30%%"), "retried on the next repaint: 30% (not the old figure)")

-- API.Returned: a secret counts as returned without being compared.
check(GlassPanel.API.Returned(WoW.Secret("x")), "secret: returned")
check(GlassPanel.API.Returned(0), "plain value: returned")
check(not GlassPanel.API.Returned(nil), "nil: not returned")

-- The alert (#130): off by default; on, once at 25% and once when one breaks.
do
    local opt = block("durability").options[1]
    local function wear(cur) WoW.gear = { [5] = { cur = cur, max = 100, cost = 0 } }
        WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick() end
    eq(opt.get(), false, "alert: off by default")
    wear(20)
    eq(#WoW.warnings, 0, "off: nothing said")
    wear(100)
    opt.set(true)
    eq(GlassPanelDurabilityDB.alert, true, "saved in the plugin's own SavedVariables")
    wear(26)
    eq(#WoW.warnings, 0, "26%: fine")
    wear(25)
    eq(#WoW.warnings, 1, "25%: said")
    eq(WoW.warnings[1].text, "Durability low: 25%.", "low message")
    wear(10)
    eq(#WoW.warnings, 1, "lower but still yellow: said once")
    wear(0)
    eq(WoW.warnings[2] and WoW.warnings[2].text, "Durability critical: an item is broken.", "broken: said")
    wear(100); wear(20)
    eq(#WoW.warnings, 3, "a repair arms it again")
    -- An unreadable item: the lowest may be lower, nothing is said either way.
    wear(100)
    WoW.gear[7] = { cur = "secret", max = 100 }
    WoW.gear[5].cur = 0
    WoW.fire("UPDATE_INVENTORY_DURABILITY"); WoW.tick()
    eq(#WoW.warnings, 3, "unsure reading: nothing said")
    -- In combat: said when it ends.
    wear(100)
    WoW.combat = true
    wear(0)
    eq(#WoW.warnings, 3, "in combat: held")
    WoW.combat = false
    WoW.fire("PLAYER_REGEN_ENABLED")
    eq(#WoW.warnings, 4, "said after combat")
    opt.set(false)
    eq(GlassPanelDurabilityDB.alert, nil, "off is stored as nothing")
end

-- The anvil (#203), drawn whole, and a file the plugin ships.
do
    local w = block("durability").widget
    eq(w.iconTex, "Interface\\AddOns\\GlassPanelDurability\\Media\\Durability", "the anvil")
    eq(table.concat(w.iconCoords, ","), "0,1,0,1", "whole, not trimmed")
    local f = io.open("Plugins/Durability/Media/Durability.tga", "rb")
    check(f, "its texture ships")
    if f then f:close() end
end

-- Nothing with durability equipped: the block hides.
WoW.gear = {}
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 5, false); WoW.tick()
eq(block("durability").widget._shown, false, "hidden with nothing to repair")

check(next(GlassPanel.failures) == nil, "no failures")
done("test_durability")
