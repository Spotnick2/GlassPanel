-- The Performance plugin (#196): frame rate, latency, memory.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

local function tip()
    local b = block("performance").widget
    b._scripts.OnEnter(b)
    return table.concat(GameTooltip._lines, "\n")
end
local function opt(label)
    for _, o in ipairs(block("performance").options) do if o.label == label then return o end end
end

-- Defaults: frame rate and world latency, coloured; memory off.
loadAddon()
eq(textOf("performance"), "|cff40ff4060|r fps  |cff40ff4045|r ms", "fps and world latency")
eq(block("performance").showLabel, false, "no caption by default")

-- Titan's thresholds: under 30 fps yellow, under 20 red; 300 ms yellow, 600 red.
WoW.perf.fps, WoW.perf.world = 29.6, 300
WoW.tick(1.1); WoW.tick()
eq(textOf("performance"), "|cff40ff4030|r fps  |cffffd200300|r ms", "rounded 29.6 is 30: green; 300 ms yellow")
WoW.perf.fps, WoW.perf.world = 19.4, 600
WoW.tick(1.1); WoW.tick()
eq(textOf("performance"), "|cffff404019|r fps  |cffff4040600|r ms", "19 fps and 600 ms: red")
WoW.perf.fps = 25
WoW.tick(1.1); WoW.tick()
check(textOf("performance"):find("|cffffd20025|r fps", 1, true), "25 fps: yellow")

-- Repainted every second (no event carries the frame rate).
WoW.perf.fps, WoW.perf.world = 144, 20
WoW.tick(1.1); WoW.tick()
eq(textOf("performance"), "|cff40ff40144|r fps  |cff40ff4020|r ms", "interval repaint")

-- The memory option says what the bar's number is: gcinfo(), the whole UI's
-- Lua heap, not the tooltip's addon total (Codex P3 on #197).
check(opt("Memory on the bar").note:find("whole UI's Lua memory", 1, true), "memory note: the whole UI")
check(not opt("Memory on the bar").note:find("Every addon's memory", 1, true), "memory note: not the addon sum")

-- The options: memory on, latency off; all three off still shows the frame rate.
opt("Memory on the bar").set(true); WoW.tick()
eq(textOf("performance"), "|cff40ff40144|r fps  |cff40ff4020|r ms  83.2 MB", "memory in MB")
eq(GlassPanelPerformanceDB.memory, true, "memory stored (not the default)")
opt("Latency on the bar").set(false); WoW.tick()
eq(textOf("performance"), "|cff40ff40144|r fps  83.2 MB", "latency hidden")
eq(GlassPanelPerformanceDB.latency, false, "latency off stored")
opt("Frame rate on the bar").set(false); WoW.tick()
eq(textOf("performance"), "83.2 MB", "memory alone")
opt("Memory on the bar").set(false); WoW.tick()
eq(textOf("performance"), "|cff40ff40144|r fps", "all off: the frame rate shows")
eq(opt("Frame rate on the bar").get(), false, "the option itself stays off")
opt("Frame rate on the bar").set(true); opt("Latency on the bar").set(true); WoW.tick()
eq(next(GlassPanelPerformanceDB), nil, "defaults are stored as nothing")
-- Small memory in KB; a corrupt saved value reads as the default.
GlassPanelPerformanceDB = { memory = "yes", fps = 0 }
WoW.perf.uiKB = 900.4
GlassPanel.Refresh("performance"); WoW.tick()
eq(textOf("performance"), "|cff40ff40144|r fps  |cff40ff4020|r ms", "corrupt values: defaults")
GlassPanelPerformanceDB = { memory = true }
GlassPanel.Refresh("performance"); WoW.tick()
check(textOf("performance"):find("  900 KB", 1, true), "under 1 MB in KB")
GlassPanelPerformanceDB = nil
WoW.perf.uiKB = 85196.8

-- Secret or nonsense figures: a grey ?, never a guess.
WoW.perf.fps, WoW.perf.world = "secret", "secret"
WoW.tick(1.1); WoW.tick()
eq(textOf("performance"), "|cff888888?|r fps  |cff888888?|r ms", "secret: ?")
WoW.perf.fps, WoW.perf.world = 0 / 0, -1
WoW.tick(1.1); WoW.tick()
eq(textOf("performance"), "|cff888888?|r fps  |cff888888?|r ms", "NaN and negative: ?")
WoW.perf.fps, WoW.perf.world = 60, 45

-- The tooltip: every figure, and the addons by memory, biggest first.
WoW.perf.addons = {
    { name = "Bugsy", kb = 512 },
    { name = "GlassPanel", kb = 2048 },
    { name = "NotLoaded", kb = 0 },
    { name = "GlassPanelXP", kb = 1024 },
    { name = "BigOne", kb = 20480 },
}
local t = tip()
check(t:find("Frame rate\t|cff40ff4060|r fps", 1, true), "frame rate row")
check(t:find("Latency (home)\t|cff40ff4032|r ms", 1, true), "home latency")
check(t:find("Latency (world)\t|cff40ff4045|r ms", 1, true), "world latency")
check(t:find("Bandwidth in\t1.23 KB/s", 1, true), "bandwidth in")
check(t:find("Bandwidth out\t0.50 KB/s", 1, true), "bandwidth out")
check(t:find("UI memory\t83.2 MB", 1, true), "UI memory")
check(t:find("BigOne\t20.0 MB\nGlassPanel\t2.0 MB\nGlassPanelXP\t1.0 MB\nBugsy\t512 KB", 1, true), "sorted, biggest first")
check(not t:find("NotLoaded", 1, true), "an addon at 0 (not loaded) isn't listed")
check(t:find("All addons\t23.5 MB", 1, true), "total")
check(t:find("Glass Panel and its plugins\t3.0 MB", 1, true), "our own share")
eq(WoW.perf.scans, 1, "one scan")

-- The scan is throttled: the engine redraws an open tooltip every second.
GameTooltip._shown = true
WoW.tick(1.1); WoW.tick(); WoW.tick(1.1); WoW.tick()
eq(WoW.perf.scans, 1, "redraws within 5 s reuse the scan")
WoW.perf.addons[1].kb = 40960
WoW.tick(1.1); WoW.tick(); WoW.tick(1.1); WoW.tick(); WoW.tick(1.1); WoW.tick()
eq(WoW.perf.scans, 2, "scanned again after 5 s")
check(table.concat(GameTooltip._lines, "\n"):find("Bugsy\t40.0 MB", 1, true), "the redraw shows the new scan")
GameTooltip._shown = false

-- More than ten addons: the rest summed on one line. An unreadable addon is
-- left out and said.
WoW.perf.addons = {}
for i = 1, 12 do WoW.perf.addons[i] = { name = string.format("Addon%02d", i), kb = 100 * i } end
WoW.perf.addons[13] = { name = "Hidden", kb = "secret" }
WoW.now = WoW.now + 10
t = tip()
check(t:find("Addon03\t300 KB", 1, true), "tenth listed")
check(not t:find("Addon02\t", 1, true), "eleventh not listed")
check(t:find("2 more\t300 KB", 1, true), "the rest summed")
check(t:find("1 addon(s) can't be read", 1, true), "unreadable said")
check(not t:find("Glass Panel and its plugins", 1, true), "no share line without ours")
-- The addon list itself unreadable.
WoW.perf.numAddOns = "secret"
WoW.now = WoW.now + 10
t = tip()
check(t:find("Memory per addon can't be read right now.", 1, true), "no list: said")
check(not t:find("All addons", 1, true), "no total")
-- Secret network and memory figures in the tooltip.
WoW.perf.inKB, WoW.perf.home, WoW.perf.uiKB = "secret", "secret", "secret"
t = tip()
check(t:find("Bandwidth in\t|cff888888?|r", 1, true), "secret bandwidth: ?")
check(t:find("Latency (home)\t|cff888888?|r ms", 1, true), "secret home latency: ?")
check(t:find("UI memory\t|cff888888?|r MB", 1, true), "secret memory: ?")

check(next(GlassPanel.failures) == nil, "no failures")
done("test_performance")
