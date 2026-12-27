-- The bar's background (#206): the whole bar, or glass only behind the blocks.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")
PLUGINS = { "GlassPanelGold", "GlassPanelClock", "GlassPanelBags" }

local function slash(s) GlassPanel._test.slash(s) end
local function Bar() return GlassPanel.Bar end
local function pieces(size) return Bar()._test.pieces(size) end
local function shown()
    local out = {}
    for _, p in ipairs(pieces()) do if p.frame._shown then out[#out + 1] = p end end
    return out
end

-- Layout.Spans, pure.
loadAddon()
local L = GlassPanel.Layout
local function spans(list, W)
    local geo, out = {}, {}
    for _, s in ipairs(list) do geo[#geo + 1] = { left = s[1], right = s[2] } end
    for _, s in ipairs(L.Spans(geo, W)) do out[#out + 1] = s.left .. "-" .. s.right end
    return table.concat(out, " ")
end
eq(spans({}, 1000), "", "no lanes: no glass")
eq(spans({ { 400, 600 } }, 1000), "392-608", "a lane, EDGE past its blocks each way")
eq(spans({ { 8, 100 }, { 900, 992 } }, 1000), "0-108 892-1000", "two lanes: two pieces, to the bar's ends")
eq(spans({ { 8, 100 }, { 116, 200 } }, 1000), "0-208", "lanes LANE_GAP apart would touch: one piece")
eq(spans({ { 8, 100 }, { 123, 200 } }, 1000), "0-208", "a sliver under GAP: one piece")
eq(spans({ { 8, 100 }, { 124, 200 } }, 1000), "0-108 116-208", "GAP apart: two")
eq(spans({ { 8, 900 }, { 300, 400 } }, 1000), "0-908", "overlapping lanes (nothing fits): never shrinks")
eq(spans({ { 8, 1100 } }, 1000), "0-1000", "never past the bar")

-- The default is the whole bar, one piece.
eq(GlassPanelDB.background, "bar", "default: the whole bar")
eq(#shown(), 1, "one piece")
eq(shown()[1].left, nil, "across the bar")
eq(shown()[1].g, Bar().glass, "and it is Bar.glass")
eq(#pieces(), 1, "no spare piece is made")
eq(shown()[1].frame:GetFrameLevel(), Bar().frame:GetFrameLevel(), "at the bar's level, under the blocks")

-- Behind the blocks: every block covered, one piece per lane.
slash("move bags left")
slash("move gold center")
slash("move clock right")
local width = Bar().frame:GetWidth()
slash("background blocks")
eq(GlassPanelDB.background, "blocks", "/gpanel background blocks")
eq(#shown(), 3, "three lanes, three pieces")
for i, id in ipairs({ "bags", "gold", "clock" }) do
    local b, p = block(id).widget, shown()[i]
    eq(p.left, b.left - L.EDGE, id .. ": glass starts EDGE before it")
    eq(p.right, b.left + b:GetWidth() + L.EDGE, id .. ": and ends EDGE after it")
end
local pt = shown()[2].frame._points
eq(#pt, 2, "two anchors, the old ones cleared")
eq(pt[1][4], shown()[2].left, "anchored at the span's left")
eq(pt[2][4], shown()[2].right, "and its right")
eq(Bar().frame:GetWidth(), width, "the bar's own frame keeps its width")

-- It follows the blocks.
local was = shown()[2].right - shown()[2].left
WoW.money = 123456789
WoW.fire("PLAYER_MONEY"); WoW.tick()
check(shown()[2].right - shown()[2].left > was, "a longer text: a wider piece")
slash("hide gold")
eq(#shown(), 2, "a hidden block: its piece goes")
slash("show gold")
eq(#shown(), 3, "and comes back")
eq(#pieces(), 3, "from the pool, not a new one")
slash("move gold left")
eq(#shown(), 2, "joined a lane: one piece fewer")
slash("move gold center")

-- The look applies to every piece, one made later included.
slash("glass smoked")
for i, p in ipairs(shown()) do eq(p.g.tint._color[4], 0.62, "smoked: piece " .. i) end
loadAddon({ db = { background = "blocks", glass = "smoked" } })
for i, p in ipairs(shown()) do eq(p.g.tint._color[4], 0.62, "made after the bar was painted: piece " .. i) end
check(shown()[1].left ~= nil, "a saved choice is drawn at load")

-- Pills: the large surface scaled so its two slice margins just fit the bar,
-- over the same spans, in place of the bar-shaped pieces.
do
    slash("background pills")
    eq(GlassPanelDB.background, "pills", "/gpanel background pills")
    eq(#shown(), 0, "the bar-shaped pieces go")
    local pills, want = pieces("large"), L.Spans(Bar().geometry, Bar().frame:GetWidth())
    eq(#pills, #want, "one pill per span")
    local s = Bar()._test.PILL_SCALE
    eq(Bar().HEIGHT / s, 32, "tall enough for both 16 px slice margins")
    for i, p in ipairs(pills) do
        eq(p.frame._shown, true, "shown: pill " .. i)
        eq(p.frame:GetScale(), s, "scaled: pill " .. i)
        check(math.abs(p.frame._points[1][4] * s - want[i].left) < 1e-6
            and math.abs(p.frame._points[2][4] * s - want[i].right) < 1e-6, "on its span, in its own units: pill " .. i)
        eq(p.g.tint._color[4], 0.62, "smoked: pill " .. i)
    end
    slash("glass clear")
    check(pills[1].g.tint._color[4] ~= 0.62, "the glass setting reaches the pills")
    slash("background blocks")
    eq(#shown(), #want, "bar shape again")
    for i, p in ipairs(pills) do eq(p.frame._shown, false, "pill " .. i .. " gone") end
end

-- A class colour unreadable at load reaches every piece once it can be read.
WoW.playerClass = { "Nobody", "NOBODY", 99 }
loadAddon({ db = { background = "blocks", glassTint = "class" } })
eq(Bar().glassPending, true, "pending")
WoW.playerClass = { "Mage", "MAGE", 8 }
WoW.fire("PLAYER_ENTERING_WORLD", false, false)
for i, p in ipairs(pieces()) do
    check(math.abs(p.g.tint._color[3] - 0.92 * 0.6) < 1e-6, "class colour: piece " .. i)
end

-- Every block hidden: no glass at all. Back to the whole bar: one piece.
for _, id in ipairs({ "gold", "clock", "bags" }) do slash("hide " .. id) end
eq(#shown(), 0, "no blocks, no glass")
slash("background bar")
eq(#shown(), 1, "whole bar again, blocks or not")
eq(shown()[1].left, nil, "across the bar")
eq(shown()[1].frame._points[1][4] or 0, 0, "its span's anchors are gone")

-- A wrong word, or a bad saved value.
WoW.chat = {}
slash("background red")
eq(GlassPanelDB.background, "bar", "unknown: refused")
check(table.concat(WoW.chat, " "):find("background: bar, blocks or pills", 1, true), "and said")
eq(GlassPanel.Settings.SetBackground(nil), false, "SetBackground(nil): false")
loadAddon({ db = { background = 7 } })
eq(GlassPanelDB.background, "bar", "bad saved value: the default")
eq(next(GlassPanel.failures or {}), nil, "nothing failed")

done("test_background")
