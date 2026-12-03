-- Plugins/Biome/Biome.lua: the biomes you're in, and whether your equipped
-- biome gear applies here (#186).
--
-- There's no biome API. A biome is the AreaGroup that its items' equip spells
-- require (SpellCastingRequirements.RequiredAreasID): Data.lua lists each
-- biome's area ids and the items, generated from the client's tables by
-- Tools/biome_data.py. The areas' names come from C_Map.GetAreaInfo, so they
-- are the client's own, in its locale. You're in a biome when the zone
-- (GetZoneText, GetRealZoneText) or the subzone (GetSubZoneText) is one of its
-- areas. Unmeasured: that a name match agrees with the server every time.
-- Volcanic and Strongholds & Cities have no AreaGroup (their items are
-- "doubled in X areas", decided by the server), so they can't be shown.
--
-- Every read goes through API.Plain: a secret is unknown, never a guess.

GlassPanel = GlassPanel or {}
local API = GlassPanel.API
local P = API.Plain
local DATA = GlassPanel.BiomeData

local GREY, GREEN = "|cff888888", "|cff40ff40"
local SLOTS = 19   -- INVSLOT_FIRST_EQUIPPED .. INVSLOT_LAST_EQUIPPED (1-19)

-- name -> { [biome key] = true }, built from C_Map.GetAreaInfo once it names
-- something (an all-nil answer is tried again on the next repaint).
local byName

local function names()
    if byName then return byName end
    local map, any = {}, false
    for _, b in ipairs(DATA.biomes) do
        for _, id in ipairs(b.areas) do
            local n = P(C_Map.GetAreaInfo(id))
            if type(n) == "string" and n ~= "" then
                map[n] = map[n] or {}
                map[n][b.key] = true
                any = true
            end
        end
    end
    if any then byName = map end
    return map
end

local function text(fn)
    local v = P(fn())
    return type(v) == "string" and v ~= "" and v or nil
end

-- The biomes here: { [key] = true }, the zone and the subzone; nil when the
-- zone can't be read.
local function here()
    local zone, real, sub = text(GetZoneText), text(GetRealZoneText), text(GetSubZoneText)
    if not zone and not real then return nil end
    local map, found = names(), {}
    for _, n in ipairs({ zone or false, real or false, sub or false }) do
        if n and map[n] then
            for key in pairs(map[n]) do found[key] = true end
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
    icon = "Interface\\Icons\\INV_Misc_Map_01",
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
                parts[#parts + 1] = active[b.key] and (GREEN .. b.short .. "|r") or b.short
            end
        end
        if #parts == 0 then return GREY .. "None|r" end
        return table.concat(parts, ", ")
    end,
    tooltip = function(_, tt)
        local found, zone, sub = here()
        tt:AddLine("Biome")
        if not found then
            tt:AddLine("Your zone can't be read right now.", 0.7, 0.7, 0.7, true)
        else
            tt:AddDoubleLine("Zone", zone, 1, 0.82, 0, 1, 1, 1)
            if sub and sub ~= zone then tt:AddDoubleLine("Subzone", sub, 1, 0.82, 0, 1, 1, 1) end
            local any = false
            for _, b in ipairs(DATA.biomes) do
                if found[b.key] then
                    if not any then tt:AddLine(" ") end
                    tt:AddLine(b.name, 1, 1, 1)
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
                if found and found[g.key] then
                    tt:AddDoubleLine(link, b.short .. ": active", 1, 1, 1, 0.25, 1, 0.25)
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
