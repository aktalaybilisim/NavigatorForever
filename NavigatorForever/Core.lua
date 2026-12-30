local ADDON, ns = ...

local Core = {}
ns.Core = Core

local Explore = ns.Explore
local L, T = ns.L, ns.T

-- Weak-keyed maps so we NEVER write custom fields onto Blizzard frames/pins (prevents taint).
local hookedPins = setmetatable({}, { __mode = "k" })
local fogFrames = setmetatable({}, { __mode = "k" })
local knownPins = {}
local lastExploredByMap = {}
local questCache = {}
local qMods = nil
local Special = { cache = {}, starterIndex = nil, starterZoneMapRef = nil }
local Focus = { questId = nil, source = nil, syncing = false, trackerHooked = false, trackerMenuHooked = false }
local PerfCache = {
	explore = {},
	worldSummary = nil,
	worldSummaryForever = nil,
	questCounts = {},
	activeByZone = nil,
	activeDungeons = nil,
	activeDungeonIds = nil,
	focusMeta = {},
	otherFaction = {},
	entranceDungeons = {},
	questStatus = {},  -- [quest id] = how the player stands with it, for quest chains and details
	logHeaders = nil,  -- the Quest Log under the game's own headers (Core.getQuestLogHeaders)
	logRecords = {},   -- [quest id] = the record of a quest in the log
	zoneByName = nil,  -- [lower-case name] = uiMapID of the continents' zones and cities
	logSig = nil,
	logIdsSig = nil,
	logUpdateQueued = false,
	version = 0,       -- grows with every clearing: what was worked out before it is out of date
}
local savedDeathLoc = nil
local savedPreDeathTarget = nil

ns.activeTarget = nil
ns.setBlizzWaypoint = false

local function copyDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			copyDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Long work in slices. The game stops an addon's code that runs too long in one go ("script ran too long"; in a fight
-- after about 0.2 s, and the game's own work on the same key press seems to count too). So what the panel shows is worked
-- out in a coroutine: its loops call Core.breathe(), which ends the slice when the time is used up, and the rest follows
-- in the next frame. Called from anywhere else Core.breathe() does nothing.
-- Lua cannot stop inside a pcall or a table.sort: never call it, or anything that calls it, from within one.

local Slice = { co = nil, from = 0, stopAt = 0 }

-- True inside a slice whose time is used up, or has less than room milliseconds left. The clock is shared by all addons
-- and jumps back to 0 when one of them starts it anew
function Core.isSliceOver(room)
	if not Slice.co or coroutine.running() ~= Slice.co then return false end
	local now = debugprofilestop()
	return now + (room or 0) >= Slice.stopAt or now < Slice.from
end

function Core.breathe(room)
	if Core.isSliceOver(room) then coroutine.yield() end
end

-- Lets a coroutine work for about ms milliseconds: true when it is done, false and the error when it failed, nil when
-- there is more to do. Without the game's clock or timers it works to its end.
function Core.runSlice(co, ms)
	local co0, from0, stop0 = Slice.co, Slice.from, Slice.stopAt
	if type(debugprofilestop) == "function" and C_Timer and C_Timer.After then
		Slice.co, Slice.from = co, debugprofilestop()
		Slice.stopAt = Slice.from + ms
	else
		Slice.co = nil
	end
	local ok, err = coroutine.resume(co)
	Slice.co, Slice.from, Slice.stopAt = co0, from0, stop0
	if not ok then return false, err end
	if coroutine.status(co) == "dead" then return true end
	return nil
end

-- Grows whenever quest or discovery data is thrown away
function Core.getDataVersion()
	return PerfCache.version
end

function Core.print(msg)
	local text = "|cff4fc3f7Navigator Forever:|r " .. T(tostring(msg))
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage(text)
	end
end

-- Optional companion bridge to the standalone Dungeon Book Forever addon (nil when not installed)
function Core.getDungeonBookAPI()
	local api = _G and _G.DungeonBookForeverAPI
	if type(api) == "table" then return api end
	return nil
end

function Core.getPlayerFactionBit()
	local f = UnitFactionGroup and UnitFactionGroup("player")
	if f == "Alliance" then return 1 end
	if f == "Horde" then return 2 end
	return 3
end

function Core.getPlayerLevel()
	local lvl = UnitLevel and UnitLevel("player")
	if ns.isSecret(lvl) or type(lvl) ~= "number" or lvl <= 0 then return 60 end
	return lvl
end

function Core.getPlayerMapAndPos()
	if not C_Map or not C_Map.GetBestMapForUnit then return nil, nil, nil end
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or not mapID or ns.isSecret(mapID) then return nil, nil, nil end
	local ok2, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	if not ok2 or not pos then return mapID, nil, nil end
	local ok3, nx, ny = pcall(pos.GetXY, pos)
	if not ok3 or not nx or not ny or ns.isSecret(nx) or ns.isSecret(ny) then
		return mapID, nil, nil
	end
	return mapID, nx, ny
end

function Core.getPlayerPosOnMap(mapID)
	if not mapID or not C_Map or not C_Map.GetPlayerMapPosition then return nil, nil end
	local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	if not ok or not pos then return nil, nil end
	local ok2, nx, ny = pcall(pos.GetXY, pos)
	if not ok2 or not nx or not ny or ns.isSecret(nx) or ns.isSecret(ny) then
		return nil, nil
	end
	return nx, ny
end

-- x and y of a map position, or nil. A position the game returns by itself has GetXY; one inside a table it returns
-- does not on WoW Forever: the `position` of C_Map.GetUserWaypoint() is a plain { x = , y = } (seen in the game).
function Core.readXY(pos)
	if type(pos) ~= "table" then return nil, nil end
	local x, y
	if pos.GetXY then
		local ok, a, b = pcall(pos.GetXY, pos)
		if not ok then return nil, nil end
		x, y = a, b
	else
		x, y = pos.x, pos.y
	end
	if ns.isSecret(x) or ns.isSecret(y) or type(x) ~= "number" or type(y) ~= "number" then return nil, nil end
	return x, y
end

-- Reusable scratch Vector2D to avoid allocating a fresh table on every world-pos lookup (called at 20-33 Hz while guiding)
local vec2Fn, vec2Scratch = nil, nil
local function reuseVec2(nx, ny)
	if vec2Fn ~= CreateVector2D or not vec2Scratch then
		vec2Fn = CreateVector2D
		vec2Scratch = CreateVector2D(nx, ny)
	elseif vec2Scratch.SetXY then
		vec2Scratch:SetXY(nx, ny)
	else
		vec2Scratch.x, vec2Scratch.y = nx, ny
	end
	return vec2Scratch
end

-- Where a spot of a map lies in the world: the continent's id and x, y in yards, or nil.
function Core.getWorldPos(mapID, nx, ny)
	if not (mapID and nx and ny and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
	local ok, continent, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, reuseVec2(nx, ny))
	if not ok or ns.isSecret(continent) or type(continent) ~= "number" then return nil end
	local wx, wy = Core.readXY(world)
	if not wx then return nil end
	return continent, wx, wy
end

-- The way from the player to a spot on another map of the same continent: the arrow's angle (as Explore.relativeAngle)
-- and the distance in yards. nil when the game cannot place both, or they are on different continents. The game gives
-- no position of the player on a map they are not on, not even on a neighbouring zone: hence the world positions.
function Core.getCrossMapHeading(pMap, px, py, mapID, nx, ny, facing)
	local c1, x1, y1 = Core.getWorldPos(pMap, px, py)
	if not c1 then return nil end
	local c2, x2, y2 = Core.getWorldPos(mapID, nx, ny)
	if not c2 or c1 ~= c2 then return nil end
	local north, west = x2 - x1, y2 - y1
	return Explore.worldAngle(north, west, facing), math.floor(math.sqrt(north * north + west * west) + 0.5)
end

function Core.getMapWorldSize(mapID)
	if not mapID or not C_Map or not C_Map.GetMapWorldSize then return nil, nil end
	local ok, w, h = pcall(C_Map.GetMapWorldSize, mapID)
	if ok and not ns.isSecret(w) and not ns.isSecret(h) and type(w) == "number" and w > 0 and type(h) == "number" and h > 0 then
		return w, h
	end
	return nil, nil
end

function Core.getMapName(mapID)
	if not mapID then return "" end
	if C_Map and C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, mapID)
		if ok and info and info.name and not ns.isSecret(info.name) then
			return info.name
		end
	end
	return "Map " .. tostring(mapID)
end

function Core.getParentMapID(mapID)
	if not mapID or not C_Map or not C_Map.GetMapInfo then return nil end
	local ok, info = pcall(C_Map.GetMapInfo, mapID)
	if ok and info and info.parentMapID and not ns.isSecret(info.parentMapID) and type(info.parentMapID) == "number" and info.parentMapID > 0 then
		return info.parentMapID
	end
	return nil
end

function Core.getCorpsePosOnMap(mapID)
	if not mapID or not C_DeathInfo or not C_DeathInfo.GetCorpseMapPosition then return nil, nil end
	local ok, pos = pcall(C_DeathInfo.GetCorpseMapPosition, mapID)
	if not ok or not pos then return nil, nil end
	local ok2, nx, ny = pcall(pos.GetXY, pos)
	if not ok2 or not nx or not ny or ns.isSecret(nx) or ns.isSecret(ny) then return nil, nil end
	if nx <= 0 and ny <= 0 then return nil, nil end
	return nx, ny
end

-- Locate player's corpse on current map, saved death map, or any open-world zone (works after /reload too!)
function Core.getCorpseLocation()
	local pMap = select(1, Core.getPlayerMapAndPos())
	if pMap then
		local cx, cy = Core.getCorpsePosOnMap(pMap)
		if cx and cy then return pMap, cx, cy end
	end
	if savedDeathLoc and savedDeathLoc.mapID then
		local cx, cy = Core.getCorpsePosOnMap(savedDeathLoc.mapID)
		if cx and cy then return savedDeathLoc.mapID, cx, cy end
	end
	local z2a = ns.isForever and ns.ZONE_ART_FOREVER or ns.ZONE_ART_CLASSIC
	if z2a and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition then
		for zid in pairs(z2a) do
			local cx, cy = Core.getCorpsePosOnMap(zid)
			if cx and cy then return zid, cx, cy end
		end
	end
	if savedDeathLoc and savedDeathLoc.mapID and savedDeathLoc.nx and savedDeathLoc.ny then
		return savedDeathLoc.mapID, savedDeathLoc.nx, savedDeathLoc.ny
	end
	return nil, nil, nil
end

function Core.isPlayerDeadOrGhost()
	if UnitIsDeadOrGhost then
		local ok, dead = pcall(UnitIsDeadOrGhost, "player")
		if ok and not ns.isSecret(dead) and dead then return true end
	end
	if UnitIsGhost then
		local ok, ghost = pcall(UnitIsGhost, "player")
		if ok and not ns.isSecret(ghost) and ghost then return true end
	end
	return false
end

function Core.updateCorpseWaypoint(silent)
	if not ns.db then return end
	local dead = Core.isPlayerDeadOrGhost()
	if not dead then
		savedDeathLoc = nil
		if ns.activeTarget and ns.activeTarget.isCorpse then
			local prev = savedPreDeathTarget
			savedPreDeathTarget = nil
			if prev and prev.mapID and prev.nx and prev.ny then
				Core.setWaypoint(prev.mapID, prev.nx, prev.ny, prev.label, prev.overlayKey, true)
			else
				Core.clearWaypoint(true)
			end
		else
			savedPreDeathTarget = nil
		end
		return
	end

	if not ns.db.trackCorpse then return end
	local cMap, cx, cy = Core.getCorpseLocation()
	if not cMap or not cx or not cy then return end

	if ns.activeTarget and not ns.activeTarget.isCorpse then
		savedPreDeathTarget = ns.activeTarget
	end
	local alreadySame = ns.activeTarget and ns.activeTarget.isCorpse
		and ns.activeTarget.mapID == cMap
		and math.abs((ns.activeTarget.nx or 0) - cx) < 0.002
		and math.abs((ns.activeTarget.ny or 0) - cy) < 0.002
	if alreadySame then return end

	ns.activeTarget = {
		mapID = cMap,
		nx = cx,
		ny = cy,
		label = L("Cesedin", "Your Corpse"),
		isCorpse = true,
	}
	Core.syncTomTom()
	if not silent then
		Core.print(string.format(
			L("Cesedin işaretlendi: %s (%s)", "Corpse marked: %s (%s)"),
			Core.getMapName(cMap),
			Explore.formatCoords(cx, cy)
		))
	end
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
end

function Core.getZoneInfo(mapID)
	if not mapID or not ns.ZONE_INFO then return nil end
	local info = ns.ZONE_INFO[mapID]
	if not info then return nil end
	if info.foreverOnly and not ns.isForever then return nil end
	return info
end

function Core.getZoneLevels(mapID)
	if not mapID then return nil, nil end
	local info = Core.getZoneInfo(mapID)
	if info then
		local minL, maxL = Explore.resolveZoneLevels(info, Core.getPlayerFactionBit())
		if minL and maxL then return minL, maxL end
	end
	if C_Map and C_Map.GetMapLevels then
		local ok, minL, maxL = pcall(C_Map.GetMapLevels, mapID)
		if ok and type(minL) == "number" and minL > 0 and type(maxL) == "number" and maxL >= minL then
			return minL, maxL
		end
	end
	return nil, nil
end

-- Detect all professions the player has learned (returns { [profKey] = { rank, maxRank, mod } }).
-- Works on both WoW Forever 1.60+ (GetProfessions / C_SkillInfo) and Classic Era 1.15+ (GetSkillLineInfo).
function Core.getPlayerProfessions()
	local known = {}
	local meta = ns.PROF_META
	if not meta then return known end

	local skillIdToKey = {}
	for key, info in pairs(meta) do
		skillIdToKey[info.skillID] = key
	end

	local function record(key, rank, maxRank, mod)
		if not key or known[key] then return end
		if ns.isSecret(rank) or type(rank) ~= "number" or rank <= 0 then return end
		local maxR = (not ns.isSecret(maxRank) and type(maxRank) == "number" and maxRank > 0) and maxRank or 300
		local modR = (not ns.isSecret(mod) and tonumber(mod)) or 0
		known[key] = { rank = rank, maxRank = maxR, mod = modR }
	end

	-- 1. GetProfessions + GetProfessionInfo (WoW Forever 1.60+: returns 6 slots with nil gaps, e.g. slot 3 archaeology!)
	if GetProfessions and GetProfessionInfo then
		local okP, p1, p2, p3, p4, p5, p6 = pcall(GetProfessions)
		if okP then
			local slots = { [1] = p1, [2] = p2, [3] = p3, [4] = p4, [5] = p5, [6] = p6 }
			for slot = 1, 6 do
				local idx = slots[slot]
				if not ns.isSecret(idx) and type(idx) == "number" then
					local okI, _, _, rank, maxRank, _, _, skillLine, mod = pcall(GetProfessionInfo, idx)
					if okI and not ns.isSecret(skillLine) and skillLine then
						record(skillIdToKey[skillLine], rank, maxRank, mod)
					end
				end
			end
		end
	end

	-- 2. C_SkillInfo indexed list (WoW Forever 1.60+: GetNumSkillLines / GetSkillLineInfo)
	if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
		local okN, nLines = pcall(C_SkillInfo.GetNumSkillLines)
		if okN and not ns.isSecret(nLines) and type(nLines) == "number" then
			for i = 1, nLines do
				local okS, s = pcall(C_SkillInfo.GetSkillLineInfo, i)
				if okS and type(s) == "table" then
					local sid = not ns.isSecret(s.skillID) and s.skillID or (not ns.isSecret(s.skillLineID) and s.skillLineID) or nil
					local key = sid and skillIdToKey[sid]
					if key then
						record(key, s.rank or s.skillRank, s.maxRank or s.maxSkillRank, s.modifier or s.skillModifier)
					end
				end
			end
		end
	end

	-- 3. C_SkillInfo direct ID lookup (if exposed by client)
	if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
		for key, info in pairs(meta) do
			if not known[key] then
				local ok, s = pcall(C_SkillInfo.GetSkillLineInfoByID, info.skillID)
				if ok and type(s) == "table" then
					record(key, s.skillRank or s.rank, s.maxSkillRank or s.maxRank, s.skillModifier or s.modifier)
				end
			end
		end
	end

	-- 4. Classic Era GetNumSkillLines / GetSkillLineInfo fallback (localized spell names + English fallback)
	if GetNumSkillLines and GetSkillLineInfo then
		local nameToKey = {}
		for key, info in pairs(meta) do
			nameToKey[info.en:lower()] = key
			if C_Spell and C_Spell.GetSpellName then
				local okN, sn = pcall(C_Spell.GetSpellName, info.spellID)
				if okN and type(sn) == "string" and sn ~= "" then nameToKey[sn:lower()] = key end
			elseif GetSpellInfo then
				local okN, sn = pcall(GetSpellInfo, info.spellID)
				if okN and type(sn) == "string" and sn ~= "" then nameToKey[sn:lower()] = key end
			end
		end
		local okN, nLines = pcall(GetNumSkillLines)
		if okN and not ns.isSecret(nLines) and type(nLines) == "number" then
			for i = 1, nLines do
				local okS, name, isHeader, _, rank, _, mod, maxRank = pcall(GetSkillLineInfo, i)
				if okS and not isHeader and type(name) == "string" and not ns.isSecret(name) then
					record(nameToKey[name:lower()], rank, maxRank, mod)
				end
			end
		end
	end

	return known
end

-- Live effective Fishing skill (base + pole/lure/enchant bonus) on both WoW Forever and Classic Era.
function Core.getPlayerFishingSkill()
	local profs = Core.getPlayerProfessions()
	if profs and profs.fishing then
		return (profs.fishing.rank or 0) + (profs.fishing.mod or 0)
	end
	return nil
end

function Core.getExploredTextures(mapID)
	if not mapID or not C_MapExplorationInfo or not C_MapExplorationInfo.GetExploredMapTextures then
		return nil
	end
	local ok, res = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
	if ok then return res end
	return nil
end

function Core.clearExploreCache(mapID)
	PerfCache.version = PerfCache.version + 1
	PerfCache.worldSummary = nil
	PerfCache.worldSummaryForever = nil
	if mapID then
		PerfCache.explore["F:" .. tostring(mapID)] = nil
		PerfCache.explore["C:" .. tostring(mapID)] = nil
	else
		for k in pairs(PerfCache.explore) do PerfCache.explore[k] = nil end
	end
end

function Core.getZoneAnalysis(mapID, liveArtID)
	if not mapID then return nil end
	local cacheKey = (ns.isForever and "F:" or "C:") .. tostring(mapID)
	local cached = PerfCache.explore[cacheKey]
	if cached ~= nil then
		return cached or nil
	end
	if not liveArtID and C_Map and C_Map.GetMapArtID then
		local ok, aid = pcall(C_Map.GetMapArtID, mapID)
		if ok and aid and not ns.isSecret(aid) then liveArtID = aid end
	end
	local artID = Explore.getZoneArtID(mapID, ns.isForever, liveArtID)
	local artData = Explore.getArtData(artID, ns.isForever)
	if not artData then
		PerfCache.explore[cacheKey] = false
		return nil
	end
	local explored = Core.getExploredTextures(mapID)
	local resolver = C_Map and C_Map.GetAreaInfo or nil
	local res = Explore.analyzeZone(artData, explored, resolver)
	PerfCache.explore[cacheKey] = res or false
	return res
end

-- Aggregate exploration progress across all open-world zones (Azeroth total + zone counts, cached until exploration changes)
function Core.getWorldSummary()
	if PerfCache.worldSummary ~= nil and PerfCache.worldSummaryForever == ns.isForever then
		return PerfCache.worldSummary or nil
	end
	local z2a = ns.isForever and ns.ZONE_ART_FOREVER or ns.ZONE_ART_CLASSIC
	if not z2a then return nil end
	local totalAreas, exploredAreas, totalZones, doneZones = 0, 0, 0, 0
	for zid, artID in pairs(z2a) do
		Core.breathe()
		-- Skip Alterac Valley battleground (1459) from world explorer totals
		if zid ~= 1459 then
			local a = Core.getZoneAnalysis(zid, artID)
			if a and a.total > 0 then
				totalZones = totalZones + 1
				totalAreas = totalAreas + a.total
				exploredAreas = exploredAreas + a.explored
				if a.remaining == 0 then
					doneZones = doneZones + 1
				end
			end
		end
	end
	local pct = totalAreas > 0 and math.floor((exploredAreas / totalAreas) * 100 + 0.5) or 0
	local summary = {
		explored = exploredAreas,
		total = totalAreas,
		percent = pct,
		doneZones = doneZones,
		totalZones = totalZones,
	}
	PerfCache.worldSummary = summary
	PerfCache.worldSummaryForever = ns.isForever
	return summary
end

-- ---------------------------------------------------------------------------------------------
-- Per-zone quest completion tracking (optional runtime interop with Questie when loaded)

local function getQuestieModules()
	if qMods and qMods.Journey and qMods.Journey.zoneMap then
		return qMods
	end
	if not QuestieLoader or not QuestieLoader.ImportModule then return nil end
	local ok, QDB = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
	local ok2, ZDB = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
	local ok3, QJ = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieJourney")
	if not (ok and ok2 and ok3 and QDB and ZDB and QJ and QJ.zoneMap and QDB.DoableStates) then
		return nil
	end
	local _, QC = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieCorrections")
	local _, QE = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieEvent")
	local _, QBL = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieQuestBlacklist")
	local _, QXP = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestXP")
	local _, QRep = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieReputation")
	qMods = {
		DB = QDB,
		ZoneDB = ZDB,
		Journey = QJ,
		Corrections = QC,
		Event = QE,
		Blacklist = QBL,
		XP = QXP,
		Rep = QRep,
	}
	return qMods
end

