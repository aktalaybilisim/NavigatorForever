"""Navigator Forever's picture cards (CurseForge page and gallery). See gallery.py.

Every game picture is a crop of a real screenshot; src/ keeps the crops. No character name may be in one. The arrows are
the addon's own 3D arrows, rendered large by tools/make_3d_arrows.py.

Two crops are retouched and have no crop() line here, so they must be kept:
- src/timers.png: the Quest Timers window of 121326_082254 with the words of the English client written over the Turkish
  ones and today's shrink button in its corner. Its card says "Drawn illustration". Replace it with a plain crop once
  there is a screenshot of the window in English.
- src/hyjal.png: 120726_111222 (350,165,1496,698) with the tooltip's last line as the addon writes it since 0.3.

src/route_ship.png, route_island.png, route_dalaran.png, route_auberdine.png and steps_boat.png were cut straight from
the running game (no screenshot of them was kept), so they must be kept too. So was src/entrances_bar.png (the info bar of
Orgrimmar before 0.6.2), which no card uses,
and src/tunnel_inside.png (inside the tunnel to Ravenholdt Manor).
"""
import math
import os
import sys

sys.dont_write_bytecode = True
from PIL import Image, ImageDraw

from gallery import ALL, DARK, HERO, LEFT, NOTE, ROOT, SHOTS, SRC, TOP, crop, page, render, scene

LOGO = "../../../media/NavigatorForever_logo.png"  # seen from src/

# ---- crops -------------------------------------------------------------------------------------------------------
scene("121326_112402", (300, 50, 1420, 680), "bg_barrens")
scene("121526_145011", (330, 50, 1414, 660), "bg_coast")
scene("121526_134310", (480, 60, 1560, 667), "bg_forest")
scene("121526_124950", (300, 170, 1250, 704), "bg_dune")
scene("120826_193348", (560, 230, 1400, 703), "bg_ghost")
scene("120626_120453", (300, 60, 1480, 723), "bg_path")

crop("120726_111628", (1142, 168, 1489, 690), "quests")  # the panel, without the window around it
crop("120826_100513", (450, 240, 1604, 842), "window")  # the map with the panel beside it
crop("120726_111840", (1163, 326, 1506, 722), "detail")
crop("121526_135302", (322, 262, 1100, 746), "hinterlands")
crop("120726_111446", (1142, 168, 1489, 690), "profs")
crop("121826_111635", (816, 26, 1098, 153), "steps")  # the compass with the row of steps
crop("121826_111707", (318, 258, 1100, 780), "route_continent")
crop("121826_111704", (318, 258, 1100, 780), "route_zeppelin")
crop("121826_165131", (352, 444, 740, 744), "road_ridge")  # Azshara: down to the road, along it, around the hills
crop("121826_165102", (318, 258, 1100, 780), "road_eldara")
crop("121826_165120", (318, 258, 1100, 780), "road_monument")
crop("121826_165547", (909, 85, 1686, 604), "road_map")  # the same way as on the minimap below
crop("121926_215356", (528, 276, 1304, 792), "road_city")  # Thunder Bluff: over the bridge to The Elder Rise
crop("121926_215322", (26, 162, 674, 806), "flight_map")  # the game's flight map with our line under the price
crop("121926_215322", (359, 562, 606, 643), "flight_tip")
crop("122026_021219", (424, 78, 1216, 688), "entrances_map")  # Orgrimmar with the arrow at its gate, the passes hidden
crop("122026_021219", (751, 581, 901, 681), "entrances_gate")
crop("122026_015638", (684, 178, 1004, 676), "passes_map")  # Kalimdor with its 29 passes and tunnels
crop("122026_015638", (627, 690, 1021, 717), "passes_bar")
crop("122026_021239", (524, 300, 894, 478), "passes_tip")
crop("122026_113356", (540, 64, 1480, 708), "tunnel_gate")  # the tunnel to Ravenholdt Manor, 35 yards ahead
crop("122026_113439", (700, 166, 1212, 444), "tunnel_map")
crop("122026_113657", (400, 28, 1366, 628), "tunnel_manor")  # Ravenholdt Manor, behind the tunnel
crop("122026_155752", (1223, 262, 1564, 775), "dungeon_open")  # the Dungeons list with Blackmaw Hold open
crop("122026_155734", (1223, 396, 1564, 704), "dungeon_list")  # Kalimdor's dungeons
crop("122026_155846", (480, 342, 1220, 826), "giver_map")  # the giver's mark in Azshara and the way to it
crop("122026_155846", (815, 112, 1106, 254), "giver_arrow")
crop("122026_155846", (1232, 397, 1566, 640), "giver_detail")
crop("122026_163349", (497, 108, 1261, 708), "tracker")  # the dungeon's own window, and the arrow of the quest clicked in it
crop("122026_163309", (12, 176, 338, 232), "tracker_small")  # the same window folded down to its title
crop(os.path.join(ROOT, "media", "shot_settings.png"), (824, 206, 1148, 420), "set_explore")
crop(os.path.join(ROOT, "media", "shot_settings.png"), (824, 424, 1148, 604), "set_map")


