local ADDON, ns = ...

-- Travel advice for a far target: the quickest way from the player to ns.activeTarget through flight masters, the
-- Hearthstone, Mage teleports, zeppelins and boats. Every point is placed in world yards (C_Map.GetWorldPosFromMapPos),
-- so spots on different maps compare directly; the way is the cheapest in seconds (Dijkstra over a few dozen points).
-- What is walked follows the roads and passes of the world (Roads.lua), also when the whole way is on foot.

local Travel = {}
ns.Travel = Travel

local Core = ns.Core
local Explore = ns.Explore
local Roads = ns.Roads
local L = ns.L

local CONTINENT_MAPS = { 1414, 1415 } -- Kalimdor and Eastern Kingdoms: each lists every flight master of its continent
local FLY_SPEED = 30   -- yd/s of a flight
local FLY_BEND = 1.3   -- a flight path bends: it is this much longer than the straight line
local FLY_EXTRA = 20   -- talking to the flight master, taking off and landing
local RIDE_TIME = 240  -- a zeppelin or boat: waiting at the tower or pier and the crossing
local CAST_TIME = 10   -- Hearthstone and Mage teleports
local GCD = 2          -- a Hearthstone on a longer cooldown than the global one is not advised
local MIN_DIRECT = 800 -- yards: nearer targets get no advice
local MIN_GAIN = 60    -- advice only when it saves at least this many seconds...
local MIN_RATIO = 0.8  -- ...and takes at most this share of the direct way
local REFRESH = 3      -- seconds between two plans for the same target
local MIN_WALK = 150   -- yards: a way on foot this short needs no road
local AHEAD = 45       -- yards: the arrow points this far ahead on the road
local OFF_WAY = 120    -- yards off the road: the way is drawn anew at once
local AT_MASTER = 100  -- yards: a flight path learnt this near a flight master is that one's
local HEARTHSTONE, RUNE = 6948, 17031 -- Hearthstone, Rune of Teleportation

-- Underground cities whose map overlaps surface roads (Ironforge inside the mountain, Undercity & its Sewers beneath
-- Tirisfal): within the same city map, route straight instead of through surface terrain landmarks.
local UNDERGROUND_CITIES = { [1455] = true, [1458] = true }

-- Mage teleports: spell, side, city map, landing (nx, ny) on dry ground inside the city
local TELEPORTS = {
	{ 3567, "Horde", 1454, 0.38, 0.85 }, { 3563, "Horde", 1458, 0.84, 0.16 }, { 3566, "Horde", 1456, 0.22, 0.17 },
	{ 3561, "Alliance", 1453, 0.38, 0.81 }, { 3562, "Alliance", 1455, 0.27, 0.12 }, { 3565, "Alliance", 1457, 0.38, 0.80 },
}

-- Zeppelins and boats: who may ride (nil: everyone) and both ends (map, x, y, place).
-- Horde towers and the Ratchet - Booty Bay piers: where their zeppelin masters and wharfmasters stand (community NPC
-- data). The Alliance piers and the skyboats of Zephras Isle: where the ship stops in the game's own path table
-- (TaxiPathNode, WoW Forever 1.60.1). Each side gets the skyboat of its own Skyborne, though both may ride either: the
-- other one lands by the other side's towns. Classic Era has no Zephras Isle, so its skyboats drop out there.
local TRANSPORTS = {
	{ kind = "zeppelin", side = "Horde", { 1411, 0.508, 0.135, "Orgrimmar" }, { 1420, 0.607, 0.589, "Undercity" } },
	{ kind = "zeppelin", side = "Horde", { 1411, 0.508, 0.135, "Orgrimmar" }, { 1434, 0.314, 0.299, "Grom'gol" } },
	{ kind = "zeppelin", side = "Horde", { 1420, 0.618, 0.592, "Undercity" }, { 1434, 0.315, 0.294, "Grom'gol" } },
	{ kind = "boat", { 1413, 0.634, 0.385, "Ratchet" }, { 1434, 0.264, 0.736, "Booty Bay" } },
	{ kind = "boat", side = "Alliance", { 1437, 0.047, 0.638, "Menethil Harbor" }, { 1445, 0.717, 0.567, "Theramore" } },
	{ kind = "boat", side = "Alliance", { 1437, 0.045, 0.567, "Menethil Harbor" }, { 1439, 0.323, 0.441, "Auberdine" } },
	{ kind = "boat", side = "Alliance", { 2521, 0.658, 0.838, "Zephras Isle" }, { 1416, 0.128, 0.512, "Dalaran" } },
	{ kind = "boat", side = "Horde", { 2521, 0.578, 0.810, "Zephras Isle" }, { 1412, 0.343, 0.261, "Thunder Bluff" } },
}

-- Entries of the game's flight point table (TaxiNodes, both clients) that are no flight master for everyone: zeppelin
-- and boat stops, quest flights, unused ones, Nighthaven (Druids) and the Plaguelands towers (held by one side). By
-- id, because their names are in the client's language.
local NOT_A_FLIGHT = {}
for _, id in ipairs({ 1, 3, 9, 15, 24, 34, 35, 36, 46, 47, 50, 51, 54, 57, 62, 63, 78, 84, 85, 86, 87,
	2913, 2914, 2930, 3205, 3206, 3207, 3208, 3260, 3261, 3262 }) do
	NOT_A_FLIGHT[id] = true
end