function Core.formatMoney(copper, useTextures)
	local c = tonumber(copper) or 0
	if c <= 0 then return nil end
	if useTextures and GetCoinTextureString then
		local ok, s = pcall(GetCoinTextureString, c)
		if ok and type(s) == "string" and s ~= "" then return s end
	end
	local g = math.floor(c / 10000)
	local s = math.floor((c % 10000) / 100)
	local k = c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = string.format("|cffffd700%dg|r", g) end
	if s > 0 then parts[#parts + 1] = string.format("|cffc7c7cf%ds|r", s) end
	if k > 0 or #parts == 0 then parts[#parts + 1] = string.format("|cffeda55f%dc|r", k) end
	return table.concat(parts, " ")
end

-- How Questie judges a quest for this player: one of QDB.DoableStates, or nil.
-- Questie 12.19 took the second argument (debugPrint) out of IsDoableVerbose, so the ones after it moved up. It only
-- names the state when it is asked for a text, and true, true asks for one in the old and in the new order.
local function questDoableState(QDB, qid)
	local ok, _, _, state = pcall(QDB.IsDoableVerbose, qid, true, true, false)
	if ok then return state end
	return nil
end

local function queryQuestNameAndLevel(QDB, qid)
	local okN, n = pcall(QDB.QueryQuestSingle, qid, "name")
	local okL, l = pcall(QDB.QueryQuestSingle, qid, "questLevel")
	local name = (okN and type(n) == "string" and n ~= "") and n or ("Quest #" .. tostring(qid))
	local lvl = (okL and type(l) == "number" and l > 0) and l or 0
	return name, lvl
end

local function getQuestNextID(QDB, qid)
	local okN, nxt = pcall(QDB.QueryQuestSingle, qid, "nextQuestInChain")
	if okN and type(nxt) == "number" and nxt > 0 then return nxt end
	local okB, bc = pcall(QDB.QueryQuestSingle, qid, "breadcrumbForQuestId")
	if okB and type(bc) == "number" and bc > 0 then return bc end
	return 0
end

local function getQuestPreIDs(QDB, qid)
	local okS, preS = pcall(QDB.QueryQuestSingle, qid, "preQuestSingle")
	if okS and type(preS) == "table" and #preS > 0 then return preS, "one" end
	local okG, preG = pcall(QDB.QueryQuestSingle, qid, "preQuestGroup")
	if okG and type(preG) == "table" and #preG > 0 then return preG, "all" end
	return nil, nil
end

local function queryQuestRewardsCompact(m, qid)
	local xp, money, repText = 0, 0, nil
	if m.XP then
		if m.XP.GetQuestLogRewardXP then
			local okX, v = pcall(m.XP.GetQuestLogRewardXP, m.XP, qid, true)
			if okX and type(v) == "number" and v > 0 then xp = v end
		end
		if m.XP.GetQuestRewardMoney then
			local okM, v = pcall(m.XP.GetQuestRewardMoney, qid)
			if okM and type(v) == "number" and v > 0 then money = v end
		end
	end
	if m.Rep and m.Rep.GetReputationReward and m.Rep.GetReputationRewardString then
		local okR, repTbl = pcall(m.Rep.GetReputationReward, qid)
		if okR and type(repTbl) == "table" and next(repTbl) ~= nil then
			local okS, s = pcall(m.Rep.GetReputationRewardString, repTbl)
			if okS and type(s) == "string" and s ~= "" then repText = s end
		end
	end
	return xp, money, repText
end

function Core.clearQuestCache(resetSpecialIndex, keepCounts)
	PerfCache.version = PerfCache.version + 1
	for k in pairs(questCache) do
		questCache[k] = nil
	end
	for k in pairs(Special.cache) do
		Special.cache[k] = nil
	end
	for k in pairs(PerfCache.focusMeta) do
		PerfCache.focusMeta[k] = nil
	end
	for k in pairs(PerfCache.questStatus) do
		PerfCache.questStatus[k] = nil
	end
	PerfCache.activeByZone = nil
	PerfCache.activeDungeons = nil
	PerfCache.activeDungeonIds = nil
	PerfCache.logHeaders = nil
	for k in pairs(PerfCache.logRecords) do
		PerfCache.logRecords[k] = nil
	end
	if not keepCounts then
		for k in pairs(PerfCache.questCounts) do
			PerfCache.questCounts[k] = nil
		end
	end
	if resetSpecialIndex then
		if not QuestieLoader then qMods = nil end
		Special.starterIndex = nil
		Special.starterZoneMapRef = nil
		for k in pairs(PerfCache.otherFaction) do PerfCache.otherFaction[k] = nil end
		for k in pairs(PerfCache.entranceDungeons) do PerfCache.entranceDungeons[k] = nil end
	end
end

function Core.hasQuestTracker()
	return getQuestieModules() ~= nil
end

local function isQuestCompletedAPI(qid)
	if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
		local ok, done = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
		if ok and done then return true end
	end
	return false
end

local function isQuestOnLogAPI(qid)
	if C_QuestLog and C_QuestLog.IsOnQuest then
		local ok, on = pcall(C_QuestLog.IsOnQuest, qid)
		if ok and on then return true end
	end
	return false
end

-- Questie files a dungeon's quests under the dungeon, not under the zone its entrance is in.
-- Returns { areaIds = {dungeon area and its alternative areas}, name = name } for each dungeon entered from areaId.
local function getEntranceDungeons(m, areaId)
	local cached = PerfCache.entranceDungeons[areaId]
	if cached ~= nil then return cached end
	local ZDB = m.ZoneDB
	local list = {}
	if type(ZDB.GetDungeons) ~= "function" or type(ZDB.GetDungeonLocation) ~= "function" then
		PerfCache.entranceDungeons[areaId] = list
		return list
	end
	local okD, dungeons = pcall(ZDB.GetDungeons, ZDB)
	if not okD or type(dungeons) ~= "table" then
		PerfCache.entranceDungeons[areaId] = list
		return list
	end
	for dAreaId, entry in pairs(dungeons) do
		local okL, locs = pcall(ZDB.GetDungeonLocation, ZDB, dAreaId)
		if okL and type(locs) == "table" then
			for _, loc in ipairs(locs) do
				if type(loc) == "table" and loc[1] == areaId then
					local name
					if type(ZDB.GetLocalizedDungeonName) == "function" then
						local okN, n = pcall(ZDB.GetLocalizedDungeonName, ZDB, dAreaId)
						if okN and type(n) == "string" and n ~= "" and not ns.isSecret(n) then name = n end
					end
					if not name and type(entry) == "table" and type(entry[1]) == "string" then name = entry[1] end
					local ids = { dAreaId }
					if type(entry) == "table" and type(entry[2]) == "table" then
						for _, alt in ipairs(entry[2]) do
							if type(alt) == "number" then ids[#ids + 1] = alt end
						end
					end
					list[#list + 1] = { areaIds = ids, name = name, sortId = dAreaId }
					break
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.sortId < b.sortId end)
	PerfCache.entranceDungeons[areaId] = list
	return list
end

-- Reputations that belong to one side: its capitals, races and battleground factions
local ALLIANCE_REPS = { [47] = true, [54] = true, [69] = true, [72] = true, [469] = true, [509] = true, [730] = true,
	[890] = true, [891] = true, [930] = true, [1134] = true }
local HORDE_REPS = { [67] = true, [68] = true, [76] = true, [81] = true, [510] = true, [530] = true, [729] = true,
	[889] = true, [892] = true, [911] = true, [1133] = true }

-- True when a quest belongs to the other faction. Questie's own map leaves such quest givers out; this decides it from,
-- in order: whose reputation the quest raises (+75 Stormwind is an Alliance quest), then whether its givers, or else
-- the NPCs that take it back, are friendly only to the other faction. A quest none of these tell apart stays.
local function isOtherFactionQuest(m, qid, myFaction)
	if myFaction ~= "Alliance" and myFaction ~= "Horde" then return false end
	local fk = myFaction .. ":" .. tostring(qid)
	local cached = PerfCache.otherFaction[fk]
	if cached ~= nil then return cached end
	local QDB = m.DB
	local mineReps = (myFaction == "Alliance") and ALLIANCE_REPS or HORDE_REPS
	local otherReps = (myFaction == "Alliance") and HORDE_REPS or ALLIANCE_REPS

	local reps
	if m.Rep and m.Rep.GetReputationReward then
		local ok, r = pcall(m.Rep.GetReputationReward, qid)
		if ok then reps = r end
	end
	if type(reps) ~= "table" and QDB.QueryQuestSingle then
		local ok, r = pcall(QDB.QueryQuestSingle, qid, "reputationReward")
		if ok then reps = r end
	end
	if type(reps) == "table" then
		local gainsMine, gainsOther = false, false
		for _, e in pairs(reps) do
			if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number" and e[2] > 0 then
				if mineReps[e[1]] then gainsMine = true end
				if otherReps[e[1]] then gainsOther = true end
			end
		end
		if gainsMine then PerfCache.otherFaction[fk] = false; return false end
		if gainsOther then PerfCache.otherFaction[fk] = true; return true end
	end

	if not QDB.QueryNPCSingle or not QDB.QueryQuestSingle then
		PerfCache.otherFaction[fk] = false
		return false
	end
	local mine = (myFaction == "Alliance") and "A" or "H"
	local other = (myFaction == "Alliance") and "H" or "A"
	-- "mine" when an NPC is friendly to the player, "other" when every NPC with a known side is friendly only to the other
	local function npcSide(list)
		if type(list) ~= "table" then return nil end
		local sawOther = false
		for _, npcId in pairs(list) do
			if type(npcId) == "number" then
				local ok, f = pcall(QDB.QueryNPCSingle, npcId, "friendlyToFaction")
				if ok then
					if f == "AH" or f == mine then return "mine" end
					if f == other then sawOther = true end
				end
			end
		end
		return sawOther and "other" or nil
	end
	local okS, startedBy = pcall(QDB.QueryQuestSingle, qid, "startedBy")
	local side = (okS and type(startedBy) == "table") and npcSide(startedBy[1]) or nil
	if side then
		local res = (side == "other")
		PerfCache.otherFaction[fk] = res
		return res
	end
	local okF, finishedBy = pcall(QDB.QueryQuestSingle, qid, "finishedBy")
	side = (okF and type(finishedBy) == "table") and npcSide(finishedBy[1]) or nil
	local res = (side == "other")
	PerfCache.otherFaction[fk] = res
	return res
end

-- Instant O(1) cache lookup for zone quest counts (used by progressive continent list)
function Core.peekZoneQuestCounts(mapID)
	if not mapID then return nil, true end
	local full = questCache[mapID]
	if full ~= nil then return full or nil, true end
	local cnt = PerfCache.questCounts[mapID]
	if cnt ~= nil then return cnt or nil, true end
	return nil, false
end

-- Lightweight zone quest counts ONLY (completed/total/remaining/percent) — skips all name, chain, XP, money,
-- reputation, and elite/raid DB unpacks so continent maps & zone-bar hovers run ~10-15x faster with zero freeze!
-- A quest on the log that stands under a dungeon's own header on the continent maps. Questie may file it under the zone.
local function hasDungeonHeader(qid)
	if not PerfCache.activeDungeonIds then Core.getActiveQuestsByZone() end
	return (PerfCache.activeDungeonIds and PerfCache.activeDungeonIds[qid]) == true
end

function Core.getZoneQuestCounts(mapID)
	if not mapID then return nil end
	local cached, hit = Core.peekZoneQuestCounts(mapID)
	if hit then return cached end

	local m = getQuestieModules()
	if not m then return nil end

	local okA, areaId = pcall(m.ZoneDB.GetAreaIdByUiMapId, m.ZoneDB, mapID)
	if not okA or not areaId then
		PerfCache.questCounts[mapID] = false
		return nil
	end

	local groups = {}
	local zoneQuests = m.Journey.zoneMap[areaId]
	local hasZoneGroup = type(zoneQuests) == "table"
	if hasZoneGroup then groups[1] = zoneQuests end
	for _, dg in ipairs(getEntranceDungeons(m, areaId)) do
		for _, dAreaId in ipairs(dg.areaIds) do
			local dq = m.Journey.zoneMap[dAreaId]
			if type(dq) == "table" then groups[#groups + 1] = dq end
		end
	end
	if #groups == 0 then
		PerfCache.questCounts[mapID] = false
		return nil
	end

	local QDB = m.DB
	local DS = QDB.DoableStates
	local hidden = m.Corrections and m.Corrections.hiddenQuests
	local hideOnMap = m.Blacklist and m.Blacklist.HIDE_ON_MAP
	local pointers = QDB.QuestPointers
	local myFaction = UnitFactionGroup and UnitFactionGroup("player")
	if ns.isSecret(myFaction) then myFaction = nil end

	local completed, available, active, locked, logActive, logComplete, zoneLogActive, zoneLogComplete = 0, 0, 0, 0, 0, 0, 0, 0
	local seen = {}
	for gi = 1, #groups do
		local isOutdoorGroup = hasZoneGroup and gi == 1
		for qid in pairs(groups[gi]) do
			Core.breathe()
			local qidNum = tonumber(qid)
			if qidNum and not seen[qidNum] and (not pointers or pointers[qidNum]) then
				seen[qidNum] = true
				local isHidden = hidden and hidden[qidNum] and hidden[qidNum] ~= hideOnMap
				local isEvent = m.Event and m.Event.IsEventQuest and m.Event.IsEventQuest(qidNum)
				local isRep = (QDB.IsRepeatable and QDB.IsRepeatable(qidNum))
					or (QDB.IsDailyQuest and QDB.IsDailyQuest(qidNum))
					or (QDB.IsWeeklyQuest and QDB.IsWeeklyQuest(qidNum))
				local onLog = isQuestOnLogAPI(qidNum)
				local flaggedDone = (not onLog) and isQuestCompletedAPI(qidNum) or false
				local isOtherFaction = (not onLog) and (not flaggedDone) and isOtherFactionQuest(m, qidNum, myFaction)
				if not isHidden and not isRep and not isEvent and not isOtherFaction then
					if flaggedDone then
						completed = completed + 1
					elseif onLog then
						active = active + 1
						logActive = logActive + 1
						local doneNow = Core.isQuestComplete(qidNum)
						if doneNow then
							logComplete = logComplete + 1
						end
						if isOutdoorGroup and not hasDungeonHeader(qidNum) then
							zoneLogActive = zoneLogActive + 1
							if doneNow then zoneLogComplete = zoneLogComplete + 1 end
						end
					else
						local state = questDoableState(QDB, qidNum)
						if state then
							if state == DS.COMPLETED
								or state == DS.NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED
								or state == DS.EXCLUSIVE_COMPLETED then
								completed = completed + 1
							elseif state == DS.AVAILABLE then
								available = available + 1
							elseif state == DS.QUEST_LOG
								or state == DS.EXCLUSIVE_IN_QUEST_LOG
								or state == DS.PARENT_ACTIVE then
								active = active + 1
							elseif state == DS.NO_PREQUESTSINGLE
								or state == DS.NO_PREQUESTGROUP
								or state == DS.PARENT_INACTIVE then
								locked = locked + 1
							end
						end
					end
				end
			end
		end
	end

	local total = completed + available + active + locked
	if total == 0 then
		PerfCache.questCounts[mapID] = false
		return nil
	end
	local res = {
		completed = completed,
		available = available,
		active = active,
		logActive = logActive,
		logComplete = logComplete,
		zoneLogActive = zoneLogActive,
		zoneLogComplete = zoneLogComplete,
		locked = locked,
		remaining = available + active + locked,
		total = total,
		percent = math.floor((completed / total) * 100 + 0.5),
	}
	PerfCache.questCounts[mapID] = res
	return res
end

-- A quest before another one that this player can never take: the other faction's, another race's or class's version.
-- Where either of two versions will do, only their own is worth naming.
function Special.isForOthers(m, qid)
	if isQuestOnLogAPI(qid) or isQuestCompletedAPI(qid) then return false end
	local DS = m.DB.DoableStates
	local state = questDoableState(m.DB, qid)
	if state and (state == DS.WRONG_RACE or state == DS.WRONG_CLASS) then return true end
	local myFaction = UnitFactionGroup and UnitFactionGroup("player")
	if ns.isSecret(myFaction) then return false end
	return isOtherFactionQuest(m, qid, myFaction)
end

local function buildMissingQuestRecord(m, qidNum, status, prio, dungeonName, logTitle, logLevel, forceRaid)
	local QDB = m and m.DB or nil
	local hidden = m and m.Corrections and m.Corrections.hiddenQuests or nil
	local qName, qLvl
	if QDB and QDB.QueryQuestSingle then
		qName, qLvl = queryQuestNameAndLevel(QDB, qidNum)
	else
		qName = logTitle or ("Quest #" .. tostring(qidNum))
		qLvl = logLevel or 0
	end
	if (not qName or qName == ("Quest #" .. tostring(qidNum))) and logTitle then qName = logTitle end
	if (not qLvl or qLvl == 0) and logLevel then qLvl = logLevel end

	local preList = QDB and getQuestPreIDs(QDB, qidNum) or nil
	local nextId = QDB and getQuestNextID(QDB, qidNum) or 0
	local hasPre = preList ~= nil and #preList > 0
	local hasNext = nextId > 0 and (not hidden or not hidden[nextId])
	local isChain = hasPre or hasNext
	local isChainStart = hasNext and not hasPre
	local preHintName, preHintLvl = nil, 0
	if hasPre and QDB then
		-- Prefer the first uncompleted prerequisite as the visible hint
		local pickId = preList[1]
		for pi = 1, #preList do
			local pid = preList[pi]
			if type(pid) == "number" and pid > 0 and not isQuestCompletedAPI(pid)
				and not (#preList > 1 and Special.isForOthers(m, pid)) then
				pickId = pid
				break
			end
		end
		if type(pickId) == "number" and pickId > 0 then
			preHintName, preHintLvl = queryQuestNameAndLevel(QDB, pickId)
		end
	end
	local xp, money, repText = 0, 0, nil
	if m then xp, money, repText = queryQuestRewardsCompact(m, qidNum) end
	-- Questie's quest tags: an elite (group) quest shows [46+], a raid quest R
	local isElite, isRaid = false, forceRaid == true
	if QDB and QDB.IsGroupQuest then
		local okE, e = pcall(QDB.IsGroupQuest, qidNum)
		isElite = okE and e == true
	end
	if not isRaid and QDB and QDB.IsRaidQuest then
		local okR, r = pcall(QDB.IsRaidQuest, qidNum)
		isRaid = okR and r == true
	end
	return {
		id = qidNum,
		name = qName,
		level = qLvl,
		status = status,
		prio = prio,
		isChain = isChain,
		isChainStart = isChainStart,
		hasPre = hasPre,
		hasNext = hasNext,
		preHintName = preHintName,
		preHintLvl = preHintLvl,
		xp = xp,
		money = money,
		repText = repText,
		dungeon = dungeonName,
		elite = isElite,
		raid = isRaid,
	}
end

local function collectGroupsQuestSummary(m, groups, forceRaid)
	local QDB = m.DB
	local DS = QDB.DoableStates
	local hidden = m.Corrections and m.Corrections.hiddenQuests
	local hideOnMap = m.Blacklist and m.Blacklist.HIDE_ON_MAP
	local pointers = QDB.QuestPointers

	local completed, available, active, locked = 0, 0, 0, 0
	local missing = {}
	local seen = {}
	local added = {}
	local myFaction = UnitFactionGroup and UnitFactionGroup("player")
	if ns.isSecret(myFaction) then myFaction = nil end

	for _, group in ipairs(groups) do
	for qid in pairs(group.quests) do
		Core.breathe()
		local qidNum = tonumber(qid)
		if qidNum and not seen[qidNum] and (not pointers or pointers[qidNum]) then
			seen[qidNum] = true
			local isHidden = hidden and hidden[qidNum] and hidden[qidNum] ~= hideOnMap
			local isEvent = m.Event and m.Event.IsEventQuest and m.Event.IsEventQuest(qidNum)
			local isRep = (QDB.IsRepeatable and QDB.IsRepeatable(qidNum))
				or (QDB.IsDailyQuest and QDB.IsDailyQuest(qidNum))
				or (QDB.IsWeeklyQuest and QDB.IsWeeklyQuest(qidNum))

			-- The other faction's quests are left out, unless the player somehow has or finished one
			local onLog = isQuestOnLogAPI(qidNum)
			local flaggedDone = (not onLog) and isQuestCompletedAPI(qidNum) or false
			local isOtherFaction = (not onLog) and (not flaggedDone) and isOtherFactionQuest(m, qidNum, myFaction)

			if not isHidden and not isRep and not isEvent and not isOtherFaction then
				if flaggedDone then
					completed = completed + 1
					added[qidNum] = true
				elseif onLog then
					active = active + 1
					added[qidNum] = true
					missing[#missing + 1] = buildMissingQuestRecord(m, qidNum, "active", 2, group.dungeon, nil, nil, forceRaid)
				else
					local state = questDoableState(QDB, qidNum)
					if state then
						if state == DS.COMPLETED
							or state == DS.NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED
							or state == DS.EXCLUSIVE_COMPLETED then
							completed = completed + 1
							added[qidNum] = true
						elseif state == DS.AVAILABLE
							or state == DS.QUEST_LOG
							or state == DS.EXCLUSIVE_IN_QUEST_LOG
							or state == DS.PARENT_ACTIVE
							or state == DS.NO_PREQUESTSINGLE
							or state == DS.NO_PREQUESTGROUP
							or state == DS.PARENT_INACTIVE then
							local status, prio
							if state == DS.QUEST_LOG or state == DS.EXCLUSIVE_IN_QUEST_LOG then
								active = active + 1
								status, prio = "active", 2
							elseif state == DS.AVAILABLE or state == DS.PARENT_ACTIVE then
								available = available + 1
								status, prio = "available", 1
							else
								locked = locked + 1
								status, prio = "locked", 3
							end
							added[qidNum] = true
							missing[#missing + 1] = buildMissingQuestRecord(m, qidNum, status, prio, group.dungeon, nil, nil, forceRaid)
						end
					end
				end
			end
		end
	end
	end

	return completed, available, active, locked, missing, added
end

function Core.getZoneQuestSummary(mapID)
	if not mapID then return nil end
	local cached = questCache[mapID]
	if cached ~= nil then
		return cached or nil
	end

	local m = getQuestieModules()
	if not m then return nil end

	local okA, areaId = pcall(m.ZoneDB.GetAreaIdByUiMapId, m.ZoneDB, mapID)
	if not okA or not areaId then
		questCache[mapID] = false
		return nil
	end

	-- The zone's own quests, then the quests of each dungeon whose entrance is in this zone
	local groups = {}
	local zoneQuests = m.Journey.zoneMap[areaId]
	if type(zoneQuests) == "table" then groups[1] = { quests = zoneQuests } end
	for _, dg in ipairs(getEntranceDungeons(m, areaId)) do
		for _, dAreaId in ipairs(dg.areaIds) do
			local dq = m.Journey.zoneMap[dAreaId]
			if type(dq) == "table" then groups[#groups + 1] = { quests = dq, dungeon = dg.name } end
		end
	end
	local completed, available, active, locked, missing, added
	if #groups > 0 then
		completed, available, active, locked, missing, added = collectGroupsQuestSummary(m, groups, false)
	else
		completed, available, active, locked, missing, added = 0, 0, 0, 0, {}, {}
	end

	-- Also surface active quests from other zones whose live objective or turn-in sits on this map
	-- (e.g. Feralas's "Testing the Vessel" or STV's "Whiskey Slim's Lost Grog" while viewing The Hinterlands).
	-- These appear in Active/All with their Quest Log zone noted, without inflating this zone's own total/completed counts.
	local activeByZone = Core.getActiveQuestsByZone and Core.getActiveQuestsByZone() or nil
	local az = activeByZone and activeByZone[mapID] or nil
	if az and az.quests then
		for i = 1, #az.quests do
			Core.breathe()
			local aq = az.quests[i]
			if aq and aq.id and not added[aq.id] then
				added[aq.id] = true
				local rec = buildMissingQuestRecord(m, aq.id, "active", 2, aq.crossZone and nil or aq.dungeon, aq.name, aq.level, false)
				if aq.fromZone and aq.fromZone ~= "" then
					rec.fromZone = aq.fromZone
				end
				if aq.crossZone then rec.crossZone = true end
				missing[#missing + 1] = rec
			end
		end
	end

	-- Blizzard native live map pins (C_QuestLog.GetQuestsOnMap on WoW Forever 1.60+): catches even custom quests
	-- whose objective blobs are drawn on this map by the client without QuestieDB spawn metadata.
	if C_QuestLog and C_QuestLog.GetQuestsOnMap then
		local okQ, qlist = pcall(C_QuestLog.GetQuestsOnMap, mapID)
		if okQ and type(qlist) == "table" and #qlist > 0 then
			local QDB = m.DB
			local curZoneName = Core.getMapName(mapID)
			local curZoneLow = type(curZoneName) == "string" and curZoneName:lower() or ""
			local logMeta = nil
			local function getLogEntryMeta(qid)
				if logMeta == nil then
					logMeta = {}
					if C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
						local okN, n = pcall(C_QuestLog.GetNumQuestLogEntries)
						if okN and type(n) == "number" and not ns.isSecret(n) then
							local curHdr = nil
							for li = 1, n do
								local okI, info = pcall(C_QuestLog.GetInfo, li)
								if okI and type(info) == "table" then
									if info.isHeader then
										curHdr = (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil
									elseif type(info.questID) == "number" and info.questID > 0 then
										logMeta[info.questID] = {
											title = (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil,
											level = (type(info.level) == "number" and not ns.isSecret(info.level)) and info.level or nil,
											header = curHdr,
										}
									end
								end
							end
						end
					end
				end
				return logMeta[qid]
			end
			for i = 1, #qlist do
				Core.breathe()
				local entry = qlist[i]
				local qid = type(entry) == "table" and tonumber(entry.questID) or nil
				if qid and qid > 0 and not added[qid] and isQuestOnLogAPI(qid)
					and not Special.isNeighbourSpot(m, qid, Core.isQuestComplete(qid), mapID, entry) then
					local zs = nil
					if QDB and QDB.QueryQuestSingle then
						local okZ, v = pcall(QDB.QueryQuestSingle, qid, "zoneOrSort")
						if okZ and type(v) == "number" then zs = v end
					end
					local lm = getLogEntryMeta(qid)
					local isSpec = (zs and Special.CATS[zs])
						or ((not zs or zs <= 0) and lm and Special.matchHeaderName(lm.header))
					if not isSpec then
						added[qid] = true
						local rec = buildMissingQuestRecord(m, qid, "active", 2, nil, lm and lm.title, lm and lm.level, false)
						local fromZone = lm and lm.header or nil
						if not fromZone and zs and zs > 0 and m.ZoneDB and m.ZoneDB.GetUiMapIdByAreaId then
							local okM, hm = pcall(m.ZoneDB.GetUiMapIdByAreaId, m.ZoneDB, zs)
							if okM and type(hm) == "number" and hm > 0 and hm ~= mapID then
								fromZone = Core.getMapName(hm)
							end
						end
						if type(fromZone) == "string" and fromZone ~= "" and fromZone:lower() ~= curZoneLow then
							rec.fromZone = fromZone
						end
						rec.crossZone = true
						missing[#missing + 1] = rec
					end
				end
			end
		end
	end

	local total = completed + available + active + locked
	if total == 0 and #missing == 0 then
		questCache[mapID] = false
		return nil
	end

	table.sort(missing, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end)

	local logActive, logComplete, zoneLogActive, zoneLogComplete = 0, 0, 0, 0
	for i = 1, #missing do
		local q = missing[i]
		if q.status == "active" and isQuestOnLogAPI(q.id) then
			logActive = logActive + 1
			local doneNow = Core.isQuestComplete(q.id)
			if doneNow then
				logComplete = logComplete + 1
			end
			if q.crossZone or not (q.dungeon or hasDungeonHeader(q.id)) then
				zoneLogActive = zoneLogActive + 1
				if doneNow then zoneLogComplete = zoneLogComplete + 1 end
			end
		end
	end

	local summary = {
		mapID = mapID,
		areaId = areaId,
		completed = completed,
		available = available,
		active = active,
		logActive = logActive,
		logComplete = logComplete,
		zoneLogActive = zoneLogActive,
		zoneLogComplete = zoneLogComplete,
		locked = locked,
		remaining = available + active + locked,
		total = total,
		percent = total > 0 and math.floor((completed / total) * 100 + 0.5) or 0,
		missing = missing,
	}
	questCache[mapID] = summary
	return summary
end

-- ---------------------------------------------------------------------------------------------
-- Special non-zone quest categories (Crafting, Camping, Professions, Class) shown on every map

Special.CATS = {
	[16941] = { key = "crafting",       en = "Crafting",       tr = "Zanaat",         icon = "Interface\\Icons\\Trade_BlackSmithing",          order = 1 },
	[-666]  = { key = "camping",        en = "Camping",        tr = "Kampçılık",      icon = "Interface\\Icons\\Spell_Fire_Fire",              order = 2 },
	[-101]  = { key = "fishing",        en = "Fishing",        tr = "Balıkçılık",     icon = "Interface\\Icons\\Trade_Fishing",                order = 10 },
	[-304]  = { key = "cooking",        en = "Cooking",        tr = "Aşçılık",        icon = "Interface\\Icons\\INV_Misc_Food_15",             order = 11 },
	[-324]  = { key = "firstaid",       en = "First Aid",      tr = "İlk Yardım",     icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",   order = 12 },
	[-121]  = { key = "blacksmithing",  en = "Blacksmithing",  tr = "Demircilik",     icon = "Interface\\Icons\\Trade_BlackSmithing",          order = 20 },
	[-181]  = { key = "alchemy",        en = "Alchemy",        tr = "Simya",          icon = "Interface\\Icons\\Trade_Alchemy",                order = 21 },
	[-182]  = { key = "leatherworking", en = "Leatherworking", tr = "Dericilik",      icon = "Interface\\Icons\\Trade_LeatherWorking",         order = 22 },
	[-201]  = { key = "engineering",    en = "Engineering",    tr = "Mühendislik",    icon = "Interface\\Icons\\Trade_Engineering",            order = 23 },
	[-264]  = { key = "tailoring",      en = "Tailoring",      tr = "Terzilik",       icon = "Interface\\Icons\\Trade_Tailoring",              order = 24 },
	[-24]   = { key = "herbalism",      en = "Herbalism",      tr = "Bitkicilik",     icon = "Interface\\Icons\\Trade_Herbalism",              order = 25 },
	[-371]  = { key = "inscription",    en = "Inscription",    tr = "Yazıtçılık",     icon = "Interface\\Icons\\INV_Inscription_Tradeskill01", order = 26 },
	[-373]  = { key = "jewelcrafting",  en = "Jewelcrafting",  tr = "Mücevhercilik",  icon = "Interface\\Icons\\INV_Misc_Gem_01",              order = 27 },
	[-377]  = { key = "archaeology",    en = "Archaeology",    tr = "Arkeoloji",      icon = "Interface\\Icons\\Trade_Archaeology",            order = 28 },
	[-500]  = { key = "skinning",       en = "Skinning",       tr = "Deri Yüzme",     icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",        order = 29 },
	[-501]  = { key = "mining",         en = "Mining",         tr = "Madencilik",     icon = "Interface\\Icons\\Trade_Mining",                 order = 30 },
	[-502]  = { key = "enchanting",     en = "Enchanting",     tr = "Büyücülük",      icon = "Interface\\Icons\\Trade_Engraving",              order = 31 },
	[-61]   = { key = "warlock",        en = "Warlock",        tr = "Warlock",        classToken = "WARLOCK",     order = 50 },
	[-81]   = { key = "warrior",        en = "Warrior",        tr = "Warrior",        classToken = "WARRIOR",     order = 50 },
	[-82]   = { key = "shaman",         en = "Shaman",         tr = "Shaman",         classToken = "SHAMAN",      order = 50 },
	[-141]  = { key = "paladin",        en = "Paladin",        tr = "Paladin",        classToken = "PALADIN",     order = 50 },
	[-161]  = { key = "mage",           en = "Mage",           tr = "Mage",           classToken = "MAGE",        order = 50 },
	[-162]  = { key = "rogue",          en = "Rogue",          tr = "Rogue",          classToken = "ROGUE",       order = 50 },
	[-261]  = { key = "hunter",         en = "Hunter",         tr = "Hunter",         classToken = "HUNTER",      order = 50 },
	[-262]  = { key = "priest",         en = "Priest",         tr = "Priest",         classToken = "PRIEST",      order = 50 },
	[-263]  = { key = "druid",          en = "Druid",          tr = "Druid",          classToken = "DRUID",       order = 50 },
	[-372]  = { key = "deathknight",    en = "Death Knight",   tr = "Death Knight",   classToken = "DEATHKNIGHT", order = 50 },
	[-395]  = { key = "monk",           en = "Monk",           tr = "Monk",           classToken = "MONK",        order = 50 },
}

function Special.getCatLabel(cat)
	if not cat then return "" end
	if cat.classToken and LOCALIZED_CLASS_NAMES_MALE then
		local loc = LOCALIZED_CLASS_NAMES_MALE[cat.classToken]
		if type(loc) == "string" and loc ~= "" and not ns.isSecret(loc) then
			return loc
		end
	end
	return L(cat.tr or cat.en, cat.en)
end

function Special.matchHeaderName(header)
	if type(header) ~= "string" or header == "" or ns.isSecret(header) then return nil end
	local hLow = header:lower()
	for _, cat in pairs(Special.CATS) do
		if cat.en:lower() == hLow or (cat.tr and cat.tr:lower() == hLow) then
			return cat
		end
		if cat.classToken and LOCALIZED_CLASS_NAMES_MALE then
			local loc = LOCALIZED_CLASS_NAMES_MALE[cat.classToken]
			if type(loc) == "string" and loc:lower() == hLow then return cat end
		end
	end
	if hLow == "archeology" then return Special.CATS[-377] end
	return nil
end

function Special.resolveParentArea(ZDB, aid)
	if type(aid) ~= "number" then return nil end
	if ZDB and ZDB.GetParentZoneId then
		local ok, pid = pcall(ZDB.GetParentZoneId, ZDB, aid)
		if ok and type(pid) == "number" and pid > 0 then return pid end
	end
	return aid
end

function Special.collectEntityAreas(m, idList, queryFn, outAreas, maxIds)
	if type(idList) ~= "table" or not queryFn then return end
	local ZDB = m.ZoneDB
	local limit = maxIds and math.min(#idList, maxIds) or #idList
	for i = 1, limit do
		local eid = idList[i]
		if type(eid) == "number" then
			local okSp, spawns = pcall(queryFn, eid, "spawns")
			if okSp and type(spawns) == "table" then
				for spawnArea in pairs(spawns) do
					local resolved = Special.resolveParentArea(ZDB, spawnArea)
					if resolved then outAreas[resolved] = true end
				end
			end
		end
	end
end

-- Build a lazily-cached static index of NPC/Object-started special quests per areaId.
-- Item-only started quests (e.g. Craftsman's Writs in 16941) are NOT indexed as "Available"
-- until accepted into the Quest Log, preventing unowned writ spam across zones.
function Special.ensureStarterIndex(m)
	local zm = m and m.Journey and m.Journey.zoneMap
	if not zm then return {} end
	if Special.starterIndex and Special.starterZoneMapRef == zm then
		return Special.starterIndex
	end
	local QDB = m.DB
	local byArea = {}
	for sortId, cat in pairs(Special.CATS) do
		local bucket = zm[sortId]
		if type(bucket) == "table" then
			for qid in pairs(bucket) do
				Core.breathe()
				local qidNum = tonumber(qid)
				if qidNum then
					local okS, startedBy = pcall(QDB.QueryQuestSingle, qidNum, "startedBy")
					if okS and type(startedBy) == "table" then
						local hasNpc = type(startedBy[1]) == "table" and #startedBy[1] > 0
						local hasObj = type(startedBy[2]) == "table" and #startedBy[2] > 0
						if hasNpc or hasObj then
							local areas = {}
							if hasNpc and QDB.QueryNPCSingle then
								Special.collectEntityAreas(m, startedBy[1], QDB.QueryNPCSingle, areas)
							end
							if hasObj and QDB.QueryObjectSingle then
								Special.collectEntityAreas(m, startedBy[2], QDB.QueryObjectSingle, areas)
							end
							for aid in pairs(areas) do
								local list = byArea[aid]
								if not list then
									list = {}
									byArea[aid] = list
								end
								list[#list + 1] = { qid = qidNum, cat = cat }
							end
						end
					end
				end
			end
		end
	end
	Special.starterIndex = byArea
	Special.starterZoneMapRef = zm
	return byArea
end

-- Collect localized item drop areas for an item objective: accepts Quest items (class == 12)
-- or drops localized to at most 4 zones so generic crafting reagents never spam unrelated maps.
function Special.collectLocalizedItemAreas(m, itemId, outAreas)
	local QDB = m and m.DB
	if not QDB or not QDB.QueryItemSingle or type(itemId) ~= "number" then return end
	local okC, cls = pcall(QDB.QueryItemSingle, itemId, "class")
	local isQuestItem = okC and cls == 12
	local cand = {}
	local okN, npcDrops = pcall(QDB.QueryItemSingle, itemId, "npcDrops")
	if okN and type(npcDrops) == "table" and #npcDrops > 0 and QDB.QueryNPCSingle then
		if isQuestItem or #npcDrops <= 20 then
			Special.collectEntityAreas(m, npcDrops, QDB.QueryNPCSingle, cand, isQuestItem and 80 or 20)
		else
			return -- drops from too many NPCs worldwide (generic trade good)
		end
	end
	local okO, objDrops = pcall(QDB.QueryItemSingle, itemId, "objectDrops")
	if okO and type(objDrops) == "table" and #objDrops > 0 and QDB.QueryObjectSingle then
		if isQuestItem or #objDrops <= 20 then
			Special.collectEntityAreas(m, objDrops, QDB.QueryObjectSingle, cand, isQuestItem and 80 or 20)
		else
			return
		end
	end
	local distinct = 0
	for _ in pairs(cand) do distinct = distinct + 1 end
	if distinct > 0 and (isQuestItem or distinct <= 4) then
		for aid in pairs(cand) do outAreas[aid] = true end
	end
end

-- Resolve all uiMapIDs where an active quest currently has work (objectives or turn-in).
function Special.collectActiveWorkMaps(m, qid, isComplete, blizzMapQuestSet, curMapID)
	local mapSet, mapList = {}, {}
	local function addMap(uMap)
		if type(uMap) == "number" and uMap > 0 and not mapSet[uMap] then
			mapSet[uMap] = true
			mapList[#mapList + 1] = uMap
		end
	end
	local function addArea(aid)
		if not m or not m.ZoneDB or type(aid) ~= "number" then return end
		local resolved = Special.resolveParentArea(m.ZoneDB, aid)
		if not resolved then return end
		local okM, uMap = pcall(m.ZoneDB.GetUiMapIdByAreaId, m.ZoneDB, resolved)
		if okM and type(uMap) == "number" and uMap > 0 then
			addMap(uMap)
		end
	end
	local function addAreaSet(areas)
		local sorted = {}
		for aid in pairs(areas) do sorted[#sorted + 1] = aid end
		table.sort(sorted)
		for i = 1, #sorted do addArea(sorted[i]) end
	end

	-- 1. Blizzard live map pin on the viewed map (WoW Forever 1.60+)
	if blizzMapQuestSet and blizzMapQuestSet[qid] and curMapID
		and not Special.isNeighbourSpot(m, qid, isComplete, curMapID, blizzMapQuestSet[qid]) then
		addMap(curMapID)
	end

	-- 2. Live QuestieMap pins (most accurate for multi-zone quests with partial progress)
	local hasLiveObjPins = false
	if QuestieLoader and QuestieLoader.ImportModule then
		local okM, QMap = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap")
		if okM and type(QMap) == "table" and type(QMap.questIdFrames) == "table" then
			local frameMap = QMap.questIdFrames[qid]
			if type(frameMap) == "table" then
				for _, ref in pairs(frameMap) do
					local f = (type(ref) == "string") and _G[ref] or ref
					local tf = type(f)
					if (tf == "table" or tf == "userdata") and not f.miniMapIcon and not f.hidden and type(f.data) == "table" then
						local fMap = tonumber(f.UiMapID)
						local typ = f.data.Type
						local want = isComplete and (typ == "complete") or (typ ~= "available")
						if want and fMap and fMap > 0 then
							addMap(fMap)
							if not isComplete and typ ~= "complete" and typ ~= "incomplete" then
								hasLiveObjPins = true
							end
						end
					end
				end
			end
		end
	end

	-- 3. Blizzard native next waypoint
	if C_QuestLog and C_QuestLog.GetNextWaypoint then
		local okW, wMap, wx, wy = pcall(C_QuestLog.GetNextWaypoint, qid)
		if okW and not ns.isSecret(wMap) and not ns.isSecret(wx) and not ns.isSecret(wy)
			and type(wMap) == "number" and wMap > 0
			and type(wx) == "number" and type(wy) == "number" and wx > 0 and wy > 0 then
			addMap(wMap)
		end
	end

	-- 4. Static Questie DB (turn-in NPC when complete; objectives + turn-in when incomplete)
	if m and m.DB and m.DB.QueryQuestSingle then
		local QDB = m.DB
		if not isComplete and not hasLiveObjPins then
			local objAreas = {}
			local okO, objs = pcall(QDB.QueryQuestSingle, qid, "objectives")
			if okO and type(objs) == "table" then
				if type(objs[1]) == "table" and QDB.QueryNPCSingle then
					local ids = {}
					for _, e in pairs(objs[1]) do
						if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end
					end
					Special.collectEntityAreas(m, ids, QDB.QueryNPCSingle, objAreas)
				end
				if type(objs[2]) == "table" and QDB.QueryObjectSingle then
					local ids = {}
					for _, e in pairs(objs[2]) do
						if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end
					end
					Special.collectEntityAreas(m, ids, QDB.QueryObjectSingle, objAreas)
				end
				if type(objs[3]) == "table" then
					for _, e in pairs(objs[3]) do
						if type(e) == "table" and type(e[1]) == "number" then
							Special.collectLocalizedItemAreas(m, e[1], objAreas)
						end
					end
				end
				if type(objs[5]) == "table" and QDB.QueryNPCSingle then
					for _, e in pairs(objs[5]) do
						if type(e) == "table" and type(e[1]) == "table" then
							Special.collectEntityAreas(m, e[1], QDB.QueryNPCSingle, objAreas)
						end
					end
				end
			end
			local okT, trig = pcall(QDB.QueryQuestSingle, qid, "triggerEnd")
			if okT and type(trig) == "table" and type(trig[2]) == "table" then
				for zAid in pairs(trig[2]) do
					local resolved = Special.resolveParentArea(m.ZoneDB, zAid)
					if resolved then objAreas[resolved] = true end
				end
			end
			addAreaSet(objAreas)
		end

		-- Turn-in NPC/Object (primary target for completed quests and Craftsman's Writ deliveries)
		local finAreas = {}
		local okF, finBy = pcall(QDB.QueryQuestSingle, qid, "finishedBy")
		if okF and type(finBy) == "table" then
			if type(finBy[1]) == "table" and QDB.QueryNPCSingle then
				Special.collectEntityAreas(m, finBy[1], QDB.QueryNPCSingle, finAreas)
			end
			if type(finBy[2]) == "table" and QDB.QueryObjectSingle then
				Special.collectEntityAreas(m, finBy[2], QDB.QueryObjectSingle, finAreas)
			end
		end
		addAreaSet(finAreas)

		if #mapList == 0 then
			local startAreas = {}
			local okS, startBy = pcall(QDB.QueryQuestSingle, qid, "startedBy")
			if okS and type(startBy) == "table" then
				if type(startBy[1]) == "table" and QDB.QueryNPCSingle then
					Special.collectEntityAreas(m, startBy[1], QDB.QueryNPCSingle, startAreas)
				end
				if type(startBy[2]) == "table" and QDB.QueryObjectSingle then
					Special.collectEntityAreas(m, startBy[2], QDB.QueryObjectSingle, startAreas)
				end
			end
			addAreaSet(startAreas)
		end
	end

	return { mapSet = mapSet, mapList = mapList, primaryMapID = mapList[1] }
end

-- Resolve current live work uiMapIDs for a regular active quest (objectives when incomplete, turn-in when complete)
-- without dragging unrelated future turn-in zones onto incomplete quests or old objective zones onto completed ones.
-- Returns the list and how many of its first maps come from Questie (the game's waypoint, if any, follows them).
function Special.collectCrossZoneWorkMaps(m, qid, isComplete)
	local mapSet, mapList = {}, {}
	local function addMap(uMap)
		if type(uMap) == "number" and uMap > 0 and not mapSet[uMap] then
			mapSet[uMap] = true
			mapList[#mapList + 1] = uMap
		end
	end
	local function addArea(aid)
		if not m or not m.ZoneDB or type(aid) ~= "number" then return end
		local resolved = Special.resolveParentArea(m.ZoneDB, aid)
		if not resolved then return end
		local okM, uMap = pcall(m.ZoneDB.GetUiMapIdByAreaId, m.ZoneDB, resolved)
		if okM and type(uMap) == "number" and uMap > 0 then
			addMap(uMap)
		end
	end
	local function addAreaSet(areas)
		local sorted = {}
		for aid in pairs(areas) do sorted[#sorted + 1] = aid end
		table.sort(sorted)
		for i = 1, #sorted do addArea(sorted[i]) end
	end

	-- 1. Live QuestieMap pins (most accurate for multi-step quests where earlier objectives are already done)
	local hasLivePins = false
	if QuestieLoader and QuestieLoader.ImportModule then
		local okM, QMap = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap")
		if okM and type(QMap) == "table" and type(QMap.questIdFrames) == "table" then
			local frameMap = QMap.questIdFrames[qid]
			if type(frameMap) == "table" then
				for _, ref in pairs(frameMap) do
					local f = (type(ref) == "string") and _G[ref] or ref
					local tf = type(f)
					if (tf == "table" or tf == "userdata") and not f.miniMapIcon and not f.hidden and type(f.data) == "table" then
						local fMap = tonumber(f.UiMapID)
						local typ = f.data.Type
						local want
						if isComplete then
							want = (typ == "complete")
						else
							want = (typ ~= "available" and typ ~= "complete" and typ ~= "incomplete")
						end
						if want and fMap and fMap > 0 then
							addMap(fMap)
							hasLivePins = true
						end
					end
				end
			end
		end
	end

	-- 2. Static Questie DB fallback when no live non-hidden Questie pins exist (e.g. focused-only mode or Classic)
	if not hasLivePins and m and m.DB and m.DB.QueryQuestSingle then
		local QDB = m.DB
		if isComplete then
			local finAreas = {}
			local okF, finBy = pcall(QDB.QueryQuestSingle, qid, "finishedBy")
			if okF and type(finBy) == "table" then
				if type(finBy[1]) == "table" and QDB.QueryNPCSingle then
					Special.collectEntityAreas(m, finBy[1], QDB.QueryNPCSingle, finAreas)
				end
				if type(finBy[2]) == "table" and QDB.QueryObjectSingle then
					Special.collectEntityAreas(m, finBy[2], QDB.QueryObjectSingle, finAreas)
				end
			end
			addAreaSet(finAreas)
		else
			local objAreas = {}
			local okO, objs = pcall(QDB.QueryQuestSingle, qid, "objectives")
			if okO and type(objs) == "table" then
				if type(objs[1]) == "table" and QDB.QueryNPCSingle then
					local ids = {}
					for _, e in pairs(objs[1]) do
						if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end
					end
					Special.collectEntityAreas(m, ids, QDB.QueryNPCSingle, objAreas)
				end
				if type(objs[2]) == "table" and QDB.QueryObjectSingle then
					local ids = {}
					for _, e in pairs(objs[2]) do
						if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end
					end
					Special.collectEntityAreas(m, ids, QDB.QueryObjectSingle, objAreas)
				end
				if type(objs[3]) == "table" then
					for _, e in pairs(objs[3]) do
						if type(e) == "table" and type(e[1]) == "number" then
							Special.collectLocalizedItemAreas(m, e[1], objAreas)
						end
					end
				end
				if type(objs[5]) == "table" and QDB.QueryNPCSingle then
					for _, e in pairs(objs[5]) do
						if type(e) == "table" and type(e[1]) == "table" then
							Special.collectEntityAreas(m, e[1], QDB.QueryNPCSingle, objAreas)
						end
					end
				end
			end
			local okT, trig = pcall(QDB.QueryQuestSingle, qid, "triggerEnd")
			if okT and type(trig) == "table" and type(trig[2]) == "table" then
				for zAid in pairs(trig[2]) do
					local resolved = Special.resolveParentArea(m.ZoneDB, zAid)
					if resolved then objAreas[resolved] = true end
				end
			end
			addAreaSet(objAreas)
		end
	end

	-- 3. Blizzard native next waypoint
	local known = #mapList
	if C_QuestLog and C_QuestLog.GetNextWaypoint then
		local okW, wMap, wx, wy = pcall(C_QuestLog.GetNextWaypoint, qid)
		if okW and not ns.isSecret(wMap) and not ns.isSecret(wx) and not ns.isSecret(wy)
			and type(wMap) == "number" and wMap > 0
			and type(wx) == "number" and type(wy) == "number" and wx > 0 and wy > 0 then
			addMap(wMap)
		end
	end

	return mapList, known
end

-- The game counts a quest on every map whose rectangle holds its spot, and the maps of neighbouring zones overlap:
-- the Noxious Lair of Tanaris also falls in the corner of Un'Goro Crater's map. True when the game's entry for `mapID`
-- is only that: Questie places the quest's current work on other maps, and the spot lies on one of them.
function Special.isNeighbourSpot(m, qid, isComplete, mapID, entry)
	local workMaps, known = Special.collectCrossZoneWorkMaps(m, qid, isComplete)
	if known == 0 then return false end
	for i = 1, known do
		if workMaps[i] == mapID then return false end
	end
	local x, y = entry.x, entry.y
	if ns.isSecret(x) or ns.isSecret(y) or type(x) ~= "number" or type(y) ~= "number"
		or not (C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then
		return true
	end
	local okW, continent, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, reuseVec2(x, y))
	if not okW or not continent or not world then return true end
	for i = 1, known do
		local okP, _, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, workMaps[i])
		if okP and pos and pos.x >= 0 and pos.x <= 1 and pos.y >= 0 and pos.y <= 1 then return true end
	end
	return false
end

-- Resolve a static objective coordinate from Questie DB for an active quest (used when no live pin exists)
function Special.resolveStaticObjectiveLocation(m, questId, preferredMapID)
	if not m or not m.DB or not m.DB.QueryQuestSingle or not questId then return nil end
	local QDB, ZDB = m.DB, m.ZoneDB
	local prefArea = nil
	if preferredMapID and ZDB and ZDB.GetAreaIdByUiMapId then
		local okP, aid = pcall(ZDB.GetAreaIdByUiMapId, ZDB, preferredMapID)
		if okP then prefArea = aid end
	end

	local function pickFromEntities(idList, queryFn, maxIds)
		if type(idList) ~= "table" or #idList == 0 or not queryFn then return nil end
		local fallback = nil
		local limit = maxIds and math.min(#idList, maxIds) or #idList
		for i = 1, limit do
			local eid = idList[i]
			if type(eid) == "number" then
				local okSp, spawns = pcall(queryFn, eid, "spawns")
				local okNm, ename = pcall(queryFn, eid, "name")
				if okSp and type(spawns) == "table" then
					if prefArea then
						for zId, coords in pairs(spawns) do
							if Special.resolveParentArea(ZDB, zId) == prefArea and type(coords) == "table" and coords[1] then
								local c = coords[1]
								if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
									return {
										mapID = preferredMapID,
										nx = c[1] / 100,
										ny = c[2] / 100,
										giverName = (okNm and type(ename) == "string") and ename or nil,
									}
								end
							end
						end
					end
					if not fallback then
						for zId, coords in pairs(spawns) do
							if type(coords) == "table" and coords[1] then
								local c = coords[1]
								if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
									local resolved = Special.resolveParentArea(ZDB, zId)
									local okM, uMap = pcall(ZDB.GetUiMapIdByAreaId, ZDB, resolved)
									if okM and uMap then
										fallback = {
											mapID = uMap,
											nx = c[1] / 100,
											ny = c[2] / 100,
											giverName = (okNm and type(ename) == "string") and ename or nil,
										}
										break
									end
								end
							end
						end
					end
				end
			end
		end
		return fallback
	end

	local okO, objs = pcall(QDB.QueryQuestSingle, questId, "objectives")
	local fallback = nil
	if okO and type(objs) == "table" then
		if type(objs[1]) == "table" and QDB.QueryNPCSingle then
			local ids = {}
			for _, e in pairs(objs[1]) do if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end end
			local loc = pickFromEntities(ids, QDB.QueryNPCSingle)
			if loc and (not preferredMapID or loc.mapID == preferredMapID) then return loc end
			fallback = fallback or loc
		end
		if type(objs[2]) == "table" and QDB.QueryObjectSingle then
			local ids = {}
			for _, e in pairs(objs[2]) do if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end end
			local loc = pickFromEntities(ids, QDB.QueryObjectSingle)
			if loc and (not preferredMapID or loc.mapID == preferredMapID) then return loc end
			fallback = fallback or loc
		end
		if type(objs[3]) == "table" and QDB.QueryItemSingle then
			for _, e in pairs(objs[3]) do
				if type(e) == "table" and type(e[1]) == "number" then
					local itemId = e[1]
					local areas = {}
					Special.collectLocalizedItemAreas(m, itemId, areas)
					if next(areas) ~= nil then
						local okN, npcDrops = pcall(QDB.QueryItemSingle, itemId, "npcDrops")
						if okN and type(npcDrops) == "table" then
							local loc = pickFromEntities(npcDrops, QDB.QueryNPCSingle, 40)
							if loc and (not preferredMapID or loc.mapID == preferredMapID) then return loc end
							fallback = fallback or loc
						end
						local okOb, objDrops = pcall(QDB.QueryItemSingle, itemId, "objectDrops")
						if okOb and type(objDrops) == "table" then
							local loc = pickFromEntities(objDrops, QDB.QueryObjectSingle, 40)
							if loc and (not preferredMapID or loc.mapID == preferredMapID) then return loc end
							fallback = fallback or loc
						end
					end
				end
			end
		end
		if type(objs[5]) == "table" and QDB.QueryNPCSingle then
			for _, e in pairs(objs[5]) do
				if type(e) == "table" and type(e[1]) == "table" then
					local loc = pickFromEntities(e[1], QDB.QueryNPCSingle)
					if loc and (not preferredMapID or loc.mapID == preferredMapID) then return loc end
					fallback = fallback or loc
				end
			end
		end
	end
	local okT, trig = pcall(QDB.QueryQuestSingle, questId, "triggerEnd")
	if okT and type(trig) == "table" and type(trig[2]) == "table" then
		for zId, coords in pairs(trig[2]) do
			if type(coords) == "table" and coords[1] then
				local c = coords[1]
				if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
					local resolved = Special.resolveParentArea(ZDB, zId)
					local okM, uMap = pcall(ZDB.GetUiMapIdByAreaId, ZDB, resolved)
					if okM and uMap then
						local loc = { mapID = uMap, nx = c[1] / 100, ny = c[2] / 100 }
						if not preferredMapID or uMap == preferredMapID then return loc end
						fallback = fallback or loc
					end
				end
			end
		end
	end
	return fallback
end

-- The game's log also holds entries it never shows (tasks of an area, bounties, hidden ones)
function Special.isListedInLog(info)
	return not (info.isHidden or info.isTask or info.isBounty)
end

-- Scan Blizzard's live Quest Log for active quests under Crafting/Profession/Class headers
-- (catches brand-new Forever quests even if not in Questie's zoneMap yet, or when Questie is absent).
function Special.scanQuestLogActive(m, seenIds, outList)
	local curHeader = nil
	local logTotal = 0
	local function consider(qid, title, level)
		if type(qid) ~= "number" or qid <= 0 or seenIds[qid] then return end
		logTotal = logTotal + 1
		local cat = nil
		if m and m.DB and m.DB.QueryQuestSingle then
			local okZ, zos = pcall(m.DB.QueryQuestSingle, qid, "zoneOrSort")
			if okZ and zos and Special.CATS[zos] then cat = Special.CATS[zos] end
		end
		if not cat and curHeader then
			cat = Special.matchHeaderName(curHeader)
		end
		if cat then
			seenIds[qid] = true
			outList[#outList + 1] = {
				qid = qid,
				cat = cat,
				logTitle = (type(title) == "string" and not ns.isSecret(title) and title ~= "") and title or nil,
				logLevel = (type(level) == "number" and not ns.isSecret(level) and level > 0) and level or nil,
			}
		end
	end

	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local okN, numEntries = pcall(C_QuestLog.GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) then
			for i = 1, numEntries do
				local okI, info = pcall(C_QuestLog.GetInfo, i)
				if okI and type(info) == "table" then
					if info.isHeader then
						curHeader = (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil
					elseif info.questID and Special.isListedInLog(info) then
						consider(info.questID, info.title, info.level)
					end
				end
			end
			return logTotal
		end
	end
	if GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, numEntries = pcall(GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) then
			for i = 1, numEntries do
				local okT, title, level, _, isHeader, _, _, _, qid = pcall(GetQuestLogTitle, i)
				if okT then
					if isHeader then
						curHeader = (type(title) == "string" and not ns.isSecret(title)) and title or nil
					elseif qid then
						consider(qid, title, level)
					end
				end
			end
		end
	end
	return logTotal
end

function Special.buildQuestRecord(m, qidNum, status, prio, cat, mapID, onMap, workMaps, logTitle, logLevel)
	local QDB = m and m.DB or nil
	local hidden = m and m.Corrections and m.Corrections.hiddenQuests or nil
	local qName, qLvl
	if QDB and QDB.QueryQuestSingle then
		qName, qLvl = queryQuestNameAndLevel(QDB, qidNum)
	else
		qName = logTitle or Core.getQuestTitle(qidNum) or ("Quest #" .. tostring(qidNum))
		qLvl = logLevel or 0
	end
	if (not qName or qName == ("Quest #" .. tostring(qidNum))) and logTitle then qName = logTitle end
	if (not qLvl or qLvl == 0) and logLevel then qLvl = logLevel end

	local preList = QDB and getQuestPreIDs(QDB, qidNum) or nil
	local nextId = QDB and getQuestNextID(QDB, qidNum) or 0
	local hasPre = preList ~= nil and #preList > 0
	local hasNext = nextId > 0 and (not hidden or not hidden[nextId])
	local isChain = hasPre or hasNext
	local isChainStart = hasNext and not hasPre
	local preHintName, preHintLvl = nil, 0
	if hasPre and QDB then
		local pickId = preList[1]
		for pi = 1, #preList do
			local pid = preList[pi]
			if type(pid) == "number" and pid > 0 and not isQuestCompletedAPI(pid)
				and not (#preList > 1 and Special.isForOthers(m, pid)) then
				pickId = pid
				break
			end
		end
		if type(pickId) == "number" and pickId > 0 then
			preHintName, preHintLvl = queryQuestNameAndLevel(QDB, pickId)
		end
	end
	local xp, money, repText = 0, 0, nil
	if m then xp, money, repText = queryQuestRewardsCompact(m, qidNum) end
	local isElite, isRaid = false, false
	if QDB and QDB.IsGroupQuest then
		local okE, e = pcall(QDB.IsGroupQuest, qidNum)
		isElite = okE and e == true
	end
	if QDB and QDB.IsRaidQuest then
		local okR, r = pcall(QDB.IsRaidQuest, qidNum)
		isRaid = okR and r == true
	end
	local targetMapID = onMap and mapID or (workMaps and workMaps.primaryMapID) or nil
	return {
		id = qidNum,
		name = qName,
		level = qLvl,
		status = status,
		prio = prio,
		isChain = isChain,
		isChainStart = isChainStart,
		hasPre = hasPre,
		hasNext = hasNext,
		preHintName = preHintName,
		preHintLvl = preHintLvl,
		xp = xp,
		money = money,
		repText = repText,
		elite = isElite,
		raid = isRaid,
		specialCat = cat.key,
		specialCatName = Special.getCatLabel(cat),
		specialCatEn = cat.en,
		onMap = onMap and true or false,
		targetMapID = targetMapID,
	}
end

-- Returns grouped Crafting / Camping / Profession / Class quests for any map (zone, continent, or world).
-- On a zone map: includes on-map Available/Locked starters plus ALL Active quests in these categories
-- (flagging which ones have work on this map vs another zone so the player can jump straight there).
function Core.getSpecialQuestGroups(mapID)
	local cacheKey = (ns.lang or "en") .. ":" .. tostring(mapID or 0)
	local cached = Special.cache[cacheKey]
	if cached ~= nil then return cached end

	local m = getQuestieModules()
	local areaId = nil
	if mapID and m and m.ZoneDB and m.ZoneDB.GetAreaIdByUiMapId then
		local okA, aid = pcall(m.ZoneDB.GetAreaIdByUiMapId, m.ZoneDB, mapID)
		if okA and type(aid) == "number" and aid > 0 then areaId = aid end
	end

	-- Continent zone set (so continent maps highlight categories with work on that continent)
	local contZones = nil
	if not areaId and mapID and ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[mapID] then
		local cz = Explore.getContinentZones(mapID, ns.isForever)
		if cz then
			contZones = {}
			for i = 1, #cz do contZones[cz[i][1]] = true end
			if mapID == 1414 then
				contZones[1454] = true; contZones[1456] = true; contZones[1457] = true
			elseif mapID == 1415 then
				contZones[1453] = true; contZones[1455] = true; contZones[1458] = true
			end
		end
	end

	-- Blizzard native map pins for the viewed map (if available on client)
	local blizzMapQuestSet = nil
	if mapID and C_QuestLog and C_QuestLog.GetQuestsOnMap then
		local okQ, qlist = pcall(C_QuestLog.GetQuestsOnMap, mapID)
		if okQ and type(qlist) == "table" and #qlist > 0 then
			blizzMapQuestSet = {}
			for i = 1, #qlist do
				local entry = qlist[i]
				if type(entry) == "table" and type(entry.questID) == "number" then
					blizzMapQuestSet[entry.questID] = entry
				end
			end
		end
	end

	local QDB = m and m.DB or nil
	local DS = QDB and QDB.DoableStates or nil
	local hidden = m and m.Corrections and m.Corrections.hiddenQuests or nil
	local hideOnMap = m and m.Blacklist and m.Blacklist.HIDE_ON_MAP or nil
	local pointers = QDB and QDB.QuestPointers or nil
	local myFaction = UnitFactionGroup and UnitFactionGroup("player")
	if ns.isSecret(myFaction) then myFaction = nil end

	local groupsByKey, groups = {}, {}
	local function ensureGroup(cat)
		local g = groupsByKey[cat.key]
		if not g then
			g = {
				catKey = cat.key,
				name = Special.getCatLabel(cat),
				enName = cat.en,
				icon = cat.icon,
				classToken = cat.classToken,
				order = cat.order or 99,
				hasHere = false,
				quests = {},
			}
			groupsByKey[cat.key] = g
			groups[#groups + 1] = g
		end
		return g
	end

	local seen = {}

	-- 1. All ACTIVE quests in Crafting / Camping / Profession / Class categories:
	-- Scan the player's 30-40 Quest Log entries first (0.1ms); fall back to full Questie bucket scan only when log is empty.
	local activeCandidates = {}
	local logScanned = Special.scanQuestLogActive(m, seen, activeCandidates)
	if (logScanned or 0) == 0 and m and m.Journey and m.Journey.zoneMap then
		for sortId, cat in pairs(Special.CATS) do
			local bucket = m.Journey.zoneMap[sortId]
			if type(bucket) == "table" then
				for qid in pairs(bucket) do
					local qidNum = tonumber(qid)
					if qidNum and not seen[qidNum] and isQuestOnLogAPI(qidNum) then
						seen[qidNum] = true
						activeCandidates[#activeCandidates + 1] = { qid = qidNum, cat = cat }
					end
				end
			end
		end
	end

	for i = 1, #activeCandidates do
		Core.breathe()
		local c = activeCandidates[i]
		local isDone = Core.isQuestComplete(c.qid)
		local work = Special.collectActiveWorkMaps(m, c.qid, isDone, blizzMapQuestSet, mapID)
		local onMap = false
		if areaId and mapID then
			onMap = work.mapSet[mapID] == true
		elseif contZones then
			for _, mid in ipairs(work.mapList) do
				if contZones[mid] then onMap = true; break end
			end
		end
		-- On continent/world maps, always show the concrete zone name even when on that continent
		local rec = Special.buildQuestRecord(m, c.qid, "active", 2, c.cat, mapID, areaId and onMap or false, work, c.logTitle, c.logLevel)
		if contZones and onMap then
			-- Prefer a map inside this continent as primary target when clicking from continent view
			for _, mid in ipairs(work.mapList) do
				if contZones[mid] then rec.targetMapID = mid; break end
			end
		end
		local g = ensureGroup(c.cat)
		if onMap then g.hasHere = true end
		g.quests[#g.quests + 1] = rec
	end

	-- 2. On-this-map AVAILABLE / LOCKED starters in Crafting / Camping / Profession / Class
	if areaId and m and QDB and DS then
		local starterIdx = Special.ensureStarterIndex(m)
		local areaStarters = starterIdx[areaId]
		if type(areaStarters) == "table" then
			for i = 1, #areaStarters do
				Core.breathe()
				local entry = areaStarters[i]
				local qidNum = entry.qid
				if qidNum and not seen[qidNum] and (not pointers or pointers[qidNum]) then
					seen[qidNum] = true
					local isHidden = hidden and hidden[qidNum] and hidden[qidNum] ~= hideOnMap
					local isEvent = m.Event and m.Event.IsEventQuest and m.Event.IsEventQuest(qidNum)
					local isRep = (QDB.IsRepeatable and QDB.IsRepeatable(qidNum))
						or (QDB.IsDailyQuest and QDB.IsDailyQuest(qidNum))
						or (QDB.IsWeeklyQuest and QDB.IsWeeklyQuest(qidNum))
					local isOtherFaction = isOtherFactionQuest(m, qidNum, myFaction)
						and not isQuestOnLogAPI(qidNum) and not isQuestCompletedAPI(qidNum)
					if not isHidden and not isRep and not isEvent and not isOtherFaction then
						local state = questDoableState(QDB, qidNum)
						if state then
							local isDone = (state == DS.COMPLETED)
								or (state == DS.NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED)
								or (state == DS.EXCLUSIVE_COMPLETED)
								or isQuestCompletedAPI(qidNum)
							if not isDone and (state == DS.AVAILABLE
								or state == DS.QUEST_LOG
								or state == DS.EXCLUSIVE_IN_QUEST_LOG
								or state == DS.PARENT_ACTIVE
								or state == DS.NO_PREQUESTSINGLE
								or state == DS.NO_PREQUESTGROUP
								or state == DS.PARENT_INACTIVE) then
								local status, prio
								if state == DS.QUEST_LOG or state == DS.EXCLUSIVE_IN_QUEST_LOG or isQuestOnLogAPI(qidNum) then
									status, prio = "active", 2
								elseif state == DS.AVAILABLE or state == DS.PARENT_ACTIVE then
									status, prio = "available", 1
								else
									status, prio = "locked", 3
								end
								local rec = Special.buildQuestRecord(m, qidNum, status, prio, entry.cat, mapID, true, nil)
								local g = ensureGroup(entry.cat)
								g.hasHere = true
								g.quests[#g.quests + 1] = rec
							end
						end
					end
				end
			end
		end
	end

	for i = 1, #groups do
		table.sort(groups[i].quests, function(a, b)
			if a.onMap ~= b.onMap then return a.onMap end
			if a.prio ~= b.prio then return a.prio < b.prio end
			if a.level ~= b.level then return a.level < b.level end
			return a.name < b.name
		end)
	end
	table.sort(groups, function(a, b)
		if a.hasHere ~= b.hasHere then return a.hasHere end
		if a.order ~= b.order then return a.order < b.order end
		return a.name < b.name
	end)

	Special.cache[cacheKey] = groups
	return groups
end

local function normDungeonName(s)
	if type(s) ~= "string" or s == "" or ns.isSecret(s) then return "" end
	local low = s:lower():gsub("^the%s+", "")
	return (low:gsub("[^%a%d]", ""))
end

local CAPITAL_CONTINENT = {
	[1453] = 1415, [1455] = 1415, [1458] = 1415, -- Stormwind, Ironforge, Undercity -> Eastern Kingdoms
	[1454] = 1414, [1456] = 1414, [1457] = 1414, -- Orgrimmar, Thunder Bluff, Darnassus -> Kalimdor
}

local function resolveContinentForMap(mid)
	if not mid or mid <= 0 then return nil end
	if CAPITAL_CONTINENT[mid] then return CAPITAL_CONTINENT[mid] end
	for _, cid in ipairs({ 1414, 1415 }) do
		local cz = Explore.getContinentZones(cid, ns.isForever)
		if cz then
			for i = 1, #cz do
				if cz[i][1] == mid then return cid end
			end
		end
	end
	if C_Map and C_Map.GetMapInfo then
		local okI, minfo = pcall(C_Map.GetMapInfo, mid)
		if okI and type(minfo) == "table" and type(minfo.parentMapID) == "number" then
			if minfo.parentMapID == 1414 or minfo.parentMapID == 1415 or minfo.parentMapID == 947 then
				return minfo.parentMapID
			end
		end
	end
	return nil
end

-- The continent a map lies on (1414 or 1415), also for a map inside a zone; nil for the world map and for an island on
-- neither
function Core.getContinentOf(mapID)
	for _ = 1, 5 do
		if not mapID then return nil end
		if mapID == 1414 or mapID == 1415 then return mapID end
		local cid = resolveContinentForMap(mapID)
		if cid then return cid ~= 947 and cid or nil end
		mapID = Core.getParentMapID(mapID)
	end
	return nil
end

-- Standard multi-wing instance aliases (Blackrock Mountain, Ahn'Qiraj, Sunken Temple, Stratholme)
Special.EXTRA_DUNGEONS = {
	{ "Blackrock Depths",        1427, 0.348, 0.853, 52, 60, false },
	{ "Blackrock Spire",         1428, 0.294, 0.383, 55, 60, false },
	{ "Lower Blackrock Spire",   1428, 0.294, 0.383, 55, 60, false },
	{ "Upper Blackrock Spire",   1428, 0.294, 0.383, 58, 60, false },
	{ "Molten Core",             1427, 0.348, 0.853, 60, 60, true  },
	{ "Blackwing Lair",          1428, 0.294, 0.383, 60, 60, true  },
	{ "Sunken Temple",           1435, 0.699, 0.536, 50, 56, false },
	{ "Temple of Atal'Hakkar",   1435, 0.699, 0.536, 50, 56, false },
	{ "The Temple of Atal'Hakkar", 1435, 0.699, 0.536, 50, 56, false },
	{ "Stratholme",              1423, 0.308, 0.144, 58, 60, false },
	{ "Ruins of Ahn'Qiraj",      1451, 0.286, 0.924, 60, 60, true  },
	{ "Temple of Ahn'Qiraj",     1451, 0.286, 0.924, 60, 60, true  },
	{ "Ahn'Qiraj",               1451, 0.286, 0.924, 60, 60, true  },
	{ "Stormwind Stockade",      1453, 0.423, 0.590, 24, 32, false },
}

-- Fast cached index of the player's active Quest Log quests grouped by zone uiMapID and by dungeon/raid
-- (skips Special categories like Crafting/Professions/Class that already have their own collapsible bars).
-- Used by continent maps so zones and individual dungeon headers surface instantly with zero heavy DB scans.
function Core.getActiveQuestsByZone()
	if PerfCache.activeByZone then return PerfCache.activeByZone end

	local m = getQuestieModules()
	local QDB = m and m.DB or nil
	local ZDB = m and m.ZoneDB or nil

	-- Known outdoor continent zones + capitals (for header fallback & rolling up micro sub-maps)
	local knownZoneSet = {
		[1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true,
	}
	local nameToZone = nil
	local dungeonMetaByNorm = nil
	local function ensureNameLookup()
		if nameToZone then return nameToZone, dungeonMetaByNorm end
		nameToZone = {}
		dungeonMetaByNorm = {}
		local contIds = { 1414, 1415 }
		for ci = 1, #contIds do
			local cz = Explore.getContinentZones(contIds[ci], ns.isForever)
			if cz then
				for zi = 1, #cz do
					local zid = cz[zi][1]
					knownZoneSet[zid] = true
					local nm = Core.getMapName(zid)
					if type(nm) == "string" and nm ~= "" then
						nameToZone[nm:lower()] = { mapID = zid }
					end
				end
			end
		end
		for zid in pairs(knownZoneSet) do
			local nm = Core.getMapName(zid)
			if type(nm) == "string" and nm ~= "" and not nameToZone[nm:lower()] then
				nameToZone[nm:lower()] = { mapID = zid }
			end
		end
		local function regDungeonAlias(alias, info)
			if type(alias) ~= "string" or alias == "" then return end
			local low = alias:lower()
			if not nameToZone[low] then nameToZone[low] = info end
			local nk = normDungeonName(alias)
			if nk ~= "" and not dungeonMetaByNorm[nk] then dungeonMetaByNorm[nk] = info end
		end
		if type(ns.DUNGEONS) == "table" then
			for mid, list in pairs(ns.DUNGEONS) do
				if type(list) == "table" then
					for di = 1, #list do
						local e = list[di]
						local dName = e and e[3]
						if type(dName) == "string" and dName ~= "" and (not e[7] or ns.isForever) then
							local info = {
								mapID = mid,
								dungeon = dName,
								isRaid = e[6] == true,
								minLvl = e[4],
								maxLvl = e[5],
								nx = e[1],
								ny = e[2],
							}
							regDungeonAlias(dName, info)
							local stripped = dName:gsub("%s*%b()", "")
							if stripped ~= "" then regDungeonAlias(stripped, info) end
							for inner in dName:gmatch("%(([^%)]+)%)") do
								regDungeonAlias(inner, info)
							end
						end
					end
				end
			end
		end
		local extraDungeons = Special.EXTRA_DUNGEONS
		for ei = 1, #extraDungeons do
			local ed = extraDungeons[ei]
			local info = {
				mapID = ed[2],
				dungeon = ed[1],
				isRaid = ed[7] == true,
				minLvl = ed[5],
				maxLvl = ed[6],
				nx = ed[3],
				ny = ed[4],
			}
			-- Multi-wing aliases intentionally take precedence over composite labels like "Blackrock Mountain (...)"
			nameToZone[ed[1]:lower()] = info
			local nk = normDungeonName(ed[1])
			if nk ~= "" then dungeonMetaByNorm[nk] = info end
		end
		return nameToZone, dungeonMetaByNorm
	end

	local function rollupZoneMap(mid)
		if not mid then return nil end
		if not knownZoneSet[mid] and C_Map and C_Map.GetMapInfo then
			ensureNameLookup()
			if not knownZoneSet[mid] then
				local okI, minfo = pcall(C_Map.GetMapInfo, mid)
				if okI and type(minfo) == "table" and type(minfo.parentMapID) == "number"
					and minfo.parentMapID > 0 and not ns.CONTINENT_MAPS[minfo.parentMapID]
					and knownZoneSet[minfo.parentMapID] then
					return minfo.parentMapID
				end
			end
		end
		return mid
	end

	local function resolveZoneForQuest(qid, curHeader)
		local zoneOrSort = nil
		if QDB and QDB.QueryQuestSingle then
			local okZ, zs = pcall(QDB.QueryQuestSingle, qid, "zoneOrSort")
			if okZ and type(zs) == "number" then zoneOrSort = zs end
		end
		-- Skip Crafting / Camping / Profession / Class quests (shown in collapsible category bars)
		if zoneOrSort and Special.CATS[zoneOrSort] then return nil, nil, true, nil end
		if (not zoneOrSort or zoneOrSort <= 0) and Special.matchHeaderName(curHeader) then return nil, nil, true, nil end

		local targetMapID, dungeonName, dungeonMeta = nil, nil, nil
		if ZDB and type(zoneOrSort) == "number" and zoneOrSort > 0 then
			-- 1. Check if this quest belongs to a dungeon whose entrance is in an outdoor zone
			if type(ZDB.GetDungeonLocation) == "function" then
				local dArea = zoneOrSort
				local okL, locs = pcall(ZDB.GetDungeonLocation, ZDB, dArea)
				if (not okL or type(locs) ~= "table" or #locs == 0) and type(ZDB.GetParentZoneId) == "function" then
					local okP, pArea = pcall(ZDB.GetParentZoneId, ZDB, zoneOrSort)
					if okP and type(pArea) == "number" and pArea > 0 and pArea ~= zoneOrSort then
						local okL2, locs2 = pcall(ZDB.GetDungeonLocation, ZDB, pArea)
						if okL2 and type(locs2) == "table" and #locs2 > 0 then
							dArea = pArea
							locs = locs2
						end
					end
				end
				if type(locs) == "table" and type(locs[1]) == "table" and type(locs[1][1]) == "number" then
					local entArea = locs[1][1]
					if type(ZDB.GetUiMapIdByAreaId) == "function" then
						local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, entArea)
						if okM and type(mid) == "number" and mid > 0 then
							targetMapID = mid
						end
					end
					if type(ZDB.GetLocalizedDungeonName) == "function" then
						local okN, dn = pcall(ZDB.GetLocalizedDungeonName, ZDB, dArea)
						if okN and type(dn) == "string" and dn ~= "" and not ns.isSecret(dn) then
							dungeonName = dn
						end
					end
					if not dungeonName and type(curHeader) == "string" and curHeader ~= "" then
						dungeonName = curHeader
					end
					local _, metaByNorm = ensureNameLookup()
					local matched = dungeonName and metaByNorm[normDungeonName(dungeonName)] or nil
					local lx = type(locs[1][2]) == "number" and locs[1][2] > 0 and (locs[1][2] / 100) or nil
					local ly = type(locs[1][3]) == "number" and locs[1][3] > 0 and (locs[1][3] / 100) or nil
					-- Our own position of the entrance counts only on our own map: Questie may name another zone first
					-- (Blackrock Mountain can be entered from two)
					local entMap = targetMapID or (matched and matched.mapID) or nil
					local ours = matched and matched.mapID == entMap and matched.nx and matched.ny
					if not targetMapID then lx, ly = nil, nil end
					dungeonMeta = {
						mapID = entMap,
						isRaid = matched and matched.isRaid == true or false,
						minLvl = matched and matched.minLvl or nil,
						maxLvl = matched and matched.maxLvl or nil,
						nx = ours and matched.nx or lx,
						ny = ours and matched.ny or ly,
					}
				end
			end

			-- 2. Otherwise map outdoor zone areaId -> uiMapID
			if not targetMapID and type(ZDB.GetUiMapIdByAreaId) == "function" then
				local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, zoneOrSort)
				if okM and type(mid) == "number" and mid > 0 then
					targetMapID = mid
				else
					local pArea = Special.resolveParentArea(ZDB, zoneOrSort)
					if pArea and pArea ~= zoneOrSort then
						local okM2, mid2 = pcall(ZDB.GetUiMapIdByAreaId, ZDB, pArea)
						if okM2 and type(mid2) == "number" and mid2 > 0 then
							targetMapID = mid2
						end
					end
				end
			end

			-- Roll up micro sub-maps (caves/towns) to their parent outdoor zone if not already a listed zone/capital
			targetMapID = rollupZoneMap(targetMapID)
		end

		-- 3. Header-name fallback (handles custom Forever zones/dungeons, clients without Questie, or Forever dungeons
		-- whose zoneOrSort maps to their parent outdoor zone rather than Questie's dungeon table)
		if type(curHeader) == "string" and curHeader ~= "" and (not targetMapID or not dungeonName) then
			local lookup, metaByNorm = ensureNameLookup()
			local hit = lookup[curHeader:lower()] or metaByNorm[normDungeonName(curHeader)]
			if hit then
				if not targetMapID then targetMapID = hit.mapID end
				if not dungeonName and hit.dungeon then
					dungeonName = curHeader
					dungeonMeta = {
						mapID = hit.mapID,
						isRaid = hit.isRaid == true,
						minLvl = hit.minLvl,
						maxLvl = hit.maxLvl,
						nx = hit.nx,
						ny = hit.ny,
					}
				end
			end
		end

		return targetMapID, dungeonName, false, dungeonMeta
	end

	local byZone = {}
	local dungeonsByKey, dungeonList, dungeonIds = {}, {}, {}
	local seen = {}
	local seenInZone = {}
	local function pushToZone(zid, qid, nm, lv, done, dName, fromZone, crossZone)
		if not zid or zid <= 0 or (ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[zid]) then return end
		local zSeen = seenInZone[zid]
		if not zSeen then
			zSeen = {}
			seenInZone[zid] = zSeen
		end
		if zSeen[qid] then return end
		zSeen[qid] = true
		local bucket = byZone[zid]
		if not bucket then
			bucket = {
				count = 0, complete = 0, quests = {},
				outdoorCount = 0, outdoorComplete = 0, outdoorQuests = {},
			}
			byZone[zid] = bucket
		end
		local rec = {
			id = qid,
			name = nm,
			level = lv,
			complete = done,
			dungeon = dName,
			fromZone = fromZone,
			crossZone = crossZone and true or nil,
		}
		bucket.count = bucket.count + 1
		if done then bucket.complete = bucket.complete + 1 end
		bucket.quests[#bucket.quests + 1] = rec
		if not (dName and not crossZone) then
			bucket.outdoorCount = bucket.outdoorCount + 1
			if done then bucket.outdoorComplete = bucket.outdoorComplete + 1 end
			bucket.outdoorQuests[#bucket.outdoorQuests + 1] = rec
		end
	end

	local function addQuest(qid, title, level, isComplete, curHeader)
		if type(qid) ~= "number" or qid <= 0 or seen[qid] then return end
		seen[qid] = true
		local homeMapID, dName, isSpecial, dMeta = resolveZoneForQuest(qid, curHeader)
		if isSpecial then return end
		local nm = (type(title) == "string" and title ~= "" and not ns.isSecret(title)) and title or nil
		local lv = (type(level) == "number" and not ns.isSecret(level) and level > 0) and level or 0
		if (not nm or lv == 0) and QDB and QDB.QueryQuestSingle then
			local qn, ql = queryQuestNameAndLevel(QDB, qid)
			if not nm and qn then nm = qn end
			if lv == 0 and ql and ql > 0 then lv = ql end
		end
		nm = nm or ("Quest #" .. tostring(qid))
		local done = (isComplete == true) or Core.isQuestComplete(qid)
		if homeMapID then
			pushToZone(homeMapID, qid, nm, lv, done, dName, nil, false)
		end
		-- Also index on every zone where this quest currently has live objective or turn-in work!
		local workMaps = Special.collectCrossZoneWorkMaps(m, qid, done)
		if workMaps and #workMaps > 0 then
			local homeName = dName
				or (homeMapID and Core.getMapName(homeMapID))
				or (type(curHeader) == "string" and curHeader ~= "" and curHeader)
				or nil
			for wi = 1, #workMaps do
				local wMap = rollupZoneMap(workMaps[wi])
				if wMap and wMap ~= homeMapID then
					local wName = Core.getMapName(wMap)
					local origin = (homeName and wName and homeName:lower() ~= wName:lower()) and homeName or nil
					pushToZone(wMap, qid, nm, lv, done, nil, origin, true)
				end
			end
		end
		if dName and dName ~= "" then
			dungeonIds[qid] = true
			local dKey = normDungeonName(dName)
			if dKey == "" then dKey = dName:lower() end
			local isRaidQ = (dMeta and dMeta.isRaid == true) or false
			if not isRaidQ and QDB and QDB.IsRaidQuest then
				local okR, r = pcall(QDB.IsRaidQuest, qid)
				if okR and r == true then isRaidQ = true end
			end
			local dg = dungeonsByKey[dKey]
			if not dg then
				dg = {
					catKey = "dungeon:" .. dKey,
					name = dName,
					isRaid = isRaidQ,
					entranceMapID = (dMeta and dMeta.mapID) or homeMapID,
					entranceNx = dMeta and dMeta.nx or nil,
					entranceNy = dMeta and dMeta.ny or nil,
					minLvl = dMeta and dMeta.minLvl or nil,
					maxLvl = dMeta and dMeta.maxLvl or nil,
					quests = {},
					seenIds = {},
				}
				dungeonsByKey[dKey] = dg
				dungeonList[#dungeonList + 1] = dg
			else
				if isRaidQ then dg.isRaid = true end
				if not dg.entranceMapID and homeMapID then dg.entranceMapID = homeMapID end
				if not dg.entranceNx and dMeta and dMeta.nx then
					dg.entranceMapID = dMeta.mapID or dg.entranceMapID
					dg.entranceNx, dg.entranceNy = dMeta.nx, dMeta.ny
				end
				if not dg.minLvl and dMeta and dMeta.minLvl then dg.minLvl = dMeta.minLvl; dg.maxLvl = dMeta.maxLvl end
			end
			if not dg.seenIds[qid] then
				dg.seenIds[qid] = true
				dg.quests[#dg.quests + 1] = {
					id = qid,
					name = nm,
					level = lv,
					complete = done,
					isRaid = isRaidQ,
					workMaps = workMaps,
				}
			end
		end
	end

	-- The log is read in one go, for its lines may move while the work on them pauses
	local entries = {}
	local scanned = false
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local okN, numEntries = pcall(C_QuestLog.GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) and numEntries > 0 then
			scanned = true
			local curHeader = nil
			for i = 1, numEntries do
				local okI, info = pcall(C_QuestLog.GetInfo, i)
				if okI and type(info) == "table" then
					if info.isHeader then
						curHeader = (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil
					elseif info.questID and Special.isListedInLog(info) then
						entries[#entries + 1] = { id = info.questID, title = info.title, level = info.level, header = curHeader }
					end
				end
			end
		end
	end
	if not scanned and GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, numEntries = pcall(GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) and numEntries > 0 then
			local curHeader = nil
			for i = 1, numEntries do
				local okT, title, level, _, isHeader, _, isComplete, _, qid = pcall(GetQuestLogTitle, i)
				if okT then
					if isHeader then
						curHeader = (type(title) == "string" and not ns.isSecret(title)) and title or nil
					elseif qid then
						entries[#entries + 1] = { id = qid, title = title, level = level, done = isComplete == 1, header = curHeader }
					end
				end
			end
		end
	end
	for i = 1, #entries do
		Core.breathe()
		local e = entries[i]
		addQuest(e.id, e.title, e.level, e.done, e.header)
	end

	local function sortActiveList(a, b)
		if a.complete ~= b.complete then return a.complete end
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end
	for _, bucket in pairs(byZone) do
		table.sort(bucket.quests, sortActiveList)
		table.sort(bucket.outdoorQuests, sortActiveList)
	end
	for i = 1, #dungeonList do
		table.sort(dungeonList[i].quests, sortActiveList)
	end

	PerfCache.activeByZone = byZone
	PerfCache.activeDungeons = dungeonList
	PerfCache.activeDungeonIds = dungeonIds
	return byZone
end

-- ---------------------------------------------------------------------------------------------
-- The player's Quest Log as the game lists it

-- The log's headers in the game's order, each with its quests: { title, quests = { { id, name, level } }, folded }.
-- Quests that stand under no header come under one without a title. A header the player folded in the game's own log whose
-- quests the game then keeps back (Classic Era does) is marked "folded".
function Core.getQuestLogHeaders()
	if PerfCache.logHeaders then return PerfCache.logHeaders end
	local headers, cur = {}, nil
	local function words(v)
		return type(v) == "string" and not ns.isSecret(v) and v ~= "" and v or nil
	end
	local function addHeader(title, folded)
		cur = { title = words(title), folded = (not ns.isSecret(folded)) and folded and true or false, quests = {} }
		headers[#headers + 1] = cur
	end
	local function addQuest(qid, title, level, hidden)
		if not cur then addHeader(nil, false) end
		cur.folded = false
		if hidden or type(qid) ~= "number" or ns.isSecret(qid) or qid <= 0 then return end
		if type(level) ~= "number" or ns.isSecret(level) then level = 0 end
		cur.quests[#cur.quests + 1] = {
			id = qid,
			name = words(title) or Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid)),
			level = level,
		}
	end

	local scanned = false
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local okN, n = pcall(C_QuestLog.GetNumQuestLogEntries)
		if okN and type(n) == "number" and not ns.isSecret(n) and n > 0 then
			scanned = true
			for i = 1, n do
				local okI, info = pcall(C_QuestLog.GetInfo, i)
				if okI and type(info) == "table" then
					if info.isHeader then
						addHeader(info.title, info.isCollapsed)
					else
						addQuest(info.questID, info.title, info.level, not Special.isListedInLog(info))
					end
				end
			end
		end
	end
	if not scanned and GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, n = pcall(GetNumQuestLogEntries)
		if okN and type(n) == "number" and not ns.isSecret(n) then
			for i = 1, n do
				local okT, title, level, _, isHeader, isCollapsed, _, _, qid = pcall(GetQuestLogTitle, i)
				if okT then
					if isHeader then
						addHeader(title, isCollapsed)
					else
						addQuest(qid, title, level)
					end
				end
			end
		end
	end

	local out = {}
	for i = 1, #headers do
		local h = headers[i]
		if #h.quests > 0 or h.folded then out[#out + 1] = h end
	end
	PerfCache.logHeaders = out
	return out
end

-- The record (see buildMissingQuestRecord) of a quest in the log, wherever its work is
function Core.getLogQuestRecord(qid, name, level)
	local rec = PerfCache.logRecords[qid]
	if rec then return rec end
	Core.getActiveQuestsByZone()
	local dungeon, isRaid = nil, false
	for _, dg in ipairs(PerfCache.activeDungeons or {}) do
		if dg.seenIds[qid] then
			dungeon, isRaid = dg.name, dg.isRaid == true
			break
		end
	end
	rec = buildMissingQuestRecord(getQuestieModules(), qid, "active", 2, dungeon, name, level, isRaid)
	PerfCache.logRecords[qid] = rec
	return rec
end

-- The place a Quest Log header is about: { mapID, zoneName }, for a dungeon the zone of its entrance, with dungeon, isRaid
-- and its levels. nil for a header that is no place ("Hunter", "Fishing").
function Core.getLogHeaderPlace(title, quests)
	if type(title) ~= "string" or title == "" then return nil end
	Core.getActiveQuestsByZone()
	local dungeons = PerfCache.activeDungeons or {}
	local function dungeonPlace(dg)
		return {
			mapID = dg.entranceMapID,
			zoneName = dg.entranceMapID and Core.getMapName(dg.entranceMapID) or nil,
			dungeon = true,
			isRaid = dg.isRaid == true,
			minLvl = dg.minLvl,
			maxLvl = dg.maxLvl,
		}
	end
	local key = normDungeonName(title)
	for _, dg in ipairs(dungeons) do
		if key ~= "" and normDungeonName(dg.name) == key then return dungeonPlace(dg) end
	end
	if not PerfCache.zoneByName then
		local byName = {}
		for mid in pairs(CAPITAL_CONTINENT) do byName[Core.getMapName(mid):lower()] = mid end
		for _, cid in ipairs({ 1414, 1415 }) do
			for _, z in ipairs(Explore.getContinentZones(cid, ns.isForever) or {}) do
				byName[Core.getMapName(z[1]):lower()] = z[1]
			end
		end
		PerfCache.zoneByName = byName
	end
	local mid = PerfCache.zoneByName[title:lower()]
	if mid then return { mapID = mid, zoneName = Core.getMapName(mid) } end
	-- A dungeon the game's log calls by another name than Questie: found by its quests
	local first = quests and quests[1]
	for _, dg in ipairs(dungeons) do
		if first and dg.seenIds[first.id] then return dungeonPlace(dg) end
	end
	return nil
end

-- What the game calls a quest in the log: "elite", "dungeon", "raid", "pvp", or nil for a plain one
Special.QUEST_KINDS = { [1] = "elite", [41] = "pvp", [62] = "raid", [81] = "dungeon" }
function Core.getQuestKind(qid)
	local tagID = nil
	if C_QuestLog and C_QuestLog.GetQuestTagInfo then
		local ok, info = pcall(C_QuestLog.GetQuestTagInfo, qid)
		if ok and type(info) == "table" then tagID = info.tagID end
	elseif type(_G.GetQuestTagInfo) == "function" then
		local ok, id = pcall(_G.GetQuestTagInfo, qid)
		if ok then tagID = id end
	end
	if type(tagID) ~= "number" or ns.isSecret(tagID) then return nil end
	return Special.QUEST_KINDS[tagID]
end

-- What the game's log says under a finished quest: where to bring it ("Return to ...")
function Core.getQuestCompletionText(qid)
	local fn = _G.GetQuestLogCompletionText
	local idx = type(fn) == "function" and Core.getQuestLogIndex(qid)
	if not idx then return nil end
	local ok, text = pcall(fn, idx)
	return ok and type(text) == "string" and not ns.isSecret(text) and text ~= "" and text or nil
end

-- ---------------------------------------------------------------------------------------------
-- Active dungeon / raid quest summary while the player is inside an instance
-- (Classic Era & WoW Forever dungeons have no UiMap, so WorldMapFrame opens on Azeroth 947.)

local function findDungeonMetaFromData(nameAliases, entranceMapID, isRaid)
	if not ns.DUNGEONS then return nil, nil, isRaid, entranceMapID end
	local singleFallback = nil
	for mid, list in pairs(ns.DUNGEONS) do
		if type(list) == "table" then
			local visibleCount, singleMatch = 0, nil
			for i = 1, #list do
				local entry = list[i]
				if type(entry) == "table" and (not entry[7] or ns.isForever) then
					visibleCount = visibleCount + 1
					local raw = entry[3]
					if type(raw) == "string" and raw ~= "" then
						local fullKey = normDungeonName(raw)
						local stripKey = normDungeonName((raw:gsub("%b()", "")))
						local matched = nameAliases[fullKey] or (stripKey ~= "" and nameAliases[stripKey])
						if not matched then
							for inner in raw:gmatch("%(([^%)]+)%)") do
								local ik = normDungeonName(inner)
								if ik ~= "" and nameAliases[ik] then
									matched = true
									break
								end
							end
						end
						if matched then
							if fullKey ~= "" then nameAliases[fullKey] = true end
							if stripKey ~= "" then nameAliases[stripKey] = true end
							for inner in raw:gmatch("%(([^%)]+)%)") do
								local ik = normDungeonName(inner)
								if ik ~= "" then nameAliases[ik] = true end
							end
							return entry[4], entry[5], (entry[6] == true) or isRaid, entranceMapID or mid
						end
						if entranceMapID and mid == entranceMapID and ((entry[6] == true) == (isRaid == true)) then
							singleMatch = entry
						end
					end
				end
			end
			if entranceMapID and mid == entranceMapID and visibleCount == 1 and singleMatch then
				singleFallback = singleMatch
			end
		end
	end
	if singleFallback then
		return singleFallback[4], singleFallback[5], (singleFallback[6] == true) or isRaid, entranceMapID
	end
	return nil, nil, isRaid, entranceMapID
end

function Core.getCurrentInstanceInfo()
	local inInst, instType = false, nil
	if IsInInstance then
		local ok, flag, kind = pcall(IsInInstance)
		if ok and not ns.isSecret(flag) and flag then
			inInst = true
			if type(kind) == "string" and not ns.isSecret(kind) then instType = kind end
		end
	end
	if not inInst then return nil end
	if instType ~= "party" and instType ~= "raid" then return nil end

	local instName, instanceID = nil, nil
	if GetInstanceInfo then
		local ok, name, infoType, _, _, _, _, _, id = pcall(GetInstanceInfo)
		if ok then
			if type(name) == "string" and name ~= "" and not ns.isSecret(name) then instName = name end
			if type(infoType) == "string" and not ns.isSecret(infoType) and not instType then instType = infoType end
			if type(id) == "number" and id > 0 and not ns.isSecret(id) then instanceID = id end
		end
	end
	if not instName and GetRealZoneText then
		local ok, zn = pcall(GetRealZoneText)
		if ok and type(zn) == "string" and zn ~= "" and not ns.isSecret(zn) then instName = zn end
	end
	if not instName and GetZoneText then
		local ok, zn = pcall(GetZoneText)
		if ok and type(zn) == "string" and zn ~= "" and not ns.isSecret(zn) then instName = zn end
	end
	if not instName and not instanceID then return nil end

	local isRaid = (instType == "raid")
	local areaIds, areaIdSet = {}, {}
	local nameAliases = {}
	local function addAlias(s)
		local k = normDungeonName(s)
		if k ~= "" then nameAliases[k] = true end
	end
	local function addArea(aid)
		if type(aid) == "number" and aid > 0 and not areaIdSet[aid] then
			areaIdSet[aid] = true
			areaIds[#areaIds + 1] = aid
		end
	end

	addAlias(instName)
	if GetRealZoneText then
		local ok, rz = pcall(GetRealZoneText)
		if ok then addAlias(rz) end
	end

	local primaryAreaId = nil
	local entranceMapID = nil
	local displayName = instName

	local m = getQuestieModules()
	local ZDB = m and m.ZoneDB or nil
	if ZDB then
		local function resolveEntranceFromArea(aid)
			if entranceMapID or not aid then return end
			local entArea = nil
			if type(ZDB.GetDungeonLocation) == "function" then
				local okL, locs = pcall(ZDB.GetDungeonLocation, ZDB, aid)
				if okL and type(locs) == "table" and type(locs[1]) == "table" and type(locs[1][1]) == "number" then
					entArea = locs[1][1]
				end
			end
			if entArea and type(ZDB.GetUiMapIdByAreaId) == "function" then
				local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, entArea)
				if okM and type(mid) == "number" and mid > 0 then entranceMapID = mid end
			end
		end

		local function absorbDungeonEntry(dAreaId, entry)
			addArea(dAreaId)
			if type(entry) == "table" then
				if type(entry[1]) == "string" and entry[1] ~= "" then
					addAlias(entry[1])
					if not displayName then displayName = entry[1] end
				end
				if type(entry[2]) == "table" then
					for _, alt in ipairs(entry[2]) do addArea(alt) end
				end
				if not entranceMapID and type(entry[3]) == "number" and type(ZDB.GetUiMapIdByAreaId) == "function" then
					local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, entry[3])
					if okM and type(mid) == "number" and mid > 0 then entranceMapID = mid end
				end
			end
			if type(ZDB.GetLocalizedDungeonName) == "function" then
				local okN, locName = pcall(ZDB.GetLocalizedDungeonName, ZDB, dAreaId)
				if okN and type(locName) == "string" and locName ~= "" and not ns.isSecret(locName) then
					addAlias(locName)
					if not displayName then displayName = locName end
				end
			end
			if C_Map and C_Map.GetAreaInfo then
				local okA, areaName = pcall(C_Map.GetAreaInfo, dAreaId)
				if okA and type(areaName) == "string" and areaName ~= "" and not ns.isSecret(areaName) then
					addAlias(areaName)
					if not displayName then displayName = areaName end
				end
			end
			resolveEntranceFromArea(dAreaId)
		end

		if instanceID and type(ZDB.instanceIdToAreaId) == "table" then
			local aid = ZDB.instanceIdToAreaId[instanceID]
			if type(aid) == "number" and aid > 0 then
				primaryAreaId = aid
				addArea(aid)
				if C_Map and C_Map.GetAreaInfo then
					local okA, areaName = pcall(C_Map.GetAreaInfo, aid)
					if okA and type(areaName) == "string" and areaName ~= "" and not ns.isSecret(areaName) then
						addAlias(areaName)
						if not displayName then displayName = areaName end
					end
				end
			end
		end

		if type(ZDB.GetDungeons) == "function" then
			local okD, dungeons = pcall(ZDB.GetDungeons, ZDB)
			if okD and type(dungeons) == "table" then
				if primaryAreaId and dungeons[primaryAreaId] then
					absorbDungeonEntry(primaryAreaId, dungeons[primaryAreaId])
				end
				for dAreaId, entry in pairs(dungeons) do
					if type(dAreaId) == "number" then
						local matched = false
						if type(entry) == "table" and type(entry[1]) == "string" and nameAliases[normDungeonName(entry[1])] then
							matched = true
						elseif type(ZDB.GetLocalizedDungeonName) == "function" then
							local okN, locName = pcall(ZDB.GetLocalizedDungeonName, ZDB, dAreaId)
							if okN and nameAliases[normDungeonName(locName)] then matched = true end
						end
						if not matched and C_Map and C_Map.GetAreaInfo then
							local okA, areaName = pcall(C_Map.GetAreaInfo, dAreaId)
							if okA and nameAliases[normDungeonName(areaName)] then matched = true end
						end
						if matched then
							if not primaryAreaId then primaryAreaId = dAreaId end
							absorbDungeonEntry(dAreaId, entry)
						end
					end
				end
			end
		end
	end

	local minLvl, maxLvl, raidFlag, dataEntranceMap = findDungeonMetaFromData(nameAliases, entranceMapID, isRaid)
	if not entranceMapID and dataEntranceMap then entranceMapID = dataEntranceMap end
	if raidFlag then isRaid = true end
	table.sort(areaIds)

	displayName = displayName or (isRaid and L("Baskın", "Raid") or L("Zindan", "Dungeon"))
	return {
		key = tostring(instanceID or 0) .. ":" .. tostring(primaryAreaId or 0) .. ":" .. normDungeonName(displayName),
		instanceID = instanceID,
		name = displayName,
		isRaid = isRaid,
		primaryAreaId = primaryAreaId,
		areaIds = areaIds,
		areaIdSet = areaIdSet,
		nameAliases = nameAliases,
		entranceMapID = entranceMapID,
		minLvl = minLvl,
		maxLvl = maxLvl,
	}
end

local function entitySpawnsInAreaSet(ZDB, idList, queryFn, areaIdSet, maxIds)
	if type(idList) ~= "table" or not queryFn then return false end
	local limit = maxIds and math.min(#idList, maxIds) or #idList
	for i = 1, limit do
		local eid = idList[i]
		if type(eid) == "number" then
			local okSp, spawns = pcall(queryFn, eid, "spawns")
			if okSp and type(spawns) == "table" then
				for spawnArea in pairs(spawns) do
					if areaIdSet[spawnArea] then return true end
					local parent = Special.resolveParentArea(ZDB, spawnArea)
					if parent and areaIdSet[parent] then return true end
				end
			end
		end
	end
	return false
end

local function questTouchesInstanceAreas(m, qid, areaIdSet)
	if not m or not m.DB or not m.DB.QueryQuestSingle or not areaIdSet or next(areaIdSet) == nil then
		return false
	end
	local QDB, ZDB = m.DB, m.ZoneDB
	local okZ, zos = pcall(QDB.QueryQuestSingle, qid, "zoneOrSort")
	if okZ and type(zos) == "number" and zos > 0 then
		if areaIdSet[zos] then return true end
		local parent = Special.resolveParentArea(ZDB, zos)
		if parent and areaIdSet[parent] then return true end
	end

	local okO, objs = pcall(QDB.QueryQuestSingle, qid, "objectives")
	if okO and type(objs) == "table" then
		if type(objs[1]) == "table" and QDB.QueryNPCSingle then
			local ids = {}
			for _, e in pairs(objs[1]) do if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end end
			if entitySpawnsInAreaSet(ZDB, ids, QDB.QueryNPCSingle, areaIdSet) then return true end
		end
		if type(objs[2]) == "table" and QDB.QueryObjectSingle then
			local ids = {}
			for _, e in pairs(objs[2]) do if type(e) == "table" and type(e[1]) == "number" then ids[#ids + 1] = e[1] end end
			if entitySpawnsInAreaSet(ZDB, ids, QDB.QueryObjectSingle, areaIdSet) then return true end
		end
		if type(objs[3]) == "table" and QDB.QueryItemSingle then
			for _, e in pairs(objs[3]) do
				if type(e) == "table" and type(e[1]) == "number" then
					local itemId = e[1]
					local okC, cls = pcall(QDB.QueryItemSingle, itemId, "class")
					local isQuestItem = okC and cls == 12
					local okN, npcDrops = pcall(QDB.QueryItemSingle, itemId, "npcDrops")
					if okN and type(npcDrops) == "table" and #npcDrops > 0 and (isQuestItem or #npcDrops <= 20) and QDB.QueryNPCSingle then
						if entitySpawnsInAreaSet(ZDB, npcDrops, QDB.QueryNPCSingle, areaIdSet, isQuestItem and 80 or 20) then return true end
					end
					local okOb, objDrops = pcall(QDB.QueryItemSingle, itemId, "objectDrops")
					if okOb and type(objDrops) == "table" and #objDrops > 0 and (isQuestItem or #objDrops <= 20) and QDB.QueryObjectSingle then
						if entitySpawnsInAreaSet(ZDB, objDrops, QDB.QueryObjectSingle, areaIdSet, isQuestItem and 80 or 20) then return true end
					end
				end
			end
		end
		if type(objs[5]) == "table" and QDB.QueryNPCSingle then
			for _, e in pairs(objs[5]) do
				if type(e) == "table" and type(e[1]) == "table" then
					if entitySpawnsInAreaSet(ZDB, e[1], QDB.QueryNPCSingle, areaIdSet) then return true end
				end
			end
		end
	end

	local okT, trig = pcall(QDB.QueryQuestSingle, qid, "triggerEnd")
	if okT and type(trig) == "table" and type(trig[2]) == "table" then
		for zAid in pairs(trig[2]) do
			if areaIdSet[zAid] then return true end
			local parent = Special.resolveParentArea(ZDB, zAid)
			if parent and areaIdSet[parent] then return true end
		end
	end

	local okF, finBy = pcall(QDB.QueryQuestSingle, qid, "finishedBy")
	if okF and type(finBy) == "table" then
		if type(finBy[1]) == "table" and QDB.QueryNPCSingle and entitySpawnsInAreaSet(ZDB, finBy[1], QDB.QueryNPCSingle, areaIdSet) then
			return true
		end
		if type(finBy[2]) == "table" and QDB.QueryObjectSingle and entitySpawnsInAreaSet(ZDB, finBy[2], QDB.QueryObjectSingle, areaIdSet) then
			return true
		end
	end
	return false
end

local function scanActiveInstanceQuests(m, inst, addedIds)
	local out = {}
	local curHeader = nil
	local function consider(qid, title, level)
		if type(qid) ~= "number" or qid <= 0 or addedIds[qid] then return end
		-- Skip Crafting/Profession/Class quests (already displayed in Special categories)
		if m and m.DB and m.DB.QueryQuestSingle then
			local okZ, zos = pcall(m.DB.QueryQuestSingle, qid, "zoneOrSort")
			if okZ and zos and Special.CATS[zos] then return end
		end
		if curHeader and Special.matchHeaderName(curHeader) then return end

		local matched = false
		if curHeader and inst.nameAliases[normDungeonName(curHeader)] then
			matched = true
		elseif questTouchesInstanceAreas(m, qid, inst.areaIdSet) then
			matched = true
		end
		if matched then
			addedIds[qid] = true
			out[#out + 1] = {
				qid = qid,
				logTitle = (type(title) == "string" and not ns.isSecret(title) and title ~= "") and title or nil,
				logLevel = (type(level) == "number" and not ns.isSecret(level) and level > 0) and level or nil,
			}
		end
	end

	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local okN, numEntries = pcall(C_QuestLog.GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) then
			for i = 1, numEntries do
				local okI, info = pcall(C_QuestLog.GetInfo, i)
				if okI and type(info) == "table" then
					if info.isHeader then
						curHeader = (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil
					elseif info.questID and Special.isListedInLog(info) then
						consider(info.questID, info.title, info.level)
					end
				end
			end
			return out
		end
	end
	if GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, numEntries = pcall(GetNumQuestLogEntries)
		if okN and type(numEntries) == "number" and not ns.isSecret(numEntries) then
			for i = 1, numEntries do
				local okT, title, level, _, isHeader, _, _, _, qid = pcall(GetQuestLogTitle, i)
				if okT then
					if isHeader then
						curHeader = (type(title) == "string" and not ns.isSecret(title)) and title or nil
					elseif qid then
						consider(qid, title, level)
					end
				end
			end
		end
	end
	return out
end

function Core.getInstanceQuestSummary(inst)
	inst = inst or Core.getCurrentInstanceInfo()
	if not inst then return nil end

	local cacheKey = "inst:" .. inst.key
	local cached = questCache[cacheKey]
	if cached ~= nil then
		return cached or nil
	end

	local m = getQuestieModules()
	local groups = {}
	if m and m.Journey and m.Journey.zoneMap then
		for i = 1, #inst.areaIds do
			local dq = m.Journey.zoneMap[inst.areaIds[i]]
			if type(dq) == "table" then
				groups[#groups + 1] = { quests = dq, dungeon = inst.name }
			end
		end
	end

	local completed, available, active, locked = 0, 0, 0, 0
	local missing, added = {}, {}
	if m and #groups > 0 then
		completed, available, active, locked, missing, added = collectGroupsQuestSummary(m, groups, inst.isRaid)
	end

	local extraActive = scanActiveInstanceQuests(m, inst, added)
	for i = 1, #extraActive do
		Core.breathe()
		local e = extraActive[i]
		active = active + 1
		missing[#missing + 1] = buildMissingQuestRecord(m, e.qid, "active", 2, inst.name, e.logTitle, e.logLevel, inst.isRaid)
	end

	local total = completed + available + active + locked
	if total == 0 then
		questCache[cacheKey] = false
		return nil
	end

	table.sort(missing, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end)

	local summary = {
		isInstance = true,
		instanceID = inst.instanceID,
		instanceName = inst.name,
		isRaid = inst.isRaid,
		entranceMapID = inst.entranceMapID,
		minLvl = inst.minLvl,
		maxLvl = inst.maxLvl,
		fromLogOnly = (m == nil or #groups == 0),
		completed = completed,
		available = available,
		active = active,
		locked = locked,
		remaining = available + active + locked,
		total = total,
		percent = math.floor((completed / total) * 100 + 0.5),
		missing = missing,
	}
	questCache[cacheKey] = summary
	return summary
end

-- ---------------------------------------------------------------------------------------------
-- Quest chain analysis & giver/finisher resolution (used by Quest Details & right-click menu)

-- How the player stands with a quest: "done", "active" (in the log), "available", "locked" (another quest comes first),
-- "level" or "reputation" (too low for it), or nil when it is none of theirs: the other faction's, another class's,
-- a repeatable or event quest, or one that is not in the game
function Special.questStatus(m, qid)
	local memo = PerfCache.questStatus[qid]
	if memo ~= nil then return memo or nil end
	local QDB = m.DB
	local DS = QDB.DoableStates
	local hidden = m.Corrections and m.Corrections.hiddenQuests
	local hideOnMap = m.Blacklist and m.Blacklist.HIDE_ON_MAP
	local status = nil
	if isQuestOnLogAPI(qid) then
		status = "active"
	elseif isQuestCompletedAPI(qid) then
		status = "done"
	elseif not (QDB.QuestPointers and not QDB.QuestPointers[qid])
		and not (hidden and hidden[qid] and hidden[qid] ~= hideOnMap)
		and not (m.Event and m.Event.IsEventQuest and m.Event.IsEventQuest(qid))
		and not (QDB.IsRepeatable and QDB.IsRepeatable(qid))
		and not (QDB.IsDailyQuest and QDB.IsDailyQuest(qid))
		and not (QDB.IsWeeklyQuest and QDB.IsWeeklyQuest(qid))
		and not Special.isForOthers(m, qid) then
		local state = questDoableState(QDB, qid)
		if state == nil then
			status = nil
		elseif state == DS.AVAILABLE or state == DS.PARENT_ACTIVE then
			status = "available"
		elseif state == DS.COMPLETED or state == DS.NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED
			or state == DS.EXCLUSIVE_COMPLETED or state == DS.BREADCRUMB_FOLLOWUP then
			status = "done"
		elseif state == DS.NO_PREQUESTSINGLE or state == DS.NO_PREQUESTGROUP or state == DS.PARENT_INACTIVE
			or state == DS.ENABLING_QUEST_MISSING then
			status = "locked"
		elseif state == DS.LEVEL_TOO_LOW then
			status = "level"
		elseif state == DS.MISSING_REPUTATION then
			status = "reputation"
		end
	end
	PerfCache.questStatus[qid] = status or false
	return status
end

-- Returns ALL prerequisite groups for a quest (supports quests having BOTH preQuestSingle AND preQuestGroup,
-- plus parentQuest / availableStartingWith fallback).
function Special.getPreGroups(QDB, qid)
	local groups = {}
	local okS, preS = pcall(QDB.QueryQuestSingle, qid, "preQuestSingle")
	if okS and type(preS) == "table" and #preS > 0 then
		groups[#groups + 1] = { ids = preS, mode = "one" }
	end
	local okG, preG = pcall(QDB.QueryQuestSingle, qid, "preQuestGroup")
	if okG and type(preG) == "table" and #preG > 0 then
		groups[#groups + 1] = { ids = preG, mode = "all" }
	end
	if #groups == 0 then
		for _, field in ipairs({ "parentQuest", "availableStartingWith" }) do
			local okP, p = pcall(QDB.QueryQuestSingle, qid, field)
			if okP and type(p) == "number" and p > 0 then
				groups[#groups + 1] = { ids = { p }, mode = "one" }
				break
			end
		end
	end
	return groups
end

-- Shallow chain depth estimator so OR-branches ("one") pick the shortest actionable path instead of an arbitrary long one.
function Special.estimateChainDepth(m, qid, depth, memo, visiting)
	if depth > 12 then return 12 end
	if memo[qid] ~= nil then return memo[qid] end
	if visiting[qid] then return 12 end
	local st = Special.questStatus(m, qid)
	if not st then return 20 end
	if st == "done" then memo[qid] = 0; return 0 end
	if st == "active" or st == "available" then memo[qid] = 1; return 1 end
	visiting[qid] = true
	local groups = Special.getPreGroups(m.DB, qid)
	local total = 1
	for _, g in ipairs(groups) do
		if g.mode == "one" then
			local best = nil
			for _, raw in ipairs(g.ids) do
				local p = type(raw) == "number" and math.abs(raw) or 0
				if p > 0 then
					local pst = Special.questStatus(m, p)
					if pst == "done" then best = 0; break end
					if pst then
						local d = Special.estimateChainDepth(m, p, depth + 1, memo, visiting)
						if not best or d < best then best = d end
					end
				end
			end
			total = total + (best or 0)
		else
			for _, raw in ipairs(g.ids) do
				local p = type(raw) == "number" and math.abs(raw) or 0
				if p > 0 then
					local pst = Special.questStatus(m, p)
					if pst and pst ~= "done" then
						total = total + Special.estimateChainDepth(m, p, depth + 1, memo, visiting)
					end
				end
			end
		end
	end
	visiting[qid] = nil
	memo[qid] = total
	return total
end

-- Full chain analysis for a quest:
--   steps          = remaining prerequisites in execution order: { { id, status }, ... }
--   completedSteps = already-completed prerequisites in execution order: { { id, name, level }, ... }
--   completedCount = #completedSteps
--   totalSteps     = completedCount + #steps + 1 (counting questId itself as the final step)
function Special.analyzeQuestChain(m, questId)
	local steps, completedSteps = {}, {}
	local seenStep, seenDone = { [questId] = true }, { [questId] = true }
	local depthMemo = {}

	local function walkDone(qid, depth)
		if depth > 40 then return end
		local groups = Special.getPreGroups(m.DB, qid)
		for _, g in ipairs(groups) do
			for _, raw in ipairs(g.ids) do
				local p = type(raw) == "number" and math.abs(raw) or 0
				if p > 0 and not seenDone[p] and Special.questStatus(m, p) == "done" then
					seenDone[p] = true
					walkDone(p, depth + 1)
					local pn, pl = queryQuestNameAndLevel(m.DB, p)
					completedSteps[#completedSteps + 1] = { id = p, name = pn, level = pl }
					if g.mode == "one" then break end
				end
			end
		end
	end

	local function rankCandidate(t)
		if t.status == "active" then return 0 end
		if t.status == "available" then
			local okS, by = pcall(m.DB.QueryQuestSingle, t.id, "startedBy")
			local itemOnly = okS and type(by) == "table"
				and (type(by[1]) ~= "table" or #by[1] == 0)
				and (type(by[2]) ~= "table" or #by[2] == 0)
				and type(by[3]) == "table" and #by[3] > 0
			return itemOnly and 120 or 100
		end
		if t.status == "locked" then
			return 200 + Special.estimateChainDepth(m, t.id, 1, depthMemo, {}) * 5
		end
		if t.status == "level" then return 400 end
		return 500
	end

	local function visit(qid, depth)
		if depth > 40 then return end
		local groups = Special.getPreGroups(m.DB, qid)
		for _, g in ipairs(groups) do
			local todo, satisfiedBy = {}, nil
			for _, raw in ipairs(g.ids) do
				local p = type(raw) == "number" and math.abs(raw) or 0 -- Questie marks some with a minus
				local st = p > 0 and Special.questStatus(m, p) or nil
				if g.mode == "one" and st == "done" then
					satisfiedBy = p
					break
				end
				if st == "done" then
					if not seenDone[p] then
						seenDone[p] = true
						walkDone(p, depth + 1)
						local pn, pl = queryQuestNameAndLevel(m.DB, p)
						completedSteps[#completedSteps + 1] = { id = p, name = pn, level = pl }
					end
				elseif st then
					todo[#todo + 1] = { id = p, status = st }
				end
			end
			if satisfiedBy then
				if not seenDone[satisfiedBy] then
					seenDone[satisfiedBy] = true
					walkDone(satisfiedBy, depth + 1)
					local pn, pl = queryQuestNameAndLevel(m.DB, satisfiedBy)
					completedSteps[#completedSteps + 1] = { id = satisfiedBy, name = pn, level = pl }
				end
			else
				if g.mode == "one" and #todo > 1 then
					local best, bestScore = todo[1], rankCandidate(todo[1])
					for i = 2, #todo do
						local sc = rankCandidate(todo[i])
						if sc < bestScore then best, bestScore = todo[i], sc end
					end
					todo = { best }
				end
				for _, t in ipairs(todo) do
					if not seenStep[t.id] then
						seenStep[t.id] = true
						if t.status == "active" or t.status == "available" then
							walkDone(t.id, depth + 1)
						else
							visit(t.id, depth + 1)
						end
						steps[#steps + 1] = t
					end
				end
			end
		end
	end

	local selfSt = Special.questStatus(m, questId)
	if selfSt == "locked" or selfSt == "level" or selfSt == "reputation" then
		visit(questId, 1)
	else
		walkDone(questId, 1)
	end
	return {
		steps = steps,
		completedSteps = completedSteps,
		completedCount = #completedSteps,
		totalSteps = #completedSteps + #steps + 1,
	}
end

-- Resolves where a quest-starting item drops (mob, boss, chest/object, or vendor), outdoor OR inside a dungeon.
function Special.resolveItemSource(m, itemId, preferredMapID)
	local QDB, ZDB = m and m.DB, m and m.ZoneDB
	if not QDB or not QDB.QueryItemSingle or type(itemId) ~= "number" or itemId <= 0 then return nil, nil end
	local okN, itemName = pcall(QDB.QueryItemSingle, itemId, "name")
	itemName = (okN and type(itemName) == "string" and itemName ~= "") and itemName or nil

	local prefArea = nil
	if preferredMapID and ZDB and type(ZDB.GetAreaIdByUiMapId) == "function" then
		local okP, aid = pcall(ZDB.GetAreaIdByUiMapId, ZDB, preferredMapID)
		if okP then prefArea = aid end
	end

	local function findSource(idList, queryFn, kind)
		if type(idList) ~= "table" or #idList == 0 or not queryFn then return nil end
		local limit = math.min(#idList, 40)
		local outdoorFallback, insideFallback = nil, nil
		for i = 1, limit do
			local eid = idList[i]
			if type(eid) == "number" then
				local okSp, spawns = pcall(queryFn, eid, "spawns")
				local okNm, ename = pcall(queryFn, eid, "name")
				local srcName = (okNm and type(ename) == "string" and ename ~= "") and ename or nil
				if okSp and type(spawns) == "table" then
					if prefArea and type(spawns[prefArea]) == "table" and spawns[prefArea][1] then
						local c = spawns[prefArea][1]
						if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
							return {
								mapID = preferredMapID, nx = c[1] / 100, ny = c[2] / 100,
								giverName = srcName, giverKind = kind, giverId = eid,
								starterItem = itemName, starterItemId = itemId,
							}
						end
					end
					for zId, coords in pairs(spawns) do
						if not outdoorFallback and type(coords) == "table" and coords[1] then
							local c = coords[1]
							if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
								local resolved = Special.resolveParentArea(ZDB, zId)
								local okM, uMap = false, nil
								if ZDB and type(ZDB.GetUiMapIdByAreaId) == "function" then
									okM, uMap = pcall(ZDB.GetUiMapIdByAreaId, ZDB, resolved)
								end
								if okM and type(uMap) == "number" then
									outdoorFallback = {
										mapID = uMap, nx = c[1] / 100, ny = c[2] / 100,
										giverName = srcName, giverKind = kind, giverId = eid,
										starterItem = itemName, starterItemId = itemId,
									}
								end
							end
						end
						if not insideFallback and ZDB and type(ZDB.GetDungeonLocation) == "function" then
							local okL, locs = pcall(ZDB.GetDungeonLocation, ZDB, zId)
							local at = okL and type(locs) == "table" and locs[1]
							local okM, mid = false, nil
							if at and type(ZDB.GetUiMapIdByAreaId) == "function" then
								okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, at[1])
							end
							if at and okM and type(mid) == "number" and type(at[2]) == "number" and type(at[3]) == "number" then
								insideFallback = {
									mapID = mid, nx = at[2] / 100, ny = at[3] / 100, inside = true,
									giverName = srcName, giverKind = kind, giverId = eid,
									starterItem = itemName, starterItemId = itemId,
								}
							end
						end
					end
				end
			end
		end
		return outdoorFallback or insideFallback
	end

	local okNd, npcDrops = pcall(QDB.QueryItemSingle, itemId, "npcDrops")
	if okNd and type(npcDrops) == "table" and #npcDrops > 0 then
		local loc = findSource(npcDrops, QDB.QueryNPCSingle, "ItemDrop")
		if loc then return loc, itemName end
	end
	local okOd, objDrops = pcall(QDB.QueryItemSingle, itemId, "objectDrops")
	if okOd and type(objDrops) == "table" and #objDrops > 0 then
		local loc = findSource(objDrops, QDB.QueryObjectSingle, "ItemObject")
		if loc then return loc, itemName end
	end
	local okV, vendors = pcall(QDB.QueryItemSingle, itemId, "vendors")
	if okV and type(vendors) == "table" and #vendors > 0 then
		local loc = findSource(vendors, QDB.QueryNPCSingle, "ItemVendor")
		if loc then return loc, itemName end
	end
	return nil, itemName
end

-- Resolves an entity location (NPC or Object) inside a dungeon, returning entrance coordinates with inside=true.
function Special.resolveInsideEntityLocation(m, questId, fieldName)
	local QDB, ZDB = m.DB, m.ZoneDB
	if not QDB or not ZDB or type(ZDB.GetDungeonLocation) ~= "function" then return nil end
	local okS, by = pcall(QDB.QueryQuestSingle, questId, fieldName)
	if not okS or type(by) ~= "table" then return nil end
	for group, query in ipairs({ QDB.QueryNPCSingle or false, QDB.QueryObjectSingle or false }) do
		for _, eid in ipairs(query and type(by[group]) == "table" and by[group] or {}) do
			local okSp, spawns = pcall(query, eid, "spawns")
			for aid in pairs(okSp and type(spawns) == "table" and spawns or {}) do
				local okL, locs = pcall(ZDB.GetDungeonLocation, ZDB, aid)
				local at = okL and type(locs) == "table" and locs[1]
				local okM, mid = false, nil
				if at and type(ZDB.GetUiMapIdByAreaId) == "function" then
					okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, at[1])
				end
				if at and okM and type(mid) == "number" and type(at[2]) == "number" and type(at[3]) == "number" then
					local okN, name = pcall(query, eid, "name")
					return {
						mapID = mid, nx = at[2] / 100, ny = at[3] / 100, inside = true,
						giverName = okN and type(name) == "string" and name or nil,
						giverKind = group == 1 and "NPC" or "Object", giverId = eid,
					}
				end
			end
		end
	end
	return nil
end

-- Who gives a quest and where: outdoor NPC/Object, inside-dungeon NPC/Object (entrance with inside=true), or
-- starter-item drop mob/object/vendor (returns loc + itemName, or nil + itemName when no drop spawn exists).
function Core.getQuestGiver(questId, preferredMapID)
	local loc = Core.resolveQuestStartLocation(questId, preferredMapID)
	if loc then return loc end
	local m = getQuestieModules()
	if not m or not questId then return nil end
	local insideLoc = Special.resolveInsideEntityLocation(m, questId, "startedBy")
	if insideLoc then return insideLoc end
	local okS, by = pcall(m.DB.QueryQuestSingle, questId, "startedBy")
	if okS and type(by) == "table" and type(by[3]) == "table" and type(by[3][1]) == "number" then
		return Special.resolveItemSource(m, by[3][1], preferredMapID)
	end
	return nil
end

-- Where a quest is turned in: outdoor NPC/Object, or inside-dungeon NPC/Object (entrance with inside=true).
function Core.getQuestFinisher(questId, preferredMapID)
	local loc = Core.resolveQuestFinishLocation(questId, preferredMapID)
	if loc then return loc end
	local m = getQuestieModules()
	if not m or not questId then return nil end
	return Special.resolveInsideEntityLocation(m, questId, "finishedBy")
end

-- Detailed chain, reward, and (when includeFull=true) description + starter/finisher + full roadmap info for a quest
function Core.getQuestDetails(questId, preferredMapID, includeFull)
	local m = getQuestieModules()
	if not m or not questId then return nil end
	local QDB = m.DB
	local hidden = m.Corrections and m.Corrections.hiddenQuests
	local qName, qLevel = queryQuestNameAndLevel(QDB, questId)

	local preList, preMode = getQuestPreIDs(QDB, questId)
	local preQuests = {}
	if preList then
		for i = 1, #preList do
			local pid = preList[i]
			if type(pid) == "number" and pid > 0 and not (#preList > 1 and Special.isForOthers(m, pid)) then
				local pn, pl = queryQuestNameAndLevel(QDB, pid)
				preQuests[#preQuests + 1] = {
					id = pid,
					name = pn,
					level = pl,
					done = isQuestCompletedAPI(pid),
					active = isQuestOnLogAPI(pid),
				}
			end
		end
	end

	-- Walk forward along the chain (cycle-guarded, max 8 steps)
	local nextChain = {}
	local visited = { [questId] = true }
	local curNext = getQuestNextID(QDB, questId)
	local steps = 0
	while curNext > 0 and not visited[curNext] and steps < 8 do
		if hidden and hidden[curNext] then break end
		visited[curNext] = true
		local nn, nl = queryQuestNameAndLevel(QDB, curNext)
		nextChain[#nextChain + 1] = { id = curNext, name = nn, level = nl }
		curNext = getQuestNextID(QDB, curNext)
		steps = steps + 1
	end

	-- Full chain analysis & chainRoot starter for locked quests
	local chainInfo = Special.analyzeQuestChain(m, questId)
	local chainRoot = nil
	if #preQuests > 0 or #chainInfo.steps > 0 then
		local first = chainInfo.steps[1]
		local walkId = first and first.id or questId
		if walkId == questId and #preQuests > 0 then
			local backVis = { [questId] = true }
			for _ = 1, 8 do
				local pIds = getQuestPreIDs(QDB, walkId)
				local pick = nil
				if pIds then
					for i = 1, #pIds do
						local pid = pIds[i]
						if type(pid) == "number" and pid > 0 and not backVis[pid] and not isQuestCompletedAPI(pid) then
							pick = pid
							break
						end
					end
				end
				if not pick then break end
				backVis[pick] = true
				walkId = pick
			end
		end
		if walkId ~= questId then
			local rn, rl = queryQuestNameAndLevel(QDB, walkId)
			local rLoc, rItem = nil, nil
			if first and first.status == "active" then
				rLoc = Core.resolveActiveQuestNavTarget(walkId, preferredMapID)
			else
				rLoc, rItem = Core.getQuestGiver(walkId, preferredMapID)
			end
			chainRoot = {
				id = walkId,
				name = rn,
				level = rl,
				status = first and first.status or nil,
				stepNo = chainInfo.completedCount + 1,
				stepTotal = chainInfo.totalSteps,
				loc = rLoc,
				starterItem = rItem,
			}
		end
	end

	local xp, money, repText = queryQuestRewardsCompact(m, questId)

	-- Item rewards from Blizzard Quest Log when quest is active in player's log
	local items = {}
	if isQuestOnLogAPI(questId) and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local okIdx, qIdx = pcall(C_QuestLog.GetLogIndexForQuestID, questId)
		if okIdx and type(qIdx) == "number" and qIdx > 0 then
			if GetNumQuestLogRewards and GetQuestLogRewardInfo then
				local okN, nRew = pcall(GetNumQuestLogRewards, questId)
				if okN and type(nRew) == "number" then
					for i = 1, math.min(nRew, 4) do
						local okI, iname, tex, count, quality = pcall(GetQuestLogRewardInfo, i, questId)
						if okI and iname then
							items[#items + 1] = { name = iname, icon = tex, count = count or 1, quality = quality or 1, isChoice = false }
						end
					end
				end
			end
			if GetNumQuestLogChoices and GetQuestLogChoiceInfo then
				local okC, nCh = pcall(GetNumQuestLogChoices, questId)
				if okC and type(nCh) == "number" then
					for i = 1, math.min(nCh, 4) do
						local okI, iname, tex, count, quality = pcall(GetQuestLogChoiceInfo, i, questId)
						if okI and iname then
							items[#items + 1] = { name = iname, icon = tex, count = count or 1, quality = quality or 1, isChoice = true }
						end
					end
				end
			end
		end
	end

	local reqLevel, objLines, startLoc, starterItem, finishLoc, fullChain = nil, nil, nil, nil, nil, nil
	if includeFull then
		local okR, rl = pcall(QDB.QueryQuestSingle, questId, "requiredLevel")
		if okR and type(rl) == "number" and rl > 0 then reqLevel = rl end
		local okO, ot = pcall(QDB.QueryQuestSingle, questId, "objectivesText")
		if okO and type(ot) == "table" and #ot > 0 then
			objLines = {}
			for i = 1, #ot do
				if type(ot[i]) == "string" and ot[i] ~= "" then
					objLines[#objLines + 1] = ot[i]
				end
			end
		elseif okO and type(ot) == "string" and ot ~= "" then
			objLines = { ot }
		end
		startLoc, starterItem = Core.getQuestGiver(questId, preferredMapID)
		finishLoc = Core.getQuestFinisher(questId, preferredMapID)

		-- Ordered full chain roadmap (completed earlier steps -> remaining pre-quests -> current quest -> follow-ups)
		if chainInfo.totalSteps > 1 or #nextChain > 0 then
			fullChain = {}
			local num = 0
			for _, cs in ipairs(chainInfo.completedSteps) do
				num = num + 1
				fullChain[#fullChain + 1] = { id = cs.id, name = cs.name, level = cs.level, stepNo = num, state = "done" }
			end
			for _, st in ipairs(chainInfo.steps) do
				num = num + 1
				local sn, sl = queryQuestNameAndLevel(QDB, st.id)
				local sLoc = Core.getQuestGiver(st.id, preferredMapID)
				fullChain[#fullChain + 1] = {
					id = st.id, name = sn, level = sl, stepNo = num,
					state = st.status, loc = sLoc,
					isStarter = (st.status == "available" or st.status == "active") and num == chainInfo.completedCount + 1,
				}
			end
			num = num + 1
			fullChain[#fullChain + 1] = {
				id = questId, name = qName, level = qLevel, stepNo = num,
				state = isQuestCompletedAPI(questId) and "done" or (isQuestOnLogAPI(questId) and "active" or "current"),
				isCurrent = true,
			}
			for _, nq in ipairs(nextChain) do
				num = num + 1
				fullChain[#fullChain + 1] = {
					id = nq.id, name = nq.name, level = nq.level, stepNo = num,
					state = isQuestCompletedAPI(nq.id) and "done" or (isQuestOnLogAPI(nq.id) and "active" or "next"),
				}
			end
		end
	end

	return {
		id = questId,
		name = qName,
		level = qLevel,
		requiredLevel = reqLevel,
		objectivesText = objLines,
		done = isQuestCompletedAPI(questId),
		active = isQuestOnLogAPI(questId),
		preMode = preMode,
		preQuests = preQuests,
		nextChain = nextChain,
		chainRoot = chainRoot,
		chainDone = chainInfo.completedCount,
		chainTotal = chainInfo.totalSteps,
		fullChain = fullChain,
		xp = xp,
		money = money,
		repText = repText,
		items = items,
		startLoc = startLoc,
		starterItem = starterItem,
		finishLoc = finishLoc,
	}
end

function Core.isQuestInLog(qid)
	return isQuestOnLogAPI(qid)
end

-- The objectives of a quest in the Quest Log, as the game reports them: { text, done, have, need } each
-- ("0/4 Thick Leather", false, 0, 4). nil for a quest that is not in the log.
function Core.getQuestObjectives(qid)
	if type(qid) ~= "number" or not isQuestOnLogAPI(qid) then return nil end
	local out = {}
	local function add(text, done, have, need)
		if type(text) ~= "string" or ns.isSecret(text) or text == "" then return end
		if ns.isSecret(have) or type(have) ~= "number" then have = nil end
		if ns.isSecret(need) or type(need) ~= "number" then need = nil end
		if ns.isSecret(done) then done = nil end
		out[#out + 1] = { text = text, done = done and true or false, have = have, need = need }
	end
	if C_QuestLog and C_QuestLog.GetQuestObjectives then
		local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
		if ok and type(objs) == "table" then
			for _, o in ipairs(objs) do
				if type(o) == "table" then add(o.text, o.finished, o.numFulfilled, o.numRequired) end
			end
			return out
		end
	end
	if GetQuestObjectiveInfo then
		local count = 10
		if C_QuestLog and C_QuestLog.GetNumQuestObjectives then
			local okN, n = pcall(C_QuestLog.GetNumQuestObjectives, qid)
			if okN and type(n) == "number" and not ns.isSecret(n) then count = n end
		end
		for i = 1, count do
			local ok, text, _, finished, have, need = pcall(GetQuestObjectiveInfo, qid, i, false)
			if not ok or text == nil then break end
			add(text, finished, have, need)
		end
	end
	return out
end

-- What the game's Quest Log says about a quest the player has: its short text and its story. Not on Classic Era, whose
-- function only knows the quest selected there; quests in the log open in the game's own log there.
function Core.getQuestLogText(questId)
	if ns.isClassicEra or type(_G.GetQuestLogQuestText) ~= "function" then return nil end
	local idx = Core.getQuestLogIndex(questId)
	if not idx then return nil end
	local function text(v) return type(v) == "string" and not ns.isSecret(v) and v ~= "" and v or nil end
	local function read(...)
		local ok, story, goal = pcall(_G.GetQuestLogQuestText, ...)
		if not ok then return nil end
		return text(goal), text(story)
	end
	local goal, story = read(idx)
	-- Should the game not heed the number, it gives the words of the quest selected in its log: better none than those
	local okSel, selected = pcall(C_QuestLog.GetSelectedQuest or function() return questId end)
	if okSel and not ns.isSecret(selected) and selected ~= questId then
		local otherGoal, otherStory = read()
		if (goal or story) and goal == otherGoal and story == otherStory then return nil end
	end
	return goal, story
end

-- The objective summary Questie has for a quest that is not in the log yet ("Bring 10 ... to ..."): a list of lines
function Core.getQuestObjectivesText(qid)
	local m = getQuestieModules()
	if not m or type(qid) ~= "number" then return nil end
	local ok, ot = pcall(m.DB.QueryQuestSingle, qid, "objectivesText")
	if not ok then return nil end
	if type(ot) == "string" and ot ~= "" then return { ot } end
	if type(ot) ~= "table" then return nil end
	local lines = {}
	for i = 1, #ot do
		if type(ot[i]) == "string" and ot[i] ~= "" then lines[#lines + 1] = ot[i] end
	end
	return #lines > 0 and lines or nil
end

-- A quest's title: the game's own, else Questie's
function Core.getQuestTitle(qid)
	if type(qid) ~= "number" then return nil end
	if C_QuestLog and C_QuestLog.GetTitleForQuestID then
		local ok, t = pcall(C_QuestLog.GetTitleForQuestID, qid)
		if ok and type(t) == "string" and t ~= "" and not ns.isSecret(t) then return t end
	end
	local m = getQuestieModules()
	if m then
		local name = queryQuestNameAndLevel(m.DB, qid)
		if type(name) == "string" and name ~= "" then return name end
	end
	return nil
end

-- The quest and title at a Quest Log index (Classic Era pairs its timers with log indexes)
local function questAtLogIndex(idx)
	if C_QuestLog and C_QuestLog.GetInfo then
		local ok, info = pcall(C_QuestLog.GetInfo, idx)
		if ok and type(info) == "table" and type(info.questID) == "number" and not ns.isSecret(info.questID) then
			return info.questID, (type(info.title) == "string" and not ns.isSecret(info.title)) and info.title or nil
		end
	end
	if GetQuestLogTitle then
		local ok, title, _, _, _, _, _, _, qid = pcall(GetQuestLogTitle, idx)
		if ok and type(qid) == "number" and not ns.isSecret(qid) then
			return qid, (type(title) == "string" and not ns.isSecret(title)) and title or nil
		end
	end
	return nil
end

-- Timer test mode (/nf sure): made-up quest timers on the first two quests of the Quest Log (or on two test quests
-- when it has fewer), 1:30 and 45:00, so the countdown in the list, its tooltip line and the timer window can be seen
-- without a timed quest. The short one turns red in its last minute and runs out; the test ends when both have.
-- Session only, nothing saved.
Core.timerTest = nil

local function testQuestTimers()
	local tt = Core.timerTest
	if not tt then return nil end
	local now = GetTime and GetTime() or 0
	local out = {}
	for _, e in ipairs(tt.list) do
		local secs = math.floor(e.total - (now - tt.started))
		if secs > 0 then out[#out + 1] = { id = e.id, secs = secs, name = e.name } end
	end
	if #out == 0 then
		Core.timerTest = nil
		Core.print(L("Süre testi bitti.", "Timer test finished."))
	end
	return out
end

function Core.toggleTimerTest()
	if Core.timerTest then
		Core.timerTest = nil
		Core.print(L("Süre testi kapandı.", "Timer test off."))
	else
		local n = 0
		local getNum = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) or GetNumQuestLogEntries
		if getNum then
			local ok, num = pcall(getNum)
			if ok and type(num) == "number" and not ns.isSecret(num) then n = num end
		end
		local picks = {}
		for idx = 1, n do
			if #picks >= 2 then break end
			local id, title = questAtLogIndex(idx)
			if id and id > 0 then picks[#picks + 1] = { id = id, name = title or Core.getQuestTitle(id) } end
		end
		for i = #picks + 1, 2 do
			picks[i] = { id = -i, name = L("Test Görevi ", "Test Quest ") .. i }
		end
		picks[1].total, picks[2].total = 90, 45 * 60
		Core.timerTest = { started = GetTime and GetTime() or 0, list = picks }
		Core.print(string.format(L("Süre testi açık: %s 1:30, %s 45:00. Kapatmak için: /nf timer",
			"Timer test on: %s 1:30, %s 45:00. To stop it: /nf timer"), picks[1].name or "?", picks[2].name or "?"))
		if ns.db and ns.db.showQuestTimers == false then
			Core.print(L("Görev Sürelerini Ekranda Göster ayarı kapalı, pencere görünmez.",
				"Show Quest Timers on Screen is off, so the window stays hidden."))
		end
	end
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
end

-- Every running quest timer, as the game reports it: { { id = questID, secs = seconds left, name = title }, ... }.
-- Forever lists timers with their quest (C_QuestLog.GetQuestTimers); Classic Era pairs GetQuestTimers with the log
-- index of each timer (GetQuestIndexForTimer), so the Quest Log's selection is never touched. Names only withNames.
function Core.getQuestTimers(withNames)
	local out = {}
	if C_QuestLog and C_QuestLog.GetQuestTimers then
		local ok, list = pcall(C_QuestLog.GetQuestTimers)
		if ok and type(list) == "table" then
			for _, t in ipairs(list) do
				if type(t) == "table" then
					local id, secs = t.questID, t.questTimer
					if type(id) == "number" and type(secs) == "number" and not ns.isSecret(id) and not ns.isSecret(secs) and secs > 0 then
						out[#out + 1] = { id = id, secs = secs }
					end
				end
			end
		end
	elseif GetQuestTimers and GetQuestIndexForTimer then
		local okT, timers = pcall(function() return { GetQuestTimers() } end)
		if okT and type(timers) == "table" then
			for i, secs in ipairs(timers) do
				local okX, idx = pcall(GetQuestIndexForTimer, i)
				if okX and type(idx) == "number" and not ns.isSecret(idx) and type(secs) == "number" and not ns.isSecret(secs) and secs > 0 then
					local id, title = questAtLogIndex(idx)
					if id then out[#out + 1] = { id = id, secs = secs, name = title } end
				end
			end
		end
	end
	local test = testQuestTimers()
	if test then
		local have = {}
		for _, t in ipairs(out) do have[t.id] = true end
		for _, t in ipairs(test) do
			if not have[t.id] then out[#out + 1] = t end
		end
	end
	if withNames then
		for _, t in ipairs(out) do
			if not t.name then t.name = Core.getQuestTitle(t.id) end
		end
	end
	return out
end

-- The whole time a timed quest allows, in seconds (C_QuestLog.GetTimeAllowed); nil where the game does not say
function Core.getQuestTimeAllowed(qid)
	if type(qid) ~= "number" then return nil end
	if Core.timerTest then
		for _, e in ipairs(Core.timerTest.list) do
			if e.id == qid then return e.total end
		end
	end
	if not (C_QuestLog and C_QuestLog.GetTimeAllowed) then return nil end
	local ok, total = pcall(C_QuestLog.GetTimeAllowed, qid)
	if ok and type(total) == "number" and not ns.isSecret(total) and total > 0 then return total end
	return nil
end

-- Seconds left on a timed quest in the Quest Log; nil for a quest with no timer
function Core.getQuestTimeLeft(qid)
	if type(qid) ~= "number" then return nil end
	for _, t in ipairs(Core.getQuestTimers()) do
		if t.id == qid then return t.secs end
	end
	return nil
end

-- True when a quest in the Quest Log has all its objectives done and can be turned in
function Core.isQuestComplete(qid)
	if type(qid) ~= "number" then return false end
	if C_QuestLog and C_QuestLog.IsComplete then
		local ok, comp = pcall(C_QuestLog.IsComplete, qid)
		if ok then return (not ns.isSecret(comp)) and comp == true end
	end
	if IsQuestComplete then
		local ok, comp = pcall(IsQuestComplete, qid)
		if ok and not ns.isSecret(comp) and comp then return true end
	end
	return false
end

-- Live Quest Log total active quests and cap (e.g. 40/40 on WoW Forever, 20/20 on Classic Era)
function Core.getQuestLogCounts()
	local cur, maxQ = 0, ns.isForever and 40 or 20
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
		local ok, _, numQuests = pcall(C_QuestLog.GetNumQuestLogEntries)
		if ok and not ns.isSecret(numQuests) and type(numQuests) == "number" and numQuests >= 0 then
			cur = numQuests
		end
	elseif GetNumQuestLogEntries then
		local ok, _, numQuests = pcall(GetNumQuestLogEntries)
		if ok and not ns.isSecret(numQuests) and type(numQuests) == "number" and numQuests >= 0 then
			cur = numQuests
		end
	end
	if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
		local ok, mx = pcall(C_QuestLog.GetMaxNumQuestsCanAccept)
		if ok and not ns.isSecret(mx) and type(mx) == "number" and mx > 0 then
			maxQ = mx
		end
	end
	return cur, maxQ
end

-- Resolve a quest title from Blizzard's Quest Log / QuestUtils first, then optional Questie DB
function Core.getQuestTitle(questId)
	if type(questId) ~= "number" or questId <= 0 then return nil end
	if C_QuestLog and C_QuestLog.GetTitleForQuestID then
		local ok, t = pcall(C_QuestLog.GetTitleForQuestID, questId)
		if ok and type(t) == "string" and t ~= "" then return t end
	end
	if QuestUtils_GetQuestName then
		local ok, t = pcall(QuestUtils_GetQuestName, questId)
		if ok and type(t) == "string" and t ~= "" then return t end
	end
	local m = getQuestieModules()
	if m and m.DB and m.DB.QueryQuestSingle then
		local ok, t = pcall(m.DB.QueryQuestSingle, questId, "name")
		if ok and type(t) == "string" and t ~= "" then return t end
	end
	return nil
end

-- Resolve the best live navigation coordinate for an active/selected quest (turn-in if complete,
-- preferred-map Questie objective pin, Blizzard next-waypoint, nearest live Questie pin, or static DB fallback).
function Core.resolveActiveQuestNavTarget(questId, preferredMapID)
	if type(questId) ~= "number" or questId <= 0 then return nil end
	local title = Core.getQuestTitle(questId) or ("Quest #" .. tostring(questId))
	local pMap, px, py = Core.getPlayerMapAndPos()
	local prefMap = preferredMapID or pMap

	local isComplete = Core.isQuestComplete(questId) -- knows Classic Era's own function too

	-- Helper to pick best live Questie world-map pin (preferring explicit preferredMapID, then player's map)
	local function findLiveQuestiePin(requireMap)
		if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
		local okM, QMap = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap")
		if not (okM and type(QMap) == "table" and type(QMap.questIdFrames) == "table") then return nil end
		local frameMap = QMap.questIdFrames[questId]
		if type(frameMap) ~= "table" then return nil end
		local best, bestScore = nil, 1e12
		for _, ref in pairs(frameMap) do
			local f = (type(ref) == "string") and _G[ref] or ref
			local tf = type(f)
			if (tf == "table" or tf == "userdata") and not f.miniMapIcon and not f.hidden and type(f.data) == "table" then
				local fx, fy = tonumber(f.x), tonumber(f.y)
				local fMap = tonumber(f.UiMapID) or prefMap
				if fMap and (not requireMap or fMap == requireMap) and fx and fy and fx > 0 and fx <= 100 and fy > 0 and fy <= 100 then
					local typ = f.data.Type
					local want = isComplete and (typ == "complete") or (typ ~= "available")
					if want then
						local nx, ny = fx / 100, fy / 100
						local score
						if preferredMapID and fMap == preferredMapID then
							score = 0
						elseif fMap == pMap then
							score = 500
						elseif fMap == prefMap then
							score = 1000
						else
							score = 10000
						end
						if not isComplete and (typ == "incomplete" or typ == "complete") then
							score = score + 50
						end
						if fMap == pMap and px and py then
							local dx, dy = nx - px, ny - py
							score = score + (dx * dx + dy * dy)
						end
						if score < bestScore then
							bestScore = score
							local dName = (type(f.data.Name) == "string" and f.data.Name ~= "" and f.data.Name ~= title) and f.data.Name or nil
							local lbl = isComplete and (L("Teslim: ", "Turn in: ") .. title)
								or (dName and (title .. " (" .. dName .. ")") or title)
							best = { mapID = fMap, nx = nx, ny = ny, label = lbl }
						end
					end
				end
			end
		end
		return best
	end

	-- 0. When caller targets a specific map (e.g. clicking a multi-zone quest while viewing Feralas),
	-- prefer a live Questie pin right on that map over a waypoint in a different zone.
	if preferredMapID and not isComplete then
		local onPref = findLiveQuestiePin(preferredMapID)
		if onPref then return onPref end
	end

	-- 1. Blizzard native active-quest waypoint (WoW Forever 1.60+)
	if C_QuestLog and C_QuestLog.GetNextWaypoint then
		local okW, wMap, wx, wy = pcall(C_QuestLog.GetNextWaypoint, questId)
		if okW and not ns.isSecret(wMap) and not ns.isSecret(wx) and not ns.isSecret(wy)
			and type(wMap) == "number" and wMap > 0
			and type(wx) == "number" and type(wy) == "number"
			and wx > 0 and wx <= 1 and wy > 0 and wy <= 1 then
			local lbl = isComplete and (L("Teslim: ", "Turn in: ") .. title) or title
			return { mapID = wMap, nx = wx, ny = wy, label = lbl }
		end
	end

	-- 2. If complete, route straight to Turn-in NPC via Questie DB (outdoor or inside-dungeon entrance)
	if isComplete then
		local fin = Core.getQuestFinisher(questId, prefMap)
		if fin then
			local lbl = L("Teslim: ", "Turn in: ") .. title .. (fin.giverName and (" (" .. fin.giverName .. ")") or "")
			return { mapID = fin.mapID, nx = fin.nx, ny = fin.ny, label = lbl }
		end
	end

	-- 3. Live Questie world-map objective / turn-in icons for this quest
	local livePin = findLiveQuestiePin(nil)
	if livePin then return livePin end

	-- 4. Static Questie DB objective coordinates (for incomplete multi-zone/craft quests without live pins)
	if not isComplete then
		local m = getQuestieModules()
		local objLoc = m and Special.resolveStaticObjectiveLocation(m, questId, prefMap) or nil
		if objLoc then
			local lbl = title .. (objLoc.giverName and (" (" .. objLoc.giverName .. ")") or "")
			return { mapID = objLoc.mapID, nx = objLoc.nx, ny = objLoc.ny, label = lbl }
		end
	end

	-- 5. Incomplete dungeon quest with objectives inside the instance -> route to the dungeon entrance. One with nothing
	-- to do but to deliver goes to the one who takes it (step 6), when that place is known.
	local objectives = not isComplete and Core.getQuestObjectives(questId) or nil
	local deliverOnly = objectives and #objectives == 0 and Core.resolveQuestFinishLocation(questId, prefMap) ~= nil
	if not isComplete and not deliverOnly then
		if not PerfCache.activeDungeons then Core.getActiveQuestsByZone() end
		local dgs = PerfCache.activeDungeons
		if dgs then
			for i = 1, #dgs do
				local dg = dgs[i]
				if dg.seenIds and dg.seenIds[questId] and dg.entranceMapID and dg.entranceNx and dg.entranceNy then
					return {
						mapID = dg.entranceMapID,
						nx = dg.entranceNx,
						ny = dg.entranceNy,
						label = title .. " (" .. dg.name .. ")",
					}
				end
			end
		end
	end

	-- 6. Fallback: Turn-in NPC first (active deliveries / Craftsman's Writs), then Quest Giver
	local loc = Core.resolveQuestFinishLocation(questId, prefMap) or Core.resolveQuestStartLocation(questId, prefMap)
	if loc then
		local lbl = title .. (loc.giverName and (" (" .. loc.giverName .. ")") or "")
		return { mapID = loc.mapID, nx = loc.nx, ny = loc.ny, label = lbl }
	end
	return nil
end

-- A quest's place in the Quest Log. Classic Era has only the old global for it.
function Core.getQuestLogIndex(questId)
	local getIndex = C_QuestLog and C_QuestLog.GetLogIndexForQuestID or _G.GetQuestLogIndexByID
	if type(getIndex) ~= "function" then return nil end
	local ok, idx = pcall(getIndex, questId)
	return ok and type(idx) == "number" and idx > 0 and idx or nil
end

-- Classic Era's functions work on the quest selected in the Quest Log: selects this one for fn, then the player's own again.
-- Returns false when the quest is not found there, else true and what fn returned.
function Core.withQuestSelected(questId, fn)
	local idx = Core.getQuestLogIndex(questId)
	if not idx or type(SelectQuestLogEntry) ~= "function" then return false end
	local okP, prev
	if type(_G.GetQuestLogSelection) == "function" then okP, prev = pcall(_G.GetQuestLogSelection) end
	pcall(SelectQuestLogEntry, idx)
	local ok, res = pcall(fn)
	if okP and type(prev) == "number" and prev > 0 then pcall(SelectQuestLogEntry, prev) end
	return true, ok and res or nil
end

-- Opens a quest's details. One in the log: on WoW Forever on our own page, on Classic Era in the game's Quest Log. One not
-- taken yet: in Questie's details window when there is one.
-- Never through QuestMapFrame_OpenToQuestDetails or QuestMapFrame_ShowQuestDetails: called from an addon, they leave their
-- quest number marked as the addon's. The game's quest tracker reads that number, stays marked from then on, and in combat
-- the game stops it: "Auras cannot be accessed when secret while tainted by 'NavigatorForever'".
function Core.openQuestDetails(questId)
	if not questId then return false end
	if isQuestOnLogAPI(questId) then
		if not ns.isClassicEra then
			return ns.UI and ns.UI.openQuestDetailsExternal and ns.UI.openQuestDetailsExternal(questId, nil, "active") or false
		end
		local idx = Core.getQuestLogIndex(questId)
		if idx and SelectQuestLogEntry then
			if ShowUIPanel and QuestLogFrame then pcall(ShowUIPanel, QuestLogFrame) end
			pcall(SelectQuestLogEntry, idx)
			if QuestLog_UpdateQuestDetails then pcall(QuestLog_UpdateQuestDetails) end
			return true
		end
	end

	-- Quest not in Blizzard's Quest Log yet -> open Questie's Quest Details window when available
	if QuestieLoader and QuestieLoader.ImportModule then
		local okS, QSR = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieSearchResults")
		if okS and QSR and QSR.GetDetailFrame then
			local okD = pcall(QSR.GetDetailFrame, QSR, "quest", questId)
			if okD then return true end
		end
	end

	Core.print(L(
		"Bu görev henüz görev günlüğünde değil; görev verene gitmek için sağ tıkla.",
		"This quest is not in your Quest Log yet; right-click to set a waypoint to the quest giver."
	))
	return false
end

-- ---------------------------------------------------------------------------------------------
-- Two-way Quest Focus (Blizzard C_SuperTrack + optional Questie Tracker interop)

local function getSuperTrackedQuestID()
	if not C_SuperTrack or not C_SuperTrack.GetSuperTrackedQuestID then return nil end
	local ok, qid = pcall(C_SuperTrack.GetSuperTrackedQuestID)
	if ok and not ns.isSecret(qid) and type(qid) == "number" and qid > 0 then
		return qid
	end
	return nil
end

local function getQuestieTrackerFocus()
	local q = _G.Questie
	if type(q) == "table" and type(q.db) == "table" and type(q.db.char) == "table" then
		local tf = q.db.char.TrackerFocus
		if not ns.isSecret(tf) and type(tf) == "number" and tf > 0 then
			return tf
		end
	end
	return nil
end

local function importQuestieTrackerModules()
	if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
	local okTU, TU = pcall(QuestieLoader.ImportModule, QuestieLoader, "TrackerUtils")
	if not okTU or type(TU) ~= "table" then return nil end
	local _, MIV = pcall(QuestieLoader.ImportModule, QuestieLoader, "MapIconVisibility")
	local _, QT = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieTracker")
	local _, QCQ = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieCombatQueue")
	return TU, MIV, QT, QCQ
end

local function refreshQuestieTrackerUI(QT, QCQ)
	if type(QT) ~= "table" or type(QT.Update) ~= "function" then return end
	if type(QCQ) == "table" and type(QCQ.Queue) == "function" then
		pcall(QCQ.Queue, QCQ, function() pcall(QT.Update, QT) end)
	elseif not (InCombatLockdown and InCombatLockdown()) then
		pcall(QT.Update, QT)
	end
end

function Core.getFocusedQuestID()
	local tf = getQuestieTrackerFocus()
	local st = getSuperTrackedQuestID()
	if Focus.source == "supertrack" then
		if st and Core.isQuestInLog(st) then return st end
		if tf and Core.isQuestInLog(tf) then return tf end
	else
		if tf and Core.isQuestInLog(tf) then return tf end
		if st and Core.isQuestInLog(st) then return st end
	end
	if Focus.questId and Core.isQuestInLog(Focus.questId) then
		return Focus.questId
	end
	return nil
end

function Core.setQuestFocus(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return false end

	Focus.syncing = true
	Focus.questId = qid
	Focus.source = "panel"

	local TU, MIV, QT, QCQ = importQuestieTrackerModules()
	local focusedByQuestie = false
	if TU and type(TU.FocusQuest) == "function" then
		local okF, applied = pcall(TU.FocusQuest, TU, qid)
		if okF and applied then
			focusedByQuestie = true
			if type(MIV) == "table" and type(MIV.ToggleQuestNotes) == "function" then
				pcall(MIV.ToggleQuestNotes, false)
			end
		elseif getQuestieTrackerFocus() and type(TU.UnFocus) == "function" then
			pcall(TU.UnFocus, TU)
			if type(MIV) == "table" and type(MIV.ToggleQuestNotes) == "function" then
				pcall(MIV.ToggleQuestNotes, true)
			end
		end
	end

	if (not focusedByQuestie) or getSuperTrackedQuestID() ~= qid then
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
			pcall(C_SuperTrack.SetSuperTrackedQuestID, qid)
		end
	end
	if TU then
		refreshQuestieTrackerUI(QT, QCQ)
	end

	Focus.syncing = false
	if ns.UI and ns.UI.onQuestFocused then
		ns.UI.onQuestFocused(qid, "panel")
	end
	return true
end

function Core.clearQuestFocus()
	Focus.syncing = true
	Focus.questId = nil
	Focus.source = nil

	local TU, MIV, QT, QCQ = importQuestieTrackerModules()
	if TU and getQuestieTrackerFocus() and type(TU.UnFocus) == "function" then
		pcall(TU.UnFocus, TU)
		if type(MIV) == "table" and type(MIV.ToggleQuestNotes) == "function" then
			pcall(MIV.ToggleQuestNotes, true)
		end
		refreshQuestieTrackerUI(QT, QCQ)
	end

	if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID and getSuperTrackedQuestID() then
		pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
	end

	Focus.syncing = false
	if ns.UI and ns.UI.onQuestFocused then
		ns.UI.onQuestFocused(nil, "panel")
	end
	return true
end

function Core.toggleQuestFocus(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 then return false end
	if Core.getFocusedQuestID() == qid then
		Core.clearQuestFocus()
		return false
	end
	return Core.setQuestFocus(qid)
end

-- Metadata for a focused active quest (used to surface cross-zone focused quests in the panel; cached until quest state changes)
function Core.getQuestFocusMeta(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return nil end
	local cached = PerfCache.focusMeta[qid]
	if cached ~= nil then return cached end

	local name = Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid))
	local lvl = 0
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetInfo then
		local okI, idx = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
		if okI and type(idx) == "number" and idx > 0 then
			local okInfo, info = pcall(C_QuestLog.GetInfo, idx)
			if okInfo and type(info) == "table" and type(info.level) == "number" and info.level > 0 then
				lvl = info.level
			end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, n = pcall(GetNumQuestLogEntries)
		if okN and type(n) == "number" then
			for i = 1, n do
				local okT, _, qLvl, _, isHdr, _, _, _, id = pcall(GetQuestLogTitle, i)
				if okT and not isHdr and id == qid and type(qLvl) == "number" and qLvl > 0 then
					lvl = qLvl
					break
				end
			end
		end
	end
	if lvl <= 0 then
		local m = getQuestieModules()
		if m and m.DB and m.DB.QueryQuestSingle then
			local okL, ql = pcall(m.DB.QueryQuestSingle, qid, "questLevel")
			if okL and type(ql) == "number" and ql > 0 then lvl = ql end
		end
	end

	local targetMapID = nil
	local nav = Core.resolveActiveQuestNavTarget(qid)
	if nav and nav.mapID then
		targetMapID = nav.mapID
	end
	if not targetMapID then
		local getMapFn = _G.GetQuestUiMapID
		if type(getMapFn) == "function" then
			local okM, mid = pcall(getMapFn, qid)
			if okM and not ns.isSecret(mid) and type(mid) == "number" and mid > 0 then
				targetMapID = mid
			end
		end
	end
	if not targetMapID then
		local loc = Core.resolveQuestStartLocation(qid)
		if loc and loc.mapID then targetMapID = loc.mapID end
	end

	local meta = {
		id = qid,
		name = name,
		level = lvl,
		status = "active",
		complete = Core.isQuestComplete(qid),
		timeLeft = Core.getQuestTimeLeft(qid),
		targetMapID = targetMapID,
		zoneName = targetMapID and Core.getMapName(targetMapID) or nil,
	}
	PerfCache.focusMeta[qid] = meta
	return meta
end

-- ---------------------------------------------------------------------------------------------
-- Quest Actions (Per-objective 3D arrow, Chat Link, Share, Abandon, Open in Panel)

function Core.resolveObjectiveLocation(spawnList, preferredMapID)
	if type(spawnList) ~= "table" then return nil end
	local m = getQuestieModules()
	local ZDB = m and m.ZoneDB or nil
	if not ZDB and QuestieLoader and QuestieLoader.ImportModule then
		local okZ, z = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		if okZ and type(z) == "table" then ZDB = z end
	end

	-- 1. Prefer Questie's DistanceUtils.GetNearestObjective (nearest spawn to player)
	if QuestieLoader and QuestieLoader.ImportModule then
		local okD, DU = pcall(QuestieLoader.ImportModule, QuestieLoader, "DistanceUtils")
		if okD and type(DU) == "table" and type(DU.GetNearestObjective) == "function" then
			local okN, spawn, zoneId, name = pcall(DU.GetNearestObjective, spawnList)
			if okN and type(spawn) == "table" and type(spawn[1]) == "number" and type(spawn[2]) == "number" and zoneId then
				local uiMapID = nil
				if ZDB and ZDB.GetUiMapIdByAreaId then
					local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, zoneId)
					if okM and type(mid) == "number" and mid > 0 then uiMapID = mid end
				end
				if uiMapID then
					return {
						mapID = uiMapID,
						nx = spawn[1] / 100,
						ny = spawn[2] / 100,
						name = (type(name) == "string" and name ~= "") and name or nil,
					}
				end
			end
		end
	end

	-- 2. Direct spawnList fallback (preferring preferredMapID / player's zone)
	local pMap = preferredMapID or select(1, Core.getPlayerMapAndPos())
	local fallback = nil
	for _, entry in pairs(spawnList) do
		if type(entry) == "table" and type(entry.Spawns) == "table" then
			local ename = (type(entry.Name) == "string" and entry.Name ~= "") and entry.Name or nil
			for zoneId, coords in pairs(entry.Spawns) do
				if type(coords) == "table" and type(coords[1]) == "table" then
					local c = coords[1]
					if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
						local uiMapID = nil
						if ZDB and ZDB.GetUiMapIdByAreaId then
							local okM, mid = pcall(ZDB.GetUiMapIdByAreaId, ZDB, zoneId)
							if okM and type(mid) == "number" and mid > 0 then uiMapID = mid end
						end
						if uiMapID then
							local loc = { mapID = uiMapID, nx = c[1] / 100, ny = c[2] / 100, name = ename }
							if pMap and uiMapID == pMap then return loc end
							if not fallback then fallback = loc end
						end
					end
				end
			end
		end
	end
	return fallback
end

-- WoW Forever's Edit Mode lets no other window of the game open beside it (neverAllowOtherPanels): not the world map either,
-- and the panel stands on that
function Core.editModeOpen()
	local f = _G.EditModeManagerFrame
	return not ns.isClassicEra and f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

-- In combat an addon cannot open the world map, and on WoW Forever it cannot switch an open one either: the pins of the
-- new map call a protected function, and the game blames the addon. Tells the player and returns true when the map stays
-- as it is. opening: the map is closed and has to be opened.
function Core.mapLocked(opening)
	if opening and Core.editModeOpen() then
		Core.print(L("Düzenleme Modu açıkken harita açılamaz.", "The World Map can't open while Edit Mode is open."))
		return true
	end
	if not (InCombatLockdown and InCombatLockdown()) then return false end
	if ns.isClassicEra and not opening then return false end
	Core.print(L("Savaş sırasında harita açılamaz.", "Can't open World Map while in combat."))
	return true
end

-- WoW Forever's own call to open the world map or switch it. The game's code does the work then, not the addon's: with
-- SetMapID or ToggleWorldMap called from here, what the map and the Quest Log keep is marked as the addon's, and the game's
-- quest tracker, which reads some of it, fails in combat (see Core.openQuestDetails). True when the map shows what was
-- asked for; when the game did not do it, the callers do it the old way.
local function openMapByGame(mapID)
	local wm = WorldMapFrame
	if ns.isClassicEra or not (C_Map and C_Map.OpenWorldMap) then return false end
	pcall(C_Map.OpenWorldMap, mapID)
	return wm:IsShown() and (not mapID or wm:GetMapID() == mapID) and true or false
end

-- Switches the world map to mapID: every switch goes through here. True when the map shows it afterwards.
function Core.showMap(mapID)
	local wm = WorldMapFrame
	if not mapID or not wm or not wm.SetMapID then return false end
	if wm.GetMapID and wm:GetMapID() == mapID then return true end
	if Core.mapLocked(false) then return false end
	if not openMapByGame(mapID) then wm:SetMapID(mapID) end
	return true
end

-- Opens the closed world map, on mapID when given: every opening goes through here. True when the map is open afterwards.
function Core.openMap(mapID)
	local wm = WorldMapFrame
	if not wm or not wm.IsShown then return false end
	if not wm:IsShown() then
		if Core.mapLocked(true) then return false end
		if not openMapByGame(mapID) and _G.ToggleWorldMap then
			if not wm:IsShown() then pcall(_G.ToggleWorldMap) end
			Core.showMap(mapID)
		end
	end
	return wm:IsShown() and true or false
end

function Core.navigateToQuest(questId, preferredMapID, switchMap)
	local qid = tonumber(questId)
	if not qid or qid <= 0 then return false end
	local res = Core.resolveActiveQuestNavTarget(qid, preferredMapID)
	if not res then
		local loc = Core.resolveQuestStartLocation(qid, preferredMapID)
		if loc then
			local title = Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid))
			res = {
				mapID = loc.mapID,
				nx = loc.nx,
				ny = loc.ny,
				label = loc.giverName and (title .. " (" .. loc.giverName .. ")") or title,
			}
		end
	end
	if not res then
		Core.print(L("Bu görev için harita koordinatı bulunamadı.", "No map coordinates found for this quest."))
		return false
	end
	Core.setWaypoint(res.mapID, res.nx, res.ny, res.label, nil)
	if switchMap and WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
		Core.showMap(res.mapID)
	end
	return true
end

function Core.navigateToQuestObjective(questId, objective, preferredMapID, switchMap)
	local qid = tonumber(questId)
	if type(objective) == "table" then
		local sl = objective.spawnList
		if (type(sl) ~= "table" or not next(sl)) and type(objective.enrichment) == "table" then
			sl = objective.enrichment.spawnList
		end
		local loc = Core.resolveObjectiveLocation(sl, preferredMapID)
		if loc then
			local desc = (type(objective.Description) == "string" and objective.Description ~= "") and objective.Description or nil
			local label = loc.name or desc or (qid and Core.getQuestTitle(qid)) or L("Görev Hedefi", "Quest Objective")
			Core.setWaypoint(loc.mapID, loc.nx, loc.ny, label, nil)
			if switchMap and WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
				Core.showMap(loc.mapID)
			end
			return true
		end
	end
	if qid and qid > 0 then
		return Core.navigateToQuest(qid, preferredMapID, switchMap)
	end
	return false
end

-- List navigable objectives for an active quest (used by Navigator Forever's Quest Action Menu)
function Core.getNavigableQuestObjectives(questId, preferredMapID)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return {} end
	if not (QuestieLoader and QuestieLoader.ImportModule) then return {} end

	local questObj = nil
	local okAQ, AQ = pcall(QuestieLoader.ImportModule, QuestieLoader, "ActiveQuests")
	if okAQ and type(AQ) == "table" and type(AQ.Get) == "function" then
		local okG, acc = pcall(AQ.Get, qid)
		if okG and type(acc) == "table" and type(acc.quest) == "table" then
			questObj = acc.quest
		end
	end
	if not questObj then
		local m = getQuestieModules()
		if m and m.DB and type(m.DB.GetQuest) == "function" then
			local okG, q = pcall(m.DB.GetQuest, qid)
			if okG and type(q) == "table" then questObj = q end
		end
	end
	if not questObj then return {} end

	local out, seen = {}, {}
	local function addObj(obj)
		if #out >= 8 then return end
		if type(obj) == "table" and not obj.Completed and type(obj.spawnList) == "table" and next(obj.spawnList) then
			local loc = Core.resolveObjectiveLocation(obj.spawnList, preferredMapID)
			if loc then
				local desc = (type(obj.Description) == "string" and obj.Description ~= "") and obj.Description or loc.name
				if desc and not seen[desc] then
					seen[desc] = true
					local text = desc
					if type(obj.Collected) == "number" and type(obj.Needed) == "number" and obj.Needed > 0
						and not desc:find("/", 1, true) then
						text = string.format("%d/%d %s", obj.Collected, obj.Needed, desc)
					end
					out[#out + 1] = {
						text = text,
						objective = obj,
						mapID = loc.mapID,
						nx = loc.nx,
						ny = loc.ny,
						targetName = loc.name or desc,
					}
				end
			end
		end
	end
	local function collect(list)
		if type(list) ~= "table" then return end
		local visited = {}
		for i = 1, #list do
			visited[i] = true
			addObj(list[i])
		end
		for k, obj in pairs(list) do
			if not visited[k] then addObj(obj) end
		end
	end
	collect(questObj.Objectives)
	collect(questObj.SpecialObjectives)
	return out
end

function Core.openQuestInPanel(questId, preferredMapID)
	local qid = tonumber(questId)
	if not qid or qid <= 0 then return false end
	local meta = Core.getQuestFocusMeta(qid)
	local targetMapID = (meta and meta.targetMapID) or preferredMapID or select(1, Core.getPlayerMapAndPos())

	if ns.UI and ns.UI.onQuestSelectedFromTracker then
		ns.UI.onQuestSelectedFromTracker(qid)
	end

	local mapShown = WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
	if mapShown then
		Core.showMap(targetMapID)
	elseif not Core.openMap(targetMapID) then
		return false
	end

	if ns.UI and ns.UI.openMenu then
		local menuShown = _G.NavigatorForeverMenuFrame and _G.NavigatorForeverMenuFrame.IsShown and _G.NavigatorForeverMenuFrame:IsShown()
		if not menuShown then
			ns.UI.openMenu("quests")
		end
	end
	return true
end

function Core.getQuestChatLink(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 then return nil end
	-- Classic Era's own Quest Log puts the quest's name into chat, not a link
	local getLnk = not ns.isClassicEra and _G.GetQuestLink
	if type(getLnk) == "function" then
		local ok, lnk = pcall(getLnk, qid)
		if ok and type(lnk) == "string" and lnk ~= "" then return lnk end
	end
	local title = Core.getQuestTitle(qid)
	if title and title ~= "" then
		return "[" .. title .. "]"
	end
	return nil
end

-- The game's chat functions, new names first: the old ChatEdit_* globals exist only with the loadDeprecationFallbacks CVar
local function chatFunction(name, oldName)
	local fn = (_G.ChatFrameUtil and _G.ChatFrameUtil[name]) or _G[oldName]
	return type(fn) == "function" and fn or nil
end

-- Whether the player is typing in chat
function Core.isChatInputOpen()
	local getWindow = chatFunction("GetActiveWindow", "ChatEdit_GetActiveWindow")
	if not getWindow then return false end
	local ok, win = pcall(getWindow)
	return ok and win ~= nil
end

-- Shift+click on a quest while typing in chat puts its link there, as in the game's own Quest Log.
-- Returns true when the click is used up.
function Core.tryLinkQuestToChat(questId)
	local linkClick
	if IsModifiedClick then
		linkClick = IsModifiedClick("CHATLINK")
	else
		linkClick = IsShiftKeyDown and IsShiftKeyDown()
	end
	if not linkClick or not Core.isChatInputOpen() then return false end
	local link = Core.getQuestChatLink(questId)
	local insert = chatFunction("InsertLink", "ChatEdit_InsertLink")
	if not link or not insert then return false end
	local ok, done = pcall(insert, link)
	return ok and done ~= false
end

function Core.canShareQuest(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return false end
	local inGroupFn = _G.IsInGroup
	if type(inGroupFn) ~= "function" then return false end
	local okG, inGrp = pcall(inGroupFn)
	if not okG or not inGrp then return false end
	if C_QuestLog and C_QuestLog.IsPushableQuest then
		local okP, push = pcall(C_QuestLog.IsPushableQuest, qid)
		return okP and push == true
	end
	if type(_G.GetQuestLogPushable) ~= "function" then return false end
	-- The old function answers 1 or nil as well as true or false
	local found, push = Core.withQuestSelected(qid, _G.GetQuestLogPushable)
	return found and (push == true or push == 1)
end

function Core.shareQuest(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return false end
	if InCombatLockdown and InCombatLockdown() then
		Core.print(L("Savaş sırasında görev paylaşılamaz.", "Can't share a quest while in combat."))
		return false
	end
	local pushFn = _G.QuestLogPushQuest
	if type(pushFn) ~= "function" then return false end
	if C_QuestLog and C_QuestLog.SetSelectedQuest then
		local prev = C_QuestLog.GetSelectedQuest and select(2, pcall(C_QuestLog.GetSelectedQuest)) or nil
		pcall(C_QuestLog.SetSelectedQuest, qid)
		pcall(pushFn)
		if prev and prev > 0 then pcall(C_QuestLog.SetSelectedQuest, prev) end
		return true
	end
	return (Core.withQuestSelected(qid, pushFn))
end

function Core.abandonQuest(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 or not Core.isQuestInLog(qid) then return false end
	local hidePopup = _G.StaticPopup_Hide
	local showPopup = StaticPopup_Show
	if type(showPopup) ~= "function" then return false end

	local questName, items = nil, nil
	if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest then
		local prev = C_QuestLog.GetSelectedQuest and select(2, pcall(C_QuestLog.GetSelectedQuest)) or nil
		pcall(C_QuestLog.SetSelectedQuest, qid)
		pcall(C_QuestLog.SetAbandonQuest)
		questName = Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid))
		if C_QuestLog.GetAbandonQuestItems then
			local okI, ids = pcall(C_QuestLog.GetAbandonQuestItems)
			if okI and type(ids) == "table" and #ids > 0 then
				local names = {}
				local getItemInfo = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
				if type(getItemInfo) == "function" then
					for i = 1, #ids do
						local okN, nm = pcall(getItemInfo, ids[i])
						if okN and type(nm) == "string" and nm ~= "" then names[#names + 1] = nm end
					end
				end
				if #names > 0 then items = table.concat(names, ", ") end
			end
		end
		if prev and prev > 0 then pcall(C_QuestLog.SetSelectedQuest, prev) end
	elseif type(_G.SetAbandonQuest) == "function" then
		local _, marked = Core.withQuestSelected(qid, function()
			_G.SetAbandonQuest()
			if type(_G.GetAbandonQuestName) == "function" then
				local okN, nm = pcall(_G.GetAbandonQuestName)
				if okN and type(nm) == "string" and nm ~= "" then questName = nm end
			end
			if type(_G.GetAbandonQuestItems) == "function" then
				local okIt, itStr = pcall(_G.GetAbandonQuestItems)
				if okIt and type(itStr) == "string" and itStr ~= "" then items = itStr end
			end
			return true
		end)
		-- Not marked: the popup's Yes would give up another quest
		if not marked then return false end
	else
		return false
	end

	questName = questName or Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid))
	if items then
		if type(hidePopup) == "function" then pcall(hidePopup, "ABANDON_QUEST") end
		pcall(showPopup, "ABANDON_QUEST_WITH_ITEMS", questName, items)
	else
		if type(hidePopup) == "function" then pcall(hidePopup, "ABANDON_QUEST_WITH_ITEMS") end
		pcall(showPopup, "ABANDON_QUEST", questName)
	end
	return true
end

-- Inject Navigator Forever 3D Arrow & Panel entries into Questie Tracker's right-click menu (optional interop)
local function hookQuestieTrackerMenu()
	if Focus.trackerMenuHooked then return end
	if not (QuestieLoader and QuestieLoader.ImportModule) then return end
	local okTM, TM = pcall(QuestieLoader.ImportModule, QuestieLoader, "TrackerMenu")
	if not okTM or type(TM) ~= "table" or type(TM.GetMenuForQuest) ~= "function" then return end
	Focus.trackerMenuHooked = true

	local origGetMenu = TM.GetMenuForQuest
	TM.GetMenuForQuest = function(self, quest, ...)
		local menu = origGetMenu(self, quest, ...)
		if type(menu) ~= "table" or type(quest) ~= "table" then return menu end
		local qid = tonumber(quest.Id or quest.id)
		if not qid or qid <= 0 then return menu end

		local okAug = pcall(function()
			-- Map objective descriptions to their spawn-carrying objective records (display + enrichment)
			local objByDesc = {}
			local function indexObjs(list)
				if type(list) ~= "table" then return end
				for _, obj in pairs(list) do
					if type(obj) == "table" and type(obj.Description) == "string" and obj.Description ~= "" then
						local hasSpawns = (type(obj.spawnList) == "table" and next(obj.spawnList) ~= nil)
							or (type(obj.enrichment) == "table" and type(obj.enrichment.spawnList) == "table" and next(obj.enrichment.spawnList) ~= nil)
						if hasSpawns and not objByDesc[obj.Description] then
							objByDesc[obj.Description] = obj
						end
					end
				end
			end
			indexObjs(quest.Objectives)
			indexObjs(quest.SpecialObjectives)
			if type(quest.enrichment) == "table" then
				indexObjs(quest.enrichment.Objectives)
				indexObjs(quest.enrichment.SpecialObjectives)
			end

			-- 1. Prepend "Navigator Forever: 3D Ok" to each objective inside Objectives > submenu
			local insertAt = 2
			for i = 2, #menu do
				local entry = menu[i]
				if type(entry) == "table" and type(entry.menuList) == "table" and #entry.menuList > 0 then
					local addedAny = false
					for _, sub in ipairs(entry.menuList) do
						if type(sub) == "table" and type(sub.menuList) == "table" and type(sub.text) == "string" then
							local matched = objByDesc[sub.text]
							if matched then
								table.insert(sub.menuList, 1, {
									text = "|cff4fc3f7Navigator Forever|r: " .. T(L("3D Ok", "3D Arrow")),
									func = function()
										Core.navigateToQuestObjective(qid, matched, nil, false)
									end,
								})
								addedAny = true
							end
						end
					end
					if addedAny then
						insertAt = i + 1
						break
					end
				end
			end

			-- 2. Add quest-level 3D Arrow & Open in Panel entries directly in the Questie Tracker menu
			table.insert(menu, insertAt, {
				text = "|cff4fc3f7Navigator Forever|r: " .. T(L("Panelde Göster", "Show in Panel")),
				func = function()
					Core.openQuestInPanel(qid)
				end,
			})
			table.insert(menu, insertAt, {
				text = "|cff4fc3f7Navigator Forever|r: " .. T(L("3D Ok", "3D Arrow")),
				func = function()
					Core.navigateToQuest(qid, nil, false)
				end,
			})
		end)
		if not okAug then return menu end
		return menu
	end
end

-- Observe Questie Tracker focus / quest selection (non-intrusive hooksecurefunc; optional interop)
function Core.hookQuestieTracker()
	hookQuestieTrackerMenu()
	if Focus.trackerHooked or not hooksecurefunc then return end
	local TU = importQuestieTrackerModules()
	if not TU then return end
	Focus.trackerHooked = true

	if type(TU.FocusQuest) == "function" then
		hooksecurefunc(TU, "FocusQuest", function(_, questId)
			if Focus.syncing then return end
			local qid = tonumber(questId)
			if qid and qid > 0 and (getQuestieTrackerFocus() == qid or getSuperTrackedQuestID() == qid) then
				Focus.questId = qid
				Focus.source = "questie"
				if ns.UI and ns.UI.onQuestFocused then
					ns.UI.onQuestFocused(qid, "trackerFocus")
				end
			end
		end)
	end

	if type(TU.UnFocus) == "function" then
		hooksecurefunc(TU, "UnFocus", function()
			if Focus.syncing then return end
			Focus.questId = nil
			if Focus.source == "questie" then Focus.source = nil end
			if ns.UI and ns.UI.onQuestFocused then
				ns.UI.onQuestFocused(Core.getFocusedQuestID(), "trackerUnfocus")
			end
		end)
	end

	local function notifySelect(qid)
		if Focus.syncing then return end
		local id = tonumber(qid)
		if id and id > 0 and ns.UI and ns.UI.onQuestSelectedFromTracker then
			ns.UI.onQuestSelectedFromTracker(id)
		end
	end

	if type(TU.ShowQuestLog) == "function" then
		hooksecurefunc(TU, "ShowQuestLog", function(_, quest)
			notifySelect(type(quest) == "table" and (quest.Id or quest.id) or quest)
		end)
	end

	if type(TU.ShowQuestOnMap) == "function" then
		hooksecurefunc(TU, "ShowQuestOnMap", function(arg1, arg2)
			local qid = tonumber(arg1) or (type(arg1) == "table" and (arg1.Id or arg1.id))
				or tonumber(arg2) or (type(arg2) == "table" and (arg2.Id or arg2.id))
			notifySelect(qid)
		end)
	end

	if type(TU.ShowFinisherOnMap) == "function" then
		hooksecurefunc(TU, "ShowFinisherOnMap", function(_, quest)
			notifySelect(type(quest) == "table" and (quest.Id or quest.id) or quest)
		end)
	end

	if type(TU.ShowObjectiveOnMap) == "function" then
		hooksecurefunc(TU, "ShowObjectiveOnMap", function(_, objective)
			if type(objective) == "table" then
				notifySelect(objective.questId or objective.questID)
			end
		end)
	end
end

-- Resolve starter or finisher NPC/GameObject location for a quest
local function resolveQuestEntityLocation(questId, fieldName, preferredMapID)
	local m = getQuestieModules()
	if not m or not questId then return nil end
	local QDB, ZDB = m.DB, m.ZoneDB
	local okS, byTbl = pcall(QDB.QueryQuestSingle, questId, fieldName)
	if not okS or type(byTbl) ~= "table" then return nil end

	local prefArea = nil
	if preferredMapID then
		local okP, aid = pcall(ZDB.GetAreaIdByUiMapId, ZDB, preferredMapID)
		if okP then prefArea = aid end
	end

	local function pickFromEntities(idList, queryFn, kind)
		if type(idList) ~= "table" or #idList == 0 then return nil end
		if kind == "NPC" and #idList > 1 then
			-- A quest may have someone on each side (one in Stormwind, one in Orgrimmar): the player's own come first
			local myFaction = UnitFactionGroup and UnitFactionGroup("player")
			local other = not ns.isSecret(myFaction) and (myFaction == "Alliance" and "H" or myFaction == "Horde" and "A") or nil
			local mine, theirs = {}, {}
			for i = 1, #idList do
				local okF, friendly = pcall(queryFn, idList[i], "friendlyToFaction")
				local to = (okF and other and friendly == other) and theirs or mine
				to[#to + 1] = idList[i]
			end
			for i = 1, #theirs do mine[#mine + 1] = theirs[i] end
			idList = mine
		end
		local fallback = nil
		for i = 1, #idList do
			local eid = idList[i]
			local okSp, spawns = pcall(queryFn, eid, "spawns")
			local okNm, ename = pcall(queryFn, eid, "name")
			if okSp and type(spawns) == "table" then
				if prefArea and type(spawns[prefArea]) == "table" and spawns[prefArea][1] then
					local c = spawns[prefArea][1]
					if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
						return {
							mapID = preferredMapID,
							nx = c[1] / 100,
							ny = c[2] / 100,
							giverName = (okNm and type(ename) == "string") and ename or nil,
							giverKind = kind, giverId = eid,
						}
					end
				end
				if not fallback then
					for zId, coords in pairs(spawns) do
						if type(coords) == "table" and coords[1] then
							local c = coords[1]
							if type(c[1]) == "number" and type(c[2]) == "number" and c[1] > 0 and c[2] > 0 then
								local okM, uMap = pcall(ZDB.GetUiMapIdByAreaId, ZDB, zId)
								if okM and uMap then
									fallback = {
										mapID = uMap,
										nx = c[1] / 100,
										ny = c[2] / 100,
										giverName = (okNm and type(ename) == "string") and ename or nil,
										giverKind = kind, giverId = eid,
									}
									break
								end
							end
						end
					end
				end
			end
		end
		return fallback
	end

	if QDB.QueryNPCSingle then
		local found = pickFromEntities(byTbl[1], QDB.QueryNPCSingle, "NPC")
		if found then return found end
	end
	if QDB.QueryObjectSingle then
		local found = pickFromEntities(byTbl[2], QDB.QueryObjectSingle, "Object")
		if found then return found end
	end
	return nil
end

function Core.resolveQuestStartLocation(questId, preferredMapID)
	return resolveQuestEntityLocation(questId, "startedBy", preferredMapID)
end

function Core.resolveQuestFinishLocation(questId, preferredMapID)
	return resolveQuestEntityLocation(questId, "finishedBy", preferredMapID)
end

-- ---------------------------------------------------------------------------------------------
-- Fog of War Reveal & Tint (renders unexplored tiles on our own child frame of MapExplorationPin)

local function getOrCreateFogFrame(pin)
	local f = fogFrames[pin]
	if f then return f end
	f = CreateFrame("Frame", nil, pin)
	f:SetAllPoints(pin)
	f._textures = {}
	f._used = 0
	fogFrames[pin] = f
	return f
end

local function clearFogForPin(pin)
	local f = fogFrames[pin]
	if not f then return end
	for i = 1, f._used do
		local tex = f._textures[i]
		if tex then tex:Hide() end
	end
	f._used = 0
end

function Core.refreshFogForPin(pin)
	if not pin or not ns.db then return end
	local f = getOrCreateFogFrame(pin)
	clearFogForPin(pin)

	if not ns.db.revealFog then
		f:Hide()
		return
	end
	f:Show()

	local mapCanvas = pin.GetMap and pin:GetMap() or WorldMapFrame
	local mapID = mapCanvas and mapCanvas.GetMapID and mapCanvas:GetMapID()
	if not mapID then return end

	local liveArtID = C_Map and C_Map.GetMapArtID and C_Map.GetMapArtID(mapID)
	local artID = Explore.getZoneArtID(mapID, ns.isForever, liveArtID)
	local artData = Explore.getArtData(artID, ns.isForever)
	if not artData or not artData.overlays then return end

	local exploredSet = Explore.buildExploredSet(Core.getExploredTextures(mapID))

	local tileW, tileH = 256, 256
	if C_Map and C_Map.GetMapArtLayers then
		local layerIndex = 1
		if mapCanvas and mapCanvas.GetCanvasContainer then
			local cc = mapCanvas:GetCanvasContainer()
			if cc and cc.GetCurrentLayerIndex then
				local ok, idx = pcall(cc.GetCurrentLayerIndex, cc)
				if ok and idx then layerIndex = idx end
			end
		end
		local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
		local layerInfo = ok and layers and layers[layerIndex]
		if layerInfo then
			tileW = layerInfo.tileWidth or 256
			tileH = layerInfo.tileHeight or 256
		end
	end

	local tint = (ns.db.tintFog and ns.TINT_PRESETS[ns.db.tintPreset]) or ns.TINT_PRESETS.none
	local used = 0
	local overlays = artData.overlays
	for i = 1, #overlays do
		local ov = overlays[i]
		local key = Explore.overlayKey(ov[1], ov[2], ov[3], ov[4])
		if not exploredSet[key] then
			local slices = Explore.computeTileSlices(ov[1], ov[2], ov[3], ov[4], tileW, tileH, Explore.getFileDataIDs(ov))
			for j = 1, #slices do
				local s = slices[j]
				used = used + 1
				local tex = f._textures[used]
				if not tex then
					tex = f:CreateTexture(nil, "ARTWORK", nil, -1)
					f._textures[used] = tex
					if mapCanvas and mapCanvas.AddMaskableTexture then
						pcall(mapCanvas.AddMaskableTexture, mapCanvas, tex)
					end
				end
				tex:ClearAllPoints()
				tex:SetWidth(s.pxW)
				tex:SetHeight(s.pxH)
				tex:SetTexCoord(0, s.uRight, 0, s.vBottom)
				tex:SetPoint("TOPLEFT", f, "TOPLEFT", s.offX, s.offY)
				tex:SetTexture(s.fid, nil, nil, "TRILINEAR")
				tex:SetVertexColor(tint.r, tint.g, tint.b)
				tex:SetAlpha(tint.a)
				tex:Show()
			end
		end
	end
	f._used = used
end

function Core.refreshFog()
	for i = 1, #knownPins do
		local pin = knownPins[i]
		if pin then
			pcall(Core.refreshFogForPin, pin)
		end
	end
end

function Core.hookFogOfWar()
	if not WorldMapFrame or not WorldMapFrame.EnumeratePinsByTemplate then return end
	local ok, iter = pcall(WorldMapFrame.EnumeratePinsByTemplate, WorldMapFrame, "MapExplorationPinTemplate")
	if not ok or not iter then return end
	for pin in iter do
		if pin and not hookedPins[pin] then
			hookedPins[pin] = true
			knownPins[#knownPins + 1] = pin
			if hooksecurefunc then
				hooksecurefunc(pin, "RefreshOverlays", function(p)
					pcall(Core.refreshFogForPin, p)
				end)
				hooksecurefunc(pin, "RemoveAllData", function(p)
					pcall(clearFogForPin, p)
				end)
			end
			pcall(Core.refreshFogForPin, pin)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Optional TomTom arrow: the player picks our 3D compass or TomTom's arrow once (db.navArrow = "own" | "tomtom",
-- nil = not asked yet). In "tomtom" mode every target change is mirrored to ONE TomTom waypoint and our HUD stays
-- hidden. Every TomTom call is pcall'd (its API differs between versions); without TomTom our compass is used.

local tomtomUid = nil       -- uid TomTom returned for our current waypoint (removed before the next one is added)
local tomtomTarget = nil    -- the ns.activeTarget table that uid was made for
local tomtomFailed = false  -- TomTom refused a waypoint: use our compass for the rest of the session
local navArrowAsked = false -- the choice popup is shown at most once per session

-- Both calls are needed: without RemoveWaypoint our waypoints would pile up in TomTom
function Core.hasTomTom()
	return type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function" and type(TomTom.RemoveWaypoint) == "function"
end

function Core.usingTomTom()
	return ns.db ~= nil and ns.db.navArrow == "tomtom" and not tomtomFailed and Core.hasTomTom()
end

local function removeTomTomWaypoint()
	local uid = tomtomUid
	tomtomUid, tomtomTarget = nil, nil
	if uid ~= nil and type(TomTom) == "table" and type(TomTom.RemoveWaypoint) == "function" then
		pcall(TomTom.RemoveWaypoint, TomTom, uid)
	end
end

-- Mirrors ns.activeTarget to TomTom; called after every target change (set, clear, corpse, Blizzard pin sync)
function Core.syncTomTom()
	local target = ns.activeTarget
	if not target or not target.mapID or not target.nx or not target.ny or not Core.usingTomTom() then
		removeTomTomWaypoint()
		return
	end
	if tomtomTarget == target then return end
	removeTomTomWaypoint()
	local ok, uid = pcall(TomTom.AddWaypoint, TomTom, target.mapID, target.nx, target.ny, {
		title = T(target.label or Core.getMapName(target.mapID)),
		from = "Navigator Forever",
		persistent = false,
		minimap = true,
		world = true,
		crazy = true,
		silent = true, -- no "Added a waypoint" chat line on every target change (explorer tour, corpse, ...)
	})
	if ok and uid ~= nil then
		tomtomUid, tomtomTarget = uid, target
		return
	end
	tomtomFailed = true
	Core.print(L(
		"TomTom hedefi eklenemedi; bu oturumda Navigator pusulası kullanılıyor.",
		"TomTom could not add the waypoint; using the Navigator compass this session."
	) .. ((not ok and uid ~= nil) and (" (" .. tostring(uid) .. ")") or ""))
end

function Core.setNavArrow(mode, quiet)
	if (mode ~= "own" and mode ~= "tomtom") or not ns.db then return false end
	ns.db.navArrow = mode
	if mode == "tomtom" then tomtomFailed = false end
	Core.syncTomTom()
	if not quiet then
		if mode == "tomtom" and not Core.hasTomTom() then
			Core.print(L("TomTom yüklü değil; Navigator pusulası kullanılıyor.", "TomTom is not loaded; using the Navigator compass."))
		elseif Core.usingTomTom() then
			Core.print(L("Navigasyon oku: TomTom", "Navigation arrow: TomTom"))
		elseif mode == "own" then
			Core.print(L("Navigasyon oku: Navigator pusulası", "Navigation arrow: Navigator compass"))
		end
	end
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	return true
end

-- button1 -> OnAccept; button2 -> OnCancel with reason "clicked". Esc is off; "override" / nil reasons (another popup
-- took the slot) save nothing, so the question comes back at the next login.
StaticPopupDialogs["NAVIGATORFOREVER_NAVARROW"] = {
	text = "Which navigation arrow should Navigator Forever use?",
	button1 = "Navigator Compass",
	button2 = "TomTom Arrow",
	OnAccept = function()
		Core.setNavArrow("own")
	end,
	OnCancel = function(_, _, reason)
		if reason == "clicked" then
			Core.setNavArrow("tomtom")
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = false,
	preferredIndex = 3,
}

-- Asks once when TomTom is loaded and no choice is saved; never without TomTom
function Core.maybeAskNavArrow()
	if navArrowAsked or not ns.db or ns.db.navArrow ~= nil or not Core.hasTomTom() then return false end
	if not StaticPopup_Show then return false end
	navArrowAsked = true
	local dlg = StaticPopupDialogs["NAVIGATORFOREVER_NAVARROW"]
	dlg.text = T(L(
		"TomTom yüklü. Navigator Forever hangi oku kullansın: kendi 3D pusulası mı, TomTom'un oku mu?\n\nSonra Ayarlar'dan ya da /nf arrow ile değiştirebilirsin.",
		"TomTom is loaded. Which arrow should Navigator Forever use: its own 3D compass or TomTom's arrow?\n\nYou can change it later in Settings or with /nf arrow."
	))
	dlg.button1 = T(L("Navigator Pusulası", "Navigator Compass"))
	dlg.button2 = T(L("TomTom Oku", "TomTom Arrow"))
	StaticPopup_Show("NAVIGATORFOREVER_NAVARROW")
	return true
end

-- ---------------------------------------------------------------------------------------------
-- Waypoint & Auto-Next Explorer Routing

function Core.clearWaypoint(silent)
	ns.activeTarget = nil
	if ns.setBlizzWaypoint then
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
			pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
		end
		if C_Map and C_Map.ClearUserWaypoint then
			pcall(C_Map.ClearUserWaypoint)
		end
	end
	ns.setBlizzWaypoint = false
	Core.syncTomTom()
	if not silent then
		Core.print(L("Hedef waypoint temizlendi.", "Waypoint cleared."))
	end
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
end

local function isStartedNear(mapID, nx, ny)
	local pMap, px, py = Core.getPlayerMapAndPos()
	if pMap ~= mapID or not px or not py then return false end
	local ww, wh = Core.getMapWorldSize(mapID)
	local d0 = Explore.estimateYards(px, py, nx, ny, ww, wh)
	return (d0 ~= nil and d0 <= 25)
end

local function isDiscovered(mapID, overlayKey)
	local analysis = Core.getZoneAnalysis(mapID)
	for i = 1, analysis and #analysis.exploredList or 0 do
		if analysis.exploredList[i].key == overlayKey then return true end
	end
	return false
end

-- The target was discovered: on to the next discovery of its map with the Auto-Next Explorer Tour. False without it, or
-- when there is none left. The way on is searched from the target itself when the game does not say where the player
-- stands on that map.
local function goOnTour(target, analysis)
	if not (ns.db and ns.db.autoNextWaypoint and analysis.remaining > 0) then return false end
	Core.guideNearest(target.mapID, true, target.nx, target.ny)
	return true
end

function Core.checkWaypointArrival(pMap, px, py)
	local target = ns.activeTarget
	if not target or target.isCorpse then return false end
	if not ns.db or ns.db.autoClearOnArrival == false then return false end
	-- The player can stand on a smaller map (a town, a cave) than the one the pin is on: read the position on the pin's map
	if pMap ~= target.mapID then
		px, py = Core.getPlayerPosOnMap(target.mapID)
		pMap = target.mapID
	end
	if not px or not py then return false end

	local ww, wh = Core.getMapWorldSize(target.mapID)
	local yd = Explore.estimateYards(px, py, target.nx, target.ny, ww, wh)
	if not yd then return false end

	-- If the player set a waypoint while already standing right on top of it, arm auto-clear once they walk away
	if target.startedNear then
		if yd > 30 then target.startedNear = false end
		return false
	end

	if yd > 18 then return false end

	-- Unexplored discovery points clear automatically on Blizzard's MAP_EXPLORATION_UPDATED; only auto-clear here if already explored
	if target.overlayKey then
		local analysis = Core.getZoneAnalysis(target.mapID)
		if analysis and analysis.unexplored then
			for i = 1, #analysis.unexplored do
				if analysis.unexplored[i].key == target.overlayKey then
					return false
				end
			end
			if not target.known and goOnTour(target, analysis) then return true end
		end
	end

	local label = target.label or Core.getMapName(target.mapID)
	ns.arrivedAt = target
	Core.clearWaypoint(true)
	Core.print(string.format(
		L("Hedefe ulaşıldı: %s - navigasyon temizlendi.", "Arrived at %s - navigation cleared."),
		label
	))
	return true
end

local function journalNameKey(s)
	s = s:lower():gsub("^the%s+", "")
	return (s:gsub("[^%a%d]", ""))
end

-- The "/dj" key for a dungeon entrance name, when Dungeon Journal is loaded and knows that dungeon
function Core.getDungeonJournalKey(name)
	if type(name) ~= "string" or ns.isSecret(name) then return nil end
	local cmd = SlashCmdList and SlashCmdList.FOREVERDUNGEONJOURNAL
	local keys = ns.DUNGEON_JOURNAL_KEYS
	if type(cmd) ~= "function" or not keys then return nil end
	-- "Stratholme (Main Gate)" first as written, then "Blackrock Mountain (BRD / ...)" without the brackets
	return keys[journalNameKey(name)] or keys[journalNameKey((name:gsub("%b()", "")))]
end

function Core.openDungeonJournal(name)
	local key = Core.getDungeonJournalKey(name)
	if not key then return false end
	local cmd = SlashCmdList.FOREVERDUNGEONJOURNAL
	-- Run once the click is over, outside Blizzard's map click handlers
	local run = function()
		local ok, err = pcall(cmd, key)
		if not ok then
			Core.print(L("Dungeon Journal açılamadı: ", "Could not open Dungeon Journal: ") .. tostring(err))
		end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
	return true
end

function Core.setWaypoint(mapID, nx, ny, label, overlayKey, silent)
	if not mapID or not nx or not ny then return false end
	local cleanLabel = label or Core.getMapName(mapID)
	ns.activeTarget = {
		mapID = mapID,
		nx = nx,
		ny = ny,
		label = cleanLabel,
		overlayKey = overlayKey,
		known = overlayKey ~= nil and isDiscovered(mapID, overlayKey), -- already discovered: a plain target
		startedNear = isStartedNear(mapID, nx, ny),
	}
	ns.setBlizzWaypoint = false
	Core.syncTomTom()
	if not silent then
		Core.print(string.format(
			L("Hedef: %s (%s)", "Waypoint: %s (%s)"),
			cleanLabel,
			Explore.formatCoords(nx, ny)
		))
	end
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	return true
end

-- fromX, fromY: where to search from when the game gives no position of the player on that map
function Core.guideNearest(mapID, silentEmpty, fromX, fromY)
	local targetMap = mapID
	if not targetMap and WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID then
		local wmID = WorldMapFrame:GetMapID()
		if wmID and Core.getZoneAnalysis(wmID) then
			targetMap = wmID
		end
	end
	if not targetMap then
		targetMap = select(1, Core.getPlayerMapAndPos())
	end
	if not targetMap then
		if not silentEmpty then
			Core.print(L("Geçerli bir açık dünya haritası bulunamadı.", "No open-world zone map found."))
		end
		return false
	end

	local analysis = Core.getZoneAnalysis(targetMap)
	if not analysis then
		if not silentEmpty then
			Core.print(L("Bu haritada keşif noktası yok.", "No discovery points on this map."))
		end
		return false
	end
	if analysis.remaining == 0 then
		Core.clearWaypoint(true)
		if not silentEmpty then
			Core.print(string.format(
				L("%s tamamen açıldı! (%%100)", "%s is 100%% explored!"),
				Core.getMapName(targetMap)
			))
		end
		return false
	end

	local px, py = Core.getPlayerPosOnMap(targetMap)
	if not px then px, py = fromX, fromY end
	local nearest = Explore.findNearest(analysis.unexplored, px, py)
	if not nearest then return false end
	return Core.setWaypoint(targetMap, nearest.nx, nearest.ny, nearest.areaName, nearest.key)
end

function Core.printZoneStatus(mapID)
	local targetMap = mapID
	if not targetMap and WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID then
		local wmID = WorldMapFrame:GetMapID()
		if wmID and Core.getZoneAnalysis(wmID) then targetMap = wmID end
	end
	if not targetMap then targetMap = select(1, Core.getPlayerMapAndPos()) end
	local analysis = Core.getZoneAnalysis(targetMap)
	if not analysis then
		Core.print(L("Bu harita için keşif verisi yok.", "No exploration data for this map."))
		return
	end
	local name = Core.getMapName(targetMap)
	local qSum = Core.getZoneQuestSummary(targetMap)
	local qNote = qSum and string.format(L(" | Görev: %d/%d (%%%d)", " | Quests: %d/%d (%d%%)"), qSum.completed, qSum.total, qSum.percent) or ""
	Core.print(string.format(
		L("%s: %d/%d bölge açık (%%%d) — %d kaldı%s", "%s: %d/%d areas explored (%d%%) — %d remaining%s"),
		name, analysis.explored, analysis.total, analysis.percent, analysis.remaining, qNote
	))
	if analysis.remaining > 0 then
		local list = {}
		local limit = math.min(#analysis.unexplored, 10)
		for i = 1, limit do
			local p = analysis.unexplored[i]
			list[#list + 1] = string.format("%s (%s)", p.areaName, Explore.formatCoords(p.nx, p.ny))
		end
		local suffix = (#analysis.unexplored > limit) and (" +" .. tostring(#analysis.unexplored - limit)) or ""
		Core.print(L("Kalan: ", "Remaining: ") .. table.concat(list, ", ") .. suffix)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Discovery tracking on MAP_EXPLORATION_UPDATED

local function snapshotCurrentZone()
	local mapID = select(1, Core.getPlayerMapAndPos())
	if not mapID then return end
	local analysis = Core.getZoneAnalysis(mapID)
	if not analysis then return end
	local keys = {}
	for i = 1, #analysis.exploredList do
		keys[analysis.exploredList[i].key] = true
	end
	lastExploredByMap[mapID] = { count = analysis.explored, keys = keys }
end

local function syncFromBlizzUserWaypoint()
	if not C_Map or not C_Map.HasUserWaypoint then return end
	local ok, has = pcall(C_Map.HasUserWaypoint)
	if not ok then return end
	if not has then
		if ns.setBlizzWaypoint then
			ns.setBlizzWaypoint = false
			ns.activeTarget = nil
			Core.syncTomTom()
			if ns.UI and ns.UI.scheduleRefresh then ns.UI.scheduleRefresh() end
		end
		return
	end
	if not C_Map.GetUserWaypoint then return end
	local okW, pt = pcall(C_Map.GetUserWaypoint)
	if not okW or type(pt) ~= "table" or not pt.uiMapID then return end
	local bx, by = Core.readXY(pt.position)
	if not bx then return end

	local cur = ns.activeTarget
	local same = cur and cur.mapID == pt.uiMapID
		and math.abs((cur.nx or 0) - bx) < 0.002
		and math.abs((cur.ny or 0) - by) < 0.002
	if same then return end

	-- Re-link to an unexplored discovery area if the Blizzard pin sits on one (survives /reload cleanly!)
	local label = L("Harita İşareti", "Map Pin")
	local overlayKey = nil
	local analysis = Core.getZoneAnalysis(pt.uiMapID)
	if analysis and analysis.unexplored then
		for i = 1, #analysis.unexplored do
			local up = analysis.unexplored[i]
			if math.abs(up.nx - bx) < 0.008 and math.abs(up.ny - by) < 0.008 then
				label = up.areaName
				overlayKey = up.key
				break
			end
		end
	end

	ns.activeTarget = {
		mapID = pt.uiMapID,
		nx = bx,
		ny = by,
		label = label,
		overlayKey = overlayKey,
		startedNear = isStartedNear(pt.uiMapID, bx, by),
	}
	ns.setBlizzWaypoint = true
	Core.syncTomTom()
	if ns.UI and ns.UI.scheduleRefresh then ns.UI.scheduleRefresh() end
end

-- Compares a map's discoveries with the last look at it: tells the new ones and moves on from a target among them.
-- True when the count changed (or was not known), nil when the map has no discoveries (a city, a cave).
local function readExploration(mapID)
	local analysis = Core.getZoneAnalysis(mapID)
	if not analysis then return nil end
	local prev = lastExploredByMap[mapID]
	local newKeys = {}
	local newlyFound = {}
	for i = 1, #analysis.exploredList do
		local pt = analysis.exploredList[i]
		newKeys[pt.key] = true
		if prev and not prev.keys[pt.key] then
			newlyFound[#newlyFound + 1] = pt
		end
	end
	lastExploredByMap[mapID] = { count = analysis.explored, keys = newKeys }

	if #newlyFound > 0 and ns.db and ns.db.announceDiscovery then
		local names = {}
		for i = 1, #newlyFound do names[#names + 1] = newlyFound[i].areaName end
		if analysis.remaining == 0 then
			Core.print(string.format(
				L("%s açıldı! %s artık %%100 keşfedildi!", "Discovered %s! %s is now 100%% explored!"),
				table.concat(names, ", "), Core.getMapName(mapID)
			))
		else
			Core.print(string.format(
				L("Keşfedildi: %s (%d/%d - %%%d)", "Discovered: %s (%d/%d - %d%%)"),
				table.concat(names, ", "), analysis.explored, analysis.total, analysis.percent
			))
		end
	end

	if ns.activeTarget and ns.activeTarget.mapID == mapID then
		local targetDiscovered = false
		if ns.activeTarget.overlayKey and newKeys[ns.activeTarget.overlayKey] then
			targetDiscovered = not ns.activeTarget.known
		elseif #newlyFound > 0 then
			for i = 1, #newlyFound do
				local nf = newlyFound[i]
				if math.abs(nf.nx - (ns.activeTarget.nx or -9)) < 0.015
					and math.abs(nf.ny - (ns.activeTarget.ny or -9)) < 0.015 then
					targetDiscovered = true
					break
				end
			end
		end
		if targetDiscovered and not goOnTour(ns.activeTarget, analysis) then Core.clearWaypoint(true) end
	end
	return not prev or prev.count ~= analysis.explored
end

-- everyMap: the game says something was discovered. The player can stand on a city or cave map while the discovery is
-- counted on its zone's map, so every map is read anew. After a mere change of subzone the other maps' counts are kept,
-- unless this one's changed or there is none to tell by.
local function updateExploration(everyMap)
	local mapID = select(1, Core.getPlayerMapAndPos())
	if mapID then
		-- A capital is a discovery on its zone's map, and inside it the player is on the city's own map
		local target = ns.activeTarget
		local targetMap = target and target.overlayKey and not target.known and target.mapID ~= mapID and target.mapID or nil
		if everyMap then
			Core.clearExploreCache()
		else
			Core.clearExploreCache(mapID)
			if targetMap then Core.clearExploreCache(targetMap) end
		end
		local changed = readExploration(mapID)
		if targetMap then changed = readExploration(targetMap) or changed end
		if changed ~= false and not everyMap then Core.clearExploreCache() end
	end

	Core.refreshFog()
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Language switch (offers ReloadUI in StaticPopup, same pattern as Portal Forever)

StaticPopupDialogs["NAVIGATORFOREVER_RELOAD"] = {
	text = "Reload UI to apply language change?",
	button1 = "Reload",
	button2 = "Later",
	OnAccept = function()
		if ReloadUI then ReloadUI() end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

function Core.setLanguage(code)
	if code ~= "tr" and code ~= "en" then return end
	ns.db.lang = code
	ns.lang = code
	local dbf = Core.getDungeonBookAPI()
	if dbf and type(dbf.setLanguage) == "function" then pcall(dbf.setLanguage, code) end
	StaticPopupDialogs["NAVIGATORFOREVER_RELOAD"].text = T(L(
		"Dil Türkçe olarak değiştirildi. Değişikliğin arayüze yansıması için şimdi /reload yapılsın mı?",
		"Language changed to English. Reload the UI now to apply it?"
	))
	StaticPopupDialogs["NAVIGATORFOREVER_RELOAD"].button1 = T(L("Yenile", "Reload"))
	StaticPopupDialogs["NAVIGATORFOREVER_RELOAD"].button2 = T(L("Sonra", "Later"))
	if StaticPopup_Show then
		StaticPopup_Show("NAVIGATORFOREVER_RELOAD")
	end
end

-- Shows or hides the button at the minimap: /nf minimap and Shift+click on the button. The box in Settings saves the same key.
function Core.setMinimapButton(on)
	ns.db.showMinimapButton = on and true or false
	Core.print(on
		and L("Minimap düğmesi: AÇIK", "Minimap button: ON")
		or L("Minimap düğmesi gizlendi. Geri getirmek için: /nf minimap ya da Ayarlar.",
			"The minimap button is hidden. To bring it back: /nf minimap or Settings."))
	if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
end

-- ---------------------------------------------------------------------------------------------
-- Slash Commands (/nf, /navigatorforever, and /way when TomTom is not present)

local function handleSlash(msg)
	local raw = (msg or ""):match("^%s*(.-)%s*$")
	local cmd, rest = raw:match("^(%S+)%s*(.*)$")
	cmd = cmd and cmd:lower() or ""

	if cmd == "" or cmd == "menu" then
		if ns.UI and ns.UI.openMenu then
			ns.UI.openMenu()
		end
	elseif cmd == "ayar" or cmd == "config" or cmd == "settings" then
		if ns.UI and ns.UI.openMenu then
			ns.UI.openMenu("settings")
		end
	elseif cmd == "gorev" or cmd == "gorevler" or cmd == "quest" or cmd == "quests" then
		if ns.UI and ns.UI.openMenu then
			ns.UI.openMenu("quests")
		end
	elseif cmd == "meslek" or cmd == "meslekler" or cmd == "prof" or cmd == "professions" then
		if ns.UI and ns.UI.openMenu then
			ns.UI.openMenu("professions")
		end
	elseif cmd == "next" or cmd == "siradaki" or cmd == "yakin" then
		Core.guideNearest()
	elseif cmd == "tour" or cmd == "tur" then
		ns.db.autoNextWaypoint = not ns.db.autoNextWaypoint
		Core.print(ns.db.autoNextWaypoint
			and L("Otomatik Keşif Turu: AÇIK (bir nokta açılınca sıradaki en yakına yönlendirir)", "Auto-Explorer Tour: ON (auto-guides to next nearest point)")
			or L("Otomatik Keşif Turu: KAPALI", "Auto-Explorer Tour: OFF"))
		if ns.db.autoNextWaypoint and not ns.activeTarget then
			Core.guideNearest()
		end
		if ns.UI and ns.UI.refreshMenu then ns.UI.refreshMenu() end
	elseif cmd == "clear" or cmd == "temizle" then
		Core.clearWaypoint()
	elseif cmd == "fog" or cmd == "sis" then
		ns.db.revealFog = not ns.db.revealFog
		Core.print(ns.db.revealFog and L("Sis kaldırma: AÇIK", "Fog reveal: ON") or L("Sis kaldırma: KAPALI", "Fog reveal: OFF"))
		Core.refreshFog()
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "pins" or cmd == "nokta" or cmd == "kesif" then
		ns.db.showDiscovery = not ns.db.showDiscovery
		Core.print(ns.db.showDiscovery and L("Keşif noktaları: AÇIK", "Discovery pins: ON") or L("Keşif noktaları: KAPALI", "Discovery pins: OFF"))
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "minimap" then
		Core.setMinimapButton(ns.db.showMinimapButton == false)
	elseif cmd == "icon" or cmd == "ikon" then
		local arg = rest and rest:lower():match("^%s*(.-)%s*$") or ""
		local aliases = {
			logo = "logo", pusula = "logo", compass = "logo",
			spyglass = "spyglass", durbun = "spyglass", ["dürbün"] = "spyglass",
			cyan = "cyan", mavi = "cyan", star = "cyan", yildiz = "cyan",
			gold = "gold", altin = "gold", ["altın"] = "gold",
		}
		local picked = aliases[arg]
		if not picked then
			local cur = ns.db.discoveryIcon or "logo"
			local idx = 1
			for i = 1, #ns.DISCOVERY_ICON_ORDER do
				if ns.DISCOVERY_ICON_ORDER[i] == cur then idx = i; break end
			end
			picked = ns.DISCOVERY_ICON_ORDER[(idx % #ns.DISCOVERY_ICON_ORDER) + 1]
		end
		ns.db.discoveryIcon = picked
		local ic = ns.DISCOVERY_ICONS[picked] or ns.DISCOVERY_ICONS.logo
		Core.print(string.format(L("Keşif ikonu: %s", "Discovery icon: %s"), L(ic.tr, ic.en)))
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "arrow" or cmd == "ok" then
		local arg = rest and rest:lower():match("^%s*(.-)%s*$") or ""
		local modes = { compass = "own", pusula = "own", own = "own", navigator = "own", tomtom = "tomtom" }
		local picked = modes[arg]
		if arg == "" then
			picked = Core.usingTomTom() and "own" or "tomtom"
		end
		if picked then
			Core.setNavArrow(picked)
		else
			Core.print(L("Kullanım: /nf arrow compass||tomtom", "Usage: /nf arrow compass||tomtom"))
		end
	elseif cmd == "style" or cmd == "stil" then
		local arg = rest and rest:lower():match("^%s*(.-)%s*$") or ""
		local aliases = {
			gold = "gold3d", gold3d = "gold3d", altin = "gold3d", ["altın"] = "gold3d",
			spear = "spear3d", spear3d = "spear3d", mizrak = "spear3d", ["mızrak"] = "spear3d",
			chevron = "chevron3d", chevron3d = "chevron3d", kanat = "chevron3d",
			crystal = "crystal3d", crystal3d = "crystal3d", kristal = "crystal3d",
			obsidian = "obsidian3d", obsidian3d = "obsidian3d", obsidyen = "obsidian3d", dark = "obsidian3d",
			crest = "crest3d", crest3d = "crest3d", sancak = "crest3d",
			frost = "frost3d", frost3d = "frost3d", buzul = "frost3d", buz = "frost3d",
			drake = "drake3d", drake3d = "drake3d", ejder = "drake3d", dragon = "drake3d",
			compass = "compass", pusula = "compass", ring = "compass",
		}
		local picked = aliases[arg]
		if not picked then
			local cur = ns.db.arrowStyle or "crest3d"
			local idx = 1
			for i = 1, #ns.ARROW_STYLE_ORDER do
				if ns.ARROW_STYLE_ORDER[i] == cur then idx = i; break end
			end
			picked = ns.ARROW_STYLE_ORDER[(idx % #ns.ARROW_STYLE_ORDER) + 1]
		end
		ns.db.arrowStyle = picked
		local st = ns.ARROW_STYLES[picked] or ns.ARROW_STYLES.crest3d
		Core.print(string.format(L("Navigasyon oku stili: %s", "Navigation arrow style: %s"), L(st.tr, st.en)))
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "status" or cmd == "durum" then
		Core.printZoneStatus()
	elseif cmd == "way" or cmd == "yol" then
		local nx, ny, label = Explore.parseWayCommand(rest)
		if not nx then
			Core.print(L("Kullanım: /nf way 45.2 61.8 [etiket]", "Usage: /nf way 45.2 61.8 [label]"))
			return
		end
		local mapID = (WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
			or select(1, Core.getPlayerMapAndPos())
		if mapID then
			Core.setWaypoint(mapID, nx, ny, label or L("Özel Nokta", "Custom Waypoint"))
		end
	elseif cmd == "lang" or cmd == "dil" then
		local target = rest and rest:lower() or ""
		if target == "tr" or target == "en" then
			Core.setLanguage(target)
		else
			Core.setLanguage(ns.lang == "tr" and "en" or "tr")
		end
	elseif cmd == "harf" or cmd == "letters" then
		ns.db.realLetters = not ns.db.realLetters
		ns.realLetters = ns.db.realLetters
		local dbf = Core.getDungeonBookAPI()
		if dbf and type(dbf.setRealLetters) == "function" then pcall(dbf.setRealLetters, ns.realLetters) end
		Core.print(ns.realLetters
			and L("Gerçek Türkçe harfler (ş ğ ı): AÇIK", "Real Turkish letters: ON")
			or L("Uyumlu Türkçe harfler (s g i): AÇIK", "Compatible Turkish letters (s g i): ON"))
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "dungeon" or cmd == "dungeons" or cmd == "zindan" or cmd == "zindanlar" or cmd == "rehber" then
		local arg = rest and rest:match("^%s*(.-)%s*$") or ""
		local dbf = Core.getDungeonBookAPI()
		if dbf and type(dbf.open) == "function" then
			pcall(dbf.open, arg ~= "" and arg or nil)
		else
			Core.print(L(
				"Zindan Kitabı artık bağımsız 'Dungeon Book Forever' eklentisi olarak sunuluyor. Kurduktan sonra Zindan sekmesi ve /dbf doğrudan açılır.",
				"The Dungeon Book is now the standalone 'Dungeon Book Forever' addon. Install it to open it directly from the Dungeons tab or with /dbf."
			))
			if ns.UI and ns.UI.openDungeonCompanion then ns.UI.openDungeonCompanion() end
		end
	elseif cmd == "sure" or cmd == "süre" or cmd == "timer" then
		Core.toggleTimerTest()
	elseif cmd == "reset" or cmd == "sifirla" then
		ns.db.mapScale = 1.0
		ns.db.infoBarScale = 1.0
		ns.db.infoBarOffset = nil
		if ns.UI and ns.UI.forgetPlaces then ns.UI.forgetPlaces() end
		ns.db.mapPoint = nil
		if ns.UI and ns.UI.applyMapScale then ns.UI.applyMapScale() end
		if ns.UI and ns.UI.applyMapPlace then ns.UI.applyMapPlace() end
		if ns.UI and ns.UI.resetHudPosition then ns.UI.resetHudPosition() end
		if ns.UI and ns.UI.resetQuestTimerPosition then ns.UI.resetQuestTimerPosition() end
		if ns.UI and ns.UI.resetInfoBarPosition then ns.UI.resetInfoBarPosition() end
		Core.print(L("Harita ölçeği ve konumlar sıfırlandı.", "Map scale and positions reset."))
	else
		Core.print(L(
			"Komutlar: /nf (panel) | /nf quests | /nf dungeon | /nf prof | /nf settings | /nf next | /nf tour | /nf status | /nf fog | /nf pins | /nf minimap | /nf icon | /nf style | /nf way X Y | /nf clear | /nf arrow compass||tomtom | /nf lang tr|en | /nf letters | /nf timer | /nf reset",
			"Commands: /nf (panel) | /nf quests | /nf dungeon | /nf prof | /nf settings | /nf next | /nf tour | /nf status | /nf fog | /nf pins | /nf minimap | /nf icon | /nf style | /nf way X Y | /nf clear | /nf arrow compass||tomtom | /nf lang tr|en | /nf letters | /nf timer (timer test) | /nf reset"
		))
	end
end

local function registerSlashCommands()
	SLASH_NAVIGATORFOREVER1 = "/nf"
	SLASH_NAVIGATORFOREVER2 = "/navigatorforever"
	SlashCmdList["NAVIGATORFOREVER"] = handleSlash

	-- Register /way only if TomTom or another addon hasn't registered it already
	if not SLASH_TOMTOM_WAY1 and not SlashCmdList["WAY"] then
		SLASH_NAVIGATORFOREVERWAY1 = "/way"
		SlashCmdList["NAVIGATORFOREVERWAY"] = function(msg)
			handleSlash("way " .. (msg or ""))
		end
	end
end

-- Addon Compartment button handler (WoW Forever 1.60+)
function NavigatorForever_OnAddonCompartmentClick(_, buttonName)
	if buttonName == "RightButton" then
		Core.guideNearest()
	elseif ns.UI and ns.UI.openMenu then
		ns.UI.openMenu()
	end
end

-- Public companion API for partner addons (such as Dungeon Book Forever)
NavigatorForeverAPI = {
	version = ns.VERSION,
	getLang = function() return ns.lang end,
	isRealLetters = function() return ns.realLetters == true end,
	setWaypoint = function(mapID, nx, ny, label)
		return Core.setWaypoint(mapID, nx, ny, label)
	end,
	clearWaypoint = function(silent)
		return Core.clearWaypoint(silent)
	end,
	getActiveTarget = function()
		return ns.activeTarget
	end,
	getArrivedAt = function()
		return ns.arrivedAt
	end,
	showMap = function(mapID)
		return Core.showMap(mapID)
	end,
	showMapAtQuest = function(mapID, questId)
		if ns.UI and ns.UI.showMapAtQuestExternal then
			return ns.UI.showMapAtQuestExternal(mapID, questId)
		end
		return Core.showMap(mapID)
	end,
	openQuestDetails = function(questId, mapID, status, jumpToGiver)
		if ns.UI and ns.UI.openQuestDetailsExternal then
			return ns.UI.openQuestDetailsExternal(questId, mapID, status, jumpToGiver)
		end
		return false
	end,
	getFocusedQuestID = function()
		return Core.getFocusedQuestID and Core.getFocusedQuestID() or nil
	end,
	toggleQuestFocus = function(questId)
		return Core.toggleQuestFocus and Core.toggleQuestFocus(questId) or false
	end,
	getNavigableQuestObjectives = function(questId, preferredMapID)
		return Core.getNavigableQuestObjectives and Core.getNavigableQuestObjectives(questId, preferredMapID) or {}
	end,
	navigateToQuestObjective = function(questId, objective, preferredMapID, switchMap)
		return Core.navigateToQuestObjective and Core.navigateToQuestObjective(questId, objective, preferredMapID, switchMap) or false
	end,
	onDungeonBookToggle = function(isShown)
		if ns.UI and ns.UI.onDungeonBookToggle then
			ns.UI.onDungeonBookToggle(isShown == true)
		end
	end,
}

-- ---------------------------------------------------------------------------------------------
-- Event frame (single frame, pcall-wrapped handlers so errors appear cleanly in chat)

local eventFrame = CreateFrame("Frame")
local handlers = {}

local function on(event, fn)
	handlers[event] = fn
	local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
	if not ok then
		handlers[event] = nil
	end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local fn = handlers[event]
	if not fn then return end
	local ok, err = pcall(fn, ...)
	if not ok then
		Core.print("Error (" .. tostring(event) .. "): " .. tostring(err))
	end
end)

on("PLAYER_LOGIN", function()
	local freshInstall = type(NavigatorForeverDB) ~= "table" or next(NavigatorForeverDB) == nil
	if type(NavigatorForeverDB) ~= "table" then NavigatorForeverDB = {} end
	copyDefaults(NavigatorForeverDB, ns.DEFAULTS)
	-- One-time cleanup on WoW Forever: Forever draws dungeon entrances natively via DungeonEntranceDataProvider
	if ns.isForever and not NavigatorForeverDB._migratedForeverDungeons then
		NavigatorForeverDB.showDungeons = false
		NavigatorForeverDB._migratedForeverDungeons = true
	end
	-- Keep Blizzard's authentic Fog of War intact by default (only show discovery markers & flat region silhouette)
	if not NavigatorForeverDB._migratedKeepFog then
		NavigatorForeverDB.revealFog = false
		NavigatorForeverDB._migratedKeepFog = true
	end
	-- Up to 0.6.1 the passes and tunnels came turned on, and that was saved: turned off once, then the player's choice stays
	if not NavigatorForeverDB._migratedPassesOff then
		NavigatorForeverDB.showHiddenPasses = false
		NavigatorForeverDB._migratedPassesOff = true
	end
	ns.db = NavigatorForeverDB
	ns.lang = ns.db.lang or ns.DEFAULTS.lang
	ns.realLetters = ns.db.realLetters == true

	registerSlashCommands()
	Core.hookFogOfWar()
	Core.hookQuestieTracker()
	if ns.UI and ns.UI.init then
		ns.UI.init()
	end
	-- First run on a non-Turkish client: say once how to open the panel and how to switch to Turkish
	if freshInstall and ns.lang ~= "tr" then
		Core.print("Type /nf to open the panel. Türkçe arayüz için: /nf lang tr")
	end
	-- Release the unused client's static overlay table after login to keep live Lua memory lean
	if ns.isForever then
		ns.MAP_OVERLAYS_CLASSIC = nil
	else
		ns.MAP_OVERLAYS_FOREVER = nil
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			pcall(Core.hookFogOfWar)
			pcall(Core.hookQuestieTracker)
			pcall(snapshotCurrentZone)
			pcall(syncFromBlizzUserWaypoint)
		end)
		-- TomTom loaded and no arrow choice saved yet: ask once, after the loading screen
		C_Timer.After(3, function()
			local ok, err = pcall(Core.maybeAskNavArrow)
			if not ok then
				Core.print("Error (TomTom): " .. tostring(err))
			end
		end)
	end
end)

on("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	Core.clearExploreCache()
	Core.hookFogOfWar()
	Core.hookQuestieTracker()
	snapshotCurrentZone()
	-- Only at login: at a later loading screen (a zeppelin) an old pin would replace the target the player chose since
	if isLogin or isReload then syncFromBlizzUserWaypoint() end
	Core.updateCorpseWaypoint(true)
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end)

on("PLAYER_DEAD", function()
	local mapID, nx, ny = Core.getPlayerMapAndPos()
	if mapID and nx and ny then
		savedDeathLoc = { mapID = mapID, nx = nx, ny = ny }
	end
	Core.updateCorpseWaypoint(false)
end)

on("PLAYER_ALIVE", function()
	Core.updateCorpseWaypoint(true)
	if ns.UI and ns.UI.scheduleRefresh then ns.UI.scheduleRefresh() end
end)

on("PLAYER_UNGHOST", function()
	Core.updateCorpseWaypoint(true)
	if ns.UI and ns.UI.scheduleRefresh then ns.UI.scheduleRefresh() end
end)

on("CORPSE_IN_RANGE", function()
	Core.updateCorpseWaypoint(true)
end)

on("CORPSE_OUT_OF_RANGE", function()
	Core.updateCorpseWaypoint(true)
end)

on("MAP_EXPLORATION_UPDATED", function() updateExploration(true) end)
-- A look at the map after a change of subzone, a moment later and once for a quick row of them
local zoneChanges = 0
on("ZONE_CHANGED", function()
	if ns.UI and ns.UI.noteRoom then ns.UI.noteRoom() end
	if not (C_Timer and C_Timer.After) then return updateExploration(false) end
	zoneChanges = zoneChanges + 1
	local this = zoneChanges
	C_Timer.After(0.25, function()
		if this == zoneChanges then pcall(updateExploration, false) end
	end)
end)

on("ZONE_CHANGED_INDOORS", function()
	if ns.UI and ns.UI.noteRoom then ns.UI.noteRoom() end
end)

on("ZONE_CHANGED_NEW_AREA", function()
	if ns.UI and ns.UI.noteRoom then ns.UI.noteRoom() end
	Core.clearExploreCache()
	snapshotCurrentZone()
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end)

on("SKILL_LINES_CHANGED", function()
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end)

local function computeQuestLogSignatures()
	local ids, full = {}, {}
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local okN, n = pcall(C_QuestLog.GetNumQuestLogEntries)
		if okN and type(n) == "number" and not ns.isSecret(n) then
			for i = 1, n do
				local okI, info = pcall(C_QuestLog.GetInfo, i)
				if okI and type(info) == "table" and not info.isHeader and type(info.questID) == "number" and info.questID > 0 then
					local qid = info.questID
					ids[#ids + 1] = tostring(qid)
					full[#full + 1] = tostring(qid) .. (Core.isQuestComplete(qid) and "!" or "")
				end
			end
			return table.concat(ids, ","), table.concat(full, ",")
		end
	end
	if GetNumQuestLogEntries and GetQuestLogTitle then
		local okN, n = pcall(GetNumQuestLogEntries)
		if okN and type(n) == "number" and not ns.isSecret(n) then
			for i = 1, n do
				local okT, _, _, _, isHeader, _, isComplete, _, qid = pcall(GetQuestLogTitle, i)
				if okT and not isHeader and type(qid) == "number" and qid > 0 then
					ids[#ids + 1] = tostring(qid)
					full[#full + 1] = tostring(qid) .. ((isComplete == 1) and "!" or "")
				end
			end
			return table.concat(ids, ","), table.concat(full, ",")
		end
	end
	return nil, nil
end

local function onQuestChanged()
	PerfCache.logSig = nil
	PerfCache.logIdsSig = nil
	Core.clearQuestCache()
	if Focus.questId and not Core.isQuestInLog(Focus.questId) then
		Focus.questId = nil
		Focus.source = nil
	end
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end

-- QUEST_LOG_UPDATE fires on every mob kill / loot / progress tick and in bursts at login:
-- preserve all 44-zone caches when the active quest set & completion states did not change!
local function onQuestLogUpdate()
	local idsSig, fullSig = computeQuestLogSignatures()
	if idsSig ~= nil then
		if PerfCache.logSig ~= nil and fullSig == PerfCache.logSig then
			-- Objective counter tick only: keep all zone caches warm!
			if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
				and ns.UI and ns.UI.scheduleRefresh then
				ns.UI.scheduleRefresh()
			end
			return
		end
		local idsChanged = (PerfCache.logIdsSig == nil) or (idsSig ~= PerfCache.logIdsSig)
		PerfCache.logIdsSig = idsSig
		PerfCache.logSig = fullSig
		Core.clearQuestCache(false, not idsChanged)
	else
		Core.clearQuestCache()
	end
	if Focus.questId and not Core.isQuestInLog(Focus.questId) then
		Focus.questId = nil
		Focus.source = nil
	end
	if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
		if ns.UI and ns.UI.scheduleRefresh then ns.UI.scheduleRefresh() end
	else
		if ns.UI and ns.UI.updateTimersOnly then ns.UI.updateTimersOnly() end
	end
end

on("QUEST_TURNED_IN", onQuestChanged)
on("QUEST_ACCEPTED", onQuestChanged)
on("QUEST_REMOVED", onQuestChanged)
-- The whole log is read for it, and the game sends bursts of it: one look per frame is enough
local logUpdatePending = false
on("QUEST_LOG_UPDATE", function()
	if not (C_Timer and C_Timer.After) then return onQuestLogUpdate() end
	if logUpdatePending then return end
	logUpdatePending = true
	C_Timer.After(0, function()
		logUpdatePending = false
		onQuestLogUpdate()
	end)
end)
on("PLAYER_LEVEL_UP", onQuestChanged)

on("SUPER_TRACKING_CHANGED", function()
	if Focus.syncing then return end
	local st = getSuperTrackedQuestID()
	if st and Core.isQuestInLog(st) then
		Focus.questId = st
		Focus.source = "supertrack"
	elseif not getQuestieTrackerFocus() then
		Focus.questId = nil
		Focus.source = nil
	end
	if ns.UI and ns.UI.onQuestFocused then
		ns.UI.onQuestFocused(Core.getFocusedQuestID(), "supertrack")
	end
end)

on("PLAYER_REGEN_DISABLED", function()
	if ns.UI and ns.UI.setCombatState then ns.UI.setCombatState(true) end
end)

on("PLAYER_REGEN_ENABLED", function()
	if ns.UI and ns.UI.setCombatState then ns.UI.setCombatState(false) end
end)

on("USER_WAYPOINT_UPDATED", syncFromBlizzUserWaypoint)