def minimap(stamp, name):
    """The game's minimap with its frame, cut out of the scene: its corners are cut, and the sun stands over the edge."""
    to, box, k = os.path.join(SRC, name + ".png"), (1690, 2, 1914, 234), 8
    if not os.path.exists(SHOTS % stamp):
        return name
    im = Image.open(SHOTS % stamp).convert("RGB").crop(box).convert("RGBA")
    mask = Image.new("L", (im.width * k, im.height * k))
    d = ImageDraw.Draw(mask)
    x0, y0, x1, y1, c = 5.5, 2, 222.5, 225, 8  # the frame, inside the crop
    d.polygon([(x * k, y * k) for x, y in ((x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1),
                                           (x0, y1 - c), (x0, y0 + c))], fill=255)
    d.ellipse([v * k for v in (0.5, 202.5, 25.5, 229)], fill=255)
    im.putalpha(mask.resize(im.size, Image.LANCZOS))
    im.save(to)
    return name


def arrow(style, deg, corpse=False):
    """One of the addon's arrows, seen large: src/arrow_<style>_<deg>.png. deg: 0 ahead, 90 to the left, 180 behind."""
    name = "arrow_%s_%d%s" % (style, deg, "_corpse" if corpse else "")
    to = os.path.join(SRC, name + ".png")
    if not os.path.exists(to):
        sys.path.insert(0, os.path.join(ROOT, "tools"))
        import make_3d_arrows as m
        rel = math.radians(deg)
        body, core = m.render_frame(style, rel, 640, 460, ss=2)
        tint = (1.0, 0.22, 0.22) if corpse else m.heading_color(rel if rel <= math.pi else rel - 2 * math.pi)
        im = m.composite_tinted(body, core, tint)
        x0, y0, x1, y1 = im.getbbox()
        im.crop((max(0, x0 - 8), max(0, y0 - 8), x1 + 8, y1 + 8)).save(to)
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


def art(name, w, more=""):
    return '<img src=%s.png style="display:block;width:%dpx;%s">' % (name, w, more)


def tall(name, h):
    return '<img src=%s.png style="display:block;height:%dpx;margin:0 auto">' % (name, h)


def hud(name, h, w, where, how_far, color="#ffd24a"):
    """The arrow as it is on the screen: the arrow, where to, how far."""
    return ('<div style="width:%dpx;text-align:center">%s<div style="font-size:40px;color:%s;text-shadow:0 2px 5px #000;margin-top:22px">%s</div>'
            '<div style="font-size:34px;text-shadow:0 2px 5px #000;margin-top:6px">%s</div></div>' % (w, tall(name, h), color, where, how_far))


C = {}

C["01_hero"] = page("bg_barrens", HERO, '''
<img class="abs logo" src=%s style="left:56px;top:24px;width:620px">
<div class=abs style="left:96px;top:676px;width:1060px"><h1>See what is left, and be shown the way</h1>
<p class=s style="width:980px">Quests, undiscovered places and profession trainers beside your map, and a 3D arrow that takes you there by the real roads.</p></div>
<div class=abs style="left:712px;top:200px">%s</div>
<img class="shot abs" src=quests.png style="left:1226px;top:84px;width:600px">''' % (
    LOGO, hud(arrow("crest3d", 25), 250, 470, "Wastewander Justice", "987 yd&ensp;(~2m 21s)")))

C["02_quests"] = page("bg_forest", LEFT, '''<div class=in><div style="width:940px"><h1>Every quest you have not done here</h1>
<p class=s>The quests of the zone your map shows: the ones to pick up, the ones in your Quest Log, and the ones a chain still hides.</p>
<p class=s>Each with its level, XP, money and reputation, in the colour the game gives its difficulty.</p>
<p class=s>A click tells you more. A right-click points the arrow at it.</p>
<p class=s style="color:#ffd24a">Needs the Questie addon.</p></div></div>
<img class="shot abs" src=quests.png style="left:1180px;top:56px;width:644px">''')