local state = { sig = nil, advice = nil, time = 0, printed = nil, topSpeed = nil }
local nodeCache = {}

local function now() return (GetTime and GetTime()) or 0 end
local function isSecret(v) return ns.isSecret(v) end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok or isSecret(a) then return nil end
	return a, b, c
end

local function side()
	local f = call(UnitFactionGroup, "player")
	return (f == "Horde" or f == "Alliance") and f or nil
end

local function charRecord()
	if not ns.db then return nil end
	local name = call(UnitName, "player")
	local realm = call(GetRealmName)
	if type(name) ~= "string" then return nil end
	local key = call(UnitGUID, "player") -- WoW Forever gives no realm name: two characters could share a name there
	if type(key) ~= "string" then key = name .. "-" .. (type(realm) == "string" and realm or "") end
	ns.db.travel = type(ns.db.travel) == "table" and ns.db.travel or {}
	local rec = ns.db.travel[key]
	if type(rec) ~= "table" then
		rec = {}
		ns.db.travel[key] = rec
	end
	rec.taxi = type(rec.taxi) == "table" and rec.taxi or {}
	rec.taxiMaps = type(rec.taxiMaps) == "table" and rec.taxiMaps or {}
	return rec
end

local function point(mapID, nx, ny, kind, label)
	local c, x, y = Core.getWorldPos(mapID, nx, ny)
	if not c then return nil end
	return { c = c, x = x, y = y, kind = kind, label = label }
end

local function distance(a, b)
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

-- The yards to walk from a to b by the roads, or nil when there is no way on foot. One search from a point gives its way
-- to all others: it starts at the one of which there are few (a dock, a city, the player, the target), not at each
-- flight master.
local function walk(a, b)
	if a.kind == "flight" then a, b = b, a end
	return Roads.yards(a, b)
end

local function shortName(name)
	if type(name) ~= "string" then return "?" end
	return name:match("^([^,]+)") or name
end

local function itemCount(id)
	local n = call(C_Item and C_Item.GetItemCount, id)
	if n == nil then n = call(GetItemCount, id) end
	return type(n) == "number" and n or 0
end

-- Whether the Hearthstone can be used now. In combat the game may keep its cooldown secret: then the last one read
-- counts, and one never read is not ready.
local hearthReadyAt = nil
local function hearthReady()
	local start, dur = call(C_Container and C_Container.GetItemCooldown, HEARTHSTONE)
	if start == nil then start, dur = call(C_Item and C_Item.GetItemCooldown, HEARTHSTONE) end
	if start == nil then start, dur = call(GetItemCooldown, HEARTHSTONE) end
	if type(start) == "number" and type(dur) == "number" and not isSecret(dur) then
		hearthReadyAt = (start > 0 and dur > 0) and start + dur or 0
	end
	return hearthReadyAt ~= nil and hearthReadyAt - now() <= GCD
end

local function isMage()
	local _, class = call(UnitClass, "player")
	return class == "MAGE"
end

local function knowsSpell(id)
	local known = call(C_SpellBook and C_SpellBook.IsSpellKnown, id)
	if known == nil then known = call(IsPlayerSpell, id) end
	if known == nil then known = call(IsSpellKnown, id) end
	return known == true
end

-- How fast the player goes on the ground (yd/s): the fastest seen while not flying, or a guess from the level
function Travel.noteSpeed(spd)
	if type(spd) ~= "number" or isSecret(spd) or spd < 6.5 or spd > 20 then return end
	if call(UnitOnTaxi, "player") then return end
	if not state.topSpeed or spd > state.topSpeed then state.topSpeed = math.min(spd, 14) end
end

function Travel.groundSpeed()
	local lvl = call(UnitLevel, "player")
	local guess = (type(lvl) == "number" and lvl >= 40) and 11.2 or 7 -- a mount from level 40
	return math.max(state.topSpeed or 0, guess)
end

