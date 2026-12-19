local ADDON, ns = ...

-- The way on foot: along the roads, valleys, bridges and tunnels of the world instead of a straight line over the
-- mountains. The game has no road data for addons; ns.ROADS (RoadsForever.lua, RoadsEra.lua) is our own network, made
-- from the terrain of the game itself. Every spot of ground belongs to one landmark; the ways between
-- landmarks are searched like a road map. All points are world points { c, x, y }: continent, yards north, yards west.

local Roads = {}
ns.Roads = Roads
-- Shared read-only road engine bridge for sibling Forever addons (e.g. GoldLoopForever) to avoid duplicate terrain RAM.
_G.NavigatorForeverRoads = Roads

local CELL = 100 / 24     -- yards of a cell of the network
local SQUARE = CELL * 8   -- yards of a square of its areas
local OFF_ROAD = 1.5      -- a yard off the known way counts as this many on it
local NEAR = 90           -- yards: so near, the way is the straight line
local JOIN = 450          -- yards from each end of a way in which it may be joined or left early
local STRAIGHTEN = 9      -- yards: smaller bends of a way are left out
local SPUR = 22           -- yards: a way that comes back this near to itself is cut short
local KEEP_TREES = 3      -- searches kept (target + player + hub; lean memory footprint)
local PORTION = 1500      -- landmarks or ways between them read in one piece of work
local CUSTOM_BASE = 100000000 -- sentinel offset for runtime-injected hidden pass edges

local nets = {}
local scratchBest, bucketPool, wayScratch = {}, {}, {}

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
			local la = nearestLandmark(net, patch.a[1], patch.a[2], 50)
			local lb = nearestLandmark(net, patch.b[1], patch.b[2], 50)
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

-- The yards to walk between two points, or nil when there is no way on foot. Where there is no network the straight
-- line counts.
function Roads.yards(a, b)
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

-- The bends of a piece of way and the landmark v it ends at, added to pts. The tree was searched from the other end, so
-- a piece it read forwards is walked backwards.
local function addWay(net, pts, piece, v)
	local absAt = math.abs(piece)
	if absAt >= CUSTOM_BASE then
		local ce = net.custom[absAt - CUSTOM_BASE]
		local way = ce and ce.way
		pts[#pts].keep = true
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
		return
	end
	local s, at = net.edges, absAt
	local bends = digit(s, at + 8)
	local bridge = bends >= 46
	bends = bends % 46
	local from = number2(s, at)
	local x, y = net.x[from], net.y[from]
	for i = 0, bends - 1 do
		y = y - (digit(s, at + 9 + 2 * i) - 45) * CELL
		x = x - (digit(s, at + 10 + 2 * i) - 45) * CELL
		wayScratch[i + 1] = { x = x, y = y }
	end
	if bridge then pts[#pts].keep = true end
	for i = 1, bends do pts[#pts + 1] = piece > 0 and wayScratch[bends + 1 - i] or wayScratch[i] end
	for i = 1, bends do wayScratch[i] = nil end
	pts[#pts + 1] = { x = net.x[v], y = net.y[v], keep = bridge }
end

-- The point of the line p-q nearest to (x, y)
local function nearestOn(p, q, x, y)
	local dx, dy = q.x - p.x, q.y - p.y
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and ((x - p.x) * dx + (y - p.y) * dy) / l2 or 0
	t = math.max(0, math.min(1, t))
	return p.x + dx * t, p.y + dy * t
end

-- Joins a way where it pays for someone at (x, y), not at its first landmark, which may lie behind them. From inside a
-- mountain city the way starts at the gate.
local function joinAt(pts, x, y, gate)
	if gate then
		table.insert(pts, 1, { x = x, y = y })
		return pts
	end
	local rest = {}
	rest[#pts] = 0
	for i = #pts - 1, 1, -1 do rest[i] = rest[i + 1] + straight(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y) end
	local bestCost, bestAt, bx, by = math.huge, 1, pts[1].x, pts[1].y
	for i = 1, #pts - 1 do
		if rest[1] - rest[i] > JOIN or (i > 1 and pts[i].keep) then break end
		local qx, qy = nearestOn(pts[i], pts[i + 1], x, y)
		local cost = straight(x, y, qx, qy) * OFF_ROAD + straight(qx, qy, pts[i + 1].x, pts[i + 1].y) + rest[i + 1]
		if cost < bestCost then bestCost, bestAt, bx, by = cost, i, qx, qy end
	end
	local out = { { x = x, y = y }, { x = bx, y = by } }
	for i = bestAt + 1, #pts do out[#out + 1] = pts[i] end
	return out
end

local function reversed(pts)
	local out = {}
	for i = #pts, 1, -1 do out[#out + 1] = pts[i] end
	return out
end

-- Cuts spurs (out to a bridge's end and back) and leaves out small bends (Douglas-Peucker)
local function smooth(pts)
	local cut, i = {}, 1
	while i <= #pts do
		cut[#cut + 1] = pts[i]
		local skip = i + 1
		for j = math.min(#pts, i + 6), i + 2, -1 do
			if straight(pts[i].x, pts[i].y, pts[j].x, pts[j].y) <= SPUR then
				skip = j
				break
			end
		end
		i = skip
	end
	pts = cut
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

-- The way on foot from a to b: its points in order ({ x, y }, both ends with them), each with .rest, the yards left
-- from there, or nil when there is no way. Where there is no network it is the straight line.
function Roads.way(a, b)
	if a.c ~= b.c then return nil end
	local pts
	local net = load(a.c)
	local la = net and landmarkAt(net, a.x, a.y)
	local lb = net and landmarkAt(net, b.x, b.y)
	if not la or not lb or la == lb or straight(a.x, a.y, b.x, b.y) <= NEAR then
		pts = { { x = a.x, y = a.y }, { x = b.x, y = b.y } }
	else
		local t = treeOf(net, lb) -- from the far end: the target stays while the player walks
		if la ~= lb and not t.prev[la] then return nil end
		pts = { { x = net.x[la], y = net.y[la] } }
		local u = la
		while u ~= lb do
			addWay(net, pts, t.piece[u], t.prev[u])
			u = t.prev[u]
		end
		pts = joinAt(pts, a.x, a.y, net.gates[la])
		pts = reversed(joinAt(reversed(pts), b.x, b.y, net.gates[lb]))
		pts = smooth(pts)
	end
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
