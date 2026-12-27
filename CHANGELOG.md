# Changelog

## Unreleased

- Bags: opening your bags from the bar no longer goes through the addon's own code, which could make the game block an item you then used from them. The click now presses the game's own bag buttons. It works out of combat only: in a fight, use your bag key.

## v1.4.1

- Biome and Durability have their own icons: a gold one for each biome (a pine for Forest, a cactus for Desert, a snowflake for Snowy...), shown before its name on the bar and in the tooltip, a compass for the Biome block itself, and a silver anvil for Durability.
- Biome's area lists follow the latest client build: the new areas in Hyjal Summit, The Barrow Deeps and Archimonde's Fall are now matched on their own map, not by name alone.

## v1.4.0

- New: an option, off by default (asked for on CurseForge): the glass can cover only what's behind your blocks instead of the whole bar. Each group of blocks gets its own piece, which follows it as you move, hide or add blocks. Choose "Behind the blocks only" under Background in Options > AddOns > Glass Panel, or type `/gpanel background blocks`.
- Fixed: an error at login ("AddOn [AltStable] failure to load: missing") when AltStable isn't installed. Glass Panel [AltStable] now simply shows nothing until you install AltStable.

## v1.3.0

- New: Glass Panel [Performance] shows your frame rate and latency on the bar, as Titan Panel's Performance plugin does (asked for on CurseForge). Green, yellow or red tell you at a glance when something's wrong. The tooltip adds home and world latency, bandwidth, the memory all addons use and the ten addons using the most. In its options you can choose what the bar shows: frame rate, latency, the whole UI's memory, or any mix.

## v1.2.0

- New: Glass Panel [Biome] shows which of Forever's biomes you're in (Forest, Desert, Swamp, Wasteland, Snowy, Mountainous, Haunted, Cavernous), taken from the game's own area lists. A biome turns green when one of your equipped items has a bonus there, such as the Royal Seal of Eldre'Thalas's Spirit in Cavernous areas, and the tooltip lists your biome gear and whether it's active. Volcanic and Strongholds & Cities aren't shown: the game doesn't list their areas.
- Ammo: with a thrown weapon equipped, the block shows its durability (like `73/100`) instead of a count, since thrown weapons don't stack in Forever but wear down as you throw them. It turns yellow below 30% and red below 10%, and the tooltip shows the durability and any spares in your bags. With the low-ammo alert on, it warns you as the weapon wears down.
- XP+: when the game reports more rested XP than the cap (it happens), the tooltip's cap line says "over the cap" instead of a share above 100%.

## v1.1.0

- New: Glass Panel [Broker] puts other addons' LibDataBroker data sources on the bar, the way Titan Panel does: each one is a block of its own, which you move, hide and caption like the others. They're all off until you pick them under "Data brokers" in Options > AddOns > Glass Panel. Launchers (minimap-button addons) aren't listed, and neither is AltStable's while Glass Panel [AltStable] is on, since that block already shows it.

## v1.0.5

- Alts: the tooltip now shows what this character earned or spent this session, the same session as Gold's (kept across a /reload, new at each login). Alts takes Gold's place on the bar, so until now the session couldn't be seen with AltStable installed. "Reset the gold session" is in Alts' options too. A session running when you update starts again once.

## v1.0.4

- Layer is gone. Since 20 November the game no longer lets addons tell which layer you're on (Blizzard announced it would switch layering addons off, and NPCs no longer give it away), so the block could only show a question mark. If a `GlassPanelLayer` folder is still in your AddOns folder after updating, delete it (or switch "Glass Panel [Layer]" off in the AddOns list): Glass Panel ignores it and says so in chat until you do.
- Alts: since the game stopped telling addons which realm you are on (20 November), characters with no known realm could be counted as being on your side. They're now shown as unknown and left out of that total.
- Alts (the AltStable block): the bar now shows the gold of your characters on this character's faction and ruleset, the gold you can actually mail around. The tooltip shows that total and everyone's. To keep everyone's on the bar, switch on "The bar shows every character's gold" in the plugin's options. Needs AltStable v1.11.0 or later; with an older one, "this side" is this realm and faction, and characters whose realm the game no longer gives show as unknown.
- Gold: the tooltip's session now shows what you started with, what you earned or spent, the rate per hour and how long the session has run, as Titan Panel's gold plugin does. The session is kept across a /reload and starts again only when you log in. "Reset the gold session" in the plugin's options starts a new one.

## v1.0.3

- `/gpanel` (the list of commands) and `/gpanel move`'s usage line show their choices, like `on|off` and `left|center|right`, correctly: the separators were swallowed and the text came out garbled.

## v1.0.2

