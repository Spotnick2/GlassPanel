# Writing a GlassPanel block

A block is one item on the bar: an optional icon, a line of text, an optional tooltip and click.
Every block is a plugin: an addon of its own under `Plugins\<Name>\` that registers blocks
through the API below. That includes GlassPanel's own blocks (XP+, Gold, Clock), so a user can
switch any of them off in the AddOns list. Third-party plugins use the same API.

## A plugin addon

```
Plugins\GearScore\GlassPanelGearScore.toc
Plugins\GearScore\GearScore.lua
```

```
## Interface: 16001
## Title: |cff7fd4ffGlass|r Panel |cFF0099FF[GearScore]|r
## Notes: ...
## Author: Spotnick
## Version: @project-version@
## Group: GlassPanel
## IconTexture: Interface\Icons\INV_Misc_Gem_Variety_01
## Dependencies: GlassPanel
## SavedVariables: GlassPanelGearScoreDB

GearScore.lua
```

`## Group: GlassPanel`, the `Glass Panel [X]` title and the core's icon nest it under
`Glass Panel [Core]` in the AddOns list (the AtlasLoot Forever style). The folder is deployed and
packaged under the TOC's name (`GlassPanelGearScore`, AltStable's naming); add its
`move-folders` line to `.pkgmeta` (`tests/test_toc.lua` checks). Every Lua file starts with
`GlassPanel = GlassPanel or {}`.

`## Dependencies: GlassPanel` guarantees `GlassPanel.RegisterBlock` exists when the plugin's
files run. Registering before or after the bar is built both work: an early block is attached
when the bar builds. A plugin keeps its own SavedVariables. The core stores only whether a block
is hidden.

A plugin that shows another addon's data names it in `## OptionalDeps: AltStable` (so it loads
after it), never in `## Dependencies`: a missing required addon is an error at login. Without that
addon it returns before registering a block and says nothing. It reads the addon only through that addon's public API (`Plugins\AltStable`).

## The contract

```lua
GlassPanel.RegisterBlock({
    id       = "gearscore",            -- required, unique; also the /gpanel show|hide name
    label    = "GearScore",            -- the gold caption "GearScore: " and /gpanel list (default: id)
    showLabel = true,                  -- false: no caption by default (the user can still turn it on)
    caption  = function(block) end,    -- a caption that changes ("Olympus: " for Guild); nil/"" = label
    icon     = 132627,                 -- file ID or path; optional. Or function(block) -> texture, coords?
                                       -- asked on every repaint (an icon that changes, #179): nil = no icon
                                       -- right now (no room taken); coords { l, r, t, b }, else the stock trim
    replaces = "gold",                 -- another block's id: hidden while yours is loaded and shown (said
                                       -- once in chat), until the player shows it again
    side     = "left",                 -- default lane: "left", "center" or "right" (users drag it anywhere)
    order    = 60,                     -- in the default lane, lower sits nearer the bar's end (default 100)
    events   = { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" },
    unitEvents = { UNIT_FACTION = "player" },  -- an every-unit event, for one unit only
    interval = nil,                    -- seconds (>= 1), or function(block) -> seconds, for data with no event
    onInit   = function(block) end,    -- once, at registration (before your SavedVariables load!)
    onEvent  = function(block, event, ...) end,  -- every event, immediately: update state here
    text     = function(block) return "GS: 2057" end,  -- plain string, or nil/"" for no space
    tooltip  = function(block, tt) tt:AddLine("GearScore") end,  -- tt is GameTooltip
    onEnter  = function(block, frame) return false end,  -- optional (#179): return true when you drew the
                                       -- hover yourself (no tooltip of ours then, none redrawn,
                                       -- and the GameTooltip isn't hidden on leave: yours to close)
    onLeave  = function(block, frame) end,       -- optional: the mouse left the block
    onClick  = function(block, mouseButton) end,
    onDoubleClick = function(block, mouseButton) end,  -- optional: the second click of a double-click comes here
                                       -- instead of onClick (any button; the first still goes to onClick)
    onShown  = function(block, visible) end,     -- appeared on / left the screen (hide, empty text, bar toggle)
    options  = {                                 -- on/off settings of your own, shown as checkboxes under
        { label = "Hide Blizzard's XP bar",      -- "Plugin options" in Options > AddOns > Glass Panel
          note  = "Only while XP+ shows.",       -- optional grey line under it
          get   = function() return MyDB.hide end,
          set   = function(on) MyDB.hide = on end },  -- store it in YOUR SavedVariables
        { label = "Choose currencies...",        -- or a button: run() is called on click
          run   = function() MyWindow:Show() end },
        { label = "Scale",                       -- or a slider: get() -> number, set(number) rounded to step
          min = 0.5, max = 2, step = 0.05,       -- (default 0.05) and clamped; fmt shows the value
          fmt = "%.2f",                          -- (default "%.2f"); opening the panel never calls set()
          get = function() return MyDB.scale or 1 end,
          set = function(v) MyDB.scale = v end },
    },
})
```