C["03_map"] = page("bg_coast", TOP, '''<div class=in><h1>Open your map. It is already there</h1>
<p class=s style="width:1700px">Beside the World Map, in the game&rsquo;s own art. The places you have not discovered are on the map, and the bar below counts what you have done.</p></div>
<img class="shot abs" src=window.png style="left:300px;top:356px;width:1320px">''')

C["04_detail"] = page("bg_path", LEFT, '''<div class=in><div style="width:860px"><h1>Know a quest before you take it</h1>
<p class=s>What it asks for, what it pays, who gives it and where to bring it back.</p>
<p class=s>Which quest comes before it, and which one it opens.</p>
<p class=s>One click sends you to the quest giver, or to the first quest of the chain.</p></div></div>
<img class="shot abs" src=detail.png style="left:1050px;top:92px;width:774px">''')


def row(level, color, name, sub, sub_color="#f1e6d0"):
    return ('<div style="display:flex;gap:18px;padding:17px 0;border-top:1px solid #a07c3a55"><span style="font-size:44px;line-height:1;color:#ffd24a">?</span>'
            '<div style="flex:1"><div style="display:flex;font-size:32px;line-height:1.2;color:%s"><span style="flex:1">[%s] %s</span><span style="color:#bfe3ff">Active</span></div>'
            '<div style="font-size:30px;margin-top:6px;color:%s">%s</div></div></div>' % (color, level, name, sub_color, sub))


C["05_other_zones"] = page("bg_coast", DARK, '''<div class=in><h1>Took it there, do it here</h1>
<p class=s style="width:1680px">Your Quest Log keeps a quest under the zone you took it in. Navigator Forever lists it on the map where its work is, and says where it came from.</p></div>
<img class="shot abs" src=hinterlands.png style="left:96px;top:420px;width:900px">
<div class="plate abs" style="left:1040px;top:417px;width:784px;height:566px;padding:26px 34px">
<div style="display:flex;font-size:38px;color:#fff;margin-bottom:18px"><span style="flex:1">The Hinterlands</span><span style="color:#ffd24a">Active (4)</span></div>'''
    + row(50, "#ffd24a", "Whiskey Slim&rsquo;s Lost Grog", "Stranglethorn Vale", "#66c8ff")
    + row(47, "#6fdc6f", "Testing the Vessel", "Feralas", "#66c8ff")
    + row("50+", "#ffd24a", "The Ancient Egg", "Chain: The Prophecy of Mosh&rsquo;aru")
    + row("55+", "#ff8a4a", "Summoning Shadra", "Chain: The Spider God") + '</div>' + NOTE)


def step(name, where, far, title, text, color="#ffd24a"):
    return ('<div style="width:420px;text-align:center">%s<div style="width:340px;margin:38px auto 0;border-top:1px solid #a07c3a88;padding-top:30px">'
            '<div class=h2>%s</div><div class=lab style="margin-top:10px">%s</div></div></div>' % (hud(name, 216, 420, where, far, color), title, text))


C["06_arrow"] = page("bg_ghost", ALL, '''<div class=in><h1>An arrow that knows the way</h1>
<p class=s style="width:1700px">It turns as you turn, and tells you how far it is and how long it will take. It hides in a fight and is gone when you arrive.</p></div>
<div class="abs row" style="left:76px;top:392px;width:1768px;justify-content:space-between;align-items:flex-start">'''
    + step(arrow("crest3d", 0), "Zul&rsquo;Farrak", "412 yd&ensp;(~59s)", "Green", "Straight ahead")
    + step(arrow("crest3d", 75), "Dirge Quikcleave", "268 yd&ensp;(~38s)", "Amber", "Off to one side")
    + step(arrow("crest3d", 180), "Sandsorrow Watch", "530 yd&ensp;(~1m 16s)", "Red", "Behind you, turn around")
    + step(arrow("crest3d", 325, True), "Your Corpse", "201 yd&ensp;(~23s)", "When you die", "The way back to your body", "#ff6a5a")
    + '</div>' + NOTE)

