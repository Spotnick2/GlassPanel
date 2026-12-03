"""Generate Plugins/Biome/Data.lua from the client's own tables (#186).

A Forever "biome" is an AreaGroup: the RequiredAreasID of a biome item's equip
spell (SpellCastingRequirements). This reads the newest saved build of each
table in C:\\Projects\\WoW\\References\\Forever\\db (fetch a new build first with
References\\Tools\\Wago\\wago.py get SpellCastingRequirements AreaGroupMember
AreaTable Map ItemEffect ItemXItemEffect: all six must be from one build) and
writes:

  - each biome's area ids (names come from C_Map.GetAreaInfo in game, in the
    client's locale, so no name is shipped);
  - each equippable item whose on-equip spell needs one of those groups.

Run from the repo root:  python Tools\\biome_data.py
"""
import csv
import glob
import os
import re
import sys
from collections import defaultdict

DB = os.environ.get("FOREVER_DB", r"C:\Projects\WoW\References\Forever\db")
OUT = os.path.join("Plugins", "Biome", "Data.lua")

# The biomes, by the AreaGroup their items require (1.60.1.71139). The group
# ids are the client's; the key and the names are ours (the item texts' words).
BIOMES = [
    ("FOREST", 9161, "Forest & Grassland", "Forest"),
    ("DESERT", 9097, "Desert", "Desert"),
    ("SWAMP", 9162, "Swamp", "Swamp"),
    ("WASTELAND", 9163, "Wasteland", "Wasteland"),
    ("SNOWY", 9164, "Snowy", "Snowy"),
    ("MOUNTAIN", 9165, "Mountainous", "Mountain"),
    ("HAUNTED", 9202, "Haunted", "Haunted"),
    ("CAVERN", 9324, "Cavernous & Underground", "Cavern"),
]

ON_EQUIP = "1"   # ItemEffect.TriggerType


BUILD_RE = re.compile(r"-(\d+\.\d+\.\d+\.\d+)\.csv$")
TABLES = ["spellcastingrequirements", "areagroupmember", "areatable", "map", "itemeffect", "itemxitemeffect"]


def build_of(path):
    return BUILD_RE.search(path).group(1)


def newest(table):
    files = glob.glob(os.path.join(DB, f"forever-{table}-*.csv"))
    if not files:
        sys.exit(f"no {table} table in {DB}")
    return max(files, key=lambda p: tuple(int(x) for x in build_of(p).split(".")))


def inputs():
    """The newest export of each table, all from ONE build: a partial refresh
    (one table left at an older build) refuses instead of mixing builds."""
    paths = {t: newest(t) for t in TABLES}
    builds = {build_of(p) for p in paths.values()}
    if len(builds) > 1:
        sys.exit("the tables are from different builds; get them all at one build:\n  "
                 + "\n  ".join(os.path.basename(p) for p in paths.values()))
    data = {}
    for t, p in paths.items():
        with open(p, encoding="utf-8", newline="") as f:
            data[t] = list(csv.DictReader(f))
    return builds.pop(), paths, data


