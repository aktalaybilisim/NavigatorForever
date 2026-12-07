"""Generates NavigatorForever/MapData.lua directly from official WoW DB2 tables on wago.tools
for both WoW Forever (1.60.1) and WoW Classic Era (1.15.9).

Usage:
    python tools/fetch_map_data.py
"""
import csv
import io
import os
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE_DIR = os.path.join(ROOT, ".cache", "db2")
OUT_PATH = os.path.join(ROOT, "NavigatorForever", "MapData.lua")

BUILD_FOREVER = "1.60.1.71309"
BUILD_CLASSIC = "1.15.9.71313"


def fetch_csv(table: str, build: str) -> list[dict]:
    os.makedirs(CACHE_DIR, exist_ok=True)
    cache_file = os.path.join(CACHE_DIR, f"{build}_{table}.csv")
    if os.path.exists(cache_file):
        with open(cache_file, "r", encoding="utf-8", newline="") as f:
            return list(csv.DictReader(f))
    url = f"https://wago.tools/db2/{table}/csv?build={build}"
    req = urllib.request.Request(url, headers={"User-Agent": "NavigatorForeverDB2Generator/1.0"})
    with urllib.request.urlopen(req, timeout=45) as resp:
        raw = resp.read().decode("utf-8")
    with open(cache_file, "w", encoding="utf-8", newline="") as f:
        f.write(raw)
    return list(csv.DictReader(io.StringIO(raw)))


