"""Navigator Forever's picture cards (CurseForge page and gallery): 1120x560, three of them moving. See gallery.py.

Every game picture is a crop of a real screenshot; src/ keeps the crops. No character name may be in one. The arrows are
the addon's own 3D arrows, rendered large by tools/make_3d_arrows.py. In the films the map is the one of the screenshots,
with the dots taken off it (clean_map) and put back one by one.

Two crops are retouched and have no crop() line here, so they must be kept:
- src/timers.png: the Quest Timers window of 121326_082254 with the words of the English client written over the Turkish
  ones and today's shrink button in its corner. Its card says "Drawn illustration". Replace it with a plain crop once
  there is a screenshot of the window in English.
- src/hyjal.png: 120726_111222 (350,165,1496,698) with the tooltip's last line as the addon writes it since 0.3.

src/ also keeps crops of the cards before 2026-12-24 that no card uses now. Of these there is no screenshot any more, so
they cannot be made again: route_ship, route_island, route_dalaran, route_auberdine, steps_boat, tunnel_inside.
"""
import math
import os
import sys

sys.dont_write_bytecode = True
from PIL import Image, ImageDraw, ImageFilter

from gallery import ART, NOTE, ROOT, SHOTS, SRC, Film, card, crop, mouse, part, path, render, scene

ART["ui_player"] = "ui-worldmaparrow-2x"  # the player on the World Map

# ---- crops -------------------------------------------------------------------------------------------------------
# Scenes without a window or a name; the card shows them 740 wide and 542 high, or 1102 wide
scene("121526_145011", (330, 50, 1160, 658), "s_coast")
scene("121526_134310", (480, 60, 1310, 668), "s_forest")
scene("121526_124950", (300, 170, 1029, 704), "s_dune")
scene("120826_193348", (560, 230, 1400, 643), "s_ghost")
scene("120626_120453", (560, 60, 1465, 723), "s_path")
scene("122326_222812", (60, 60, 700, 529), "s_bones")
scene("121926_200529", (200, 150, 880, 648), "s_road")

crop("122826_010620", (1217, 282, 1561, 814), "quests")  # the panel, without the window around it
crop("122826_010642", (1217, 282, 1561, 814), "quests_later")  # the same list further down
crop("122826_010620", (424, 214, 1588, 820), "window")  # the map with the panel beside it
crop("122826_010714", (1217, 282, 1561, 814), "profs")
crop("123026_171823", (364, 104, 1102, 626), "dungeon_map")  # Ragefire Chasm, with our own map of it and its four bosses
crop("123026_171823", (693, 541, 1065, 692), "boss_loot")  # Dungeon Book Forever's window on it, which stands out below the map
crop("121826_111707", (318, 258, 1100, 780), "route_continent")
crop("121826_111704", (318, 258, 1100, 780), "route_zeppelin")
crop("121826_111635", (816, 26, 1098, 153), "steps")  # the arrow with the row of steps
crop("121826_165131", (352, 444, 740, 744), "road_ridge")  # Azshara: down to the road, along it, around the hills
crop("121826_165102", (318, 258, 1100, 780), "road_eldara")
crop("121826_165120", (318, 258, 1100, 780), "road_monument")
crop("121826_165547", (909, 85, 1686, 604), "road_map")  # the same way as on the minimap below
crop("121926_215322", (26, 162, 674, 806), "flight_map")  # the game's flight map with our line under the price
crop("122026_021219", (424, 78, 1216, 688), "entrances_map")  # Orgrimmar with the arrow at its gate, the passes hidden
crop("122026_021219", (751, 581, 901, 681), "entrances_gate")
for stamp, n in (("122026_015654", "off"), ("122026_015638", "on")):  # Kalimdor without and with its passes and tunnels
    crop(stamp, (672, 226, 1032, 460), "passes_map_" + n)
    crop(stamp, (627, 690, 1021, 717), "passes_bar_" + n)
crop("122026_021239", (564, 301, 890, 455), "passes_tip")
crop("122026_155752", (1223, 262, 1564, 775), "dungeon_open")  # the Dungeons list with Blackmaw Hold open
crop("122026_155846", (480, 342, 1220, 826), "giver_map")  # the giver's mark in Azshara and the way to it
crop("122026_155846", (1232, 397, 1566, 640), "giver_detail")
crop("122026_163349", (503, 128, 832, 606), "tracker")  # the dungeon's own window


