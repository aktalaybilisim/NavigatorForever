"""Writes ns.DUNGEON_ROOMS in NavigatorForever/Data.lua: where the rooms of the old dungeons lie on Blizzard's drawings
(ns.DUNGEON_MAPS), so that the room the player stands in can be marked. The game gives no position inside a dungeon, only
the name of the room.

Everything comes from the game's own files:
- the dungeon's building: the map's WDT and ADT files say where it stands and how it is turned, the WMO files hold a box
  for each of its parts (groups). They are read from the installed Classic Era client, through wow.tools.local
  (https://github.com/Marlamin/wow.tools.local) on this computer,
- WMOAreaTable of WoW Forever and Classic Era: the names of the parts; for the Ruins of Ahn'Qiraj, which has no building,
  AreaTable and the areas of the ground in the ADT files,
- UiMapAssignment of Retail: on which drawing a part lies, and which piece of the world the drawing shows.
WoW Forever has some of the buildings in a newer file; the rooms are the same, but the tables know the parts of the old one.

Usage:
    wow.tools.local.exe -wowFolder <World of Warcraft> -wowProduct wow_classic_era      (leave it open)
    python tools/build_dungeon_rooms.py
"""
import collections
import concurrent.futures
import math
import os
import struct
import urllib.request

from build_dungeon_maps import FLOORS_BY_HAND, HEIGHT, INSTANCES, RETAIL, ROOM_BUILDS, WIDTH
from fetch_map_data import ROOT, fetch_csv, lua_str

OUT_PATH = os.path.join(ROOT, "NavigatorForever", "Data.lua")
BEGIN = "-- DUNGEON_ROOMS: written by tools/build_dungeon_rooms.py, do not edit by hand"
END = "-- DUNGEON_ROOMS end"
FILES = "http://localhost:5000/casc/fdid?fileDataID="

# Half the side of the world's grid of 64 x 64 tiles
CENTRE = 32 * 1600 / 3
CHUNK = 100 / 3
# Classic Era has a newer building here, which the table of the drawings does not know: the older one, still in the client
BUILDINGS = {90: 109621}
# Parts of a building that lie beside the drawing: rock, halls no player reaches, the way in from the outside
LEFT_OUT = {
    43: {3337, 6416, 6417, 6418, 6419, 6420, 6421, 6422, 6423, 6424},
    329: {17776},
    349: {17097, 19051},
}
# (first file of the drawing, room) -> its box in pixels of the 1002 x 668 drawing, read from it, where the part's own box
# is much larger than the room; None where the drawing does not show the room
BY_HAND = {
    (449736, "Cleft of Shadow"): None,
    (448454, "Dreamer's Rock"): (273, 29, 442, 164),
    (447578, "The Drowned Sacellum"): (400, 197, 613, 336),
    (447590, "The Forgotten Pool"): None,
    (449760, "Forlorn Cloister"): (233, 269, 573, 483),
    (449796, "Chapel Gardens"): (405, 310, 583, 568),
    (449784, "The Grand Vestibule"): None,
    (448430, "Dig One"): None,
}


def read(file_id: int) -> bytes:
    with urllib.request.urlopen(FILES + str(file_id), timeout=60) as r:
        return r.read()


def read_all(ids):
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        return list(pool.map(read, ids))


def chunks(data: bytes) -> dict:
    """name -> [bodies] of a WDT, ADT or WMO file"""
    out, at = collections.defaultdict(list), 0
    while at + 8 <= len(data):
        name, size = struct.unpack_from("<4sI", data, at)
        out[name[::-1].decode("latin1")].append(data[at + 8:at + 8 + size])
        at += 8 + size
    return out


def placements(body: bytes) -> dict:
    """unique id -> (file, position, turn, name set) of the buildings in a MODF chunk"""
    out = {}
    for at in range(0, len(body) - 63, 64):
        v = struct.unpack_from("<II12f4H", body, at)
        out[v[1]] = (v[0], v[2:5], v[6], v[16])
    return out


