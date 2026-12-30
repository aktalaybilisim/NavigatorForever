"""Writes ns.DUNGEON_MAPS and ns.BOSS_PINS in NavigatorForever/Data.lua: Blizzard's own drawings of the old dungeons and
raids (Interface/WorldMap/<dungeon>/<name>1 to 12, which the client still holds), and where the bosses stand on them.

Everything comes from the game's own files, through wago.tools:
- UiMap, UiMapGroupMember, UiMapArtTile, UiMapAssignment of Retail: the floors, their names and files, and the WMO groups
  (rooms) of each floor; WMOAreaTable of WoW Forever and Classic Era: the names of those rooms, which is what the game
  calls the place the player stands in,
- DungeonEncounter of WoW Forever: the encounter ids and names,
- JournalEncounter of Retail and of Mists Classic: the places, for the same encounter id, else for the same name
  (Mists Classic still has the bosses of the dungeons that were remade later).
What neither table has stands in BY_HAND: the middle of the skull Blizzard drew in that boss's room, in pixels of the
1002 x 668 drawing, or the middle of the room where he drew none (guides that agree say which room it is). A boss whose
room is not certain is left out; one who stands in one of several known places gets each of them, as "maybe".
A skull without a boss of ours is no proof: where a dungeon was remade, the drawing shows the later bosses.
tools/test/boss_pins.lua fails when a boss has no place here and no reason there.

Usage:
    python tools/build_dungeon_maps.py
"""
import collections
import os
import re

from fetch_map_data import ROOT, fetch_csv, lua_str

OUT_PATH = os.path.join(ROOT, "NavigatorForever", "Data.lua")
BEGIN = "-- DUNGEON_MAPS: written by tools/build_dungeon_maps.py, do not edit by hand"
END = "-- DUNGEON_MAPS end"

FOREVER, RETAIL, MISTS = "1.60.1.71542", "12.1.7.71586", "5.5.4.71317"
ROOM_BUILDS = ("1.60.1.71309", "1.15.9.71313")
WIDTH, HEIGHT = 1002, 668

INSTANCES = {
    389: "Ragefire Chasm", 36: "The Deadmines", 43: "Wailing Caverns", 33: "Shadowfang Keep", 48: "Blackfathom Deeps",
    34: "The Stockade", 90: "Gnomeregan", 47: "Razorfen Kraul", 189: "Scarlet Monastery", 129: "Razorfen Downs",
    70: "Uldaman", 209: "Zul'Farrak", 349: "Maraudon", 109: "The Temple of Atal'Hakkar", 230: "Blackrock Depths",
    229: "Blackrock Spire", 429: "Dire Maul", 329: "Stratholme", 289: "Scholomance", 249: "Onyxia's Lair",
    409: "Molten Core", 469: "Blackwing Lair", 509: "Ruins of Ahn'Qiraj", 531: "Temple of Ahn'Qiraj", 533: "Naxxramas",
}
# Dungeons where Retail's rows are for the same rooms as the old ones, so that a boss of the same name stands there too
RETAIL_NAMES = {36, 329}

# A drawing of the old dungeon that no table names any more: instance -> [(first file, name, rooms)]. The rooms are read
# from the drawing.
FLOORS_BY_HAND = {
    229: [(447734, "Blackrock Stadium", ["Hall of Blackhand", "Blackrock Stadium", "The Furnace", "Spire Throne"])],
}
# The tables name two floors after what they became in a later Scholomance; the names on the drawings
NAMES_BY_HAND = {5332448: "Headmaster's Study", 5332460: "Barov Family Vault"}
# Classic Era does not hold these files (it has the drawings of the later Scholomance only)
FOREVER_ONLY = {289}
# The floor behind the entrance, where it is not the first one
ENTRANCE = {533: 252514}
# The 12 files of a drawing, from the first one: 1, 10, 11, 12, 2, 3 ... in the order of their names
TILE_ORDER = (0, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2, 3)

