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

function Core.print(msg)
	local text = "|cff4fc3f7Navigator Forever:|r " .. T(tostring(msg))
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage(text)
	end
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

function Core.getZoneAnalysis(mapID, liveArtID)
	if not mapID then return nil end
	if not liveArtID and C_Map and C_Map.GetMapArtID then
		local ok, aid = pcall(C_Map.GetMapArtID, mapID)
		if ok and aid and not ns.isSecret(aid) then liveArtID = aid end
	end
	local artID = Explore.getZoneArtID(mapID, ns.isForever, liveArtID)
	local artData = Explore.getArtData(artID, ns.isForever)
	if not artData then return nil end
	local explored = Core.getExploredTextures(mapID)
	local resolver = C_Map and C_Map.GetAreaInfo or nil
	return Explore.analyzeZone(artData, explored, resolver)
end

-- Aggregate exploration progress across all open-world zones (Azeroth total + zone counts)
function Core.getWorldSummary()
	local z2a = ns.isForever and ns.ZONE_ART_FOREVER or ns.ZONE_ART_CLASSIC
	if not z2a then return nil end
	local totalAreas, exploredAreas, totalZones, doneZones = 0, 0, 0, 0
	for zid, artID in pairs(z2a) do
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
	return {
		explored = exploredAreas,
		total = totalAreas,
		percent = pct,
		doneZones = doneZones,
		totalZones = totalZones,
	}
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

function Core.clearQuestCache()
	for k in pairs(questCache) do
		questCache[k] = nil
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

	local zoneQuests = m.Journey.zoneMap[areaId]
	if type(zoneQuests) ~= "table" then
		questCache[mapID] = false
		return nil
	end

	local QDB = m.DB
	local DS = QDB.DoableStates
	local hidden = m.Corrections and m.Corrections.hiddenQuests
	local hideOnMap = m.Blacklist and m.Blacklist.HIDE_ON_MAP
	local pointers = QDB.QuestPointers

	local completed, available, active, locked = 0, 0, 0, 0
	local missing = {}

	for qid in pairs(zoneQuests) do
		local qidNum = tonumber(qid)
		if qidNum and (not pointers or pointers[qidNum]) then
			local isHidden = hidden and hidden[qidNum] and hidden[qidNum] ~= hideOnMap
			local isEvent = m.Event and m.Event.IsEventQuest and m.Event.IsEventQuest(qidNum)
			local isRep = (QDB.IsRepeatable and QDB.IsRepeatable(qidNum))
				or (QDB.IsDailyQuest and QDB.IsDailyQuest(qidNum))
				or (QDB.IsWeeklyQuest and QDB.IsWeeklyQuest(qidNum))

			if not isHidden and not isRep and not isEvent then
				local okV, _, _, state = pcall(QDB.IsDoableVerbose, qidNum, false, true, false)
				if okV then
					if state == DS.COMPLETED
						or state == DS.NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED
						or state == DS.EXCLUSIVE_COMPLETED
						or isQuestCompletedAPI(qidNum) then
						completed = completed + 1
					elseif state == DS.AVAILABLE
						or state == DS.QUEST_LOG
						or state == DS.EXCLUSIVE_IN_QUEST_LOG
						or state == DS.PARENT_ACTIVE
						or state == DS.NO_PREQUESTSINGLE
						or state == DS.NO_PREQUESTGROUP
						or state == DS.PARENT_INACTIVE then
						local status, prio
						if state == DS.QUEST_LOG or state == DS.EXCLUSIVE_IN_QUEST_LOG or state == DS.PARENT_ACTIVE or isQuestOnLogAPI(qidNum) then
							active = active + 1
							status, prio = "active", 2
						elseif state == DS.AVAILABLE then
							available = available + 1
							status, prio = "available", 1
						else
							locked = locked + 1
							status, prio = "locked", 3
						end
						local qName, qLvl = queryQuestNameAndLevel(QDB, qidNum)
						local preList = getQuestPreIDs(QDB, qidNum)
						local nextId = getQuestNextID(QDB, qidNum)
						local hasPre = preList ~= nil and #preList > 0
						local hasNext = nextId > 0 and (not hidden or not hidden[nextId])
						local isChain = hasPre or hasNext
						local isChainStart = hasNext and not hasPre
						local preHintName, preHintLvl = nil, 0
						if hasPre then
							-- Prefer the first uncompleted prerequisite as the visible hint
							local pickId = preList[1]
							for pi = 1, #preList do
								local pid = preList[pi]
								if type(pid) == "number" and pid > 0 and not isQuestCompletedAPI(pid) then
									pickId = pid
									break
								end
							end
							if type(pickId) == "number" and pickId > 0 then
								preHintName, preHintLvl = queryQuestNameAndLevel(QDB, pickId)
							end
						end
						local xp, money, repText = queryQuestRewardsCompact(m, qidNum)
						missing[#missing + 1] = {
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
						}
					end
				end
			end
		end
	end

	local total = completed + available + active + locked
	if total == 0 then
		questCache[mapID] = false
		return nil
	end

	table.sort(missing, function(a, b)
		if a.prio ~= b.prio then return a.prio < b.prio end
		if a.level ~= b.level then return a.level < b.level end
		return a.name < b.name
	end)

	local summary = {
		mapID = mapID,
		areaId = areaId,
		completed = completed,
		available = available,
		active = active,
		locked = locked,
		remaining = available + active + locked,
		total = total,
		percent = math.floor((completed / total) * 100 + 0.5),
		missing = missing,
	}
	questCache[mapID] = summary
	return summary