def lua_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def build_client_data(build: str, label: str):
    uimaps = {int(r["ID"]): r for r in fetch_csv("UiMap", build)}
    xarts = fetch_csv("UiMapXMapArt", build)
    map_arts = {int(r["ID"]): r for r in fetch_csv("UiMapArt", build)}
    style_layers = {}
    for r in fetch_csv("UiMapArtStyleLayer", build):
        if int(r["LayerIndex"]) == 0:
            style_layers[int(r["UiMapArtStyleID"])] = (
                int(r["LayerWidth"]),
                int(r["LayerHeight"]),
            )
    areas = {int(r["ID"]): r["AreaName_lang"] for r in fetch_csv("AreaTable", build)}
    wmo_rows = fetch_csv("WorldMapOverlay", build)
    tile_rows = fetch_csv("WorldMapOverlayTile", build)

    tiles_by_overlay: dict[int, list[tuple[int, int, int]]] = {}
    for r in tile_rows:
        if int(r["LayerIndex"]) != 0:
            continue
        oid = int(r["WorldMapOverlayID"])
        tiles_by_overlay.setdefault(oid, []).append(
            (int(r["RowIndex"]), int(r["ColIndex"]), int(r["FileDataID"]))
        )

    wmo_by_art: dict[int, list[dict]] = {}
    for r in wmo_rows:
        wmo_by_art.setdefault(int(r["UiMapArtID"]), []).append(r)

    # Map active UiMapID -> UiMapArtID (prefer PhaseID == 0)
    zone_to_art: dict[int, int] = {}
    art_to_zone: dict[int, int] = {}
    for r in xarts:
        art_id = int(r["UiMapArtID"])
        map_id = int(r["UiMapID"])
        phase_id = int(r["PhaseID"])
        if art_id not in wmo_by_art:
            continue
        if map_id not in zone_to_art or phase_id == 0:
            zone_to_art[map_id] = art_id
            art_to_zone[art_id] = map_id

    overlays_by_art: dict[int, dict] = {}
    used_area_names: dict[int, str] = {}

    for art_id in sorted(art_to_zone):
        map_id = art_to_zone[art_id]
        um = uimaps.get(map_id, {})
        style_id = int(map_arts.get(art_id, {}).get("UiMapArtStyleID", 1))
        lw, lh = style_layers.get(style_id, (1002, 668))

        entries = []
        rows = sorted(
            wmo_by_art[art_id],
            key=lambda r: (int(r["OffsetY"]), int(r["OffsetX"]), int(r["ID"])),
        )
        for r in rows:
            oid = int(r["ID"])
            tlist = sorted(tiles_by_overlay.get(oid, []))
            if not tlist:
                continue
            w = int(r["TextureWidth"])
            h = int(r["TextureHeight"])
            x = int(r["OffsetX"])
            y = int(r["OffsetY"])
            ht = int(r["HitRectTop"])
            hb = int(r["HitRectBottom"])
            hl = int(r["HitRectLeft"])
            hr = int(r["HitRectRight"])
            if hr <= hl or hb <= ht:
                hl, ht, hr, hb = x, y, x + w, y + h
            hl = max(0, min(lw, hl))
            hr = max(hl, min(lw, hr))
            ht = max(0, min(lh, ht))
            hb = max(ht, min(lh, hb))

            aids = [int(r[f"AreaID_{i}"]) for i in range(4) if int(r[f"AreaID_{i}"]) > 0]
            for aid in aids:
                if aid in areas and areas[aid]:
                    used_area_names[aid] = areas[aid]
            primary_aid = aids[0] if aids else 0
            extra_aids = aids[1:] if len(aids) > 1 else []
            fids = ",".join(str(fid) for _, _, fid in tlist)

            entries.append((w, h, x, y, hl, ht, hr, hb, primary_aid, fids, extra_aids))

        if entries:
            overlays_by_art[art_id] = {
                "map_id": map_id,
                "name": um.get("Name_lang", f"Map {map_id}"),
                "parent": int(um.get("ParentUiMapID", 0)),
                "lw": lw,
                "lh": lh,
                "entries": entries,
            }

    # Build UiMapAssignment lookup for zone rects and flight master projection
    uma_rows = fetch_csv("UiMapAssignment", build)
    zone_assignments: dict[int, dict] = {}
    for r in uma_rows:
        mid = int(r["UiMapID"])
        if int(r["OrderIndex"]) != 0:
            continue
        um = uimaps.get(mid)
        if not um or int(um["Type"]) not in (2, 3):
            continue
        zone_assignments[mid] = {
            "continent": int(r["MapID"]),
            "r0": float(r["Region_0"]),
            "r1": float(r["Region_1"]),
            "r3": float(r["Region_3"]),
            "r4": float(r["Region_4"]),
            "type": int(um["Type"]),
            "parent": int(um["ParentUiMapID"]),
            "name": um["Name_lang"],
        }

    # Zone center positions on their parent continent/world map (for continent badges)
    zone_on_parent: dict[int, list[tuple[int, float, float]]] = {}
    for zid, zinfo in sorted(zone_assignments.items()):
        if zid not in zone_to_art:
            continue
        pid = zinfo["parent"]
        pinfo = zone_assignments.get(pid)
        if not pinfo:
            continue
        # Only project onto same continent map (e.g. EK / Kalimdor)
        if pinfo["continent"] != zinfo["continent"]:
            continue
        cx_world = (zinfo["r0"] + zinfo["r3"]) * 0.5
        cy_world = (zinfo["r1"] + zinfo["r4"]) * 0.5
        pr_x = pinfo["r3"] - pinfo["r0"]
        pr_y = pinfo["r4"] - pinfo["r1"]
        if pr_x == 0 or pr_y == 0:
            continue
        nx = (pinfo["r4"] - cy_world) / pr_y
        ny = (pinfo["r3"] - cx_world) / pr_x
        if 0.0 <= nx <= 1.0 and 0.0 <= ny <= 1.0:
            zone_on_parent.setdefault(pid, []).append((zid, round(nx, 4), round(ny, 4)))

    # Project connected Flight Masters (TaxiNodes) onto zone maps
    tp_rows = fetch_csv("TaxiPath", build)
    connected = set()
    for r in tp_rows:
        connected.add(int(r["FromTaxiNode"]))
        connected.add(int(r["ToTaxiNode"]))

    taxi_rows = fetch_csv("TaxiNodes", build)
    flights_by_map: dict[int, list[tuple[float, float, int, str, int]]] = {}
    for r in taxi_rows:
        tid = int(r["ID"])
        if tid not in connected:
            continue
        name = r["Name_lang"].strip()
        if not name or "Quest Path" in name or "Programmer" in name or "Transport" in name:
            continue
        flags = int(r["Flags"])
        faction_bits = flags & 3
        if faction_bits == 0:
            continue  # 1 = Alliance, 2 = Horde, 3 = Neutral/Both
        cont = int(r["ContinentID"])
        px = float(r["Pos_0"])
        py = float(r["Pos_1"])

        # Find matching zone(s): prefer the zone whose name matches the suffix after ", "
        # (e.g. "Ratchet, The Barrens" -> The Barrens instead of overlapping Durotar).
        suffix = name.split(",")[-1].strip().lower() if "," in name else name.lower()
        candidates = []
        for mid, za in zone_assignments.items():
            if za["type"] != 3 or za["continent"] != cont:
                continue
            dx = za["r3"] - za["r0"]
            dy = za["r4"] - za["r1"]
            if dx <= 0 or dy <= 0:
                continue
            nx = (za["r4"] - py) / dy
            ny = (za["r3"] - px) / dx
            if 0.01 <= nx <= 0.99 and 0.01 <= ny <= 0.99:
                zname = za["name"].lower()
                name_match = (
                    zname == suffix
                    or zname.startswith(suffix)
                    or suffix in zname
                    or (suffix == "stranglethorn" and "stranglethorn" in zname)
                )
                is_city = mid in (1453, 1454, 1455, 1456, 1457, 1458)
                candidates.append((name_match, is_city, dx * dy, mid, round(nx, 4), round(ny, 4)))
        if candidates:
            # Put on exact zone match (and also on matching capital city if inside a city)
            matched = [c for c in candidates if c[0] and not c[1]]
            if matched:
                matched.sort(key=lambda c: c[2])
                _, _, _, mid, nx, ny = matched[0]
                flights_by_map.setdefault(mid, []).append((nx, ny, faction_bits, name, tid))
            else:
                non_city = [c for c in candidates if not c[1]]
                pool = non_city or candidates
                pool.sort(key=lambda c: c[2])
                _, _, _, mid, nx, ny = pool[0]
                flights_by_map.setdefault(mid, []).append((nx, ny, faction_bits, name, tid))
            # Also add capital city flight master onto the capital city map itself
            for c in candidates:
                if c[1] and (c[3] in (1453, 1454, 1455, 1456, 1457, 1458)) and (
                    zone_assignments[c[3]]["name"].lower() in name.lower()
                ):
                    flights_by_map.setdefault(c[3], []).append((c[4], c[5], faction_bits, name, tid))

    print(
        f"[{label} {build}] active arts={len(overlays_by_art)}, "
        f"overlays={sum(len(v['entries']) for v in overlays_by_art.values())}, "
        f"flight_maps={len(flights_by_map)}, "
        f"flights={sum(len(v) for v in flights_by_map.values())}"
    )
    return overlays_by_art, zone_to_art, zone_on_parent, flights_by_map, used_area_names


