-- Performance stubs (Plugins/Performance, #196), with the 71309 dump's
-- signatures. WoW.perf = { fps, inKB, outKB, home, world, uiKB,
-- addons = { { name, kb }, ... } }; a field (or an addon's kb) set to
-- "secret" comes back secret. WoW.perf.scans counts UpdateAddOnMemoryUsage
-- calls (the scan the tooltip throttles).
table.insert(WoW.resetHooks, function()
    WoW.perf = { fps = 60.2, inKB = 1.234, outKB = 0.5, home = 32, world = 45, uiKB = 85196.8,
                 addons = {}, scans = 0 }
end)

local function field(v, label)
    if v == "secret" then return WoW.Secret("perf." .. label) end
    return v
end

-- GetFramerate() -> framerate:number
function GetFramerate() return field(WoW.perf.fps, "fps") end
-- GetNetStats() -> in, out (KB/s), latencyHome, latencyWorld (ms)
function GetNetStats()
    local p = WoW.perf
    return field(p.inKB, "in"), field(p.outKB, "out"), field(p.home, "home"), field(p.world, "world")
end
-- gcinfo() -> KB of Lua memory (the whole UI). Lua 5.1 has its own: this one
-- answers what the test sets.
function gcinfo() return field(WoW.perf.uiKB, "uiKB") end
-- UpdateAddOnMemoryUsage(); GetAddOnMemoryUsage(name:uiAddon) -> KB
function UpdateAddOnMemoryUsage() WoW.perf.scans = WoW.perf.scans + 1 end
function GetAddOnMemoryUsage(i)
    local a = WoW.perf.addons[i]
    return a and field(a.kb, "kb" .. i) or 0
end
-- C_AddOns.GetNumAddOns() -> numAddOns; GetAddOnInfo(i) -> name, title, ...
C_AddOns.GetNumAddOns = function() return field(WoW.perf.numAddOns or #WoW.perf.addons, "num") end
C_AddOns.GetAddOnInfo = function(i)
    local a = WoW.perf.addons[i]
    if not a then return nil end
    return a.name, a.name, "", true, nil, "INSECURE"
end
