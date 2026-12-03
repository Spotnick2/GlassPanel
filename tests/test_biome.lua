-- The Biome plugin (#186).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")
PLUGINS = { "GlassPanelBiome" }

local function tip()
    local b = block("biome").widget
    b._scripts.OnEnter(b)
    return table.concat(GameTooltip._lines, "\n")
end
local function zone(z, sub)
    WoW.zone = { zone = z, real = z, sub = sub or "" }
    WoW.fire("ZONE_CHANGED_NEW_AREA"); WoW.tick()
end

-- The generated data: every biome has areas, every item names a known biome.
loadAddon()
local D = GlassPanel.BiomeData
eq(#D.biomes, 8, "eight biomes from the client's AreaGroups")
local keys = {}
for _, b in ipairs(D.biomes) do
    check(#b.areas > 0, b.key .. " has areas")
    keys[b.key] = true
end
local items = 0
for id, e in pairs(D.items) do
    items = items + 1
    check(keys[e[1]] and type(e[2]) == "number", "item " .. id .. " names a biome and a spell")
end
check(items >= 30, "the biome items (37 on 71139)")
eq(D.items[18469][1], "CAVERN", "Royal Seal of Eldre'Thalas is Cavernous & Underground (spell 1318480)")
eq(D.items[18469][2], 1318480, "its spell")

-- A zone in one biome.
eq(textOf("biome"), "Forest", "Elwynn Forest: Forest")
check(tip():find("Zone\tElwynn Forest", 1, true), "tooltip names the zone")
check(tip():find("Subzone\tGoldshire", 1, true), "and the subzone")
check(tip():find("Forest & Grassland", 1, true), "and the biome's full name")

-- A zone in several, in the data's order.
zone("Dun Morogh")
eq(textOf("biome"), "Forest, Snowy, Mountain", "Dun Morogh: three biomes")

-- A biome reached by the subzone alone (Booty Bay is its own area in Forest).
WoW.areaNames[33] = nil
block("biome")._test.forget()
zone("Somewhere", "Booty Bay")
eq(textOf("biome"), "Forest", "the subzone counts")

-- Nowhere.
zone("Moonglade Island")
eq(textOf("biome"), "|cff888888None|r", "no biome: None")
check(tip():find("isn't in any biome", 1, true), "tooltip says so")
check(tip():find("Volcanic and Strongholds", 1, true), "and what can't be shown")

-- Gear: the seal is green where it applies, plain elsewhere.
WoW.equipped[13] = { id = 18469, link = "|cff0070dd|Hitem:18469::::::::60:::::|h[Royal Seal of Eldre'Thalas]|h|r" }
zone("Ironforge")
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, false); WoW.tick()
eq(textOf("biome"), "|cff40ff40Cavern|r", "Ironforge with the seal: Cavern, active")
check(tip():find("Royal Seal of Eldre'Thalas]|h|r\tCavern: active", 1, true), "tooltip: the seal is active")
zone("Elwynn Forest")
eq(textOf("biome"), "Forest", "Elwynn: the seal doesn't apply")
check(tip():find("|h|r\tCavern", 1, true) and not tip():find("Cavern: active", 1, true), "tooltip: not active")
WoW.equipped[13] = nil
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, true); WoW.tick()
check(not tip():find("Your biome gear", 1, true), "no biome gear: no section")

-- Unknown is unknown: a secret or empty zone is "?", never a guess.
WoW.zone = { zone = "secret", real = "secret", sub = "secret" }
WoW.fire("ZONE_CHANGED"); WoW.tick()
eq(textOf("biome"), "|cff888888?|r", "secret zone: ?")
check(tip():find("can't be read", 1, true), "tooltip says so")
WoW.zone = { zone = "", real = "", sub = "" }
WoW.fire("ZONE_CHANGED_INDOORS"); WoW.tick()
eq(textOf("biome"), "|cff888888?|r", "empty zone: ?")
-- A secret item id is skipped.
WoW.zone = { zone = "Ironforge", real = "Ironforge", sub = "" }
WoW.equipped[13] = { id = "secret" }
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, true); WoW.tick()
eq(textOf("biome"), "Cavern", "secret item id: no gear counted")
WoW.equipped[13] = nil

-- The area names are asked once per session, not on every repaint.
local calls = WoW.areaInfoCalls
zone("Dun Morogh"); zone("Ironforge")
eq(WoW.areaInfoCalls, calls, "names cached")
-- ...unless the client named nothing yet: asked again.
WoW.areaNames = {}
loadAddon()
eq(textOf("biome"), "|cff888888None|r", "no names yet: None")
WoW.areaNames = { [12] = "Elwynn Forest" }
zone("Elwynn Forest")
eq(textOf("biome"), "Forest", "named later: found")

check(next(GlassPanel.failures) == nil, "no failures")
done("test_biome")