-- The flight masters of the player's side on a continent map, with their world positions (cached for the session).
-- open: whether this character has opened it. The game tells so only in a flight master's window and in the message on
-- a new flight path, and its world map marks no flight point as undiscovered on WoW Forever: one not seen open there
-- counts as closed.
local function sideNodes(contMap)
	local list = nodeCache[contMap]
	if not list then
		list = {}
		nodeCache[contMap] = list
		local nodes = call(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap, contMap)
		if type(nodes) == "table" then
			for i = 1, #nodes do
				local n = nodes[i]
				local name = type(n) == "table" and n.name or nil
				local skip = type(name) ~= "string" or isSecret(name) or isSecret(n.nodeID) or NOT_A_FLIGHT[n.nodeID or 0]
				local x, y = Core.readXY(not skip and n.position or nil)
				if x then
					local p = point(contMap, x, y, "flight", shortName(name))
					if p then
						p.nodeID, p.faction, p.fullName, p.contMap = n.nodeID, n.faction, name, contMap
						p.fixed = true
						list[#list + 1] = p
					end
				end
			end
		end
		if #list == 0 then nodeCache[contMap] = nil end -- asked too early (loading): ask again next time
	end
	local mine = side()
	local myBit = (mine == "Horde" and 1) or (mine == "Alliance" and 2) or nil
	local rec = charRecord()
	local out = {}
	for i = 1, #list do
		local p = list[i]
		if p.faction == nil or p.faction == 0 or myBit == nil or p.faction == myBit then
			p.open = (rec and rec.taxi[p.nodeID]) and true or false
			out[#out + 1] = p
		end
	end
	return out
end

-- The flight master of the player's side nearest to a point, and how far it is
local function nearestNode(pt)
	local best, bestD = nil, math.huge
	for i = 1, #CONTINENT_MAPS do
		local nodes = sideNodes(CONTINENT_MAPS[i])
		for j = 1, #nodes do
			local d = nodes[j].c == pt.c and distance(nodes[j], pt) or math.huge
			if d < bestD then best, bestD = nodes[j], d end
		end
	end
	return best, bestD
end

-- The closed flight master a long walk to T is for: the one nearest to T, when landing there would at least halve it
local function closedMaster(from, T)
	local d = distance(from, T)
	if d < MIN_DIRECT then return nil end
	local node, nodeD = nearestNode(T)
	return (node and not node.open and nodeD < d / 2) and node or nil
end

-- The flight master window is open: remember which flight points this character knows
function Travel.onTaxiMapOpened()
	local rec = charRecord()
	if not rec or not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return end
	local reachable = (Enum and Enum.FlightPathState and Enum.FlightPathState.Reachable) or 1
	local current = (Enum and Enum.FlightPathState and Enum.FlightPathState.Current) or 0
	for i = 1, #CONTINENT_MAPS do
		local cm = CONTINENT_MAPS[i]
		local nodes = call(C_TaxiMap.GetAllTaxiNodes, cm)
		local known = {}
		local count, here = 0, false
		if type(nodes) == "table" then
			for j = 1, #nodes do
				local n = nodes[j]
				if type(n) == "table" and type(n.nodeID) == "number" and (n.state == reachable or n.state == current) then
					known[n.nodeID] = true
					count = count + 1
					here = here or n.state == current
				end
			end
		end
		-- The list of the continent the player stands on is whole, even when this flight master is the only one known.
		-- Another continent's may be empty: that one stays unread
		if here or count >= 2 then
			for id in pairs(known) do rec.taxi[id] = true end
			rec.taxiMaps[cm] = true
		end
	end
	Travel.invalidate()
end

-- "New flight path discovered!": the flight master the character stands at is open from now on
function Travel.onNewFlightPath()
	local rec = charRecord()
	local mapID, nx, ny = Core.getPlayerMapAndPos()
	local here = mapID and nx and point(mapID, nx, ny)
	if not rec or not here then return end
	local node, d = nearestNode(here)
	if node and d <= AT_MASTER then
		rec.taxi[node.nodeID] = true
		Travel.invalidate()
	end
end

-- The Hearthstone is bound anew: remember where the character stands, the inn the stone brings them back to
function Travel.onHearthstoneBound()
	local rec = charRecord()
	local name = call(GetBindLocation)
	local mapID, nx, ny = Core.getPlayerMapAndPos()
	if rec and type(name) == "string" and mapID and nx then
		rec.bind = { name = name, mapID = mapID, nx = nx, ny = ny }
	end
	Travel.invalidate()
end

-- Whether an inn's place is a flight master's town: "The Crossroads" is "Crossroads", "Grom'gol Base Camp" "Grom'gol"
local function sameTown(inn, town)
	inn = inn:gsub("^The ", "")
	return inn == town or inn:sub(1, #town + 1) == town .. " "
end

-- Where the Hearthstone brings the player: the spot remembered when they bound it, else the flight master or city
-- of that name (an inn stands near the flight master of its town)
local function hearthPoint()
	local name = call(GetBindLocation)
	if type(name) ~= "string" or name == "" then return nil end
	local rec = charRecord()
	local b = rec and rec.bind
	if type(b) == "table" and b.name == name and b.mapID and b.nx and b.ny then
		return point(b.mapID, b.nx, b.ny, "hearth", name)
	end
	for i = 1, #CONTINENT_MAPS do
		local nodes = sideNodes(CONTINENT_MAPS[i])
		for j = 1, #nodes do
			if sameTown(name, nodes[j].label) then
				return { c = nodes[j].c, x = nodes[j].x, y = nodes[j].y, kind = "hearth", label = name }
			end
		end
	end
	for i = 1, #TELEPORTS do
		local tp = TELEPORTS[i]
		if Core.getMapName(tp[3]) == name then return point(tp[3], tp[4] or 0.5, tp[5] or 0.5, "hearth", name) end
	end
	return nil
end

local function buildPoints(P, T, allowCasts)
	local pts = { P, T }
	for i = 1, #CONTINENT_MAPS do
		local nodes = sideNodes(CONTINENT_MAPS[i])
		for j = 1, #nodes do
			if nodes[j].open then pts[#pts + 1] = nodes[j] end
		end
	end
	local mine = side()
	for i = 1, #TRANSPORTS do
		local tr = TRANSPORTS[i]
		if not tr.side or tr.side == mine then
			local a = point(tr[1][1], tr[1][2], tr[1][3], "dock", tr[1][4])
			local b = point(tr[2][1], tr[2][2], tr[2][3], "dock", tr[2][4])
			if a and b then
				a.other, b.other, a.ride, b.ride = b, a, tr.kind, tr.kind
				a.fixed, b.fixed = true, true
				pts[#pts + 1] = a
				pts[#pts + 1] = b
			end
		end
	end
	if allowCasts ~= false then
		if itemCount(HEARTHSTONE) > 0 and hearthReady() then
			local h = hearthPoint()
			if h then
				h.cast, h.fixed = CAST_TIME, true
				pts[#pts + 1] = h
			end
		end
		if isMage() and itemCount(RUNE) > 0 then
			for i = 1, #TELEPORTS do
				local tp = TELEPORTS[i]
				if tp[2] == mine and knowsSpell(tp[1]) then
					local p = point(tp[3], tp[4] or 0.5, tp[5] or 0.5, "teleport", Core.getMapName(tp[3]))
					if p then
						p.cast, p.fixed = CAST_TIME, true
						pts[#pts + 1] = p
					end
				end
			end
		end
	end
	return pts
end

-- The cheapest way from P to T over pts: a list of legs { from, to, mode } and its time in seconds, or nil
local function cheapestWay(pts, P, T, speed)
	local n = #pts
	local best, prev, mode, done = {}, {}, {}, {}
	for i = 1, n do best[i] = math.huge end
	best[1] = 0
	local tIndex = 2
	for _ = 1, n do
		local u, bu = nil, math.huge
		for i = 1, n do
			if not done[i] and best[i] < bu then u, bu = i, best[i] end
		end
		if not u or u == tIndex then break end
		done[u] = true
		local a = pts[u]
		for v = 2, n do
			if not done[v] then
				local b = pts[v]
				local cost, how = nil, nil
				if b.cast then
					if u == 1 then cost, how = b.cast, b.kind end
				elseif a.c == b.c and a.kind == "flight" and b.kind == "flight" then
					cost, how = distance(a, b) * FLY_BEND / FLY_SPEED + FLY_EXTRA, "fly"
				elseif a.c == b.c then
					local yards = walk(a, b)
					if yards then cost, how = yards / speed, "walk" end
				end
				if a.kind == "dock" and a.other == b then cost, how = RIDE_TIME, a.ride end
				if cost and bu + cost < best[v] then
					best[v], prev[v], mode[v] = bu + cost, u, how
				end
			end
		end
	end
	if best[tIndex] == math.huge then return nil end
	local legs = {}
	local v = tIndex
	while prev[v] do
		local from = pts[prev[v]]
		table.insert(legs, 1, { from = from, to = pts[v], mode = mode[v], yards = mode[v] == "walk" and walk(from, pts[v]) or nil })
		v = prev[v]
	end
	return legs, best[tIndex]
end

-- The zone of a spot, its map and name: a spot on a continent's map is in the zone drawn there
local function zoneOf(mapID, nx, ny)
	local info = call(C_Map and C_Map.GetMapInfo, mapID)
	local mapType = type(info) == "table" and info.mapType or nil
	if type(mapType) == "number" and not isSecret(mapType) and mapType <= 2 then -- cosmic, world or continent
		local hit = call(C_Map.GetMapInfoAtPosition, mapID, nx, ny)
		if type(hit) == "table" and type(hit.mapID) == "number" and not isSecret(hit.mapID) then mapID = hit.mapID end
	end
	return mapID, Core.getMapName(mapID)
end

-- The first long walk of a way on a continent whose open flight masters were never read: the continent's map and the
-- flight master nearest to where that walk starts, for the line in chat that asks to open one
local function unreadWalk(legs)
	local rec = charRecord()
	for i = 1, #legs do
		local leg = legs[i]
		if leg.mode == "walk" and (leg.yards or distance(leg.from, leg.to)) >= MIN_DIRECT then
			local node = nearestNode(leg.from)
			if node and not (rec and rec.taxiMaps[node.contMap]) then return { map = node.contMap, node = node } end
		end
	end
	return nil
end

local function stepText(leg, isTr, zone)
	local to = leg.to
	if leg.mode == "fly" then return string.format(L("uç: %s", "fly to %s"), to.label) end
	if leg.mode == "zeppelin" then return string.format(L("zeplin: %s", "zeppelin to %s"), to.label) end
	if leg.mode == "boat" then return string.format(L("gemi: %s", "boat to %s"), to.label) end
	if leg.mode == "hearth" then return string.format(L("Hearthstone: %s", "Hearthstone: %s"), to.label) end
	if leg.mode == "teleport" then return string.format(L("Teleport: %s", "Teleport: %s"), to.label) end
	if to.kind == "flight" then return string.format(L("kuşçuya git: %s", "go to flight master: %s"), to.label) end
	if to.kind == "dock" then return string.format(L("iskeleye git: %s", "go to the dock: %s"), to.label) end
	if zone then
		local text = string.format(L("bölgeye git: %s", "go to the zone: %s"), zone.name)
		if not zone.sure then return text end
		return text .. string.format(L(" (kuşçusu açık değil: %s)", " (its flight master is not open: %s)"), zone.closed.label)
	end
	local yd = math.floor((leg.yards or distance(leg.from, to)) + 0.5)
	return string.format(L("hedefe: %s", "to the target: %s"), Explore.formatDistance(yd, isTr) or "")
end

local function timeText(sec, isTr)
	return Explore.formatETA(sec * 7, 7, isTr) or (isTr and "~1 sn" or "~1s")
end

-- The steps of a way for the compass, in order and without the walking between them: each { mode, name, pt }, pt being
-- the point whose icon stands for it. The walk to a zone whose flight master is closed is a step too, the last one.
local function stepList(legs, zone)
	local names = {
		fly = L("Kuşçu", "Flight"), zeppelin = L("Zeplin", "Zeppelin"), boat = L("Gemi", "Boat"),
		hearth = "Hearthstone", teleport = L("Portal", "Teleport"),
	}
	local steps = {}
	for i = 1, #legs do
		local leg = legs[i]
		if names[leg.mode] then
			local cast = leg.mode == "hearth" or leg.mode == "teleport"
			steps[#steps + 1] = { mode = leg.mode, name = names[leg.mode], pt = cast and leg.to or leg.from }
		end
	end
	if zone then
		steps[#steps + 1] = { mode = "zone", name = string.format(L("Git: %s", "Go to %s"), zone.name), pt = zone.closed }
	end
	return steps
end

-- The advice: the first stop to head for (nil when the first step is a cast or the walk to the target's zone), its line
-- for the compass, the whole route for chat, its steps and the points of the route for the map. zoneName: the target's
-- zone, nil when the player is in it
local function makeAdvice(legs, total, direct, zoneName)
	local isTr = ns.isTr()
	local first, second, last = legs[1], legs[2], legs[#legs]
	local advice = { legs = legs, total = total, direct = direct, unread = unreadWalk(legs) }
	local closed = zoneName and last.mode == "walk" and closedMaster(last.from, last.to)
	if closed then
		local rec = charRecord()
		-- sure: the continent's list was read, so the flight master is closed and not just unknown
		advice.zone = { name = zoneName, closed = closed, sure = rec and rec.taxiMaps[closed.contMap] and true or false }
	end
	local action = first
	if first.mode == "walk" and (first.to.kind == "flight" or first.to.kind == "dock") then
		advice.stop = first.to
		action = second or first
	end
	if action.mode == "fly" then
		advice.text = string.format(L("Kuşçu: %s > %s", "Flight: %s > %s"), action.from.label, action.to.label)
	elseif action.mode == "zeppelin" then
		advice.text = string.format(L("Zeplin: %s > %s", "Zeppelin: %s > %s"), action.from.label, action.to.label)
	elseif action.mode == "boat" then
		advice.text = string.format(L("Gemi: %s > %s", "Boat: %s > %s"), action.from.label, action.to.label)
	elseif action.mode == "hearth" then
		advice.text = string.format("Hearthstone: %s", action.to.label)
	elseif action.mode == "teleport" then
		advice.text = string.format(L("Teleport: %s", "Teleport: %s"), action.to.label)
	elseif advice.zone and action == last then
		advice.text = string.format(L("Bölgeye git: %s", "Go to the zone: %s"), zoneName)
	end
	if advice.text then
		-- The step's icon: the flight master or dock it starts at, the inn or city a cast brings you to, the closed
		-- flight master of the zone to walk to
		advice.iconPt = (action.mode == "hearth" or action.mode == "teleport") and action.to
			or action.mode == "walk" and closed or action.from
	end
	local parts = {}
	for i = 1, #legs do parts[#parts + 1] = stepText(legs[i], isTr, legs[i] == last and advice.zone or nil) end
	local head = direct
		and string.format(L("Yol tarifi (%s, doğrudan %s): ", "Route (%s, direct %s): "), timeText(total, isTr), timeText(direct, isTr))
		or string.format(L("Yol tarifi (%s): ", "Route (%s): "), timeText(total, isTr))
	advice.route = head .. table.concat(parts, " > ")
	local sig = {}
	for i = 1, #legs do sig[#sig + 1] = legs[i].mode .. ":" .. tostring(legs[i].to.label) end
	if advice.zone then sig[#sig + 1] = "zone:" .. tostring(advice.zone.sure) end
	advice.sig = table.concat(sig, "|")
	advice.steps = stepList(legs, advice.zone)
	return advice
end

-- The advice for a target now, or nil when the plain way is best (or the game cannot place the player or the target)
function Travel.plan(target)
	if not target or target.isCorpse or not target.mapID or not target.nx or not target.ny then return nil end
	if call(UnitOnTaxi, "player") or call(IsInInstance) then return nil end -- a battleground is left by its own door
	local pMap, px, py = Core.getPlayerMapAndPos()
	if not pMap or not px or not py then return nil end
	local P = point(pMap, px, py, "player", L("Sen", "You"))
	local T = point(target.mapID, target.nx, target.ny, "target", target.label)
	if not P or not T then return nil end
	local speed = Travel.groundSpeed()
	local direct, yards = nil, nil
	if P.c == T.c then
		yards = (pMap == target.mapID and UNDERGROUND_CITIES[pMap]) and distance(P, T) or walk(P, T)
		if yards and yards < MIN_DIRECT then return nil end
		direct = yards and yards / speed
	end
	local zoneID, zoneName = zoneOf(target.mapID, target.nx, target.ny)
	local sameZone = (zoneID == pMap)
	if sameZone then zoneName = nil end
	-- Within the same walkable zone, prefer the direct road on foot over burning a Mage Teleport or Hearthstone
	local allowCasts = not (sameZone and direct)
	local legs, total = cheapestWay(buildPoints(P, T, allowCasts), P, T, speed)
	if not legs or #legs == 0 or (#legs == 1 and legs[1].mode == "walk")
		or (direct and (total > direct * MIN_RATIO or direct - total < MIN_GAIN)) then
		-- The plain way is best: it needs no advice, unless the player walks only because a flight master is closed
		if not direct or not zoneName or not closedMaster(P, T) then return nil end
		return makeAdvice({ { from = P, to = T, mode = "walk", yards = yards } }, direct, nil, zoneName)
	end
	return makeAdvice(legs, total, direct, zoneName)
end

function Travel.invalidate()
	state.time = 0
end

-- The way to a target without advice: the road to it on foot (leg.path), a straight line without one when it is near, or
-- nil when it is on another continent or not to be reached on foot
local function plainWay(target)
	if target.isCorpse or not target.mapID or not target.nx or not target.ny then return nil end
	if call(UnitOnTaxi, "player") or call(IsInInstance) then return nil end
	local pMap, px, py = Core.getPlayerMapAndPos()
	local P = pMap and px and point(pMap, px, py, "player")
	local T = P and point(target.mapID, target.nx, target.ny, "target", target.label)
	if not T or P.c ~= T.c then return nil end
	local leg = { from = P, to = T, mode = "walk" }
	if distance(P, T) >= MIN_WALK and not (pMap == target.mapID and UNDERGROUND_CITIES[pMap]) then
		leg.path = Roads.way(P, T)
		if not leg.path then return nil end
	end
	return { leg }
end

local function sigOf(target)
	return tostring(target.mapID) .. ":" .. tostring(target.nx) .. ":" .. tostring(target.ny)
end

-- Collects hidden passes / unmarked tunnels crossed by the walk legs of a planned route (once per plan)
local function collectPasses(legs)
	if not legs or not Roads or not Roads.passesOnPath then return nil, nil end
	local out, seen, ids = nil, nil, nil
	for i = 1, #legs do
		local leg = legs[i]
		if leg.mode == "walk" and leg.path then
			local found = Roads.passesOnPath(leg.path)
			leg.passes = found
			if found then
				for k = 1, #found do
					local p = found[k]
					if not seen or not seen[p.id] then
						if not out then out, seen, ids = {}, {}, {} end
						seen[p.id] = true
						out[#out + 1] = p
						ids[#ids + 1] = p.id
					end
				end
			end
		end
	end
	return out, ids and table.concat(ids, ",") or nil
end

function Travel.formatPassLine(passes)
	if not passes or #passes == 0 then return nil end
	if #passes == 1 then
		local p = passes[1]
		local prefix = p.kind == "tunnel"
			and L("Tünel: ", "Tunnel: ")
			or L("Gizli geçit: ", "Hidden pass: ")
		return prefix .. p.name
	end
	local names = {}
	for i = 1, #passes do names[i] = passes[i].name end
	return L("Gizli geçitler: ", "Hidden passes: ") .. table.concat(names, ", ")
end

-- Planning takes several searches of the road network, the first time also reading it: too much for one frame. It is a
-- job in two parts, each a coroutine that stops at every further piece of heavy work (Roads.pause) and goes on in the
-- next frame. A plan that needs no more than one piece is ready at once.
local JOB = {
	function(j) j.advice = Travel.plan(j.target) end,
	function(j)
		if not j.advice then
			j.legs = plainWay(j.target)
		else
			for _, leg in ipairs(j.advice.legs) do
				if leg.mode == "walk" then leg.path = Roads.way(leg.from, leg.to) end
			end
			j.legs = j.advice.legs
		end
		j.passes, j.passSig = collectPasses(j.legs)
		if j.advice and j.passes then
			j.advice.passes = j.passes
		end
	end,
}
local job = nil -- the one at work: { target, sig, active, part, co, advice, legs, passes, passSig }
local worked    -- this frame has had its piece of heavy work

local function pause()
	if worked then coroutine.yield() end
	worked = true
end

-- One frame's work on a job. True when it is done; a part that fails leaves its result nil (the arrow then points
-- straight).
local function work(j)
	worked = false
	while JOB[j.part] do
		j.co = j.co or coroutine.create(JOB[j.part])
		Roads.pause = C_Timer and C_Timer.After and pause or nil
		local ok = coroutine.resume(j.co, j)
		Roads.pause = nil
		if ok and coroutine.status(j.co) == "suspended" then return false end
		j.part, j.co = j.part + 1, nil
	end
	return true
end

-- A job is done: its way is the way now
local function takeOver(j)
	local sig, advice = j.sig, j.advice
	local changed = (advice and advice.sig) ~= (state.advice and state.advice.sig)
		or j.passSig ~= state.passSig
	state.advice, state.legs, state.passes, state.passSig = advice, j.legs, j.passes, j.passSig
	if advice and advice.sig ~= state.printed then
		state.printed = advice.sig
		local line = advice.route
		local passLine = j.passes and Travel.formatPassLine(j.passes) or nil
		if passLine then
			line = line .. " [" .. passLine .. "]"
		end
		Core.print(line)
		local unread = advice.unread
		if unread and state.hinted ~= sig .. unread.map then -- once for a target and a continent
			state.hinted = sig .. unread.map
			Core.print(string.format(L(
				"%s: açık kuşçularının hepsini daha bilmiyorum. Oradaki bir kuşçuyla bir kez konuş (en yakını: %s), yol açık olanlarla yeniden çizilir.",
				"%s: I do not know all of your open flight masters yet. Talk to one there once (the nearest: %s), and the way is drawn anew with the open ones."),
				Core.getMapName(unread.map), unread.node.label))
		end
	elseif (not advice) and j.passes and j.passSig ~= state.printedPass then
		state.printedPass = j.passSig
		local p = j.passes[1]
		local line = Travel.formatPassLine(j.passes)
		if p and #j.passes == 1 then
			local link = L(p.linkTr, p.linkEn)
			if link then line = line .. " (" .. link .. ")" end
			local warn = L(p.warnTr, p.warnEn)
			if warn then line = line .. " - " .. warn end
		end
		if line then Core.print(line) end
	end
	if changed and ns.UI and ns.UI.onTravelAdviceChanged then
		ns.UI.onTravelAdviceChanged()
	elseif state.legs and ns.UI and ns.UI.onWayMoved then
		ns.UI.onWayMoved()
	end
end

local function goOn(j)
	if job ~= j then return end
	-- The target was cleared or changed meanwhile, or the advice turned off: its way must not come back
	if (j.active and not (ns.activeTarget and sigOf(ns.activeTarget) == j.sig)) or ns.db.travelAdvice == false then
		job, state.sig = nil, nil
		return
	end
	if work(j) then
		job = nil
		takeOver(j)
	else
		C_Timer.After(0, function() goOn(j) end)
	end
end

-- The advice for the active target, planned at most every few seconds; a new route is told once in chat. The legs to go
-- are kept with it, each walk with its road (leg.path). While a new target's way is being planned there is neither
-- advice nor a way (the arrow points straight); while the way is planned anew, the last one stays.
function Travel.getAdvice(target)
	if not ns.db or ns.db.travelAdvice == false or not target then return nil end
	local sig = sigOf(target)
	if state.sig ~= sig then
		state.sig, state.time, state.printed, state.printedPass, state.advice, state.legs, state.passes, state.passSig = sig, 0, nil, nil, nil, nil, nil, nil
		state.planMap, state.planPx, state.planPy, state.planTaxi, state.planSpeed = nil, nil, nil, nil, nil
		job = nil
	end
	local t = now()
	if job or (state.time > 0 and t - state.time < REFRESH) then return state.advice end
	local pMap, px, py = Core.getPlayerMapAndPos()
	local onTaxi = call(UnitOnTaxi, "player") and true or false
	local spd = Travel.groundSpeed()
	-- Skip redundant replans while standing still (saves hundreds of table allocations & Dijkstra scans every 3s)
	if state.time > 0 and (t - state.time < 20)
		and pMap == state.planMap and onTaxi == state.planTaxi and spd == state.planSpeed
		and px and state.planPx and math.abs(px - state.planPx) < 0.002 and math.abs(py - state.planPy) < 0.002 then
		return state.advice
	end
	state.time = t
	state.planMap, state.planPx, state.planPy, state.planTaxi, state.planSpeed = pMap, px, py, onTaxi, spd
	local j = { target = target, sig = sig, part = 1, active = ns.activeTarget ~= nil and sigOf(ns.activeTarget) == sig }
	job = j
	goOn(j)
	if job == j then return state.advice end
	return j.advice
end

-- The legs of the way to a target for the map: the advice's, or the road when it is walked all the way; nil when there
-- is none to draw
function Travel.getLegs(target)
	if not target or target.isCorpse or not ns.db or ns.db.travelAdvice == false then return nil end
	Travel.getAdvice(target)
	return state.legs
end

-- Hidden passes / unmarked tunnels crossed by the active route, or nil
function Travel.getRoutePasses(target)
	if not target or target.isCorpse or not ns.db or ns.db.travelAdvice == false then return nil end
	if state.sig ~= sigOf(target) then Travel.getAdvice(target) end
	return state.passes
end

-- Along the road the player is to walk now: the arrow's angle (as Explore.relativeAngle) to a spot a little ahead on it
-- and the yards left to its end. nil when nothing is walked now or there is no road for it.
function Travel.roadHeading(target, facing)
	local legs = Travel.getLegs(target)
	local path = legs and legs[1] and legs[1].mode == "walk" and legs[1].path
	local pMap, px, py = Core.getPlayerMapAndPos()
	if not path or not pMap or not px then return nil end
	local c, x, y = Core.getWorldPos(pMap, px, py)
	if not c or c ~= path.c then return nil end
	local ax, ay, left, off = Roads.follow(path, x, y, AHEAD)
	if off > OFF_WAY and not job and now() - state.time >= 1 then Travel.invalidate() end
	return Explore.worldAngle(ax - x, ay - y, facing), math.floor(left + 0.5)
end

-- The steps still ahead on the way to the active target, the current one first, or nil. A step drops out once it is
-- done, as the way is planned anew from where the player is. There is no plan during a flight: the steps of the last
-- one then stay, from that flight on.
function Travel.getSteps(target)
	local advice = Travel.getAdvice(target)
	if advice then
		state.steps, state.stepsFor = advice.steps, state.sig
		return advice.steps
	end
	if not state.steps or state.stepsFor ~= state.sig or not call(UnitOnTaxi, "player") then
		state.steps = nil
		return nil
	end
	while state.steps[1] and state.steps[1].mode ~= "fly" do table.remove(state.steps, 1) end
	if #state.steps == 0 then state.steps = nil end
	return state.steps
end

-- The icon of a stop on the way, all of it the game's own art, as { atlas, file, round, size, picture }: the atlas
-- (nil when the game has none of the choices), the texture file used when the atlas is missing, whether that file is a
-- square icon to be shown round, how much larger than a flight master's icon it is drawn, and a picture made of tiles.
-- The game has no zeppelin icon: its zeppelin is the goblin zeppelin of the game's credits, a picture of six tiles. A
-- ship is the ship of the player's side from the game's shipyard map.
local FLIGHT_ICONS = {
	[1] = { "TaxiNode_Horde", "Interface\\TaxiFrame\\UI-Taxi-Icon-Red" },
	[2] = { "TaxiNode_Alliance", "Interface\\TaxiFrame\\UI-Taxi-Icon-Blue" },
}
local SHIP_ATLAS = { Alliance = "Ships_GalleonA-Map", Horde = "Ships_Dreadnaught-Map" }
local SHIP_SIZE = 1.35 -- the shipyard's ships leave a margin round them
local BOAT_ATLAS = "FlightMasterFerry"
local ZEPPELIN_ATLAS = "Vehicle-Air-Horde"
local RIDE_FILE = "Interface\\Minimap\\Tracking\\FlightMaster"
-- Interface\Glues\Credits\Zepplin1-6: three tiles across, two down, the zeppelin inside box (pixels of the whole)
local ZEPPELIN = {
	files = { 131795, 131796, 131797, 131798, 131799, 131800 },
	cols = 3, tile = 256,
	box = { 0, 4, 694, 460 },
}
Travel.ZEPPELIN = ZEPPELIN

local function hasAtlas(name)
	return call(C_Texture and C_Texture.GetAtlasInfo, name) and true or false
end

function Travel.iconFor(pt)
	if not pt then return nil end
	if pt.kind == "flight" and pt.open == false then
		return { atlas = "TaxiNode_Undiscovered", file = "Interface\\TaxiFrame\\UI-Taxi-Icon-Gray" }
	elseif pt.kind == "flight" then
		local ic = FLIGHT_ICONS[pt.faction] or { "TaxiNode_Neutral", "Interface\\TaxiFrame\\UI-Taxi-Icon-Yellow" }
		return { atlas = ic[1], file = ic[2] }
	elseif pt.kind == "dock" and pt.ride == "zeppelin" then
		return { picture = ZEPPELIN, atlas = hasAtlas(ZEPPELIN_ATLAS) and ZEPPELIN_ATLAS or nil, file = RIDE_FILE }
	elseif pt.kind == "dock" then
		local ship = SHIP_ATLAS[side()] or SHIP_ATLAS.Horde
		if hasAtlas(ship) then return { atlas = ship, file = RIDE_FILE, size = SHIP_SIZE } end
		return { atlas = hasAtlas(BOAT_ATLAS) and BOAT_ATLAS or nil, file = RIDE_FILE }
	elseif pt.kind == "hearth" then
		return { file = "Interface\\Icons\\INV_Misc_Rune_01", round = true }
	elseif pt.kind == "teleport" then
		return { atlas = side() == "Alliance" and "MagePortalAlliance" or "MagePortalHorde",
			file = "Interface\\Icons\\Spell_Arcane_Blink", round = true }
	end
	return nil
end

-- The arrow's angle (as Explore.relativeAngle) and yards from the player to a world point, or nil
function Travel.headingTo(p, facing)
	local pMap, px, py = Core.getPlayerMapAndPos()
	if not p or not pMap or not px then return nil end
	local c, x, y = Core.getWorldPos(pMap, px, py)
	if not c or c ~= p.c then return nil end
	local north, west = p.x - x, p.y - y
	return Explore.worldAngle(north, west, facing), math.floor(math.sqrt(north * north + west * west) + 0.5)
end

-- Reusable Vector2D for Travel.mapPos (zero per-call table allocations when drawing route icons)
local mapPosVecFn, mapPosVec = nil, nil

-- Where a world point lies on a map (x, y from 0 to 1 inside it), or nil
function Travel.mapPos(p, mapID)
	if not (p and mapID and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
	if mapPosVecFn ~= CreateVector2D or not mapPosVec then
		mapPosVecFn = CreateVector2D
		mapPosVec = CreateVector2D(p.x, p.y)
	elseif mapPosVec.SetXY then
		mapPosVec:SetXY(p.x, p.y)
	else
		mapPosVec.x, mapPosVec.y = p.x, p.y
	end
	local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.c, mapPosVec, mapID)
	if not ok then return nil end
	return Core.readXY(pos)
end

-- Events and a slow tick: the advice also reaches chat (and the map) when TomTom's arrow is used instead of ours
local frame = CreateFrame("Frame")
for _, ev in ipairs({ "TAXIMAP_OPENED", "UI_INFO_MESSAGE", "HEARTHSTONE_BOUND", "PLAYER_ENTERING_WORLD",
	"ZONE_CHANGED_NEW_AREA" }) do
	pcall(frame.RegisterEvent, frame, ev)
end
frame:SetScript("OnEvent", function(_, event, _, message)
	if event == "TAXIMAP_OPENED" then
		pcall(Travel.onTaxiMapOpened)
	elseif event == "UI_INFO_MESSAGE" then
		if not isSecret(message) and message ~= nil and message == ERR_NEWTAXIPATH then pcall(Travel.onNewFlightPath) end
	elseif event == "HEARTHSTONE_BOUND" then
		pcall(Travel.onHearthstoneBound)
	else
		Travel.invalidate()
	end
end)
if C_Timer and C_Timer.NewTicker then
	C_Timer.NewTicker(REFRESH, function()
		local spd = call(GetUnitSpeed, "player")
		Travel.noteSpeed(spd)
		if ns.activeTarget then Travel.getAdvice(ns.activeTarget) end
	end)
end
