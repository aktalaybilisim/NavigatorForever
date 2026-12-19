local ADDON, ns = ...

-- The way on foot: along the roads, valleys, bridges and tunnels of the world instead of a straight line over the
-- mountains. The game has no road data for addons; ns.ROADS (RoadsForever.lua, RoadsEra.lua) is our own network, made
-- from the terrain of the game itself. Every spot of ground belongs to one landmark; the ways between
-- landmarks are searched like a road map. All points are world points { c, x, y }: continent, yards north, yards west.

local Roads = {}
ns.Roads = Roads
-- Shared read-only road engine bridge for sibling Forever addons (e.g. GoldLoopForever) to avoid duplicate terrain RAM.
_G.NavigatorForeverRoads = Roads
Roads.version = 1 -- one more in each release that changes a road file (tools/test/road_version.js checks it)

local CELL = 100 / 24     -- yards of a cell of the network
local SQUARE = CELL * 8   -- yards of a square of its areas
local OFF_ROAD = 2.5      -- a yard off the known way counts as this many on it (matches build.js PLAIN/ROAD = 20/8)
local NEAR = 55           -- yards: so near, the way is the straight line
local JOIN = 180          -- yards from each end of a way in which it may be joined or left early
local STRAIGHTEN = 0      -- yards: build.js already runs cliff-guarded 4 yd DP; skip unguarded runtime simplification
local SPUR = 22           -- yards: a way that comes back this near to itself is cut short
local KEEP_TREES = 3      -- searches kept (target + player + hub; lean memory footprint)
local PORTION = 1500      -- landmarks or ways between them read in one piece of work
local CUSTOM_BASE = 100000000 -- sentinel offset for runtime-injected hidden pass edges
local CITY_SNAP_SLACK = 18    -- yards beyond closest city edge still considered as snap candidate
local CITY_OFF_MULT = 1.15    -- off-street approach multiplier inside cities
local CITY_DIRECT = 22        -- yards: direct straight line if endpoints also share a city vertex
local CITY_MAX_SNAP = 6       -- max candidate street edges per endpoint

local nets = {}
local cityNets = {}
local scratchBest, bucketPool, wayScratch, segRates, segRatesOut = {}, {}, {}, {}, {}
-- Pre-allocated scratch buffers for zero-GC city street routing (N <= 71 nodes per capital)
local cDist, cPrev, cDone, cStartQx, cStartQy, cSeq = {}, {}, {}, {}, {}, {}
local cSnapA, cSnapB = {}, {}
for i = 1, CITY_MAX_SNAP do
	cSnapA[i] = { off = 0, ei = 0, u = 0, v = 0, qx = 0, qy = 0, t = 0, len = 0 }
	cSnapB[i] = { off = 0, ei = 0, u = 0, v = 0, qx = 0, qy = 0, t = 0, len = 0 }
end

-- Called before every piece of heavy work (a search, a portion of a network to be read): some 5 ms each, too much for
-- several in one frame. The planner (Travel.lua) sets Roads.pause while it works in a coroutine, and goes on in the next
-- frame. Nobody else's call is ever paused.
local function pause()
	if Roads.pause then Roads.pause() end
end

-- The networks' numbers are written in base 91 with printable letters: code 35 up, the backslash left out
local byte = string.byte
local function digit(s, i)
	local b = byte(s, i)
	return (b > 92 and b - 1 or b) - 35
end
local function number2(s, i) return digit(s, i) * 91 + digit(s, i + 1) end

-- Closest connected landmark to a world point within maxDist yards (used once at load time for hidden pass patches)
local function nearestLandmark(net, x, y, maxDist)
	local best, bestD2 = nil, maxDist * maxDist
	local nx, ny, adj = net.x, net.y, net.adj
	for i = 1, net.count do
		local a = adj[i]
		if a and a[1] then
			local dx, dy = nx[i] - x, ny[i] - y
			local d2 = dx * dx + dy * dy
			if d2 < bestD2 then
				best, bestD2 = i, d2
			end
		end
	end
	return best
end

-- Patch verified walkable hidden passes whose narrow terrain pinch split the 4-neighbour road graph (e.g. Plaguemist Ravine)
local function injectHiddenPasses(net, c)
	local list = ns.HIDDEN_PASSES_BY_CONT and ns.HIDDEN_PASSES_BY_CONT[c]
	if not list then return end
	for i = 1, #list do
		local p = list[i]
		local patch = p.patch
		if patch and ((not p.foreverOnly) or ns.isForever) then
			local la = nearestLandmark(net, patch.a[1], patch.a[2], 120)
			local lb = nearestLandmark(net, patch.b[1], patch.b[2], 120)
			if la and lb and la ~= lb then
				local adjA, adjB = net.adj[la], net.adj[lb]
				local exists = false
				for j = 1, #adjA, 3 do
					if adjA[j] == lb then exists = true break end
				end
				if not exists then
					local idx = #net.custom + 1
					net.custom[idx] = { a = la, b = lb, cost = patch.cost, yards = patch.yards, way = patch.way, pass = p }
					local ref = CUSTOM_BASE + idx
					local ka, kb = #adjA, #adjB
					adjA[ka + 1], adjA[ka + 2], adjA[ka + 3] = lb, patch.cost, ref
					adjB[kb + 1], adjB[kb + 2], adjB[kb + 3] = la, patch.cost, -ref
				end
			end
		end
	end
end

