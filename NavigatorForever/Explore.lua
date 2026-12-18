local ADDON, ns = ...

-- Pure exploration and coordinate math (no WoW UI calls), fully unit-testable outside the game.
local Explore = {}
ns.Explore = Explore

local floor, ceil, sqrt, atan2, pi = math.floor, math.ceil, math.sqrt, (math.atan2 or math.atan), math.pi

-- Exact string key matching C_MapExplorationInfo.GetExploredMapTextures() entries.
function Explore.overlayKey(w, h, x, y)
	return tostring(w) .. ":" .. tostring(h) .. ":" .. tostring(x) .. ":" .. tostring(y)
end

function Explore.overlayPosKey(x, y)
	return "xy:" .. tostring(x) .. ":" .. tostring(y)
end

-- Parse comma-separated FileDataIDs ("7938956,7938957") into an array of numbers (cached on the tuple).
function Explore.getFileDataIDs(ov)
	if ov._fids then return ov._fids end
	local list = {}
	local raw = ov[10]
	if type(raw) == "string" then
		for id in raw:gmatch("%d+") do
			list[#list + 1] = tonumber(id)
		end
	elseif type(raw) == "table" then
		for i = 1, #raw do
			list[i] = raw[i]
		end
	end
	ov._fids = list
	return list
end

-- Select the right overlay table for the active client (Forever vs Classic Era).
function Explore.getArtData(artID, isForever)
	if not artID then return nil end
	local primary = isForever and ns.MAP_OVERLAYS_FOREVER or ns.MAP_OVERLAYS_CLASSIC
	local secondary = isForever and ns.MAP_OVERLAYS_CLASSIC or ns.MAP_OVERLAYS_FOREVER
	if primary and primary[artID] then return primary[artID] end
	if secondary and secondary[artID] then return secondary[artID] end
	return nil
end

function Explore.getZoneArtID(mapID, isForever, liveArtID)
	if liveArtID and Explore.getArtData(liveArtID, isForever) then
		return liveArtID
	end
	local z2a = isForever and ns.ZONE_ART_FOREVER or ns.ZONE_ART_CLASSIC
	if z2a and z2a[mapID] then return z2a[mapID] end
	local alt = isForever and ns.ZONE_ART_CLASSIC or ns.ZONE_ART_FOREVER
	if alt and alt[mapID] then return alt[mapID] end
	return liveArtID
end

function Explore.getFlightsForMap(mapID, isForever)
	local tbl = isForever and ns.FLIGHT_MASTERS_FOREVER or ns.FLIGHT_MASTERS_CLASSIC
	if tbl and tbl[mapID] then return tbl[mapID] end
	return nil
end

function Explore.getContinentZones(parentMapID, isForever)
	local tbl = isForever and ns.CONTINENT_ZONES_FOREVER or ns.CONTINENT_ZONES_CLASSIC
	if tbl and tbl[parentMapID] then return tbl[parentMapID] end
	return nil
end

-- Build a lookup table of already-explored overlay keys from C_MapExplorationInfo.GetExploredMapTextures().
function Explore.buildExploredSet(exploredTextures)
	local set = {}
	if type(exploredTextures) ~= "table" then return set end
	for i = 1, #exploredTextures do
		local info = exploredTextures[i]
		if info and info.offsetX and info.offsetY then
			if info.textureWidth and info.textureHeight then
				set[Explore.overlayKey(info.textureWidth, info.textureHeight, info.offsetX, info.offsetY)] = true
			end
			-- Verified unique per map across all 85 Forever + Classic zones (protects against tile padding diffs)
			set[Explore.overlayPosKey(info.offsetX, info.offsetY)] = true
		end
	end
	return set
end

-- Resolve localized area name via resolver (C_Map.GetAreaInfo) with fallback to DB2 AreaTable name.
local function resolveAreaName(areaID, resolver)
	if not areaID or areaID == 0 then return nil end
	if resolver then
		local ok, name = pcall(resolver, areaID)
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return ns.AREA_NAMES and ns.AREA_NAMES[areaID] or ("Area #" .. tostring(areaID))
end

-- Analyze a zone's exploration status: returns counts, percentage, unexplored points and explored points.
function Explore.analyzeZone(artData, exploredTextures, areaNameResolver)
	if not artData or not artData.overlays then
		return nil
	end
	local lw = artData.lw or 1002
	local lh = artData.lh or 668
	local exploredSet = Explore.buildExploredSet(exploredTextures)
	local overlays = artData.overlays

	local unexplored = {}
	local exploredList = {}
	local total = #overlays

	for i = 1, total do
		local ov = overlays[i]
		local w, h, x, y = ov[1], ov[2], ov[3], ov[4]
		local hl, ht, hr, hb = ov[5], ov[6], ov[7], ov[8]
		local areaID = ov[9]
		local extraIDs = ov[11]
		local key = Explore.overlayKey(w, h, x, y)
		local isExplored = (exploredSet[key] == true) or (exploredSet[Explore.overlayPosKey(x, y)] == true)

		local cx = (hl + hr) * 0.5
		local cy = (ht + hb) * 0.5
		local nx = cx / lw
		local ny = cy / lh
		if nx < 0.01 then nx = 0.01 elseif nx > 0.99 then nx = 0.99 end
		if ny < 0.01 then ny = 0.01 elseif ny > 0.99 then ny = 0.99 end

		local areaName = resolveAreaName(areaID, areaNameResolver) or ("#" .. tostring(i))
		local extraNames = nil
		if extraIDs and #extraIDs > 0 then
			extraNames = {}
			for j = 1, #extraIDs do
				local en = resolveAreaName(extraIDs[j], areaNameResolver)
				if en and en ~= areaName then
					extraNames[#extraNames + 1] = en
				end
			end
			if #extraNames == 0 then extraNames = nil end
		end

		local point = {
			idx = i,
			key = key,
			explored = isExplored,
			w = w, h = h, x = x, y = y,
			lw = lw, lh = lh,
			hl = hl, ht = ht, hr = hr, hb = hb,
			cx = cx, cy = cy,
			nx = nx, ny = ny,
			nl = hl / lw, nt = ht / lh, nr = hr / lw, nb = hb / lh,
			areaID = areaID,
			areaName = areaName,
			extraNames = extraNames,
			fileDataIDs = Explore.getFileDataIDs(ov),
		}
		if isExplored then
			exploredList[#exploredList + 1] = point
		else
			unexplored[#unexplored + 1] = point
		end
	end

	local exploredCount = #exploredList
	local remaining = #unexplored
	local percent = total > 0 and floor((exploredCount / total) * 100 + 0.5) or 100

	return {
		mapID = artData.mapID,
		lw = lw,
		lh = lh,
		total = total,
		explored = exploredCount,
		remaining = remaining,
		percent = percent,
		unexplored = unexplored,
		exploredList = exploredList,
	}
end

-- Find the nearest point in `points` from normalized position (px, py).
-- Uses aspect-aware distance (zone maps are ~1.5:1 width:height).
function Explore.findNearest(points, px, py)
	if not points or #points == 0 then return nil, nil end
	px = px or 0.5
	py = py or 0.5
	local best, bestDist = nil, nil
	for i = 1, #points do
		local p = points[i]
		local dx = (p.nx - px) * 1.5
		local dy = (p.ny - py)
		local d = sqrt(dx * dx + dy * dy)
		if not bestDist or d < bestDist then
			best = p
			bestDist = d
		end
	end
	return best, bestDist
end

-- Compute bearing angle (radians, 0 = straight ahead relative to player facing) for directional compass HUD.
-- In WoW: facing 0 = North, pi/2 = West, pi = South, 3*pi/2 = East (counter-clockwise from North).
-- Map coords: nx increases East, ny increases South.
function Explore.relativeAngle(px, py, tx, ty, facing, worldW, worldH)
	if not px or not py or not tx or not ty then return 0 end
	local aspect = (worldW and worldH and worldW > 0 and worldH > 0) and (worldW / worldH) or 1.5
	local east = (tx - px) * aspect
	local north = (py - ty)
	-- World angle counter-clockwise from North: East is -pi/2, West is +pi/2
	local targetAngle = atan2(-east, north)
	local rel = targetAngle - (facing or 0)
	-- Normalize to [-pi, pi]
	while rel > pi do rel = rel - 2 * pi end
	while rel < -pi do rel = rel + 2 * pi end
	return rel
end

-- The same angle from world distances in yards (world x grows to the north, y to the west).
function Explore.worldAngle(north, west, facing)
	local rel = atan2(west, north) - (facing or 0)
	while rel > pi do rel = rel - 2 * pi end
	while rel < -pi do rel = rel + 2 * pi end
	return rel
end

-- Dynamic arrow color by heading alignment (TomTom-style):
-- straight ahead -> bright emerald green, angled -> gold/amber, behind -> crimson red.
function Explore.headingColor(relAngle)
	local a = math.abs(relAngle or 0)
	if a <= 0.30 then
		return 0.22, 0.96, 0.44
	elseif a <= 1.40 then
		local t = (a - 0.30) / 1.10
		return 0.22 + (1.00 - 0.22) * t, 0.96 + (0.82 - 0.96) * t, 0.44 + (0.20 - 0.44) * t
	elseif a <= 2.30 then
		local t = (a - 1.40) / 0.90
		return 1.00 + (0.98 - 1.00) * t, 0.82 + (0.30 - 0.82) * t, 0.20 + (0.20 - 0.20) * t
	else
		return 0.98, 0.26, 0.22
	end
end

-- Estimate yard distance between two normalized map points (using zone world size when provided, else default 3200x2133 yd).
function Explore.estimateYards(px, py, tx, ty, worldW, worldH)
	if not px or not py or not tx or not ty then return nil end
	local w = (worldW and worldW > 0) and worldW or 3200
	local h = (worldH and worldH > 0) and worldH or 2133
	local dx = (tx - px) * w
	local dy = (ty - py) * h
	return floor(sqrt(dx * dx + dy * dy) + 0.5)
end

-- Human-readable distance: metric (m / km) for Turkish, yards (yd / k yd) for English.
function Explore.formatDistance(yards, isTr)
	if type(yards) ~= "number" or yards < 0 then return nil end
	if isTr then
		local meters = floor(yards * 0.9144 + 0.5)
		if meters >= 1000 then
			return string.format("%.1f km", meters / 1000)
		end
		return tostring(meters) .. " m"
	else
		if yards >= 1000 then
			return string.format("%.1fk yd", yards / 1000)
		end
		return tostring(floor(yards + 0.5)) .. " yd"
	end
end

-- Human-readable travel ETA from yards and current WoW speed (yd/s; default 7.0 = run speed, 8.75 = ghost).
function Explore.formatETA(yards, speed, isTr)
	if type(yards) ~= "number" or yards <= 10 then return nil end
	local spd = (type(speed) == "number" and speed >= 1.5) and speed or 7.0
	local sec = floor(yards / spd + 0.5)
	if sec < 2 then return nil end
	if sec < 60 then
		return isTr and string.format("~%d sn", sec) or string.format("~%ds", sec)
	end
	local mins = floor(sec / 60)
	local rem = sec % 60
	if rem == 0 then
		return isTr and string.format("~%d dk", mins) or string.format("~%dm", mins)
	end
	return isTr and string.format("~%d dk %d sn", mins, rem) or string.format("~%dm %ds", mins, rem)
end

-- Format normalized (0..1) coordinates to "42.3, 61.8"
function Explore.formatCoords(nx, ny)
	if not nx or not ny then return "--, --" end
	return string.format("%.1f, %.1f", nx * 100, ny * 100)
end

-- Parse "/way 42.5 61.3 Label" or "/way 42, 61 Label" -> (nx, ny, label)
function Explore.parseWayCommand(msg)
	if type(msg) ~= "string" then return nil end
	local trimmed = msg:match("^%s*(.-)%s*$")
	if trimmed == "" then return nil end
	local xStr, yStr, rest = trimmed:match("^([%d%.]+)[,%s]+([%d%.]+)%s*(.*)$")
	local x, y = tonumber(xStr), tonumber(yStr)
	if not x or not y then return nil end
	if x < 0 or x > 100 or y < 0 or y > 100 then return nil end
	local label = (rest and rest ~= "") and rest or nil
	return x / 100, y / 100, label
end

-- Classic/Forever WoW gray-quest cutoff (matches Blizzard GetQuestGreenRange()).
function Explore.questGreenRange(playerLvl)
	local pl = playerLvl or 60
	if pl <= 5 then
		return 5
	elseif pl <= 39 then
		return floor(pl / 10) + 5
	elseif pl <= 49 then
		return 9
	elseif pl <= 59 then
		return 11
	else
		return 12
	end
end

-- True when a quest level is trivial (gray) for the player's current level.
function Explore.isLowLevelQuest(questLvl, playerLvl, greenRange)
	if type(questLvl) ~= "number" or questLvl <= 0 then return false end
	local pl = playerLvl or 60
	if pl <= 5 then return false end
	local gr = (type(greenRange) == "number" and greenRange > 0) and greenRange or Explore.questGreenRange(pl)
	return questLvl <= (pl - gr)
end

-- Exact WoW quest difficulty color RGB (matches Blizzard's GetQuestDifficultyColor):
--   >= pl + 5          -> red    (impossible)
--   >= pl + 3          -> orange (very difficult)
--   >= pl - 2          -> yellow (normal)
--   >  pl - greenRange -> green  (easy)
--   <= pl - greenRange -> gray   (trivial / low-level)
function Explore.questDifficultyColor(questLvl, playerLvl, greenRange)
	if type(questLvl) ~= "number" or questLvl <= 0 then
		return 1.00, 0.82, 0.00
	end
	local pl = playerLvl or 60
	local diff = questLvl - pl
	if diff >= 5 then
		return 1.00, 0.18, 0.18
	elseif diff >= 3 then
		return 1.00, 0.50, 0.25
	elseif diff >= -2 then
		return 1.00, 0.88, 0.10
	elseif not Explore.isLowLevelQuest(questLvl, pl, greenRange) then
		return 0.25, 0.80, 0.25
	else
		return 0.62, 0.62, 0.62
	end
end

-- Difficulty color RGB for a zone or dungeon level range relative to player level.
function Explore.levelColor(minLvl, maxLvl, playerLvl)
	if not minLvl or not maxLvl then return 0.9, 0.85, 0.65 end
	local pl = playerLvl or 60
	if pl >= maxLvl + 5 then
		return 0.62, 0.62, 0.62 -- grey (trivial)
	elseif pl >= maxLvl then
		return 0.25, 0.85, 0.25 -- green
	elseif pl >= minLvl - 2 then
		return 1.00, 0.82, 0.15 -- yellow
	elseif pl >= minLvl - 5 then
		return 1.00, 0.50, 0.15 -- orange
	else
		return 0.95, 0.25, 0.25 -- red
	end
end

-- Fishing skill color RGB relative to player's live effective Fishing skill.
-- playerSkill == nil means player does not have Fishing learned -> soft sky-blue informational color.
function Explore.fishingColor(fishMin, fishMax, playerSkill)
	if not fishMin then return 0.65, 0.72, 0.80 end
	if type(playerSkill) ~= "number" or playerSkill <= 0 then
		return 0.58, 0.84, 0.98 -- informational sky-blue
	end
	if fishMax and playerSkill >= fishMax then
		return 0.28, 0.90, 0.42 -- green (100% no-getaway)
	elseif playerSkill >= fishMin then
		return 1.00, 0.82, 0.20 -- yellow (can fish, some getaways)
	else
		return 0.96, 0.30, 0.25 -- red (below cast/clean threshold)
	end
end

-- Pick the best quest level range for a zone, honoring Alliance (1) vs Horde (2) skew when present.
function Explore.resolveZoneLevels(zoneInfo, factionBit)
	if not zoneInfo then return nil, nil end
	if factionBit == 1 and zoneInfo.aLvl then
		return zoneInfo.aLvl[1], zoneInfo.aLvl[2]
	elseif factionBit == 2 and zoneInfo.hLvl then
		return zoneInfo.hLvl[1], zoneInfo.hLvl[2]
	end
	return zoneInfo.minLvl, zoneInfo.maxLvl
end

-- Quest completion progress color RGB: emerald at 100%, warm gold in progress, soft amber at 0%.
function Explore.questProgressColor(completed, total)
	if not total or total <= 0 then return 0.72, 0.72, 0.72 end
	if completed >= total then
		return 0.28, 0.90, 0.42 -- green (all zone quests done!)
	elseif completed > 0 then
		return 1.00, 0.82, 0.25 -- gold
	else
		return 0.94, 0.68, 0.35 -- amber
	end
end

-- Compute tile slices for a single unexplored overlay (mirrors MapExplorationPinMixin:RefreshOverlays).
function Explore.computeTileSlices(w, h, x, y, tileW, tileH, fileDataIDs)
	tileW = tileW or 256
	tileH = tileH or 256
	local numWide = ceil(w / tileW)
	local numTall = ceil(h / tileH)
	local slices = {}

	for j = 1, numTall do
		local pxH, fileH
		if j < numTall then
			pxH, fileH = tileH, tileH
		else
			pxH = h % tileH
			if pxH == 0 then pxH = tileH end
			fileH = 16
			while fileH < pxH do fileH = fileH * 2 end
		end
		for k = 1, numWide do
			local pxW, fileW
			if k < numWide then
				pxW, fileW = tileW, tileW
			else
				pxW = w % tileW
				if pxW == 0 then pxW = tileW end
				fileW = 16
				while fileW < pxW do fileW = fileW * 2 end
			end
			local fid = fileDataIDs and fileDataIDs[((j - 1) * numWide) + k]
			if fid then
				slices[#slices + 1] = {
					fid = fid,
					pxW = pxW,
					pxH = pxH,
					fileW = fileW,
					fileH = fileH,
					uRight = pxW / fileW,
					vBottom = pxH / fileH,
					offX = x + tileW * (k - 1),
					offY = -(y + tileH * (j - 1)),
				}
			end
		end
	end
	return slices
end