end

-- Detailed chain, reward, and (when includeFull=true) description + starter/finisher info for a quest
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
			if type(pid) == "number" and pid > 0 then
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

	-- Walk backward to locate the first uncompleted starter quest in the chain (for locked quests)
	local chainRoot = nil
	if #preQuests > 0 then
		local backVis = { [questId] = true }
		local walkId = questId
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
		if walkId ~= questId then
			local rn, rl = queryQuestNameAndLevel(QDB, walkId)
			chainRoot = {
				id = walkId,
				name = rn,
				level = rl,
				loc = Core.resolveQuestStartLocation(walkId, preferredMapID),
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

	local reqLevel, objLines, startLoc, finishLoc = nil, nil, nil, nil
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
		startLoc = Core.resolveQuestStartLocation(questId, preferredMapID)
		finishLoc = Core.resolveQuestFinishLocation(questId, preferredMapID)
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
		xp = xp,
		money = money,
		repText = repText,
		items = items,
		startLoc = startLoc,
		finishLoc = finishLoc,
	}
end

function Core.isQuestInLog(qid)
	return isQuestOnLogAPI(qid)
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
-- Blizzard next-waypoint, nearest live Questie objective icon, or starter/finisher NPC fallback).
function Core.resolveActiveQuestNavTarget(questId, preferredMapID)
	if type(questId) ~= "number" or questId <= 0 then return nil end
	local title = Core.getQuestTitle(questId) or ("Quest #" .. tostring(questId))
	local pMap, px, py = Core.getPlayerMapAndPos()
	local prefMap = preferredMapID or pMap

	local isComplete = false
	if C_QuestLog and C_QuestLog.IsComplete then
		local okC, comp = pcall(C_QuestLog.IsComplete, questId)
		if okC and not ns.isSecret(comp) and comp then isComplete = true end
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

	-- 2. If complete, route straight to Turn-in NPC via Questie DB
	if isComplete then
		local fin = Core.resolveQuestFinishLocation(questId, prefMap)
		if fin then
			local lbl = L("Teslim: ", "Turn in: ") .. title .. (fin.giverName and (" (" .. fin.giverName .. ")") or "")
			return { mapID = fin.mapID, nx = fin.nx, ny = fin.ny, label = lbl }
		end
	end

	-- 3. Live Questie world-map objective / turn-in icons for this quest (pick nearest on player's map first)
	if QuestieLoader and QuestieLoader.ImportModule then
		local okM, QMap = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieMap")
		if okM and type(QMap) == "table" and type(QMap.questIdFrames) == "table" then
			local frameMap = QMap.questIdFrames[questId]
			if type(frameMap) == "table" then
				local best, bestScore = nil, 1e12
				for _, ref in pairs(frameMap) do
					local f = (type(ref) == "string") and _G[ref] or ref
					local tf = type(f)
					if (tf == "table" or tf == "userdata") and not f.miniMapIcon and not f.hidden and type(f.data) == "table" then
						local fx, fy = tonumber(f.x), tonumber(f.y)
						local fMap = tonumber(f.UiMapID) or prefMap
						if fMap and fx and fy and fx > 0 and fx <= 100 and fy > 0 and fy <= 100 then
							local typ = f.data.Type
							local want = isComplete and (typ == "complete") or (typ ~= "available")
							if want then
								local nx, ny = fx / 100, fy / 100
								local score = (fMap == pMap and 0 or (fMap == prefMap and 1000 or 10000))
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
				if best then return best end
			end
		end
	end

	-- 4. Fallback: Turn-in or Quest Giver location from Questie DB
	local loc = Core.resolveQuestStartLocation(questId, prefMap) or Core.resolveQuestFinishLocation(questId, prefMap)
	if loc then
		local lbl = title .. (loc.giverName and (" (" .. loc.giverName .. ")") or "")
		return { mapID = loc.mapID, nx = loc.nx, ny = loc.ny, label = lbl }
	end
	return nil
end

-- Open quest in Blizzard's native Quest Log Details (when active in log) or Questie's Quest Details viewer (when not yet accepted)
function Core.openQuestDetails(questId)
	if not questId then return false end
	if isQuestOnLogAPI(questId) then
		if QuestMapFrame_OpenToQuestDetails then
			local ok = pcall(QuestMapFrame_OpenToQuestDetails, questId)
			if ok then return true end
		end
		if QuestMapFrame_ShowQuestDetails then
			local ok = pcall(QuestMapFrame_ShowQuestDetails, questId)
			if ok then return true end
		end
		if C_QuestLog and C_QuestLog.GetLogIndexForQuestID and SelectQuestLogEntry then
			local okIdx, idx = pcall(C_QuestLog.GetLogIndexForQuestID, questId)
			if okIdx and type(idx) == "number" and idx > 0 then
				if ShowUIPanel and QuestLogFrame then pcall(ShowUIPanel, QuestLogFrame) end
				pcall(SelectQuestLogEntry, idx)
				if QuestLog_UpdateQuestDetails then pcall(QuestLog_UpdateQuestDetails) end
				return true
			end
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
							giverKind = kind,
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
										giverKind = kind,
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
		"TomTom yüklü. Navigator Forever hangi oku kullansın: kendi 3D pusulası mı, TomTom'un oku mu?\n\nSonra Ayarlar'dan ya da /nf ok ile değiştirebilirsin.",
		"TomTom is loaded. Which arrow should Navigator Forever use: its own 3D compass or TomTom's arrow?\n\nYou can change it later in Settings or with /nf arrow."
	))
	dlg.button1 = T(L("Navigator Pusulası", "Navigator Compass"))
	dlg.button2 = T(L("TomTom Oku", "TomTom Arrow"))
	StaticPopup_Show("NAVIGATORFOREVER_NAVARROW")
	return true
