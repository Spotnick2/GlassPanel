-- The Biome plugin (#186).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")
PLUGINS = { "GlassPanelBiome" }

-- The bar's text without its biome icons (#203: checked on their own below).
local function words() return (textOf("biome"):gsub("|T.-|t ", "")) end
local function tip()
    local b = block("biome").widget
    b._scripts.OnEnter(b)
    return table.concat(GameTooltip._lines, "\n")
end
local function zone(z, sub, map)
    WoW.zone = { zone = z, real = z, sub = sub or "" }
    WoW.instanceMap = map or 0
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
eq(words(), "Forest", "Elwynn Forest: Forest")
check(tip():find("Zone\tElwynn Forest", 1, true), "tooltip names the zone")
check(tip():find("Subzone\tGoldshire", 1, true), "and the subzone")
check(tip():find("Forest & Grassland", 1, true), "and the biome's full name")

-- Icons (#203): the compass is the block's own, drawn whole; each biome's
-- before its name. Every one named is a file the plugin ships.
do
    local PATH = "Interface\\AddOns\\GlassPanelBiome\\Media\\Biome_"
    local w = block("biome").widget
    eq(w.iconTex, PATH .. "COMPASS", "the block's icon: the compass")
    eq(table.concat(w.iconCoords, ","), "0,1,0,1", "whole, not trimmed")
    eq(textOf("biome"), "|T" .. PATH .. "FOREST:16:16|t Forest", "Forest's icon before its name")
    check(tip():find("|T" .. PATH .. "FOREST:16:16|t Forest & Grassland", 1, true), "and in the tooltip")
    local names = { "COMPASS" }
    for _, b in ipairs(D.biomes) do names[#names + 1] = b.key end
    for _, k in ipairs(names) do
        local f = io.open("Plugins/Biome/Media/Biome_" .. k .. ".tga", "rb")
        check(f, k .. ": its texture ships")
        if f then
            local h = f:read(18)
            f:close()
            check(h:byte(3) == 2 and h:byte(13) == 64 and h:byte(15) == 64 and h:byte(17) == 32,
                k .. ": uncompressed 64x64, 32 bits")
        end
    end
end

-- A zone in several, in the data's order.
zone("Dun Morogh")
check(textOf("biome"):find("Biome_FOREST:16:16|t Forest, |T", 1, true)
    and textOf("biome"):find("Biome_SNOWY:16:16|t Snowy, |T", 1, true)
    and textOf("biome"):find("Biome_MOUNTAIN:16:16|t Mountain", 1, true), "an icon each")
eq(words(), "Forest, Snowy, Mountain", "Dun Morogh: three biomes")

-- Shared names (#186 review): outdoor Gnomeregan (133, a Dun Morogh subzone)
-- and the dungeon (721, map 90) share a name; only the dungeon is Cavernous.
-- Matched on the name AND the map.
WoW.areaNames[721] = "Gnomeregan"
block("biome")._test.forget()
WoW.equipped[13] = { id = 18469 }
zone("Dun Morogh", "Gnomeregan", 0)
eq(words(), "Forest, Snowy, Mountain", "outdoor Gnomeregan: Dun Morogh's biomes, not Cavern")
check(not tip():find("Cavern: active", 1, true), "the seal isn't active outside")
zone("Gnomeregan", "", 90)
eq(words(), "|cff40ff40Cavern|r", "inside the dungeon (map 90): Cavern, the seal active")
WoW.equipped[13] = nil
-- Instance maps linked by Map.AreaTableID (#187 review): Blackrock Depths'
-- Cavernous area 1584 is on map 0 in AreaTable; its instance is map 230.
eq(GlassPanel.BiomeData.instance[1584][1], 230, "BRD's instance map in the data")
eq(GlassPanel.BiomeData.instance[2159][1], 249, "Onyxia's Lair's (its area is on map 1)")
WoW.areaNames[1584] = "Blackrock Depths"
block("biome")._test.forget()
WoW.equipped[13] = { id = 18469 }
zone("Blackrock Depths", "", 230)
eq(words(), "|cff40ff40Cavern|r", "inside BRD (map 230): Cavern, the seal active")
zone("Blackrock Depths", "", 0)
eq(words(), "|cff40ff40Cavern|r", "on map 0 too (the area's own map)")
zone("Blackrock Depths", "", 90)
eq(words(), "|cff888888None|r", "another map: not BRD")
WoW.equipped[13] = nil
-- An unreadable map: unknown, not a name-only guess.
WoW.instanceMap = "secret"
WoW.fire("ZONE_CHANGED"); WoW.tick()
eq(words(), "|cff888888?|r", "secret map: ?")
-- An area the data marks unsure (a name shared on its own map): grey ?, never green.
GlassPanel.BiomeData.unsure[12] = true
block("biome")._test.forget()
WoW.equipped[13] = { id = 19120 }   -- Rune of the Guard Captain: Forest
zone("Elwynn Forest", "", 0)
eq(words(), "Forest|cff888888?|r", "unsure: marked, not green")
check(tip():find("Forest & Grassland (maybe", 1, true), "tooltip: maybe")
check(tip():find("	Forest: maybe", 1, true), "the rune: maybe, not active")
GlassPanel.BiomeData.unsure[12] = nil
WoW.equipped[13] = nil
-- An area with no map in the data (no AreaTable row yet: none on 71619, so one
-- is made here) matches by name alone.
local mapOf = GlassPanel.BiomeData.map[16805]
eq(mapOf, 2981, "16805 is on Hyjal Summit's map since 71427")
GlassPanel.BiomeData.map[16805] = nil
WoW.areaNames[16805] = "Somewhere New"
block("biome")._test.forget()
zone("Somewhere New", "", 2974)
eq(words(), "Swamp, Haunted, Cavern", "no map in the data: by name, on any map")
GlassPanel.BiomeData.map[16805] = mapOf
WoW.areaNames[16805] = nil
-- The Barrow Deeps (map 3052, #202): the dungeon (16871) is Cavernous, and a
-- place in it with the dungeon's own name (17180) is Haunted too, so Haunted is
-- only a maybe anywhere inside.
check(GlassPanel.BiomeData.unsure[17180], "the generator marks 17180 unsure")
WoW.areaNames[16871], WoW.areaNames[17180] = "The Barrow Deeps", "The Barrow Deeps"
block("biome")._test.forget()
zone("The Barrow Deeps", "", 3052)
eq(words(), "Haunted|cff888888?|r, Cavern", "The Barrow Deeps: Cavern for sure, Haunted maybe")
WoW.areaNames[16871], WoW.areaNames[17180] = nil, nil

-- A biome reached by the subzone alone (Booty Bay is its own area in Forest).
WoW.areaNames[33] = nil
block("biome")._test.forget()
zone("Somewhere", "Booty Bay")
eq(words(), "Forest", "the subzone counts")

-- Nowhere.
zone("Moonglade Island")
eq(words(), "|cff888888None|r", "no biome: None")
check(tip():find("isn't in any biome", 1, true), "tooltip says so")
check(tip():find("Volcanic and Strongholds", 1, true), "and what can't be shown")

-- Gear: the seal is green where it applies, plain elsewhere.
WoW.equipped[13] = { id = 18469, link = "|cff0070dd|Hitem:18469::::::::60:::::|h[Royal Seal of Eldre'Thalas]|h|r" }
zone("Ironforge")
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, false); WoW.tick()
eq(words(), "|cff40ff40Cavern|r", "Ironforge with the seal: Cavern, active")
check(tip():find("Royal Seal of Eldre'Thalas]|h|r\tCavern: active", 1, true), "tooltip: the seal is active")
zone("Elwynn Forest")
eq(words(), "Forest", "Elwynn: the seal doesn't apply")
check(tip():find("|h|r\tCavern", 1, true) and not tip():find("Cavern: active", 1, true), "tooltip: not active")
WoW.equipped[13] = nil
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, true); WoW.tick()
check(not tip():find("Your biome gear", 1, true), "no biome gear: no section")

-- Unknown is unknown: a secret or empty zone is "?", never a guess.
WoW.zone = { zone = "secret", real = "secret", sub = "secret" }
WoW.fire("ZONE_CHANGED"); WoW.tick()
eq(words(), "|cff888888?|r", "secret zone: ?")
check(tip():find("can't be read", 1, true), "tooltip says so")
WoW.zone = { zone = "", real = "", sub = "" }
WoW.fire("ZONE_CHANGED_INDOORS"); WoW.tick()
eq(words(), "|cff888888?|r", "empty zone: ?")
-- A secret item id is skipped.
WoW.zone = { zone = "Ironforge", real = "Ironforge", sub = "" }
WoW.equipped[13] = { id = "secret" }
WoW.fire("PLAYER_EQUIPMENT_CHANGED", 13, true); WoW.tick()
eq(words(), "Cavern", "secret item id: no gear counted")
WoW.equipped[13] = nil

-- The area names are asked once per session, not on every repaint.
local calls = WoW.areaInfoCalls
zone("Dun Morogh"); zone("Ironforge")
eq(WoW.areaInfoCalls, calls, "names cached")
-- ...unless the client named nothing yet: asked again.
WoW.areaNames = {}
loadAddon()
eq(words(), "|cff888888None|r", "no names yet: None")
WoW.areaNames = { [12] = "Elwynn Forest" }
zone("Elwynn Forest")
eq(words(), "Forest", "named later: found")

check(next(GlassPanel.failures) == nil, "no failures")
done("test_biome")