def minimap(stamp, name):
    """The game's minimap with its frame, cut out of the scene: its corners are cut, and the sun stands over the edge."""
    to, box, k = os.path.join(SRC, name + ".png"), (1690, 2, 1914, 234), 8
    if not os.path.exists(SHOTS % stamp):
        return
    im = Image.open(SHOTS % stamp).convert("RGB").crop(box).convert("RGBA")
    mask = Image.new("L", (im.width * k, im.height * k))
    d = ImageDraw.Draw(mask)
    x0, y0, x1, y1, c = 5.5, 2, 222.5, 225, 8  # the frame, inside the crop
    d.polygon([(x * k, y * k) for x, y in ((x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1),
                                           (x0, y1 - c), (x0, y0 + c))], fill=255)
    d.ellipse([v * k for v in (0.5, 202.5, 25.5, 229)], fill=255)
    im.putalpha(mask.resize(im.size, Image.LANCZOS))
    im.save(to)


minimap("121826_165547", "road_minimap")


def src(name):
    return Image.open(os.path.join(SRC, name + ".png"))


# The dots of two ways over the same map of Azshara, in the pixels of road_eldara.png and road_monument.png
ELDARA = [(188, 264), (205, 265), (220, 259), (235, 253), (251.5, 249.7), (264.5, 239), (277.7, 228.4), (292, 221), (306, 213.4), (321, 208),
          (333.7, 197), (346.2, 186), (358.5, 174.7), (371.2, 163), (383.8, 152), (399.4, 147), (415, 142.5), (429, 135.4), (445.5, 135.5),
          (462.2, 134), (478.5, 131.8), (495.3, 132.6), (510.3, 137.3), (526.8, 138), (542.8, 140.5), (559.5, 139), (574.5, 134.7), (591.2, 135.4),
          (607, 138.6), (624, 138.6), (640.2, 142), (657, 143.6), (673, 147.6)]
MONUMENT = [(191.2, 272.6), (204.5, 281), (216.4, 293), (228, 305.6), (239.7, 318), (256.5, 319), (267.5, 331), (274.8, 345.6), (286.5, 357),
            (300, 367.3), (314.5, 375), (328.3, 384), (340.5, 395.7), (355.6, 401), (368, 411)]  # (the rest is below the piece we show)


def clean_map():
    """Azshara without a way and without the player: each screenshot lends the other what its dots cover."""
    a, b = src("road_eldara").convert("RGB"), src("road_monument").convert("RGB")

    def patch(box, im, dx=0, dy=0, soft=2):
        x0, y0, x1, y1 = (int(v) for v in box)
        mask = Image.new("L", (x1 - x0, y1 - y0))
        mask.paste(255, (soft, soft, x1 - x0 - soft, y1 - y0 - soft))
        b.paste(im.crop((x0 + dx, y0 + dy, x1 + dx, y1 + dy)), (x0, y0), mask.filter(ImageFilter.GaussianBlur(soft / 2)))

    for x, y in MONUMENT[1:]:
        patch((x - 9, y - 9, x + 10, y + 10), a)
    patch((156, 243, 201, 283), a, 0, 36, 4)  # the player, and the first dot
    b.save(os.path.join(SRC, "road_clean.png"))
    a.crop((600, 60, 782, 260)).save(os.path.join(SRC, "road_target.png"))  # the target lit up


clean_map()


def key_out(box, name):
    """An icon of the arrow's steps, cut out of its dark background"""
    im = src("steps").convert("RGB").crop(box)
    im = im.resize((im.width * 4, im.height * 4), Image.LANCZOS)
    r, g, b = im.split()
    im.putalpha(r.point(lambda v: max(0, min(255, (v - 105) * 5))))
    im.save(os.path.join(SRC, name + ".png"))


key_out((3, 106, 18, 121), "step_teleport")
key_out((219, 106, 236, 121), "step_flight")


