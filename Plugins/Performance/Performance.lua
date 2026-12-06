-- Plugins/Performance/Performance.lua: frame rate, latency and memory (#196),
-- asked for on CurseForge as Titan's Performance plugin (TitanPerformance.lua
-- is the data reference, its thresholds included).
--
-- Forever (71309 dump): GetFramerate; GetNetStats -> in, out (KB/s), home,
-- world (ms); gcinfo (KB: the whole UI's Lua memory, a cheap read);
-- UpdateAddOnMemoryUsage then GetAddOnMemoryUsage(i) (KB per addon, measured
-- working on 71139: porting guide); C_AddOns.GetNumAddOns / GetAddOnInfo.
-- None was measured secret. Every read goes through API.Plain anyway, and a
-- figure that can't be read is a grey "?", never a guess.
--
-- Cost: the bar repaints every second (the frame rate) from cheap reads. The
-- per-addon scan walks every addon's memory and can hitch with many addons
-- loaded, so only the tooltip runs it, at most every SCAN_EVERY seconds (the
-- engine redraws an open tooltip every second). No click: Titan's "collect
-- garbage" freezes the client for a moment and gains nothing that lasts.

GlassPanel = GlassPanel or {}
local API = GlassPanel.API
local P = API.Plain

local SCAN_EVERY = 5   -- seconds between two per-addon scans
local TOP = 10         -- addons listed in the tooltip
local UNSURE = "|cff888888?|r"
local GREEN, YELLOW, RED = "40ff40", "ffd200", "ff4040"

-- GlassPanelPerformanceDB: what the bar shows. A key holds a boolean only
-- when it differs from DEFAULTS (fps and latency on, memory off).
local DEFAULTS = { fps = true, latency = true, memory = false }

local function shows(key)
    local d = rawget(_G, "GlassPanelPerformanceDB")
    local v
    if type(d) == "table" then v = d[key] end
    if type(v) ~= "boolean" then return DEFAULTS[key] end
    return v
end

local function setShow(key, on)
    if type(rawget(_G, "GlassPanelPerformanceDB")) ~= "table" then GlassPanelPerformanceDB = {} end
    on = on and true or false
    if on == DEFAULTS[key] then GlassPanelPerformanceDB[key] = nil else GlassPanelPerformanceDB[key] = on end
    GlassPanel.Refresh("performance")
end

-- A plain, finite, non-negative number, else nil.
local function num(v)
    v = P(v)
    if type(v) == "number" and v == v and v >= 0 and v < math.huge then return v end
end

local function fps()
    local v = num(GetFramerate())
    return v and math.floor(v + 0.5)
end

local function net()
    local inKB, outKB, home, world = GetNetStats()
    return num(inKB), num(outKB), num(home), num(world)
end

-- Titan's thresholds: under 20 fps red, under 30 yellow; latency from 300 ms
-- yellow, from 600 red.
local function fpsText(f)
    if not f then return UNSURE .. " fps" end
    local c = f < 20 and RED or f < 30 and YELLOW or GREEN
    return "|cff" .. c .. f .. "|r fps"
end

local function msText(ms)
    if not ms then return UNSURE .. " ms" end
    ms = math.floor(ms + 0.5)
    local c = ms >= 600 and RED or ms >= 300 and YELLOW or GREEN
    return "|cff" .. c .. ms .. "|r ms"
end

local function memText(kb)
    if not kb then return UNSURE .. " MB" end
    if kb < 1024 then return string.format("%d KB", math.floor(kb + 0.5)) end
    return string.format("%.1f MB", kb / 1024)
end

-- The per-addon scan, kept for SCAN_EVERY seconds: list = { { name, kb } }
-- biggest first (nil: the addon list can't be read), total over the readable
-- ones, ours = Glass Panel's folders, unreadable = addons left out.
local scanned = { at = nil, list = nil, total = 0, ours = 0, unreadable = 0 }

local function scan()
    local now = GetTime()
    if scanned.at and now - scanned.at < SCAN_EVERY then return end
    scanned.at = now
    scanned.list = nil
    UpdateAddOnMemoryUsage()
    local n = num(C_AddOns.GetNumAddOns())
    if not n then return end
    local list, total, ours, unreadable = {}, 0, 0, 0
    for i = 1, n do
        local kb = num(GetAddOnMemoryUsage(i))
        if kb == nil then
            unreadable = unreadable + 1
        elseif kb > 0 then   -- 0: not loaded
            local name = P((C_AddOns.GetAddOnInfo(i)))
            if type(name) ~= "string" or name == "" then name = "Addon " .. i end
            list[#list + 1] = { name = name, kb = kb }
            total = total + kb
            if name:sub(1, 10) == "GlassPanel" then ours = ours + kb end
        end
    end
    table.sort(list, function(a, b)
        if a.kb ~= b.kb then return a.kb > b.kb end
        return a.name < b.name
    end)
    scanned.list, scanned.total, scanned.ours, scanned.unreadable = list, total, ours, unreadable
end

local function row(tt, left, right)
    tt:AddDoubleLine(left, right, 1, 0.82, 0, 1, 1, 1)
end

local block = GlassPanel.RegisterBlock({
    id = "performance",
    label = "Performance",
    showLabel = false,   -- the units say what each number is
    icon = "Interface\\Icons\\Trade_Engineering",
    side = "right",
    order = 105,   -- right lane, between the clock and durability
    interval = 1,  -- the frame rate has no event; an unchanged text costs no relayout
    text = function()
        local wantF, wantL, wantM = shows("fps"), shows("latency"), shows("memory")
        if not (wantF or wantL or wantM) then wantF = true end   -- never an empty block
        local parts = {}
        if wantF then parts[#parts + 1] = fpsText(fps()) end
        if wantL then
            local _, _, _, world = net()
            parts[#parts + 1] = msText(world)
        end
        if wantM then parts[#parts + 1] = memText(num(gcinfo())) end
        return table.concat(parts, "  ")
    end,
    tooltip = function(_, tt)
        local inKB, outKB, home, world = net()
        tt:AddLine("Performance")
        row(tt, "Frame rate", fpsText(fps()))
        row(tt, "Latency (home)", msText(home))
        row(tt, "Latency (world)", msText(world))
        row(tt, "Bandwidth in", inKB and string.format("%.2f KB/s", inKB) or UNSURE)
        row(tt, "Bandwidth out", outKB and string.format("%.2f KB/s", outKB) or UNSURE)
        row(tt, "UI memory", memText(num(gcinfo())))
        tt:AddLine("Home: chat, mail, the auction house. World: combat and the players around you.",
            0.7, 0.7, 0.7, true)

        scan()
        tt:AddLine(" ")
        local list = scanned.list
        if not list then
            tt:AddLine("Memory per addon can't be read right now.", 0.7, 0.7, 0.7, true)
            return
        end
        tt:AddLine("Addons by memory", 1, 0.82, 0)
        for i = 1, math.min(TOP, #list) do
            tt:AddDoubleLine(list[i].name, memText(list[i].kb), 1, 1, 1, 1, 1, 1)
        end
        if #list > TOP then
            local rest = 0
            for i = TOP + 1, #list do rest = rest + list[i].kb end
            tt:AddDoubleLine((#list - TOP) .. " more", memText(rest), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        end
        row(tt, "All addons", memText(scanned.total))
        if scanned.ours > 0 then row(tt, "Glass Panel and its plugins", memText(scanned.ours)) end
        if scanned.unreadable > 0 then
            tt:AddLine(scanned.unreadable .. " addon(s) can't be read right now and aren't counted.",
                0.7, 0.7, 0.7, true)
        end
    end,
    options = {
        { label = "Frame rate on the bar",
          get = function() return shows("fps") end, set = function(on) setShow("fps", on) end },
        { label = "Latency on the bar",
          note = "World latency, the one combat feels. Both are in the tooltip.",
          get = function() return shows("latency") end, set = function(on) setShow("latency", on) end },
        { label = "Memory on the bar",
          note = "The whole UI's Lua memory, Blizzard's included: a little more than the tooltip's addon total. "
              .. "With all three off, the frame rate shows.",
          get = function() return shows("memory") end, set = function(on) setShow("memory", on) end },
    },
})

if block then
    block._test = { scanned = scanned, SCAN_EVERY = SCAN_EVERY }
end