A block that draws more than text (the XP bar, `Plugins\XP\XP.lua`) adds:

```lua
    width = 360,                            -- fixed width in px; "" text then still shows the block, nil hides it
                                            -- or function(block) -> px or nil, asked on every repaint: nil sizes
                                            -- the block to its content (XP+ zoomed: its icon alone; with the icon
                                            -- turned off, empty text shows the label instead, so it never vanishes)
    build = function(block) end,            -- once, when block.widget exists: create your own frames on it
    paint = function(block) end,            -- after every repaint while its text is valid and non-nil and it's on screen
```

`onInit` runs when you call `RegisterBlock`, which is usually while your files load, **before**
your own SavedVariables exist. Read them in your own `ADDON_LOADED` handler (filtered on your
addon's name), then call `GlassPanel.Refresh(id)`.

`RegisterBlock` returns the block (the table you passed, with fields added) or `nil` after
printing why it refused.

A plugin with options but no block to carry them (`Plugins\Broker`, #179: its blocks exist only once
the player picks brokers) registers them on their own:
`GlassPanel.RegisterOptions({ id = "broker", label = "Data brokers", options = { ... } })`, the same
`options` list as a block's, listed under "Plugin options" after the blocks'. It returns the table, or
`nil` after printing why it refused. Additive: `API_VERSION` is unchanged. `GlassPanel.Refresh(id)` repaints a block on the next frame when its
data changed without an event. `GlassPanel.API_VERSION` is `1`.

## Rules the engine enforces

- **Events belong to the engine.** List them in `events` and don't create a frame to listen.
  Each event runs `onEvent` right away, and the block repaints **once** on the next rendered
  frame, however many events arrived. Keep `text` cheap and free of side effects: it may run on
  any frame.
- **An event name the client doesn't know is reported, not fatal.** `/gpanel failures` lists it
  and the block still paints.
- **Every callback runs under `pcall`.** Every failure is recorded in `/gpanel failures`, and
  a failing `text` also shows a red `error` mark on the bar. The rest of the bar keeps working.
- **`text` must return a plain string.** A secret value is refused at the boundary, because the
  bar measures text width and does arithmetic on it. Test reads with `GlassPanel.API.IsSecret`
  and return a label like `"hidden"` instead. `GetMoney` has been measured secret on a PvP
  realm, so assume any number may be.
- **Blocks are not secure.** A click can't cast, use an item or target anything in combat. Open
  a window, print, or toggle state instead.

## Helpers

`GlassPanel.API`: `Print`, `IsSecret`, `Plain`, `CoinText(copper)` (coin icons, `nil` for a secret),
`RegisterEvent(frame, name, owner)` for the rare plugin that must own a frame, and `Fail(key, err)`
to record into `/gpanel failures`, and `Suppressor(globalName)` to hide a Blizzard frame your block
replaces while it's on screen (`s.Want(visible)` from `onShown`, `s.Sync()` when a load-on-demand
Blizzard addon loads). It only shows the frame again if it hid it. Use it only for plain frames
Blizzard doesn't show again itself.