end

-- ---------------------------------------------------------------------------------------------
-- Waypoint & Auto-Next Explorer Routing

local function setNativeBlizzWaypoint(mapID, nx, ny)
	if not C_Map or not C_Map.SetUserWaypoint or not UiMapPoint or not UiMapPoint.CreateFromCoordinates then
		return false
	end
	if C_Map.CanSetUserWaypointOnMap then
		local ok, can = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
		if not ok or not can then return false end
	end
	local ok, pt = pcall(UiMapPoint.CreateFromCoordinates, mapID, nx, ny)
	if not ok or not pt then return false end
	local ok2 = pcall(C_Map.SetUserWaypoint, pt)
	if not ok2 then return false end
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
		pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
	end
	ns.setBlizzWaypoint = true
	return true
end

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

function Core.checkWaypointArrival(pMap, px, py)
	local target = ns.activeTarget
	if not target or target.isCorpse then return false end
	if not ns.db or ns.db.autoClearOnArrival == false then return false end
	if not pMap or not px or not py or pMap ~= target.mapID then return false end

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
		end
	end

	local label = target.label or Core.getMapName(target.mapID)
	Core.clearWaypoint(true)
	Core.print(string.format(
		L("Hedefe ulaşıldı: %s - navigasyon ve pin temizlendi.", "Arrived at %s - navigation & pin cleared."),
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
		startedNear = isStartedNear(mapID, nx, ny),
	}
	setNativeBlizzWaypoint(mapID, nx, ny)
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

function Core.guideNearest(mapID, silentEmpty)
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
	if not okW or not pt or not pt.uiMapID or not pt.position or not pt.position.GetXY then return end
	local okXY, bx, by = pcall(pt.position.GetXY, pt.position)
	if not okXY or type(bx) ~= "number" or type(by) ~= "number" then return end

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

local function onExplorationUpdated()
	local mapID = select(1, Core.getPlayerMapAndPos())
	if mapID then
		local analysis = Core.getZoneAnalysis(mapID)
		if analysis then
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
					targetDiscovered = true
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
				if targetDiscovered then
					if ns.db and ns.db.autoNextWaypoint and analysis.remaining > 0 then
						Core.guideNearest(mapID, true)
					else
						Core.clearWaypoint(true)
					end
				end
			end
		end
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
			Core.print(L("Kullanım: /nf ok pusula||tomtom", "Usage: /nf arrow compass||tomtom"))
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
		Core.print(ns.realLetters
			and L("Gerçek Türkçe harfler (ş ğ ı): AÇIK", "Real Turkish letters: ON")
			or L("Uyumlu Türkçe harfler (s g i): AÇIK", "Compatible Turkish letters (s g i): ON"))
		if ns.UI and ns.UI.refreshAll then ns.UI.refreshAll() end
	elseif cmd == "reset" or cmd == "sifirla" then
		ns.db.mapScale = 1.0
		ns.db.infoBarScale = 1.0
		ns.db.infoBarOffset = nil
		ns.db.hudPoint = nil
		if ns.UI and ns.UI.applyMapScale then ns.UI.applyMapScale() end
		if ns.UI and ns.UI.resetHudPosition then ns.UI.resetHudPosition() end
		if ns.UI and ns.UI.resetInfoBarPosition then ns.UI.resetInfoBarPosition() end
		Core.print(L("Harita ölçeği ve konumlar sıfırlandı.", "Map scale and positions reset."))
	else
		Core.print(L(
			"Komutlar: /nf (panel) | /nf gorev | /nf meslek | /nf ayar | /nf siradaki | /nf tur | /nf durum | /nf sis | /nf nokta | /nf ikon | /nf stil | /nf way X Y | /nf temizle | /nf ok pusula||tomtom | /nf dil tr|en | /nf harf | /nf sifirla",
			"Commands: /nf (panel) | /nf quests | /nf prof | /nf settings | /nf next | /nf tour | /nf status | /nf fog | /nf pins | /nf icon | /nf style | /nf way X Y | /nf clear | /nf arrow compass||tomtom | /nf lang tr|en | /nf letters | /nf reset"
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
	ns.db = NavigatorForeverDB
	ns.lang = ns.db.lang or ns.DEFAULTS.lang
	ns.realLetters = ns.db.realLetters == true

	registerSlashCommands()
	Core.hookFogOfWar()
	if ns.UI and ns.UI.init then
		ns.UI.init()
	end
	-- First run on a non-Turkish client: say once how to open the panel and how to switch to Turkish
	if freshInstall and ns.lang ~= "tr" then
		Core.print("Type /nf to open the panel. Türkçe arayüz için: /nf dil tr")
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			pcall(Core.hookFogOfWar)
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

on("PLAYER_ENTERING_WORLD", function()
	Core.hookFogOfWar()
	snapshotCurrentZone()
	syncFromBlizzUserWaypoint()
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

on("MAP_EXPLORATION_UPDATED", onExplorationUpdated)
on("ZONE_CHANGED", function()
	onExplorationUpdated()
	if C_Timer and C_Timer.After then
		C_Timer.After(0.25, function() pcall(onExplorationUpdated) end)
	end
end)

on("ZONE_CHANGED_NEW_AREA", function()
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

local function onQuestChanged()
	Core.clearQuestCache()
	if ns.UI and ns.UI.scheduleRefresh then
		ns.UI.scheduleRefresh()
	end
end

on("QUEST_TURNED_IN", onQuestChanged)
on("QUEST_ACCEPTED", onQuestChanged)
on("QUEST_REMOVED", onQuestChanged)
on("QUEST_LOG_UPDATE", onQuestChanged)
on("PLAYER_LEVEL_UP", onQuestChanged)

on("PLAYER_REGEN_DISABLED", function()
	if ns.UI and ns.UI.setCombatState then ns.UI.setCombatState(true) end
end)

on("PLAYER_REGEN_ENABLED", function()
	if ns.UI and ns.UI.setCombatState then ns.UI.setCombatState(false) end
end)

on("USER_WAYPOINT_UPDATED", syncFromBlizzUserWaypoint)