def write_overlays_table(out, var_name: str, data: dict[int, dict]):
    out.append(f"{var_name} = {{")
    for art_id in sorted(data):
        info = data[art_id]
        out.append(
            f"\t[{art_id}] = {{ -- UIMap {info['map_id']}: {info['name']}"
        )
        out.append(
            f"\t\tmapID = {info['map_id']}, lw = {info['lw']}, lh = {info['lh']}, overlays = {{"
        )
        for (w, h, x, y, hl, ht, hr, hb, aid, fids, extra) in info["entries"]:
            if extra:
                ex_s = "{" + ",".join(str(a) for a in extra) + "}"
                out.append(
                    f"\t\t\t{{{w},{h},{x},{y},{hl},{ht},{hr},{hb},{aid},{lua_str(fids)},{ex_s}}},"
                )
            else:
                out.append(
                    f"\t\t\t{{{w},{h},{x},{y},{hl},{ht},{hr},{hb},{aid},{lua_str(fids)}}},"
                )
        out.append("\t\t},")
        out.append("\t},")
    out.append("}")


def write_flights_table(out, var_name: str, flights_by_map: dict):
    out.append(f"{var_name} = {{")
    for mid in sorted(flights_by_map):
        out.append(f"\t[{mid}] = {{")
        for (nx, ny, fac, name, tid) in sorted(flights_by_map[mid], key=lambda x: x[3]):
            out.append(f"\t\t{{{nx},{ny},{fac},{lua_str(name)},{tid}}},")
        out.append("\t},")
    out.append("}")