# One place for several bosses, or another name than the encounter's: encounter id -> (encounter id or 0, name[, NPC id])
TOGETHER = {
    2742: [(0, "Sneed's Shredder"), (2742, "Sneed")],
    548: [(0, "Baelog"), (0, 'Eric "The Swift"'), (0, "Olaf")],
    598: [(598, "Nekrum Gutchewer"), (599, "Shadowpriest Sezz'ziz")],
    715: [(0, "Emperor Vek'lor"), (0, "Emperor Vek'nilash")],
    717: [(717, "C'Thun")],
    2790: [(2789, "Princess Moira Bronzebeard"), (2790, "Emperor Dagran Thaurissan")],
    3584: [(3584, "Shade of Eranikus", 5709)],
    3589: [(3589, "Jammal'an the Prophet"), (0, "Ogom the Wretched")],
}

# (instance, first file of the drawing) -> (x, y, bosses[, "foreverOnly", "eraOnly" or "maybe"]) in pixels
BY_HAND = {
    # The other two skulls of this drawing are later ones: (694, 432) is where 4.0.3a moved Oggleflint, (540, 196) is Dark
    # Shaman Koranthal. Bazzalan's own skull is in the drawing of 4.4.2 (the same files); Oggleflint is in the side cave.
    (389, 449736): [(409, 384, [(2733, "Taragaman the Hungerer")]), (344, 544, [(2734, "Jergosh the Invoker")]),
                    (418, 577, [(2735, "Bazzalan")]), (566, 256, [(2732, "Oggleflint")])],
    (33, 448226): [(669, 481, [(2748, "Rethilgore")])],
    # The kitchen, between the courtyard and the dining hall
    (33, 448238): [(478, 180, [(2749, "Razorclaw the Butcher")])],
    (33, 448262): [(545, 357, [(2753, "Fenrus the Devourer")])],
    (33, 448286): [(562, 417, [(2754, "Wolf Master Nandos")]), (684, 222, [(2755, "Archmage Arugal")])],
    (33, 448298): [(599, 551, [(2752, "Odo the Blindwatcher")])],
    # Targorr is in one of four cells, Dextren Ward and Bazil Thredd in one of the three at the end of their corridor
    (34, 455959): [(785, 304, [(2758, "Hamhock")]), (693, 205, [(2757, "Kam Deepfury")])]
                  + [(x, y, [(2756, "Targorr the Dread")], "maybe") for x, y in ((501, 141), (449, 301), (554, 360), (313, 278))]
                  + [(x, y, [(2760, "Bazil Thredd")], "maybe") for x, y in ((824, 232), (857, 344), (747, 379))]
                  + [(x, y, [(2759, "Dextren Ward")], "maybe") for x, y in ((257, 104), (142, 139), (178, 251))],
    # From the dead end of the forked tunnel behind Gelihast to the shore where the first cultists are
    (48, 447590): [(x, y, [(2913, "Lorgus Jett")], "maybe") for x, y in ((440, 158), (325, 452))],
    # WoW Forever closed the first way to the left and moved Roogug to the platform before the long bridge. On Classic Era
    # he is in the yard that way leads to.
    (47, 448106): [(440, 376, [(2773, "Roogug")], "foreverOnly"), (648, 288, [(2773, "Roogug")], "eraOnly")],
    # Where Belnistrasz holds his ritual: Plaguemaw comes there at the end of it
    (129, 448094): [(466, 153, [(2781, "Plaguemaw the Rotting")])]
                   # A rare, on the outer round of the Spiral of Thorns
                   + [(x, y, [(2783, "Ragglesnout")], "maybe") for x, y in ((366, 380), (462, 332), (522, 455))],
    (189, 449760): [(723, 397, [(444, "Interrogator Vishas")]), (244, 374, [(2779, "Bloodmage Thalnos")])],
    (189, 449772): [(295, 562, [(446, "Houndmaster Loksey")]), (836, 496, [(447, "Arcanist Doan")])],
    (189, 449784): [(788, 71, [(448, "Herod")])],
    (189, 449796): [(556, 166, [(449, "High Inquisitor Fairbanks")]), (491, 184, [(0, "Scarlet Commander Mograine")]),
                    (493, 110, [(450, "High Inquisitor Whitemane")])],
    (109, 452514): [(500, 579, [(0, "Wardens of the Dream")])],
    (229, 447722): [(367, 255, [(0, "Solakar Flamewreath")])],
    (229, 447734): [(488, 169, [(0, "Gyth"), (3063, "Warchief Rend Blackhand")]), (645, 208, [(3068, "The Beast")]),
                    (350, 332, [(3069, "General Drakkisath")])],
    (289, 5332436): [(497, 68, [(2805, "Kirtonos the Herald")]), (505, 505, [(2809, "Marduk Blackpool"), (2813, "Vectus")])],
    (289, 5332448): [(543, 96, [(2804, "Jandice Barov")]), (317, 430, [(2811, "Rattlegore")]),
                     (725, 147, [(2808, "Lorekeeper Polkelt")]), (890, 305, [(2802, "Doctor Theolen Krastinov")]),
                     (728, 469, [(2803, "Instructor Malicia")]), (725, 308, [(2801, "Darkmaster Gandling")])],
    (289, 5332460): [(674, 100, [(2806, "Lady Illucia Barov")]), (794, 198, [(2807, "Lord Alexei Barov")]),
                     (676, 322, [(2812, "The Ravenian")]), (405, 540, [(2810, "Ras Frostwhisper")])],
}