def parts(inst: int, wdt: dict):
    """[(WMO id, name set, group, x0, y0, x1, y1)] in the world, of every building of the map"""
    if "MODF" in wdt:  # the map is one building, in the middle of the world
        found = {k: (BUILDINGS.get(inst, f), None, turn, s) for k, (f, _, turn, s) in placements(wdt["MODF"][0]).items()}
    else:
        tiles = struct.unpack(f"<{len(wdt['MAID'][0]) // 4}I", wdt["MAID"][0])
        found = {}
        for data in read_all([f for f in tiles[1::8] if f]):
            for body in chunks(data)["MODF"]:
                found.update(placements(body))
    out = []
    for file, pos, turn, name_set in found.values():
        root = chunks(read(file))
        if "MOHD" not in root:
            continue
        head = struct.unpack_from("<9I", root["MOHD"][0])
        groups = struct.unpack(f"<{len(root['GFID'][0]) // 4}I", root["GFID"][0])[:head[1]]
        a = math.radians(turn + 180)
        x_at, y_at = (CENTRE - pos[2], CENTRE - pos[0]) if pos else (0, 0)
        for data in read_all(groups):
            for body in chunks(data)["MOGP"]:
                box, group = struct.unpack_from("<6f", body, 12), struct.unpack_from("<I", body, 56)[0]
                xs = [x * math.cos(a) - y * math.sin(a) + x_at for x in (box[0], box[3]) for y in (box[1], box[4])]
                ys = [x * math.sin(a) + y * math.cos(a) + y_at for x in (box[0], box[3]) for y in (box[1], box[4])]
                out.append((head[8], name_set, group, min(xs), min(ys), max(xs), max(ys)))
    return out