def main():
    f_ov, f_z2a, f_zop, f_fl, f_an = build_client_data(BUILD_FOREVER, "Forever")
    c_ov, c_z2a, c_zop, c_fl, c_an = build_client_data(BUILD_CLASSIC, "Classic")

    all_area_names = dict(c_an)
    all_area_names.update(f_an)

    # Classic-specific arts (either absent from Forever or differing from Forever, like Mulgore 1200)
    c_ov_diff = {}
    for art_id, info in c_ov.items():
        if art_id not in f_ov or f_ov[art_id]["entries"] != info["entries"]:
            c_ov_diff[art_id] = info

    out = [
        "local ADDON, ns = ...",
        "",
        f"-- Generated by tools/fetch_map_data.py from official wago.tools DB2 CSVs:",
        f"--   WoW Forever : {BUILD_FOREVER}",
        f"--   Classic Era : {BUILD_CLASSIC}",
        "-- Each overlay tuple: { w, h, x, y, hitL, hitT, hitR, hitB, areaID, fileDataIDs [, extraAreaIDs] }",
        "",
    ]

    write_overlays_table(out, "ns.MAP_OVERLAYS_FOREVER", f_ov)
    out.append("")
    write_overlays_table(out, "ns.MAP_OVERLAYS_CLASSIC", c_ov_diff)
    out.append("")

    # Zone -> ArtID maps (used for continent progress lookups without visiting each zone first)
    out.append("ns.ZONE_ART_FOREVER = {")
    for zid in sorted(f_z2a):
        out.append(f"\t[{zid}] = {f_z2a[zid]},")
    out.append("}")
    out.append("")

    out.append("ns.ZONE_ART_CLASSIC = {")
    for zid in sorted(c_z2a):
        out.append(f"\t[{zid}] = {c_z2a[zid]},")
    out.append("}")
    out.append("")

    # Fallback area names (used only if C_Map.GetAreaInfo returns nil)
    out.append("ns.AREA_NAMES = {")
    for aid in sorted(all_area_names):
        out.append(f"\t[{aid}] = {lua_str(all_area_names[aid])},")
    out.append("}")
    out.append("")

    # Flight masters by uiMapID: { nx, ny, factionBits (1=A,2=H,3=N), name, taxiNodeID }
    write_flights_table(out, "ns.FLIGHT_MASTERS_FOREVER", f_fl)
    out.append("")
    write_flights_table(out, "ns.FLIGHT_MASTERS_CLASSIC", c_fl)
    out.append("")

    # Continent child zone centers (fallback when C_Map.GetMapRectOnMap isn't available)
    out.append("ns.CONTINENT_ZONES_FOREVER = {")
    for pid in sorted(f_zop):
        items = ", ".join(f"{{{zid},{nx},{ny}}}" for zid, nx, ny in f_zop[pid])
        out.append(f"\t[{pid}] = {{{items}}},")
    out.append("}")
    out.append("")

    out.append("ns.CONTINENT_ZONES_CLASSIC = {")
    for pid in sorted(c_zop):
        items = ", ".join(f"{{{zid},{nx},{ny}}}" for zid, nx, ny in c_zop[pid])
        out.append(f"\t[{pid}] = {{{items}}},")
    out.append("}")
    out.append("")

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    with open(OUT_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    size_kb = os.path.getsize(OUT_PATH) / 1024.0
    print(f"Wrote {OUT_PATH} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