def norm(name: str) -> str:
    return re.sub(r"[^a-z]", "", name.lower())


def journal(build: str):
    """[(instance, encounter id, name, x, y, first file of the drawing)]"""
    art = {r["UiMapID"]: r["UiMapArtID"] for r in fetch_csv("UiMapXMapArt", build) if r["PhaseID"] == "0"}
    first = {r["UiMapArtID"]: int(r["FileDataID"]) for r in fetch_csv("UiMapArtTile", build)
             if r["RowIndex"] == r["ColIndex"] == r["LayerIndex"] == "0"}
    inst = {r["ID"]: int(r["MapID"]) for r in fetch_csv("JournalInstance", build)}
    out = []
    for r in fetch_csv("JournalEncounter", build):
        file, x, y = first.get(art.get(r["UiMapID"])), float(r["Map_0"]), float(r["Map_1"])
        if file and (x > 0 or y > 0) and r["JournalInstanceID"] in inst:
            out.append((inst[r["JournalInstanceID"]], int(r["DungeonEncounterID"]), r["Name_lang"], x, y, file))
    return out


def dungeon_floors():
    """instance -> [(first file, floor name, rooms, {tile: file} of the files out of order)]"""
    tiles = collections.defaultdict(dict)
    for r in fetch_csv("UiMapArtTile", RETAIL):
        if r["LayerIndex"] == "0":
            tiles[r["UiMapArtID"]][int(r["RowIndex"]) * 4 + int(r["ColIndex"])] = int(r["FileDataID"])
    art = {r["UiMapID"]: r["UiMapArtID"] for r in fetch_csv("UiMapXMapArt", RETAIL) if r["PhaseID"] == "0"}
    floor = {r["UiMapID"]: (int(r["FloorIndex"]), r["Name_lang"].strip()) for r in fetch_csv("UiMapGroupMember", RETAIL)}
    maps, groups = collections.defaultdict(set), collections.defaultdict(set)
    for build in (RETAIL, MISTS):
        for r in fetch_csv("UiMapAssignment", build):
            inst = int(r["MapID"])
            if inst in INSTANCES and (build == RETAIL or r["UiMapID"] in maps[inst]):
                maps[inst].add(r["UiMapID"])
                if int(r["WMOGroupID"]) > 0:
                    groups[r["WMOGroupID"]].add((inst, r["UiMapID"]))

    # How many groups (parts of the building) of each name lie on each floor
    rooms = collections.defaultdict(lambda: collections.defaultdict(set))
    for build in ROOM_BUILDS:
        for r in fetch_csv("WMOAreaTable", build):
            for inst, uimap in groups.get(r["WMOGroupID"], ()):
                if r["AreaName_lang"].strip():
                    rooms[(inst, r["AreaName_lang"].strip())][uimap].add(r["WMOGroupID"])

    out = {}
    for inst, title in INSTANCES.items():
        by_hand = FLOORS_BY_HAND.get(inst, [])
        taken = {room for f in by_hand for room in f[2]}
        found = []
        uimaps = [u for u in maps[inst] if len(tiles.get(art.get(u), {})) == 12]
        if any(u in floor for u in uimaps):
            uimaps = [u for u in uimaps if u in floor]  # Dire Maul: the map of the whole is Gordok Commons once more
        for u in sorted(uimaps, key=lambda u: floor.get(u, (0, ""))):
            t = tiles[art[u]]
            name = NAMES_BY_HAND.get(t[0]) or floor.get(u, (0, title))[1]
            # A name says the floor when nearly all of its parts are there (half of them for the floor's own name). The
            # others leave the floor as it was. A part can lie on two floors: a stair, a high hall.
            here = {}
            for (i, room), where in rooms.items():
                share = len(where.get(u, ())) / len(set().union(*where.values()))
                own = room.lower() == name.lower()
                if i == inst and room != title and room not in taken and share >= (0.5 if own else 0.75):
                    here.setdefault(room.lower(), room)
            odd = {k + 1: f for k, f in t.items() if f != t[0] + TILE_ORDER[k]}
            found.append((t[0], name, sorted(here.values()), odd))
        found += [(f, name, here, {}) for f, name, here in by_hand]
        found.sort(key=lambda f: f[0] != ENTRANCE.get(inst))
        out[inst] = found
    return out