STYLES = [(arrow("crest3d", 30), "Crest 3D"), (arrow("gold3d", 0), "Gold 3D"), (arrow("spear3d", 330), "Spear 3D"),
          (arrow("chevron3d", 30), "Chevron 3D"), (arrow("crystal3d", 30), "Crystal 3D"), (arrow("obsidian3d", 0), "Obsidian"),
          (arrow("frost3d", 330), "Frost 3D"), (arrow("drake3d", 30), "Drake 3D"), (compass(-20), "Compass")]


def looks(some):
    return '<div style="display:flex;justify-content:center;gap:24px;margin-bottom:34px">%s</div>' % "".join(
        '<div style="width:330px;text-align:center">%s<div class=h2 style="margin-top:20px">%s</div></div>' % (tall(k, 210), n) for k, n in some)


C["07_styles"] = page("bg_dune", DARK, '''<div class=in><h1>Eight 3D arrows and a compass</h1>
<p class=s style="width:1640px">Pick the one you like in Settings. Put it where you want it with Alt + drag.</p></div>
<div class=abs style="left:0;top:360px;width:1920px">''' + looks(STYLES[:5]) + looks(STYLES[5:]) + '</div>')

C["08_explore"] = page("bg_barrens", TOP, '''<div class=in><h1>No corner left undiscovered</h1>
<p class=s style="width:1720px">A pin for every place you have not found yet. Point at one and its area lights up, while the rest of the map stays hidden. One click guides you to the nearest.</p></div>
<img class="shot abs" src=hyjal.png style="left:242px;top:370px;width:1436px">''')

C["09_professions"] = page("bg_path", LEFT, '''<div class=in><div style="width:940px"><h1>Where to learn past 150 and 225</h1>
<p class=s>All 35 book sellers, trainers, quests and specializations, for all nine professions, on both sides.</p>
<p class=s>It knows your professions and shows those first. Look at the others to plan ahead.</p>
<p class=s>Click one: its zone opens and the arrow points at it.</p></div></div>
<img class="shot abs" src=profs.png style="left:1180px;top:56px;width:644px">''')

C["10_timers"] = page("bg_dune", LEFT, '''<div class=in><div style="width:800px"><h1>Timed quests, always in sight</h1>
<p class=s>While a quest timer runs, a small window counts it down, with your map closed too.</p>
<p class=s>Blue while there is time, green once the quest is complete, red in its last minute.</p>
<p class=s>Drag it where you like, or shrink it to one line.</p></div></div>
<img class="shot abs" src=timers.png style="left:960px;top:250px;width:880px">''' + NOTE.replace("<div ", '<div style="background:#120d09cc;padding:4px 14px" '))

C["11_settings"] = page("bg_forest", TOP, '''<div class=in><h1>Keep what you use, turn off the rest</h1>
<p class=s style="width:1640px">Switch each feature on or off on the Settings tab of the same panel. It has a search box of its own.</p></div>
<div class=abs style="left:96px;top:340px;width:840px"><img class=shot src=set_explore.png style="width:840px"><div class=lab style="margin-top:22px">What your map shows</div></div>
<div class=abs style="left:984px;top:340px;width:840px"><img class=shot src=set_map.png style="width:840px"><div class=lab style="margin-top:22px">What the panel shows</div></div>''')

# Both without a drawn frame: the map brings the game's own parchment edge
BARE = "display:block;filter:drop-shadow(0 16px 26px #000c)"

C["12_travel"] = page("bg_path", LEFT, '''<div class=in><div style="width:800px"><h1>Far away? It finds the quickest way</h1>
<p class=s>Flights, zeppelins, boats, your Hearthstone and a Mage&rsquo;s teleports, weighed against riding there.</p>
<p class=s>The steps stand below the arrow, and each one drops out once it is done.</p></div></div>
<img class=abs src=steps.png style="left:96px;top:650px;width:760px;%s">
<img class=abs src=route_continent.png style="left:930px;top:300px;width:930px;%s">''' % (BARE, BARE))

C["13_route"] = page("bg_path", DARK, '''<div class=in><h1>The whole way, drawn on your map</h1>
<p class=s style="width:1720px">Dots lead from stop to stop: <span style="color:#ffd24a">gold</span> on foot, <span style="color:#7cc4ff">blue</span> in flight, <span style="color:#6ff0b0">green</span> by zeppelin or boat. At each stop stands what you take there.</p></div>
<div class=abs style="left:96px;top:372px;width:846px"><img src=route_ship.png style="width:846px;%s"><div class=lab style="margin-top:20px">A flight to Ratchet, then the boat</div></div>
<div class=abs style="left:978px;top:372px;width:846px"><img src=route_zeppelin.png style="width:846px;%s"><div class=lab style="margin-top:20px">The zeppelin to Grom&rsquo;gol, then a flight to Booty Bay</div></div>''' % (BARE, BARE))