-- The network of a continent, read on first use, or nil when there is none
local function load(c)
	local net = nets[c]
	if net ~= nil then return net or nil end
	local src = ns.ROADS and ns.ROADS[c]
	if not src then
		nets[c] = false
		return nil
	end
	pause()
	net = { top = src.top, left = src.left, cols = src.cols, rows = src.rows, gates = src.gates or {}, x = {}, y = {}, adj = {}, areas = {}, custom = {}, trees = {}, pairs = {} }
	local n = 0
	for i = 1, #src.nodes, 4 do
		n = n + 1
		if n % PORTION == 0 then pause() end
		net.y[n] = src.left - (number2(src.nodes, i) + 0.5) * CELL
		net.x[n] = src.top - (number2(src.nodes, i + 2) + 0.5) * CELL
		net.adj[n] = {}
	end
	-- Each neighbour takes three places: the landmark, the cost, and where the way is in src.edges, below 0 when it is
	-- read backwards
	local s, i, len, read = src.edges, 1, #src.edges, 0
	while i <= len do
		read = read + 1
		if read % PORTION == 0 then pause() end
		local a, b, cost = number2(s, i), number2(s, i + 2), number2(s, i + 4)
		local la, lb = net.adj[a], net.adj[b]
		local ka, kb = #la, #lb
		la[ka + 1], la[ka + 2], la[ka + 3] = b, cost, i
		lb[kb + 1], lb[kb + 2], lb[kb + 3] = a, cost, -i
		i = i + 9 + 2 * (digit(s, i + 8) % 46)
	end
	for row in src.areas:gmatch("%S+") do net.areas[#net.areas + 1] = row end
	net.edges, net.count = s, n
	injectHiddenPasses(net, c)
	if nets[c] then return nets[c] end -- read by someone else during a pause
	nets[c] = net
	ns.ROADS[c] = nil -- read for good
	return net
end

-- The landmark the ground at a point belongs to, or nil
local function landmarkAt(net, x, y)
	local row = net.areas[math.floor((net.top - x) / SQUARE) + 1]
	local col = math.floor((net.left - y) / SQUARE)
	if not row or col < 0 or col >= net.cols then return nil end
	for i = 1, #row, 3 do
		col = col - digit(row, i + 2)
		if col < 0 then
			local id = number2(row, i)
			return id > 0 and id or nil
		end
	end
	return nil
end

-- The cheapest ways from a landmark to all others: their cost (open ground, slopes and water cost more than a road), the
-- landmark before each on the way, and where the last piece of the way is in net.edges. The costs are whole yards, so
-- the open landmarks lie in buckets of 64 yards; one found cheaper later is just opened again.
-- scratchBest and bucketPool are reused across atomic searches to eliminate ~350 temporary table allocations per search.
local function searchFrom(net, start)
	local best = scratchBest
	for id in pairs(best) do best[id] = nil end
	best[start] = 0
	local prev, piece = {}, {}
	local b0
	local bn = #bucketPool
	if bn > 0 then
		b0 = bucketPool[bn]
		bucketPool[bn] = nil
	else
		b0 = {}
	end
	b0[1] = start
	local buckets, last, k = { [0] = b0 }, 0, 0
	local adj = net.adj
	while k <= last do
		local list = buckets[k]
		if list then
			local i = 1
			while list[i] do
				local u = list[i]
				local bu = best[u]
				if bu - bu % 64 == k * 64 then
					local near = adj[u]
					for j = 1, #near, 3 do
						local v, cost = near[j], bu + near[j + 1]
						local old = best[v]
						if not old or cost < old then
							best[v], prev[v], piece[v] = cost, u, near[j + 2]
							local b = (cost - cost % 64) / 64
							local to = buckets[b]
							if to then
								to[#to + 1] = v
							else
								local pn = #bucketPool
								if pn > 0 then
									to = bucketPool[pn]
									bucketPool[pn] = nil
								else
									to = {}
								end
								to[1] = v
								buckets[b] = to
								if b > last then last = b end
							end
						end
					end
				end
				i = i + 1
			end
			for j = 1, i - 1 do list[j] = nil end
			buckets[k] = nil
			if #bucketPool < 256 then
				bucketPool[#bucketPool + 1] = list
			end
		end
		k = k + 1
	end
	for id in pairs(best) do best[id] = nil end
	return { start = start, prev = prev, piece = piece, long = { [start] = 0 } }
end

local function treeOf(net, start, keptOnly)
	local trees = net.trees
	for i = 1, #trees do
		if trees[i].start == start then
			local t = table.remove(trees, i)
			table.insert(trees, 1, t)
			return t
		end
	end
	if keptOnly then return nil end
	pause()
	local t = searchFrom(net, start)
	table.insert(trees, 1, t)
	trees[KEEP_TREES + 1] = nil
	return t
end

local function straight(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

-- The length of a tree's way to a landmark, or nil when there is none
local function lengthTo(net, tree, id)
	local long = tree.long
	local known, sum = id, 0
	while not long[known] do
		local at = tree.piece[known]
		if not at then return nil end
		local absAt = math.abs(at)
		if absAt >= CUSTOM_BASE then
			sum = sum + net.custom[absAt - CUSTOM_BASE].yards
		else
			sum = sum + number2(net.edges, absAt + 6)
		end
		known = tree.prev[known]
	end
	long[id] = long[known] + sum
	return long[id]
end

-- The yards to walk between two points on the overland continent graph, or nil when there is no way on foot.
local function continentYards(a, b)
	if a.c ~= b.c then return nil end
	local line = straight(a.x, a.y, b.x, b.y)
	local net = load(a.c)
	if not net or line <= NEAR then return line end
	local la, lb = landmarkAt(net, a.x, a.y), landmarkAt(net, b.x, b.y)
	if not la or not lb then return line end
	if la == lb then return line end
	local key = la < lb and la * 10000 + lb or lb * 10000 + la
	local yards = net.pairs[key]
	if yards == nil then
		local t = treeOf(net, lb, true)
		if t then yards = lengthTo(net, t, la) else yards = lengthTo(net, treeOf(net, la), lb) end
		-- Only ways between fixed places are worth keeping: the player's landmark changes as they walk
		if a.fixed and b.fixed then net.pairs[key] = yards or false end
	end
	if not yards then return nil end
	return math.max(line, yards)
end

-- The bends of a piece of way and the landmark v it ends at, added to pts, recording each segment's cost rate in
-- rates (1.0 on painted roads / bridges / steep terrain, up to 2.2 on flat plains) for cost-aware endpoint joining.
-- The tree was searched from the other end, so a piece it read forwards is walked backwards.
local function addWay(net, pts, piece, v, rates)
	local n0 = #pts
	local absAt = math.abs(piece)
	if absAt >= CUSTOM_BASE then
		local ce = net.custom[absAt - CUSTOM_BASE]
		local way = ce and ce.way
		pts[n0].keep = true
		if way then
			if piece > 0 then
				for i = #way, 1, -1 do
					pts[#pts + 1] = { x = way[i][1], y = way[i][2], keep = true }
				end
			else
				for i = 1, #way do
					pts[#pts + 1] = { x = way[i][1], y = way[i][2], keep = true }
				end
			end
		end
		pts[#pts + 1] = { x = net.x[v], y = net.y[v], keep = true }
		for k = n0, #pts - 1 do rates[k] = 1.0 end
		return
	end
	local s, at = net.edges, absAt
	local eCost = number2(s, at + 4)
	local eLong = number2(s, at + 6)
	local bends = digit(s, at + 8)
	local bridge = bends >= 46
	bends = bends % 46
	local rawRate = eCost / (eLong > 1 and eLong or 1)
	local steep = (not bridge) and rawRate > 3.5
	local rate = (bridge or steep) and 1.0 or (rawRate <= 1.35 and (rawRate > 1.0 and rawRate or 1.0) or (rawRate < 2.2 and rawRate or 2.2))
	local from = number2(s, at)
	local x, y = net.x[from], net.y[from]
	for i = 0, bends - 1 do
		y = y - (digit(s, at + 9 + 2 * i) - 45) * CELL
		x = x - (digit(s, at + 10 + 2 * i) - 45) * CELL
		wayScratch[i + 1] = { x = x, y = y, keep = steep or nil }
	end
	if bridge or steep then pts[n0].keep = true end
	for i = 1, bends do pts[#pts + 1] = piece > 0 and wayScratch[bends + 1 - i] or wayScratch[i] end
	for i = 1, bends do wayScratch[i] = nil end
	pts[#pts + 1] = { x = net.x[v], y = net.y[v], keep = (bridge or steep) or nil }
	for k = n0, #pts - 1 do rates[k] = rate end
end

-- The point of the line p-q nearest to (x, y)
local function nearestOn(p, q, x, y)
	local dx, dy = q.x - p.x, q.y - p.y
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and ((x - p.x) * dx + (y - p.y) * dy) / l2 or 0
	t = math.max(0, math.min(1, t))
	return p.x + dx * t, p.y + dy * t
end

-- Joins the start of a way where it pays in road-weighted cost for someone at (x, y), not at its first landmark, which
-- may lie behind them. From inside a mountain city the way starts at the gate (marked keep so the far end never skips it).
local function joinAtStart(pts, rates, x, y, gate, outRates)
	if gate then
		pts[1].keep = true
		table.insert(pts, 1, { x = x, y = y })
		outRates[1] = OFF_ROAD
		for i = 1, #pts - 2 do outRates[i + 1] = rates[i] end
		for i = #pts, #outRates do outRates[i] = nil end
		return pts, outRates
	end
	local bestScore, bestAt, bx, by = math.huge, 1, pts[1].x, pts[1].y
	local prefixPhys, prefixCost = 0, 0
	for i = 1, #pts - 1 do
		if prefixPhys > JOIN or (i > 1 and pts[i].keep) then break end
		local p, q = pts[i], pts[i + 1]
		local r = rates[i] or 1.0
		local qx, qy = nearestOn(p, q, x, y)
		local score = straight(x, y, qx, qy) * OFF_ROAD - (prefixCost + straight(p.x, p.y, qx, qy) * r)
		if score < bestScore then bestScore, bestAt, bx, by = score, i, qx, qy end
		local segLen = straight(p.x, p.y, q.x, q.y)
		prefixPhys = prefixPhys + segLen
		prefixCost = prefixCost + segLen * r
	end
	local out = { { x = x, y = y }, { x = bx, y = by } }
	outRates[1] = OFF_ROAD
	outRates[2] = rates[bestAt] or 1.0
	local k = 2
	for i = bestAt + 1, #pts do
		out[#out + 1] = pts[i]
		if i < #pts then
			k = k + 1
			outRates[k] = rates[i]
		end
	end
	for i = k + 1, #outRates do outRates[i] = nil end
	return out, outRates
end

-- Leaves the end of a way where it pays in road-weighted cost toward target (x, y), without allocating a reversed copy.
local function joinAtEnd(pts, rates, x, y, gate)
	if gate then
		pts[#pts].keep = true
		pts[#pts + 1] = { x = x, y = y }
		return pts
	end
	local n = #pts
	local bestScore, bestAt, bx, by = math.huge, n - 1, pts[n].x, pts[n].y
	local suffixPhys, suffixCost = 0, 0
	for i = n - 1, 1, -1 do
		if suffixPhys > JOIN or (i < n - 1 and pts[i + 1].keep) then break end
		local p, q = pts[i], pts[i + 1]
		local r = rates[i] or 1.0
		local qx, qy = nearestOn(p, q, x, y)
		local score = straight(x, y, qx, qy) * OFF_ROAD - (suffixCost + straight(qx, qy, q.x, q.y) * r)
		if score < bestScore then bestScore, bestAt, bx, by = score, i, qx, qy end
		local segLen = straight(p.x, p.y, q.x, q.y)
		suffixPhys = suffixPhys + segLen
		suffixCost = suffixCost + segLen * r
	end
	for i = n, bestAt + 1, -1 do pts[i] = nil end
	pts[#pts + 1] = { x = bx, y = by }
	pts[#pts + 1] = { x = x, y = y }
	return pts
end

-- Cuts spurs (out to a bridge's end and back, never skipping across kept bridge/pass/steep points) and optionally leaves
-- out small bends (Douglas-Peucker when STRAIGHTEN > 0).
local function smooth(pts)
	local cut, i = {}, 1
	while i <= #pts do
		local cur = pts[i]
		local prev = cut[#cut]
		if prev and straight(prev.x, prev.y, cur.x, cur.y) < 0.5 then
			if cur.keep then prev.keep = true end
		else
			cut[#cut + 1] = cur
		end
		local skip = i + 1
		local maxJ = math.min(#pts, i + 6)
		for j = maxJ, i + 2, -1 do
			if straight(pts[i].x, pts[i].y, pts[j].x, pts[j].y) <= SPUR then
				local hasKeep = false
				for k = i + 1, j - 1 do
					if pts[k].keep then hasKeep = true break end
				end
				if not hasKeep then
					skip = j
					break
				end
			end
		end
		i = skip
	end
	if #cut > 1 then
		local last = pts[#pts]
		local tail = cut[#cut]
		if straight(tail.x, tail.y, last.x, last.y) < 0.5 then
			tail.x, tail.y = last.x, last.y
		end
	end
	pts = cut
	if STRAIGHTEN <= 0 then return pts end
	local keep = { [1] = true, [#pts] = true }
	local stack, top, from = {}, 0, 1
	for k = 2, #pts do
		if pts[k].keep or k == #pts then
			keep[k] = true
			stack[top + 1], stack[top + 2] = from, k
			top, from = top + 2, k
		end
	end
	while top > 0 do
		local a, b = stack[top - 1], stack[top]
		top = top - 2
		local far, farD = nil, STRAIGHTEN
		for k = a + 1, b - 1 do
			local x, y = nearestOn(pts[a], pts[b], pts[k].x, pts[k].y)
			local d = straight(x, y, pts[k].x, pts[k].y)
			if d > farD then far, farD = k, d end
		end
		if far then
			keep[far] = true
			stack[top + 1], stack[top + 2], stack[top + 3], stack[top + 4] = a, far, far, b
			top = top + 4
		end
	end
	local out = {}
	for k = 1, #pts do
		if keep[k] then out[#out + 1] = pts[k] end
	end
	return out
end

-- The overland way on foot from a to b (raw point list without .c/.rest), or nil when unreachable.
local function continentWayRaw(a, b)
	local net = load(a.c)
	local la = net and landmarkAt(net, a.x, a.y)
	local lb = net and landmarkAt(net, b.x, b.y)
	if not la or not lb or la == lb or straight(a.x, a.y, b.x, b.y) <= NEAR then
		return { { x = a.x, y = a.y }, { x = b.x, y = b.y } }
	end
	local t = treeOf(net, lb) -- from the far end: the target stays while the player walks
	if la ~= lb and not t.prev[la] then return nil end
	local pts = { { x = net.x[la], y = net.y[la] } }
	local u = la
	while u ~= lb do
		addWay(net, pts, t.piece[u], t.prev[u], segRates)
		u = t.prev[u]
	end
	for i = #pts, #segRates do segRates[i] = nil end
	local r2
	pts, r2 = joinAtStart(pts, segRates, a.x, a.y, net.gates[la], segRatesOut)
	pts = joinAtEnd(pts, r2, b.x, b.y, net.gates[lb])
	return smooth(pts)
end

-- ============================================================================
-- High-precision Capital City Street Graph Engine (CityRoads.lua)
-- ============================================================================

local function segProject(ax, ay, bx, by, px, py)
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and ((px - ax) * dx + (py - ay) * dy) / l2 or 0
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	return ax + dx * t, ay + dy * t, t
end

local function loadCity(mapID)
	local cn = cityNets[mapID]
	if cn ~= nil then return cn or nil end
	local src = ns.CITY_ROADS and ns.CITY_ROADS[mapID]
	if not src then
		cityNets[mapID] = false
		return nil
	end
	local n = #src.x
	local skip = (not ns.isForever) and src.forever or nil
	local adj, edges = {}, {}
	for i = 1, n do adj[i] = {} end
	local se = src.edges
	for i = 1, #se, 2 do
		local u, v = se[i], se[i + 1]
		if not (skip and (skip[u] or skip[v])) then
			local len = straight(src.x[u], src.y[u], src.x[v], src.y[v])
			local ek = #edges
			edges[ek + 1], edges[ek + 2], edges[ek + 3] = u, v, len
			local au, av = adj[u], adj[v]
			local ku, kv = #au, #av
			au[ku + 1], au[ku + 2] = v, len
			av[kv + 1], av[kv + 2] = u, len
		end
	end
	local exits = {}
	for i = 1, #src.exits do
		local ex = src.exits[i]
		exits[i] = {
			node = ex.node,
			cost = ex.cost or 20,
			portal = ex.portal and true or false,
			out = { c = src.c, x = ex.x, y = ex.y, fixed = true },
		}
	end
	cn = {
		id = mapID, c = src.c, n = n, x = src.x, y = src.y,
		core = src.core, coreDist = src.coreDist or 70,
		edges = edges, adj = adj, exits = exits,
		exitCacheX = nil, exitCacheY = nil, exitCacheD = {},
	}
	cityNets[mapID] = cn
	return cn
end

local function nearestCityEdgeDist(cn, px, py)
	local edges, nx, ny = cn.edges, cn.x, cn.y
	local best = math.huge
	for i = 1, #edges, 3 do
		local u, v = edges[i], edges[i + 1]
		local qx, qy = segProject(nx[u], ny[u], nx[v], ny[v], px, py)
		local d = straight(px, py, qx, qy)
		if d < best then best = d end
	end
	return best
end

-- Identify which capital city street graph owns point pt, or nil when outside.
-- Explicit city mapIDs always match (even on overhead bridges or underground sewers); explicit outdoor zone mapIDs
-- never match (so Mulgore grass under a bridge or the Tirisfal highway above Undercity stay outdoors).
-- When mapID is nil or a continent map (e.g. Flight Masters / external callers), fall back to tight spatial core.
local function cityFor(pt)
	if not pt or pt.c == nil or not ns.CITY_ROADS then return nil end
	if not nets[pt.c] and not (ns.ROADS and ns.ROADS[pt.c]) then return nil end
	local x, y = pt.x, pt.y
	local mid = pt.mapID
	if mid then
		local spec = ns.CITY_ROADS[mid]
		if spec then
			local core = spec.core
			if spec.c == pt.c and core
				and x >= core[1] - 600 and x <= core[2] + 600
				and y >= core[3] - 600 and y <= core[4] + 600 then
				return mid
			end
			return nil
		end
		if mid ~= 1414 and mid ~= 1415 and mid ~= 947 then
			return nil
		end
	end
	local list = ns.CITY_BY_CONT and ns.CITY_BY_CONT[pt.c]
	if not list then return nil end
	for i = 1, #list do
		local cid = list[i]
		local spec = ns.CITY_ROADS[cid]
		local core = spec and spec.core
		if core and x >= core[1] and x <= core[2] and y >= core[3] and y <= core[4] then
			local cn = loadCity(cid)
			if cn and nearestCityEdgeDist(cn, x, y) <= cn.coreDist then
				return cid
			end
		end
	end
	return nil
end

function Roads.inCity(pt)
	return cityFor(pt) ~= nil
end

-- Project (px, py) onto up to CITY_MAX_SNAP nearest street edges within best + CITY_SNAP_SLACK (zero allocations)
local function snapCity(cn, px, py, slots)
	local edges, nx, ny = cn.edges, cn.x, cn.y
	local best = math.huge
	for i = 1, #edges, 3 do
		local u, v = edges[i], edges[i + 1]
		local qx, qy = segProject(nx[u], ny[u], nx[v], ny[v], px, py)
		local d = straight(px, py, qx, qy)
		if d < best then best = d end
	end
	local limit = best + CITY_SNAP_SLACK
	local count = 0
	for i = 1, #edges, 3 do
		local u, v, len = edges[i], edges[i + 1], edges[i + 2]
		local qx, qy, t = segProject(nx[u], ny[u], nx[v], ny[v], px, py)
		local d = straight(px, py, qx, qy)
		if d <= limit then
			local pos = count + 1
			if pos > CITY_MAX_SNAP then
				if d >= slots[CITY_MAX_SNAP].off then
					pos = 0
				else
					pos = CITY_MAX_SNAP
				end
			else
				count = pos
			end
			if pos > 0 then
				while pos > 1 and d < slots[pos - 1].off do
					local prevSlot, curSlot = slots[pos - 1], slots[pos]
					curSlot.off, curSlot.ei, curSlot.u, curSlot.v = prevSlot.off, prevSlot.ei, prevSlot.u, prevSlot.v
					curSlot.qx, curSlot.qy, curSlot.t, curSlot.len = prevSlot.qx, prevSlot.qy, prevSlot.t, prevSlot.len
					pos = pos - 1
				end
				local s = slots[pos]
				s.off, s.ei, s.u, s.v, s.qx, s.qy, s.t, s.len = d, i, u, v, qx, qy, t, len
			end
		end
	end
	return count, best
end

-- Flat O(N^2) zero-GC Dijkstra over a capital's street graph (N <= 71 -> ~0.015 ms, 0 heap allocations)
local function runCityDijkstra(cn, snaps, count, startNode)
	local n = cn.n
	for i = 1, n do
		cDist[i], cPrev[i], cDone[i] = math.huge, 0, false
	end
	if startNode then
		cDist[startNode] = 0
		cStartQx[startNode], cStartQy[startNode] = cn.x[startNode], cn.y[startNode]
	else
		for i = 1, count do
			local s = snaps[i]
			local base = s.off * CITY_OFF_MULT
			local cu = base + s.len * s.t
			if cu < cDist[s.u] then
				cDist[s.u], cPrev[s.u], cStartQx[s.u], cStartQy[s.u] = cu, 0, s.qx, s.qy
			end
			local cv = base + s.len * (1 - s.t)
			if cv < cDist[s.v] then
				cDist[s.v], cPrev[s.v], cStartQx[s.v], cStartQy[s.v] = cv, 0, s.qx, s.qy
			end
		end
	end
	local adjAll = cn.adj
	for _ = 1, n do
		local u, du = nil, math.huge
		for i = 1, n do
			if not cDone[i] and cDist[i] < du then u, du = i, cDist[i] end
		end
		if not u then break end
		cDone[u] = true
		local adj = adjAll[u]
		for j = 1, #adj, 2 do
			local v, nd = adj[j], du + adj[j + 1]
			if nd < cDist[v] then
				cDist[v], cPrev[v] = nd, u
			end
		end
	end
end

local function citySameSegment(a, b, na, offA, nb, offB)
	for i = 1, na do
		local ei = cSnapA[i].ei
		for j = 1, nb do
			if cSnapB[j].ei == ei then return true end
		end
	end
	if straight(a.x, a.y, b.x, b.y) <= CITY_DIRECT and offA <= 35 and offB <= 35 then
		for i = 1, na do
			local ua, va = cSnapA[i].u, cSnapA[i].v
			for j = 1, nb do
				local ub, vb = cSnapB[j].u, cSnapB[j].v
				if ua == ub or ua == vb or va == ub or va == vb then return true end
			end
		end
	end
	return false
end

local function cityBestTarget(nb)
	local bestCost, bestNode, eqx, eqy = math.huge, nil, 0, 0
	for i = 1, nb do
		local s = cSnapB[i]
		local base = s.off * CITY_OFF_MULT
		local cu = cDist[s.u] + s.len * s.t + base
		if cu < bestCost then bestCost, bestNode, eqx, eqy = cu, s.u, s.qx, s.qy end
		local cv = cDist[s.v] + s.len * (1 - s.t) + base
		if cv < bestCost then bestCost, bestNode, eqx, eqy = cv, s.v, s.qx, s.qy end
	end
	return bestNode, bestCost, eqx, eqy
end

local function pushUniquePt(pts, x, y)
	local prev = pts[#pts]
	if not prev or straight(prev.x, prev.y, x, y) > 2.5 then
		pts[#pts + 1] = { x = x, y = y }
	end
end

-- Build exact city polyline from sequence in cSeq[1..seqLen] with start/end projections
local function buildCityPts(cn, ax, ay, sqx, sqy, bx, by, eqx, eqy, seqLen)
	local nx, ny = cn.x, cn.y
	local iStart, iEnd = 1, seqLen
	if seqLen >= 2 and sqx then
		local u1, u2 = cSeq[1], cSeq[2]
		local px, py, t = segProject(nx[u1], ny[u1], nx[u2], ny[u2], sqx, sqy)
		if t > 0.01 and straight(px, py, sqx, sqy) < 2.0 then iStart = 2 end
	end
	if seqLen >= 2 and eqx then
		local v1, v2 = cSeq[seqLen], cSeq[seqLen - 1]
		local px, py, t = segProject(nx[v1], ny[v1], nx[v2], ny[v2], eqx, eqy)
		if t > 0.01 and straight(px, py, eqx, eqy) < 2.0 then iEnd = seqLen - 1 end
	end
	local pts = { { x = ax, y = ay } }
	if sqx then pushUniquePt(pts, sqx, sqy) end
	for i = iStart, iEnd do
		local id = cSeq[i]
		pushUniquePt(pts, nx[id], ny[id])
	end
	if eqx then pushUniquePt(pts, eqx, eqy) end
	local last = pts[#pts]
	if straight(last.x, last.y, bx, by) > 2.5 or #pts == 1 then
		pts[#pts + 1] = { x = bx, y = by }
	else
		last.x, last.y = bx, by
	end
	return pts
end

local function extractSeq(endNode)
	local len = 0
	local cur = endNode
	while cur and cur ~= 0 do
		len = len + 1
		cSeq[len] = cur
		cur = cPrev[cur]
	end
	local lo, hi = 1, len
	while lo < hi do
		cSeq[lo], cSeq[hi] = cSeq[hi], cSeq[lo]
		lo, hi = lo + 1, hi - 1
	end
	return len
end

local function citySameYards(cn, a, b)
	local na, offA = snapCity(cn, a.x, a.y, cSnapA)
	local nb, offB = snapCity(cn, b.x, b.y, cSnapB)
	if na == 0 or nb == 0 then return straight(a.x, a.y, b.x, b.y) end
	if citySameSegment(a, b, na, offA, nb, offB) then
		return straight(a.x, a.y, b.x, b.y)
	end
	runCityDijkstra(cn, cSnapA, na, nil)
	local bestNode, bestCost = cityBestTarget(nb)
	if not bestNode then return nil end
	return bestCost
end

local function citySameWay(cn, a, b)
	local na, offA = snapCity(cn, a.x, a.y, cSnapA)
	local nb, offB = snapCity(cn, b.x, b.y, cSnapB)
	if na == 0 or nb == 0 or citySameSegment(a, b, na, offA, nb, offB) then
		return { { x = a.x, y = a.y }, { x = b.x, y = b.y } }
	end
	runCityDijkstra(cn, cSnapA, na, nil)
	local bestNode, _, eqx, eqy = cityBestTarget(nb)
	if not bestNode then return nil end
	local len = extractSeq(bestNode)
	local first = cSeq[1]
	return buildCityPts(cn, a.x, a.y, cStartQx[first], cStartQy[first], b.x, b.y, eqx, eqy, len)
end

-- Distances from (x, y) inside city cn to every exit (including exit.cost); cached per city for O(1) reuse in Travel.plan.
-- A table of its own for every call: the searches that follow may pause for a frame, and another addon asks meanwhile.
local function cityToExits(cn, x, y)
	local exits, outArr = cn.exits, {}
	if cn.exitCacheX == x and cn.exitCacheY == y then
		for i = 1, #exits do outArr[i] = cn.exitCacheD[i] end
		return outArr
	end
	local na = snapCity(cn, x, y, cSnapA)
	if na == 0 then
		for i = 1, #exits do
			local d = math.huge
			cn.exitCacheD[i], outArr[i] = d, d
		end
	else
		runCityDijkstra(cn, cSnapA, na, nil)
		for i = 1, #exits do
			local ex = exits[i]
			local d = cDist[ex.node] < math.huge and (cDist[ex.node] + ex.cost) or math.huge
			cn.exitCacheD[i], outArr[i] = d, d
		end
	end
	cn.exitCacheX, cn.exitCacheY = x, y
	return outArr
end

local function cityWayToNode(cn, a, nodeId)
	local na = snapCity(cn, a.x, a.y, cSnapA)
	if na == 0 then return { { x = a.x, y = a.y }, { x = cn.x[nodeId], y = cn.y[nodeId] } } end
	runCityDijkstra(cn, cSnapA, na, nil)
	if cDist[nodeId] == math.huge then return nil end
	local len = extractSeq(nodeId)
	local first = cSeq[1]
	return buildCityPts(cn, a.x, a.y, cStartQx[first], cStartQy[first], cn.x[nodeId], cn.y[nodeId], nil, nil, len)
end

local function cityWayFromNode(cn, nodeId, b)
	local nb = snapCity(cn, b.x, b.y, cSnapB)
	if nb == 0 then return { { x = cn.x[nodeId], y = cn.y[nodeId] }, { x = b.x, y = b.y } } end
	runCityDijkstra(cn, nil, 0, nodeId)
	local bestNode, _, eqx, eqy = cityBestTarget(nb)
	if not bestNode then return nil end
	local len = extractSeq(bestNode)
	return buildCityPts(cn, cn.x[nodeId], cn.y[nodeId], nil, nil, b.x, b.y, eqx, eqy, len)
end

local function stitchPts(first, second)
	for i = 1, #second do
		pushUniquePt(first, second[i].x, second[i].y)
	end
	return first
end

-- The yards to walk between two points, or nil when there is no way on foot. Routes inside, leaving, or entering any
-- of the 6 major capitals use their exact street/bridge/canal graphs and hand off cleanly to the overland network.
function Roads.yards(a, b)
	if a.c ~= b.c then return nil end
	local ca, cb = cityFor(a), cityFor(b)
	if not ca and not cb then
		return continentYards(a, b)
	end
	if ca and ca == cb then
		local cn = loadCity(ca)
		return cn and citySameYards(cn, a, b) or continentYards(a, b)
	end
	if ca and not cb then
		local cn = loadCity(ca)
		if not cn then return continentYards(a, b) end
		local cExitDistA = cityToExits(cn, a.x, a.y)
		local best = math.huge
		local exits = cn.exits
		for i = 1, #exits do
			local dc = cExitDistA[i]
			if dc < best then
				local dout = continentYards(exits[i].out, b)
				if dout and dc + dout < best then best = dc + dout end
			end
		end
		return best < math.huge and best or nil
	end
	if not ca and cb then
		local cn = loadCity(cb)
		if not cn then return continentYards(a, b) end
		local cExitDistB = cityToExits(cn, b.x, b.y)
		local best = math.huge
		local exits = cn.exits
		for i = 1, #exits do
			local dc = cExitDistB[i]
			if dc < best then
				local dout = continentYards(a, exits[i].out)
				if dout and dout + dc < best then best = dout + dc end
			end
		end
		return best < math.huge and best or nil
	end
	local cnA, cnB = loadCity(ca), loadCity(cb)
	if not cnA or not cnB then return continentYards(a, b) end
	local cExitDistA = cityToExits(cnA, a.x, a.y)
	local cExitDistB = cityToExits(cnB, b.x, b.y)
	local best = math.huge
	local exA, exB = cnA.exits, cnB.exits
	for i = 1, #exA do
		local da = cExitDistA[i]
		if da < best then
			for j = 1, #exB do
				local db = cExitDistB[j]
				if da + db < best then
					local dout = continentYards(exA[i].out, exB[j].out)
					if dout and da + dout + db < best then best = da + dout + db end
				end
			end
		end
	end
	return best < math.huge and best or nil
end

-- The way on foot from a to b: its points in order ({ x, y }, both ends with them), each with .rest, the yards left
-- from there, or nil when there is no way. Where there is no network it is the straight line.
function Roads.way(a, b)
	if a.c ~= b.c then return nil end
	local pts
	local ca, cb = cityFor(a), cityFor(b)
	if not ca and not cb then
		pts = continentWayRaw(a, b)
	elseif ca and ca == cb then
		local cn = loadCity(ca)
		pts = cn and citySameWay(cn, a, b) or continentWayRaw(a, b)
	elseif ca and not cb then
		local cn = loadCity(ca)
		if not cn then
			pts = continentWayRaw(a, b)
		else
			local cExitDistA = cityToExits(cn, a.x, a.y)
			local best, bestI = math.huge, nil
			local exits = cn.exits
			for i = 1, #exits do
				local dc = cExitDistA[i]
				if dc < best then
					local dout = continentYards(exits[i].out, b)
					if dout and dc + dout < best then best, bestI = dc + dout, i end
				end
			end
			if bestI then
				local ex = exits[bestI]
				local leg1 = cityWayToNode(cn, a, ex.node)
				local leg2 = leg1 and continentWayRaw(ex.out, b)
				if leg1 and leg2 then pts = stitchPts(leg1, leg2) end
			end
		end
	elseif not ca and cb then
		local cn = loadCity(cb)
		if not cn then
			pts = continentWayRaw(a, b)
		else
			local cExitDistB = cityToExits(cn, b.x, b.y)
			local best, bestI = math.huge, nil
			local exits = cn.exits
			for i = 1, #exits do
				local dc = cExitDistB[i]
				if dc < best then
					local dout = continentYards(a, exits[i].out)
					if dout and dout + dc < best then best, bestI = dout + dc, i end
				end
			end
			if bestI then
				local ex = exits[bestI]
				local leg1 = continentWayRaw(a, ex.out)
				local leg2 = leg1 and cityWayFromNode(cn, ex.node, b)
				if leg1 and leg2 then pts = stitchPts(leg1, leg2) end
			end
		end
	else
		local cnA, cnB = loadCity(ca), loadCity(cb)
		if not cnA or not cnB then
			pts = continentWayRaw(a, b)
		else
			local cExitDistA = cityToExits(cnA, a.x, a.y)
			local cExitDistB = cityToExits(cnB, b.x, b.y)
			local best, bi, bj = math.huge, nil, nil
			local exA, exB = cnA.exits, cnB.exits
			for i = 1, #exA do
				local da = cExitDistA[i]
				if da < best then
					for j = 1, #exB do
						local db = cExitDistB[j]
						if da + db < best then
							local dout = continentYards(exA[i].out, exB[j].out)
							if dout and da + dout + db < best then best, bi, bj = da + dout + db, i, j end
						end
					end
				end
			end
			if bi and bj then
				local leg1 = cityWayToNode(cnA, a, exA[bi].node)
				local leg2 = leg1 and continentWayRaw(exA[bi].out, exB[bj].out)
				local leg3 = leg2 and cityWayFromNode(cnB, exB[bj].node, b)
				if leg1 and leg2 and leg3 then
					pts = stitchPts(stitchPts(leg1, leg2), leg3)
				end
			end
		end
	end
	if not pts then return nil end
	pts.c = a.c
	pts[#pts].rest = 0
	for i = #pts - 1, 1, -1 do
		pts[i].rest = pts[i + 1].rest + straight(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y)
	end
	return pts
end

-- For someone at (x, y) on their way along pts: a point `ahead` yards further on it, the yards left to its end and the
-- yards they stand off it
function Roads.follow(pts, x, y, ahead)
	local off, at, px, py = math.huge, 1, pts[1].x, pts[1].y
	for i = 1, #pts - 1 do
		local qx, qy = nearestOn(pts[i], pts[i + 1], x, y)
		local d = straight(x, y, qx, qy)
		if d < off - 0.5 then off, at, px, py = d, i, qx, qy end
	end
	local left = straight(px, py, pts[at + 1].x, pts[at + 1].y) + pts[at + 1].rest
	local goal = left - ahead
	if goal <= 0 then
		local last = pts[#pts]
		return last.x, last.y, left + off, off
	end
	local i = at
	while pts[i + 1].rest > goal do i = i + 1 end
	local p, q = pts[i], pts[i + 1]
	local span = p.rest - q.rest
	local t = span > 0 and (goal - q.rest) / span or 0
	return q.x + (p.x - q.x) * t, q.y + (p.y - q.y) * t, left + off, off
end

-- Hidden passes / unmarked tunnels crossed by a walk polyline (in traversal order), or nil when none
function Roads.passesOnPath(pts)
	if not pts or #pts < 2 or pts.c == nil then return nil end
	local list = ns.HIDDEN_PASSES_BY_CONT and ns.HIDDEN_PASSES_BY_CONT[pts.c]
	if not list then return nil end
	local hits, order = nil, nil
	for k = 1, #list do
		local p = list[k]
		if ((not p.foreverOnly) or ns.isForever) and p.mx and p.my and p.radius then
			local rad2 = p.radius * p.radius
			local bestI = nil
			for i = 1, #pts - 1 do
				local qx, qy = nearestOn(pts[i], pts[i + 1], p.mx, p.my)
				local dx, dy = qx - p.mx, qy - p.my
				if (dx * dx + dy * dy) <= rad2 then
					bestI = i
					break
				end
			end
			if bestI then
				if not hits then hits, order = {}, {} end
				hits[#hits + 1] = p
				order[p] = bestI
			end
		end
	end
	if hits and #hits > 1 then
		table.sort(hits, function(a, b) return order[a] < order[b] end)
	end
	return hits
end
