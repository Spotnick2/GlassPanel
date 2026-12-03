-- Biome stubs (Plugins/Biome). WoW.zone = { zone, real, sub } (GetZoneText,
-- GetRealZoneText, GetSubZoneText); WoW.areaNames[areaID] = name
-- (C_Map.GetAreaInfo). A field set to "secret" comes back secret. Equipped
-- items are GearScore's stubs (WoW.equipped[slot] = { id = ... }).
table.insert(WoW.resetHooks, function()
    WoW.zone = { zone = "Elwynn Forest", real = "Elwynn Forest", sub = "Goldshire" }
    WoW.areaNames = { [12] = "Elwynn Forest", [1537] = "Ironforge", [1581] = "The Deadmines",
                      [1] = "Dun Morogh", [33] = "Stranglethorn Vale", [35] = "Booty Bay" }
    WoW.areaInfoCalls = 0
end)

local function sv(v, label)
    if v == "secret" then return WoW.Secret(label) end
    return v
end

-- C_Map.GetAreaInfo(areaID:number) -> name:cstring (71139 dump).
C_Map.GetAreaInfo = function(areaID)
    WoW.areaInfoCalls = WoW.areaInfoCalls + 1
    return sv(WoW.areaNames[areaID], "area name")
end
function GetZoneText() return sv(WoW.zone.zone, "zone") or "" end
function GetRealZoneText() return sv(WoW.zone.real, "real zone") or "" end
function GetSubZoneText() return sv(WoW.zone.sub, "subzone") or "" end