def main():
    build, paths, t = inputs()
    req, mem, eff, x = t["spellcastingrequirements"], t["areagroupmember"], t["itemeffect"], t["itemxitemeffect"]
    area_rows = {int(r["ID"]): r for r in t["areatable"]}

    group_of = {g: key for key, g, _, _ in BIOMES}
    areas = defaultdict(list)
    for r in mem:
        g = int(r["AreaGroupID"])
        if g in group_of:
            a = int(r["AreaID"])
            if a not in areas[g]:
                areas[g].append(a)

    # Shared names (#186 review): a dungeon and its outdoor entrance share a
    # name (Gnomeregan 721 / 133), so the game matches name AND map: the area's
    # ContinentID against GetInstanceInfo's instanceID. An area is "unsure"
    # when another area with its name on the same map isn't in one of its
    # biomes, even through its zone (the area's parents). An area with no
    # AreaTable row (not exported yet) matches by name alone.
    def groups_of(a):
        out, seen = set(), set()
        while a and a not in seen:
            seen.add(a)
            out |= member.get(a, set())
            a = int(area_rows[a]["ParentAreaID"]) if a in area_rows else 0
        return out
    member = defaultdict(set)
    for r in mem:
        member[int(r["AreaID"])].add(int(r["AreaGroupID"]))
    by_name_map = defaultdict(list)
    for a, r in area_rows.items():
        by_name_map[(r["AreaName_lang"], r["ContinentID"])].append(a)
    area_map, unsure = {}, set()
    for g, ids in areas.items():
        for a in ids:
            r = area_rows.get(a)
            if not r:
                continue
            area_map[a] = int(r["ContinentID"])
            for o in by_name_map[(r["AreaName_lang"], r["ContinentID"])]:
                if o != a and g not in groups_of(o):
                    unsure.add(a)

    # The instance maps that name a biome area as theirs (Map.AreaTableID, #187
    # review): Blackrock Depths' area 1584 sits on map 0, but its instance is
    # map 230 (where a newer row, 17803, shares the name outside Cavernous).
    # The Map table's own link is authoritative for that map: never unsure.
    instance = defaultdict(list)
    members = {a for ids in areas.values() for a in ids}
    for r in t["map"]:
        a, m = int(r["AreaTableID"]), int(r["ID"])
        if a in members and m != area_map.get(a):
            instance[a].append(m)

    spell_group = {}
    for r in req:
        g = int(r["RequiredAreasID"])
        if g in group_of:
            spell_group[int(r["SpellID"])] = g

    effects = {r["ID"]: r for r in eff}
    items = defaultdict(set)
    for r in x:
        e = effects.get(r["ItemEffectID"])
        if not e or e["TriggerType"] != ON_EQUIP:
            continue
        s = int(e["SpellID"])
        if s in spell_group:
            items[int(r["ItemID"])].add((group_of[spell_group[s]], s))

    out = []
    out.append("-- Plugins/Biome/Data.lua: GENERATED by Tools/biome_data.py from the client's")
    out.append(f"-- tables at {build} ({', '.join(TABLES)}). Don't edit by hand: run it again.")
    out.append("-- A biome is the AreaGroup its items' equip spells require")
    out.append("-- (SpellCastingRequirements.RequiredAreasID). Area names come from")
    out.append("-- C_Map.GetAreaInfo in game; an area is matched on its name and its map.")
    out.append("")
    out.append("GlassPanel = GlassPanel or {}")
    out.append("")
    out.append("GlassPanel.BiomeData = {")
    out.append(f'    build = "{build}",')
    out.append("    biomes = {")
    for key, g, name, short in BIOMES:
        ids = sorted(areas[g])
        if not ids:
            sys.exit(f"AreaGroup {g} ({name}) has no members: the biome moved?")
        out.append(f'        {{ key = "{key}", group = {g}, name = "{name}", short = "{short}",')
        line = "          areas = { "
        chunks = []
        for i in range(0, len(ids), 12):
            chunks.append(", ".join(str(a) for a in ids[i:i + 12]))
        out.append(line + (",\n                    ".join(chunks)) + " } },")
    out.append("    },")
    out.append("    -- areaID = its map (AreaTable.ContinentID); an area missing here matches by name alone.")
    out.append("    map = {")
    ids = sorted(area_map)
    for i in range(0, len(ids), 8):
        out.append("        " + " ".join(f"[{a}] = {area_map[a]}," for a in ids[i:i + 8]))
    out.append("    },")
    out.append("    -- areaID = { instance map ids } whose Map.AreaTableID is that area (matched as sure).")
    out.append("    instance = { " + " ".join(
        f"[{a}] = {{ {', '.join(str(m) for m in sorted(instance[a]))} }}," for a in sorted(instance)) + " },")
    out.append("    -- Areas whose name is shared on their map with an area outside one of their biomes.")
    out.append("    unsure = { " + " ".join(f"[{a}] = true," for a in sorted(unsure)) + " },")
    out.append("    -- itemID = { biome key, spell id }: an on-equip spell that needs the biome.")
    out.append("    items = {")
    for item in sorted(items):
        for key, s in sorted(items[item]):
            out.append(f'        [{item}] = {{ "{key}", {s} }},')
            break   # one biome per item (none has two)
        if len(items[item]) > 1:
            sys.exit(f"item {item} needs several biomes: {sorted(items[item])}")
    out.append("    },")
    out.append("}")
    out.append("")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print(f"wrote {OUT} from {build}: {sum(len(v) for v in areas.values())} areas, {len(items)} items, "
          f"{len(area_map)} with a map, instance maps {dict(sorted(instance.items()))}, unsure {sorted(unsure)}")


if __name__ == "__main__":
    main()
