-- Plugins/Biome/Biome.lua: the biomes you're in, and whether your equipped
-- biome gear applies here (#186).
--
-- There's no biome API. A biome is the AreaGroup that its items' equip spells
-- require (SpellCastingRequirements.RequiredAreasID): Data.lua lists each
-- biome's area ids and the items, generated from the client's tables by
-- Tools/biome_data.py. The areas' names come from C_Map.GetAreaInfo, so they
-- are the client's own, in its locale. You're in a biome when the zone
-- (GetZoneText, GetRealZoneText) or the subzone (GetSubZoneText) is one of its
-- areas ON ITS MAP (GetInstanceInfo's instanceID, the continent outdoors):
-- a dungeon and its outdoor entrance share a name (Gnomeregan 721 / 133).
-- An area also counts on the instance maps that name it (Map.AreaTableID:
-- Blackrock Depths' area 1584 is on map 0, its instance is map 230).
-- An area the generator found shared on its own map is "unsure" (grey ?,
-- never green); one with no map in the data matches by name alone.
-- Unmeasured: that this agrees with the server every time.
-- Volcanic and Strongholds & Cities have no AreaGroup (their items are
-- "doubled in X areas", decided by the server), so they can't be shown.
--
-- Every read goes through API.Plain: a secret is unknown, never a guess.

GlassPanel = GlassPanel or {}
local API = GlassPanel.API
local P = API.Plain
local DATA = GlassPanel.BiomeData

local GREY, GREEN = "|cff888888", "|cff40ff40"
-- The owner's icons (#203, Parse Partout's): a gold one per biome key, and the
-- compass as the block's own. Drawn whole: the margin is in the artwork.
local MEDIA = "Interface\\AddOns\\GlassPanelBiome\\Media\\Biome_"
local COMPASS, WHOLE = MEDIA .. "COMPASS", { 0, 1, 0, 1 }
local function iconText(key) return "|T" .. MEDIA .. key .. ":16:16|t " end
local SLOTS = 19   -- INVSLOT_FIRST_EQUIPPED .. INVSLOT_LAST_EQUIPPED (1-19)

-- "name@map" (or "name" for an area with no map in the data) ->
-- { [biome key] = true | "unsure" }, built from C_Map.GetAreaInfo once it
-- names something (an all-nil answer is tried again on the next repaint).
local byName

local function mark(t, k, key, sure)
    t[k] = t[k] or {}
    if t[k][key] ~= true then t[k][key] = sure and true or "unsure" end
end

local function names()
    if byName then return byName end
    local out, any = {}, false
    for _, b in ipairs(DATA.biomes) do
        for _, id in ipairs(b.areas) do
            local n = P(C_Map.GetAreaInfo(id))
            if type(n) == "string" and n ~= "" then
                local m, inst = DATA.map[id], DATA.instance[id]
                if m or inst then
                    if m then mark(out, n .. "@" .. m, b.key, not DATA.unsure[id]) end
                    -- An instance map whose Map.AreaTableID is this area: sure there.
                    for _, im in ipairs(inst or {}) do mark(out, n .. "@" .. im, b.key, true) end
                else
                    mark(out, n, b.key, not DATA.unsure[id])
                end
                any = true
            end
        end
    end
    if any then byName = out end
    return out
end

local function text(fn)
    local v = P(fn())
    return type(v) == "string" and v ~= "" and v or nil
end

-- The map you're on: GetInstanceInfo's instanceID (8th), the continent
-- outdoors. nil when it can't be read.
local function currentMap()
    local ok, id = pcall(function() return select(8, GetInstanceInfo()) end)
    id = ok and P(id) or nil
    return type(id) == "number" and id or nil
end

-- The biomes here: { [key] = true | "unsure" }, the zone and the subzone;
-- nil when the zone or the map can't be read.
local function here()
    local zone, real, sub = text(GetZoneText), text(GetRealZoneText), text(GetSubZoneText)
    local m = currentMap()
    if (not zone and not real) or not m then return nil end
    local t, found = names(), {}
    for _, n in ipairs({ zone or false, real or false, sub or false }) do
        if n then
            for _, k in ipairs({ n .. "@" .. m, n }) do
                for key, v in pairs(t[k] or {}) do
                    if found[key] ~= true then found[key] = v end
                end
            end
        end
    end
    return found, zone or real, sub
end

-- The equipped items with a biome bonus: { slot, id, key }, in slot order.
local function gear()
    local out = {}
    for slot = 1, SLOTS do
        local id = P(GetInventoryItemID("player", slot))
        local e = type(id) == "number" and DATA.items[id]
        if e then out[#out + 1] = { slot = slot, id = id, key = e[1] } end
    end
    return out
end

local function biome(key)
    for _, b in ipairs(DATA.biomes) do
        if b.key == key then return b end
    end
end

local block = GlassPanel.RegisterBlock({
    id = "biome",
    label = "Biome",
    icon = function() return COMPASS, WHOLE end,   -- a function for the coords: a plain path gets the stock trim
    side = "left",
    order = 50,
    events = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
               "PLAYER_EQUIPMENT_CHANGED" },
    text = function()
        local found = here()
        if not found then return GREY .. "?|r" end
        local active = {}
        for _, g in ipairs(gear()) do active[g.key] = true end
        local parts = {}
        for _, b in ipairs(DATA.biomes) do
            if found[b.key] then
                if found[b.key] ~= true then
                    parts[#parts + 1] = iconText(b.key) .. b.short .. GREY .. "?|r"   -- a shared name: maybe
                else
                    parts[#parts + 1] = iconText(b.key) .. (active[b.key] and (GREEN .. b.short .. "|r") or b.short)
                end
            end
        end
        if #parts == 0 then return GREY .. "None|r" end
        return table.concat(parts, ", ")
    end,
    tooltip = function(_, tt)
        local found, zone, sub = here()
        tt:AddLine("Biome")
        if not found then
            tt:AddLine("Your zone or map can't be read right now.", 0.7, 0.7, 0.7, true)
        else
            tt:AddDoubleLine("Zone", zone, 1, 0.82, 0, 1, 1, 1)
            if sub and sub ~= zone then tt:AddDoubleLine("Subzone", sub, 1, 0.82, 0, 1, 1, 1) end
            local any = false
            for _, b in ipairs(DATA.biomes) do
                if found[b.key] then
                    if not any then tt:AddLine(" ") end
                    if found[b.key] == true then
                        tt:AddLine(iconText(b.key) .. b.name, 1, 1, 1)
                    else
                        tt:AddLine(iconText(b.key) .. b.name .. " (maybe: another place here has this name)", 0.7, 0.7, 0.7, true)
                    end
                    any = true
                end
            end
            if not any then
                tt:AddLine(" ")
                tt:AddLine("This area isn't in any biome.", 0.7, 0.7, 0.7, true)
            end
        end
        local items = gear()
        if #items > 0 then
            tt:AddLine(" ")
            tt:AddLine("Your biome gear")
            for _, g in ipairs(items) do
                local link = P(GetInventoryItemLink("player", g.slot))
                if type(link) ~= "string" then link = "item " .. g.id end
                local b = biome(g.key)
                if found and found[g.key] == true then
                    tt:AddDoubleLine(link, b.short .. ": active", 1, 1, 1, 0.25, 1, 0.25)
                elseif found and found[g.key] then
                    tt:AddDoubleLine(link, b.short .. ": maybe", 1, 1, 1, 0.7, 0.7, 0.7)
                else
                    tt:AddDoubleLine(link, b.short, 1, 1, 1, 0.6, 0.6, 0.6)
                end
            end
        end
        tt:AddLine(" ")
        tt:AddLine("Volcanic and Strongholds & Cities areas aren't in the game's data, so they're not shown.",
                   0.6, 0.6, 0.6, true)
    end,
})

if block then
    block._test = { names = names, here = here, gear = gear, forget = function() byName = nil end }
end