C["14_island"] = page("bg_coast", LEFT, '''<div class=in><div style="width:800px"><h1>From Zephras&nbsp;Isle to anywhere</h1>
<p class=s>Roads and bridges lead to your side&rsquo;s skyboat: to Dalaran for the Alliance, to Thunder Bluff for the Horde.</p>
<p class=s>Every step after that is there too, up to the target.</p></div></div>
<img class=abs src=steps_boat.png style="left:96px;top:690px;width:780px;%s">
<img class=abs src=route_island.png style="left:930px;top:300px;width:930px;%s">''' % (BARE, BARE))

C["15_alliance"] = page("bg_coast", DARK, '''<div class=in><h1>Two continents, one way</h1>
<p class=s style="width:1720px">From Zephras Isle to Ashenvale: skyboat, flight, boat, flight. Each map shows its part of the way, with the ship of your side at every dock.</p></div>
<div class=abs style="left:96px;top:372px;width:846px"><img src=route_dalaran.png style="width:846px;%s"><div class=lab style="margin-top:20px">Off at Dalaran, a flight to Menethil Harbor</div></div>
<div class=abs style="left:978px;top:372px;width:846px"><img src=route_auberdine.png style="width:846px;%s"><div class=lab style="margin-top:20px">The boat to Auberdine, a flight to Astranaar</div></div>''' % (BARE, BARE))

C["16_roads"] = page("bg_path", LEFT, '''<div class=in><div style="width:780px"><h1>It takes the road, not the mountain</h1>
<p class=s>What you walk or ride follows the real roads, valleys, bridges and tunnels of the world.</p>
<p class=s>The arrow points along the road. The distance and the time are the ones along it too.</p>
<p class=s style="color:#ffd24a">Both continents on WoW Forever and Classic&nbsp;Era, and Zephras Isle on WoW Forever.</p></div></div>
<img class="shot abs" src=road_ridge.png style="left:930px;top:180px;width:894px">''')

C["17_targets"] = page("bg_barrens", DARK, '''<div class=in><h1>Pick a target. The way is there</h1>
<p class=s style="width:1720px">A quest, a place to discover, a trainer or a pin of your own: golden dots lead there from where you stand, and the way is drawn anew when you leave it.</p></div>
<div class=abs style="left:96px;top:372px;width:846px"><img src=road_eldara.png style="width:846px;%s"><div class=lab style="margin-top:20px">To the Tower of Eldara, north of the bay</div></div>
<div class=abs style="left:978px;top:372px;width:846px"><img src=road_monument.png style="width:846px;%s"><div class=lab style="margin-top:20px">To Ravencrest Monument, in the south</div></div>''' % (BARE, BARE))

C["18_minimap"] = page("bg_forest", DARK, '''<div class=in><h1>On your map, and on your minimap</h1>
<p class=s style="width:1720px">The dots stand still on the ground while you walk along them, and those behind you go out. You can follow the road without opening your map.</p></div>
<div class=abs style="left:96px;top:388px;width:900px"><img src=road_map.png style="width:900px;%s"><div class=lab style="margin-top:20px">The World Map</div></div>
<div class=abs style="left:1120px;top:356px;width:620px"><img src=%s.png style="width:620px;%s"><div class=lab style="margin-top:10px;padding-left:20px">The minimap, on the same spot</div></div>''' % (
    BARE, minimap("121826_165547", "road_minimap"), BARE))
minimap("122026_113356", "tunnel_minimap")
minimap("122026_113616", "tunnel_minimap_inside")

C["19_cities"] = page("bg_dune", LEFT, '''<div class=in><div style="width:790px"><h1>Through the city, over the bridge</h1>
<p class=s>In all six capitals the way follows the streets, bridges, ramps and tunnels, up to the one you are looking for.</p>
<p class=s>Coming from outside, it leads through the gate and on to the door.</p>
<p class=s style="color:#ffd24a">Orgrimmar, Thunder Bluff, Undercity, Stormwind, Ironforge and Darnassus.</p></div></div>
<img class=abs src=road_city.png style="left:930px;top:340px;width:930px;%s">''' % BARE)

