-- Unit tests for NavigatorForever's pure modules (Data.lua, MapData.lua, Explore.lua).
local dir = "%DIR%"
local ns = {}
assert(loadfile(dir .. "/Data.lua"))("NavigatorForever", ns)
assert(loadfile(dir .. "/MapData.lua"))("NavigatorForever", ns)
assert(loadfile(dir .. "/Explore.lua"))("NavigatorForever", ns)

local E = ns.Explore
local bad = 0
local function case(got, want, what)
	local ok = got == want
	if not ok then bad = bad + 1 end
	print(string.format("%s %-48s -> %s%s", ok and "ok  " or "FAIL", what, tostring(got),
		ok and "" or ("   (expected " .. tostring(want) .. ")")))
end

-- 1. Turkish font fallback ns.T
ns.realLetters = false
case(ns.T("Keşif noktaları: Şanlıurfa, Ğ, İ, ç ö ü"), "Kesif noktalari: Sanliurfa, G, I, ç ö ü", "ns.T maps s/g/i and keeps c/o/u")
ns.realLetters = true
case(ns.T("Keşif ğ ı Ş İ"), "Keşif ğ ı Ş İ", "ns.T preserves letters when realLetters=true")
ns.realLetters = false

-- 2. MapData coverage for WoW Forever and Classic Era
local fMulgore = E.getArtData(1200, true)
local cMulgore = E.getArtData(1200, false)
case(fMulgore ~= nil and #fMulgore.overlays == 15, true, "Forever Mulgore (art 1200) has 15 tiled overlays")
case(cMulgore ~= nil and #cMulgore.overlays == 14, true, "Classic Era Mulgore (art 1200) has 14 overlays")

local zephrasArt = E.getZoneArtID(2521, true)
local zephras = E.getArtData(zephrasArt, true)
case(zephras ~= nil and #zephras.overlays > 10, true, "Forever Zephras Isle (2521) has overlays")

local riverglades = E.getArtData(E.getZoneArtID(2548, true), true)
case(riverglades ~= nil and #riverglades.overlays > 5, true, "Forever Riverglades (2548) has overlays")

local hyjal = E.getArtData(E.getZoneArtID(2482, true), true)
case(hyjal ~= nil and #hyjal.overlays > 5, true, "Forever Mount Hyjal (2482) has overlays")

local shendralas = E.getArtData(E.getZoneArtID(2652, true), true)
case(shendralas ~= nil and #shendralas.overlays > 3, true, "Forever Shen'dralas (2652) has overlays")

-- 3. Zone exploration analysis (partial vs complete)
local elwynnArt = E.getZoneArtID(1429, true)
local elwynn = E.getArtData(elwynnArt, true)
case(elwynn ~= nil and #elwynn.overlays > 5, true, "Forever Elwynn Forest (1429) loaded")

local firstOv = elwynn.overlays[1]
local mockExplored = {
	{ textureWidth = firstOv[1], textureHeight = firstOv[2], offsetX = firstOv[3], offsetY = firstOv[4] },
}
local res = E.analyzeZone(elwynn, mockExplored, nil)
case(res.total == #elwynn.overlays, true, "analyzeZone total matches overlay count")
case(res.explored, 1, "analyzeZone marks 1 explored overlay")
case(res.remaining, #elwynn.overlays - 1, "analyzeZone remaining = total - 1")
case(#res.unexplored, #elwynn.overlays - 1, "unexplored list matches remaining")
case(res.unexplored[1].nx > 0 and res.unexplored[1].nx < 1, true, "discovery point nx in (0,1)")
case(res.unexplored[1].ny > 0 and res.unexplored[1].ny < 1, true, "discovery point ny in (0,1)")
case(type(res.unexplored[1].areaName) == "string" and #res.unexplored[1].areaName > 0, true, "discovery point has areaName")

-- 4. Nearest point finder
local pts = {
	{ nx = 0.1, ny = 0.1, areaName = "Far" },
	{ nx = 0.52, ny = 0.48, areaName = "Near" },
	{ nx = 0.9, ny = 0.9, areaName = "OtherFar" },
}
local nearest = E.findNearest(pts, 0.5, 0.5)
case(nearest and nearest.areaName, "Near", "findNearest picks closest discovery point")

-- 5. Compass relative angle (0 = straight ahead, -pi/2 = turn right, +pi/2 = turn left)
local pi = math.pi
local aNorth = E.relativeAngle(0.5, 0.5, 0.5, 0.2, 0) -- facing N, target N
case(math.abs(aNorth) < 0.01, true, "relativeAngle ahead = 0")
local aEast = E.relativeAngle(0.5, 0.5, 0.8, 0.5, 0) -- facing N, target E -> -pi/2 (turn right)
case(math.abs(aEast + pi / 2) < 0.01, true, "relativeAngle target East while facing North = -pi/2")
local aWest = E.relativeAngle(0.5, 0.5, 0.2, 0.5, 0) -- facing N, target W -> +pi/2 (turn left)
case(math.abs(aWest - pi / 2) < 0.01, true, "relativeAngle target West while facing North = +pi/2")

local gr, gg, gb = E.headingColor(0.05)
case(gg > 0.9 and gr < 0.3, true, "headingColor ahead is emerald green")
local yr, yg = E.headingColor(1.4)
case(yr > 0.95 and yg > 0.75, true, "headingColor side is warm gold")
local rr, rg = E.headingColor(2.9)
case(rr > 0.9 and rg < 0.35, true, "headingColor behind is crimson red")

-- 5b. Verified Zone Info (Quest Levels, Faction Skew, Fishing Skill)
local stv = ns.ZONE_INFO[1434]
case(stv ~= nil and stv.fishMin == 130 and stv.fishMax == 225 and stv.fishSub ~= nil, true, "STV has verified 130/225 fishing + Jaguero subzone")
local shen = ns.ZONE_INFO[2652]
case(shen ~= nil and shen.minLvl == 38 and shen.maxLvl == 45 and shen.fishMin == 130, true, "Shen'dralas has verified 38-45 levels & 130/225 fishing")
local hyjalInfo = ns.ZONE_INFO[2482]
case(hyjalInfo ~= nil and hyjalInfo.minLvl == 55 and hyjalInfo.maxLvl == 60 and hyjalInfo.fishMin == 330, true, "Mount Hyjal has verified 55-60 levels & 330/425 fishing")
local badlands = ns.ZONE_INFO[1418]
case(badlands ~= nil and badlands.fishMin == nil, true, "Badlands correctly marked waterless (fishMin=nil)")

local aMin, aMax = E.resolveZoneLevels(ns.ZONE_INFO[1424], 1) -- Hillsbrad Alliance
local hMin, hMax = E.resolveZoneLevels(ns.ZONE_INFO[1424], 2) -- Hillsbrad Horde
case(aMin == 27 and aMax == 37 and hMin == 20 and hMax == 32, true, "resolveZoneLevels honors Alliance vs Horde Hillsbrad skew")

local fr1, fg1 = E.fishingColor(130, 225, 250)
case(fg1 > 0.85 and fr1 < 0.35, true, "fishingColor >= fishMax is emerald green")
local fr2, fg2 = E.fishingColor(130, 225, 160)
case(fr2 > 0.95 and fg2 > 0.75, true, "fishingColor between min and max is gold")
local fr3, fg3 = E.fishingColor(130, 225, 80)
case(fr3 > 0.9 and fg3 < 0.35, true, "fishingColor < fishMin is red")

local qr1, qg1 = E.questProgressColor(10, 10)
case(qg1 > 0.85 and qr1 < 0.35, true, "questProgressColor 100% is emerald green")
local qr2, qg2 = E.questProgressColor(5, 10)
case(qr2 > 0.95 and qg2 > 0.75, true, "questProgressColor in progress is gold")

-- 5c. Clear human-readable distance (m/km in TR, yd in EN) & live ETA
case(E.formatDistance(400, true), "366 m", "formatDistance TR meters (<1 km)")
case(E.formatDistance(1619, true), "1.5 km", "formatDistance TR kilometers (>=1 km)")
case(E.formatDistance(400, false), "400 yd", "formatDistance EN yards")
case(E.formatDistance(1619, false), "1.6k yd", "formatDistance EN k-yards")
case(E.formatETA(210, 7.0, true), "~30 sn", "formatETA TR seconds at run speed")
case(E.formatETA(980, 7.0, true), "~2 dk 20 sn", "formatETA TR minutes+seconds")
case(E.formatETA(980, 14.0, false), "~1m 10s", "formatETA EN halved on 100% mount")

-- 5d. All 9 new WoW Forever dungeons present and tagged foreverOnly
local foreverDungeons = 0
for _, list in pairs(ns.DUNGEONS) do
	for i = 1, #list do
		if list[i][7] == true then foreverDungeons = foreverDungeons + 1 end
	end
end
case(foreverDungeons, 9, "All 9 new WoW Forever dungeons present & tagged foreverOnly")
case(ns.DUNGEONS[1434][1][3], "The Drowned City", "Stranglethorn Vale includes The Drowned City")
case(ns.DUNGEONS[2548][1][3], "Krol'dok Stronghold", "Riverglades includes Krol'dok Stronghold")

-- 6. /way coordinate parser
local wx, wy, wl = E.parseWayCommand("45.2, 61.8 Goldshire Inn")
case(math.abs(wx - 0.452) < 0.0001 and math.abs(wy - 0.618) < 0.0001 and wl == "Goldshire Inn", true, "parseWayCommand comma + label")
local wx2, wy2, wl2 = E.parseWayCommand("12 88")
case(math.abs(wx2 - 0.12) < 0.0001 and math.abs(wy2 - 0.88) < 0.0001 and wl2 == nil, true, "parseWayCommand space without label")
case(E.parseWayCommand("150 20"), nil, "parseWayCommand rejects out-of-range coords")

-- 7. Tile slicing math
local slices = E.computeTileSlices(300, 300, 100, 50, 256, 256, { 101, 102, 103, 104 })
case(#slices, 4, "computeTileSlices splits 300x300 into 4 tiles")
case(slices[1].pxW == 256 and slices[1].pxH == 256 and slices[1].offX == 100 and slices[1].offY == -50, true, "slice 1 dimensions & offset")
case(slices[4].pxW == 44 and slices[4].pxH == 44 and slices[4].fid == 104, true, "slice 4 remainder & fileDataID")

-- 8. Flight master projection sanity (The Barrens 1413 has Crossroads and Ratchet)
local barrensFl = E.getFlightsForMap(1413, true)
local foundRatchet = false
if barrensFl then
	for i = 1, #barrensFl do
		if barrensFl[i][4]:find("Ratchet") then
			foundRatchet = (barrensFl[i][1] > 0.55 and barrensFl[i][1] < 0.70 and barrensFl[i][2] > 0.30 and barrensFl[i][2] < 0.45)
		end
	end
end
case(foundRatchet, true, "Ratchet flight master sits cleanly on The Barrens (63, 37)")

-- 9. Exact WoW quest difficulty colors (Level 46 player, greenRange 9: <=37 gray, 38-43 green, 44-48 yellow, 49-50 orange, 51+ red)
local gr1, gg1, gb1 = E.questDifficultyColor(31, 46, 9)
case(math.abs(gr1 - 0.62) < 0.01 and math.abs(gg1 - 0.62) < 0.01 and math.abs(gb1 - 0.62) < 0.01, true, "questDifficultyColor Lv 31 for Lv 46 is gray")
local gr2, gg2, gb2 = E.questDifficultyColor(37, 46, 9)
case(math.abs(gr2 - 0.62) < 0.01 and math.abs(gg2 - 0.62) < 0.01 and math.abs(gb2 - 0.62) < 0.01, true, "questDifficultyColor Lv 37 (boundary) for Lv 46 is gray")
local gr3, gg3, gb3 = E.questDifficultyColor(41, 46, 9)
case(gg3 > gr3 and gg3 > gb3, true, "questDifficultyColor Lv 41 for Lv 46 is green")
local gr4, gg4, gb4 = E.questDifficultyColor(45, 46, 9)
case(gr4 > 0.9 and gg4 > 0.8 and gb4 < 0.3, true, "questDifficultyColor Lv 45 for Lv 46 is yellow")
local gr5, gg5, gb5 = E.questDifficultyColor(50, 46, 9)
case(gr5 > 0.9 and gg5 >= 0.45 and gg5 <= 0.60 and gb5 < 0.35, true, "questDifficultyColor Lv 50 for Lv 46 is orange")
local gr6, gg6, gb6 = E.questDifficultyColor(52, 46, 9)
case(gr6 > 0.9 and gg6 < 0.3 and gb6 < 0.3, true, "questDifficultyColor Lv 52 for Lv 46 is red")

print(bad == 0 and "ALL UNIT CASES PASS" or (bad .. " UNIT CASE(S) FAILED"))
if bad > 0 then error("unit cases failed") end