def main():
    names = {}  # instance -> encounter id -> name
    for r in fetch_csv("DungeonEncounter", FOREVER):
        names.setdefault(int(r["MapID"]), {})[int(r["ID"])] = r["Name_lang"]
    retail, mists = journal(RETAIL), journal(MISTS)

    pins = {}  # (instance, file) -> [(x, y, bosses, *flag)]
    for inst in INSTANCES:
        placed = set()
        for eid, name in sorted(names[inst].items(), reverse=True):
            if norm(name) in placed:
                continue
            row = next((r for r in retail if r[0] == inst and r[1] == eid), None)
            if not row:
                sources = mists + (retail if inst in RETAIL_NAMES else [])
                row = next((r for r in sources if r[0] == inst and norm(r[2]) == norm(name)), None)
            if row:
                placed.add(norm(name))
                pins.setdefault((inst, row[5]), []).append((row[3], row[4], TOGETHER.get(eid, [(eid, name)])))
    for key, places in BY_HAND.items():
        for x, y, *rest in places:
            pins.setdefault(key, []).append((x / WIDTH, y / HEIGHT, *rest))

    floors = dungeon_floors()
    lines, marked = [BEGIN, "ns.DUNGEON_MAPS = {"], set()
    for inst, found in floors.items():
        lines.append(f"\t[{inst}] = {{{' foreverOnly = true,' if inst in FOREVER_ONLY else ''} -- {INSTANCES[inst]}")
        for file, name, here, odd in found:
            parts = [str(file), lua_str(name)]
            if len(found) > 1 and here:
                parts.append("rooms = { " + ", ".join(lua_str(h) for h in here) + " }")
            if odd:
                parts.append("odd = { " + ", ".join(f"[{k}] = {f}" for k, f in sorted(odd.items())) + " }")
            lines.append("\t\t{ " + ", ".join(parts) + " },")
        lines.append("\t},")
    known = {(inst, f[0]) for inst, found in floors.items() for f in found}
    assert not set(pins) - known, f"bosses on a drawing that is no floor: {set(pins) - known}"
    lines += ["}", "ns.BOSS_PINS = {"]
    for inst, title in INSTANCES.items():
        lines.append(f"\t-- {title}")
        for (i, file), places in sorted(pins.items()):
            if i != inst:
                continue
            lines.append(f"\t[{file}] = {{ inst = {inst},")
            for x, y, bosses, *flags in sorted(places, key=lambda p: (p[0], p[1])):
                marked |= {(inst, b[1]) for b in bosses}
                who = ", ".join("{ " + ", ".join([str(b[0]), lua_str(b[1])] + [str(n) for n in b[2:]]) + " }" for b in bosses)
                lines.append(f"\t\t{{ {x:.3f}, {y:.3f}, {who}{''.join(f', {f} = true' for f in flags)} }},")
            lines.append("\t},")
    lines += ["}", END]

    src = open(OUT_PATH, encoding="utf-8", newline="").read()
    block = "\n".join(lines)
    if BEGIN in src:
        src = src[:src.index(BEGIN)] + block + src[src.index(END) + len(END):]
    else:
        raise SystemExit(f"{OUT_PATH}: no '{BEGIN}' line to write behind")
    open(OUT_PATH, "w", encoding="utf-8", newline="").write(src)
    print(f"{sum(map(len, floors.values()))} drawings, {len(marked)} bosses on {len(pins)} of them")


if __name__ == "__main__":
    main()