C["20_flights"] = page("bg_path", LEFT, '''<div class=in><div style="width:760px"><h1>Know how long the flight takes</h1>
<p class=s>Point at a place on the flight map. The time stands right under the price, with the stops on the way.</p>
<p class=s>Fly there once, and from then on it shows the time your own flight took.</p></div></div>
<img class="shot abs" src=flight_tip.png style="left:96px;top:690px;width:740px">
<img class="shot abs" src=flight_map.png style="left:916px;top:76px;width:928px">''')

C["21_entrances"] = page("bg_forest", LEFT, '''<div class=in><div style="width:740px"><h1>Where does this road lead?</h1>
<p class=s>A green arrow marks each road, gate, bridge and lift into the next zone. Point at it to see where it goes, and the levels there.</p>
<p class=s>Click it, and the 3D arrow takes you there. Right-click opens the next map.</p></div></div>
<img class="shot abs" src=entrances_gate.png style="left:96px;top:676px;width:470px">
<img class="shot abs" src=entrances_map.png style="left:900px;top:166px;width:948px">''')

C["22_passes"] = page("bg_coast", LEFT, '''<div class=in><div style="width:800px"><h1>The ways your map does not draw</h1>
<p class=s>58 passes and tunnels, 48 on Classic Era. Point at one to see what it links, click it and the 3D arrow takes you there.</p>
<p class=s>They stay hidden until you click the small cave on the bar under the map.</p></div></div>
<img class="shot abs" src=passes_tip.png style="left:96px;top:664px;width:640px">
<img class="shot abs" src=passes_map.png style="left:1200px;top:50px;width:570px">
<img class="shot abs" src=passes_bar.png style="left:1115px;top:968px;width:740px">''')

C["23_tunnel"] = page("bg_forest", LEFT, '''<div class=in><div style="width:740px"><h1>Through the hidden tunnel</h1>
<p class=s>Click a pass or a tunnel on the map, and the 3D arrow leads you to its mouth. Your minimap marks it too.</p>
<p class=s style="color:#ffd24a">Here: in through the hills of Hillsbrad, out at Ravenholdt Manor.</p></div></div>
<img class="shot abs" src=tunnel_map.png style="left:96px;top:620px;width:750px">
<img class="shot abs" src=tunnel_gate.png style="left:890px;top:44px;width:966px">
<img class=abs src=tunnel_minimap.png style="left:1586px;top:416px;width:280px;%s">
<img class="shot abs" src=tunnel_inside.png style="left:890px;top:732px;width:474px">
<img class=abs src=tunnel_minimap_inside.png style="left:1196px;top:858px;width:172px;%s">
<img class="shot abs" src=tunnel_manor.png style="left:1382px;top:732px;width:474px">''' % (BARE, BARE))

C["24_dungeons"] = page("bg_path", LEFT, '''<div class=in><div style="width:640px"><h1>Pick a dungeon, see what to do for it</h1>
<p class=s style="width:540px">Its quests, the ones you must do first, in their order, and the ones you already have.</p>
<p class=s style="width:540px;color:#ffd24a">Horde and Alliance each see their own.</p></div></div>
<img class="shot abs" src=dungeon_list.png style="left:660px;top:530px;width:530px">
<img class="shot abs" src=dungeon_open.png style="left:1220px;top:60px;width:640px">''')

C["25_givers"] = page("bg_dune", LEFT, '''<div class=in><div style="width:700px"><h1>One click shows who gives it</h1>
<p class=s>The map goes to the quest giver and marks the spot. Start Navigation, and the 3D arrow and the dots on your map lead you there.</p></div></div>
<img class="shot abs" src=giver_detail.png style="left:96px;top:620px;width:560px">
<img class="shot abs" src=giver_map.png style="left:850px;top:50px;width:1000px">
<img class="shot abs" src=giver_arrow.png style="left:1180px;top:742px;width:600px">''')

C["26_tracker"] = page("bg_forest", LEFT, '''<div class=in><div style="width:640px"><h1>Your dungeon's quests, beside you</h1>
<p class=s style="width:560px">They stay on your screen with the map closed, down to the last one.</p>
<p class=s style="width:560px">Click one, and the 3D arrow stays with it: to its giver, to what it asks for, to where you turn it in, and on to the next.</p></div></div>
<img class="shot abs" src=tracker.png style="left:745px;top:100px;width:1120px">
<img class="shot abs" src=tracker_small.png style="left:96px;top:870px;width:590px">''')

render(C)