- Flight: the predicted times follow the current game build's flight paths (Undercity to Kargath is a few seconds shorter, for one).

## v1.0.1

- Text on Russian, Korean and Chinese clients uses the game's own font for those letters, instead of showing empty boxes.
- Layer: much more reliable. It now reads the part of an NPC's ID that actually tells layers apart (two players on one layer used to see different numbers, and a layer could count as several), waits for two NPCs to agree, notices when the game moves you to another layer, and keeps your layer inside caves and buildings. Layers seen before this version are forgotten once.
- Durability and Ammo can tell you when they run low: switch on "Alert when it runs low" in each plugin's options. You then get one message in the middle of the screen (and in chat) with the raid-warning sound when the figure turns yellow, and another when it turns red. Never during a fight: it waits until the fight is over. A repair or a restock sets it up again.
- Share: a pasted setup can't paint your chat. Block names that come from an imported setup are shown as plain text by `/gpanel list`, and while you follow Glass UI the import preview says that your glass, tint and window choices stay as Glass UI sets them.
- New plugin **Flight**: a flight timer. On a taxi the bar shows the flight master icon and the time left, from your very first flight: it's worked out from the length of the route the taxi flies (the game's own flight paths), and after you land it knows that route to the second, on every character. A flight that runs longer than predicted counts on in orange (`+0:07`). Double-click the icon to zoom it: a glass bar with the destination and the time left then appears on the screen while you fly, right under the zoomed XP+ bar; it empties as you fly, like a channelled spell (an option makes it fill up instead) (shift-drag to move it; Options > Plugin options > Flight has a preview, a scale and "Forget learned flight times"). A `/reload` mid-flight picks the flight back up. Glass Unit Frames can show the same flight on its cast bar (from Glass Panel's times); it steps aside while this one is zoomed.

## v1.0.0

- New plugin **Combat**: a combat timer. On the bar it shows crossed swords and "Out of Combat", or the fight's time. Double-click the icon to zoom it: the bar then says "In Combat" and a glass pill with the time appears on the screen, only while you're in combat, at XP+'s text size (its scale is a slider) (shift-drag to move it; Options > Plugin options > Combat has a preview to place it). The pill sits in the empty middle of the zoomed XP+ bar's top text row (so the game's red error text doesn't land on it), and floats otherwise stack so they never overlap; drop one onto the other and it snaps clear. If you use Glass Unit Frames, its portrait timer can be turned off from Combat's options ("Use this timer instead of Glass Unit Frames'").
- Window titles are gold like the stock UI's. If you follow Glass UI, the gold of the bar's captions and the window titles takes Glass UI's accent colour, live.
- Opening Glass Panel's settings from Glass UI's button no longer leaves an empty page the first time.
- The glass is now **Pearl**, the suite's look: the same depth with softer highlights. If you use Glass UI, you can switch Glass Panel to follow its theme on Glass UI's page; the glass, its tint and window choices here are then set there (and come back as you left them when you stop following).
- The RestedXP block is gone (it wasn't good enough). If you installed the alpha, delete the `GlassPanelRestedXP` folder from your AddOns folder, since an update doesn't remove it. Its saved place in your layout is kept harmlessly.
- Windows (Share, Setup, Currencies, Ammo) have a new look, **Reflective**: a smoked glass shell lit from above, with a calm reading area under the title. Options > Windows (or `/gpanel window reflective|smoked`) switches back to the earlier **Smoked** look; a window already open changes after `/reload`.
- Reagents: pick which of your class's reagents to show and in what order (powders, candles,
  runes, seeds, poisons, Ankhs, Fish Oil, Symbols), with a red 0 when you've run out. Left-click to choose.
- A liquid-glass bar across the top of the screen, with gold and clock blocks.
- XP+: a glass XP bar (with TitanPanelXPP's purple XP icon) with rested and quest XP, and a tooltip with time played, XP per hour and
  time to level. Hidden at the level cap. Left-click refreshes time played, right-click resets
  the session. An option (Options > AddOns > Glass Panel > Plugin options) hides Blizzard's own XP
  bar (and the reputation bar under it) while XP+ shows.
- XP+ zooms out of the panel: double-click its icon and it becomes a wide bar at the top centre of
  the screen (time this level and this session above it; XP per hour, time to the next level,
  turn-in quest XP and rested under it). Only the icon stays on the panel; double-click it again to
  put the bar back. Shift-drag the zoomed bar to move it; right-click it for a menu (back to the
  panel, reset session, reset position). It remembers where you left it. Its size: "Zoomed bar's
  scale" in Options > AddOns > Glass Panel > Plugin options, where "Glass behind the zoomed bar" also
  puts a pane of glass behind it, matching the panel's Clear or Smoked and tint. The zoomed bar uses
  LibGlass's clean look (thin rims, no grain).
- XP+ tooltip:
  - your rested cap, with the Well Rested Legacy talent's bonus;
  - while resting, how long until you're fully rested;
  - your XP buffs (Well Fed, Camp Benefits) with their time left;
  - when your Camp Tent can grant rest again.
- Ships LibGlass r11.
- Smoked glass: its softer shine now actually applies (it was drawn at full strength).
- Drag blocks to arrange the bar: drop next to other blocks to join their group, or on empty
  space to start a new group there. Shift-drag moves a whole group. `/gpanel move` does the same
  from the keyboard, and `/gpanel layout reset` starts over.
- The bar stops short of the minimap, buffs and other Blizzard frames at the top of the screen
  instead of covering them, and takes the full width again when they're moved out of the way.
  `/gpanel room full` keeps it full width always. Or, opt-in: "Make room in Edit Mode" (Options, or
  `/gpanel setup`) makes a GlassPanel Edit Mode layout with the minimap, buffs and damage meter just
  below the bar, after showing what it will change; "Switch back" returns to your old layout. Buffs and debuffs count by the icons actually
  shown, so on a default layout the bar reaches your buffs instead of stopping at their empty grid.
  It also makes room for Blizzard's damage meter (top left on the default layouts), unless it's
  turned off.
- Every block is its own addon, grouped under Glass Panel [Core] in the AddOns list: switch off the
  ones you don't want.
- Durability: the lowest durability among your equipped items, coloured, with the repair cost;
  the tooltip lists damaged items.
- Bags: used and total bag slots, coloured as they fill; quivers and soul bags listed apart.
  Left-click opens or closes your bags.
- Ammo (hunters, warriors and rogues): the arrows, bullets or thrown weapons you have left, chosen
  from your ranged weapon. Yellow when low and red when critical; left-click to set when, for your
  class. A red `!` means you have no ammo equipped, or the wrong kind for the weapon.
- Gold captions before values, Titan-style ("Bags: 45/74"). `/gpanel labels on|off`, or
  `/gpanel label <id> on|off|default` for one block.
- PvP: whether you're flagged, with the countdown before the flag drops (type /pvp to toggle it).
- Guild: your guild's name and its members online out of the total, with who's online (level, class colour, zone, AFK/DND)
  in the tooltip. Left-click opens the guild panel. Hidden when you're not in a guild.
- Professions: an icon and your skill level for each primary profession, coloured by how close it is to
  the cap; the tooltip adds Cooking, First Aid and Fishing. Left-click (out of combat) opens a small
  palette: click a profession to open it.
- Role: your group role with its icon, while you're in a group. Left-click to set Tank, Healer,
  Damage or No Role.
- Layer: which layer of the realm you're on, detected from the NPCs you target or mouse over
  (nameplates confirm a known layer), numbered per zone and per realm. Left-click forgets the
  layers seen in your zone.
- Currencies: pick which currencies to show and in what order (Tarnished Undermine Reals, Honor
  Points, Merchant's Favor and the rest), each with its icon and amount; left-click to choose.
- GearScore: your GearScore, coloured along the item-quality ramp (its bracket in the tooltip), and your average item level; the tooltip
  breaks it down by slot.
- AltStable (needs the AltStable addon): the gold of all your characters that AltStable knows,
  with each character's level and gold in the tooltip, grouped by realm. Left-click opens
  AltStable's sheet. An option counts only this realm and faction. While it shows, the Gold block
  is hidden (your gold is in its total); it says so once, and showing Gold again keeps it.
- Warlock (warlocks only): your soul shards, yellow when few and red at none, with a mark for a
  Healthstone and a Soulstone in your bags; the tooltip names them and counts down their cooldowns.
- Options panel under Game Menu > Options > AddOns > Glass Panel (`/gpanel options`): show the bar,
  captions, font and width, reset the layout, and for each plugin whether it's shown and shows its
  caption and icon (`/gpanel icon <id> on|off` too).
- Share your setup between accounts: Export gives one string with your layout and settings to copy
  (Ctrl+C); paste it into Import on the other account and it's applied at once. From the options
  panel, or `/gpanel export` and `/gpanel import`.
- `/gpanel` lists, shows and hides blocks.
- Other addons can add blocks with `GlassPanel.RegisterBlock`.
- The glass look now comes from LibGlass, a small library shared by the Glass addons, included in
  the download. Nothing changes on screen.
- The bar's glass can be clear (as before) or smoked, and neutral or tinted in your class colour:
  Options > AddOns > Glass Panel > Bar, or `/gpanel glass clear|smoked` and
  `/gpanel tint neutral|class`. Applied at once, and part of a shared setup.