For a frame Blizzard manages (Edit Mode, or one it shows and hides itself), use
`SystemHider(globalName)`: `h.Set(true)` hides it by reparenting to a hidden frame, never `Hide()`,
on a timer, after combat if protected, gives it back while Edit Mode is open (hidden again when it
closes), and undoes Blizzard putting it back; `h.Set(false)` gives it back to its last parent; `h.IsHidden()`. Drive it from `onShown`, as
XP+ does. **Pick the frame with care:** a frame whose children call its methods through
`GetParent()` breaks when reparented (XP+ hides `StatusTrackingBarManager`, not the Edit Mode
container under it, which broke Edit Mode that way). `Button(parent, text, width, onClick)` makes a
standard push button, and `Window(name, width, height)` a glass dialog like GlassPanel's own
(the player's window glass, reflective or smoked; Escape closes it, `win.title` / `win.hint`; anchor your content below `win.hint`).

`Plain(v)` returns `v`, or `nil` when it's secret: use it at every read before comparing or doing
arithmetic.

`LevelAlert(owner, enabled)` (#130) makes a one-time alert for a readout that runs low. Call
`a.Set(level, message)` after each fresh reading, with level `0` fine, `1` low (yellow) or `2`
critical (red), or `nil` when the reading is unknown or unsure (ignored). It speaks once per crossing
(centre-screen text, a chat line and the raid-warning sound) when the level gets worse than the worst
one it said since the level last improved, so a repair or a restock arms it again. The session's first
reading is the baseline, nothing is said in combat (a crossing then is said when the fight ends, if
it's still worse), and while `enabled()` (your own option) isn't `true` it follows quietly.
`a.Reset()` makes the next reading a new baseline (Ammo's new thresholds or another weapon). Durability
and Ammo use it. Additive: `API_VERSION` is unchanged.

`ItemLoader(owner, onLoaded)` (#74) loads item data the client doesn't have yet (a name, a level, an
item class). `l.Request(id)` asks once, only while `C_Item.IsItemDataCachedByID` says it isn't cached,
and never again once the client answered, loaded or failed: a request that's answered without the data
would otherwise loop. Pass `l.Request(id, true)` to ask even though the client says it's cached (the
data was missing anyway). `onLoaded(id, success)` runs for each answer (`success` is `false` for a failed
load, `nil` when unreadable), under pcall, recorded as `<owner>:itemload`; refresh your block from it.
`l.State(id)` is `"pending"`, `"failed"`, `"loaded"` or `nil` (never asked), and `l.Reset()` forgets
every id (GearScore's new gear). The load events fire for every item the client loads, so the loader
listens only while one of its ids is pending. GearScore, Reagents and Ammo use it. Additive:
`API_VERSION` is unchanged.

`Picker(spec)` (#74) is the chooser window for a block that shows the entries the player picks, in
their order (Currencies, Reagents): a checkbox per entry, Up/Down on the shown ones. `spec` holds the
window's global `name`, its `title`, `hint` and `empty` texts, and five functions: `items()` (the
entries offered, each `{ id = ..., ... }`, listed in that order when not picked), `picks(items)` (the
saved order, as ids), `resolve(id)` (the entry for a saved id `items()` doesn't hold, or `nil` when the
client can't resolve it right now: it's kept at the end of the saved order, untouched), `save(order)`
and `label(entry)` (a row's text). `ordered = false` (#179) leaves out Up/Down, for picks whose order
means nothing (each a block of its own). It returns `Open()`, `Refresh()`, `RefreshSoon()` (once per frame,
and only while the window is shown: call it from your events), `Window()` and `rows`. Additive:
`API_VERSION` is unchanged.

`GlassPanel.Glass` is the material (`Apply`, `Bar`, `Font`, …) for a block that draws more than
text, such as the XP bar. It's GlassPanel's instance of the embedded library LibGlass-1.0
(github.com/Spotnick2/LibGlass; its `CLAUDE.md` is the contract and `docs/GLASS-MATERIAL.md` the
write-up). `Glass.MEDIA` names only the library's own textures: ship your own art under your own
path.

`GlassPanel.CleanGlass()` returns a second instance with LibGlass r6's clean preset (thin rims, no
grain, softer bars), made once, or `nil` when the loaded library is older: fall back to
`GlassPanel.Glass`. Presets are construction settings, so build surfaces with it but keep text on
`GlassPanel.Glass` (the player's font setting). `GlassPanel.API.MatchPanelGlass(g, glass)` paints
your own surface (`glass.Apply(...)`) like the bar, Clear or Smoked, Neutral or Class colour, now and
whenever the player changes them; pass the instance that built it (nil: `GlassPanel.Glass`).

**The top edge (#97).** `GlassPanel.EdgeState()` returns `{ top = n }` (UIParent units down from the
screen's top to the lowest bottom of what GlassPanel occupies there: 0 for nothing, the bar's height
for the bar alone), or nil before the first measure; EventRegistry `"GlassPanel.EdgeChanged"` carries
`(top)`, at the first measure and then out of combat when it moves more than half a unit (a change in
combat at `PLAYER_REGEN_ENABLED`). A block with a frame of its own at the top of the screen registers
it with `GlassPanel.API.TrackTopEdge(frame)` (once; it counts while visible and with its top within 40
units of the screen's top or of the bar's bottom) and calls `GlassPanel.API.UpdateTopEdge()` after
moving or rescaling it. Additive: `API_VERSION` is unchanged.

**Floats (#108).** A zoomed block that floats on the screen registers with
`GlassPanel.API.RegisterFloat(frame, { order = n, placed = function, place = function })` so that floats
never overlap: `placed()` says whether the player saved a spot, `place()` puts the frame where it
belongs (an unplaced one at `API.FloatDefaultY(frame)`, a slot stacked under the shown unplaced floats of
lower `order`). Call `API.PlaceFloats()` after the float shows or hides, and `API.SnapFloat(frame)` after
a drop and before saving its spot (it moves the frame clear of another float). A saved spot is never
moved by the core. RegisterFloat also tracks the frame for the top-edge announcement. Additive.

**The money session (#160).** `GlassPanel.API.MoneySession()` returns this character's gold session as a
fresh table, `{ start, at, now, delta, elapsed }` (copper at its start, server time it started, copper now,
`now - start` (negative: spent), seconds since, or nil when the server time can't be read), or nil while
there's none: before the first plain `GetMoney`, or while the money is hidden. It's kept across a
`/reload` and starts again at each login. `GlassPanel.API.ResetMoneySession()` starts it again now and
returns true, or false when the money can't be read (it then starts at the next plain read). Gold and
Alts both show it. Additive: `API_VERSION` is unchanged.