def zeppelin():
    """The zeppelin of the steps, which the addon lays from the game's own six tiles"""
    to = os.path.join(SRC, "step_zeppelin.png")
    if os.path.exists(to):
        return
    import game_art
    game, out = game_art.Casc("wowf"), Image.new("RGBA", (768, 512))
    for i in range(6):
        out.paste(game_art.picture(game.get(131795 + i)), (i % 3 * 256, i // 3 * 256))
    out.crop((0, 4, 694, 460)).resize((174, 114), Image.LANCZOS).save(to)


zeppelin()


def walk_dot():
    """The game's white dot in the gold the addon gives a way on foot"""
    to = os.path.join(SRC, "dot_walk.png")
    if os.path.exists(to):
        return
    import game_art
    game = game_art.Casc("wowf")
    f, *box = game_art.atlases(game)["whitecircle-raidblips"]
    r, g, b, a = game_art.picture(game.get(f)).crop(box).split()
    Image.merge("RGBA", (r, g.point(lambda v: int(v * .82)), b.point(lambda v: int(v * .2)), a)).save(to)


walk_dot()


# ---- the arrow -----------------------------------------------------------------------------------------------------
def arrow(style, deg, corpse=False, whole=False, gold=False):
    """One of the addon's arrows, seen large. deg: 0 ahead, 90 to the left, 180 behind. whole: with the room around it, so
    that it stays in its place while it turns; those are made again when needed (src/_arrow). gold: as while there is no way
    to point (a teleport comes first)."""
    name = "arrow_%s_%d%s" % (style, deg, "_corpse" if corpse else "_gold" if gold else "")
    name = "_arrow/" + name if whole else name
    to = os.path.join(SRC, name + ".png")
    if not os.path.exists(to):
        sys.path.insert(0, os.path.join(ROOT, "tools"))
        import make_3d_arrows as m
        rel = math.radians(deg % 360)
        body, core = m.render_frame(style, rel, *((320, 230) if whole else (640, 460)), ss=2)
        tint = (1.0, 0.22, 0.22) if corpse else (1.0, 0.82, 0.32) if gold else m.heading_color(rel if rel <= math.pi else rel - 2 * math.pi)
        im = m.composite_tinted(body, core, tint)
        os.makedirs(os.path.dirname(to), exist_ok=True)
        if not whole:
            x0, y0, x1, y1 = im.getbbox()
            im = im.crop((max(0, x0 - 8), max(0, y0 - 8), x1 + 8, y1 + 8))
        im.save(to)
    return name


def compass(deg):
    """The ninth look, put together from the addon's own textures as UI.lua's buildTrackerHUD does (ring 74, arrow 64)."""
    to = os.path.join(SRC, "compass.png")
    if not os.path.exists(to):
        ring, body, gem = (Image.open(os.path.join(ROOT, "NavigatorForever", "Media", n + ".tga")).convert("RGBA")
                           for n in ("CompassRing", "Arrow", "ArrowGem"))
        r, g, b, a = gem.split()
        gem = Image.merge("RGBA", (r.point(lambda v: int(v * .22)), g.point(lambda v: int(v * .96)), b.point(lambda v: int(v * .44)), a))
        out = ring.resize((370, 370), Image.LANCZOS)
        for im in (body, gem):
            im = im.resize((320, 320), Image.LANCZOS).rotate(deg, Image.BICUBIC)
            lay = Image.new("RGBA", out.size)
            lay.paste(im, (25, 25))
            out = Image.alpha_composite(out, lay)
        out.save(to)
    return "compass"


OUTLINE = "font-family:Name,serif;white-space:nowrap;-webkit-text-stroke:4px #000;paint-order:stroke fill;text-shadow:0 0 5px #000"


def far(yards):
    """The distance and the time, as Explore.lua writes them at running speed"""
    s = round(yards / 7.0)
    if yards <= 40:
        return '<span style="color:#61f570">%d yd&ensp;(Almost there!)</span>' % yards
    return "%s&ensp;(~%s)" % ("%.1fk yd" % (yards / 1000.0) if yards >= 1000 else "%d yd" % yards,
                              "%ds" % s if s < 60 else "%dm %ds" % divmod(s, 60) if s % 60 else "%dm" % (s // 60))


STEPS = {"Teleport": ("step_teleport", 22, 22), "Zeppelin": ("step_zeppelin", 46, 30), "Flight": ("step_flight", 23, 21)}


def hud(x, y, deg, title, sub, detail="", steps=(), k=1.0, alpha=1.0, color="#ffd24a", corpse=False, gold=False):
    """The arrow as it stands on the screen, its middle at x: the arrow, where to, how far, the next step and the steps"""
    name = arrow("crest3d", 0 if gold else round(deg / 4.0) * 4 % 360, corpse, True, gold)
    out = '<img src=%s.png style="display:block;width:%dpx;margin:0 auto -%dpx">' % (name, 150 * k, 8 * k)
    out += '<div style="font-size:%.1fpx;color:%s">%s</div><div style="font-size:%.1fpx;margin-top:3px">%s</div>' % (25 * k, color, title, 22 * k, sub)
    if detail:
        out += '<div style="font-size:%.1fpx;color:#8cd9ff;margin-top:4px">%s</div>' % (19 * k, detail)
    if steps:
        out += '<div class=row style="justify-content:center;gap:5px;margin-top:9px;font-size:%.1fpx;height:30px">' % (20 * k) + "".join(
            '<img src=%s.png style="width:%dpx;height:%dpx"><span style="color:%s">%s%s</span>'
            % (STEPS[s] + ("#ffd24a" if not i else "#b8bdc7", s, "&ensp;&gt;" if i < len(steps) - 1 else "")) for i, s in enumerate(steps)) + '</div>'
    return '<div class=abs style="left:%.1fpx;top:%.1fpx;width:500px;text-align:center;line-height:1.15;opacity:%.2f;%s">%s</div>' % (x - 250, y, alpha, OUTLINE, out)


# ---- parts ---------------------------------------------------------------------------------------------------------
def shot(name, x, y, w, h, more="", at=None):
    """A framed picture, w x h with its frame. at: (x, y, zoom), the piece of it that is seen, else all of it"""
    if at:
        im = src(name)
        more += "background:url(%s.png) %.1fpx %.1fpx/%.1fpx auto padding-box;" % (name, -at[0] * at[2], -at[1] * at[2], im.width * at[2])
        return '<div class="shot abs" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;%s"></div>' % (x, y, w, h, more)
    return '<img class="shot abs" src=%s.png style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;%s">' % (name, x, y, w, h, more)


def fit(name, x, y, w, more=""):
    """All of a picture, w wide with its frame of 16"""
    im = src(name)
    return shot(name, x, y, w, round((w - 32) * im.height / im.width + 32), more)


def tall(name, h):
    return '<img src=%s.png style="display:block;height:%dpx;margin:0 auto">' % (name, h)


def say(text, x, y):
    return '<div class="abs lab" style="left:%dpx;top:%dpx;width:460px;text-align:center;font-size:28px">%s</div>' % (x - 230, y, text)


def player(x, y, deg, z):
    """The player's arrow on the map. deg: 0 up, 90 to the right"""
    return '<img class=abs src=ui_player.png style="left:%.1fpx;top:%.1fpx;width:%dpx;height:%dpx;transform:rotate(%.0fdeg)">' % (x - z / 2, y - z / 2, z, z, deg)


def dot(x, y, z):
    """A dot of the way on foot"""
    return '<img class=abs src=dot_walk.png style="left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx">' % (x - z / 2, y - z / 2, z, z)


C = {}

# ---- cards -------------------------------------------------------------------------------------------------------
LOGO = '<img src=../../../media/NavigatorForever_logo.png style="display:block;width:300px;height:300px;margin:-34px 0 -14px 14px;mix-blend-mode:screen;mask-image:linear-gradient(90deg,#0000,#000 5%,#000 95%,#0000),linear-gradient(#0000 3%,#000 12%,#000 90%,#0000);mask-composite:intersect">'
C["01_hero"] = card("See what is left", "And be shown the way.", "Quests, hidden corners and trainers, beside your map.", scene="s_path.jpg",
    art=fit("window", 440, 36, 622) + hud(751, 366, 24, "King of the Foulweald", far(412), k=1.05), note=NOTE).replace("<h1>", LOGO + '<h1 style="font-size:46px">')

C["16_roads"] = card("Roads, not mountains", "The arrow follows the real roads, passes and bridges.", "In all six capitals it knows the streets too.",
    scene="s_forest.jpg", art=fit("road_ridge", 470, 48, 590))

MAP_X, MAP_Y, MAP_Z, CUT = 440, 176, .98, (128, 78)  # where the map of the film stands, and which piece of it
WAY = [(172, 256)] + ELDARA + [(688, 157)]


def on_map(x, y):
    return MAP_X + 14 + (x - CUT[0]) * MAP_Z, MAP_Y + 14 + (y - CUT[1]) * MAP_Z


def walk(u):
    """Where the player is after the part u of the way, and which way he looks (0 up, 90 right)"""
    long = [math.dist(a, b) for a, b in zip(WAY, WAY[1:])]
    left = u * sum(long)
    for (a, b), d in zip(zip(WAY, WAY[1:]), long):
        if left <= d:
            k = left / d
            return a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k
        left -= d
    return WAY[-1]


def looks(u):
    a, b = walk(max(0, u - .03)), walk(min(1, u + .03))
    return math.degrees(math.atan2(b[0] - a[0], a[1] - b[1]))


def target(t):
    """A click on a place not discovered: the dots and the arrow are there, and both follow the player along the road"""
    on, turn, u = t >= 1.5, part(t, 1.9, 2.6), part(t, 2.7, 6.3)
    there = u >= .985
    x, y = walk(u)
    deg = looks(0) + 75 * (1 - turn) if u <= 0 else looks(u)
    inner = ""
    if on and not there:
        gx, gy = (600 - CUT[0]) * MAP_Z, (60 - CUT[1]) * MAP_Z
        inner += ('<img class=abs src=road_target.png style="left:%.1fpx;top:%.1fpx;width:%.1fpx;mask-image:radial-gradient(circle at 45%% 48%%,#000 30%%,#0000 46%%)">' % (gx, gy, 182 * MAP_Z))
        inner += "".join(dot((px - CUT[0]) * MAP_Z, (py - CUT[1]) * MAP_Z, 11) for px, py in ELDARA if px > x + 5)
    inner += player((x - CUT[0]) * MAP_Z, (y - CUT[1]) * MAP_Z, deg, 36)
    a = '<div class="shot abs" style="left:%dpx;top:%dpx;width:634px;height:340px;overflow:hidden;background:url(road_clean.png) %.1fpx %.1fpx/%.1fpx auto padding-box"><div style="position:relative">%s</div></div>' % (
        MAP_X, MAP_Y, -CUT[0] * MAP_Z, -CUT[1] * MAP_Z, 782 * MAP_Z, inner)
    if on and not there:
        a += hud(757, 26, 75 * (1 - turn), "Tower of Eldara", far(max(12, 3400 * (1 - u))), k=.92)
    elif there:
        a += say("You are there", 757, 98) if t < 7.3 else ""
    tx, ty = on_map(688, 157)
    mx, my = path(t, [(0, 860, 440), (.4, 860, 440), (1.3, tx, ty), (1.9, tx, ty), (2.7, 1010, 470)])
    return card("Click, and go", "Dots on your map and a 3D arrow lead you there.", "Those behind you go out. Leave the way, and it is found anew.",
                scene="s_bones.jpg", art=a + mouse(mx, my, 50), note=NOTE)


C["17_targets"] = Film(target, 7.6, 3.4, fps=10, colours=160)

C["18_minimap"] = card("On both maps", "Follow the dots without opening your map.", kind="top", scene="s_forest.jpg",
    art=shot("road_map", 78, 186, 600, 330, at=(20, 60, 1.02)) + '<img class=abs src=road_minimap.png style="left:722px;top:182px;width:322px;filter:drop-shadow(0 8px 14px #000b)">')

TIP_AT = (795, 304)  # the back gate of Orgrimmar in the film


def passes(t):
    """A click on the small cave of the bar, and the passes are there; the pointer asks one of them where it leads"""
    on = 1.6 <= t < 7.0
    n = "on" if on else "off"
    z = 594 / 360.0
    a = shot("passes_map_" + n, 444, 30, 626, 400, at=(0, 0, z))
    a += '<img class=abs src=passes_bar_%s.png style="left:452px;top:446px;width:610px;height:42px;mask-image:linear-gradient(90deg,#0000,#000 3%%,#000 97%%,#0000)">' % n
    cave = (452 + 324 * 610 / 394.0, 467)
    mx, my = path(t, [(0, 700, 380), (.4, 700, 380), (1.4, cave[0], cave[1]), (2.4, cave[0], cave[1]), (3.4, TIP_AT[0], TIP_AT[1]), (5.7, TIP_AT[0], TIP_AT[1]),
                      (6.6, cave[0], cave[1]), (7.4, cave[0], cave[1]), (7.99, 700, 380)])
    if 3.35 < t < 5.8:
        a += '<img class=abs src=passes_tip.png style="left:468px;top:146px;width:326px;filter:drop-shadow(0 6px 10px #000c)">'
    return card("Hidden passes", "Click the small cave, and your map shows them.", "58 passes and tunnels, 48 on Classic Era. Click one, and the arrow leads there.",
                scene="s_forest.jpg", art=a + mouse(mx, my, 50), note=NOTE)


C["22_passes"] = Film(passes, 8, 4.4, fps=10, colours=160)

C["02_quests"] = card("Nothing left behind", "Your quests for this map on top, the rest below.", "Quests still to pick up, and what they need first: with the Questie addon.",
    scene="s_coast.jpg", art=fit("quests", 440, 36, 318) + fit("quests_later", 772, 56, 312))

C["24_dungeons"] = card("Ready for the dungeon", "Its quests, and the ones to do first, in order.", "Keep them on your screen: click one, and the arrow stays with it.",
    scene="s_ghost.jpg", art=fit("dungeon_open", 440, 36, 318) + fit("tracker", 772, 56, 312, "border-width:0;"))

DZ = 571 / 738  # the dungeon map's size in the card
C["27_dungeon_map"] = card("Inside, too", "The dungeon's own map, with its bosses in their places.", "With Dungeon Book Forever: their faces, and what each one drops.",
    scene="s_ghost.jpg", art=fit("dungeon_map", 468, 36, 603) + '<img class=abs src=boss_loot.png style="left:%.1fpx;top:%.1fpx;width:%.1fpx;box-shadow:0 6px 18px #000c">'
    % (484 + (693 - 364) * DZ, 52 + (541 - 104) * DZ, 372 * DZ))

C["21_entrances"] = card("Where does it lead?", "Green arrows mark every way out of the zone.", "Click one, and the arrow takes you there. Right-click opens the next map.",
    scene="s_dune.jpg", art=shot("entrances_map", 440, 40, 626, 456, at=(24, 94, .84)) + shot("entrances_gate", 830, 300, 236, 168, at=(0, 0, 1.36)))

C["04_detail"] = card("Know it first", "What a quest asks, what it pays and who gives it.", "Start Navigation leads you to its giver.",
    scene="s_path.jpg", art=shot("giver_map", 440, 34, 600, 400, at=(0, 0, .77)) + fit("giver_detail", 712, 246, 350))


def state(deg, title, sub, name, text, corpse=False):
    return hud(0, 0, deg, title, sub, k=1.04, corpse=corpse, color="#ff7a6b" if corpse else "#ffd24a").replace("left:-250.0px", "left:-120px"), name, text


C["06_arrow"] = card("It turns as you turn", "Green ahead, amber to the side, red behind you.", kind="top", scene="s_road.jpg", light=1.2, note=NOTE,
    art='<div class=abs style="left:66px;top:206px;width:988px;display:flex;justify-content:space-between">' + "".join(
        '<div style="position:relative;width:235px;height:290px">%s<div class="abs lab" style="left:0;right:0;top:206px;text-align:center"><div class=gold style="font-size:28px">%s</div>%s</div></div>' % s for s in (
            state(0, "Zul&rsquo;Farrak", far(412), "Ahead", "Keep going"), state(76, "Dirge Quikcleave", far(268), "To your side", "Turn a little"),
            state(180, "Sandsorrow Watch", far(530), "Behind you", "Turn around"), state(324, "Your Corpse", "201 yd&ensp;(~23s)", "When you die", "To your body", True))).replace("width:500px", "width:475px") + '</div>')

STYLES = [(arrow("crest3d", 30), "Crest 3D"), (arrow("gold3d", 0), "Gold 3D"), (arrow("spear3d", 330), "Spear 3D"),
          (arrow("chevron3d", 30), "Chevron 3D"), (arrow("crystal3d", 30), "Crystal 3D"), (arrow("obsidian3d", 0), "Obsidian"),
          (arrow("frost3d", 330), "Frost 3D"), (arrow("drake3d", 30), "Drake 3D"), (compass(-20), "Compass")]
C["07_styles"] = card("Make it yours", "Eight 3D arrows and a bronze compass.", "Move it with Alt + drag. Turn off what you do not need in Settings.",
    art='<div class=abs style="left:450px;top:44px;width:612px;display:grid;grid-template-columns:repeat(3,1fr);row-gap:22px">' + "".join(
        '<div style="text-align:center">%s<div class="lab gold" style="margin-top:6px">%s</div></div>' % (tall(k, 106), n) for k, n in STYLES) + '</div>')


def travel(t):
    """Thunder Bluff to Booty Bay: each step drops out once it is done"""
    where, spot, steps, detail, sub, gold = "Map Pin", None, (), "", "", False
    if t < 1.9:
        words, sub, gold = "1. Teleport", "Stranglethorn Vale (27.0, 77.0)", True
        detail, steps = "Teleport: Undercity", ("Teleport", "Zeppelin", "Flight")
    elif t < 4.6:
        words, sub = "2. Zeppelin", far(210 - 165 * part(t, 2.0, 2.9)) if t < 2.9 else "&ensp;"
        detail, steps = "Zeppelin: Undercity &gt; Grom&rsquo;gol", ("Zeppelin", "Flight")
        spot = (350, 128 + 296 * part(t, 2.9, 4.5))
    elif t < 6.5:
        words, sub = "3. Flight", far(90 - 45 * part(t, 4.6, 5.1)) if t < 5.1 else "&ensp;"
        detail = "Flight: Grom&rsquo;gol &gt; Booty Bay"
        k = part(t, 5.1, 6.4)
        spot = (250 - 40 * k, 150 + 246 * k)
    else:
        words, sub = "Almost there", far(18)
        spot = (208, 398)
    second = t >= 4.6
    cx, cy = (130, 12) if second else (240, 12)  # the piece of the map
    x, y, w, h = 806, 32, 262, 480
    a = ('<div class="shot abs" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx;overflow:hidden;background:url(%s.png) %dpx %dpx padding-box"><div style="position:relative">%s</div></div>'
         % (x, y, w, h, "route_zeppelin" if second else "route_continent", -cx, -cy, player(spot[0] - cx, spot[1] - cy, 190 if second else 180, 34) if spot else ""))
    a += say(words, 618, 78) + hud(618, 158, 0 if t >= 6.5 or gold else 24 * (1 - part(t, 2.0, 2.5)) if not second else 0, where, sub, detail, steps, gold=gold, k=.93)
    return card("The quickest<br>way there", "Flights, zeppelins, boats, your Hearthstone and Mage teleports.", "Weighed against riding there. A step drops out once it is done.",
                scene="s_dune.jpg", light=.62, art=a, note=NOTE)


C["12_travel"] = Film(travel, 7.6, 1.0, fps=10, colours=160)

C["20_flights"] = card("How long is the flight?", "The time stands right under the price.", "Fly there once, and it shows the time your own flight took.",
    scene="s_coast.jpg", art=shot("flight_map", 440, 36, 626, 470, at=(128, 196, 1.27)))

C["08_explore"] = card("No corner<br>unseen", "A pin for every place you have not found.", "Point at one, and only its area lights up. The rest stays hidden.",
    scene="s_bones.jpg", art=shot("hyjal", 440, 84, 626, 388, at=(255, 0, .667)))

C["09_professions"] = card("Learn past 150", "35 trainers, books and quests for all nine professions.", "Yours come first. Click one, and the arrow points at it.",
    scene="s_road.jpg", light=1.15, art=fit("profs", 590, 30, 344))

C["10_timers"] = card("Never out of time", "Timed quests count down on your screen.", "Green once the quest is done, red in the last minute.",
    scene="s_dune.jpg", art='<img class=abs src=timers.png style="left:480px;top:96px;width:572px;filter:drop-shadow(0 8px 14px #000b)">', note=NOTE)

render(C)