def ground(wdt: dict):
    """[(area id, x0, y0, x1, y1)] of the pieces of ground (33 yards wide) of a map"""
    tiles = struct.unpack(f"<{len(wdt['MAID'][0]) // 4}I", wdt["MAID"][0])
    at = [(k // 8, f) for k, f in enumerate(tiles) if k % 8 == 0 and f]
    out = []
    for (k, _), data in zip(at, read_all([f for _, f in at])):
        for body in chunks(data)["MCNK"]:
            ix, iy, area = struct.unpack_from("<I", body, 4)[0], struct.unpack_from("<I", body, 8)[0], struct.unpack_from("<I", body, 0x34)[0]
            x = CENTRE - (k // 64) * CHUNK * 16 - iy * CHUNK
            y = CENTRE - (k % 64) * CHUNK * 16 - ix * CHUNK
            out.append((area, x - CHUNK, y - CHUNK, x, y))
    return out


def drawings():
    """(instance, group or 0) -> {(file, world box)}"""
    art = {r["UiMapID"]: r["UiMapArtID"] for r in fetch_csv("UiMapXMapArt", RETAIL) if r["PhaseID"] == "0"}
    first = {r["UiMapArtID"]: int(r["FileDataID"]) for r in fetch_csv("UiMapArtTile", RETAIL)
             if r["RowIndex"] == r["ColIndex"] == r["LayerIndex"] == "0"}
    out = collections.defaultdict(set)
    for r in fetch_csv("UiMapAssignment", RETAIL):
        file, box = first.get(art.get(r["UiMapID"])), tuple(float(r[f"Region_{k}"]) for k in (0, 1, 3, 4))
        if file and box[2] > box[0] and float(r["UiMax_0"]) == 1:
            out[(int(r["MapID"]), int(r["WMOGroupID"]))].add((file, box))
            out[(int(r["MapID"]), "all")].add((file, box))
    return out


def find_rooms():
    """instance -> room name -> file -> [(x0, y0, x1, y1, group)] on the drawing, 0 to 1"""
    names = collections.defaultdict(set)
    for build in ROOM_BUILDS:
        for r in fetch_csv("WMOAreaTable", build):
            if r["AreaName_lang"].strip():
                names[(int(r["WMOID"]), int(r["NameSetID"]), int(r["WMOGroupID"]))].add(r["AreaName_lang"].strip())
    areas = {int(r["ID"]): (int(r["ContinentID"]), r["AreaName_lang"].strip()) for r in fetch_csv("AreaTable", ROOM_BUILDS[0])}
    wdts = {int(r["ID"]): int(r["WdtFileDataID"]) for r in fetch_csv("Map", RETAIL)}
    lies_on = drawings()
    out = {}
    for inst, title in INSTANCES.items():
        wdt = chunks(read(wdts[inst]))
        rooms = collections.defaultdict(lambda: collections.defaultdict(list))
        if inst == 509:
            pieces = [({areas[a][1]}, 0, box) for a, *box in ground(wdt) if areas.get(a, (0,))[0] == inst]
        else:
            pieces = [(names.get((wmo, s, g), set()) | names.get((wmo, 0, g), set()), g, box)
                      for wmo, s, g, *box in parts(inst, wdt)]
        everywhere = lies_on[(inst, "all")]
        # A drawing no table names shows the same piece of the world as the others of its dungeon
        by_hand = [(room, file, next(iter(everywhere))[1]) for file, _, here in FLOORS_BY_HAND.get(inst, []) for room in here]
        for called, group, (x0, y0, x1, y1) in pieces:
            on = lies_on.get((inst, group)) or (everywhere if len(everywhere) == 1 else ())
            if group in LEFT_OUT.get(inst, ()):
                continue
            for name in called - {title, "Stormwind Stockade"}:  # a name of the whole says nothing
                extra = [(file, box) for room, file, box in by_hand if room == name]
                for file, (rx0, ry0, rx1, ry1) in list(on) + extra:
                    w, h = rx1 - rx0, ry1 - ry0
                    rooms[name][file].append(((ry1 - y1) / h, (rx1 - x1) / w, (ry1 - y0) / h, (rx1 - x0) / w, group))
        out[inst] = rooms
    return out


def main():
    lines, count, dungeons = [BEGIN, "ns.DUNGEON_ROOMS = {"], 0, 0
    for inst, rooms in find_rooms().items():
        here = []
        for name, files in sorted(rooms.items()):
            places = []
            for file, found in sorted(files.items()):
                box = (max(0, min(f[0] for f in found)), max(0, min(f[1] for f in found)),
                       min(1, max(f[2] for f in found)), min(1, max(f[3] for f in found)))
                if (file, name) in BY_HAND:
                    px = BY_HAND[(file, name)]
                    if not px:
                        continue
                    box = (px[0] / WIDTH, px[1] / HEIGHT, px[2] / WIDTH, px[3] / HEIGHT)
                assert box[2] > box[0] and box[3] > box[1], f"{name} lies beside the drawing {file}"
                places.append(f"[{file}] = {{ {(box[0] + box[2]) / 2:.3f}, {(box[1] + box[3]) / 2:.3f}, "
                              f"{box[2] - box[0]:.3f}, {box[3] - box[1]:.3f} }}")
            if places:
                here.append(f"\t\t[{lua_str(name.lower())}] = {{ {', '.join(places)} }},")
        if here:
            count, dungeons = count + len(here), dungeons + 1
            lines += [f"\t[{inst}] = {{ -- {INSTANCES[inst]}"] + here + ["\t},"]
    lines += ["}", END]

    src = open(OUT_PATH, encoding="utf-8", newline="").read()
    if BEGIN not in src:
        raise SystemExit(f"{OUT_PATH}: no '{BEGIN}' line to write behind")
    src = src[:src.index(BEGIN)] + "\n".join(lines) + src[src.index(END) + len(END):]
    open(OUT_PATH, "w", encoding="utf-8", newline="").write(src)
    print(f"{count} rooms in {dungeons} dungeons")


if __name__ == "__main__":
    main()
