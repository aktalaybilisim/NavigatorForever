-- Fake-game simulator for NavigatorForever: loads all TOC files in order, tests WoW Forever (16001)
-- and Classic Era (11509) code paths, fog reveal hook, discovery pins, auto-next explorer tour,
-- continent badges, tracker HUD and slash commands.
local dir, files, ADDON = "%DIR%", %FILES%, "%ADDON%"
local clock = 1000
local frames, chatLog, timers = {}, {}, {}

local function expect(ok, what)
	if not ok then error("FAILED: " .. what, 2) end
	print("  ok  " .. what)
end

local FIELDS = { Text = true, TabSystem = true, NineSlice = true, Bg = true, TitleText = true, CloseButton = true, WorldMapTrackingPinButton = true, Instructions = true }
local function frameStub(name)
	local f = { _name = name, _alpha = 1, _scale = 1, _shown = false, _children = {}, _textures = {} }
	frames[#frames + 1] = f
	return setmetatable(f, { __index = function(_, k)
		if k == "SetScript" then return function(self, ev, fn) self["_" .. ev] = fn end end
		if k == "GetScript" then return function(self, ev) return self["_" .. ev] end end
		if k == "HookScript" then return function(self, ev, fn)
			local old = self["_" .. ev]
			self["_" .. ev] = function(...) if old then old(...) end fn(...) end
		end end
local VALID_EVENTS = {
	PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true,
	PLAYER_DEAD = true, PLAYER_ALIVE = true, PLAYER_UNGHOST = true,
	CORPSE_IN_RANGE = true, CORPSE_OUT_OF_RANGE = true,
	MAP_EXPLORATION_UPDATED = true, ZONE_CHANGED = true, ZONE_CHANGED_NEW_AREA = true,
	SKILL_LINES_CHANGED = true,
	QUEST_TURNED_IN = true, QUEST_ACCEPTED = true, QUEST_REMOVED = true, QUEST_LOG_UPDATE = true,
	PLAYER_LEVEL_UP = true,
	PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true,
	USER_WAYPOINT_UPDATED = true,
	SUPER_TRACKING_CHANGED = true,
	TAXIMAP_OPENED = true, TAXIMAP_CLOSED = true, HEARTHSTONE_BOUND = true, UI_INFO_MESSAGE = true,
	PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true,
}
		if k == "RegisterEvent" then return function(self, ev)
			if not VALID_EVENTS[ev] then error("Attempt to register unknown event: " .. tostring(ev), 2) end
			self._events = self._events or {}
			self._events[ev] = true
		end end
		if k == "UnregisterEvent" then return function(self, ev) if self._events then self._events[ev] = nil end end end
		if k == "CreateTexture" then return function(self)
			local t = frameStub()
			self._textures[#self._textures + 1] = t
			return t
		end end
		if k == "CreateMaskTexture" then return function(self)
			local m = frameStub()
			self._masks = self._masks or {}
			self._masks[#self._masks + 1] = m
			return m
		end end
		if k == "SetTexture" then return function(self, tex) self._tex = tex; self._atlas = nil end end
		if k == "SetAtlas" then return function(self, atlas) self._atlas = atlas; self._tex = nil end end
		if k == "SetPoint" then return function(self, ...) self._at = { ... } end end
		if k == "SetVertexColor" then return function(self, r, g, b) self._rgb = { r, g, b } end end
		if k == "SetTexCoord" then return function(self, l, r, t, b) self._tc = { l, r, t, b } end end
		if k == "SetRotation" then return function(self, rot) self._rot = rot end end
		if k == "AddMaskTexture" then return function(self, m) self._appliedMask = m end end
		if k == "CreateFontString" or k == "CreateAnimationGroup" then return function() return frameStub() end end
		if k == "SetFont" then return function(self, f, sz, fl) self._font, self._fontSize, self._fontFlags = f, sz, fl end end
		if k == "GetFont" then return function(self) return self._font, self._fontSize, self._fontFlags end end
		if k == "SetText" then return function(self, s) self._text = s end end
		if k == "GetText" then return function(self) return self._text end end
		if k == "SetTextColor" then return function(self, r, g, b) self._textColor = { r, g, b } end end
		if k == "SetDesaturated" then return function(self, v) self._desat = v and true or false end end
		if k == "SetChecked" then return function(self, v) self._checked = v and true or false end end
		if k == "GetChecked" then return function(self) return self._checked end end
		if k == "SetAlpha" then return function(self, a) self._alpha = a end end
		if k == "GetAlpha" then return function(self) return self._alpha end end
		if k == "SetScale" then return function(self, s) self._scale = s end end
		if k == "GetScale" or k == "GetEffectiveScale" then return function(self) return self._scale or 1 end end
		if k == "SetWidth" then return function(self, w) self._w = w end end
		if k == "SetHeight" then return function(self, h) self._h = h end end
		if k == "SetSize" then return function(self, w, h) self._w, self._h = w, h end end
		if k == "GetWidth" then return function(self) return self._w or 1002 end end
		if k == "GetHeight" then return function(self) return self._h or 668 end end
		if k == "GetLeft" then return function() return 100 end end
		if k == "GetTop" then return function() return 800 end end
		if k == "GetCenter" then return function() return 500, 400 end end
		if k == "GetPoint" then return function() return "TOP", nil, "TOP", 0, -110 end end
		if k == "GetFrameLevel" then return function(self) return self._level or 10 end end
		if k == "SetFrameLevel" then return function(self, l) self._level = l end end
		if k == "SetFrameStrata" then return function(self, st) self._strata = st end end
		if k == "GetFrameStrata" then return function(self) return self._strata or "MEDIUM" end end
		if k == "SetScrollChild" then return function(self, c) self._scrollChild = c end end
		if k == "SetVerticalScroll" then return function(self, v) self._vScroll = v or 0 end end
		if k == "GetVerticalScroll" then return function(self) return self._vScroll or 0 end end
		if k == "GetVerticalScrollRange" then return function(self)
			local ch = self._scrollChild and self._scrollChild._h or 0
			local vh = self._h or 340
			return math.max(0, ch - vh)
		end end
		if k == "IsShown" or k == "IsVisible" then return function(self) return self._shown == true end end
		if k == "IsMouseOver" then return function(self) return self._over == true end end
		if k == "Show" then return function(self)
			if not self._shown then self._shown = true; if self._OnShow then self._OnShow(self) end end
		end end
		if k == "Hide" then return function(self)
			if self._shown then self._shown = false; if self._OnHide then self._OnHide(self) end end
		end end
		if k == "SetShown" then return function(self, v)
			if v then self:Show() else self:Hide() end
		end end
		if k == "GetName" then return function(self) return self._name end end
		if k == "SetMouseClickEnabled" then return function(self, v) self._mouseClick = v and true or false end end
		if k == "SetMouseMotionEnabled" then return function(self, v) self._mouseMotion = v and true or false end end
		if k == "SetPropagateMouseMotion" then return function(self, v)
			if InCombatLockdown and InCombatLockdown() then
				combatBlocked = (combatBlocked or 0) + 1
				error("ADDON_ACTION_BLOCKED: SetPropagateMouseMotion in combat")
			end
			self._propMotion = v and true or false
		end end
		if k == "SetPassThroughButtons" then return function(self, ...)
			if InCombatLockdown and InCombatLockdown() then error("ADDON_ACTION_BLOCKED: SetPassThroughButtons in combat") end
			self._passThrough = { ... }
		end end
		if k == "SetMovable" then return function(self, v) self._movable = v and true or false end end
		if k == "IsMovable" then return function(self) return self._movable == true end end
		if k == "GetChildren" or k == "GetRegions" then return function() end end
		if FIELDS[k] or not k:match("^%u") then return nil end
		return function() end
	end })
end

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f._events and f._events[event] and f._OnEvent then f._OnEvent(f, event, ...) end
	end
end

local function runTimers(rounds)
	for _ = 1, rounds or 5 do
		local now = timers
		timers = {}
		if #now == 0 then return end
		for _, fn in ipairs(now) do
			local ok, err = pcall(fn)
			if not ok then error("timer error: " .. tostring(err)) end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Simulated WoW Forever 1.60.1 Game Environment

GetBuildInfo = function() return "1.60.1", "71309", "Dec 06 2026", 16001 end
GetLocale = function() return "enUS" end
GetTime = function() return clock end
time, date = os.time, os.date
CreateFrame = function(_, name, parent)
	local f = frameStub(name)
	if parent and parent._children then parent._children[#parent._children + 1] = f end
	if name then _G[name] = f end
	return f
end
UIParent = frameStub("UIParent")
GameFontNormal = { GetFont = function() return "Fonts\\FlareCustom.ttf", 12, "" end }
GameTooltip = frameStub("GameTooltip")
Minimap = frameStub("Minimap")
Minimap:SetSize(180, 180)
Minimap:Show()
Minimap.GetZoom = function() return 2 end
local mockMiniRadius = 180
local mockMiniRotate = false
local mockMiniShape = "SQUARE"
C_Minimap = {
	GetViewRadius = function() return mockMiniRadius end,
}
GetMinimapShape = function() return mockMiniShape end
GetCVarBool = function(name)
	if name == "rotateMinimap" then return mockMiniRotate end
	return false
end
IsIndoors = function() return false end
UISpecialFrames, StaticPopupDialogs = {}, {}
local popupLog = {}
StaticPopup_Show = function(which)
	popupLog[#popupLog + 1] = which
	print("  [popup] " .. tostring(which))
end
local function popupCount(which)
	local n = 0
	for _, w in ipairs(popupLog) do if w == which then n = n + 1 end end
	return n
end
-- Same as Blizzard's StaticPopup_OnClick (no selectCallbackByIndex): button1 -> OnAccept, button2 -> OnCancel(.., "clicked")
local function clickPopup(which, index)
	local d = StaticPopupDialogs[which]
	if index == 1 then
		local fn = d.OnAccept or d.OnButton1
		if fn then fn(nil, nil, nil) end
	elseif d.OnCancel then
		d.OnCancel(nil, nil, "clicked")
	end
end
tinsert, unpack = table.insert, unpack or table.unpack
InCombatLockdown = function() return false end
IsPlayerMoving = function() return false end
IsAltKeyDown = function() return false end
local mockShift = false
IsShiftKeyDown = function() return mockShift end
local mockCtrl = false
IsControlKeyDown = function() return mockCtrl end
IsModifierKeyDown = function() return mockCtrl end
MapCanvasMixin = { MouseAction = { Up = 1, Down = 2, Click = 3 } }
GetPlayerFacing = function() return 0 end
GetCursorPosition = function() return 600, 450 end
BackdropTemplateMixin = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chatLog[#chatLog + 1] = m; print("  [chat] " .. m) end }
UnitFactionGroup = function() return "Alliance" end
UnitLevel = function() return 10 end
local mockDead = false
local mockCorpsePos = nil
UnitIsDeadOrGhost = function() return mockDead end
UnitIsGhost = function() return mockDead end
GetUnitSpeed = function() return mockDead and 8.75 or 7.0 end
C_DeathInfo = {
	GetCorpseMapPosition = function(mapID)
		if mockCorpsePos and mockCorpsePos.mapID == mapID then
			return { GetXY = function() return mockCorpsePos.nx, mockCorpsePos.ny end }
		end
		return nil
	end,
}
SlashCmdList = {}

function hooksecurefunc(a, b, c)
	if type(a) == "string" then
		local name, hookFn = a, b
		local orig = _G[name]
		_G[name] = function(...)
			local r1, r2, r3 = orig(...)
			hookFn(...)
			return r1, r2, r3
		end
		return
	end
	local tbl, name, hookFn = a, b, c
	local orig = tbl[name]
	tbl[name] = function(...)
		local r1, r2, r3 = orig(...)
		hookFn(...)
		return r1, r2, r3
	end
end

C_Texture = {
	GetAtlasInfo = function(name)
		if name == "heavybronze-frame-basic" or name == "heavybronze-horz-cornerbracket-TL" or name == "heavybronze-horz-cornerbracket-BR"
			or name == "common-dropdown-c-button" or name == "checkbox-minimal" or name == "checkmark-minimal"
			or name == "QuestLog-main-background" or name == "questlog-frame" or name == "questlog-frame-filigree"
			or name == "questlog-frame-gradient-bottom" or name == "QuestLog-frame-devider"
			or name == "questlog-quest-glow-yellow" or name == "questlog-header-glow-yellow"
			or name == "questlog-icon-ticksquare" or name == "questlog-icon-checkmark-yellow"
			or name == "questlog-icon-setting" or name == "StoryHeader-BG"
			or name == "common-search-border-left" or name == "common-search-border-middle" or name == "common-search-border-right"
			or name == "TaxiNode_Alliance" or name == "Dungeon" or name == "Raid"
			or name:find("^ui%-castingbar%-") or name:find("^RedButton%-") then
			return { width = 32, height = 32 }
		end
		return nil
	end,
}

-- Mock WoW Forever 1.60+ GetProfessions (6 slots with nil gap at slot 3 = no Archaeology) + C_SkillInfo
local mockProfData = {
	[1] = { "Tailoring", nil, 210, 225, 0, 0, 197, 0 },
	[2] = { "Alchemy",   nil, 140, 150, 0, 0, 171, 0 },
	[4] = { "Fishing",   nil, 150, 225, 0, 0, 356, 25 },
	[6] = { "First Aid", nil, 150, 225, 0, 0, 129, 0 },
}
GetProfessions = function() return 1, 2, nil, 4, nil, 6 end
GetProfessionInfo = function(idx)
	local p = mockProfData[idx]
	if not p then return nil end
	return p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8]
end
C_SkillInfo = {
	GetSkillLineInfoByID = function(id)
		if id == 356 then return { skillRank = 150, maxSkillRank = 225, skillModifier = 25 } end
		return nil
	end,
}

-- Mocked Questie runtime modules for per-zone quest completion & quest-giver routing tests
local mockCompletedQuests = { [1001] = true }
local mockReadyTurnIn = { [1008] = true }
-- Running quest timers, as Forever's C_QuestLog.GetQuestTimers lists them
local mockQuestTimers = {}
local mockTimeAllowed = {}
-- What the game reports for a quest's objectives (C_QuestLog.GetQuestObjectives)
local mockQuestObjectives = {
	[1102] = {
		{ text = "0/4 Thick Leather", type = "item", finished = false, numFulfilled = 0, numRequired = 4 },
		{ text = "12/12 Iron Bar", type = "item", finished = true, numFulfilled = 12, numRequired = 12 },
	},
}
local mockQuestTitles = {
	[1001] = "A Threat Within",
	[1002] = "Kobold Camp Cleanup",
	[1003] = "Gold Dust Exchange",
	[1004] = "Bounty on Garrick Padfoot",
	[1008] = "Return to Marshal Dughan",
}
C_QuestLog = {
	IsQuestFlaggedCompleted = function(id) return mockCompletedQuests[id] == true end,
	IsOnQuest = function(id) return id == 1003 or id == 1008 or id == 1102 end,
	GetQuestObjectives = function(id) return mockQuestObjectives[id] end,
	GetQuestTimers = function() return mockQuestTimers end,
	GetTimeAllowed = function(id) local t = mockTimeAllowed[id]; if t then return t, 0 end end,
	GetTitleForQuestID = function(id) return mockQuestTitles[id] end,
	IsComplete = function(id) return mockReadyTurnIn[id] == true end,
	GetNumQuestLogEntries = function() return 45, 40 end,
	GetMaxNumQuestsCanAccept = function() return 40 end,
	GetNextWaypoint = function(id)
		if id == 1003 then return 1429, 0.56, 0.48 end
		return nil
	end,
	GetSelectedQuest = function() return 1003 end,
}

local mockOpenedBlizzQuest = nil
QuestMapFrame_OpenToQuestDetails = function(qid)
	mockOpenedBlizzQuest = qid
	if QuestMapFrame and QuestMapFrame.DetailsFrame then QuestMapFrame.DetailsFrame:Show() end
end
QuestMapFrame_ReturnFromQuestDetails = function()
	if QuestMapFrame and QuestMapFrame.DetailsFrame then QuestMapFrame.DetailsFrame:Hide() end
	if QuestMapFrame and QuestMapFrame.QuestsFrame then QuestMapFrame.QuestsFrame:Show() end
end
local mockOpenedQuestieDetail = nil
-- Questie's dungeon table: [dungeon area] = { name, alternative areas, _, entrances { zone area, x, y } }
local mockQuestieDungeons = {
	[16842] = { "Krol'dok Stronghold", { 16843 }, nil, { { 16700, 37.5, 37.3 } } },
	[1581] = { "The Deadmines", {}, nil, { { 40, 42.5, 71.7 } } },
}
-- Questie before 12.19: IsDoableVerbose(questId, debugPrint, returnText, returnBrief); since then without debugPrint
mockOldQuestie = false -- a global: the main chunk is at its limit of 200 locals
local mockQuestieMods = {
	QuestieSearchResults = {
		GetDetailFrame = function(_, kind, id) mockOpenedQuestieDetail = kind .. ":" .. tostring(id) end,
	},
	ZoneDB = {
		GetAreaIdByUiMapId = function(_, mid) if mid == 1429 then return 12 elseif mid == 2548 then return 16700 end return nil end,
		GetDungeons = function() return mockQuestieDungeons end,
		GetDungeonLocation = function(_, aid) return mockQuestieDungeons[aid] and mockQuestieDungeons[aid][4] end,
		GetLocalizedDungeonName = function(_, aid) return mockQuestieDungeons[aid] and mockQuestieDungeons[aid][1] end,
		GetUiMapIdByAreaId = function(_, aid) if aid == 12 then return 1429 end return nil end,
	},
	QuestieJourney = {
		zoneMap = {
			[12] = { [1001] = true, [1002] = true, [1003] = true, [1004] = true, [1005] = true, [1006] = true },
			[16700] = { [1101] = true, [1105] = true, [1106] = true, [1107] = true },
			[16842] = { [1102] = true },
			[16843] = { [1103] = true },
			[1581] = { [1104] = true },
		},
	},
	QuestieDB = {
		DoableStates = {
			AVAILABLE = 0, COMPLETED = 1, QUEST_LOG = 2, BLACKLISTED = 3, WRONG_RACE = 6,
			NO_PREQUESTSINGLE = 7, WRONG_CLASS = 8, NO_PREQUESTGROUP = 11, PARENT_INACTIVE = 12,
			NEXTQUESTINCHAIN_ACTIVE_OR_COMPLETED = 13, EXCLUSIVE_COMPLETED = 14, EXCLUSIVE_IN_QUEST_LOG = 15,
			PARENT_ACTIVE = 5,
		},
		QuestPointers = { [1001] = 1, [1002] = 1, [1003] = 1, [1004] = 1, [1005] = 1, [1006] = 1, [1101] = 1, [1102] = 1, [1103] = 1, [1104] = 1, [1105] = 1, [1106] = 1, [1107] = 1 },
		IsRepeatable = function(id) return id == 1005 end,
		IsDailyQuest = function() return false end,
		IsWeeklyQuest = function() return false end,
		IsGroupQuest = function(id) return id == 1101 end, -- elite
		IsRaidQuest = function() return false end,
		IsDoableVerbose = function(id, a, b)
			local returnText = a
			if mockOldQuestie then returnText = b end
			if not returnText then return nil, nil, 0 end -- Questie names the reason only along with a text
			if mockCompletedQuests[id] then return false, nil, 1 end
			if id == 1002 then return true, nil, 0 end -- available
			if id == 1003 then return false, nil, 2 end -- active in log
			if id == 1004 then return false, nil, 7 end -- prequest missing
			if id == 1006 then return false, nil, 6 end -- wrong race (excluded)
			if id == 1102 then return false, nil, 2 end -- Krol'dok Stronghold quest in the Quest Log
			return false, nil, 0
		end,
		QueryQuestSingle = function(id, field)
			local names = { [1001] = "A Threat Within", [1002] = "Kobold Camp Cleanup", [1003] = "Gold Dust Exchange", [1004] = "Bounty on Garrick Padfoot",
				[1101] = "Not My Circus", [1102] = "Key Ingredients", [1103] = "Krol'dok No More", [1104] = "Red Silk Bandanas" }
			local lvls = { [1001] = 1, [1002] = 3, [1003] = 7, [1004] = 5, [1101] = 38, [1102] = 41, [1103] = 44, [1104] = 17 }
			if field == "name" then return names[id] end
			if field == "questLevel" then return lvls[id] end
			if field == "requiredLevel" then return id == 1004 and 4 or 1 end
			if field == "objectivesText" and id == 1004 then return { "Kill Garrick Padfoot and bring his head to Deputy Willem." } end
			if field == "objectivesText" and id == 1101 then return { "Bring 10 Briny Seafood Stew to Jasper Geartoggle in Powderfuse Landing." } end
			if field == "startedBy" and id == 1002 then return { { 823 }, nil, nil } end
			if field == "startedBy" and id == 1106 then return { { 900 }, nil, nil } end -- a Horde quest giver
			if field == "startedBy" and id == 1107 then return { nil, nil, { 5001 } } end -- starts from an item
			if field == "finishedBy" and id == 1107 then return { { 902 }, nil } end -- taken back by a Horde NPC
			if field == "finishedBy" and id == 1002 then return { { 823 }, nil } end
			if field == "nextQuestInChain" and id == 1002 then return 1004 end
			if field == "preQuestSingle" and id == 1004 then return { 1002 } end
			return nil
		end,
		QueryNPCSingle = function(id, field)
			if id == 823 and field == "name" then return "Deputy Willem" end
			if id == 823 and field == "spawns" then return { [12] = { { 48.2, 42.6 } } } end
			if (id == 900 or id == 902) and field == "friendlyToFaction" then return "H" end
			return nil
		end,
		QueryObjectSingle = function() return nil end,
	},
	QuestieCorrections = { hiddenQuests = {} },
	QuestieEvent = { IsEventQuest = function() return false end },
	QuestieQuestBlacklist = { HIDE_ON_MAP = 1 },
	QuestXP = {
		GetQuestLogRewardXP = function(_, id) return id == 1002 and 1250 or 650 end,
		GetQuestRewardMoney = function(id) return id == 1002 and 3500 or 1200 end,
	},
	QuestieReputation = {
		GetReputationReward = function(id)
			if id == 1002 then return { { 72, 250 } } end
			if id == 1102 then return { { 1, 1 } } end
			if id == 1105 then return { { 76, 250 } } end -- +250 Orgrimmar
			return {}
		end,
		GetReputationRewardString = function(tbl)
			if tbl[1] and tbl[1][1] == 1 then
				return "+37.5 Horde / +37.5 Undercity / +37.5 Orgrimmar / +37.5 Thunder Bluff / +150 Darkspear Trolls / +300 Earthen Ring"
			end
			return "+250 Stormwind"
		end,
	},
	QuestieMap = {
		questIdFrames = {},
		manualFrames = {},
	},
}
QuestieLoader = {
	ImportModule = function(_, name) return mockQuestieMods[name] end,
}

-- Simulated WorldMapFrame, Canvas and MapExplorationPinTemplate
local activeMapID = 1429 -- Elwynn Forest
local playerMapID = 1429
local playerX, playerY = 0.42, 0.65
local exploredState = {} -- [mapID] = array of explored overlay infos
local blizzWaypoint = nil
local superTracked = false

local canvasFrame = frameStub("WorldMapCanvas")
canvasFrame:SetSize(1002, 668)

local scrollContainer = frameStub("WorldMapScrollContainer")
scrollContainer.Child = canvasFrame
scrollContainer.GetCurrentLayerIndex = function() return 1 end

local questLogFrame = frameStub("QuestMapFrame")
questLogFrame:SetSize(333, 506)
questLogFrame:SetFrameLevel(20)
questLogFrame.QuestsFrame = frameStub("QuestMapQuestsFrame")
questLogFrame.QuestsFrame:Show()
questLogFrame.DetailsFrame = frameStub("QuestMapDetailsFrame")
questLogFrame.DetailsFrame:Hide()
questLogFrame:Show()
QuestMapFrame = questLogFrame

WorldMapFrame = frameStub("WorldMapFrame")
WorldMapFrame.BorderFrame = frameStub("WorldMapBorderFrame")
WorldMapFrame.ScrollContainer = scrollContainer
WorldMapFrame.QuestLog = questLogFrame
WorldMapFrame.GetCanvas = function() return canvasFrame end
WorldMapFrame.GetCanvasContainer = function() return scrollContainer end
WorldMapFrame.GetCanvasScale = function() return 1.0 end
WorldMapFrame.GetMapID = function() return activeMapID end
WorldMapFrame.IsMaximized = function() return false end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
WorldMapFrame.Maximize = function() end
WorldMapFrame.Minimize = function() end
WorldMapFrame.AddMaskableTexture = function() end
WorldMapFrame.GetPinFrameLevelsManager = function()
	return {
		GetValidFrameLevel = function(_, kind)
			if kind == "PIN_FRAME_LEVEL_MAP_EXPLORATION" then return 2002 end
			if kind == "PIN_FRAME_LEVEL_GROUP_MEMBER" then return 2600 end
			return 2650
		end,
	}
end
WorldMapFrame.SetMapID = function(self, id)
	activeMapID = id
	self:OnMapChanged()
end
WorldMapFrame._canvasClickHandlers = {}
WorldMapFrame.AddCanvasClickHandler = function(self, fn, prio)
	self._canvasClickHandlers[#self._canvasClickHandlers + 1] = { fn = fn, prio = prio or 0 }
end
WorldMapFrame.ProcessCanvasClickHandlers = function(self, button, nx, ny)
	for _, h in ipairs(self._canvasClickHandlers) do
		if h.fn(self, button, nx, ny) then return true end
	end
	return false
end
WorldMapFrame._pinActionHandlers = {}
WorldMapFrame.AddGlobalPinMouseActionHandler = function(self, fn, prio)
	self._pinActionHandlers[#self._pinActionHandlers + 1] = { fn = fn, prio = prio or 0 }
end
WorldMapFrame.ProcessGlobalPinMouseActionHandlers = function(self, action, button)
	for _, h in ipairs(self._pinActionHandlers) do
		if h.fn(self, action, button) then return true end
	end
	return false
end
ToggleWorldMap = function()
	WorldMapFrame:SetShown(not WorldMapFrame:IsShown())
end

local mapExplPin = frameStub("MapExplorationPin")
mapExplPin.GetMap = function() return WorldMapFrame end
mapExplPin.RefreshOverlays = function() end
mapExplPin.RemoveAllData = function() end

local blizzWetlandsPin = frameStub("BlizzDungeonPin")
blizzWetlandsPin:Show()
blizzWetlandsPin.GetPosition = function() return 0.478, 0.562 end

-- The game's own map pin (user waypoint)
local blizzMapPin = frameStub("BlizzMapPin")
blizzMapPin:Show()

-- Blizzard's dungeon entrance pin mixin: its tooltip names the entrance
GameTooltip.SetOwner = function(self, owner) self._owner = owner end
GameTooltip.GetOwner = function(self) return self._owner end
DungeonEntrancePinMixin = {
	OnMouseEnter = function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.name)
		GameTooltip:Show()
	end,
}

local blizzQuestObjPin = frameStub("BlizzQuestObjPin")
blizzQuestObjPin:Show()
blizzQuestObjPin.questID = 1003
blizzQuestObjPin._hovered = false
blizzQuestObjPin.IsMouseOver = function(self) return self._hovered end
blizzQuestObjPin.GetGlobalPosition = function() return 0.440, 0.580 end

local blizzQuestTurnInPin = frameStub("BlizzQuestTurnInPin")
blizzQuestTurnInPin:Show()
blizzQuestTurnInPin.questID = 1008
blizzQuestTurnInPin._hovered = false
blizzQuestTurnInPin.IsMouseOver = function(self) return self._hovered end
blizzQuestTurnInPin.GetGlobalPosition = function() return 0.421, 0.659 end

local blizzQuestBlobPin = frameStub("BlizzQuestBlobPin")
blizzQuestBlobPin:Show()
blizzQuestBlobPin.UpdateMouseOverTooltip = function(_, nx, ny)
	if activeMapID == 1429 and nx >= 0.35 and nx <= 0.48 and ny >= 0.50 and ny <= 0.62 then
		return 1003, 1
	end
	return nil, 0
end

local mockMouseFoci = {}
GetMouseFoci = function() return mockMouseFoci end

WorldMapFrame.EnumeratePinsByTemplate = function(_, tpl)
	local list = {}
	if tpl == "MapExplorationPinTemplate" then
		list = { mapExplPin }
	elseif tpl == "DungeonEntrancePinTemplate" and activeMapID == 1437 then
		list = { blizzWetlandsPin }
	elseif tpl == "WaypointLocationPinTemplate" and blizzWaypoint and blizzWaypoint.uiMapID == activeMapID then
		list = { blizzMapPin }
	elseif tpl == "QuestPinTemplate" and activeMapID == 1429 then
		list = { blizzQuestObjPin, blizzQuestTurnInPin }
	elseif tpl == "QuestBlobPinTemplate" and activeMapID == 1429 then
		list = { blizzQuestBlobPin }
	end
	local idx = 0
	return function()
		idx = idx + 1
		return list[idx]
	end
end

UiMapPoint = {
	CreateFromCoordinates = function(mapID, x, y)
		return { uiMapID = mapID, x = x, y = y, position = { GetXY = function() return x, y end } }
	end,
}
C_SuperTrack = {
	SetSuperTrackedUserWaypoint = function(v) superTracked = v and true or false end,
}
playerOuterPos = nil
C_Map = {
	GetBestMapForUnit = function() return playerMapID end,
	GetPlayerMapPosition = function(mapID)
		-- The player on a smaller map inside mapID (a town or a cave) still has a position on mapID
		local outer = playerOuterPos and playerOuterPos[mapID]
		if outer then return { GetXY = function() return outer[1], outer[2] end } end
		if mapID ~= playerMapID then return nil end
		return { GetXY = function() return playerX, playerY end }
	end,
	GetMapWorldSize = function() return 3470, 2314 end,
	GetMapInfo = function(id)
		local names = { [1429] = "Elwynn Forest", [2521] = "Zephras Isle", [1415] = "Eastern Kingdoms", [1414] = "Kalimdor" }
		return { name = names[id] or ("Zone " .. tostring(id)) }
	end,
	GetMapArtID = function(id)
		local arts = { [1429] = 2153, [2521] = 2031, [1412] = 1200 }
		return arts[id]
	end,
	GetMapArtLayers = function() return { { tileWidth = 256, tileHeight = 256, layerWidth = 1002, layerHeight = 668 } } end,
	GetAreaInfo = function(aid) return nil end, -- lets fallback ns.AREA_NAMES test too
	CanSetUserWaypointOnMap = function() return true end,
	SetUserWaypoint = function(pt) blizzWaypoint = pt end,
	-- As WoW Forever returns it: a new table whose position is a plain { x, y }, without Vector2D's GetXY
	GetUserWaypoint = function()
		if not blizzWaypoint then return nil end
		local x, y = blizzWaypoint.position.GetXY(blizzWaypoint.position)
		return { uiMapID = blizzWaypoint.uiMapID, position = { x = x, y = y } }
	end,
	HasUserWaypoint = function() return blizzWaypoint ~= nil end,
	ClearUserWaypoint = function() blizzWaypoint = nil end,
}
C_MapExplorationInfo = {
	GetExploredMapTextures = function(mapID) return exploredState[mapID] or {} end,
}

-- ---------------------------------------------------------------------------------------------
-- Load addon in TOC order

local ns = {}
for _, f in ipairs(files) do
	local chunk, err = loadfile(dir .. "/" .. f)
	if not chunk then error("load " .. f .. ": " .. tostring(err)) end
	chunk(ADDON, ns)
end

-- An existing install that already chose Turkish (the rest of the sim checks Turkish texts)
NavigatorForeverDB = { lang = "tr" }
fire("ADDON_LOADED", ADDON)
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
runTimers()

-- Scenario 1: Boot & SavedVariables defaults
expect(ns.db ~= nil and ns.db.showDiscovery == true and ns.db.revealFog == false, "SavedVariables defaults keep Fog of War intact and enable discovery pins")
expect(ns.isForever == true, "Detected WoW Forever 1.60.1 client")
expect(ns.DEFAULTS.lang == "en", "New installs on an English (enUS) client default to English")
expect(ns.lang == "tr" and ns.db.lang == "tr", "A saved Turkish language choice is kept over the client default")
local sawLangHint = false
for _, line in ipairs(chatLog) do if tostring(line):find("/nf dil tr", 1, true) then sawLangHint = true end end
expect(not sawLangHint, "First-run language hint is not printed for an existing install")
expect(NavigatorForeverMapButton ~= nil and NavigatorForeverMinimapButton ~= nil, "Map button and Minimap button created")

-- Scenario 2: Open WorldMap on Elwynn Forest -> fog stays intact by default, Navigator Forever panel auto-opens docked & discovery pins appear
WorldMapFrame:Show()
mapExplPin:RefreshOverlays(true)
runTimers()
expect(ns.db.openPanelWithMap == true and NavigatorForeverMenuFrame ~= nil and NavigatorForeverMenuFrame:IsShown() == true and NavigatorForeverMenuFrame._isDocked == true, "Opening World Map automatically opens Navigator Forever panel docked by default on WoW Forever")

-- Closing Navigator Forever via [X] reveals Blizzard Quest Log and stays closed while browsing zones; re-opening World Map brings it back
NavigatorForeverMenuFrame:Hide()
WorldMapFrame:SetMapID(2521)
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == false, "Closing Navigator Forever panel stays on Blizzard Quest Log while switching zones")
WorldMapFrame:Hide()
QuestMapFrame.DetailsFrame:Show()
WorldMapFrame:Show()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == false, "Opening World Map directly into Blizzard Quest Details does not cover DetailsFrame")
QuestMapFrame.DetailsFrame:Hide()
WorldMapFrame:Hide()
WorldMapFrame:SetMapID(1429)
WorldMapFrame:Show()
mapExplPin:RefreshOverlays(true)
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == true, "Re-opening World Map brings Navigator Forever panel up by default again")

local elwynnAnalysis = ns.Core.getZoneAnalysis(1429)
expect(elwynnAnalysis ~= nil and elwynnAnalysis.total > 5 and elwynnAnalysis.explored == 0, "Elwynn Forest analysis reports unexplored areas")

local fogChild = mapExplPin._children[1]
expect(fogChild == nil or fogChild:IsShown() == false, "Fog of War stays intact (not removed) by default")
-- Hover first discovery pin to verify non-spoiler solid flat blue silhouette masked by region alpha
local firstPin = nil
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._point and ch:IsShown() then firstPin = ch; break end
end
expect(firstPin ~= nil, "Discovery pin exists on Elwynn Forest")
firstPin._OnEnter(firstPin)
local shownHoverTex = 0
local allFlatMasked = true
for _, t in ipairs(NavigatorForeverHoverOverlay._textures) do
	if t:IsShown() then
		shownHoverTex = shownHoverTex + 1
		if t._tex ~= "Interface\\Buttons\\WHITE8X8" or not t._appliedMask then
			allFlatMasked = false
		end
	end
end
expect(shownHoverTex >= 2 and allFlatMasked, "Hovering discovery pin renders pure flat masked silhouette (zero terrain art revealed)")
firstPin._OnLeave(firstPin)
local leftHoverTex = 0
for _, t in ipairs(NavigatorForeverHoverOverlay._textures) do
	if t:IsShown() then leftHoverTex = leftHoverTex + 1 end
end
expect(leftHoverTex == 0, "Leaving discovery pin hides organic hover overlay tiles cleanly")
expect(NavigatorForeverCanvasOverlay:GetFrameLevel() >= 2035 and NavigatorForeverCanvasOverlay:GetFrameLevel() < 2600, "Pin overlay sits in exact sweet spot above Map/Questie and below Player/Party")
expect(NavigatorForeverZoneInfoBar ~= nil and NavigatorForeverZoneInfoBar:IsShown() == true, "Zone Info Bar is visible at BOTTOMRIGHT")
expect(NavigatorForeverZoneInfoBar._text:GetText():find("0%%") ~= nil and NavigatorForeverZoneInfoBar._text:GetText():find("Lv 1%-10") ~= nil and NavigatorForeverZoneInfoBar._text:GetText():find("1 %(25%)") ~= nil and NavigatorForeverZoneInfoBar._text:GetText():find("1/4") ~= nil, "Zone Info Bar displays Quest Level, Fishing Skill, Quest Count (1/4), and Exploration %")
expect(ns.Core.getPlayerFishingSkill() == 175, "getPlayerFishingSkill reads Forever C_SkillInfo rank+mod (175)")
expect(ns.db.showCoords == false and ns.db.showFlights == false and ns.db.fadeWhileMoving == false and ns.db.showDungeons == false, "Forever defaults disable features Blizzard already ships natively (including dungeon entrances)")

-- Scenario 2b: Per-zone Quest Completion & Quest-Giver Routing
local qSum = ns.Core.getZoneQuestSummary(1429)
expect(qSum ~= nil and qSum.completed == 1 and qSum.available == 1 and qSum.active == 1 and qSum.locked == 1 and qSum.total == 4, "Zone quest summary excludes repeatable/wrong-race and counts 1/4")
local qLoc = ns.Core.resolveQuestStartLocation(1002, 1429)
expect(qLoc ~= nil and qLoc.mapID == 1429 and qLoc.giverName == "Deputy Willem" and math.abs(qLoc.nx - 0.482) < 0.001, "resolveQuestStartLocation finds Deputy Willem at (48.2, 42.6)")
local qDet = ns.Core.getQuestDetails(1004, 1429)
expect(qDet ~= nil and #qDet.preQuests == 1 and qDet.preQuests[1].id == 1002 and qDet.chainRoot ~= nil and qDet.chainRoot.id == 1002, "getQuestDetails resolves prerequisite chain & chain starter for locked quest")
local qDet2 = ns.Core.getQuestDetails(1002, 1429)
expect(qDet2 ~= nil and qDet2.xp == 1250 and qDet2.money == 3500 and qDet2.repText == "+250 Stormwind" and #qDet2.nextChain == 1, "getQuestDetails resolves XP, coin, reputation rewards & next-in-chain")

mockCompletedQuests[1002] = true
fire("QUEST_TURNED_IN", 1002)
runTimers()
local qSum2 = ns.Core.getZoneQuestSummary(1429)
expect(qSum2 ~= nil and qSum2.completed == 2 and qSum2.total == 4 and qSum2.percent == 50, "QUEST_TURNED_IN invalidates cache and updates zone quest progress to 2/4 (50%)")
-- Restore 1002 as uncompleted so Scenario 6 can verify locked-chain starter routing on 1004 -> 1002
mockCompletedQuests[1002] = nil
fire("QUEST_REMOVED", 1002)
runTimers()

-- A dungeon's quests are listed in the zone of its entrance: Questie files them under the dungeon
local rgSum = ns.Core.getZoneQuestSummary(2548)
local rgById = {}
for _, q in ipairs(rgSum and rgSum.missing or {}) do rgById[q.id] = q end
expect(rgSum ~= nil and rgSum.total == 3 and rgSum.active == 1 and rgSum.available == 2
	and rgById[1102] ~= nil and rgById[1102].status == "active" and rgById[1102].dungeon == "Krol'dok Stronghold"
	and rgById[1103] ~= nil and rgById[1103].dungeon == "Krol'dok Stronghold"
	and rgById[1101] ~= nil and rgById[1101].dungeon == nil and rgById[1104] == nil,
	"Riverglades lists the quests of Krol'dok Stronghold, whose entrance is there, marked with the dungeon; other dungeons stay out")
local ewSum = ns.Core.getZoneQuestSummary(1429)
expect(ewSum ~= nil and ewSum.total == 4, "A zone with no dungeon entrance keeps only its own quests")

-- The other faction's quests are left out of the zone's list: the test character is Alliance
do
	local rgSum = ns.Core.getZoneQuestSummary(2548)
	local horde = {}
	for _, q in ipairs(rgSum and rgSum.missing or {}) do
		if q.id == 1105 or q.id == 1106 or q.id == 1107 then horde[#horde + 1] = q.id end
	end
	expect(rgSum ~= nil and #horde == 0,
		"Horde quests (Orgrimmar reputation, a Horde quest giver, an item quest a Horde NPC takes back) are not listed for an Alliance character")
	local elSum = ns.Core.getZoneQuestSummary(1429)
	local hasStormwindQuest = false
	for _, q in ipairs(elSum and elSum.missing or {}) do if q.id == 1002 then hasStormwindQuest = true end end
	expect(hasStormwindQuest, "An Alliance character still sees a quest that raises Stormwind reputation")
end

-- Scenario 3: Guide to nearest unexplored point sets activeTarget + shows 3D Tracker HUD (no Blizzard Map Pin)
SlashCmdList["NAVIGATORFOREVER"]("siradaki")
runTimers()
expect(ns.activeTarget ~= nil and ns.activeTarget.mapID == 1429, "Guide nearest set activeTarget on Elwynn Forest")
expect(blizzWaypoint == nil and superTracked == false, "Navigator Forever uses only its own 3D arrow without placing Blizzard Map Pin")
expect(NavigatorForeverTrackerHUD:IsShown() == true, "Explorer Tracker HUD became visible")

-- Scenario 4: Auto-Next Explorer Tour discovers active target -> announces & auto-guides to NEXT nearest point
ns.db.autoNextWaypoint = true
local firstKey = ns.activeTarget.overlayKey
local targetPt
for _, p in ipairs(elwynnAnalysis.unexplored) do
	if p.key == firstKey then targetPt = p; break end
end
expect(targetPt ~= nil, "Found target overlay for active waypoint")

-- Mark that overlay as explored and fire MAP_EXPLORATION_UPDATED
exploredState[1429] = {
	{ textureWidth = targetPt.w, textureHeight = targetPt.h, offsetX = targetPt.x, offsetY = targetPt.y },
}
local prevChatCount = #chatLog
fire("MAP_EXPLORATION_UPDATED")
runTimers()

expect(#chatLog > prevChatCount, "Discovery announced in chat")
expect(ns.activeTarget ~= nil and ns.activeTarget.overlayKey ~= firstKey, "Auto-Next Tour advanced waypoint to next nearest discovery point")
expect(ns.Core.getZoneAnalysis(1429).explored == 1, "Elwynn Forest explored count updated to 1")

-- Scenario 5: Switch map to WoW Forever's new Zephras Isle (2521) and Continent Eastern Kingdoms (1415)
WorldMapFrame:SetMapID(2521)
mapExplPin:RefreshOverlays(true)
runTimers()
expect(ns.Core.getZoneAnalysis(2521).total > 10, "Zephras Isle (Forever new zone) analyzed and rendered cleanly")

WorldMapFrame:SetMapID(1415)
runTimers()
expect(true, "Eastern Kingdoms continent map rendered zone progress badges without error")

-- Scenario 6: Custom /way command, right-docked 3-tab panel, quest search/filters, fog toggle, clear waypoint
SlashCmdList["NAVIGATORFOREVERWAY"]("55.5 44.2 Deneme Noktasi")
runTimers()
expect(ns.activeTarget ~= nil and ns.activeTarget.label == "Deneme Noktasi", "/way command sets custom waypoint")

local function countShownListRows()
	local n = 0
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch._item and ch:IsShown() then n = n + 1 end
	end
	return n
end

WorldMapFrame:SetMapID(1429)
runTimers()
if not (NavigatorForeverMenuFrame and NavigatorForeverMenuFrame:IsShown()) then
	ns.UI.openMenu()
end
expect(NavigatorForeverMenuFrame ~= nil and NavigatorForeverMenuFrame:IsShown() == true, "Native QuestLog side panel opened")
expect(NavigatorForeverMenuFrame._isDocked == true, "Panel docks flush over WorldMapFrame.QuestLog on WoW Forever")
expect(NavigatorForeverMenuFrame._subBars.quests:IsShown() == true and NavigatorForeverMenuFrame._subBars.explore:IsShown() == false, "Opens on Quests tab when Questie is active")
local qBar = NavigatorForeverMenuFrame._subBars.quests
expect(countShownListRows() == 1 and qBar._fltActive._active == true and qBar._fltAll._active == false, "Map opens on the Active filter: only the quest in the log (1003) is listed")
qBar._fltAll._OnClick(qBar._fltAll)
expect(countShownListRows() == 3 and qBar._fltAll._active == true, "All lists the 3 remaining Elwynn quests cleanly in ScrollFrame")

-- Hide low-level (gray) quests checkbox: player is Lv 10 -> greenRange=6 -> quest 1002 (Lv 3) is low-level, 1004 (Lv 5) & 1003 (Lv 7, active) stay visible!
local lowCb = NavigatorForeverMenuFrame._subBars.quests._hideLowCheck
expect(lowCb ~= nil and lowCb:GetChecked() == false, "Hide low-level quests checkbox starts unchecked")
lowCb:SetChecked(true)
lowCb._OnClick(lowCb)
expect(ns.db.hideLowLevelQuests == true and countShownListRows() == 2, "Ticking Hide low-level quests hides Lv 3 gray quest while keeping Lv 5 & active Lv 7 quests")
expect(NavigatorForeverMenuFrame._subBars.quests._lowCountText:GetText():find("1") ~= nil, "Hidden low-level quest counter displays (1 gizli)")
lowCb:SetChecked(false)
lowCb._OnClick(lowCb)
expect(ns.db.hideLowLevelQuests == false and countShownListRows() == 3, "Unticking Hide low-level quests restores all 3 quests immediately")

-- Closing the map forgets the picked filter: the next opening starts on the active quests again
local function reopenWorldMap()
	WorldMapFrame:Hide()
	WorldMapFrame:Show()
	WorldMapFrame:SetMapID(1429)
	runTimers()
	if not NavigatorForeverMenuFrame:IsShown() then ns.UI.openMenu("quests") end
end
reopenWorldMap()
expect(NavigatorForeverMenuFrame:IsShown() == true and countShownListRows() == 1 and qBar._fltActive._active == true,
	"Reopening the map starts on the Active filter again after All was picked")

-- With none of the zone's quests in the log, the map opens on the quests that can be picked up
local origZoneSummary = ns.Core.getZoneQuestSummary
ns.Core.getZoneQuestSummary = function(id)
	local s = origZoneSummary(id)
	if not s or not s.missing then return s end
	local copy = {}
	for k, v in pairs(s) do copy[k] = v end
	copy.missing = {}
	for _, q in ipairs(s.missing) do
		if q.status ~= "active" then copy.missing[#copy.missing + 1] = q end
	end
	return copy
end
reopenWorldMap()
expect(countShownListRows() == 1 and qBar._fltAvail._active == true and qBar._fltActive._active == false,
	"With no active quest in the zone, the map opens on Avail (1002)")
ns.Core.getZoneQuestSummary = origZoneSummary
reopenWorldMap()

-- Verify inline quest filter links, Left-click Quest Log open, Right-click Waypoint & top SearchBoxTemplate
NavigatorForeverMenuFrame._subBars.quests._fltActive._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltActive)
expect(countShownListRows() == 1, "Active filter narrows quest list to the 1 active quest")
-- Left-click active quest -> closes our overlay & opens Blizzard QuestMapFrame_OpenToQuestDetails(1003)
local activeRow = nil
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch._item and ch:IsShown() then activeRow = ch; break end
end
activeRow._OnClick(activeRow, "LeftButton")
expect(mockOpenedBlizzQuest == 1003 and NavigatorForeverMenuFrame:IsShown() == false, "Left-clicking active quest opens Blizzard QuestMapFrame details")

-- Clicking Blizzard's Back button returns straight back to OUR Navigator Forever quest list (with Active filter preserved!)
QuestMapFrame_ReturnFromQuestDetails()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == true and countShownListRows() == 1, "Blizzard Quest Details Back button returns straight to Navigator Forever quest list")

-- When user closes Navigator Forever and clicks Back from Blizzard's own list, Navigator Forever does NOT reopen uninvited
NavigatorForeverMenuFrame:Hide()
QuestMapFrame_ReturnFromQuestDetails()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == false, "Blizzard Back button stays in Blizzard Quest Log when opened outside Navigator Forever")

-- Re-open & test Right-click waypoint on locked quest 1004 (routes to chain starter 1002 = Deputy Willem)
ns.UI.openMenu("quests")
NavigatorForeverMenuFrame._subBars.quests._fltAll._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltAll)
NavigatorForeverMenuFrame._searchBox:SetText("Garrick")
if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
	NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
end
expect(countShownListRows() == 1, "Top SearchBox filters quests live")
local lockedRow = nil
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch._item and ch:IsShown() then lockedRow = ch; break end
end
lockedRow._OnClick(lockedRow, "LeftButton")
expect(mockOpenedQuestieDetail == nil and NavigatorForeverMenuFrame._detailHolder:IsShown() == true and NavigatorForeverMenuFrame._subBars.detail:IsShown() == true, "Left-clicking unaccepted quest opens native in-panel Quest Detail view (no AceGUI popup)")
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Bounty on Garrick Padfoot", "In-panel Quest Detail displays quest title cleanly")
-- Click prerequisite chain row (1002 -> Kobold Camp Cleanup) inside detail view
local preRow = NavigatorForeverMenuFrame._detailHolder._chainRows[1]
expect(preRow ~= nil and preRow:IsShown() == true and preRow._qid == 1002, "In-panel Quest Detail renders clickable prerequisite chain row")
preRow._OnClick(preRow)
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Kobold Camp Cleanup", "Clicking prerequisite row drills into prerequisite details inside our panel")
-- Click Start Navigation button inside detail view -> sets 3D arrow to Deputy Willem
NavigatorForeverMenuFrame._subBars.detail._navBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._navBtn)
expect(ns.activeTarget ~= nil and ns.activeTarget.label:find("Deputy Willem") ~= nil, "In-panel Start Navigation button routes 3D arrow to quest giver")
-- Click < Back twice: 1002 -> 1004 -> back to Quest List
NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Bounty on Garrick Padfoot", "< Back steps cleanly back through chain history")
NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
expect(NavigatorForeverMenuFrame._detailHolder:IsShown() == false and NavigatorForeverMenuFrame._listHolder:IsShown() == true, "< Back returns cleanly to Quest List")
expect(NavigatorForeverTrackerHUD._OnEnter == nil, "3D Navigation Compass HUD stays minimal without hover tooltip box")

lockedRow._OnClick(lockedRow, "RightButton")
expect(ns.activeTarget ~= nil and ns.activeTarget.label:find("Deputy Willem") ~= nil, "Right-clicking locked chain quest routes 3D arrow to chain starter")
NavigatorForeverMenuFrame._searchBox:SetText("")
if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
	NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
end

-- Switch to Explore & Settings tabs via slash commands and verify floating fallback when QuestLog hides
ns.UI.openMenu("explore")
expect(NavigatorForeverMenuFrame._subBars.explore:IsShown() == true and NavigatorForeverMenuFrame._subBars.quests:IsShown() == false, "Switches cleanly to Explore tab")
SlashCmdList["NAVIGATORFOREVER"]("ayar")
expect(NavigatorForeverMenuFrame._settingsHolder:IsShown() == true and NavigatorForeverMenuFrame._listHolder:IsShown() == false, "/nf ayar opens scrollable Settings tab directly")
NavigatorForeverMenuFrame._settingsHolder._infoScalePlus._OnClick(NavigatorForeverMenuFrame._settingsHolder._infoScalePlus)
expect(math.abs((ns.db.infoBarScale or 1) - 1.05) < 0.001 and math.abs(NavigatorForeverZoneInfoBar:GetScale() - 1.05) < 0.001, "Settings + button enlarges Zone Info Bar scale to 105%")
NavigatorForeverMenuFrame._settingsHolder._infoScaleMinus._OnClick(NavigatorForeverMenuFrame._settingsHolder._infoScaleMinus)
NavigatorForeverMenuFrame._settingsHolder._infoScaleMinus._OnClick(NavigatorForeverMenuFrame._settingsHolder._infoScaleMinus)
expect(math.abs((ns.db.infoBarScale or 1) - 0.95) < 0.001 and math.abs(NavigatorForeverZoneInfoBar:GetScale() - 0.95) < 0.001, "Settings - button shrinks Zone Info Bar scale to 95%")
SlashCmdList["NAVIGATORFOREVER"]("reset")
expect(math.abs((ns.db.infoBarScale or 1) - 1.0) < 0.001 and ns.db.infoBarOffset == nil, "/nf reset restores Zone Info Bar scale and position")

questLogFrame:Hide()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == false, "Collapsing Blizzard QuestLog ([<?]) hides Navigator Forever panel cleanly instead of floating outside")
questLogFrame:Show()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == true and NavigatorForeverMenuFrame._isDocked == true, "Expanding Blizzard QuestLog ([>?]) re-docks Navigator Forever flush inside WorldMapFrame")

-- Scenario 6b: Learned Professions ("Bende Olanlar") filter, Meslek tab & Blizzard dungeon dedupe
local detectedProfs = ns.Core.getPlayerProfessions()
expect(detectedProfs.tailoring ~= nil and detectedProfs.alchemy ~= nil and detectedProfs.fishing ~= nil and detectedProfs.firstaid ~= nil
	and detectedProfs.blacksmithing == nil and detectedProfs.engineering == nil,
	"getPlayerProfessions detects Tailoring/Alchemy/Fishing/First Aid across nil Archaeology slot gap")

-- Stranglethorn Vale with onlyMyProfessions=true: shows ONLY Old Man Heming (Fishing book), hides Brikk/Oglethorpe/Galvan!
WorldMapFrame:SetMapID(1434)
runTimers()
local stvMine = 0
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._prof and ch:IsShown() then stvMine = stvMine + 1 end
end
expect(stvMine == 1, "Stranglethorn Vale shows ONLY learned profession pin (Old Man Heming) when onlyMyProfessions=true")

-- Dustwallow Marsh: Alliance player has Fishing + First Aid + Tailoring = all 3 Alliance/Neutral NPCs match!
WorldMapFrame:SetMapID(1445)
runTimers()
local profShownA = 0
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._prof and ch:IsShown() then profShownA = profShownA + 1 end
end
expect(profShownA == 3, "Dustwallow Marsh shows 3 matching Alliance/Neutral learned profession NPCs")

-- Meslek tab (/nf meslek): Bende Olanlar (6), 150 Kitap (2), 225+ Gorev (4), Tumu (>10 & reveals all STV pins!)
SlashCmdList["NAVIGATORFOREVER"]("meslek")
runTimers()
expect(NavigatorForeverMenuFrame._subBars.professions:IsShown() == true, "/nf meslek opens Professions tab directly")
expect(countShownListRows() == 6, "Meslek 'Bende Olanlar' lists exactly the 6 Alliance/Neutral NPCs for player's learned professions")

NavigatorForeverMenuFrame._subBars.professions._flt150._OnClick(NavigatorForeverMenuFrame._subBars.professions._flt150)
expect(countShownListRows() == 2, "Meslek '150 Kitap' narrows to player's 2 Expert books (First Aid + Fishing)")

NavigatorForeverMenuFrame._subBars.professions._flt225._OnClick(NavigatorForeverMenuFrame._subBars.professions._flt225)
expect(countShownListRows() == 4, "Meslek '225+ Gorev' narrows to player's 4 Artisan trainers/quests")

NavigatorForeverMenuFrame._subBars.professions._fltAll._OnClick(NavigatorForeverMenuFrame._subBars.professions._fltAll)
local allProfCount = countShownListRows()
expect(ns.db.onlyMyProfessions == false and allProfCount > 10, "Meslek 'Tumu' sets onlyMyProfessions=false and lists all faction profession NPCs (" .. tostring(allProfCount) .. ")")

-- Click a profession row -> sets 3D Navigation Compass Arrow & switches map
local firstProfRow = nil
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch._item and ch._item.kind == "profession" and ch:IsShown() then firstProfRow = ch; break end
end
expect(firstProfRow ~= nil, "Found visible profession list row")
firstProfRow._OnClick(firstProfRow, "LeftButton")
expect(ns.activeTarget ~= nil and ns.activeTarget.label == firstProfRow._item.plainName, "Clicking profession row sets 3D Navigation Arrow to NPC")

-- With onlyMyProfessions=false on Stranglethorn Vale, all 4 Alliance/Neutral pins show (Heming, Brikk, Oglethorpe, Galvan)
WorldMapFrame:SetMapID(1434)
runTimers()
local stvAll = 0
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._prof and ch:IsShown() then stvAll = stvAll + 1 end
end
expect(stvAll == 4, "Stranglethorn Vale shows all 4 Alliance/Neutral profession NPCs when 'Tumu' is active")

ns.db.showOtherFactionProfessions = true
WorldMapFrame:SetMapID(1445)
runTimers()
local profShownAll = 0
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._prof and ch:IsShown() then profShownAll = profShownAll + 1 end
end
expect(profShownAll == 4, "Enabling showOtherFactionProfessions reveals Horde vendor Balai Lok'Wein too (4 total)")
ns.db.showOtherFactionProfessions = false

-- Snap back to Bende Olanlar
NavigatorForeverMenuFrame._subBars.professions._fltMine._OnClick(NavigatorForeverMenuFrame._subBars.professions._fltMine)
expect(ns.db.onlyMyProfessions == true, "Clicking 'Bende Olanlar' re-enables onlyMyProfessions filter")

-- Scenario 6b-mini: Minimap Pin Layer mirrors Profession, Discovery, Dungeon & Flight pins!
expect(NavigatorForeverMinimapOverlay ~= nil, "NavigatorForeverMinimapOverlay created on Minimap")
local origPMap, origPX, origPY = playerMapID, playerX, playerY
playerMapID, playerX, playerY = 1434, 0.274, 0.770 -- Standing right in Booty Bay!
ns.UI.refreshAll()
local function countShownMiniPins(kind)
	local n = 0
	for _, ch in ipairs(NavigatorForeverMinimapOverlay._children) do
		if ch._entry and ch:IsShown() and (not kind or ch._entry.kind == kind) then
			n = n + 1
		end
	end
	return n
end
expect(countShownMiniPins("profession") == 1, "Minimap in Booty Bay shows ONLY learned profession NPC (Old Man Heming) when onlyMyProfessions=true")

-- Turn off onlyMyProfessions -> Booty Bay minimap immediately shows all 3 nearby NPCs (Heming, Brikk, Oglethorpe)
ns.db.onlyMyProfessions = false
ns.UI.refreshAll()
expect(countShownMiniPins("profession") == 3, "Minimap in Booty Bay shows all 3 nearby profession NPCs (Heming, Brikk, Oglethorpe) when onlyMyProfessions=false")

-- Click & hover a Minimap profession pin
local miniProfPin = nil
for _, ch in ipairs(NavigatorForeverMinimapOverlay._children) do
	if ch._entry and ch._entry.kind == "profession" and ch:IsShown() then miniProfPin = ch; break end
end
expect(miniProfPin ~= nil, "Found visible Minimap profession pin")
miniProfPin._OnEnter(miniProfPin)
miniProfPin._OnLeave(miniProfPin)
miniProfPin._OnClick(miniProfPin, "LeftButton")
expect(ns.activeTarget ~= nil and ns.activeTarget.mapID == 1434 and ns.activeTarget.label == miniProfPin._entry.data[3], "Clicking Minimap profession pin points 3D Navigation Arrow to NPC")

-- Rotating & Round minimap modes work cleanly
mockMiniRotate = true
mockMiniShape = "ROUND"
NavigatorForeverMinimapOverlay._OnUpdate(NavigatorForeverMinimapOverlay, 0.06)
expect(countShownMiniPins("profession") >= 1, "Minimap pins update cleanly with rotating round minimap")
mockMiniRotate = false
mockMiniShape = "SQUARE"

-- Disabling showMinimapPins hides all minimap pins immediately
ns.db.showMinimapPins = false
ns.UI.refreshAll()
expect(countShownMiniPins() == 0, "Disabling showMinimapPins hides all Minimap pins immediately")
ns.db.showMinimapPins = true
ns.db.onlyMyProfessions = true
playerMapID, playerX, playerY = origPMap, origPX, origPY
ns.UI.refreshAll()

-- When showDungeons is manually enabled on Forever, skip Blizzard duplicates cleanly
ns.db.showDungeons = true
WorldMapFrame:SetMapID(1434) -- Stranglethorn Vale: The Drowned City (Forever) + Zul'Gurub
runTimers()
expect(ns.DUNGEONS[1434] and #ns.DUNGEONS[1434] == 2, "Stranglethorn Vale has both The Drowned City and Zul'Gurub")
WorldMapFrame:SetMapID(1437) -- Wetlands: Excavation Site overlaps mocked Blizzard DungeonEntrancePinTemplate -> skipped cleanly
runTimers()
local wetShown = 0
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._dungeon and ch:IsShown() then wetShown = wetShown + 1 end
end
expect(wetShown == 0, "Blizzard DungeonEntrancePinTemplate duplicate on Wetlands is cleanly skipped")
ns.db.showDungeons = false

-- Scenario 6c: World Map Shift+Click Navigation on the game's Quest Turn-in (?), Objective (...) and Blue Area Blob;
-- right-click stays the game's (zoom out) and Questie's icons keep their own Shift+Click
WorldMapFrame:SetMapID(1429)
runTimers()

-- 1. Shift+Click Blizzard Quest Turn-in (?) pin, taken before the pin's own click (which would untrack the quest)
mockShift = true
blizzQuestTurnInPin._hovered = true
local downTurnIn = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(2, "LeftButton")
local handledTurnIn = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(1, "LeftButton")
local clickTurnIn = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(3, "LeftButton")
blizzQuestTurnInPin._hovered = false
expect(downTurnIn == false and handledTurnIn == true and clickTurnIn == true and ns.activeTarget ~= nil and ns.activeTarget.label:find("Teslim:") ~= nil and ns.activeTarget.label:find("Marshal Dughan") ~= nil,
	"Shift+Click on the game's turn-in (?) pin opens 3D navigation and the pin's own click does not run")

-- 2. Shift+Click Blizzard Quest Objective (...) pin
blizzQuestObjPin._hovered = true
local handledObj = WorldMapFrame:ProcessCanvasClickHandlers("LeftButton", 0.440, 0.580)
blizzQuestObjPin._hovered = false
expect(handledObj == true and ns.activeTarget ~= nil and ns.activeTarget.label == "Gold Dust Exchange" and math.abs(ns.activeTarget.nx - 0.440) < 0.001, "Shift+Click on the game's objective (...) pin routes 3D arrow cleanly")

-- 3. Shift+Click inside Blizzard blue Quest Objective Area Blob (away from pin icon)
local handledBlob = WorldMapFrame:ProcessCanvasClickHandlers("LeftButton", 0.380, 0.540)
expect(handledBlob == true and ns.activeTarget ~= nil and ns.activeTarget.label == "Gold Dust Exchange" and math.abs(ns.activeTarget.nx - 0.380) < 0.001, "Shift+Click inside blue QuestBlob area routes 3D arrow to clicked objective spot")

-- 4. Questie's own map icons keep their Shift+Click (Questie hides a quest with it)
local mockQuestieIcon = frameStub("QuestieFrame42")
mockQuestieIcon:Show()
mockQuestieIcon.miniMapIcon = false
mockQuestieIcon.UiMapID = 1434
mockQuestieIcon.x = 32.4
mockQuestieIcon.y = 64.8
mockQuestieIcon.IsMouseOver = function() return true end
mockQuestieIcon.data = { Id = 570, Type = "monster", Name = "Jungle Stalker", QuestData = { name = "Mok'thardin's Enchantment" } }
mockMouseFoci = { mockQuestieIcon }
local targetBeforeQuestie = ns.activeTarget
local handledQuestie = WorldMapFrame:ProcessCanvasClickHandlers("LeftButton", 0.324, 0.648)
mockMouseFoci = {}
expect(handledQuestie == false and ns.activeTarget == targetBeforeQuestie, "Shift+Click over a Questie icon is left to Questie")

-- 5. Shift+Click on empty map terrain is not taken
local handledEmpty = WorldMapFrame:ProcessCanvasClickHandlers("LeftButton", 0.900, 0.900)
expect(handledEmpty == false, "Shift+Click on empty map terrain is not taken")

-- 6. With the chat input open, Shift+Click links the quest in chat as in the game
ChatEdit_GetActiveWindow = function() return {} end
blizzQuestObjPin._hovered = true
local handledChat = WorldMapFrame:ProcessCanvasClickHandlers("LeftButton", 0.440, 0.580)
blizzQuestObjPin._hovered = false
ChatEdit_GetActiveWindow = nil
expect(handledChat == false, "Shift+Click with the chat input open is left to the game (quest link)")
mockShift = false

-- 7. Right-click over quest pins / Questie icons sets 3D arrow and blocks zoom-out (no Blizzard Map Pin);
-- right-click on empty map terrain returns false so Blizzard zooms out normally; plain Left-Click stays the game's
do
	blizzQuestTurnInPin._hovered = true
	local handledRightPin = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(1, "RightButton")
	local clickRightPin = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(3, "RightButton")
	local handledPlain = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(1, "LeftButton")
	blizzQuestTurnInPin._hovered = false
	expect(handledRightPin == true and clickRightPin == true and handledPlain == false and blizzWaypoint == nil
		and ns.activeTarget ~= nil and ns.activeTarget.label:find("Marshal Dughan") ~= nil,
		"Right-click on Blizzard quest pin sets 3D arrow without Blizzard Map Pin and blocks zone zoom-out")

	mockMouseFoci = { mockQuestieIcon }
	local handledRightQuestie = WorldMapFrame:ProcessCanvasClickHandlers("RightButton", 0.324, 0.648)
	mockMouseFoci = {}
	expect(handledRightQuestie == true and blizzWaypoint == nil and ns.activeTarget ~= nil
		and ns.activeTarget.mapID == 1434 and ns.activeTarget.label:find("Mok'thardin", 1, true) ~= nil,
		"Right-click on Questie map icon sets 3D arrow and blocks zone zoom-out")

	local handledRightEmpty = WorldMapFrame:ProcessCanvasClickHandlers("RightButton", 0.900, 0.900)
	expect(handledRightEmpty == false, "Right-click on empty map terrain returns false so Blizzard zooms out normally")
end

-- 8. External Blizzard native map pin (USER_WAYPOINT_UPDATED) syncs 3D Compass Arrow; Ctrl+Click on the pin clears both
blizzWaypoint = UiMapPoint.CreateFromCoordinates(1429, 0.77, 0.22)
fire("USER_WAYPOINT_UPDATED")
runTimers()
expect(ns.activeTarget ~= nil and ns.activeTarget.mapID == 1429 and math.abs(ns.activeTarget.nx - 0.77) < 0.001, "User-placed Blizzard map pin syncs 3D navigation arrow automatically")
blizzWaypoint = nil
fire("USER_WAYPOINT_UPDATED")
runTimers()
expect(ns.activeTarget == nil, "Removing the game's map pin clears our navigation too")
blizzWaypoint = UiMapPoint.CreateFromCoordinates(1429, 0.77, 0.22)
fire("USER_WAYPOINT_UPDATED")
runTimers()

-- Scenario 6d: Shift+Click on a dungeon entrance opens Dungeon Journal (a Forever addon) on that dungeon when it is loaded
local djCalls = {}
expect(ns.Core.getDungeonJournalKey("The Deadmines") == nil, "Without Dungeon Journal loaded no entrance has a journal key")
SlashCmdList.FOREVERDUNGEONJOURNAL = function(msg) djCalls[#djCalls + 1] = msg end
expect(ns.Core.getDungeonJournalKey("The Deadmines") == "deadmines"
	and ns.Core.getDungeonJournalKey("Blackrock Mountain (BRD / BRS / MC / BWL)") == "brd"
	and ns.Core.getDungeonJournalKey("Stratholme (Service Gate)") == "stratud"
	and ns.Core.getDungeonJournalKey("Temple of Atal'Hakkar (Sunken Temple)") == "st"
	and ns.Core.getDungeonJournalKey("The Shaper's Terrace") == "shapers"
	and ns.Core.getDungeonJournalKey("Molten Core") == nil,
	"Entrance names map to Dungeon Journal's /dj keys; raids have none")
local missingKey = {}
for _, list in pairs(ns.DUNGEONS) do
	for _, dg in ipairs(list) do
		if not dg[6] and not ns.Core.getDungeonJournalKey(dg[3]) then missingKey[#missingKey + 1] = dg[3] end
	end
end
expect(#missingKey == 0, "Every dungeon entrance Navigator Forever draws has a Dungeon Journal key " .. table.concat(missingKey, ", "))

-- Blizzard's own entrance pin (Forever): Shift+Click opens the journal once the click is over, and sets no waypoint
WorldMapFrame:SetMapID(1437)
runTimers()
local targetBeforeDJ = ns.activeTarget
blizzWetlandsPin.name = "Excavation Site: Wetlands"
blizzWetlandsPin._over = true
mockShift = true
local handledDJ = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(1, "LeftButton")
local clickDJ = WorldMapFrame:ProcessGlobalPinMouseActionHandlers(3, "LeftButton")
mockShift = false
blizzWetlandsPin._over = false
expect(handledDJ == true and clickDJ == true and #djCalls == 0, "Shift+Click on the game's dungeon entrance is taken; the journal waits for the click to end")
runTimers()
expect(#djCalls == 1 and djCalls[1] == "exca" and ns.activeTarget == targetBeforeDJ, "Dungeon Journal opens on Excavation Site: Wetlands once and no waypoint is set")

local tipLines = {}
GameTooltip.AddLine = function(_, s) tipLines[#tipLines + 1] = tostring(s) end
GameTooltip.ClearLines = function() tipLines = {} end
local function tipHas(text)
	for _, s in ipairs(tipLines) do if s:find(text, 1, true) then return true end end
	return false
end
GameTooltip:Hide()
local djTipPin = frameStub("BlizzDeadminesPin")
djTipPin.name = "The Deadmines"
DungeonEntrancePinMixin.OnMouseEnter(djTipPin)
expect(tipHas("Dungeon Journal") and tipHas("Shift"), "The game's entrance tooltip gets a 'Shift-click: Open in Dungeon Journal' line")

-- Our own entrance pins: a click sets a waypoint, Shift+Click opens the journal; raids keep the waypoint
ns.db.showDungeons = true
WorldMapFrame:SetMapID(1434)
runTimers()
local dcPin, zgPin
for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
	if ch._dungeon and ch:IsShown() then
		if ch._dungeon[3] == "The Drowned City" then dcPin = ch elseif ch._dungeon[3] == "Zul'Gurub" then zgPin = ch end
	end
end
expect(dcPin ~= nil and zgPin ~= nil, "Stranglethorn Vale shows The Drowned City and Zul'Gurub entrance pins")
tipLines = {}
dcPin._OnEnter(dcPin)
expect(tipHas("Dungeon Journal") and tipHas("Shift"), "Our entrance tooltip says Shift+Click opens Dungeon Journal")
tipLines = {}
zgPin._OnEnter(zgPin)
expect(not tipHas("Dungeon Journal"), "A raid entrance tooltip does not offer Dungeon Journal")
mockShift = true
dcPin._OnClick(dcPin, "LeftButton")
runTimers()
expect(#djCalls == 2 and djCalls[2] == "drowned" and ns.activeTarget == targetBeforeDJ, "Shift+Click on our entrance pin opens Dungeon Journal on The Drowned City")
zgPin._OnClick(zgPin, "LeftButton")
runTimers()
mockShift = false
expect(#djCalls == 2 and ns.activeTarget.label == "Zul'Gurub", "Shift+Click on a raid entrance sets a waypoint")
dcPin._OnClick(dcPin, "RightButton")
runTimers()
expect(#djCalls == 2 and ns.activeTarget ~= nil and ns.activeTarget.label == "The Drowned City", "A plain click on our entrance pin still sets a waypoint")

-- Without Dungeon Journal, Shift+Click sets a waypoint as before
SlashCmdList.FOREVERDUNGEONJOURNAL = nil
mockShift = true
zgPin._OnClick(zgPin, "LeftButton")
dcPin._OnClick(dcPin, "LeftButton")
runTimers()
mockShift = false
expect(#djCalls == 2 and ns.activeTarget.label == "The Drowned City", "Without Dungeon Journal Shift+Click on an entrance sets a waypoint")
GameTooltip.AddLine, GameTooltip.ClearLines = nil, nil
ns.db.showDungeons = false
WorldMapFrame:SetMapID(1429)
blizzWaypoint = UiMapPoint.CreateFromCoordinates(1429, 0.77, 0.22)
fire("USER_WAYPOINT_UPDATED")
runTimers()

-- Scenario 6e: Exact Blizzard Quest Log top bar (Quests: 40/40 + live font + no overlapping button), Quest Details nav button & Auto-Clear on Arrival
expect(NavigatorForeverQuestLogButton == nil, "No overlapping NavigatorForever button inside Blizzard's Search Quest Log bar")
local qCur, qMax = ns.Core.getQuestLogCounts()
expect(qCur == 40 and qMax == 40, "getQuestLogCounts returns live Quest Log count 40/40")
expect(NavigatorForeverMenuFrame._countText:GetText():find("40/40") ~= nil, "Top bar count capsule displays live Quest Log total (40/40)")
expect(NavigatorForeverMenuFrame._zoneTitle:GetFont() == "Fonts\\FlareCustom.ttf", "Navigator Forever typography inherits live GameFontNormal font")
if not NavigatorForeverMenuFrame:IsShown() then ns.UI.openMenu("quests") end
NavigatorForeverMenuFrame._countBtn._OnClick(NavigatorForeverMenuFrame._countBtn, "LeftButton")
expect(NavigatorForeverMenuFrame:IsShown() == false, "Clicking Quest Log count capsule cleanly switches back to Blizzard Quest Log")

local detailsNavBtn = QuestMapFrame.DetailsFrame._children[1]
expect(detailsNavBtn ~= nil, "3D Navigation button added to Blizzard QuestMapFrame.DetailsFrame")
blizzWaypoint = nil
fire("USER_WAYPOINT_UPDATED")
runTimers()
QuestMapFrame.DetailsFrame.questID = 1003
detailsNavBtn._OnClick(detailsNavBtn, "LeftButton")
expect(ns.activeTarget ~= nil and ns.activeTarget.mapID == 1429 and ns.activeTarget.label == "Gold Dust Exchange" and math.abs(ns.activeTarget.nx - 0.56) < 0.001, "Clicking Quest Details 3D Navigation button points arrow to quest objective via GetNextWaypoint")
expect(blizzWaypoint == nil and superTracked == false, "Quest Details 3D Navigation button drives only our 3D arrow without placing Blizzard Map Pin")

-- Arrive at destination (<= 18 yards) -> 3D navigation arrow auto-clears cleanly!
local arrOrigX, arrOrigY = playerX, playerY
playerX, playerY = 0.561, 0.481
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
expect(ns.activeTarget == nil and blizzWaypoint == nil and superTracked == false and NavigatorForeverTrackerHUD:IsShown() == false, "Arriving within 18 yd automatically clears 3D navigation arrow")

-- Setting a waypoint while ALREADY standing right next to it (<= 25 yd) does NOT insta-vanish; arms after walking away!
ns.Core.setWaypoint(1429, 0.560, 0.480, "Yakin NPC")
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
expect(ns.activeTarget ~= nil and ns.activeTarget.startedNear == true, "Waypoint set while standing right next to NPC stays visible instead of insta-clearing")
playerX, playerY = 0.42, 0.65 -- walk far away (> 30 yd) -> arms auto-clear
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
expect(ns.activeTarget ~= nil and ns.activeTarget.startedNear == false, "Walking >30 yd away arms arrival auto-clear")
playerX, playerY = 0.561, 0.481 -- return to destination -> clears automatically!
if NavigatorForeverMinimapOverlay and NavigatorForeverMinimapOverlay._OnUpdate then
	NavigatorForeverMinimapOverlay._OnUpdate(NavigatorForeverMinimapOverlay, 0.06)
end
expect(ns.activeTarget == nil and blizzWaypoint == nil, "Returning to armed waypoint auto-clears cleanly even via Minimap OnUpdate")

-- A map pin the player placed (Ctrl+Click) clears on arrival too, also when the player stands on a smaller map inside it
blizzWaypoint = UiMapPoint.CreateFromCoordinates(1429, 0.30, 0.30)
fire("USER_WAYPOINT_UPDATED")
runTimers()
expect(ns.activeTarget ~= nil and ns.activeTarget.mapID == 1429 and ns.setBlizzWaypoint == true, "The player's own map pin is followed")
local pinOrigMap = playerMapID
playerMapID = 1453 -- a town map inside the zone
playerOuterPos = { [1429] = { 0.301, 0.301 } }
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
expect(ns.activeTarget == nil and blizzWaypoint == nil, "Arriving at the player's own map pin from a town map inside the zone clears the pin and the arrow")
playerMapID, playerOuterPos = pinOrigMap, nil
playerX, playerY = arrOrigX, arrOrigY

WorldMapFrame:SetMapID(1429)
runTimers()
SlashCmdList["NAVIGATORFOREVER"]("sis")
local fogChildOn = mapExplPin._children[1]
expect(ns.db.revealFog == true and fogChildOn ~= nil and fogChildOn._used > 0 and fogChildOn:IsShown() == true, "/nf sis enables optional fog reveal cleanly")
SlashCmdList["NAVIGATORFOREVER"]("sis")
expect(ns.db.revealFog == false and fogChildOn:IsShown() == false, "/nf sis disables fog reveal and restores authentic Fog of War")
SlashCmdList["NAVIGATORFOREVER"]("temizle")
expect(ns.activeTarget == nil and blizzWaypoint == nil and NavigatorForeverTrackerHUD:IsShown() == false, "/nf temizle clears target and hides HUD")

-- Scenario 7: Classic Era graceful fallback (no SetUserWaypoint / no SuperTrack)
C_Map.SetUserWaypoint = nil
C_SuperTrack = nil
ns.isForever = false
ns.isClassicEra = true
WorldMapFrame:SetMapID(1429)
runTimers()
expect(ns.Core.guideNearest(1429) == true and ns.activeTarget ~= nil, "Classic Era guideNearest works without SetUserWaypoint")
expect(NavigatorForeverTrackerHUD:IsShown() == true, "Classic Era uses Explorer Compass HUD seamlessly")

-- Scenario 8: Death -> Automatic Corpse Arrow -> Resurrect restores previous target
local preDeathLabel = ns.activeTarget.label
mockDead = true
mockCorpsePos = { mapID = 1429, nx = 0.62, ny = 0.55 }
fire("PLAYER_DEAD")
runTimers()
expect(ns.activeTarget ~= nil and ns.activeTarget.isCorpse == true and ns.activeTarget.mapID == 1429, "PLAYER_DEAD switches 3D arrow automatically to corpse")
expect(NavigatorForeverTrackerHUD:IsShown() == true, "Tracker HUD stays visible for corpse run")

-- Tick HUD OnUpdate once to verify clear metric distance + ETA text
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
expect(NavigatorForeverTrackerHUD._title:GetText() == "Cesedin", "HUD title displays Cesedin when dead")
expect(NavigatorForeverTrackerHUD._sub:GetText():find("m") ~= nil or NavigatorForeverTrackerHUD._sub:GetText():find("km") ~= nil, "HUD subtitle displays clear metric distance & ETA")

mockDead = false
mockCorpsePos = nil
fire("PLAYER_UNGHOST")
runTimers()
expect(ns.activeTarget ~= nil and not ns.activeTarget.isCorpse and ns.activeTarget.label == preDeathLabel, "Resurrecting clears corpse arrow and restores previous discovery target")

-- Scenario 9: Auto-hide 3D Navigation HUD in combat + Combat Secret Values (WoW Forever 1.60.1 / 12.x engine)
expect(NavigatorForeverTrackerHUD:IsShown() == true, "Tracker HUD is visible before entering combat")
InCombatLockdown = function() return true end
fire("PLAYER_REGEN_DISABLED")
expect(NavigatorForeverTrackerHUD:IsShown() == false and ns.activeTarget ~= nil, "PLAYER_REGEN_DISABLED hides 3D Navigation HUD during combat without clearing waypoint")
InCombatLockdown = function() return false end
fire("PLAYER_REGEN_ENABLED")
expect(NavigatorForeverTrackerHUD:IsShown() == true, "PLAYER_REGEN_ENABLED restores 3D Navigation HUD automatically when leaving combat")

-- Even if user turns off hideHudInCombat, secret values from GetUnitSpeed/GetPlayerFacing never throw in OnUpdate
ns.db.hideHudInCombat = false
local secretSentinel = setmetatable({}, {
	__lt = function() error("attempt to compare a secret number value") end,
	__le = function() error("attempt to compare a secret number value") end,
	__sub = function() error("attempt to perform arithmetic on a secret number value") end,
	__add = function() error("attempt to perform arithmetic on a secret number value") end,
})
issecretvalue = function(v) return v == secretSentinel end
InCombatLockdown = function() return true end
local origSpeed, origFacing, origRadius = GetUnitSpeed, GetPlayerFacing, mockMiniRadius
GetUnitSpeed = function() return secretSentinel end
GetPlayerFacing = function() return secretSentinel end
mockMiniRadius = secretSentinel
mockMiniRotate = true
local combatOk, combatErr = pcall(function()
	for _ = 1, 5 do
		if NavigatorForeverTrackerHUD._OnUpdate then
			NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
		end
		if NavigatorForeverMinimapOverlay and NavigatorForeverMinimapOverlay._OnUpdate then
			NavigatorForeverMinimapOverlay._OnUpdate(NavigatorForeverMinimapOverlay, 0.06)
		end
	end
end)
GetUnitSpeed, GetPlayerFacing, mockMiniRadius, mockMiniRotate = origSpeed, origFacing, origRadius, false
InCombatLockdown = function() return false end
issecretvalue = function() return false end
ns.db.hideHudInCombat = true
expect(combatOk == true, "Combat secret values from GetUnitSpeed/GetPlayerFacing/GetViewRadius cause zero Lua errors in HUD & Minimap OnUpdate: " .. tostring(combatErr))

-- Scenario 10: Selectable Discovery Icon styles (4 assets live-switchable in Settings & via /nf ikon)
WorldMapFrame:Show()
WorldMapFrame:SetMapID(1429)
runTimers()
ns.UI.openMenu("settings")
local iconBtns = NavigatorForeverMenuFrame._settingsHolder._iconBtns
expect(iconBtns ~= nil and #iconBtns == 4, "Settings displays all 4 discovery icon asset buttons")
expect(ns.db.discoveryIcon == "logo", "Default discovery icon style is logo (Compass)")

local function firstVisibleDiscoveryPinTex()
	for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
		if ch:IsShown() and ch._point and not ch._explored and ch._icon then
			return ch._icon._tex
		end
	end
	return nil
end

expect(firstVisibleDiscoveryPinTex() == ns.DISCOVERY_PIN_TEX, "Default discovery pin renders Logo Compass Rose texture")
iconBtns[2]._OnClick(iconBtns[2]) -- spyglass
expect(ns.db.discoveryIcon == "spyglass" and firstVisibleDiscoveryPinTex() == ns.DISCOVERY_SPYGLASS_TEX, "Clicking Spyglass icon switches World Map pin to DiscoverySpyglass.tga immediately")
expect(NavigatorForeverZoneInfoBar._text:GetText():find("DiscoverySpyglass") ~= nil, "Zone Info Plaque updates inline icon immediately to DiscoverySpyglass")
iconBtns[3]._OnClick(iconBtns[3]) -- cyan star
expect(ns.db.discoveryIcon == "cyan" and firstVisibleDiscoveryPinTex() == ns.DISCOVERY_STAR_TEX, "Clicking Cyan icon switches World Map pin to DiscoveryStar.tga immediately")
expect(NavigatorForeverZoneInfoBar._text:GetText():find("DiscoveryStar") ~= nil and NavigatorForeverZoneInfoBar._text:GetText():find(":56:232:255|t") ~= nil, "Zone Info Plaque applies cyan RGB tint to DiscoveryStar inline icon")
iconBtns[4]._OnClick(iconBtns[4]) -- gold star
expect(ns.db.discoveryIcon == "gold" and firstVisibleDiscoveryPinTex() == ns.DISCOVERY_STAR_TEX, "Clicking Gold icon switches World Map pin to Gold-tinted DiscoveryStar.tga immediately")
SlashCmdList["NAVIGATORFOREVER"]("ikon pusula")
expect(ns.db.discoveryIcon == "logo" and firstVisibleDiscoveryPinTex() == ns.DISCOVERY_PIN_TEX, "/nf ikon pusula switches back to Logo Compass Rose medallion")
SlashCmdList["NAVIGATORFOREVER"]("ikon")
expect(ns.db.discoveryIcon == "spyglass", "/nf ikon with no args cycles cleanly to next discovery icon style")
iconBtns[1]._OnClick(iconBtns[1]) -- restore default logo
expect(ns.db.discoveryIcon == "logo" and iconBtns[1]._glow:IsShown() == true and iconBtns[2]._glow:IsShown() == false, "Active icon highlight glow tracks selected discovery icon cleanly")

-- Scenario 11: TomTom arrow choice. Asked once when TomTom is loaded, saved in db.navArrow; in "tomtom" mode every
-- target goes to ONE TomTom waypoint (the previous uid is removed), our HUD stays hidden, clearing removes it, and
-- without TomTom our compass is used silently.
local ARROW_POPUP = "NAVIGATORFOREVER_NAVARROW"
expect(popupCount(ARROW_POPUP) == 0 and ns.db.navArrow == nil, "Login without TomTom shows no arrow-choice popup and saves no choice")
expect(ns.Core.maybeAskNavArrow() == false and ns.Core.usingTomTom() == false, "Without TomTom the arrow choice is never asked and our compass stays in use")
expect(NavigatorForeverMenuFrame._settingsHolder._tomtomCheck == nil, "Without TomTom the Settings page has no TomTom row")

local ttLive, ttAdded, ttRemoved = {}, {}, {}
local function ttLiveCount()
	local n = 0
	for _ in pairs(ttLive) do n = n + 1 end
	return n
end
local function makeTomTom()
	return {
		AddWaypoint = function(_, m, x, y, opts)
			local uid = { m, x, y, title = opts and opts.title, opts = opts }
			ttAdded[#ttAdded + 1] = uid
			ttLive[uid] = true
			return uid
		end,
		RemoveWaypoint = function(_, uid)
			if type(uid) ~= "table" then error("TomTom:RemoveWaypoint(uid) UID is not a table.") end
			ttRemoved[#ttRemoved + 1] = uid
			ttLive[uid] = nil
		end,
	}
end
local function lastAdded() return ttAdded[#ttAdded] end
local function wasRemoved(uid)
	for _, u in ipairs(ttRemoved) do if u == uid then return true end end
	return false
end
local function tickHud()
	NavigatorForeverTrackerHUD:Show()
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end

TomTom = makeTomTom()
expect(ns.Core.maybeAskNavArrow() == true and popupCount(ARROW_POPUP) == 1, "With TomTom loaded and no saved choice the arrow-choice popup is shown")
expect(ns.Core.maybeAskNavArrow() == false and popupCount(ARROW_POPUP) == 1, "The arrow-choice popup is shown only once")
local tourTarget = ns.activeTarget
expect(tourTarget ~= nil and ns.Core.usingTomTom() == false and NavigatorForeverTrackerHUD:IsShown() == true and #ttAdded == 0, "Until the player answers, our 3D compass stays in use")
StaticPopupDialogs[ARROW_POPUP].OnCancel(nil, nil, "override")
expect(ns.db.navArrow == nil, "A popup closed by another dialog (override) saves no choice")

clickPopup(ARROW_POPUP, 2)
local ttFirst = lastAdded()
expect(ns.db.navArrow == "tomtom" and ns.Core.usingTomTom() == true, "Clicking 'TomTom Arrow' saves db.navArrow = tomtom")
expect(#ttAdded == 1 and ttLiveCount() == 1 and ttFirst[1] == tourTarget.mapID
	and math.abs(ttFirst[2] - tourTarget.nx) < 1e-6 and math.abs(ttFirst[3] - tourTarget.ny) < 1e-6,
	"The active target goes to TomTom:AddWaypoint(uiMapID, x, y) with x, y in 0..1")
local ttOpts = ttFirst.opts
expect(ttFirst.title == ns.T(tourTarget.label) and ttOpts.from == "Navigator Forever" and ttOpts.persistent == false
	and ttOpts.minimap == true and ttOpts.world == true and ttOpts.crazy == true and ttOpts.silent == true,
	"TomTom waypoint carries title, from, persistent=false, minimap, world, crazy and silent")
expect(NavigatorForeverTrackerHUD:IsShown() == false, "Our 3D compass HUD is hidden while TomTom's arrow is used")
tickHud()
expect(NavigatorForeverTrackerHUD:IsShown() == false, "HUD OnUpdate keeps the compass hidden in TomTom mode")

-- A new target replaces ours in TomTom: the previous uid is removed, so our waypoints never pile up
ns.Core.setWaypoint(1429, 0.30, 0.30, "Test A")
expect(wasRemoved(ttFirst) and ttLiveCount() == 1 and lastAdded().title == "Test A" and math.abs(lastAdded()[2] - 0.30) < 1e-6,
	"A new target removes our previous TomTom waypoint and adds the new one")
local addsBefore = #ttAdded
ns.UI.refreshAll()
ns.Core.syncTomTom()
expect(#ttAdded == addsBefore and ttLiveCount() == 1, "Refreshing the same target adds no duplicate TomTom waypoint")
SlashCmdList["NAVIGATORFOREVER"]("way 50 50 Yol Testi")
expect(ttLiveCount() == 1 and lastAdded().title == "Yol Testi" and math.abs(lastAdded()[2] - 0.50) < 1e-6 and NavigatorForeverTrackerHUD:IsShown() == false,
	"/nf way goes to TomTom with the HUD hidden")
ns.Core.guideNearest(1429)
expect(ttLiveCount() == 1 and ns.activeTarget.overlayKey ~= nil and lastAdded()[1] == 1429 and lastAdded().title == ns.T(ns.activeTarget.label),
	"Discovery points / explorer tour go to TomTom")

-- Corpse tracking goes to TomTom too, and reviving swaps back to the previous target
local preDeathTitle = lastAdded().title
mockDead = true
mockCorpsePos = { mapID = 1429, nx = 0.62, ny = 0.55 }
fire("PLAYER_DEAD")
runTimers()
expect(ns.activeTarget.isCorpse == true and ttLiveCount() == 1 and lastAdded().title == "Cesedin" and math.abs(lastAdded()[2] - 0.62) < 1e-6
	and NavigatorForeverTrackerHUD:IsShown() == false, "Corpse tracking goes to TomTom instead of our HUD")
mockDead = false
mockCorpsePos = nil
fire("PLAYER_UNGHOST")
runTimers()
expect(not ns.activeTarget.isCorpse and ttLiveCount() == 1 and lastAdded().title == preDeathTitle, "Reviving swaps TomTom back to the previous target")

-- Arrival auto-clear (minimap ticker still checks arrival while the HUD is hidden) removes our TomTom waypoint
local arrX, arrY = playerX, playerY
ns.Core.setWaypoint(1429, 0.80, 0.80, "Varis Testi")
expect(ttLiveCount() == 1 and ns.activeTarget.startedNear == false, "Far target is sent to TomTom")
playerX, playerY = 0.801, 0.801
NavigatorForeverMinimapOverlay._OnUpdate(NavigatorForeverMinimapOverlay, 0.06)
expect(ns.activeTarget == nil and ttLiveCount() == 0, "Arrival auto-clear removes our TomTom waypoint")
playerX, playerY = arrX, arrY

-- Right-click clear on our Classic Era minimap waypoint pin, and /nf temizle, remove it too
ns.Core.setWaypoint(1429, 0.45, 0.66, "Sag Tik Testi")
ns.UI.refreshAll()
local wpPin = nil
for _, ch in ipairs(NavigatorForeverMinimapOverlay._children) do
	if ch._entry and ch._entry.kind == "waypoint" and ch:IsShown() then wpPin = ch; break end
end
expect(wpPin ~= nil and ttLiveCount() == 1, "Classic Era minimap waypoint pin is shown next to the TomTom waypoint")
wpPin._OnClick(wpPin, "RightButton")
expect(ns.activeTarget == nil and ttLiveCount() == 0, "Right-click clear removes our TomTom waypoint")
ns.Core.setWaypoint(1429, 0.30, 0.70, "Temizle Testi")
expect(ttLiveCount() == 1, "Target sent to TomTom before /nf temizle")
SlashCmdList["NAVIGATORFOREVER"]("temizle")
expect(ns.activeTarget == nil and ttLiveCount() == 0, "/nf temizle removes our TomTom waypoint")

-- Slash: /nf ok pusula|tomtom and /nf arrow compass|tomtom (no argument toggles)
ns.Core.setWaypoint(1429, 0.30, 0.70, "Komut Testi", nil, true)
SlashCmdList["NAVIGATORFOREVER"]("ok pusula")
expect(ns.db.navArrow == "own" and ttLiveCount() == 0 and NavigatorForeverTrackerHUD:IsShown() == true,
	"/nf ok pusula switches back to our compass and removes our TomTom waypoint")
SlashCmdList["NAVIGATORFOREVER"]("arrow tomtom")
expect(ns.db.navArrow == "tomtom" and ttLiveCount() == 1 and lastAdded().title == "Komut Testi" and NavigatorForeverTrackerHUD:IsShown() == false,
	"/nf arrow tomtom sends the target to TomTom again")
SlashCmdList["NAVIGATORFOREVER"]("arrow compass")
expect(ns.db.navArrow == "own" and ttLiveCount() == 0, "/nf arrow compass switches to our compass")
SlashCmdList["NAVIGATORFOREVER"]("ok")
expect(ns.db.navArrow == "tomtom" and ttLiveCount() == 1, "/nf ok without an argument toggles the arrow")
SlashCmdList["NAVIGATORFOREVER"]("ok xyz")
expect(ns.db.navArrow == "tomtom" and chatLog[#chatLog]:find("/nf ok pusula", 1, true) ~= nil, "Unknown /nf ok argument prints usage and keeps the choice")
SlashCmdList["NAVIGATORFOREVER"]("yardim")
expect(chatLog[#chatLog]:find("/nf ok pusula", 1, true) ~= nil, "Commands help line lists /nf ok pusula|tomtom")

-- TomTom gone while "tomtom" is saved: silent fallback to our compass
local savedTomTom = TomTom
TomTom = nil
ns.UI.refreshAll()
expect(ns.db.navArrow == "tomtom" and ns.Core.usingTomTom() == false and NavigatorForeverTrackerHUD:IsShown() == true,
	"Saved 'tomtom' without TomTom falls back to our compass")
local chatBefore = #chatLog
ns.Core.setWaypoint(1429, 0.33, 0.33, "Yedek Testi", nil, true)
expect(NavigatorForeverTrackerHUD:IsShown() == true and #chatLog == chatBefore, "New targets use our HUD silently while TomTom is missing")

-- A TomTom whose AddWaypoint throws (other API version): caught, our compass takes over
TomTom = {
	AddWaypoint = function() error("TomTom: different API") end,
	RemoveWaypoint = function() error("TomTom: different API") end,
}
local apiOk = pcall(ns.Core.setWaypoint, 1429, 0.36, 0.36, "API Testi", nil, true)
expect(apiOk and ns.Core.usingTomTom() == false and NavigatorForeverTrackerHUD:IsShown() == true,
	"A TomTom AddWaypoint error is caught and our compass takes over")
TomTom = savedTomTom
ns.Core.setNavArrow("tomtom", true)
expect(ns.Core.usingTomTom() == true and lastAdded().title == "API Testi" and NavigatorForeverTrackerHUD:IsShown() == false,
	"Picking TomTom again retries and sends the target to TomTom")

-- New sessions (fresh addon load + PLAYER_LOGIN). Earlier event frames are detached so only the new session reacts.
local function newSession(db)
	for _, fr in ipairs(frames) do fr._events = nil end
	NavigatorForeverDB = db
	local ns2 = {}
	for _, f in ipairs(files) do
		local chunk, err = loadfile(dir .. "/" .. f)
		if not chunk then error("load " .. f .. ": " .. tostring(err)) end
		chunk(ADDON, ns2)
	end
	fire("PLAYER_LOGIN")
	runTimers()
	return ns2
end

TomTom = makeTomTom()
local popBefore = popupCount(ARROW_POPUP)
local nsA = newSession({ lang = "tr" })
expect(popupCount(ARROW_POPUP) == popBefore + 1, "Login with TomTom loaded and no saved choice asks once after login")
clickPopup(ARROW_POPUP, 1)
expect(nsA.db.navArrow == "own" and nsA.Core.usingTomTom() == false, "Clicking 'Navigator Compass' saves db.navArrow = own")

local nsB = newSession({ lang = "tr", navArrow = "tomtom" })
expect(popupCount(ARROW_POPUP) == popBefore + 1 and nsB.Core.usingTomTom() == true, "A saved choice is never asked again and TomTom is used at once")
nsB.UI.openMenu("settings")
local ttCheck = NavigatorForeverMenuFrame._settingsHolder._tomtomCheck
expect(ttCheck ~= nil and ttCheck:GetChecked() == true and ttCheck._label:GetText():find("TomTom", 1, true) ~= nil,
	"Settings shows the TomTom arrow option, checked")
nsB.Core.setWaypoint(1429, 0.30, 0.70, "Ayar Testi", nil, true)
local uidB = lastAdded()
expect(uidB.title == "Ayar Testi" and NavigatorForeverTrackerHUD:IsShown() == false, "Session with saved 'tomtom' sends targets to TomTom")
ttCheck:SetChecked(false)
ttCheck._OnClick(ttCheck)
expect(nsB.db.navArrow == "own" and wasRemoved(uidB) and NavigatorForeverTrackerHUD:IsShown() == true and ttCheck:GetChecked() == false,
	"Unticking the Settings option switches to our compass and removes our TomTom waypoint")
ttCheck:SetChecked(true)
ttCheck._OnClick(ttCheck)
expect(nsB.db.navArrow == "tomtom" and lastAdded().title == "Ayar Testi" and NavigatorForeverTrackerHUD:IsShown() == false and ttCheck:GetChecked() == true,
	"Ticking it sends the target to TomTom again and hides the HUD")

TomTom = nil
local nsC = newSession({ lang = "tr", navArrow = "tomtom" })
expect(popupCount(ARROW_POPUP) == popBefore + 1 and nsC.Core.usingTomTom() == false, "Without TomTom a saved 'tomtom' choice shows no popup and falls back to our compass")
local chatBeforeC = #chatLog
nsC.Core.setWaypoint(1429, 0.30, 0.70, "Yedek", nil, true)
expect(NavigatorForeverTrackerHUD:IsShown() == true and #chatLog == chatBeforeC, "The fallback is silent and our HUD shows the target")

-- Scenario 12: True-3D 88-frame sprite-sheet navigation arrows (8 3D styles + classic Compass, Settings picker & /nf stil)
expect(nsC.db.arrowStyle == "crest3d", "Default navigation arrow style is crest3d (Camelot Crest 3D)")
expect(NavigatorForeverTrackerHUD._arrow._tex:find("Arrow3D_Crest", 1, true) ~= nil and NavigatorForeverTrackerHUD._ring:IsShown() == false,
	"3D arrow mode loads Arrow3D_Crest sprite sheet and hides the flat 2D ring")
if NavigatorForeverTrackerHUD._OnUpdate then
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.05)
end
local tc = NavigatorForeverTrackerHUD._arrow._tc
expect(tc ~= nil and NavigatorForeverTrackerHUD._arrow._rot == 0 and math.abs((tc[2] - tc[1]) - (64 / 512)) < 0.001 and math.abs((tc[4] - tc[3]) - (46 / 512)) < 0.001,
	"3D arrow HUD slices exact 64x46 cell UV from 512x512 atlas with zero 2D rotation")

nsC.UI.openMenu("settings")
local arrowBtns = NavigatorForeverMenuFrame._settingsHolder._arrowBtns
expect(arrowBtns ~= nil and #arrowBtns == 9, "Settings displays all 9 navigation arrow style buttons (8 3D + Compass)")
arrowBtns[6]._OnClick(arrowBtns[6]) -- obsidian3d
expect(nsC.db.arrowStyle == "obsidian3d" and NavigatorForeverTrackerHUD._arrow._tex:find("Arrow3D_Obsidian", 1, true) ~= nil,
	"Clicking Obsidian 3D in Settings switches live HUD to Arrow3D_Obsidian immediately")
arrowBtns[9]._OnClick(arrowBtns[9]) -- compass (classic 2D ring)
expect(nsC.db.arrowStyle == "compass" and NavigatorForeverTrackerHUD._ring:IsShown() == true and NavigatorForeverTrackerHUD._arrow._tex == nsC.ARROW_TEX,
	"Clicking Compass in Settings restores the classic 2D rotating bronze ring & spearhead")
SlashCmdList["NAVIGATORFOREVER"]("stil buzul")
expect(nsC.db.arrowStyle == "frost3d" and NavigatorForeverTrackerHUD._arrow._tex:find("Arrow3D_Frost", 1, true) ~= nil,
	"/nf stil buzul switches directly to Frost 3D sprite sheet")
SlashCmdList["NAVIGATORFOREVER"]("stil")
expect(nsC.db.arrowStyle == "drake3d" and NavigatorForeverTrackerHUD._arrow._tex:find("Arrow3D_Drake", 1, true) ~= nil,
	"/nf stil with no args cycles cleanly to the next 3D arrow style")
arrowBtns[1]._OnClick(arrowBtns[1]) -- restore default crest3d
expect(nsC.db.arrowStyle == "crest3d" and arrowBtns[1]._glow:IsShown() == true and arrowBtns[6]._glow:IsShown() == false,
	"Active arrow style highlight glow tracks the chosen navigation arrow")

-- Scenario 13: Quick Toggle Discovery Points right on Zone Info Plaque (single Left-click toggle; no Right-click required!)
WorldMapFrame:Show()
WorldMapFrame:SetMapID(1429)
runTimers()
local function countShownDiscPins()
	local n = 0
	for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
		if ch:IsShown() and ch._point and not ch._explored then n = n + 1 end
	end
	return n
end
local discBtn = NavigatorForeverZoneInfoBar._discBtn
expect(discBtn ~= nil and discBtn:IsShown() == true, "Zone Info Plaque displays interactive discovery segment button on zones with exploration")
expect(nsC.db.showDiscovery == true and countShownDiscPins() > 0, "Discovery pins are visible before toggling plaque discovery segment")
discBtn._OnClick(discBtn, "RightButton")
expect(nsC.db.showDiscovery == true and countShownDiscPins() > 0, "Right-clicking plaque discovery segment is ignored (no right-click required on map plaque)")
discBtn._OnClick(discBtn, "LeftButton")
expect(nsC.db.showDiscovery == false and countShownDiscPins() == 0, "Left-clicking plaque discovery segment toggles World Map discovery pins OFF immediately")
expect(NavigatorForeverZoneInfoBar._text:GetText():find(":118:112:106|t", 1, true) ~= nil and NavigatorForeverZoneInfoBar._text:GetText():find("|cff8c8276", 1, true) ~= nil,
	"Zone Info Plaque visibly dims discovery icon and percentage while pins are hidden")
discBtn._OnClick(discBtn, "LeftButton")
expect(nsC.db.showDiscovery == true and countShownDiscPins() > 0, "Left-clicking plaque discovery segment again toggles World Map discovery pins ON immediately")
expect(NavigatorForeverZoneInfoBar._text:GetText():find(":118:112:106|t", 1, true) == nil,
	"Zone Info Plaque restores bright discovery icon once pins are shown again")

-- Discovery pin Left-click sets 3D arrow and clicking the active pin again clears it cleanly
do
	local firstDiscPin = nil
	for _, ch in ipairs(NavigatorForeverCanvasOverlay._children) do
		if ch:IsShown() and ch._point and not ch._explored then firstDiscPin = ch; break end
	end
	expect(firstDiscPin ~= nil, "Found a visible unexplored discovery pin on Elwynn Forest")
	firstDiscPin._OnClick(firstDiscPin, "LeftButton")
	expect(nsC.activeTarget ~= nil and nsC.activeTarget.overlayKey == firstDiscPin._point.key, "Left-clicking discovery pin sets 3D arrow target")
	firstDiscPin._OnClick(firstDiscPin, "LeftButton")
	expect(nsC.activeTarget == nil, "Left-clicking the active discovery pin again clears the 3D arrow cleanly")
end

-- Scenario 14: Quest rows use exact WoW difficulty colors (Gray / Green / Yellow / Orange / Red) for the whole title (including Active quests!)
local origUnitLevel, origGetDiff = UnitLevel, GetQuestDifficultyColor
UnitLevel = function() return 46 end
GetQuestDifficultyColor = function(lvl)
	if lvl >= 51 then return { r = 1.0, g = 0.1, b = 0.1 }
	elseif lvl >= 49 then return { r = 1.0, g = 0.5, b = 0.25 }
	elseif lvl >= 44 then return { r = 1.0, g = 1.0, b = 0.0 }
	elseif lvl > 37 then return { r = 0.25, g = 0.75, b = 0.25 }
	else return { r = 0.5, g = 0.5, b = 0.5 } end
end
nsC.db.hideLowLevelQuests = false
nsC.UI.openMenu("quests")
NavigatorForeverMenuFrame._subBars.quests._fltAll._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltAll)
-- Elwynn Forest mock quest 1003 is Active (Lv 6), trivial gray for Lv 46!
local foundGrayActive = false
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest.id == 1003 then
		local c = ch._name._textColor
		foundGrayActive = c ~= nil and math.abs(c[1] - 0.62) < 0.02 and math.abs(c[2] - 0.62) < 0.02 and math.abs(c[3] - 0.62) < 0.02 and ch._icon._desat == true
	end
end
expect(foundGrayActive == true, "Gray active quest displays entire title in WoW gray (NOT hardcoded green) and desaturates icon")

-- For a Level 7 player, Lv 7 active quest 1003 displays in exact WoW yellow (normal difficulty)
UnitLevel = function() return 7 end
GetQuestDifficultyColor = function(lvl)
	if lvl == 7 then return { r = 1.0, g = 1.0, b = 0.0 } end
	return { r = 0.5, g = 0.5, b = 0.5 }
end
nsC.UI.refreshAll()
local foundYellowActive = false
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest.id == 1003 then
		local c = ch._name._textColor
		foundYellowActive = c ~= nil and c[1] > 0.95 and c[2] > 0.95 and c[3] < 0.05 and ch._icon._desat == false
	end
end
expect(foundYellowActive == true, "Level-appropriate active quest displays in exact Blizzard GetQuestDifficultyColor (yellow) with bright icon")

-- A locked quest (1004, prerequisite missing) keeps a dim name; only its [level] is in the difficulty colour
local lockedDim = false
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest.id == 1004 then
		local c = ch._name._textColor
		lockedDim = c ~= nil and math.abs(c[1] - 0.62) < 0.01 and math.abs(c[2] - 0.58) < 0.01 and math.abs(c[3] - 0.52) < 0.01
			and ch._item.display:find("^|cff%x%x%x%x%x%x%[5%] |r") ~= nil
	end
end
expect(lockedDim == true, "Locked quest name stays dim; only its [level] shows the difficulty colour")
UnitLevel, GetQuestDifficultyColor = origUnitLevel, origGetDiff

-- Scenario 15: A dungeon's active quest shows in the Quests tab of the zone its entrance is in
WorldMapFrame:SetMapID(2548)
runTimers()
-- openMenu toggles: it would close the panel Scenario 14 left open
if not NavigatorForeverMenuFrame:IsShown() then nsC.UI.openMenu("quests") end
expect(NavigatorForeverMenuFrame:IsShown() == true, "The Navigator panel is open on Riverglades")
NavigatorForeverMenuFrame._subBars.quests._fltAll._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltAll)
local function findQuestRow(id)
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest.id == id then return ch end
	end
end
local kiRow = findQuestRow(1102)
expect(kiRow ~= nil and kiRow._item.right == "Aktif" and kiRow._item.display:find("[41] D Key Ingredients", 1, true) ~= nil
	and (kiRow._item.sub == nil or kiRow._item.sub:find("Krol'dok", 1, true) == nil),
	"Key Ingredients (Krol'dok Stronghold) is listed as Active in Riverglades as '[41] D Key Ingredients'")
local npRow = findQuestRow(1101)
expect(npRow ~= nil and npRow._item.display:find("[38+] Not My Circus", 1, true) ~= nil, "An elite zone quest shows [38+], as in Questie, and gets no D")
local kiTip, kiTipColor = {}, {}
GameTooltip.AddLine = function(_, line, r, g, b)
	kiTip[#kiTip + 1] = tostring(line)
	kiTipColor[#kiTip] = { r, g, b }
end
kiRow._OnEnter(kiRow)
GameTooltip.AddLine = nil
local kiTipDungeon = false
for _, line in ipairs(kiTip) do if line == "Zindan: Krol'dok Stronghold" then kiTipDungeon = true end end
expect(kiTipDungeon, "The dungeon quest's tooltip names its dungeon")
local function tipHasLine(tip, text)
	for _, line in ipairs(tip) do if line:find(text, 1, true) then return line end end
end
local leatherLine, ironLine = tipHasLine(kiTip, "0/4 Thick Leather"), tipHasLine(kiTip, "12/12 Iron Bar")
expect(leatherLine ~= nil and leatherLine:find("- 0/4 Thick Leather", 1, true) == 1 and leatherLine:find("4 kald", 1, true) ~= nil
	and ironLine ~= nil and ironLine:find("- 12/12 Iron Bar", 1, true) == 1 and ironLine:find("kald", 1, true) == nil,
	"A quest in the log lists its objectives as the game does, '- 0/4 Thick Leather', with how many are left")
local function tipLineIndex(tip, text)
	for i, line in ipairs(tip) do if line:find(text, 1, true) then return i end end
end
local leatherColor = kiTipColor[tipLineIndex(kiTip, "0/4 Thick Leather")]
local ironColor = kiTipColor[tipLineIndex(kiTip, "12/12 Iron Bar")]
expect(leatherColor[1] == 1 and leatherColor[2] == 1 and ironColor[1] == 0.5 and ironColor[2] == 0.5,
	"An unfinished objective is white and a finished one grey, as in the game's Quest Log tooltip")
local repLines = {}
for _, line in ipairs(kiTip) do if line:find("+37.5", 1, true) or line:find("Earthen Ring", 1, true) then repLines[#repLines + 1] = line end end
local repLongest = 0
for _, line in ipairs(repLines) do repLongest = math.max(repLongest, #line) end
expect(#repLines >= 2 and repLongest <= 50 and repLines[1]:find("+37.5 Horde / +37.5 Undercity", 1, true) ~= nil
	and repLines[#repLines]:find("+300 Earthen Ring$") ~= nil,
	"A long reputation reward wraps between factions instead of making the tooltip very wide")
local kiTitleColor = kiTipColor[1]
expect(kiTip[1] == "Key Ingredients" and kiTitleColor[1] == 1 and kiTitleColor[2] > 0.8 and kiTitleColor[3] == 0,
	"The tooltip's title is the quest's name in gold, as in the game's Quest Log tooltip")
local hintIdx = tipLineIndex(kiTip, "Görev Günl")
expect(hintIdx ~= nil and kiTip[hintIdx]:sub(1, 1) == "<" and kiTipColor[hintIdx][2] == 1 and kiTipColor[hintIdx][1] < 0.2
	and tipLineIndex(kiTip, "Durum:") == nil and tipLineIndex(kiTip, "Hedefler:") == nil,
	"The click hints are green <...> lines and the tooltip has no Status or Objectives header")
-- The row's tooltip opens to the left of the row and downwards, and is lifted to stay inside the map window
local tipPoints = {}
GameTooltip.SetPoint = function(_, pt, rel, relPt, x, y) tipPoints[#tipPoints + 1] = { pt, rel, relPt, x, y } end
GameTooltip.ClearAllPoints = function() tipPoints = {} end
local geoFrames = { WorldMapFrame, NavigatorForeverMenuFrame }
for _, f in ipairs(geoFrames) do
	f.GetBottom = function() return 100 end
	f.GetTop = function() return 750 end
end
local tipH = 230
GameTooltip.GetHeight = function() return tipH end
local rowTop = 600
kiRow.GetTop = function() return rowTop end
kiRow.GetLeft = function() return 112 end -- the row sits 12 px inside the panel's left edge (100)
kiRow._OnEnter(kiRow)
local p1 = tipPoints[1]
expect(#tipPoints == 1 and p1[1] == "TOPRIGHT" and p1[2] == kiRow and p1[3] == "TOPLEFT" and p1[5] == 0,
	"A row's tooltip opens beside the row, tops level, downwards inside the window")
expect(p1[4] == -22, "The tooltip keeps a 10 px gap from the panel's left edge instead of touching the list")
rowTop = 200
kiRow._OnEnter(kiRow)
expect(#tipPoints == 1 and tipPoints[1][5] == 136, "A tooltip that would run past the window's bottom is lifted just enough to stay inside")
rowTop, tipH = 700, 700
kiRow._OnEnter(kiRow)
expect(#tipPoints == 1 and tipPoints[1][5] == 44, "A tooltip taller than the window is never lifted above the window's top")
for _, f in ipairs(geoFrames) do f.GetBottom, f.GetTop = nil, nil end
GameTooltip.SetPoint, GameTooltip.ClearAllPoints, GameTooltip.GetHeight, kiRow.GetTop, kiRow.GetLeft = nil, nil, nil, nil, nil
local npTip = {}
GameTooltip.AddLine = function(_, line) npTip[#npTip + 1] = tostring(line) end
npRow._OnEnter(npRow)
GameTooltip.AddLine = nil
expect(tipHasLine(npTip, "Bring 10 Briny Seafood Stew") ~= nil and tipHasLine(npTip, "- 0/") == nil
	and tipHasLine(npTip, "<Sol t") ~= nil and tipHasLine(npTip, "Görev detay") ~= nil,
	"A quest not picked up yet shows Questie's objective summary instead")

-- The dungeon's quests sit under a header with its name, after the zone's own quests, in every filter
local function shownRows()
	local out = {}
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then
			out[#out + 1] = ch._item.kind == "quest" and ch._item.quest.id or (ch._item.kind .. ":" .. tostring(ch._item.plainName))
		end
	end
	return table.concat(out, ",")
end
local subQ = NavigatorForeverMenuFrame._subBars.quests
expect(shownRows() == "1101,dungeonHeader:Krol'dok Stronghold,1103,1102",
	"All: the zone's quest, then a Krol'dok Stronghold header with its quests under it (" .. shownRows() .. ")")
subQ._fltActive._OnClick(subQ._fltActive)
runTimers()
expect(shownRows() == "dungeonHeader:Krol'dok Stronghold,1102", "Active: the header with the active dungeon quest under it (" .. shownRows() .. ")")
subQ._fltAvail._OnClick(subQ._fltAvail)
runTimers()
expect(shownRows() == "1101,dungeonHeader:Krol'dok Stronghold,1103", "Available: the header comes back with the dungeon's available quest (" .. shownRows() .. ")")
subQ._fltLocked._OnClick(subQ._fltLocked)
runTimers()
expect(shownRows():find("dungeonHeader", 1, true) == nil, "A filter with no dungeon quest shows no dungeon header")
local hdrRow
subQ._fltAll._OnClick(subQ._fltAll)
runTimers()
for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
	if ch:IsShown() and ch._item and ch._item.kind == "dungeonHeader" then hdrRow = ch end
end
local targetBeforeHeader = nsC.activeTarget
hdrRow._OnClick(hdrRow, "LeftButton")
hdrRow._OnClick(hdrRow, "RightButton")
expect(hdrRow ~= nil and nsC.activeTarget == targetBeforeHeader, "Clicking the dungeon header does nothing")

-- An active quest whose objectives are done says Complete (Tamamlandı in Turkish), in green, and its tooltip says so
mockReadyTurnIn[1102] = true
subQ._fltActive._OnClick(subQ._fltActive)
runTimers()
local doneRow = findQuestRow(1102)
local doneColor = doneRow and doneRow._right._textColor
expect(doneRow ~= nil and doneRow._item.right == "Tamamlandı" and doneRow._item.complete == true
	and doneColor ~= nil and doneColor[2] > 0.9 and doneColor[1] < 0.5,
	"A completed quest's row says Tamamlandı in green instead of Aktif")
local doneTip = {}
GameTooltip.AddLine = function(_, line) doneTip[#doneTip + 1] = tostring(line) end
doneRow._OnEnter(doneRow)
GameTooltip.AddLine = nil
local doneTipStatus = false
for _, line in ipairs(doneTip) do if line:find("Teslim edilmeye haz", 1, true) then doneTipStatus = true end end
expect(doneTipStatus, "The completed quest's tooltip says it is complete and ready to turn in")
mockReadyTurnIn[1102] = nil
nsC.UI.refreshMenu()

-- Scenario 15b: The Dungeons filter: a dungeon picked by the player shows its quests, the ones to be done before them in
-- their order, and the givers of what can be taken now on the map; each faction only its own
;(function()
	-- Both forms of Questie's function tell a locked quest from an available one
	for _, old in ipairs({ false, true }) do
		mockOldQuestie = old
		nsC.Core.clearQuestCache(true)
		local st = {}
		for _, q in ipairs(nsC.Core.getZoneQuestSummary(1429).missing) do st[q.id] = q.status end
		expect(st[1002] == "available" and st[1004] == "locked" and st[1003] == "active" and st[1006] == nil,
			"Questie " .. (old and "before" or "since") .. " 12.19: a quest behind another one is locked, another race's is left out")
	end
	mockOldQuestie = false

	local Q, Z, J = mockQuestieMods.QuestieDB, mockQuestieMods.ZoneDB, mockQuestieMods.QuestieJourney
	local old = { query = Q.QueryQuestSingle, npc = Q.QueryNPCSingle, item = Q.QueryItemSingle, doable = Q.IsDoableVerbose, ptr = Q.QuestPointers,
		zoneMap = J.zoneMap, byArea = Z.GetUiMapIdByAreaId, dungeons = mockQuestieDungeons, onQuest = C_QuestLog.IsOnQuest,
		faction = UnitFactionGroup, level = UnitLevel, info = C_Map.GetMapInfo, toWorld = C_Map.GetWorldPosFromMapPos,
		fromWorld = C_Map.GetMapPosFromWorldPos, vector = CreateVector2D }
	local DS = Q.DoableStates
	DS.LEVEL_TOO_LOW, DS.MISSING_REPUTATION = 4, 9
	-- [id] = { name, level, zone area, giver, { before }, "one" | "all", only for, needs level }
	local quests = {
		[8001] = { "Red Silk Bandanas", 17, 1581, 8104, { 8002 } },
		[8002] = { "The Defias Brotherhood 3", 18, 40, 8103, { 8003 } },
		[8003] = { "The Defias Brotherhood 2", 18, 40, 8103, { 8004, 8005 }, "all" },
		[8004] = { "The Defias Brotherhood 1", 18, 40, 8103 },
		[8005] = { "Poor Old Blanchy", 12, 40, 8103 },
		[8006] = { "Collecting Memories", 18, 1581, 8101 },
		[8007] = { "Oh Brother", 20, 1581, 8101 },
		[8008] = { "Slay the Alliance in Deadmines", 18, 1581, 8102 },       -- a Horde giver, no race set in the data
		[8009] = { "An Underground Letter", 22, 1581, nil, nil, nil, nil, nil, 7001 }, -- starts from an item
		[8010] = { "Too Early", 30, 1581, 8101, nil, nil, nil, 25 },
		[8011] = { "Two Ways In", 19, 1581, 8107, { 8012, 8013 } },
		[8012] = { "The Horde's Way", 18, 40, 8102, nil, nil, "Horde" },
		[8013] = { "The Alliance's Way", 18, 40, 8103, nil, nil, "Alliance" },
		[8014] = { "The Second Half", 21, 1581, 8105, { 8001 } },
		[8021] = { "Deep Fires", 16, 2437, 8102, nil, nil, "Horde" },
		[8031] = { "Core Matters", 60, 2717, 8106 },
	}
	for i = 1, 9 do -- a long row of quests before the last one
		quests[8040 + i] = { "Link " .. i, 50 + i, i == 9 and 2437 or 1637, 8102, i > 1 and { 8039 + i } or nil, nil, "Horde" }
	end
	local npcs = {
		[8101] = { "Wilder Thistlenettle", "A", 1519, 65.4, 21.2 },
		[8102] = { "Neeru Fireblade", "H", 1637, 49.5, 50.6 },
		[8103] = { "Gryan Stoutmantle", "A", 40, 56.3, 47.5 },
		[8104] = { "Scout Riell", "A", 40, 56.7, 47.3 },
		[8105] = { "A Captive", "AH", 1581, -1, -1 }, -- stands inside the dungeon
		[8106] = { "Lothos Riftwaker", "AH", 51, 35, 85 },
		[8107] = { "A Wanderer", "AH", 40, 30, 30 },
	}
	local mapOf = { [40] = 1436, [1519] = 1453, [1637] = 1454, [51] = 1427 }
	local done, log, ready = {}, { [8007] = true }, {}
	local side, level = "Alliance", 20
	local function state(id)
		local q = quests[id]
		if not q then return nil end
		if done[id] then return DS.COMPLETED end
		if log[id] then return DS.QUEST_LOG end
		if q[7] and q[7] ~= side then return DS.WRONG_RACE end
		if q[8] and level < q[8] then return DS.LEVEL_TOO_LOW end
		local met, all = false, true
		for _, p in ipairs(q[5] or {}) do met, all = met or done[p] == true, all and done[p] == true end
		if q[5] and not (q[6] == "all" and all or q[6] ~= "all" and met) then return q[6] == "all" and DS.NO_PREQUESTGROUP or DS.NO_PREQUESTSINGLE end
		return DS.AVAILABLE
	end
	Q.IsDoableVerbose = function(id, returnText, ...)
		if quests[id] then return nil, nil, returnText and state(id) or DS.AVAILABLE end
		return old.doable(id, returnText, ...)
	end
	Q.QueryQuestSingle = function(id, field)
		local q = quests[id]
		if not q then return old.query(id, field) end
		if field == "name" then return q[1] elseif field == "questLevel" then return q[2] elseif field == "zoneOrSort" then return q[3] end
		if field == "startedBy" then return { q[4] and { q[4] } or nil, nil, q[9] and { q[9] } or nil } end
		if field == "finishedBy" then return { { q[4] or 8103 } } end
		if field == "preQuestSingle" then return q[6] ~= "all" and q[5] or nil elseif field == "preQuestGroup" then return q[6] == "all" and q[5] or nil end
		if field == "requiredLevel" then return q[8] or 1 end
		return nil
	end
	Q.QueryNPCSingle = function(id, field)
		local n = npcs[id]
		if not n then return old.npc(id, field) end
		if field == "name" then return n[1] elseif field == "friendlyToFaction" then return n[2] elseif field == "spawns" then return { [n[3]] = { { n[4], n[5] } } } end
	end
	Q.QueryItemSingle = function(id, field) return id == 7001 and field == "name" and "A Torn Letter" or nil end
	Q.QuestPointers = setmetatable({}, { __index = function(_, id) return quests[id] and 1 or old.ptr[id] end })
	mockQuestieDungeons = {
		[1581] = { "The Deadmines", {}, 40, { { 40, 42.5, 71.7 } } },
		[2437] = { "Ragefire Chasm", {}, 1637, { { 1637, 52.6, 49.0 } } },
		[2717] = { "Molten Core", {}, 51, { { 51, 34.8, 85.3 } } },
		[2597] = { "Alterac Valley", {}, 36, { { 36, 40, 40 } } },
	}
	J.zoneMap = { [12] = old.zoneMap[12], [1581] = {}, [2437] = {}, [2717] = {}, [2597] = { [8006] = true } }
	for id, q in pairs(quests) do if J.zoneMap[q[3]] then J.zoneMap[q[3]][id] = true end end
	Z.GetUiMapIdByAreaId = function(self, aid) return mapOf[aid] or old.byArea(self, aid) end
	C_QuestLog.IsOnQuest = function(id) return log[id] == true end
	mockQuestObjectives[8007] = { { text = "1/4 Miners' Union Card", finished = false, numFulfilled = 1, numRequired = 4 } }
	UnitFactionGroup = function() return side end
	UnitLevel = function() return level end
	C_Map.GetMapInfo = function(id)
		local names = { [1436] = "Westfall", [1453] = "Stormwind City", [1454] = "Orgrimmar", [1427] = "Searing Gorge" }
		return names[id] and { mapID = id, name = names[id], mapType = 3 } or old.info(id)
	end

	local m = NavigatorForeverMenuFrame
	local sub = m._subBars.quests
	local function reset()
		nsC.Core.clearQuestCache(true)
		nsC.UI.refreshAll()
		runTimers()
	end
	-- The list as text: a header with "+" (closed) or "-" (open), a pre-quest with its number, a quest with its status
	local function rows()
		local out = {}
		for _, ch in ipairs(m._listHolder._children) do
			local it = ch:IsShown() and ch._item
			if it and it.kind == "categoryHeader" then
				out[#out + 1] = (it.expanded and "-" or "+") .. it.plainName
			elseif it and it.kind == "quest" then
				out[#out + 1] = (it.stepNo and (it.stepNo .. "/" .. it.stepCount .. ":") or "") .. it.quest.id .. it.quest.status:sub(1, 2)
			elseif it and it.kind ~= "trackDungeon" then
				out[#out + 1] = it.kind
			end
		end
		return table.concat(out, " ")
	end
	local function row(what)
		for _, ch in ipairs(m._listHolder._children) do
			local it = ch:IsShown() and ch._item
			if it and (it.plainName == what and it.kind == "categoryHeader" or it.quest and it.quest.id == what or it.kind == what) then return ch end
		end
	end
	local function click(what, btn)
		local r = row(what)
		r._OnClick(r, btn or "LeftButton")
		runTimers()
	end
	local function pins()
		local out = {}
		for _, f in ipairs(frames) do
			if f._spot and f._shown then out[#out + 1] = f end
		end
		local function lowest(pin)
			local id = math.huge
			for _, e in ipairs(pin._spot.quests) do id = math.min(id, e.quest.id) end
			return id
		end
		table.sort(out, function(a, b) return lowest(a) < lowest(b) end)
		return out
	end
	local function pinIds()
		local out = {}
		for _, p in ipairs(pins()) do
			local ids = {}
			for _, e in ipairs(p._spot.quests) do ids[#ids + 1] = e.quest.id end
			table.sort(ids)
			out[#out + 1] = table.concat(ids, "+")
		end
		return table.concat(out, " ")
	end
	local function tipOf(frame)
		local lines = {}
		GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
		frame._OnEnter(frame)
		GameTooltip.AddLine = nil
		return table.concat(lines, "\n")
	end
	local function has(text, what) return text ~= nil and text:find(what, 1, true) ~= nil end

	WorldMapFrame:SetMapID(1436)
	reset()
	local countsBefore = sub._fltAvail._label:GetText()
	sub._fltDungeons._OnClick(sub._fltDungeons)
	runTimers()
	expect(rows() == "+The Deadmines +Molten Core" and sub._fltDungeons._active == true and sub._fltAll._active == false,
		"Dungeons: the dungeons with quests for an Alliance character, by level, raids last, no battleground (" .. rows() .. ")")
	expect(sub._fltAvail._label:GetText() == countsBefore and #pins() == 0, "The other filters keep their counts, and nothing is marked before a dungeon is picked")
	expect(row("The Deadmines")._item.hasHere == true and row("Molten Core")._item.hasHere == false
		and has(row("The Deadmines")._item.display, "[17-26]") and row("The Deadmines")._item.right == "(7)"
		and row("The Deadmines")._right:IsShown() and row("The Deadmines")._catToggle:IsShown(),
		"A dungeon of the player's level is lit; the header has its levels and how many quests are left")

	click("The Deadmines")
	expect(rows() == "-The Deadmines 8007ac 8006av 8009av 8010lo 8011lo 1/1:8013av 8001lo 1/4:8004av 2/4:8005av 3/4:8003lo 4/4:8002lo 8014lo +Molten Core",
		"The picked dungeon: the quest in the log, the available ones, then each locked one with what comes before it, in order, nothing twice, nothing of the Horde's (" .. rows() .. ")")
	expect(has(row(8007)._item.sub, "1/4 Miners' Union Card") and has(row(8006)._item.sub, "Stormwind City") and has(row(8006)._item.sub, "Wilder Thistlenettle")
		and has(row(8009)._item.sub, "A Torn Letter") and row(8010)._item.right == "Sv 25" and has(row(8001)._item.sub, "4 ön görev"),
		"A row says what is left to do, who gives the quest and where, the item it starts from, the level it needs or how many come first")
	expect(row(8004)._item.indent == 16 and row(8004)._icon._at[2] == 20 and row(8001)._icon._at[2] == 4 and not has(row(8001)._item.display, " D "),
		"A pre-quest stands a little to the right; a quest under its dungeon's header needs no D")
	local tip = tipOf(row(8001))
	expect(has(tip, "caklar (4):") and has(tip, "1. |cffffd140[!]|r [18] The Defias Brotherhood 1") and has(tip, "4. [18] The Defias Brotherhood 3")
		and tip:find("Brotherhood 1", 1, true) < tip:find("Brotherhood 3", 1, true), "A locked quest's tooltip lists all that comes before it, in order")
	expect(has(tipOf(row(8003)), "Ön görev 3/4: Red Silk Bandanas") and has(tipOf(row(8010)), "25. seviye gerekiyor")
		and has(tipOf(row(8009)), "yor: A Torn Letter") and has(tipOf(row(8014)), "Zincir Ba"), "A pre-quest's tooltip names the quest it is for; a level or an item is told")

	-- On the map: who gives what can be taken now
	expect(pinIds() == "8004+8005+8013", "Westfall: one mark at Gryan Stoutmantle for his three quests (" .. pinIds() .. ")")
	local gryan = pins()[1]
	tip = tipOf(gryan)
	expect(has(tip, "Gryan Stoutmantle") and has(tip, "Zindan: The Deadmines") and has(tip, "Two Ways In") and has(tip, "Red Silk Bandanas") and gryan._badge._atlas == "Dungeon",
		"The mark's tooltip has the giver, the dungeon and the quest each one leads to")
	nsC.Core.clearWaypoint()
	gryan._OnClick(gryan, "LeftButton")
	expect(nsC.activeTarget ~= nil and nsC.activeTarget.mapID == 1436 and math.abs(nsC.activeTarget.nx - 0.563) < 0.001, "A click on the mark leads the arrow to the giver")
	gryan._OnClick(gryan, "LeftButton")
	expect(nsC.activeTarget == nil, "A second click takes the arrow away")

	-- A right-click in the list: to the first quest of the row, and the map goes there
	click(8006, "RightButton")
	expect(WorldMapFrame:GetMapID() == 1453 and nsC.activeTarget.mapID == 1453 and pinIds() == "8006" and has(rows(), "-The Deadmines 8007ac"),
		"A right-click on a quest opens its giver's map, with the mark there and the list still on the dungeon")
	click(8001, "RightButton")
	expect(WorldMapFrame:GetMapID() == 1436 and nsC.activeTarget.mapID == 1436, "A right-click on a locked quest leads to the first one before it")

	-- A left-click opens the quest's details, and the map goes to the one who gives it, whose mark is the big one
	local function pickedPin()
		for _, p in ipairs(pins()) do if p._spot.picked then return p end end
	end
	local function detail() return m._detailHolder:IsShown() end
	local function back()
		m._subBars.detail._backBtn._OnClick(m._subBars.detail._backBtn)
		runTimers()
	end
	nsC.Core.clearWaypoint()
	click(8006)
	expect(detail() and WorldMapFrame:GetMapID() == 1453 and pickedPin() ~= nil and pickedPin()._spot.picked.id == 8006 and pickedPin()._pulse:IsShown()
		and nsC.activeTarget == nil, "A click on a quest shows its details and its giver's map, with the giver marked")
	m._subBars.detail._navBtn._OnClick(m._subBars.detail._navBtn)
	runTimers()
	expect(nsC.activeTarget ~= nil and nsC.activeTarget.mapID == 1453 and math.abs(nsC.activeTarget.nx - 0.654) < 0.001 and detail(),
		"Start Navigation leads the arrow to the same giver")
	back()
	expect(not detail() and has(rows(), "-The Deadmines 8007ac") and pickedPin() == nil and pinIds() == "8006" and not pins()[1]._pulse:IsShown(),
		"Back in the list the giver is marked like the others")
	click(8001)
	expect(WorldMapFrame:GetMapID() == 1436 and pickedPin() ~= nil and pickedPin()._spot.picked.id == 8004 and #pins() == 1,
		"For a locked quest the mark is at the giver of the first one before it")
	back()

	-- In the other lists too, where the map stays
	sub._fltAvail._OnClick(sub._fltAvail)
	WorldMapFrame:SetMapID(1429)
	reset()
	click(1002)
	expect(detail() and WorldMapFrame:GetMapID() == 1429 and #pins() == 1 and pickedPin()._spot.loc.giverName == "Deputy Willem" and not pickedPin()._badge:IsShown()
		and has(tipOf(pickedPin()), "Deputy Willem") and not has(tipOf(pickedPin()), "Zindan"), "The details of a zone's quest mark its giver as well")
	back()
	expect(#pins() == 0, "The mark goes with the details")

	-- A zone with none of the givers makes way for the continent
	sub._fltDungeons._OnClick(sub._fltDungeons)
	runTimers()
	click("The Deadmines")
	click("The Deadmines")
	expect(WorldMapFrame:GetMapID() == 1415 and has(rows(), "-The Deadmines 8007ac"), "A dungeon opened on a map with none of its givers shows the continent with them")

	-- The continent: the same givers at their place in the world; a click opens the zone
	CreateVector2D = function(x, y) return { x = x, y = y } end
	C_Map.GetWorldPosFromMapPos = function(id, pos)
		if id == 1414 or id == 1454 then return 1, { x = pos.x, y = pos.y } end
		if id == 1415 then return 0, { x = pos.x, y = pos.y } end
		return 0, { x = 0.4 + pos.x / 10, y = 0.6 + pos.y / 10 }
	end
	C_Map.GetMapPosFromWorldPos = function(_, pos, id) return id, { x = pos.x, y = pos.y } end
	WorldMapFrame:SetMapID(1415)
	nsC.UI.refreshAll()
	runTimers()
	expect(pinIds() == "8004+8005+8013 8006", "The Eastern Kingdoms map has the givers of both zones (" .. pinIds() .. ")")
	WorldMapFrame:SetMapID(1414)
	nsC.UI.refreshAll()
	runTimers()
	expect(#pins() == 0, "Kalimdor has none of them")
	WorldMapFrame:SetMapID(1415)
	nsC.UI.refreshAll()
	runTimers()
	pins()[1]._OnClick(pins()[1], "LeftButton")
	runTimers()
	expect(WorldMapFrame:GetMapID() == 1436, "A click on a continent's mark opens the giver's zone")

	-- The dungeon tracker: the same quests in a window of their own, and the arrow that goes on with a quest
	;(function()
		local f = NavigatorForeverDungeonTracker
		local function list()
			local out = {}
			for _, r in ipairs(f._rows) do
				if r:IsShown() then out[#out + 1] = (r._item.stepNo and "." or "") .. r._item.quest.id end
			end
			return table.concat(out, " ")
		end
		local function trow(id)
			for _, r in ipairs(f._rows) do if r:IsShown() and r._item.quest.id == id then return r end end
		end
		local function tclick(id, btn)
			local r = trow(id)
			r._OnClick(r, btn or "LeftButton")
			runTimers()
		end
		local function lit()
			local out = {}
			for _, r in ipairs(f._rows) do if r:IsShown() and r._hl:IsShown() then out[#out + 1] = r._item.quest.id end end
			return table.concat(out, " ")
		end
		local function leads(to) return nsC.activeTarget ~= nil and has(nsC.activeTarget.label, to) end
		WorldMapFrame:SetMapID(1436)
		reset()
		nsC.Core.clearWaypoint(true)
		expect(not f:IsShown() and has(row("trackDungeon")._item.display, "pencerede takip et"), "Under the open dungeon stands the way to its own window, which is closed at first")
		click("trackDungeon")
		expect(f:IsShown() and f._title._text == "The Deadmines" and f._count._text == "0/7" and f._icon._atlas == "Dungeon"
			and list() == "8007 8006 8009 8010 8011 .8013 8001 .8004 .8005 .8003 .8002 8014",
			"The window has every quest of the dungeon, and under each the ones before it (" .. list() .. ", " .. tostring(f._count._text) .. ")")
		expect(has(trow(8007)._sub._text, "1/4 Miners' Union Card") and has(trow(8006)._sub._text, "Wilder Thistlenettle") and trow(8010)._right._text == "Sv 25"
			and trow(8001)._right._text == "" and not trow(8002)._sub:IsShown(), "A row says what is left to do, who gives the quest, or the level it needs")
		expect(trow(8001)._sub._text:match("^[^\n]*4 [^\n]*\n[^\n]*Westfall[^\n]*Scout Riell[^\n]*$") ~= nil and not has(trow(8006)._sub._text, "\n"),
			"How many quests come before it has a line of its own (" .. trow(8001)._sub._text:gsub("\n", " / ") .. ")")
		expect(trow(8007)._icon._tex == "Interface\\GossipFrame\\IncompleteQuestIcon" and trow(8006)._icon._tex == "Interface\\GossipFrame\\AvailableQuestIcon"
			and trow(8001)._icon._desat == true and trow(8004)._icon._at[4] == 20 and trow(8006)._icon._at[4] == 4, "The game's marks tell how a quest is; a pre-quest stands a little to the right")
		expect(has(row("trackDungeon")._item.display, "penceresini kapat") and f._h == 32 + math.min(f._child._h, 360) + 10, "The list offers to close it; the window is as tall as its rows")
		local r, before = trow(8010), trow(8010)._h
		r._name.GetStringHeight = function() return 24 end
		r._right.GetUnboundedStringWidth = function() return 30 end
		nsC.UI.updateDungeonTracker()
		expect(r._h == before + 12 and r._name._w == trow(8006)._name._w - 30, "A long name goes on in a second line, left of the level it needs (" .. tostring(before) .. " > " .. tostring(r._h) .. ", " .. tostring(r._name._w) .. ")")
		r._name.GetStringHeight, r._right.GetUnboundedStringWidth = nil, nil
		nsC.UI.updateDungeonTracker()
		local tip = tipOf(trow(8006))
		expect(has(tip, "Wilder Thistlenettle") and has(tip, "yere g") and not has(tip, "Ctrl"), "A row's tooltip tells of the quest and what a click does there")

		-- A click on a locked quest starts with the first one before it, and the arrow goes on from there
		tclick(8001)
		expect(leads("The Defias Brotherhood 1") and lit() == "8004" and WorldMapFrame:GetMapID() == 1436, "A click on a locked quest leads to the first one before it, whose row stays lit (" .. lit() .. ")")
		log[8004] = true
		mockQuestObjectives[8004] = { { text = "0/1 Talk", finished = false, numFulfilled = 0, numRequired = 1 } }
		reset()
		expect(lit() == "8004" and leads("The Defias Brotherhood 1"), "Taken, the arrow stays with it")
		log[8004], done[8004] = nil, true
		reset()
		expect(lit() == "8005" and leads("Poor Old Blanchy"), "Turned in, it goes on to the next one before the same quest (" .. lit() .. ")")
		done[8005] = true
		reset()
		done[8003] = true
		reset()
		done[8002] = true
		reset()
		expect(lit() == "8001" and leads("Red Silk Bandanas") and f._count._text == "0/7", "And at last to the quest itself (" .. lit() .. ")")
		nsC.Core.clearWaypoint(true)
		expect(lit() == "", "Without the arrow no row is lit")
		log[8001] = true
		reset()
		expect(nsC.activeTarget == nil and lit() == "", "Once the player takes the arrow away, it does not come back by itself")
		log[8001] = nil
		reset()
		tclick(8006)
		local target = nsC.activeTarget
		expect(nsC.Core.checkWaypointArrival(1453, target.nx, target.ny) == true and nsC.activeTarget == nil, "Arrived at the giver the arrow goes, as always")
		reset()
		expect(nsC.activeTarget == nil and lit() == "8006", "Nothing to follow yet: the quest is not taken")
		log[8006] = true
		reset()
		expect(nsC.activeTarget ~= nil and nsC.activeTarget ~= target and lit() == "8006", "The quest is taken: the arrow comes back for what it asks")
		target = nsC.activeTarget
		nsC.Core.setWaypoint(1429, 0.5, 0.5, "Elsewhere")
		done[8006], log[8006] = true, nil
		reset()
		expect(leads("Elsewhere") and lit() == "", "An arrow the player points elsewhere is left alone")
		nsC.Core.clearWaypoint(true)
		done[8006] = nil
		reset()

		-- Dead and back: the corpse's arrow in between does not end it
		tclick(8006)
		target = nsC.activeTarget
		local getCorpse, isDead = nsC.Core.getCorpseLocation, nsC.Core.isPlayerDeadOrGhost
		nsC.Core.getCorpseLocation = function() return 1429, 0.4, 0.4 end
		nsC.Core.isPlayerDeadOrGhost = function() return true end
		nsC.Core.updateCorpseWaypoint(true)
		reset()
		expect(nsC.activeTarget.isCorpse == true and lit() == "8006", "Dead, the arrow leads to the corpse and the quest is not forgotten")
		nsC.Core.getCorpseLocation, nsC.Core.isPlayerDeadOrGhost = getCorpse, function() return false end
		nsC.Core.updateCorpseWaypoint(true)
		reset()
		expect(nsC.activeTarget.label == target.label and lit() == "8006", "Alive again, the arrow is back on the quest")
		nsC.Core.isPlayerDeadOrGhost = isDead

		-- Just taken, the game has no objectives for it yet: where they lead is looked up again once it has
		local resolve = nsC.Core.resolveActiveQuestNavTarget
		nsC.Core.resolveActiveQuestNavTarget = function(id)
			local late = #(mockQuestObjectives[id] or {}) == 0
			return { mapID = 1436, nx = late and 0.1 or 0.9, ny = 0.5, label = late and "Turn-in" or "Objective" }
		end
		mockQuestObjectives[8006] = {}
		log[8006] = true
		reset()
		expect(leads("Turn-in"), "Taken, but its objectives are not there yet")
		mockQuestObjectives[8006] = { { text = "0/3 Things", finished = false, numFulfilled = 0, numRequired = 3 } }
		reset()
		expect(leads("Objective") and lit() == "8006", "The objectives came: the arrow goes to them")
		target = nsC.activeTarget
		reset()
		expect(nsC.activeTarget == target, "And stays there")
		nsC.Core.resolveActiveQuestNavTarget = function() return { mapID = 1436, nx = 0.3, ny = 0.3, label = "Next objective" } end
		mockQuestObjectives[8006] = { { text = "3/3 Things", finished = true, numFulfilled = 3, numRequired = 3 }, { text = "0/1 More", finished = false, numFulfilled = 0, numRequired = 1 } }
		local where = nsC.Core.getCurrentInstanceInfo
		nsC.Core.getCurrentInstanceInfo = function() return { name = "The Deadmines", instanceType = "party" } end
		nsC.UI.updateDungeonTracker()
		expect(nsC.activeTarget == target, "Inside a dungeon an objective done leaves the arrow alone")
		nsC.Core.getCurrentInstanceInfo = where
		reset()
		expect(leads("Next objective") and lit() == "8006", "Outside again it goes on to the next one")
		nsC.Core.resolveActiveQuestNavTarget = resolve
		mockQuestObjectives[8006], log[8006] = nil, nil
		nsC.Core.clearWaypoint(true)
		reset()

		-- Nothing before it can be taken yet: the arrow waits at the first one and goes on once Questie has it open
		for id = 8002, 8005 do done[id] = nil end
		quests[8004][8], quests[8005][8] = 25, 25
		reset()
		tclick(8001)
		expect(nsC.activeTarget ~= nil and lit() == "8001", "Every one before it is still locked: the quest itself is followed (" .. lit() .. ")")
		target = nsC.activeTarget
		reset()
		expect(nsC.activeTarget == target, "Nothing new, so the arrow is left as it is")
		quests[8004][8] = nil
		reset()
		expect(lit() == "8004" and leads("The Defias Brotherhood 1"), "The first one can be taken now: it is the one followed (" .. lit() .. ")")
		quests[8005][8] = nil
		nsC.Core.clearWaypoint(true)
		reset()

		-- One objective after the other, with the map closed
		WorldMapFrame:Hide()
		runTimers()
		mockQuestObjectives[8007] = { { text = "3/4 Miners' Union Card", finished = false, numFulfilled = 3, numRequired = 4 } }
		fire("QUEST_LOG_UPDATE")
		runTimers()
		fire("QUEST_LOG_UPDATE")
		runTimers()
		expect(has(trow(8007)._sub._text, "3/4"), "The window counts along while the map is closed (" .. tostring(trow(8007)._sub._text) .. ")")

		-- A right-click opens the quest on the map
		tclick(8011, "RightButton")
		expect(WorldMapFrame:IsShown() and m:IsShown() and m._detailHolder:IsShown() and WorldMapFrame:GetMapID() == 1436, "A right-click opens the map with the quest's details")
		WorldMapFrame:Hide()
		runTimers()
		nsC.db.openPanelWithMap = not nsC.db.openPanelWithMap
		tclick(8011, "RightButton")
		expect(WorldMapFrame:IsShown() and m:IsShown() and m._detailHolder:IsShown(), "So it does with the other setting of 'open the panel with the map'")
		nsC.db.openPanelWithMap = not nsC.db.openPanelWithMap
		m._subBars.detail._backBtn._OnClick(m._subBars.detail._backBtn)
		runTimers()
		WorldMapFrame:Hide()
		local oldCombat = InCombatLockdown
		InCombatLockdown = function() return true end
		tclick(8011, "RightButton")
		expect(not WorldMapFrame:IsShown(), "In combat the map stays closed")
		InCombatLockdown = oldCombat
		WorldMapFrame:Show()
		runTimers()
		if not m:IsShown() then nsC.UI.openMenu("quests") end

		-- Classic Era: the quest is picked in its own Quest Log, by its place there
		local openTo, showDetails, newIndex, oldIndex, pick = QuestMapFrame_OpenToQuestDetails, QuestMapFrame_ShowQuestDetails,
			C_QuestLog.GetLogIndexForQuestID, GetQuestLogIndexByID, SelectQuestLogEntry
		local picked
		QuestMapFrame_OpenToQuestDetails, QuestMapFrame_ShowQuestDetails, C_QuestLog.GetLogIndexForQuestID = nil, nil, nil
		GetQuestLogIndexByID = function(id) return id == 8007 and 3 or 0 end
		SelectQuestLogEntry = function(i) picked = i end
		tclick(8007, "RightButton")
		expect(picked == 3, "Classic Era: a right-click on a quest in the log picks it in the Quest Log")
		QuestMapFrame_OpenToQuestDetails, QuestMapFrame_ShowQuestDetails, C_QuestLog.GetLogIndexForQuestID = openTo, showDetails, newIndex
		GetQuestLogIndexByID, SelectQuestLogEntry = oldIndex, pick

		-- Small, moved, and for this character only
		f._mini._OnClick(f._mini)
		expect(f._h == 34 and f:IsShown() and not f._scroll:IsShown() and nsC.db.dungeonTrackerMinimized == true and f._mini._minimized == true, "Minimized it keeps its title row")
		f._mini._OnClick(f._mini)
		expect(f._h > 100 and f._scroll:IsShown(), "And comes back")
		f.GetRight = function() return 320 end
		f._OnDragStart(f)
		f._OnDragStop(f)
		f.GetRight = nil
		local pt = nsC.db.dungeonTrackerPoint
		expect(pt and pt[1] == "TOPRIGHT" and pt[2] == "BOTTOMLEFT" and pt[3] == 320 and pt[4] == 800, "Moved, it hangs from its top right corner, so its title row stays in place")
		local oldGuid = UnitGUID
		UnitGUID = function() return "Player-1-OTHER" end
		nsC.UI.refreshAll()
		expect(not f:IsShown(), "Another character follows no dungeon")
		UnitGUID = oldGuid
		nsC.UI.refreshAll()
		expect(f:IsShown(), "This one still does")

		-- Questie is not there yet right after the login
		local getDungeons = Z.GetDungeons
		Z.GetDungeons = function() return nil end
		nsC.Core.clearQuestCache(true)
		nsC.UI.refreshAll()
		expect(not f:IsShown(), "Without Questie's dungeons there is nothing to show")
		Z.GetDungeons = getDungeons
		nsC.Core.clearQuestCache(true)
		runTimers()
		expect(f:IsShown() and has(list(), "8011"), "The window comes as soon as Questie is there")

		-- Everything done, then closed
		for id, q in pairs(quests) do if q[3] == 1581 then done[id] = true end end
		log[8007] = nil
		reset()
		expect(list() == "" and f._empty:IsShown() and has(f._empty._text, "tamam") and f._count._text:match("^(%d+)/%1$") ~= nil, "All done: the window says so (" .. tostring(f._count._text) .. ")")
		f._close._OnClick(f._close)
		expect(not f:IsShown() and next(nsC.db.trackedDungeons) == nil, "The X closes it for good")
		for id in pairs(done) do done[id] = nil end
		log[8007] = true
		mockQuestObjectives[8004] = nil
		mockQuestObjectives[8007] = { { text = "1/4 Miners' Union Card", finished = false, numFulfilled = 1, numRequired = 4 } }
		nsC.db.dungeonTrackerPoint = nil
		WorldMapFrame:SetMapID(1436)
		reset()
	end)()

	-- The player goes on: what is done drops out, the next one can be taken
	done[8004], done[8005], done[8013] = true, true, true
	log[8007], done[8007] = nil, true
	reset()
	expect(rows() == "-The Deadmines 8006av 8011av 8009av 8010lo 8001lo 1/2:8003av 2/2:8002lo 8014lo +Molten Core",
		"Finished quests leave the list and the next pre-quest can be taken (" .. rows() .. ")")
	done[8003], done[8002], done[8001] = true, true, true
	reset()
	expect(pinIds() == "8011 8014" and pins()[2]._spot.loc.inside == true and has(tipOf(pins()[2]), "A Captive (zindan"),
		"A giver inside the dungeon is marked at its entrance (" .. pinIds() .. ")")

	-- The other filters and the closed map
	sub._fltAll._OnClick(sub._fltAll)
	runTimers()
	expect(#pins() == 0 and not has(rows(), "+Molten Core"), "Another filter takes the marks and the dungeons away")
	sub._fltDungeons._OnClick(sub._fltDungeons)
	runTimers()
	expect(has(rows(), "-The Deadmines 8006av") and #pins() == 2, "Back in Dungeons the picked one is still open")
	WorldMapFrame:Hide()
	WorldMapFrame:Show()
	runTimers()
	if not m:IsShown() then nsC.UI.openMenu("quests") end
	runTimers()
	expect(has(rows(), "-The Deadmines 8006av") and #pins() == 2, "So it is when the map is opened again")
	click("The Deadmines")
	expect(rows() == "+The Deadmines +Molten Core" and #pins() == 0, "A click on the open dungeon closes it, and its marks go")
	WorldMapFrame:Hide()
	WorldMapFrame:Show()
	runTimers()
	if not m:IsShown() then nsC.UI.openMenu("quests") end
	runTimers()
	expect(sub._fltDungeons._active == false, "With no dungeon open, the map opens on the zone's own quests again")

	-- Everything done, and quests too low for the player
	sub._fltDungeons._OnClick(sub._fltDungeons)
	for id, q in pairs(quests) do if q[3] == 1581 then done[id] = true end end
	reset()
	expect(row("The Deadmines")._item.allDone == true and row("The Deadmines")._catTick:IsShown() and not row("The Deadmines")._catToggle:IsShown()
		and not row("Molten Core")._catTick, "A dungeon with nothing left has a tick and nothing to open")
	done, log = {}, {}
	level = 60
	nsC.db.hideLowLevelQuests = true
	reset()
	expect(rows() == "+Molten Core" and has(sub._lowCountText:GetText(), "7 gizli"), "Hide low-level quests counts here too (" .. rows() .. ", " .. tostring(sub._lowCountText:GetText()) .. ")")
	nsC.db.hideLowLevelQuests = false
	reset()

	-- The Horde's side of the same data, with a long row of pre-quests
	side = "Horde"
	local byMap = {}
	for _, id in ipairs({ 1415, 1414, 1454, 947 }) do
		WorldMapFrame:SetMapID(id)
		reset()
		byMap[id] = rows()
	end
	expect(byMap[1415] == "+The Deadmines +Molten Core" and byMap[1414] == "+Ragefire Chasm" and byMap[1454] == "+Ragefire Chasm",
		"A continent and its zones list the dungeons of that continent (" .. byMap[1415] .. " | " .. byMap[1414] .. " | " .. byMap[1454] .. ")")
	expect(byMap[947] == "+Ragefire Chasm +The Deadmines +Molten Core", "The world map lists all of them together, by level (" .. byMap[947] .. ")")
	click("Ragefire Chasm")
	expect(#pins() == 1 and WorldMapFrame:GetMapID() == 947, "The givers are marked on the world map too")
	expect(has(rows(), "-Ragefire Chasm 8021av 8049lo 1/8:8041av 2/8:8042lo 3/8:8043lo 4/8:8044lo 5/8:8045lo moreSteps"),
		"Horde: its own dungeon, a long row of pre-quests cut after five (" .. rows() .. ")")
	click("moreSteps")
	expect(has(rows(), "8/8:8048lo moreSteps") , "The rest is shown on a click (" .. rows() .. ")")
	click("moreSteps")
	expect(not has(rows(), "8048"), "And put away by another")
	local theirs = {}
	for _, d in ipairs(nsC.Core.getDungeonList()) do
		local sum = nsC.Core.getDungeonQuests(d)
		for _, q in ipairs(sum and sum.quests or {}) do
			theirs[#theirs + 1] = q.id
			for _, st in ipairs(q.steps) do theirs[#theirs + 1] = st.id end
		end
	end
	local mixed = 0
	for _, id in ipairs(theirs) do
		local giver = quests[id][4]
		if quests[id][7] == "Alliance" or (giver and npcs[giver][2] == "A") then mixed = mixed + 1 end
	end
	expect(#theirs > 5 and mixed == 0, "No quest of the Alliance's, and none whose giver is the Alliance's, is listed for the Horde (" .. mixed .. " of " .. #theirs .. ")")
	click("The Deadmines")
	expect(has(rows(), "8008av") and has(rows(), "1/1:8012av") and not has(rows(), "8013") and not has(rows(), "8006"),
		"The Deadmines as the Horde has it, with its own version of a pre-quest (" .. rows() .. ")")

	-- A quest that leads to the other continent: its dungeon stays in the list among the ones of that continent
	WorldMapFrame:SetMapID(1415)
	reset()
	click(8008)
	expect(WorldMapFrame:GetMapID() == 1454 and pickedPin() ~= nil and pickedPin()._spot.picked.id == 8008, "The giver on the other continent is shown there")
	back()
	expect(has(rows(), "-The Deadmines 8008av") and has(rows(), "+Ragefire Chasm") and not has(rows(), "Molten Core"),
		"The open dungeon stays in the list of the other continent (" .. rows() .. ")")
	WorldMapFrame:SetMapID(1415)
	reset()

	-- The filters share the row by what they say; a point smaller when it gets tight
	local tabs = { sub._fltAll, sub._fltAvail, sub._fltActive, sub._fltLocked, sub._fltDungeons }
	local function fit(words)
		for i, b in ipairs(tabs) do
			b._label.GetUnboundedStringWidth = function(self) return words[i] * (self._size or 10) / 10 end
		end
		nsC.UI.refreshMenu()
		local sum, tight = 2 * (#tabs - 1), false
		for i, b in ipairs(tabs) do
			sum = sum + b._w
			if b._w < words[i] * b._label._size / 10 + 5 then tight = true end
		end
		return math.abs(sum - 301) < 0.01 and not tight, tabs[1]._label._size
	end
	local okA, sizeA = fit({ 14, 58, 57, 61, 51 })  -- All, Avail (201), Active (14), Chain (238), Dungeons
	local okB, sizeB = fit({ 24, 88, 62, 62, 45 })
	expect(okA and sizeA == 10 and okB and sizeB == 9, "Each filter has the room its text needs, all five fill the row")
	for _, b in ipairs(tabs) do b._label.GetUnboundedStringWidth = nil end

	-- Searching, and a quest picked in Questie's tracker
	m._searchBox:SetText("link 3")
	nsC.UI.refreshMenu()
	local searchBox = m._searchBox
	if searchBox._OnTextChanged then searchBox._OnTextChanged(searchBox, true) end
	runTimers()
	expect(has(rows(), "-Ragefire Chasm 8049lo") and not has(rows(), "Molten Core") and not has(rows(), "8021"), "A search finds a pre-quest under its dungeon (" .. rows() .. ")")
	searchBox:SetText("")
	if searchBox._OnTextChanged then searchBox._OnTextChanged(searchBox, true) end
	runTimers()
	nsC.UI.onQuestSelectedFromTracker(8048)
	runTimers()
	expect(has(rows(), "-Ragefire Chasm") and has(rows(), "8/8:8048lo"), "A quest of a dungeon picked in the tracker opens its dungeon, the whole row with it")
	nsC.UI.onQuestSelectedFromTracker(1003)
	runTimers()
	expect(sub._fltDungeons._active == false and sub._fltActive._active == true, "A quest no dungeon has leaves the Dungeons list")

	Q.IsDoableVerbose, Q.QueryQuestSingle, Q.QueryNPCSingle, Q.QueryItemSingle, Q.QuestPointers = old.doable, old.query, old.npc, old.item, old.ptr
	J.zoneMap, Z.GetUiMapIdByAreaId, mockQuestieDungeons, C_QuestLog.IsOnQuest = old.zoneMap, old.byArea, old.dungeons, old.onQuest
	UnitFactionGroup, UnitLevel, C_Map.GetMapInfo = old.faction, old.level, old.info
	C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D = old.toWorld, old.fromWorld, old.vector
	DS.LEVEL_TOO_LOW, DS.MISSING_REPUTATION, mockQuestObjectives[8007] = nil, nil, nil
	nsC.Core.clearWaypoint()
	WorldMapFrame:SetMapID(2548)
	sub._fltActive._OnClick(sub._fltActive)
	reset()
	NavigatorForeverMenuFrame = m -- opening the map had the earlier sessions build their panels under this name too
	clock = clock + 5
end)()
local openRow = findQuestRow(1102)
expect(openRow ~= nil and openRow._item.right == "Aktif" and openRow._item.complete == false, "An unfinished active quest still says Aktif")

-- A timed quest's tag is its countdown, which runs while the panel is open, and its tooltip says how long is left
;(function()
	mockQuestTimers = { { questID = 1102, questTimer = 2070 } }
	nsC.UI.refreshMenu()
	local timedRow = findQuestRow(1102)
	local timedColor = timedRow and timedRow._right._textColor
	expect(timedRow ~= nil and timedRow._item.right == "Kalan Süre: 34:30" and timedRow._item.timerQid == 1102
		and timedColor ~= nil and timedColor[3] > 0.9 and timedColor[1] < 0.6,
		"A timed quest shows its time left, Kalan Süre: 34:30, in light blue instead of Aktif")
	local timedTip = {}
	GameTooltip.AddLine = function(_, line) timedTip[#timedTip + 1] = tostring(line) end
	timedRow._OnEnter(timedRow)
	GameTooltip.AddLine = nil
	local timedTipLine = false
	for _, line in ipairs(timedTip) do if line:find("34 dk 30 sn", 1, true) then timedTipLine = true end end
	expect(timedTipLine, "The timed quest's tooltip says how long is left: 34 dk 30 sn")
	mockQuestTimers[1].questTimer = 3725
	NavigatorForeverMenuFrame._OnUpdate(NavigatorForeverMenuFrame, 0.6)
	expect(timedRow._right._text == "Kalan Süre: 1:02:05", "The countdown runs while the panel is open and shows hours past an hour")
	;(function()
		timedRow._right.GetUnboundedStringWidth = function() return 95 end
		NavigatorForeverMenuFrame._OnUpdate(NavigatorForeverMenuFrame, 0.6)
		local wide = timedRow._right._w
		timedRow._right.GetUnboundedStringWidth = function() return 30 end
		NavigatorForeverMenuFrame._OnUpdate(NavigatorForeverMenuFrame, 0.6)
		local narrow = timedRow._right._w
		timedRow._right.GetUnboundedStringWidth = nil
		expect(wide == 102 and narrow == 72,
			"The countdown tag widens to fit Kalan Süre on one line, and a short tag keeps the usual 72 px")
	end)()
	mockReadyTurnIn[1102] = true
	nsC.UI.refreshMenu()
	timedRow = findQuestRow(1102)
	expect(timedRow._right._text == "Kalan Süre: 1:02:05" and timedRow._right._textColor[2] > 0.9 and timedRow._right._textColor[1] < 0.5,
		"A complete timed quest keeps its countdown, in green")
	mockQuestTimers[1].questTimer = 42
	NavigatorForeverMenuFrame._OnUpdate(NavigatorForeverMenuFrame, 0.6)
	expect(timedRow._right._text == "Kalan Süre: 0:42" and timedRow._right._textColor[1] == 1 and timedRow._right._textColor[2] < 0.5,
		"The countdown turns red in its last minute")
	-- On screen, with the map closed too: a window with the quest's name over a bar that empties as time runs out
	local onScreen = NavigatorForeverQuestTimers
	mockTimeAllowed[1102] = 3600
	nsC.UI.refreshAll()
	local tr = onScreen and onScreen._rows and onScreen._rows[1]
	expect(onScreen ~= nil and onScreen:IsShown() and tr ~= nil and tr._name._text == "Key Ingredients" and tr._time._text == "Kalan Süre: 0:42",
		"A running quest timer is shown on screen: Key Ingredients over a bar saying Kalan Süre: 0:42")
	expect(onScreen._borderFrame ~= nil and onScreen._borderFrame:GetFrameLevel() - onScreen:GetFrameLevel() <= 4
		and onScreen._mini:GetFrameLevel() - onScreen:GetFrameLevel() <= 4,
		"The timer window keeps its border and button within a few frame levels, so a menu opened over it covers it whole")
	expect(onScreen:GetFrameStrata() == "LOW", "The timer window sits in the minimap's own layer, so what opens from the minimap draws over it")
	expect(tr._art == true and tr._fill == "low",
		"On Forever the timer bar is drawn in the game's own timer-bar art, with an interrupted cast's red fill in its last minute")
	local fill, barTex
	tr._sb.SetValue = function(_, v) fill = v end
	tr._sb.SetStatusBarTexture = function(_, t) barTex = t end
	mockQuestTimers[1].questTimer = 1800
	onScreen._OnUpdate(onScreen, 0.6)
	expect(tr._time._text == "Kalan Süre: 30:00" and fill ~= nil and math.abs(fill - 0.5) < 0.001,
		"The on-screen timer counts down and its bar is half empty at half the time allowed")
	expect(barTex == "ui-castingbar-filling-channel", "A complete quest's timer bar gets a channel's green fill")
	tr._sb.SetValue = nil
	tr._sb.SetStatusBarTexture = nil
	onScreen._OnDragStart(onScreen)
	onScreen._OnDragStop(onScreen)
	expect(type(nsC.db.questTimerPoint) == "table" and nsC.db.questTimerPoint[1] ~= nil, "Dragging the timer window keeps its new place")
	expect(onScreen._close == nil and onScreen._mini ~= nil,
		"The timer window has no X that hides it until a reload: its one button minimizes it")
	mockQuestTimers[2] = { questID = 1003, questTimer = 300 }
	nsC.UI.refreshAll()
	expect(onScreen:IsShown() and onScreen._rows[2] ~= nil and onScreen._rows[2]:IsShown() and onScreen._rows[2]._name._text == "Gold Dust Exchange",
		"A timed quest that starts later gets a row of its own")
	expect(onScreen._rows[2]._fill == "normal", "A quest not yet complete has the breath bar's fill")
	-- The button at the top right, where an X would be, shrinks the window to its title row with the time left of the
	-- timer that runs out first; a second click brings the rows back. Kept in SavedVariables.
	;(function()
		local mini = onScreen._mini
		expect(mini._atlas == true and mini._minimized == false and not onScreen._left:IsShown(),
			"The timer window's button is the world map's own red minimize button")
		local art
		mini._normal.SetAtlas = function(_, a) art = a end
		onScreen._title.GetStringWidth = function() return 80 end
		onScreen._left.GetStringWidth = function() return 40 end
		mini._OnClick(mini)
		expect(nsC.db.questTimersMinimized == true and onScreen:IsShown()
			and not onScreen._rows[1]:IsShown() and not onScreen._rows[2]:IsShown() and onScreen._h == 34,
			"Minimized, the timer window keeps only its title row and the setting is saved")
		expect(onScreen._w == 12 + 18 + 6 + 80 + 10 + 42 + 4 + 22 + 5,
			"The minimized window is just as wide as its title row needs: no empty room between the title and the time")
		expect(onScreen._left:IsShown() and onScreen._left._text == "5:00" and art == "RedButton-Expand" and mini._minimized == true,
			"The title row shows the time left of the timer that runs out first, 5:00, and the button turns to restore")
		expect(onScreen._rivets ~= nil and #onScreen._rivets > 0 and not onScreen._rivets[1]:IsShown(),
			"The corner rivets are left out on the minimized title row")
		mockQuestTimers[2].questTimer = 42
		onScreen._OnUpdate(onScreen, 0.6)
		nsC.UI.refreshAll()
		expect(onScreen:IsShown() and onScreen._left._text == "0:42" and onScreen._left._textColor[1] == 1
			and not onScreen._rows[2]:IsShown(),
			"Minimized, the window stays on screen, the time left counts down and turns red in its last minute")
		nsC.db.questTimerPoint = nil
		onScreen._OnDragStart(onScreen)
		onScreen._OnDragStop(onScreen)
		expect(type(nsC.db.questTimerPoint) == "table" and nsC.db.questTimerPoint[1] ~= nil and nsC.db.questTimersMinimized == true,
			"The minimized window still moves by dragging and keeps its new place")
		-- The window grows back around its button: pinned by its top right corner, the button stays under the mouse
		onScreen.GetPoint = function() return "CENTER", UIParent, "CENTER", 0, 0 end
		onScreen.GetRight = function() return 340 end
		mini._OnClick(mini)
		onScreen.GetPoint, onScreen.GetRight = nil, nil
		local pt = nsC.db.questTimerPoint
		expect(pt[1] == "TOPRIGHT" and pt[2] == "BOTTOMLEFT" and pt[3] == 340 and pt[4] == 800,
			"Restoring pins the window by its top right corner, so its button and title row stay put")
		expect(nsC.db.questTimersMinimized == false and onScreen._rows[1]:IsShown() and onScreen._rows[2]:IsShown()
			and onScreen._h == 32 + 2 * 46 + 6 and onScreen._w == 240 and not onScreen._left:IsShown()
			and art == "RedButton-Condense" and onScreen._rivets[1]:IsShown(),
			"A second click brings back the full width, a row per timer, the rivets and the minimize art")
		mini._normal.SetAtlas = nil
		onScreen._title.GetStringWidth, onScreen._left.GetStringWidth = nil, nil
		mockQuestTimers[2].questTimer = 300
	end)()
	mockQuestTimers[2] = nil
	nsC.db.showQuestTimers = false
	nsC.UI.refreshAll()
	expect(not onScreen:IsShown(), "Turning the setting off hides the on-screen timers")
	nsC.db.showQuestTimers = true
	nsC.UI.refreshAll()
	expect(onScreen:IsShown() and not onScreen._rows[2]:IsShown(), "Turning it back on shows them again, one row per running timer")
	mockReadyTurnIn[1102] = nil
	mockQuestTimers = {}
	onScreen._OnUpdate(onScreen, 0.6)
	expect(not onScreen:IsShown(), "The on-screen timers hide when no quest timer runs")
	NavigatorForeverMenuFrame._OnUpdate(NavigatorForeverMenuFrame, 0.6)
	runTimers()
	timedRow = findQuestRow(1102)
	expect(timedRow ~= nil and timedRow._item.right == "Aktif" and timedRow._item.timerQid == nil,
		"When the timer is gone the list refreshes and the quest says Aktif again")

	-- Timer test (/nf sure): made-up timers on the first two quests of the Quest Log, without a timed quest
	;(function()
		local onScreen = NavigatorForeverQuestTimers
		C_QuestLog.GetInfo = function(i)
			if i == 1 then return { isHeader = true, questID = 0, title = "Elwynn Forest" } end
			if i == 2 then return { questID = 1003, title = "Gold Dust Exchange" } end
			if i == 3 then return { questID = 1102, title = "Key Ingredients" } end
			return nil
		end
		SlashCmdList["NAVIGATORFOREVER"]("sure")
		local r1, r2 = onScreen._rows[1], onScreen._rows[2]
		expect(onScreen:IsShown() and r1._name._text == "Gold Dust Exchange" and r1._time._text == "Kalan Süre: 1:30"
			and r2:IsShown() and r2._name._text == "Key Ingredients" and r2._time._text == "Kalan Süre: 45:00",
			"/nf sure shows made-up timers on the first two quests of the Quest Log, 1:30 and 45:00")
		expect(nsC.Core.getQuestTimeLeft(1003) == 90 and nsC.Core.getQuestTimeAllowed(1003) == 90,
			"The test timers read like real ones, with their whole time as the bar's length")
		clock = clock + 40
		onScreen._OnUpdate(onScreen, 0.6)
		expect(r1._time._text == "Kalan Süre: 0:50" and r1._fill == "low", "The short test timer counts down and turns red in its last minute")
		local before = #chatLog
		clock = clock + 3000
		onScreen._OnUpdate(onScreen, 0.6)
		local ended = false
		for i = before + 1, #chatLog do if tostring(chatLog[i]):find("testi bitti", 1, true) then ended = true end end
		expect(not onScreen:IsShown() and nsC.Core.timerTest == nil and ended, "The test ends by itself when its timers run out")
		SlashCmdList["NAVIGATORFOREVER"]("timer")
		expect(onScreen:IsShown(), "/nf timer starts the test again")
		SlashCmdList["NAVIGATORFOREVER"]("timer")
		expect(not onScreen:IsShown() and nsC.Core.timerTest == nil, "Running the command again stops the test")
		C_QuestLog.GetInfo = nil
		C_QuestLog.GetNumQuestLogEntries = function() return 0, 0 end
		SlashCmdList["NAVIGATORFOREVER"]("sure")
		expect(onScreen:IsShown() and onScreen._rows[1]._name._text == "Test Görevi 1", "With an empty Quest Log the test uses two test quests")
		SlashCmdList["NAVIGATORFOREVER"]("sure")
		C_QuestLog.GetNumQuestLogEntries = function() return 45, 40 end
	end)()
end)()
WorldMapFrame:SetMapID(1429)
runTimers();

-- Scenario 16: Collapsible Crafting / Profession / Class quest categories on every map
(function()
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origIsDoable = mockQuestieMods.QuestieDB.IsDoableVerbose
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origQueryNPC = mockQuestieMods.QuestieDB.QueryNPCSingle
	local origQueryObj = mockQuestieMods.QuestieDB.QueryObjectSingle
	local origQueryItem = mockQuestieMods.QuestieDB.QueryItemSingle
	local origUiByArea = mockQuestieMods.ZoneDB.GetUiMapIdByAreaId

	-- Add Crafting (16941), Fishing (-101), Leatherworking (-182), Mage (-161) test quests
	mockQuestieMods.QuestieJourney.zoneMap[16941] = { [94004] = true, [94005] = true }
	mockQuestieMods.QuestieJourney.zoneMap[-101] = { [6607] = true }
	mockQuestieMods.QuestieJourney.zoneMap[-182] = { [2847] = true }
	mockQuestieMods.QuestieJourney.zoneMap[-161] = { [1951] = true }
	mockQuestieMods.QuestieDB.QuestPointers[94004] = 1
	mockQuestieMods.QuestieDB.QuestPointers[94005] = 1
	mockQuestieMods.QuestieDB.QuestPointers[6607] = 1
	mockQuestieMods.QuestieDB.QuestPointers[2847] = 1
	mockQuestieMods.QuestieDB.QuestPointers[1951] = 1
	mockQuestTitles[94004] = "Craftsman's Writ: Elixir of Ogre's Strength"
	mockQuestTitles[6607] = "Nat Pagle, Angler Extreme"
	mockQuestTitles[1951] = "Rituals of Power"
	C_Map.GetMapInfo = (function(orig)
		return function(id)
			if id == 2548 then return { name = "Riverglades" } end
			return orig(id)
		end
	end)(C_Map.GetMapInfo)

	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = function(self, aid)
		if aid == 16700 then return 2548 end
		return origUiByArea(self, aid)
	end
	C_QuestLog.IsOnQuest = function(id)
		if id == 94004 or id == 6607 or id == 1951 then return true end
		return origIsOnQuest(id)
	end
	mockQuestieMods.QuestieDB.IsDoableVerbose = function(id, ...)
		if id == 94004 or id == 6607 or id == 1951 then return false, nil, 2 end -- active
		if id == 94005 or id == 2847 then return true, nil, 0 end -- available
		return origIsDoable(id, ...)
	end
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(id, field)
		local names = {
			[94004] = "Craftsman's Writ: Elixir of Ogre's Strength",
			[94005] = "Craftsman's Writ: Unowned",
			[6607]  = "Nat Pagle, Angler Extreme",
			[2847]  = "Wild Leather Armor",
			[1951]  = "Rituals of Power",
		}
		local lvls = { [94004] = 60, [94005] = 60, [6607] = 45, [2847] = 45, [1951] = 40 }
		if names[id] then
			if field == "name" then return names[id] end
			if field == "questLevel" then return lvls[id] end
			if field == "zoneOrSort" then
				if id == 94004 or id == 94005 then return 16941 end
				if id == 6607 then return -101 end
				if id == 2847 then return -182 end
				if id == 1951 then return -161 end
			end
			if field == "startedBy" then
				if id == 94004 then return { nil, nil, { 264011 } } end -- item-started writ
				if id == 94005 then return { nil, nil, { 264012 } } end -- unowned item-started writ
				if id == 2847 then return { { 7852 }, nil, nil } end    -- NPC starter in Elwynn
				if id == 6607 then return { { 12919 }, nil, nil } end
				if id == 1951 then return { { 6548 }, nil, nil } end
			end
			if field == "finishedBy" then
				if id == 94004 or id == 94005 then return { { 257281 }, nil } end -- Riverglades customer
				if id == 1951 then return { { 6546 }, nil } end                    -- Riverglades Mage NPC
				if id == 2847 then return { { 7852 }, nil } end
			end
			if field == "objectives" then
				-- 94004 needs generic trade reagent 3391 (drops across 6 zones, class ~= 12 -> must NOT leak onto Elwynn!)
				if id == 94004 then return { nil, nil, { { 3391 } } } end
				-- 6607 needs Quest item 16968 (class == 12, fishing object in Elwynn)
				if id == 6607 then return { nil, nil, { { 16968 } } } end
			end
			return nil
		end
		return origQueryQ(id, field)
	end
	mockQuestieMods.QuestieDB.QueryNPCSingle = function(id, field)
		if id == 257281 then
			if field == "name" then return "Riverglades Customer" end
			if field == "spawns" then return { [16700] = { { 51.2, 28.4 } } } end
		elseif id == 7852 then
			if field == "name" then return "Pratt McGrubben" end
			if field == "spawns" then return { [12] = { { 30.6, 42.8 } } } end
		elseif id == 6546 then
			if field == "name" then return "Tabetha" end
			if field == "spawns" then return { [16700] = { { 46.0, 57.0 } } } end
		elseif id == 99001 then
			-- Generic mob spawning across 6 distinct areas (including Elwynn 12)
			if field == "spawns" then
				return { [12] = { { 50, 50 } }, [14] = { { 50, 50 } }, [15] = { { 50, 50 } }, [16] = { { 50, 50 } }, [17] = { { 50, 50 } }, [18] = { { 50, 50 } } }
			end
		end
		return origQueryNPC(id, field)
	end
	mockQuestieMods.QuestieDB.QueryObjectSingle = function(id, field)
		if id == 400008 then
			if field == "name" then return "Elwynn Fishing Pool" end
			if field == "spawns" then return { [12] = { { 62.5, 49.0 } } } end
		end
		return origQueryObj(id, field)
	end
	mockQuestieMods.QuestieDB.QueryItemSingle = function(id, field)
		if id == 16968 then
			if field == "class" then return 12 end -- Quest item
			if field == "objectDrops" then return { 400008 } end
		elseif id == 3391 then
			if field == "class" then return 0 end -- Generic consumable/trade good
			if field == "npcDrops" then return { 99001 } end
		end
		return origQueryItem and origQueryItem(id, field) or nil
	end

	nsC.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429) -- Elwynn Forest
	runTimers()
	if not NavigatorForeverMenuFrame:IsShown() then nsC.UI.openMenu("quests") end
	subQ._fltAll._OnClick(subQ._fltAll)
	runTimers()

	local function findCatHeader(catKey)
		for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
			if ch:IsShown() and ch._item and ch._item.kind == "categoryHeader" and ch._item.catKey == catKey then return ch end
		end
	end
	local function findRowByQuestId(qid)
		for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
			if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest.id == qid then return ch end
		end
	end

	-- Elwynn Forest (1429): Fishing (6607) & Leatherworking (2847) are HERE -> expanded (-);
	-- Crafting (94004, Riverglades) & Mage (1951, Riverglades) are in OTHER zone -> collapsed (+) by default!
	local fishHdr = findCatHeader("fishing")
	local lwHdr = findCatHeader("leatherworking")
	local craftHdr = findCatHeader("crafting")
	local mageHdr = findCatHeader("mage")
	expect(fishHdr ~= nil and fishHdr._item.hasHere == true and fishHdr._item.expanded == true and fishHdr._catToggle:GetText() == "-",
		"Fishing category with quest objective in Elwynn Forest defaults to expanded (-) with bright header")
	expect(findRowByQuestId(6607) ~= nil and findRowByQuestId(6607)._item.sub:find("Bu b", 1, true) ~= nil,
		"Nat Pagle quest appears under Fishing on Elwynn Forest labeled 'Bu bolgede' (Here)")
	expect(lwHdr ~= nil and lwHdr._item.hasHere == true and findRowByQuestId(2847) ~= nil,
		"NPC-started Leatherworking quest appears under Leatherworking header on its starter zone")
	expect(craftHdr ~= nil and craftHdr._item.hasHere == false and craftHdr._item.expanded == false and craftHdr._catToggle:GetText() == "+",
		"Crafting category with quest in another zone (Riverglades) appears collapsed (+) on Elwynn Forest (generic trade good 3391 did not leak)")
	expect(findRowByQuestId(94004) == nil, "Collapsed Crafting header hides its child quest rows until expanded")
	expect(findRowByQuestId(94005) == nil, "Unowned item-started Craftsman's Writ is never falsely shown as Available")
	expect(mageHdr ~= nil and mageHdr._item.hasHere == false and mageHdr._item.expanded == false and mageHdr._catToggle:GetText() == "+",
		"Mage class category in another zone appears collapsed (+) on Elwynn Forest just like Blizzard Quest Log")

	-- Click Crafting (+) header to expand it and verify Riverglades target zone badge + 1-click navigation jump
	craftHdr._OnClick(craftHdr, "LeftButton")
	runTimers()
	local craftHdrOpen = findCatHeader("crafting")
	local writRow = findRowByQuestId(94004)
	expect(craftHdrOpen ~= nil and craftHdrOpen._item.expanded == true and craftHdrOpen._catToggle:GetText() == "-",
		"Clicking collapsed Crafting (+) header expands it to (-)")
	expect(writRow ~= nil and writRow._item.sub ~= nil and writRow._item.sub:find("Riverglades", 1, true) ~= nil,
		"Expanded Crafting quest clearly shows its target zone (Riverglades) in the subtitle")

	-- Tooltip on other-zone active Crafting quest names category, Riverglades coordinates, and Go-to-map right-click hint
	local writTip = {}
	GameTooltip.AddLine = function(_, line) writTip[#writTip + 1] = tostring(line) end
	writRow._OnEnter(writRow)
	GameTooltip.AddLine = nil
	expect(tipHasLine(writTip, "Kategori: Zanaat") ~= nil
		and tipHasLine(writTip, "Riverglades (51.2, 28.4)") ~= nil
		and tipHasLine(writTip, "Haritaya git ve 3D ok") ~= nil,
		"Active Crafting quest tooltip shows category, customer NPC coordinates in Riverglades, and Go-to-map 3D arrow hint")

	-- Right-clicking the other-zone Crafting quest switches WorldMapFrame to Riverglades (2548) and sets 3D arrow!
	writRow._OnClick(writRow, "RightButton")
	runTimers()
	expect(WorldMapFrame:GetMapID() == 2548 and nsC.activeTarget ~= nil and nsC.activeTarget.mapID == 2548,
		"Right-clicking other-zone Crafting quest jumps World Map to Riverglades and activates 3D arrow to customer NPC")

	-- On Riverglades (2548): Crafting (94004) & Mage (1951) are HERE; unowned 94005 & Elwynn LW 2847 are absent
	local rivCraftHdr = findCatHeader("crafting")
	expect(rivCraftHdr ~= nil and rivCraftHdr._item.hasHere == true and findRowByQuestId(94004) ~= nil
		and findRowByQuestId(94004)._item.sub:find("Bu b", 1, true) ~= nil,
		"On Riverglades, Crafting quest is marked 'Bu bolgede' (Here)")
	expect(findRowByQuestId(94005) == nil and findRowByQuestId(2847) == nil,
		"On Riverglades, unowned writ 94005 and Elwynn-only Leatherworking starter 2847 are not shown")

	-- Collapse Crafting again, switch to Eastern Kingdoms continent map (1415): collapsible categories sit at top!
	rivCraftHdr._OnClick(rivCraftHdr, "LeftButton")
	runTimers()
	WorldMapFrame:SetMapID(1415) -- Eastern Kingdoms
	runTimers()
	local contFirst = nil
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then contFirst = ch._item; break end
	end
	expect(contFirst ~= nil and contFirst.kind == "categoryHeader",
		"Continent map (Eastern Kingdoms) displays collapsible Crafting/Profession/Class category headers right at the top")

	-- Searching 'craft' auto-expands collapsed Crafting header even when user collapsed it
	NavigatorForeverMenuFrame._searchBox:SetText("craft")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	runTimers()
	expect(findRowByQuestId(94004) ~= nil, "Searching 'craft' auto-expands collapsed Crafting header to reveal matching quests")
	NavigatorForeverMenuFrame._searchBox:SetText("")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	runTimers()

	-- Restore mocks cleanly
	C_QuestLog.IsOnQuest = origIsOnQuest
	mockQuestieMods.QuestieDB.IsDoableVerbose = origIsDoable
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.QuestieDB.QueryNPCSingle = origQueryNPC
	mockQuestieMods.QuestieDB.QueryObjectSingle = origQueryObj
	mockQuestieMods.QuestieDB.QueryItemSingle = origQueryItem
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = origUiByArea
	mockQuestieMods.QuestieJourney.zoneMap[16941] = nil
	mockQuestieMods.QuestieJourney.zoneMap[-101] = nil
	mockQuestieMods.QuestieJourney.zoneMap[-182] = nil
	mockQuestieMods.QuestieJourney.zoneMap[-161] = nil
	nsC.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)();

-- Scenario 17: Minimap button rides on the outer rim of WoW Forever's larger round minimap (198x198) and square minimaps
(function()
	local origW, origH = Minimap:GetWidth(), Minimap:GetHeight()
	local origShape = _G.GetMinimapShape
	local origAng = nsC.db.minimapAngle
	local lastPt = nil
	NavigatorForeverMinimapButton.SetPoint = function(_, pt, rel, relPt, x, y) lastPt = { pt, rel, relPt, x, y } end

	Minimap:SetSize(198, 198)
	_G.GetMinimapShape = function() return "ROUND" end
	nsC.db.minimapAngle = 0 -- straight right (3 o'clock)
	nsC.UI.refreshAll()
	expect(lastPt ~= nil and math.abs((lastPt[4] or 0) - 105) < 0.5 and math.abs(lastPt[5] or 0) < 0.5,
		"On Forever's 198x198 round Minimap, button sits on outer rim at radius 105 (not inside at 80)")

	-- Square minimap corner clamp (45 degrees -> sits on corner edge (105, 105), not inside!)
	_G.GetMinimapShape = function() return "SQUARE" end
	nsC.db.minimapAngle = 45
	nsC.UI.refreshAll()
	expect(lastPt ~= nil and math.abs((lastPt[4] or 0) - 105) < 0.5 and math.abs((lastPt[5] or 0) - 105) < 0.5,
		"On a SQUARE minimap, button clamps cleanly along the outer square border")

	NavigatorForeverMinimapButton.SetPoint = nil
	Minimap:SetSize(origW, origH)
	_G.GetMinimapShape = origShape
	nsC.db.minimapAngle = origAng
	nsC.UI.refreshAll()
end)();

-- Scenario 18: Two-way Quest Focus & Questie Tracker Sync (panel <-> Questie Tracker <-> Blizzard SuperTrack)
(function()
	local origSuperTrack = _G.C_SuperTrack
	local origQuestie = _G.Questie
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origIsDoable = mockQuestieMods.QuestieDB.IsDoableVerbose
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origQueryNPC = mockQuestieMods.QuestieDB.QueryNPCSingle
	local origGetTitle = C_QuestLog.GetTitleForQuestID
	local origLogInfo = C_QuestLog.GetInfo
	local origLogIdx = C_QuestLog.GetLogIndexForQuestID
	local origScrollGetH = NavigatorForeverMenuFrame._scroll.GetHeight
	local origMapZone = mockQuestieMods.QuestieJourney.zoneMap[12]

	-- Mock Blizzard C_SuperTrack (WoW Forever) + Questie TrackerUtils / MapIconVisibility / QuestieTracker
	local mockSuperQ = 0
	local toggleNotesLog = {}
	local trackerUpdateCount = 0
	_G.C_SuperTrack = {
		GetSuperTrackedQuestID = function() return mockSuperQ end,
		SetSuperTrackedQuestID = function(qid) mockSuperQ = qid or 0 end,
		SetSuperTrackedUserWaypoint = function() end,
	}
	_G.Questie = { db = { char = {} } }
	local mockTU = {
		FocusQuest = function(_, qid)
			_G.Questie.db.char.TrackerFocus = qid
			mockSuperQ = qid
			return true
		end,
		UnFocus = function()
			_G.Questie.db.char.TrackerFocus = nil
			mockSuperQ = 0
		end,
		ShowQuestLog = function() end,
		ShowQuestOnMap = function() return true end,
		ShowFinisherOnMap = function() end,
		ShowObjectiveOnMap = function() end,
	}
	mockQuestieMods.TrackerUtils = mockTU
	mockQuestieMods.MapIconVisibility = {
		ToggleQuestNotes = function(show) toggleNotesLog[#toggleNotesLog + 1] = show end,
	}
	mockQuestieMods.QuestieTracker = {
		Update = function() trackerUpdateCount = trackerUpdateCount + 1 end,
	}
	mockQuestieMods.QuestieCombatQueue = {
		Queue = function(_, fn) if type(fn) == "function" then fn() end end,
	}

	-- Add 12 active quests in Elwynn Forest (zone 12 / map 1429) so the bottom quest requires vertical scrolling!
	local extraActive = {}
	local extraIds = {}
	for k = 1, 12 do
		local qid = 95000 + k
		extraActive[qid] = { name = string.format("Focus Target %02d", k), level = 10 + k }
		extraIds[#extraIds + 1] = qid
	end
	local mergedZone12 = {}
	for qid, v in pairs(origMapZone or {}) do mergedZone12[qid] = v end
	for _, qid in ipairs(extraIds) do
		mergedZone12[qid] = true
		mockQuestieMods.QuestieDB.QuestPointers[qid] = 1
	end
	mockQuestieMods.QuestieJourney.zoneMap[12] = mergedZone12

	C_QuestLog.IsOnQuest = function(qid)
		if extraActive[qid] then return true end
		return origIsOnQuest(qid)
	end
	C_QuestLog.GetTitleForQuestID = function(qid)
		if extraActive[qid] then return extraActive[qid].name end
		return origGetTitle and origGetTitle(qid) or nil
	end
	C_QuestLog.GetLogIndexForQuestID = function(qid)
		if extraActive[qid] then return qid - 95000 end
		return origLogIdx and origLogIdx(qid) or nil
	end
	C_QuestLog.GetInfo = function(idx)
		local qid = 95000 + (idx or 0)
		if extraActive[qid] then return { questID = qid, title = extraActive[qid].name, level = extraActive[qid].level } end
		return origLogInfo and origLogInfo(idx) or nil
	end
	mockQuestieMods.QuestieDB.IsDoableVerbose = function(qid, ...)
		if extraActive[qid] then return false, nil, 2 end -- active in quest log
		return origIsDoable(qid, ...)
	end
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
		if extraActive[qid] then
			if field == "name" then return extraActive[qid].name end
			if field == "questLevel" then return extraActive[qid].level end
			if field == "startedBy" then return { { 95041 }, nil, nil } end
			if field == "finishedBy" then return { { 95041 }, nil } end
			if field == "zoneOrSort" then return 12 end
			return nil
		end
		return origQueryQ(qid, field)
	end
	mockQuestieMods.QuestieDB.QueryNPCSingle = function(nid, field)
		if nid == 95041 then
			if field == "name" then return "Marshal Dughan" end
			if field == "spawns" then return { [12] = { { 42.1, 65.9 } } } end
		end
		return origQueryNPC(nid, field)
	end

	-- Hook Questie Tracker & open Elwynn Forest panel with a compact 180px scroll viewport
	nsC.Core.hookQuestieTracker()
	nsC.Core.clearQuestCache(true)
	NavigatorForeverMenuFrame._scroll.GetHeight = function() return 180 end
	WorldMapFrame:Show()
	WorldMapFrame:SetMapID(1429)
	runTimers()
	if not NavigatorForeverMenuFrame:IsShown() then nsC.UI.openMenu("quests") end
	NavigatorForeverMenuFrame._tabs.quests._OnClick(NavigatorForeverMenuFrame._tabs.quests)
	NavigatorForeverMenuFrame._subBars.quests._fltActive._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltActive)
	runTimers()

	local function findRowByQid(qid)
		for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
			if ch:IsShown() and ch._item and ch._item.quest and ch._item.quest.id == qid then
				return ch
			end
		end
	end

	-- 1. Clicking our Focus badge on an active row syncs two-way to Questie Tracker & Blizzard SuperTrack!
	local rFirst = findRowByQid(95001)
	expect(rFirst ~= nil and rFirst._focusBtn ~= nil and rFirst._focusBtn:IsShown(),
		"Active quest row exposes a clickable Focus badge button")
	rFirst._focusBtn._OnClick(rFirst._focusBtn, "LeftButton")
	runTimers()
	rFirst = findRowByQid(95001)
	expect(nsC.Core.getFocusedQuestID() == 95001 and _G.Questie.db.char.TrackerFocus == 95001 and mockSuperQ == 95001,
		"Clicking Focus badge focuses quest in Core, Questie.db.char.TrackerFocus, and Blizzard C_SuperTrack")
	expect(toggleNotesLog[#toggleNotesLog] == false and trackerUpdateCount >= 1,
		"Focusing from panel filters Questie map icons (ToggleQuestNotes(false)) and refreshes QuestieTracker")
	expect(rFirst ~= nil and rFirst._pinned == true and rFirst._focusEdge:IsShown() == true
		and rFirst._focusBtn._focused == true and rFirst._right._text == "Odakta",
		"Focused quest row lights up with golden pin highlight, left accent stripe, lit focus badge, and Odakta tag")

	-- Clicking Focus badge again unfocuses cleanly across Core, Questie, and Blizzard SuperTrack
	rFirst._focusBtn._OnClick(rFirst._focusBtn, "LeftButton")
	runTimers()
	rFirst = findRowByQid(95001)
	expect(nsC.Core.getFocusedQuestID() == nil and _G.Questie.db.char.TrackerFocus == nil and mockSuperQ == 0
		and toggleNotesLog[#toggleNotesLog] == true and rFirst._pinned == false and rFirst._focusEdge:IsShown() == false,
		"Clicking Focus badge a second time unfocuses everywhere and restores Questie map icons")

	-- 2. Questie Tracker Focus -> switches tab back to Quests, switches filter away from Avail, clears blocking search, highlights & scrolls!
	NavigatorForeverMenuFrame._subBars.quests._fltAvail._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltAvail)
	NavigatorForeverMenuFrame._searchBox:SetText("nomatch")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	NavigatorForeverMenuFrame._tabs.explore._OnClick(NavigatorForeverMenuFrame._tabs.explore)
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	runTimers()

	mockTU:FocusQuest(95012) -- 12th active quest, well below the 180px scroll viewport!
	runTimers()
	local rDeep = findRowByQid(95012)
	expect(NavigatorForeverMenuFrame._subBars.quests:IsShown() and rDeep ~= nil and rDeep._pinned == true
		and rDeep._focusEdge:IsShown() == true and rDeep._focusBtn._focused == true,
		"Focusing a quest in Questie Tracker switches panel to Quests tab, reveals it past Avail/search filters, and highlights it")
	expect((NavigatorForeverMenuFrame._scroll._vScroll or 0) > 60,
		"Panel automatically scrolls down to bring the Questie-focused quest into view (scroll=" .. tostring(NavigatorForeverMenuFrame._scroll._vScroll) .. ")")

	-- 3. Questie Tracker Left-click (ShowQuestLog) -> selects, highlights with cyan accent, and scrolls to that quest!
	mockTU:UnFocus()
	runTimers()
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	mockTU:ShowQuestLog({ Id = 95011 })
	runTimers()
	local rSel = findRowByQid(95011)
	expect(rSel ~= nil and rSel._pinned == true and rSel._focusEdge:IsShown() == true
		and (NavigatorForeverMenuFrame._scroll._vScroll or 0) > 40,
		"Clicking a quest in Questie Tracker (ShowQuestLog) highlights and scrolls directly to that quest in our panel")

	-- 4. Blizzard World Map POI click (SUPER_TRACKING_CHANGED) -> highlights and scrolls right to that quest!
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	mockSuperQ = 95010
	fire("SUPER_TRACKING_CHANGED")
	runTimers()
	local rSt = findRowByQid(95010)
	expect(nsC.Core.getFocusedQuestID() == 95010 and rSt ~= nil and rSt._pinned == true
		and rSt._focusBtn._focused == true and (NavigatorForeverMenuFrame._scroll._vScroll or 0) > 20,
		"Clicking a Blizzard quest POI on the map (SUPER_TRACKING_CHANGED) focuses, highlights, and scrolls to that quest")

	-- 5. Cross-zone Focused Quest pinned row: viewing another map (1415 Eastern Kingdoms) pins focused quest at the top!
	WorldMapFrame:SetMapID(1415)
	runTimers()
	local topRow = nil
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then topRow = ch; break end
	end
	expect(topRow ~= nil and topRow._item.kind == "focusedQuest" and topRow._item.quest.id == 95010
		and topRow._item.sub:find("Odaktaki", 1, true) ~= nil,
		"When viewing another map, the focused quest stays pinned at the top of the Quests list with its zone")
	topRow._OnClick(topRow, "LeftButton")
	runTimers()
	expect(WorldMapFrame:GetMapID() == 1429 and findRowByQid(95010) ~= nil and findRowByQid(95010)._pinned == true,
		"Left-clicking the pinned cross-zone focused quest jumps straight to its zone and highlights it")

	-- Cleanly restore mocks
	nsC.Core.clearQuestFocus()
	NavigatorForeverMenuFrame._scroll.GetHeight = origScrollGetH
	mockQuestieMods.QuestieJourney.zoneMap[12] = origMapZone
	for _, qid in ipairs(extraIds) do mockQuestieMods.QuestieDB.QuestPointers[qid] = nil end
	mockQuestieMods.TrackerUtils = nil
	mockQuestieMods.MapIconVisibility = nil
	mockQuestieMods.QuestieTracker = nil
	mockQuestieMods.QuestieCombatQueue = nil
	C_QuestLog.IsOnQuest = origIsOnQuest
	C_QuestLog.GetTitleForQuestID = origGetTitle
	C_QuestLog.GetLogIndexForQuestID = origLogIdx
	C_QuestLog.GetInfo = origLogInfo
	mockQuestieMods.QuestieDB.IsDoableVerbose = origIsDoable
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.QuestieDB.QueryNPCSingle = origQueryNPC
	_G.C_SuperTrack = origSuperTrack
	_G.Questie = origQuestie
	nsC.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)();

-- Scenario 19: Questie TrackerMenu 3D Arrow integration + Navigator Forever Camelot Quest Action Menu
(function()
	local origInGroup = _G.IsInGroup
	local origPushQuest = _G.QuestLogPushQuest
	local origIsPushable = C_QuestLog.IsPushableQuest
	local origSetSelected = C_QuestLog.SetSelectedQuest
	local origGetSelected = C_QuestLog.GetSelectedQuest
	local origSetAbandon = C_QuestLog.SetAbandonQuest
	local origGetAbandonItems = C_QuestLog.GetAbandonQuestItems
	local origStaticShow = _G.StaticPopup_Show
	local origStaticHide = _G.StaticPopup_Hide
	local origCtrl = _G.IsControlKeyDown

	local pushedQuest = nil
	local abandonSelected = nil
	local abandonPopup = nil
	local curSelectedQ = nil

	_G.IsInGroup = function() return true end
	_G.QuestLogPushQuest = function() pushedQuest = curSelectedQ end
	C_QuestLog.IsPushableQuest = function(qid) return qid == 1003 end
	C_QuestLog.SetSelectedQuest = function(qid) curSelectedQ = qid end
	C_QuestLog.GetSelectedQuest = function() return curSelectedQ end
	C_QuestLog.SetAbandonQuest = function() abandonSelected = curSelectedQ end
	C_QuestLog.GetAbandonQuestItems = function() return {} end
	_G.StaticPopup_Hide = function() end
	_G.StaticPopup_Show = function(which, text) abandonPopup = { which = which, text = text } end

	local objHarpy = {
		Description = "0/4 Northspring Harpy slain",
		Completed = false,
		spawnList = { [5001] = { Name = "Northspring Harpy", Spawns = { [12] = { { 31.5, 42.0 } } } } },
	}
	local objRogue = {
		Description = "0/4 Northspring Roguefeather slain",
		Completed = false,
		spawnList = { [5002] = { Name = "Northspring Roguefeather", Spawns = { [12] = { { 66.2, 71.4 } } } } },
	}
	local mockQuestObj = {
		Id = 1003,
		Objectives = { objHarpy, objRogue },
		SpecialObjectives = {},
	}
	mockQuestieMods.ActiveQuests = {
		Get = function(qid)
			if qid == 1003 then return { quest = mockQuestObj } end
			return nil
		end,
	}
	mockQuestieMods.DistanceUtils = {
		GetNearestObjective = function(sl)
			if type(sl) ~= "table" then return nil end
			for _, ent in pairs(sl) do
				for zid, coords in pairs(ent.Spawns or {}) do
					return coords[1], zid, ent.Name
				end
			end
		end,
	}
	local mockTM = {
		GetMenuForQuest = function(_, quest)
			return {
				{ text = "|cFFFFFF00[6] Gold Dust Exchange|r", isTitle = true },
				{
					text = "Objectives",
					menuList = {
						{ text = objHarpy.Description, menuList = { { text = "Show on Map", func = function() end } } },
						{ text = objRogue.Description, menuList = { { text = "Show on Map", func = function() end } } },
					},
				},
				{ text = "Focus", func = function() end },
				{ text = "Cancel", func = function() end },
			}
		end,
	}
	mockQuestieMods.TrackerMenu = mockTM

	-- 1. Questie Tracker right-click menu gets Navigator Forever: 3D Ok + Panelde Goster + per-objective 3D Ok!
	nsC.Core.hookQuestieTracker()
	local qMenu = mockTM:GetMenuForQuest(mockQuestObj)
	local navEntry, panelEntry, objEntry = nil, nil, nil
	for _, entry in ipairs(qMenu) do
		if type(entry.text) == "string" and entry.text:find("3D Ok", 1, true) then navEntry = entry end
		if type(entry.text) == "string" and entry.text:find("Panelde", 1, true) then panelEntry = entry end
		if entry.text == "Objectives" then objEntry = entry end
	end
	expect(navEntry ~= nil and panelEntry ~= nil and objEntry ~= nil,
		"Questie Tracker menu receives Navigator Forever: 3D Ok and Panelde Goster entries")
	local rogueSub = objEntry.menuList[2]
	expect(rogueSub ~= nil and rogueSub.menuList[1] ~= nil and rogueSub.menuList[1].text:find("3D Ok", 1, true) ~= nil,
		"Each Questie Objectives submenu prepends Navigator Forever: 3D Ok")
	rogueSub.menuList[1].func()
	expect(nsC.activeTarget ~= nil and nsC.activeTarget.mapID == 1429
		and math.abs(nsC.activeTarget.nx - 0.662) < 0.002 and math.abs(nsC.activeTarget.ny - 0.714) < 0.002
		and nsC.activeTarget.label:find("Roguefeather", 1, true) ~= nil,
		"Clicking per-objective Navigator Forever: 3D Ok points 3D arrow directly to that specific objective's mob")

	-- Clicking Panelde Goster switches to Elwynn and opens/highlights quest 1003 in our panel
	WorldMapFrame:SetMapID(1415)
	runTimers()
	panelEntry.func()
	runTimers()
	expect(WorldMapFrame:GetMapID() == 1429 and NavigatorForeverMenuFrame:IsShown(),
		"Clicking Panelde Goster in Questie Tracker menu jumps to quest zone and opens Navigator Forever panel")

	-- 2. Navigator Forever's own Camelot Quest Action Menu on our panel rows (Ctrl+Right-click)
	NavigatorForeverMenuFrame._tabs.quests._OnClick(NavigatorForeverMenuFrame._tabs.quests)
	NavigatorForeverMenuFrame._subBars.quests._fltAll._OnClick(NavigatorForeverMenuFrame._subBars.quests._fltAll)
	runTimers()
	local row1003, rowAvail = nil, nil
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" then
			if ch._item.quest.id == 1003 then row1003 = ch
			elseif ch._item.quest.status == "available" and not rowAvail then rowAvail = ch end
		end
	end
	local function ctrlRightClick(row)
		_G.IsControlKeyDown = function() return true end
		row._OnClick(row, "RightButton")
		_G.IsControlKeyDown = origCtrl
	end
	expect(row1003 ~= nil and row1003._menuBtn == nil, "Quest rows have no '...' button")
	local rowTip = {}
	GameTooltip.AddLine = function(_, line) rowTip[#rowTip + 1] = tostring(line) end
	row1003._OnEnter(row1003)
	GameTooltip.AddLine = nil
	expect(table.concat(rowTip, "\n"):find("<Ctrl+Sag tik: Görev menüsü>", 1, true) ~= nil, "The row's tooltip names the click for its menu")
	ctrlRightClick(row1003)

	local ctxMenu = _G.NavigatorForeverQuestMenu
	expect(ctxMenu ~= nil and ctxMenu:IsShown() == true, "Ctrl+Right-clicking a quest row opens Navigator Forever's Camelot Quest Action Menu")
	local function findCtxBtn(key)
		for _, b in ipairs(ctxMenu._rows or {}) do
			if b:IsShown() and b._entryKey == key then return b end
		end
	end
	local objBtn1 = findCtxBtn("obj_1")
	local focusBtn = findCtxBtn("focus")
	local shareBtn = findCtxBtn("share")
	local abandonBtn = findCtxBtn("abandon")
	expect(objBtn1 ~= nil and findCtxBtn("obj_2") ~= nil and focusBtn ~= nil and shareBtn ~= nil and abandonBtn ~= nil,
		"Active quest action menu shows per-objective 3D arrow, Focus, Share Quest, and Abandon Quest")
	expect(findCtxBtn("link") == nil and findCtxBtn("cancel") == nil, "The menu has no Link to Chat and no Close line")
	ctrlRightClick(row1003)
	expect(not ctxMenu:IsShown(), "A second Ctrl+Right-click closes the menu")
	-- The menu takes the tooltip's place: left of the panel, its border (7 px, 10 px) clear of the list, inside the window
	local at, menuTop = {}, 600
	ctxMenu.SetPoint = function(_, pt, rel, relPt, x, y) at = { pt, rel, relPt, x, y } end
	ctxMenu.GetHeight = function() return 180 end
	row1003.GetTop = function() return menuTop end
	row1003.GetLeft = function() return 112 end
	for _, f in ipairs({ WorldMapFrame, NavigatorForeverMenuFrame }) do
		f.GetBottom = function() return 100 end
		f.GetTop = function() return 750 end
	end
	ctrlRightClick(row1003)
	expect(ctxMenu:IsShown() and at[1] == "TOPRIGHT" and at[2] == row1003 and at[3] == "TOPLEFT" and at[4] == -29 and at[5] == -10,
		"The menu opens on the map side of the panel, where the row's tooltip stood")
	ctrlRightClick(row1003)
	menuTop = 200
	ctrlRightClick(row1003)
	expect(at[5] == 96, "A menu that would run past the window's bottom is lifted just enough to stay inside")
	for _, f in ipairs({ WorldMapFrame, NavigatorForeverMenuFrame }) do f.GetBottom, f.GetTop = nil, nil end
	ctxMenu.SetPoint, ctxMenu.GetHeight, row1003.GetTop, row1003.GetLeft = nil, nil, nil, nil
	objBtn1 = findCtxBtn("obj_1")

	-- Click per-objective entry in our own menu -> points 3D arrow straight to Harpy (31.5, 42.0) and closes menu
	objBtn1._OnClick(objBtn1, "LeftButton")
	expect(not ctxMenu:IsShown() and nsC.activeTarget ~= nil
		and math.abs(nsC.activeTarget.nx - 0.315) < 0.002 and math.abs(nsC.activeTarget.ny - 0.420) < 0.002,
		"Clicking an objective inside Navigator Forever's Quest Menu sets 3D arrow to that objective and closes menu")

	ctrlRightClick(row1003)

	-- A single objective gets no line of its own: "3D Ok Koy" points there
	ctrlRightClick(row1003)
	mockQuestObj.Objectives = { objHarpy }
	ctrlRightClick(row1003)
	expect(findCtxBtn("nav") ~= nil and findCtxBtn("obj_1") == nil, "A quest with one objective shows one 3D arrow line")
	mockQuestObj.Objectives = { objHarpy, objRogue }
	ctrlRightClick(row1003)

	-- Test Share Quest and Abandon Quest (Blizzard confirmation popup)
	ctrlRightClick(row1003)
	findCtxBtn("share")._OnClick(findCtxBtn("share"), "LeftButton")
	expect(pushedQuest == 1003, "Share Quest selects and pushes the pushable quest to group")

	ctrlRightClick(row1003)
	findCtxBtn("abandon")._OnClick(findCtxBtn("abandon"), "LeftButton")
	expect(abandonSelected == 1003 and abandonPopup ~= nil and abandonPopup.which == "ABANDON_QUEST",
		"Abandon Quest opens Blizzard's native ABANDON_QUEST confirmation popup")

	-- An available quest's row (an active one is lit all the time) stays lit while its menu is open, and no longer
	expect(rowAvail ~= nil and not rowAvail._pinned, "There is an available quest's row to test the menu on")
	rowAvail._OnEnter(rowAvail)
	ctrlRightClick(rowAvail)
	rowAvail._OnLeave(rowAvail)
	expect(ctxMenu:IsShown() and rowAvail._hl:IsShown(), "The row stays lit while its menu is open")
	ctxMenu:Hide() -- Esc
	expect(not rowAvail._hl:IsShown() and ctxMenu._anchorRow == nil, "Closing the menu with Esc puts the row's light out")
	rowAvail._OnEnter(rowAvail)
	rowAvail._OnLeave(rowAvail)
	expect(not rowAvail._hl:IsShown(), "Without a menu the light goes out with the mouse")

	-- Available quest row menu offers Quest Giver 3D arrow + Open Details, without Abandon/Share
	if rowAvail then
		ctrlRightClick(rowAvail)
		expect(ctxMenu:IsShown() and findCtxBtn("nav") ~= nil and findCtxBtn("details") ~= nil
			and findCtxBtn("abandon") == nil and findCtxBtn("share") == nil,
			"Available quest action menu offers Quest Giver 3D arrow & Details without Abandon/Share")
		ctrlRightClick(rowAvail)
	end

	-- 3. Shift+click on a quest while typing in chat links it, as in the game's own Quest Log.
	-- Only the new chat functions exist here, like on a client without loadDeprecationFallbacks.
	expect(ChatEdit_InsertLink == nil and ChatFrame_OpenChat == nil, "The old chat globals are missing in this test")
	local origUtil, origModified, origQuestLink, origDetails =
		ChatFrameUtil, IsModifiedClick, GetQuestLink, nsC.Core.openQuestDetails
	local typing, inserted, detailsOpened = nil, {}, 0
	ChatFrameUtil = {
		GetActiveWindow = function() return typing end,
		InsertLink = function(text)
			if not typing then return false end
			inserted[#inserted + 1] = text
			return true
		end,
	}
	IsModifiedClick = function(action) return action == "CHATLINK" and mockShift end
	GetQuestLink = function(qid) return qid == 1003 and "|cffffff00|Hquest:1003:6|h[Gold Dust Exchange]|h|r" or nil end
	nsC.Core.openQuestDetails = function() detailsOpened = detailsOpened + 1; return false end
	local function rowOf(qid)
		for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
			if ch:IsShown() and ch._item and ch._item.quest and ch._item.quest.id == qid then return ch end
		end
	end
	local function tipOf(row)
		local lines = {}
		GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
		row._OnEnter(row)
		GameTooltip.AddLine = nil
		row._OnLeave(row)
		return table.concat(lines, "\n")
	end
	nsC.Core.clearQuestFocus()
	runTimers()

	typing = {}
	mockShift = true
	rowOf(1003)._OnClick(rowOf(1003), "LeftButton")
	expect(#inserted == 1 and inserted[1]:find("Hquest:1003", 1, true) ~= nil, "Typing in chat, Shift+click on a quest row puts its link into chat")
	rowOf(1003)._focusBtn._OnClick(rowOf(1003)._focusBtn, "LeftButton")
	expect(#inserted == 2 and nsC.Core.getFocusedQuestID() == nil and NavigatorForeverMenuFrame:IsShown() and detailsOpened == 0,
		"Shift+click on the focus badge links too; neither click changes the focus or opens the details")
	if rowAvail then
		local availId = rowAvail._item.quest.id
		rowAvail._OnClick(rowAvail, "LeftButton")
		expect(#inserted == 3 and inserted[3] == "[" .. nsC.Core.getQuestTitle(availId) .. "]",
			"A quest without a game link is put into chat by its name")
	end
	local count = #inserted
	nsC.isClassicEra = true
	rowOf(1003)._OnClick(rowOf(1003), "LeftButton")
	nsC.isClassicEra = false
	expect(#inserted == count + 1 and inserted[count + 1] == "[Gold Dust Exchange]", "Classic Era gets the quest's name, as from its own Quest Log")
	count = #inserted
	mockShift = false

	local tip = tipOf(rowOf(1003))
	expect(tip:find("Shift+Sol t", 1, true) and tip:find("Sohbete ba", 1, true) and not tip:find("odaklan", 1, true),
		"Typing in chat, the row's tooltip says that Shift+click links")
	typing = nil
	tip = tipOf(rowOf(1003))
	expect(tip:find("odaklan", 1, true) and not tip:find("Sohbete ba", 1, true), "Otherwise the tooltip says that Shift+click focuses")

	mockShift = true
	rowOf(1003)._OnClick(rowOf(1003), "LeftButton")
	runTimers()
	expect(#inserted == count and nsC.Core.getFocusedQuestID() == 1003, "With no chat input open, Shift+click focuses the quest as before")
	mockShift = false
	nsC.Core.clearQuestFocus()
	runTimers()
	typing = {}
	rowOf(1003)._OnClick(rowOf(1003), "LeftButton")
	expect(#inserted == count and detailsOpened == 1, "A plain click while typing opens the details as before")
	ChatFrameUtil, IsModifiedClick, GetQuestLink, nsC.Core.openQuestDetails = origUtil, origModified, origQuestLink, origDetails

	-- Restore mocks
	mockQuestieMods.ActiveQuests = nil
	mockQuestieMods.DistanceUtils = nil
	mockQuestieMods.TrackerMenu = nil
	_G.IsInGroup = origInGroup
	_G.QuestLogPushQuest = origPushQuest
	C_QuestLog.IsPushableQuest = origIsPushable
	C_QuestLog.SetSelectedQuest = origSetSelected
	C_QuestLog.GetSelectedQuest = origGetSelected
	C_QuestLog.SetAbandonQuest = origSetAbandon
	C_QuestLog.GetAbandonQuestItems = origGetAbandonItems
	_G.StaticPopup_Show = origStaticShow
	_G.StaticPopup_Hide = origStaticHide
	_G.IsControlKeyDown = origCtrl
end)();

-- Scenario 20: Zero-freeze World Map performance (lightweight zone counts, progressive continent load, exploration cache, smart QUEST_LOG_UPDATE)
(function()
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origExploredFn = C_MapExplorationInfo.GetExploredMapTextures
	local origSummaryFn = nsC.Core.getZoneQuestSummary

	-- 1. Lightweight Core.getZoneQuestCounts skips name/level/chain/reward unpacks while matching totals!
	nsC.Core.clearQuestCache(true)
	local heavyFields = 0
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
		if field == "name" or field == "questLevel" or field == "nextQuestInChain" or field == "rewardMoney" or field == "preQuestSingle" then
			heavyFields = heavyFields + 1
		end
		return origQueryQ(qid, field)
	end
	local cnt = nsC.Core.getZoneQuestCounts(1429)
	expect(cnt ~= nil and cnt.total > 0 and heavyFields == 0,
		"Core.getZoneQuestCounts computes zone totals with zero name/level/chain/reward DB unpacks (heavy=" .. tostring(heavyFields) .. ")")
	local full = nsC.Core.getZoneQuestSummary(1429)
	expect(full ~= nil and full.completed == cnt.completed and full.total == cnt.total and full.remaining == cnt.remaining and full.percent == cnt.percent,
		"Core.getZoneQuestCounts totals match full Core.getZoneQuestSummary exactly")
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ

	-- 2. Exploration & Azeroth world summary caching (0 extra GetExploredMapTextures calls on repeat reads!)
	nsC.Core.clearExploreCache()
	local expCalls = 0
	C_MapExplorationInfo.GetExploredMapTextures = function(mid)
		expCalls = expCalls + 1
		return origExploredFn(mid)
	end
	local ws1 = nsC.Core.getWorldSummary()
	local firstCalls = expCalls
	local ws2 = nsC.Core.getWorldSummary()
	local za2 = nsC.Core.getZoneAnalysis(1429)
	expect(ws1 ~= nil and ws2 == ws1 and za2 ~= nil and firstCalls > 20 and expCalls == firstCalls,
		"Core.getWorldSummary & Core.getZoneAnalysis return cached data with zero extra C_MapExplorationInfo calls")
	fire("MAP_EXPLORATION_UPDATED")
	local ws3 = nsC.Core.getWorldSummary()
	expect(ws3 ~= nil and expCalls > firstCalls, "MAP_EXPLORATION_UPDATED invalidates exploration cache cleanly")
	C_MapExplorationInfo.GetExploredMapTextures = origExploredFn

	-- 3. Unchanged QUEST_LOG_UPDATE keeps zone quest caches warm; QUEST_TURNED_IN invalidates cleanly (and does NOT rebuild while map is closed)!
	local origGetInfo = C_QuestLog.GetInfo
	local origNumEntries = C_QuestLog.GetNumQuestLogEntries
	C_QuestLog.GetNumQuestLogEntries = function() return 2, 2 end
	C_QuestLog.GetInfo = function(idx)
		if idx == 1 then return { questID = 1003, title = "Gold Dust Exchange", level = 7, isHeader = false } end
		if idx == 2 then return { questID = 1102, title = "Key Ingredients", level = 41, isHeader = false } end
	end
	WorldMapFrame:Hide()
	fire("QUEST_LOG_UPDATE")
	runTimers()
	nsC.Core.getZoneQuestCounts(1429)
	fire("QUEST_LOG_UPDATE")
	runTimers()
	local _, hitAfterNoop = nsC.Core.peekZoneQuestCounts(1429)
	expect(hitAfterNoop == true, "No-op QUEST_LOG_UPDATE preserves cached zone quest counts instead of wiping all 44 zones")
	fire("QUEST_TURNED_IN")
	runTimers()
	local _, hitAfterTurnIn = nsC.Core.peekZoneQuestCounts(1429)
	expect(hitAfterTurnIn == false, "QUEST_TURNED_IN invalidates cached zone quest counts cleanly without rebuilding while World Map is closed")
	C_QuestLog.GetInfo = origGetInfo
	C_QuestLog.GetNumQuestLogEntries = origNumEntries

	-- 4. Continent map (Eastern Kingdoms 1415) loads progressively via getZoneQuestCounts without calling full getZoneQuestSummary!
	nsC.Core.clearQuestCache(true)
	local fullSummaryCalls = 0
	nsC.Core.getZoneQuestSummary = function(mid)
		fullSummaryCalls = fullSummaryCalls + 1
		return origSummaryFn(mid)
	end
	WorldMapFrame:SetMapID(1415)
	WorldMapFrame:Show()
	runTimers(10)
	local foundElwynnZone = false
	local shownDbg = {}
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then
			shownDbg[#shownDbg + 1] = tostring(ch._item.kind) .. ":" .. tostring(ch._item.zoneID or ch._item.plainName) .. "=" .. tostring(ch._item.right)
			if ch._item.kind == "zone" and ch._item.zoneID == 1429 and ch._item.right ~= "..." then
				foundElwynnZone = true
			end
		end
	end
	expect(fullSummaryCalls == 0 and foundElwynnZone == true,
		"Continent map (Eastern Kingdoms) populates zone progress via progressive getZoneQuestCounts with zero full getZoneQuestSummary calls (full=" .. tostring(fullSummaryCalls) .. ", menu=" .. tostring(NavigatorForeverMenuFrame:IsShown()) .. ", rows=" .. table.concat(shownDbg, ";") .. ")")

	nsC.Core.getZoneQuestSummary = origSummaryFn
	WorldMapFrame:SetMapID(1429)
	runTimers()

	-- 5. A discovery while the player stands on a city or cave map clears the zone maps too (never a stale zone count)
	nsC.Core.getZoneAnalysis(1429)
	local zoneCalls = 0
	C_MapExplorationInfo.GetExploredMapTextures = function(mid)
		if mid == 1429 then zoneCalls = zoneCalls + 1 end
		return origExploredFn(mid)
	end
	local prevPlayerMap = playerMapID
	playerMapID = 1453
	fire("MAP_EXPLORATION_UPDATED")
	playerMapID = prevPlayerMap
	nsC.Core.getZoneAnalysis(1429)
	expect(zoneCalls > 0, "MAP_EXPLORATION_UPDATED on a city or cave map also clears its zone's exploration cache")
	C_MapExplorationInfo.GetExploredMapTextures = origExploredFn
	runTimers()

	-- 6. Zooming calls OnCanvasScaleChanged on every frame: only the map pins are redrawn (once a frame), not the panel
	local specialCalls, analysisCalls = 0, 0
	local origSpecial, origAnalysis = nsC.Core.getSpecialQuestGroups, nsC.Core.getZoneAnalysis
	nsC.Core.getSpecialQuestGroups = function(...) specialCalls = specialCalls + 1; return origSpecial(...) end
	nsC.Core.getZoneAnalysis = function(...) analysisCalls = analysisCalls + 1; return origAnalysis(...) end
	WorldMapFrame:OnCanvasScaleChanged()
	WorldMapFrame:OnCanvasScaleChanged()
	WorldMapFrame:OnCanvasScaleChanged()
	runTimers()
	local zoomPins, zoomPanel = analysisCalls, specialCalls
	nsC.UI.scheduleRefresh()
	runTimers()
	expect(NavigatorForeverMenuFrame:IsShown() and zoomPins == 1 and zoomPanel == 0 and specialCalls > 0,
		"Zooming the map redraws only the map pins, once a frame, not the panel (pins=" .. tostring(zoomPins)
		.. ", panel=" .. tostring(zoomPanel) .. ", full refresh panel=" .. tostring(specialCalls) .. ")")
	nsC.Core.getSpecialQuestGroups, nsC.Core.getZoneAnalysis = origSpecial, origAnalysis
end)();

-- Scenario 25: Inside a dungeon (Maraudon) where WoW has no UiMap and WorldMapFrame opens on Azeroth (947)
(function()
	local origIsInInst, origGetInstInfo, origGetRealZone = IsInInstance, GetInstanceInfo, GetRealZoneText
	local origBestMap = C_Map.GetBestMapForUnit
	local origGetInfo = C_QuestLog.GetInfo
	local origNumEntries = C_QuestLog.GetNumQuestLogEntries
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origQueryN = mockQuestieMods.QuestieDB.QueryNPCSingle
	local origDoable = mockQuestieMods.QuestieDB.IsDoableVerbose
	local origUiMapByArea = mockQuestieMods.ZoneDB.GetUiMapIdByAreaId
	local origInstMap = mockQuestieMods.ZoneDB.instanceIdToAreaId
	local origMapInfo = C_Map.GetMapInfo

	local nsD = newSession({ lang = "tr" })
	nsD.UI.openMenu("quests")
	local m = NavigatorForeverMenuFrame

	mockQuestieDungeons[2100] = { "Maraudon", { 10000 }, 405, { { 405, 29.1, 62.5 } } }
	mockQuestieMods.ZoneDB.instanceIdToAreaId = { [349] = 2100 }
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = function(self, aid)
		if aid == 405 then return 1443 end
		return origUiMapByArea(self, aid)
	end
	mockQuestieMods.QuestieJourney.zoneMap[2100] = { [7041] = true, [7044] = true, [7065] = true }
	mockQuestieMods.QuestieJourney.zoneMap[10000] = { [7046] = true }
	for _, qid in ipairs({ 7041, 7044, 7046, 7065, 7099, 7100 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = 1
	end
	C_Map.GetMapInfo = function(mid)
		if mid == 947 then return { mapID = 947, name = "Azeroth", parentMapID = 0 } end
		if mid == 1443 then return { mapID = 1443, name = "Desolace", parentMapID = 1414 } end
		if mid == 1430 then return { mapID = 1430, name = "Deadwind Pass", parentMapID = 1415 } end
		return origMapInfo(mid)
	end
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(id, field)
		local names = {
			[7041] = "Vyletongue Corruption",
			[7044] = "Legends of Maraudon",
			[7046] = "The Scepter of Celebras",
			[7065] = "Corruption of Earth and Seed",
			[7100] = "Cross-Zone Maraudon Boss",
		}
		local lvls = { [7041] = 47, [7044] = 49, [7046] = 49, [7065] = 51, [7100] = 50 }
		if names[id] then
			if field == "name" then return names[id] end
			if field == "questLevel" then return lvls[id] end
			if field == "zoneOrSort" then return (id == 7100) and 405 or 2100 end
			if field == "objectives" and id == 7100 then return { { { 12201 } } } end -- Princess Theradras in Maraudon
			return nil
		end
		return origQueryQ(id, field)
	end
	mockQuestieMods.QuestieDB.QueryNPCSingle = function(id, field)
		if id == 12201 and field == "spawns" then return { [2100] = { { -1, -1 } } } end
		return origQueryN(id, field)
	end
	mockQuestieMods.QuestieDB.IsDoableVerbose = function(id, ...)
		if id == 7041 or id == 7046 then return false, nil, 2 end -- active
		if id == 7044 then return true, nil, 0 end -- available
		if id == 7065 then return false, nil, 1 end -- completed
		return origDoable(id, ...)
	end

	local activeInMara = { [7041] = true, [7046] = true, [7099] = true, [7100] = true }
	C_QuestLog.IsOnQuest = function(qid)
		if activeInMara[qid] then return true end
		return origIsOnQuest(qid)
	end
	C_QuestLog.GetNumQuestLogEntries = function() return 6, 4 end
	C_QuestLog.GetInfo = function(idx)
		if idx == 1 then return { title = "Maraudon", isHeader = true } end
		if idx == 2 then return { questID = 7041, title = "Vyletongue Corruption", level = 47, isHeader = false } end
		if idx == 3 then return { questID = 7046, title = "The Scepter of Celebras", level = 49, isHeader = false } end
		if idx == 4 then return { questID = 7099, title = "Forever Custom Maraudon Quest", level = 48, isHeader = false } end
		if idx == 5 then return { title = "Desolace", isHeader = true } end
		if idx == 6 then return { questID = 7100, title = "Cross-Zone Maraudon Boss", level = 50, isHeader = false } end
	end

	local inDungeon = true
	IsInInstance = function()
		if inDungeon then return true, "party" end
		return false, "none"
	end
	GetInstanceInfo = function()
		if inDungeon then return "Maraudon", "party", 1, "Normal", 5, false, false, 349 end
		return "Kalimdor", "none", 0, "", 0, false, false, 1
	end
	GetRealZoneText = function() return inDungeon and "Maraudon" or "Desolace" end
	C_Map.GetBestMapForUnit = function(u)
		if inDungeon then return nil end
		return origBestMap(u)
	end

	nsD.Core.clearQuestCache(true)
	WorldMapFrame:Hide()
	WorldMapFrame:SetMapID(947) -- Azeroth (default map Blizzard opens inside a dungeon)
	WorldMapFrame:Show()
	runTimers(5)

	local instInfo = nsD.Core.getCurrentInstanceInfo()
	expect(instInfo ~= nil and instInfo.name == "Maraudon" and instInfo.entranceMapID == 1443
		and instInfo.minLvl == 46 and instInfo.maxLvl == 55,
		"Core.getCurrentInstanceInfo resolves Maraudon (areaIds, Desolace entrance 1443, Lv 46-55)")

	expect(m:IsShown() and m._zoneTitle:GetText() == "Maraudon",
		"Inside Maraudon on World map (947), panel title switches to Maraudon instead of Azeroth")
	expect(m._zoneLevel:GetText() == "Lv 46-55",
		"Inside Maraudon, panel header displays dungeon level range Lv 46-55")
	expect((m._metaLine:GetText() or ""):find("Desolace", 1, true) ~= nil and (m._metaLine:GetText() or ""):find("1/6", 1, true) ~= nil,
		"Inside Maraudon, meta line shows dungeon quest progress (1/6) and entrance zone (Desolace)")

	local visibleIds, hasDupDungeonHeader = {}, false
	for _, ch in ipairs(m._listHolder._children) do
		if ch:IsShown() and ch._item then
			if ch._item.kind == "dungeonHeader" then hasDupDungeonHeader = true end
			if ch._item.kind == "quest" and ch._item.quest then
				visibleIds[ch._item.quest.id] = ch._item.mapID
			end
		end
	end
	expect(visibleIds[7041] == 1443 and visibleIds[7046] == 1443 and visibleIds[7099] == 1443 and visibleIds[7100] == 1443,
		"Inside Maraudon, active quests from primary area, alt area, custom Quest Log entry, and cross-zone dungeon boss all show up immediately")
	expect(not hasDupDungeonHeader,
		"Single-dungeon view omits redundant dungeonHeader row below the Maraudon title")
	expect(visibleIds[7044] == nil,
		"Default auto-filter starts on Active quests inside Maraudon (available 7044 is in Avail/All)")

	-- In the Dungeons filter the dungeon the player is in is open without a pick
	local fltDungeons = m._subBars.quests._fltDungeons
	fltDungeons._OnClick(fltDungeons, "LeftButton")
	runTimers()
	local openName, inMara = nil, {}
	for _, ch in ipairs(m._listHolder._children) do
		local it = ch:IsShown() and ch._item
		if it and it.kind == "categoryHeader" and it.expanded then openName = it.plainName end
		if it and it.kind == "quest" then inMara[it.quest.id] = it.quest.status end
	end
	expect(openName == "Maraudon" and inMara[7041] == "active" and inMara[7046] == "active" and inMara[7099] == "active" and inMara[7044] == "available" and inMara[7065] == nil,
		"Inside Maraudon the Dungeons filter opens on Maraudon, with the Quest Log's own quest Questie does not know")

	-- Clicking 'Alinabilir' (Available) reveals available Maraudon quests
	local fltAvail = m._subBars.quests._fltAvail
	fltAvail._OnClick(fltAvail, "LeftButton")
	runTimers()
	local sawAvail = false
	for _, ch in ipairs(m._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest and ch._item.quest.id == 7044 then
			sawAvail = true
		end
	end
	expect(sawAvail, "Switching to Available filter inside Maraudon shows available Maraudon quest (7044)")

	-- Manually navigating to a continent (Eastern Kingdoms 1415) or open-world zone (Deadwind Pass 1430) while inside Maraudon shows that map, not Maraudon
	WorldMapFrame:SetMapID(1415)
	runTimers(5)
	expect(m._zoneTitle:GetText() ~= "Maraudon",
		"Navigating to Eastern Kingdoms (1415) while inside Maraudon shows continent view instead of Maraudon")
	WorldMapFrame:SetMapID(1430)
	runTimers()
	expect(m._zoneTitle:GetText() == "Deadwind Pass",
		"Navigating to an open-world zone without quests (Deadwind Pass 1430) does not get overridden by Maraudon")

	-- Returning to Azeroth (947) brings Maraudon back
	WorldMapFrame:SetMapID(947)
	runTimers()
	expect(m._zoneTitle:GetText() == "Maraudon",
		"Returning to Azeroth (947) while inside Maraudon brings Maraudon quests right back")

	-- Even without Questie dungeon buckets, live Quest Log scan still finds all active Maraudon quests
	local savedQL = QuestieLoader
	QuestieLoader = nil
	nsD.Core.clearQuestCache(true)
	local noQInst = {
		key = "noquestie:349:maraudon",
		instanceID = 349,
		name = "Maraudon",
		isRaid = false,
		primaryAreaId = nil,
		areaIds = {},
		areaIdSet = {},
		nameAliases = { maraudon = true },
		entranceMapID = 1443,
		minLvl = 46,
		maxLvl = 55,
	}
	local logOnlySum = nsD.Core.getInstanceQuestSummary(noQInst)
	expect(logOnlySum ~= nil and logOnlySum.fromLogOnly == true and logOnlySum.active == 3,
		"Without Questie dungeon buckets, live Quest Log scan still finds all 3 active Maraudon quests (fromLogOnly=true)")
	QuestieLoader = savedQL

	-- Leaving the dungeon restores normal Azeroth view on map 947
	inDungeon = false
	nsD.Core.clearQuestCache(true)
	fire("PLAYER_ENTERING_WORLD")
	runTimers()
	expect(nsD.Core.getCurrentInstanceInfo() == nil and m._zoneTitle:GetText() == "Azeroth",
		"Leaving Maraudon restores normal Azeroth panel on World map (947)")

	-- Restore mocks
	IsInInstance, GetInstanceInfo, GetRealZoneText = origIsInInst, origGetInstInfo, origGetRealZone
	C_Map.GetBestMapForUnit = origBestMap
	C_Map.GetMapInfo = origMapInfo
	C_QuestLog.GetInfo = origGetInfo
	C_QuestLog.GetNumQuestLogEntries = origNumEntries
	C_QuestLog.IsOnQuest = origIsOnQuest
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.QuestieDB.QueryNPCSingle = origQueryN
	mockQuestieMods.QuestieDB.IsDoableVerbose = origDoable
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = origUiMapByArea
	mockQuestieMods.ZoneDB.instanceIdToAreaId = origInstMap
	mockQuestieDungeons[2100] = nil
	mockQuestieMods.QuestieJourney.zoneMap[2100] = nil
	mockQuestieMods.QuestieJourney.zoneMap[10000] = nil
	for _, qid in ipairs({ 7041, 7044, 7046, 7065, 7099, 7100 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = nil
	end
	nsD.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)();

-- Scenario 26: Continent zone list surfaces zones with active quests at the top (icons, counts, ready badge, filter, search, tooltip)
(function()
	local origMapInfo = C_Map.GetMapInfo
	local origGetInfo = C_QuestLog.GetInfo
	local origNumEntries = C_QuestLog.GetNumQuestLogEntries
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origIsComplete = C_QuestLog.IsComplete
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origDoable = mockQuestieMods.QuestieDB.IsDoableVerbose
	local origUiByArea = mockQuestieMods.ZoneDB.GetUiMapIdByAreaId
	local origAreaByUi = mockQuestieMods.ZoneDB.GetAreaIdByUiMapId
	local nsE = newSession({ lang = "tr" })
	nsE.UI.openMenu("quests")
	local origSummaryFn = nsE.Core.getZoneQuestSummary

	local mockLog = {
		{ isHeader = true, title = "Feralas" },
		{ isHeader = false, questID = 2980, title = "The Ogres of Feralas", level = 44 },
		{ isHeader = false, questID = 3123, title = "Testing the Vessel", level = 47 },
		{ isHeader = true, title = "Maraudon" },
		{ isHeader = false, questID = 7041, title = "Vyletongue Corruption", level = 48 },
		{ isHeader = true, title = "Orgrimmar" },
		{ isHeader = false, questID = 6562, title = "Trouble in the Deeps", level = 22 },
		{ isHeader = true, title = "Mage" },
		{ isHeader = false, questID = 1951, title = "Rituals of Power", level = 40 },
	}
	local onLogSet = { [2980] = true, [3123] = true, [7041] = true, [6562] = true, [1951] = true }
	local completeSet = { [2980] = true }

	C_QuestLog.GetNumQuestLogEntries = function() return #mockLog end
	C_QuestLog.GetInfo = function(idx) return mockLog[idx] end
	C_QuestLog.IsOnQuest = function(qid) return onLogSet[qid] == true end
	C_QuestLog.IsComplete = function(qid) return completeSet[qid] == true end

	C_Map.GetMapInfo = function(mid)
		local extra = {
			[1414] = { mapID = 1414, name = "Kalimdor", parentMapID = 947 },
			[1411] = { mapID = 1411, name = "Durotar", parentMapID = 1414 },
			[1443] = { mapID = 1443, name = "Desolace", parentMapID = 1414 },
			[1444] = { mapID = 1444, name = "Feralas", parentMapID = 1414 },
			[1454] = { mapID = 1454, name = "Orgrimmar", parentMapID = 1414 },
		}
		if extra[mid] then return extra[mid] end
		return origMapInfo(mid)
	end

	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = function(self, mid)
		if mid == 1411 then return 14 end
		if mid == 1443 then return 405 end
		if mid == 1444 then return 357 end
		if mid == 1454 then return 1637 end
		return origAreaByUi(self, mid)
	end
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = function(self, aid)
		if aid == 14 then return 1411 end
		if aid == 405 then return 1443 end
		if aid == 357 then return 1444 end
		if aid == 1637 then return 1454 end
		return origUiByArea(self, aid)
	end

	mockQuestieDungeons[2100] = { "Maraudon", {}, 405, { { 405, 29.1, 62.5 } } }
	mockQuestieMods.QuestieJourney.zoneMap[14] = { [788] = true, [789] = true } -- Durotar (0% done, 0 active)
	mockQuestieMods.QuestieJourney.zoneMap[357] = { [2980] = true, [3123] = true, [2981] = true } -- Feralas (2 active, 1 ready)
	mockQuestieMods.QuestieJourney.zoneMap[405] = { [5501] = true } -- Desolace (1 done, plus Maraudon dungeon active!)
	mockQuestieMods.QuestieJourney.zoneMap[2100] = { [7041] = true }
	mockQuestieMods.QuestieJourney.zoneMap[1637] = { [6562] = true }
	mockQuestieMods.QuestieJourney.zoneMap[-161] = { [1951] = true }
	for _, qid in ipairs({ 788, 789, 2980, 3123, 2981, 5501, 7041, 6562, 1951 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = true
	end

	mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
		local zmap = {
			[788] = 14, [789] = 14, [2980] = 357, [3123] = 357, [2981] = 357,
			[5501] = 405, [7041] = 2100, [6562] = 1637, [1951] = -161,
		}
		local nmap = {
			[2980] = "The Ogres of Feralas", [3123] = "Testing the Vessel",
			[7041] = "Vyletongue Corruption", [6562] = "Trouble in the Deeps", [1951] = "Rituals of Power",
		}
		if field == "zoneOrSort" and zmap[qid] then return zmap[qid] end
		if field == "name" and nmap[qid] then return nmap[qid] end
		return origQueryQ(qid, field)
	end
	local DS26 = mockQuestieMods.QuestieDB.DoableStates
	mockQuestieMods.QuestieDB.IsDoableVerbose = function(qid, ...)
		if qid == 2981 or qid == 5501 then return false, nil, DS26.COMPLETED end
		if qid == 788 or qid == 789 then return true, nil, DS26.AVAILABLE end
		return origDoable(qid, ...)
	end

	local fullSummaryCalls = 0
	nsE.Core.getZoneQuestSummary = function(mid)
		fullSummaryCalls = fullSummaryCalls + 1
		return origSummaryFn(mid)
	end

	nsE.Core.clearQuestCache(true)
	WorldMapFrame:Hide()
	WorldMapFrame:SetMapID(1414) -- Kalimdor
	WorldMapFrame:Show()
	runTimers(10)

	local zoneRows, dungCatRows = {}, {}
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then
			if ch._item.kind == "zone" then
				zoneRows[#zoneRows + 1] = ch
			elseif ch._item.kind == "categoryHeader" and ch._item.isDungeonCat then
				dungCatRows[#dungCatRows + 1] = ch
			end
		end
	end
	expect(fullSummaryCalls == 0,
		"Continent active-quest display still makes zero heavy getZoneQuestSummary calls (full=" .. tostring(fullSummaryCalls) .. ")")
	local zDbg = {}
	for _, r in ipairs(zoneRows) do
		zDbg[#zDbg + 1] = tostring(r._item.zoneID) .. "(a=" .. tostring(r._item.activeCount) .. ",c=" .. tostring(r._item.completeCount) .. ",r=" .. tostring(r._item.right) .. ")"
	end
	expect(#zoneRows >= 4 and zoneRows[1]._item.zoneID == 1444 and zoneRows[2]._item.zoneID == 1454 and zoneRows[3]._item.zoneID == 1411,
		"Outdoor active-quest zones (Feralas, Orgrimmar) float to the top ahead of 0% Durotar & Desolace [" .. table.concat(zDbg, "; ") .. "]")

	local ferRow, desRow, orgRow, durRow = nil, nil, nil, nil
	for _, r in ipairs(zoneRows) do
		if r._item.zoneID == 1444 then ferRow = r
		elseif r._item.zoneID == 1443 then desRow = r
		elseif r._item.zoneID == 1454 then orgRow = r
		elseif r._item.zoneID == 1411 then durRow = r end
	end
	local maraHdr = nil
	for _, r in ipairs(dungCatRows) do
		if r._item.plainName == "Maraudon" then maraHdr = r; break end
	end
	expect(ferRow ~= nil and ferRow._item.activeCount == 2 and ferRow._item.completeCount == 1
		and ferRow._icon._tex == "Interface\\GossipFrame\\ActiveQuestIcon" and ferRow._icon._desat == false
		and ferRow._sub:IsShown() and (ferRow._item.sub or ""):find("2 aktif", 1, true) ~= nil
		and (ferRow._item.sub or ""):find("1 teslime", 1, true) ~= nil,
		"Feralas shows golden '?' icon, 2 active quests and 1 ready-to-turn-in badge in subtitle")
	expect(maraHdr ~= nil and maraHdr._item.count == 1 and maraHdr._item.expanded == false
		and maraHdr._item.display == "Maraudon (1)" and maraHdr._icon._atlas == "Dungeon"
		and desRow ~= nil and (desRow._item.activeCount or 0) == 0,
		"Maraudon appears as its own collapsible dungeon header on Kalimdor (not buried inside Desolace)")
	expect(orgRow ~= nil and orgRow._item.activeCount == 1
		and (orgRow._item.sub or ""):find("Trouble in the Deeps", 1, true) ~= nil,
		"Orgrimmar capital city appears on Kalimdor list when player has an active quest there")
	expect(durRow ~= nil and (durRow._item.activeCount or 0) == 0
		and durRow._icon._tex == "Interface\\GossipFrame\\AvailableQuestIcon" and not durRow._sub:IsShown(),
		"Durotar (no active quests) keeps compact 1-line row with '!' icon")

	-- Hovering Maraudon header lists entrance zone, active quest preview, and Left/Right-click hints
	local mTip = {}
	GameTooltip.AddLine = function(_, line) mTip[#mTip + 1] = tostring(line) end
	maraHdr._OnEnter(maraHdr)
	GameTooltip.AddLine = nil
	local hasMaraHdr, hasMaraEnt, hasMaraQ, hasMaraRight = false, false, false, false
	for _, ln in ipairs(mTip) do
		if ln:find("Maraudon", 1, true) and ln:find("46-55", 1, true) then hasMaraHdr = true end
		if ln:find("Desolace", 1, true) and ln:find("Giris", 1, true) then hasMaraEnt = true end
		if ln:find("Vyletongue Corruption", 1, true) then hasMaraQ = true end
		if ln:find("Desolace", 1, true) and ln:find("Sag tik", 1, true) then hasMaraRight = true end
	end
	expect(hasMaraHdr and hasMaraEnt and hasMaraQ and hasMaraRight,
		"Hovering Maraudon dungeon header shows level range, Desolace entrance, quest preview, and right-click hint")

	-- Left-clicking Maraudon header expands it inline to reveal Vyletongue Corruption; right-clicking the quest sets 3D arrow to Maraudon entrance
	maraHdr._OnClick(maraHdr, "LeftButton")
	runTimers(5)
	local maraQRow = nil
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest and ch._item.quest.id == 7041 then
			maraQRow = ch
			break
		end
	end
	expect(maraQRow ~= nil and maraQRow._item.display:find("[48] D Vyletongue Corruption", 1, true) ~= nil
		and (maraQRow._item.sub or ""):find("Desolace", 1, true) ~= nil,
		"Expanding Maraudon header on Kalimdor reveals '[48] D Vyletongue Corruption' with Desolace entrance tag")
	maraQRow._OnClick(maraQRow, "RightButton")
	expect(nsE.activeTarget ~= nil and nsE.activeTarget.mapID == 1443
		and nsE.activeTarget.label:find("Maraudon", 1, true) ~= nil,
		"Right-clicking an incomplete dungeon quest from continent header routes 3D arrow to the Maraudon entrance in Desolace")
	nsE.Core.clearWaypoint(true)
	WorldMapFrame:SetMapID(1414)
	runTimers(5)
	-- Collapse Maraudon back and test Right-click on the Maraudon header itself -> opens Desolace (1443)
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "categoryHeader" and ch._item.plainName == "Maraudon" then
			maraHdr = ch; break
		end
	end
	maraHdr._OnClick(maraHdr, "LeftButton")
	runTimers(5)
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "categoryHeader" and ch._item.plainName == "Maraudon" then
			maraHdr = ch; break
		end
	end
	expect(maraHdr._item.expanded == false, "Clicking expanded Maraudon header collapses it cleanly")
	maraHdr._OnClick(maraHdr, "RightButton")
	expect(WorldMapFrame:GetMapID() == 1443, "Right-clicking Maraudon dungeon header opens its entrance zone map (Desolace)")
	WorldMapFrame:SetMapID(1414)
	runTimers(5)

	-- Hovering Feralas lists its active quests and completion state in tooltip
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "zone" and ch._item.zoneID == 1444 then ferRow = ch; break end
	end
	local zTip = {}
	GameTooltip.AddLine = function(_, line) zTip[#zTip + 1] = tostring(line) end
	ferRow._OnEnter(ferRow)
	GameTooltip.AddLine = nil
	local hasOgres, hasVessel = false, false
	for _, ln in ipairs(zTip) do
		if ln:find("The Ogres of Feralas", 1, true) and ln:find("Tamamland", 1, true) then hasOgres = true end
		if ln:find("Testing the Vessel", 1, true) then hasVessel = true end
	end
	expect(hasOgres and hasVessel,
		"Hovering an active zone row on Kalimdor lists its active quests and Complete status in tooltip")

	-- Clicking Active filter on Kalimdor keeps Maraudon header + Feralas + Orgrimmar (hides Durotar & Desolace)
	local qSub = NavigatorForeverMenuFrame._subBars.quests
	qSub._fltActive._OnClick(qSub._fltActive, "LeftButton")
	runTimers(5)
	local actZoneCount, actDungCount, sawDurotar = 0, 0, false
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item then
			if ch._item.kind == "zone" then
				actZoneCount = actZoneCount + 1
				if ch._item.zoneID == 1411 then sawDurotar = true end
			elseif ch._item.kind == "categoryHeader" and ch._item.isDungeonCat then
				actDungCount = actDungCount + 1
			end
		end
	end
	expect(actZoneCount == 2 and actDungCount == 1 and not sawDurotar,
		"Clicking Active filter on Kalimdor shows Maraudon header + 2 outdoor active zones (hides Durotar & Desolace)")

	-- Clicking Available filter hides active-only dungeon headers on continent map
	qSub._fltAvail._OnClick(qSub._fltAvail, "LeftButton")
	runTimers(5)
	local availDungCount = 0
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "categoryHeader" and ch._item.isDungeonCat then
			availDungCount = availDungCount + 1
		end
	end
	expect(availDungCount == 0, "Clicking Available filter on Kalimdor hides active-only dungeon headers")

	-- Searching by dungeon quest title ("vyletongue") on Kalimdor auto-expands Maraudon and reveals its quest
	qSub._fltAll._OnClick(qSub._fltAll, "LeftButton")
	NavigatorForeverMenuFrame._searchBox:SetText("vyletongue")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	runTimers(5)
	local foundMaraSearch = false
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest and ch._item.quest.id == 7041 then
			foundMaraSearch = true
		end
	end
	expect(foundMaraSearch, "Searching dungeon quest 'vyletongue' on Kalimdor auto-expands Maraudon header and shows the quest")

	-- Searching by active quest title ("vessel") while on Kalimdor finds Feralas
	NavigatorForeverMenuFrame._searchBox:SetText("vessel")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	runTimers(5)
	local searchMatches = {}
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "zone" then
			searchMatches[#searchMatches + 1] = ch._item.zoneID
		end
	end
	expect(#searchMatches == 1 and searchMatches[1] == 1444,
		"Searching active quest name 'vessel' on Kalimdor filters straight to Feralas")

	-- Restore mocks cleanly
	NavigatorForeverMenuFrame._searchBox:SetText("")
	if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
		NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
	end
	C_Map.GetMapInfo = origMapInfo
	C_QuestLog.GetInfo = origGetInfo
	C_QuestLog.GetNumQuestLogEntries = origNumEntries
	C_QuestLog.IsOnQuest = origIsOnQuest
	C_QuestLog.IsComplete = origIsComplete
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.QuestieDB.IsDoableVerbose = origDoable
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = origUiByArea
	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = origAreaByUi
	nsE.Core.getZoneQuestSummary = origSummaryFn
	mockQuestieDungeons[2100] = nil
	mockQuestieMods.QuestieJourney.zoneMap[14] = nil
	mockQuestieMods.QuestieJourney.zoneMap[357] = nil
	mockQuestieMods.QuestieJourney.zoneMap[405] = nil
	mockQuestieMods.QuestieJourney.zoneMap[2100] = nil
	mockQuestieMods.QuestieJourney.zoneMap[1637] = nil
	mockQuestieMods.QuestieJourney.zoneMap[-161] = nil
	for _, qid in ipairs({ 788, 789, 2980, 3123, 2981, 5501, 7041, 6562, 1951 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = nil
	end
	nsE.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)()

-- After a /reload the quest timer window comes back minimized: the state is in SavedVariables
;(function()
	mockQuestTimers = { { questID = 1102, questTimer = 600 } }
	local nsR = newSession({ lang = "tr", questTimersMinimized = true })
	nsR.UI.refreshAll()
	local f = NavigatorForeverQuestTimers
	expect(f:IsShown() and f._mini._minimized == true and f._left:IsShown() and f._left._text == "10:00"
		and #f._rows == 0 and f._h == 34 and f._w <= 240,
		"After a reload the timer window comes back minimized: its title row with 10:00 left, no rows")
	mockQuestTimers = {}
	f._OnUpdate(f, 0.6)
	expect(not f:IsShown(), "The minimized timer window hides when no quest timer runs")
end)();

-- Scenario 27: Minimap pins sit above Minimap+10 click overlays (FlareUI square surface) and support Left toggle + Shift+Click nearest
(function()
	local nsM = newSession({ lang = "tr" })
	local origShift = IsShiftKeyDown
	local origPos = C_Map.GetPlayerMapPosition
	local analysis = nsM.Core.getZoneAnalysis(1429)
	local pt = analysis and analysis.unexplored and analysis.unexplored[1]
	expect(pt ~= nil, "Elwynn Forest has an unexplored discovery point for minimap click test")

	-- Stand right near the discovery point so it renders inside the Minimap view radius
	C_Map.GetPlayerMapPosition = function()
		return { x = pt.nx + 0.01, y = pt.ny + 0.01, GetXY = function() return pt.nx + 0.01, pt.ny + 0.01 end }
	end
	nsM.UI.refreshAll()
	runTimers()

	local overlay = _G.NavigatorForeverMinimapOverlay
	local mmLvl = Minimap:GetFrameLevel()
	expect(overlay ~= nil and overlay:GetFrameLevel() > mmLvl + 10,
		"Minimap pin overlay sits strictly above Minimap+10 click surfaces (overlay=" .. tostring(overlay and overlay:GetFrameLevel()) .. ", minimap=" .. tostring(mmLvl) .. ")")

	local discPin = nil
	for _, ch in ipairs(overlay._children) do
		if ch:IsShown() and ch._entry and ch._entry.kind == "discovery" then
			discPin = ch
			break
		end
	end
	expect(discPin ~= nil and discPin:GetFrameLevel() > mmLvl + 10,
		"Minimap discovery pin sits strictly above Minimap+10 so clicks are never swallowed")

	-- Left-click sets 3D arrow to that discovery point
	IsShiftKeyDown = function() return false end
	discPin._OnClick(discPin, "LeftButton")
	expect(nsM.activeTarget ~= nil and nsM.activeTarget.overlayKey == discPin._entry.data.key,
		"Left-clicking a minimap discovery pin sets the 3D arrow to that discovery point")

	-- Second Left-click on the active discovery pin clears it (matches tooltip: '3D ok koy / Kaldir')
	discPin._OnClick(discPin, "LeftButton")
	expect(nsM.activeTarget == nil,
		"Left-clicking the active minimap discovery pin a second time clears the 3D arrow")

	-- Shift+Left-click guides to the nearest unexplored discovery point (matches tooltip: 'Shift+Tik: En yakin')
	IsShiftKeyDown = function() return true end
	discPin._OnClick(discPin, "LeftButton")
	expect(nsM.activeTarget ~= nil and nsM.activeTarget.overlayKey ~= nil,
		"Shift+Left-clicking a minimap discovery pin guides to the nearest unexplored discovery point")

	IsShiftKeyDown = origShift
	C_Map.GetPlayerMapPosition = origPos
	nsM.Core.clearWaypoint(true)
end)();

-- Scenario 28: Cross-zone active quests (e.g. Feralas's Testing the Vessel & STV's Whiskey Slim's Lost Grog with work in The Hinterlands)
(function()
	local nsX = newSession({ lang = "tr" })
	nsX.UI.openMenu("quests")
	local menuX = NavigatorForeverMenuFrame

	local origMapInfo = C_Map.GetMapInfo
	local origGetInfo = C_QuestLog.GetInfo
	local origNumEntries = C_QuestLog.GetNumQuestLogEntries
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origIsComplete = C_QuestLog.IsComplete
	local origQuestsOnMap = C_QuestLog.GetQuestsOnMap
	local origSuperTrack = _G.C_SuperTrack
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origQueryNPC = mockQuestieMods.QuestieDB.QueryNPCSingle
	local origDoable = mockQuestieMods.QuestieDB.IsDoableVerbose
	local origUiByArea = mockQuestieMods.ZoneDB.GetUiMapIdByAreaId
	local origAreaByUi = mockQuestieMods.ZoneDB.GetAreaIdByUiMapId

	local mockLog = {
		{ isHeader = true, title = "The Hinterlands" },
		{ isHeader = false, questID = 2995, title = "Summoning Shadra", level = 55 },
		{ isHeader = true, title = "Feralas" },
		{ isHeader = false, questID = 3123, title = "Testing the Vessel", level = 47 },
		{ isHeader = true, title = "Stranglethorn Vale" },
		{ isHeader = false, questID = 580, title = "Whiskey Slim's Lost Grog", level = 50 },
		{ isHeader = true, title = "Mage" },
		{ isHeader = false, questID = 1951, title = "Rituals of Power", level = 40 },
	}
	local onLogSet = { [2995] = true, [3123] = true, [580] = true, [1951] = true }
	local completeSet = {}
	local mockSuperQ = 580

	_G.C_SuperTrack = {
		GetSuperTrackedQuestID = function() return mockSuperQ end,
		SetSuperTrackedQuestID = function(q) mockSuperQ = q or 0 end,
		SetSuperTrackedUserWaypoint = function() end,
	}
	C_QuestLog.GetNumQuestLogEntries = function() return #mockLog end
	C_QuestLog.GetInfo = function(idx) return mockLog[idx] end
	C_QuestLog.IsOnQuest = function(qid) return onLogSet[qid] == true end
	C_QuestLog.IsComplete = function(qid) return completeSet[qid] == true end
	-- Blizzard native map blobs on The Hinterlands (1425): includes Whiskey Slim's Lost Grog (580) & Mage quest (1951)
	C_QuestLog.GetQuestsOnMap = function(mid)
		if mid == 1425 then
			return { { questID = 2995 }, { questID = 580 }, { questID = 1951 } }
		end
		return {}
	end

	C_Map.GetMapInfo = function(mid)
		local extra = {
			[1415] = { mapID = 1415, name = "Eastern Kingdoms", parentMapID = 947 },
			[1425] = { mapID = 1425, name = "The Hinterlands", parentMapID = 1415 },
			[1434] = { mapID = 1434, name = "Stranglethorn Vale", parentMapID = 1415 },
			[1444] = { mapID = 1444, name = "Feralas", parentMapID = 1414 },
		}
		if extra[mid] then return extra[mid] end
		return origMapInfo(mid)
	end
	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = function(self, mid)
		if mid == 1425 then return 47 end
		if mid == 1434 then return 33 end
		if mid == 1444 then return 357 end
		return origAreaByUi(self, mid)
	end
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = function(self, aid)
		if aid == 47 then return 1425 end
		if aid == 33 then return 1434 end
		if aid == 357 then return 1444 end
		return origUiByArea(self, aid)
	end

	-- The Hinterlands (47) only owns quest 2995 (+ 1 available quest 2996); 3123 belongs to Feralas (357), 580 to STV (33)
	mockQuestieMods.QuestieJourney.zoneMap[47] = { [2995] = true, [2996] = true }
	mockQuestieMods.QuestieJourney.zoneMap[357] = { [3123] = true }
	mockQuestieMods.QuestieJourney.zoneMap[33] = { [580] = true }
	mockQuestieMods.QuestieJourney.zoneMap[-161] = { [1951] = true }
	for _, qid in ipairs({ 2995, 2996, 3123, 580, 1951 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = true
	end

	local DS28 = mockQuestieMods.QuestieDB.DoableStates
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
		local zmap = { [2995] = 47, [2996] = 47, [3123] = 357, [580] = 33, [1951] = -161 }
		local nmap = {
			[2995] = "Summoning Shadra", [2996] = "Troll Necklace Bounty",
			[3123] = "Testing the Vessel", [580] = "Whiskey Slim's Lost Grog", [1951] = "Rituals of Power",
		}
		if field == "zoneOrSort" and zmap[qid] then return zmap[qid] end
		if field == "name" and nmap[qid] then return nmap[qid] end
		if field == "questLevel" then
			local lm = { [2995] = 55, [2996] = 45, [3123] = 47, [580] = 50, [1951] = 40 }
			if lm[qid] then return lm[qid] end
		end
		-- Testing the Vessel (3123): objective Wildkin NPC 2927 spawns in The Hinterlands (area 47), turn-in NPC 7764 in Feralas (357)
		if qid == 3123 and field == "objectives" then
			return { { { 2927, "Wildkin Muisek" } } }
		end
		if qid == 3123 and field == "finishedBy" then
			return { { 7764 } }
		end
		return origQueryQ(qid, field)
	end
	mockQuestieMods.QuestieDB.QueryNPCSingle = function(nid, field)
		if nid == 2927 and field == "spawns" then return { [47] = { { 36.4, 56.9 } } } end
		if nid == 7764 and field == "spawns" then return { [357] = { { 74.4, 43.4 } } } end
		return origQueryNPC(nid, field)
	end
	mockQuestieMods.QuestieDB.IsDoableVerbose = function(qid, ...)
		if qid == 2996 then return true, nil, DS28.AVAILABLE end
		return origDoable(qid, ...)
	end

	nsX.Core.clearQuestCache(true)
	WorldMapFrame:Hide()
	WorldMapFrame:SetMapID(1425) -- The Hinterlands
	WorldMapFrame:Show()
	runTimers(5)

	local sum = nsX.Core.getZoneQuestSummary(1425)
	expect(sum ~= nil and sum.total == 2,
		"Cross-zone active quests do not inflate The Hinterlands' own total quest count (total=" .. tostring(sum and sum.total) .. ")")

	local rowsByQid, hasDetachedFocusCard, mageRegularCount = {}, false, 0
	for _, ch in ipairs(menuX._listHolder._children) do
		if ch:IsShown() and ch._item then
			if ch._item.kind == "focusedQuest" then
				hasDetachedFocusCard = true
			elseif ch._item.kind == "quest" and ch._item.quest then
				rowsByQid[ch._item.quest.id] = ch
				if ch._item.quest.id == 1951 and not ch._item.quest.specialCat then
					mageRegularCount = mageRegularCount + 1
				end
			end
		end
	end
	expect(rowsByQid[2995] ~= nil and rowsByQid[3123] ~= nil and rowsByQid[580] ~= nil,
		"The Hinterlands Active tab shows native (2995) AND cross-zone active quests Testing the Vessel (3123) and Whiskey Slim's Lost Grog (580)")
	expect((rowsByQid[3123]._item.sub or ""):find("Feralas", 1, true) ~= nil
		and (rowsByQid[580]._item.sub or ""):find("Stranglethorn Vale", 1, true) ~= nil,
		"Cross-zone active quest rows show their Quest Log origin zone (Feralas / Stranglethorn Vale) in subtitle")
	expect(not hasDetachedFocusCard,
		"Focused cross-zone quest (Whiskey Slim's Lost Grog) highlights in-place on The Hinterlands instead of duplicating as a detached focus card")
	expect(mageRegularCount == 0,
		"Special category quest (Mage 1951) from GetQuestsOnMap is not duplicated outside its collapsible Mage category")

	-- Maps of neighbouring zones overlap (the Noxious Lair of Tanaris falls in the corner of Un'Goro Crater's map), so the
	-- game also counts a quest on the map next door. Here Feralas's map overlaps the right end of The Hinterlands' map:
	-- Northspring Feathers (9101, Feralas) is drawn at 0.9 and is not work here; Far Samples (9102) is drawn at 0.4, off
	-- the only place Questie knows for it, so the game's word counts.
	do
		local oldLog, oldQuestsOnMap, oldQ = mockLog, C_QuestLog.GetQuestsOnMap, mockQuestieMods.QuestieDB.QueryQuestSingle
		local oldToWorld, oldFromWorld, oldVector = C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D
		mockLog = { { isHeader = true, title = "Feralas" },
			{ isHeader = false, questID = 9101, title = "Northspring Feathers", level = 47 },
			{ isHeader = false, questID = 9102, title = "Far Samples", level = 47 } }
		onLogSet[9101], onLogSet[9102] = true, true
		mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
			if qid == 9101 or qid == 9102 then
				if field == "zoneOrSort" then return 357 end
				if field == "objectives" then return { { { 7764, "Feralas target" } } } end
				if field == "name" then return qid == 9101 and "Northspring Feathers" or "Far Samples" end
				if field == "questLevel" then return 47 end
				return nil
			end
			return oldQ(qid, field)
		end
		C_QuestLog.GetQuestsOnMap = function(mid)
			if mid == 1425 then return { { questID = 9101, x = 0.9, y = 0.5 }, { questID = 9102, x = 0.4, y = 0.5 } } end
			return {}
		end
		CreateVector2D = function(x, y) return { x = x, y = y } end
		C_Map.GetWorldPosFromMapPos = function(mid, pos) return 0, { x = pos.x, y = pos.y } end
		C_Map.GetMapPosFromWorldPos = function(continent, world, mid)
			if mid == 1444 then return mid, { x = world.x - 0.8, y = world.y } end
			return mid, { x = world.x, y = world.y }
		end

		local function listed()
			nsX.Core.clearQuestCache(true)
			local found = {}
			local s = nsX.Core.getZoneQuestSummary(1425)
			for _, q in ipairs(s and s.missing or {}) do found[q.id] = true end
			return found
		end
		local found = listed()
		expect(not found[9101], "A quest whose spot is in the neighbouring zone is not listed on the map that overlaps it")
		expect(found[9102], "A quest the game places on this map, away from the zones Questie knows, stays listed")
		C_Map.GetWorldPosFromMapPos = nil
		expect(not listed()[9101], "Without world positions, Questie's zones decide")

		mockLog, C_QuestLog.GetQuestsOnMap, mockQuestieMods.QuestieDB.QueryQuestSingle = oldLog, oldQuestsOnMap, oldQ
		C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D = oldToWorld, oldFromWorld, oldVector
		onLogSet[9101], onLogSet[9102] = nil, nil
		nsX.Core.clearQuestCache(true)
		nsX.Core.getZoneQuestSummary(1425) -- the continent list below reads this zone's cached summary
	end

	-- On Eastern Kingdoms continent map (1415), The Hinterlands (1425) includes cross-zone Testing the Vessel (3123)!
	WorldMapFrame:SetMapID(1415)
	runTimers(10)
	local hintRow = nil
	for _, ch in ipairs(menuX._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "zone" and ch._item.zoneID == 1425 then
			hintRow = ch
			break
		end
	end
	expect(hintRow ~= nil and hintRow._item.activeCount == 3,
		"Eastern Kingdoms continent list counts native and cross-zone active quests (3) for The Hinterlands (got=" .. tostring(hintRow and hintRow._item.activeCount) .. ")")

	-- Once Testing the Vessel (3123) is COMPLETE (turn-in is in Feralas, not The Hinterlands),
	-- a normal QUEST_LOG_UPDATE invalidates the cache and removes it from The Hinterlands cleanly
	completeSet[3123] = true
	fire("QUEST_LOG_UPDATE")
	WorldMapFrame:SetMapID(1425)
	runTimers(5)
	local stillOnHinterlands = false
	for _, ch in ipairs(menuX._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" and ch._item.quest and ch._item.quest.id == 3123 then
			stillOnHinterlands = true
		end
	end
	expect(not stillOnHinterlands,
		"Once Testing the Vessel is Complete (turn-in in Feralas), QUEST_LOG_UPDATE removes it from The Hinterlands")

	-- Restore mocks cleanly
	C_Map.GetMapInfo = origMapInfo
	C_QuestLog.GetInfo = origGetInfo
	C_QuestLog.GetNumQuestLogEntries = origNumEntries
	C_QuestLog.IsOnQuest = origIsOnQuest
	C_QuestLog.IsComplete = origIsComplete
	C_QuestLog.GetQuestsOnMap = origQuestsOnMap
	_G.C_SuperTrack = origSuperTrack
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.QuestieDB.QueryNPCSingle = origQueryNPC
	mockQuestieMods.QuestieDB.IsDoableVerbose = origDoable
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = origUiByArea
	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = origAreaByUi
	mockQuestieMods.QuestieJourney.zoneMap[47] = nil
	mockQuestieMods.QuestieJourney.zoneMap[357] = nil
	mockQuestieMods.QuestieJourney.zoneMap[33] = nil
	mockQuestieMods.QuestieJourney.zoneMap[-161] = nil
	for _, qid in ipairs({ 2995, 2996, 3123, 580, 1951 }) do
		mockQuestieMods.QuestieDB.QuestPointers[qid] = nil
	end
	nsX.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)()

-- A target on another map of the same continent: the compass points to it through world positions, with the distance
;(function()
	local s = newSession({ lang = "tr" })
	s.ROADS = {} -- this world is made up: no roads, straight lines
	local oldWorld, oldVector = C_Map.GetWorldPosFromMapPos, CreateVector2D
	local oldMap, oldX, oldY = playerMapID, playerX, playerY
	CreateVector2D = function(x, y) return { x = x, y = y } end
	-- Map 1444 lies 3000 yd north of map 1454, both 1000 yd wide. World x grows north and y west; map x east and map y south
	local origin = { [1454] = { 0, 0 }, [1444] = { 3000, 0 } }
	local otherContinent = nil
	C_Map.GetWorldPosFromMapPos = function(mapID, pos)
		local o = origin[mapID]
		if not o then return nil end
		return mapID == otherContinent and 2 or 1, CreateVector2D(o[1] - pos.y * 1000, o[2] - pos.x * 1000)
	end
	playerMapID, playerX, playerY = 1454, 0.5, 0.5

	local rel, yd = s.Core.getCrossMapHeading(1454, 0.5, 0.5, 1444, 0.5, 0.5, 0)
	expect(rel and math.abs(rel) < 0.01 and yd == 3000, "A spot 3000 yd north on the next map is straight ahead, 3000 yd away")
	rel = s.Core.getCrossMapHeading(1454, 0.5, 0.5, 1444, 0.5, 0.5, math.pi / 2)
	expect(rel and math.abs(rel + math.pi / 2) < 0.01, "Facing west, that spot is on the right")
	rel = s.Core.getCrossMapHeading(1454, 0.5, 0.5, 1444, 0.8, 3.5, 0)
	expect(rel and math.abs(rel + math.pi / 2) < 0.01, "A spot due east is on the right when facing north")
	rel = s.Core.getCrossMapHeading(1454, 0.5, 0.5, 1444, 0.2, 3.5, 0)
	expect(rel and math.abs(rel - math.pi / 2) < 0.01, "A spot due west is on the left when facing north")

	s.Core.setWaypoint(1444, 0.5, 0.5, "Kuzeydeki", nil, true)
	runTimers()
	local hud = NavigatorForeverTrackerHUD
	hud._OnUpdate(hud, 0.1)
	expect(hud:IsShown() and (hud._sub._text or ""):find("2.7 km", 1, true) ~= nil
		and hud._detail:IsShown() and (hud._detail._text or ""):find("Zone 1444 (50.0, 50.0)", 1, true) ~= nil,
		"The compass gives the distance to a target in another zone and names that zone")

	otherContinent = 1444
	hud._OnUpdate(hud, 0.1)
	expect(hud:IsShown() and (hud._sub._text or ""):find("Zone 1444", 1, true) ~= nil and not hud._detail:IsShown(),
		"On another continent the compass names the target's zone instead of pointing")

	s.Core.clearWaypoint(true)
	C_Map.GetWorldPosFromMapPos, CreateVector2D = oldWorld, oldVector
	playerMapID, playerX, playerY = oldMap, oldX, oldY
	runTimers()
end)()

-- The game's map pin and a loading screen: the pin comes back at login, but never replaces a target chosen since
;(function()
	local s = newSession({ lang = "tr" })
	local oldPin = blizzWaypoint
	blizzWaypoint = UiMapPoint.CreateFromCoordinates(1444, 0.5, 0.5)
	fire("PLAYER_ENTERING_WORLD", false, true)
	expect(s.activeTarget and s.activeTarget.mapID == 1444, "The game's map pin is followed again after a /reload")
	s.Core.setWaypoint(1425, 0.3, 0.3, "Gorev", nil, true)
	fire("PLAYER_ENTERING_WORLD", false, false)
	runTimers()
	expect(s.activeTarget and s.activeTarget.mapID == 1425, "An old map pin does not replace the target at a loading screen")
	blizzWaypoint = oldPin
	s.Core.clearWaypoint(true)
	runTimers()
end)()

-- Travel advice for a far target: flight masters of the player's side, the Hearthstone, the flight points a character
-- knows, a zeppelin to the other continent, the compass and chat
;(function()
	local old = {
		world = C_Map.GetWorldPosFromMapPos, mapPos = C_Map.GetMapPosFromWorldPos, vector = CreateVector2D,
		taxi = C_TaxiMap, item = C_Item, container = C_Container, bind = GetBindLocation, faction = UnitFactionGroup,
		level = UnitLevel, name = UnitName, realm = GetRealmName, map = playerMapID, x = playerX, y = playerY,
	}
	CreateVector2D = function(x, y) return { x = x, y = y } end
	-- Each map: continent, the world spot of its top left corner and its size in yards (world x grows north, y west)
	local maps = {
		[1414] = { 1, 10000, 10000, 20000 }, [1454] = { 1, 3000, 2000, 1000 }, [1444] = { 1, -5000, 6000, 1000 },
		[1411] = { 1, 2700, 1400, 1000 }, [1434] = { 2, 0, 0, 1000 },
	}
	C_Map.GetWorldPosFromMapPos = function(mapID, pos)
		local m = maps[mapID]
		if not m then return nil end
		return m[1], CreateVector2D(m[2] - pos.y * m[4], m[3] - pos.x * m[4])
	end
	C_Map.GetMapPosFromWorldPos = function(c, pos, mapID)
		local m = maps[mapID]
		if not m or m[1] ~= c then return nil end
		return mapID, CreateVector2D((m[3] - pos.y) / m[4], (m[2] - pos.x) / m[4])
	end
	-- Flight points on the Kalimdor map: plain { x, y } positions, as WoW Forever returns them
	local function node(id, name, faction, wx, wy)
		return { nodeID = id, name = name, faction = faction, position = { x = (10000 - wy) / 20000, y = (10000 - wx) / 20000 } }
	end
	local kalimdor = {
		node(23, "Orgrimmar, Durotar", 1, 2400, 1500),
		node(42, "Camp Mojache, Feralas", 1, -5400, 5500),
		node(41, "Feathermoon, Feralas", 2, -5490, 5500),
		node(25, "Crossroads, The Barrens", 1, -1000, 3000),
		node(35, "Moyen de transport, Orgrimmar", 0, 2499, 1500),
	}
	local nodeState = nil
	C_TaxiMap = {
		GetTaxiNodesForMap = function(mapID) return mapID == 1414 and kalimdor or {} end,
		GetAllTaxiNodes = function(mapID)
			if mapID ~= 1414 then return {} end
			local out = {}
			for i = 1, #kalimdor do
				out[i] = { nodeID = kalimdor[i].nodeID, name = kalimdor[i].name, state = nodeState[kalimdor[i].nodeID] or 2 }
			end
			return out
		end,
	}
	local stones, hearthWait, bind = 0, 0, nil
	local runes, class = 0, "WARRIOR"
	local oldClass, oldBook = UnitClass, C_SpellBook
	UnitClass = function() return class, class end
	C_SpellBook = setmetatable({ IsSpellKnown = function(id) return id == 3566 end }, { __index = oldBook })
	C_Item = { GetItemCount = function(id) return id == 6948 and stones or id == 17031 and runes or 0 end }
	C_Container = { GetItemCooldown = function(id)
		if hearthWait > 0 then return clock - 10, hearthWait + 10, 1 end
		return 0, 0, 1
	end }
	GetBindLocation = function() return bind end
	UnitFactionGroup = function() return "Horde" end
	UnitLevel = function() return 30 end
	UnitName = function() return "Tester" end
	GetRealmName = function() return "Sim" end

	local s = newSession({ lang = "tr" })
	s.ROADS = {} -- this world is made up: no roads, straight lines
	local T = s.Travel
	playerMapID, playerX, playerY = 1454, 0.5, 0.5 -- world (2500, 1500), 100 yd south of the Orgrimmar flight master

	local function plan(mapID, nx, ny)
		T.invalidate()
		return T.getAdvice({ mapID = mapID, nx = nx, ny = ny, label = "Hedef" })
	end
	local function chatCount(text)
		local n = 0
		for _, m in ipairs(chatLog) do if m:find(text, 1, true) then n = n + 1 end end
		return n
	end

	local function hasFlight(adv)
		for i = 1, #(adv and adv.legs or {}) do
			if adv.legs[i].mode == "fly" then return true end
		end
		return false
	end

	-- 8900 yd away in Feralas, and no flight master opened yet: no flight is made up, the player is sent to the zone
	UnitGUID = function() return "Player-1-00000009" end
	local a = plan(1444, 0.5, 0.5)
	expect(a and not a.stop and not hasFlight(a) and a.text == "Bölgeye git: Zone 1444",
		"A character whose open flight masters are unknown is sent to the target's zone, on no flight")
	expect(chatCount("bölgeye git: Zone 1444") == 1 and chatCount("en yakini: Orgrimmar") == 1 and chatCount("kusçusu açik degil") == 0,
		"Chat asks to talk to the nearest flight master once, and does not claim that one is closed")
	plan(1444, 0.5, 0.5)
	expect(chatCount("en yakini: Orgrimmar") == 1, "It asks once for a target")
	local grey = T.iconFor(a.iconPt)
	expect(grey.atlas == "TaxiNode_Undiscovered" and grey.file:find("UI-Taxi-Icon-Gray", 1, true),
		"The walk to the zone has the game's grey flight master icon")
	s.Core.setWaypoint(1444, 0.5, 0.5, "Hedef", nil, true)
	runTimers()
	T.invalidate()
	NavigatorForeverTrackerHUD._OnUpdate(NavigatorForeverTrackerHUD, 0.1)
	expect((NavigatorForeverTrackerHUD._detail._text or ""):find("Bölgeye git: Zone 1444", 1, true) ~= nil
		and (NavigatorForeverTrackerHUD._sub._text or ""):find("km", 1, true) ~= nil,
		"The compass points to the target and says to go to its zone")
	s.Core.clearWaypoint(true)

	-- Every flight master of the side open: fly from Orgrimmar to Camp Mojache, not to the Alliance's Feathermoon
	nodeState = { [23] = 0, [42] = 1, [25] = 1 }
	fire("TAXIMAP_OPENED")
	chatLog = {}
	a = plan(1444, 0.5, 0.5)
	expect(a and a.stop and a.stop.label == "Orgrimmar" and a.text:find("Orgrimmar > Camp Mojache", 1, true) ~= nil,
		"A far target on the same continent: fly from the nearest flight master of the player's side")
	expect(a and a.total < a.direct * 0.5 and a.route:find("Camp Mojache", 1, true) ~= nil and not a.route:find("Feathermoon", 1, true),
		"The flight is much quicker than walking and the opposite side's flight point is left out")
	expect(a and not a.route:find("Moyen", 1, true), "The zeppelin towers the game lists among flight points are no flight, in any language")
	expect(chatCount("Yol tarifi") == 1, "The route is told once in chat")
	plan(1444, 0.5, 0.5)
	expect(chatCount("Yol tarifi") == 1, "The same route is not told again")

	-- The compass heads for the flight master first and names the flight
	s.Core.setWaypoint(1444, 0.5, 0.5, "Hedef", nil, true)
	runTimers()
	T.invalidate()
	local hud = NavigatorForeverTrackerHUD
	hud._OnUpdate(hud, 0.1)
	expect(hud:IsShown() and (hud._sub._text or ""):find("91 m", 1, true) ~= nil
		and hud._detail:IsShown() and (hud._detail._text or ""):find("Orgrimmar > Camp Mojache", 1, true) ~= nil,
		"The compass gives the distance to the flight master and the flight to take")
	expect((hud._detail._text or ""):sub(1, 2) == "|T" and (hud._detail._text or ""):find("UI-Taxi-Icon-Red", 1, true) ~= nil,
		"The flight's line starts with the Horde flight master icon")
	local fIcon = T.iconFor(a.stop)
	expect(fIcon.atlas == "TaxiNode_Horde" and fIcon.file:find("UI-Taxi-Icon-Red", 1, true),
		"A Horde flight master's map icon is the game's Horde flight icon")

	-- A near target needs no advice
	expect(plan(1454, 0.5, 0.1) == nil, "A target 400 yd away gets no advice")

	-- The Hearthstone bound at Camp Mojache beats the flight; on a long cooldown it is left out
	stones, bind = 1, "Camp Mojache"
	a = plan(1444, 0.5, 0.5)
	expect(a and not a.stop and a.legs[1].mode == "hearth" and a.text:find("Hearthstone: Camp Mojache", 1, true) ~= nil,
		"A Hearthstone bound near the target is the first step")
	hearthWait = 60
	a = plan(1444, 0.5, 0.5)
	expect(a and a.legs[2] and a.legs[2].mode == "fly", "A Hearthstone on cooldown is not advised, even for a minute")
	local oldCooldown = C_Container.GetItemCooldown
	C_Container.GetItemCooldown = nil
	a = plan(1444, 0.5, 0.5)
	expect(a and a.legs[2] and a.legs[2].mode == "fly", "A Hearthstone whose cooldown cannot be read stays on the last one read")
	C_Container.GetItemCooldown = oldCooldown
	hearthWait, bind = 0, "The Crossroads"
	a = plan(1414, 0.35, 0.55)
	expect(a and a.legs[1].mode == "hearth", "An inn at The Crossroads is found by the flight master of Crossroads")
	stones, bind = 0, nil

	-- Teleports are for Mages only
	local function hasTeleport(adv)
		for i = 1, #(adv and adv.legs or {}) do
			if adv.legs[i].mode == "teleport" then return true end
		end
		return false
	end
	local oldMapPos = C_Map.GetWorldPosFromMapPos
	C_Map.GetWorldPosFromMapPos = function(mapID, v)
		if mapID == 1456 then return oldMapPos(1444, v) end
		return oldMapPos(mapID, v)
	end
	runes = 1
	expect(not hasTeleport(plan(1444, 0.5, 0.5)), "A character who is not a Mage is never told to teleport")
	class = "MAGE"
	a = plan(1444, 0.5, 0.5)
	expect(hasTeleport(a), "A Mage with a rune is told to teleport")
	-- Same walkable zone: never advise Teleport or Hearthstone just to loop back via flight
	local savedPMap, savedPX, savedPY = playerMapID, playerX, playerY
	playerMapID, playerX, playerY = 1444, 0.0, 0.0 -- far corner of the same zone (>2000 yd from 0.5, 0.5)
	stones, bind = 1, "Camp Mojache"
	local sameZoneAdv = plan(1444, 0.5, 0.5)
	expect(sameZoneAdv == nil, "Same walkable zone never advises Mage Teleport or Hearthstone (walks directly on map)")
	stones, bind = 0, nil
	playerMapID, playerX, playerY = savedPMap, savedPX, savedPY
	runes = 0
	expect(not hasTeleport(plan(1444, 0.5, 0.5)), "A Mage without a rune is not told to teleport")
	C_Map.GetWorldPosFromMapPos = oldMapPos

	-- The flight master window tells which flight points this character knows: Camp Mojache is not one of them
	nodeState = { [23] = 0 }
	UnitGUID = function() return "Player-1-00000001" end
	fire("TAXIMAP_OPENED")
	a = plan(1444, 0.5, 0.5)
	expect(s.db.travel["Player-1-00000001"].taxiMaps[1414] and a and not hasFlight(a) and a.text == "Bölgeye git: Zone 1444",
		"A character who knows only this flight master is sent on no flight; the record is kept under the character's GUID")
	expect(a.route:find("kuşçusu açık değil: Camp Mojache", 1, true) ~= nil and not a.unread,
		"The route names the closed flight master of the zone")
	-- The target on the continent's map: the zone is the one drawn at that spot
	local oldInfo, oldAt = C_Map.GetMapInfo, C_Map.GetMapInfoAtPosition
	C_Map.GetMapInfo = function(id)
		if id == 1414 then return { mapID = 1414, name = "Kalimdor", mapType = 2 } end
		return oldInfo(id)
	end
	C_Map.GetMapInfoAtPosition = function() return { mapID = 1444 } end
	a = plan(1414, 0.225, 0.775)
	expect(a and a.text == "Bölgeye git: Zone 1444", "A target on the continent's map is in the zone drawn there")
	C_Map.GetMapInfo, C_Map.GetMapInfoAtPosition = oldInfo, oldAt
	-- Inside the zone there is nowhere to send the player, and a new flight path is open at once
	playerMapID, playerX, playerY = 1444, 0, 0
	expect(plan(1444, 0.9, 0.9) == nil, "In the target's zone nobody is told to go there")
	local rec, oldNewPath = s.db.travel["Player-1-00000001"], ERR_NEWTAXIPATH
	ERR_NEWTAXIPATH = "New flight path discovered!"
	fire("UI_INFO_MESSAGE", 281, ERR_NEWTAXIPATH)
	expect(not rec.taxi[42], "A new flight path far from a flight master opens none")
	playerX, playerY = 0.5, 0.45
	fire("UI_INFO_MESSAGE", 1, "Something else")
	expect(not rec.taxi[42], "Another message opens no flight master")
	fire("UI_INFO_MESSAGE", 281, ERR_NEWTAXIPATH)
	ERR_NEWTAXIPATH = oldNewPath
	playerMapID, playerX, playerY = 1454, 0.5, 0.5
	a = plan(1444, 0.5, 0.5)
	expect(rec.taxi[42] and a and a.text:find("Orgrimmar > Camp Mojache", 1, true) ~= nil,
		"A flight path the character discovers is used from then on")
	UnitGUID = nil
	nodeState = { [23] = 0, [25] = 1 }
	fire("TAXIMAP_OPENED")
	expect(s.db.travel["Tester-Sim"] and s.db.travel["Tester-Sim"].taxi[25] and not s.db.travel["Tester-Sim"].taxi[42],
		"The flight points a character knows are saved when the flight master window opens")
	a = plan(1444, 0.5, 0.5)
	expect(a and a.text:find("Orgrimmar > Crossroads", 1, true) ~= nil, "Only known flight points are used once they are known")
	expect(a and #a.steps == 2 and a.steps[2].mode == "zone" and a.steps[2].name == "Git: Zone 1444"
		and a.route:find("kuşçusu açık değil: Camp Mojache", 1, true) ~= nil,
		"After the last open flight master the next step is to go to the zone")

	-- Zeppelins within a continent: Undercity to Grom'gol. Inside an instance nothing is advised
	maps[1420] = { 2, 20000, 0, 1000 }
	playerMapID, playerX, playerY = 1420, 0.6, 0.6
	a = plan(1434, 0.3, 0.35)
	expect(a and a.text:find("Undercity > Grom'gol", 1, true) ~= nil, "The Undercity zeppelin is advised within the Eastern Kingdoms")
	local oldInstance = IsInInstance
	IsInInstance = function() return true, "pvp" end
	expect(plan(1434, 0.3, 0.35) == nil, "No travel advice inside a battleground")
	IsInInstance = oldInstance
	maps[1420] = nil
	playerMapID, playerX, playerY = 1454, 0.5, 0.5

	-- Zephras Isle, a world of its own: each side leaves it, and comes to it, by its own skyboat
	maps[2521], maps[1416], maps[1412] = { 2991, 5000, 4000, 1000 }, { 2, 5000, 0, 1000 }, { 1, 0, 1000, 1000 }
	playerMapID, playerX, playerY = 2521, 0.43, 0.23
	a = plan(1444, 0.5, 0.5)
	expect(a and a.stop and a.stop.kind == "dock" and a.text:find("Zephras Isle > Thunder Bluff", 1, true) ~= nil,
		"A Horde player on Zephras Isle is sent to the skyboat to Thunder Bluff")
	local mx1, my1 = T.mapPos(a.stop, 2521)
	expect(mx1 and math.abs(mx1 - 0.578) < 0.001 and math.abs(my1 - 0.810) < 0.001, "The island's dock is placed on the island's map")
	UnitFactionGroup = function() return "Alliance", "Alliance" end
	a = plan(1434, 0.3, 0.35)
	expect(a and a.text:find("Zephras Isle > Dalaran", 1, true) ~= nil and a.steps[1].mode == "boat",
		"An Alliance player on Zephras Isle is sent to the skyboat to Dalaran")
	expect(plan(2521, 0.45, 0.25) == nil, "A near target on the island itself needs no advice")
	playerMapID, playerX, playerY = 1434, 0.3, 0.35
	a = plan(2521, 0.43, 0.23)
	expect(a and a.text:find("Dalaran > Zephras Isle", 1, true) ~= nil, "The way to the island goes over Dalaran's skyboat")
	expect(plan(1412, 0.3, 0.3) == nil, "An Alliance player is not sent over the island to Thunder Bluff")
	UnitFactionGroup = function() return "Horde" end
	maps[2521], maps[1416], maps[1412] = nil, nil, nil
	playerMapID, playerX, playerY = 1454, 0.5, 0.5

	-- Another continent: walk to the zeppelin tower, ride to Grom'gol
	a = plan(1434, 0.3, 0.35)
	expect(a and a.stop and a.stop.kind == "dock" and a.text:find("Orgrimmar > Grom'gol", 1, true) ~= nil,
		"A target on the other continent: take the zeppelin from the nearest tower")
	s.Core.setWaypoint(1434, 0.3, 0.35, "Uzak", nil, true)
	runTimers()
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	expect(hud:IsShown() and (hud._sub._text or ""):find("559 m", 1, true) ~= nil
		and (hud._detail._text or ""):find("Zeplin", 1, true) ~= nil,
		"On another continent the compass points to the zeppelin tower")
	-- The zeppelin is the goblin zeppelin of the game's credits: six tiles, shown just left of the compass line
	local oldTexture = C_Texture
	local known = { ["Vehicle-Air-Horde"] = true, ["FlightMasterFerry"] = true,
		["Ships_Dreadnaught-Map"] = true, ["Ships_GalleonA-Map"] = true }
	C_Texture = { GetAtlasInfo = function(name) return known[name] and { width = 32 } or nil end }
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	local pic = hud._detailPic or {}
	local tilesShown = #pic == 6
	for i = 1, #pic do
		tilesShown = tilesShown and pic[i]:IsShown() and pic[i]._tex == 131794 + i
	end
	expect((hud._detail._text or ""):sub(1, 6) == "Zeplin" and tilesShown,
		"The zeppelin's line shows the game's zeppelin picture beside it, not in the text")
	expect(pic[3] and pic[3]._tc and math.abs(pic[3]._tc[2] - 182 / 256) < 0.001,
		"The zeppelin picture's tiles are cut to the zeppelin")
	local zIcon = T.iconFor(a.stop)
	expect(zIcon.picture == T.ZEPPELIN and zIcon.atlas == "Vehicle-Air-Horde",
		"Zeppelin towers get the credits' zeppelin, with the airship when it cannot be drawn")

	-- Ships: the shipyard's ship of the player's side, else the flight map's ferry, else the flight master icon
	local hShip = T.iconFor({ kind = "dock", ride = "boat" })
	UnitFactionGroup = function() return "Alliance", "Alliance" end
	local aShip = T.iconFor({ kind = "dock", ride = "boat" })
	UnitFactionGroup = function() return "Horde", "Horde" end
	expect(hShip.atlas == "Ships_Dreadnaught-Map" and hShip.size > 1 and aShip.atlas == "Ships_GalleonA-Map",
		"A Horde player's ships are the dreadnaught, an Alliance player's the Alliance galleon")
	known["Ships_Dreadnaught-Map"] = nil
	local ferry = T.iconFor({ kind = "dock", ride = "boat" })
	C_Texture = nil
	local bare = T.iconFor({ kind = "dock", ride = "boat" })
	C_Texture = oldTexture
	expect(ferry.atlas == "FlightMasterFerry" and not ferry.size and bare.atlas == nil
		and bare.file:find("Tracking\\FlightMaster", 1, true) ~= nil,
		"Without the ship a pier gets the flight map's ferry, without that the flight master tracking icon")
	local hIcon = T.iconFor({ kind = "hearth" })
	expect(hIcon.file:find("INV_Misc_Rune_01", 1, true) and hIcon.round == true, "The Hearthstone's inn gets a round Hearthstone icon")
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	s.Core.setWaypoint(1454, 0.5, 0.1, "Yakin", nil, true)
	runTimers()
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	expect(not (hud._detailPic[1]):IsShown(), "The zeppelin picture goes away with the zeppelin advice")

	-- The steps in a row under the compass: from the Crossroads a flight to Orgrimmar, then the zeppelin
	local function stepRow()
		local out = {}
		for i = 1, #(hud._steps or {}) do
			local item = hud._steps[i]
			if item.text:IsShown() then out[#out + 1] = item.text._text end
		end
		return table.concat(out, " ")
	end
	expect(stepRow() == "", "A single step gets no row of its own")
	playerMapID, playerX, playerY = 1414, 0.35, 0.55
	s.Core.setWaypoint(1434, 0.3, 0.35, "Uzak", nil, true)
	runTimers()
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	local row = stepRow()
	expect(row:find("UI-Taxi-Icon-Red", 1, true) ~= nil and row:find("u  > Zeplin$") ~= nil,
		"The steps stand in a row under the compass: flight, then zeppelin")
	expect(hud._steps[2].texs[1]:IsShown() and not (hud._steps[1].texs[1] and hud._steps[1].texs[1]:IsShown()),
		"The zeppelin's step has the zeppelin picture")
	expect(hud._steps[1].text._textColor[1] > hud._steps[2].text._textColor[1], "The current step is brighter than the next")
	local oldTaxi = UnitOnTaxi
	UnitOnTaxi = function() return true end
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	expect(stepRow() == row, "The steps stay during the flight")
	UnitOnTaxi = oldTaxi
	playerMapID, playerX, playerY = 1454, 0.5, 0.5
	T.invalidate()
	hud._OnUpdate(hud, 0.1)
	expect(stepRow() == "" and not hud._steps[2].texs[1]:IsShown(), "After the flight only the zeppelin is left, without a row")

	-- The world map draws the route: its points are placed back on a map
	local mx, my = T.mapPos(a.legs[1].from, 1454)
	expect(mx and math.abs(mx - 0.5) < 0.001 and math.abs(my - 0.5) < 0.001, "A route point is placed back on the map")

	-- A flight is timed over the flight masters this character knows
	local estimate, asked, unknown = T.estimateFlightDuration, 0, 0
	T.estimateFlightDuration = function(from, to, open, ...)
		asked = asked + 1
		if not (open and open[from] and open[to]) then unknown = unknown + 1 end
		return estimate(from, to, open, ...)
	end
	T.plan({ mapID = 1444, nx = 0.5, ny = 0.5 })
	T.estimateFlightDuration = estimate
	expect(asked > 0 and unknown == 0, "The plan times a flight over the open flight masters only (" .. asked .. " asked, " .. unknown .. " without them)")

	-- The setting turns it off
	s.db.travelAdvice = false
	expect(plan(1444, 0.5, 0.5) == nil, "No advice when the setting is off")
	s.db.travelAdvice = true

	s.Core.clearWaypoint(true)
	C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D = old.world, old.mapPos, old.vector
	C_TaxiMap, C_Item, C_Container, GetBindLocation = old.taxi, old.item, old.container, old.bind
	UnitClass, C_SpellBook = oldClass, oldBook
	UnitFactionGroup, UnitLevel, UnitName, GetRealmName = old.faction, old.level, old.name, old.realm
	playerMapID, playerX, playerY = old.map, old.x, old.y
	runTimers()
end)();

-- The way on foot follows the roads: the real network of each client, with the real places of the maps. From Splintertree
-- Post in Ashenvale to Talonbranch Glade in Felwood the straight line crosses Hyjal; the road runs through the valley.
(function()
	local old = {
		build = GetBuildInfo, world = C_Map.GetWorldPosFromMapPos, mapPos = C_Map.GetMapPosFromWorldPos,
		vector = CreateVector2D, taxi = C_TaxiMap, map = playerMapID, x = playerX, y = playerY, shown = WorldMapFrame.mapID,
	}
	CreateVector2D = function(x, y) return { x = x, y = y } end
	-- Each map: continent, then its north, west, south and east edge in world yards
	local maps = {
		[1440] = { 1, 4672.9, 1700.0, 829.2, -4066.7 }, [1448] = { 1, 7133.3, 1641.7, 3300.0, -4108.3 },
		[1438] = { 1, 11831.2, 3814.6, 8437.5, -1277.1 }, [1439] = { 1, 8333.3, 2941.7, 3966.7, -3608.3 },
	}
	C_Map.GetWorldPosFromMapPos = function(mapID, pos)
		local m = maps[mapID]
		if not m then return nil end
		return m[1], CreateVector2D(m[2] - pos.y * (m[2] - m[4]), m[3] - pos.x * (m[3] - m[5]))
	end
	C_Map.GetMapPosFromWorldPos = function(c, pos, mapID)
		local m = maps[mapID]
		if not m or m[1] ~= c then return nil end
		return mapID, CreateVector2D((m[3] - pos.y) / (m[3] - m[5]), (m[2] - pos.x) / (m[2] - m[4]))
	end
	C_TaxiMap = nil
	local function spot(mapID, x, y) -- where a world spot lies on a map
		local m = maps[mapID]
		return (m[3] - y) / (m[3] - m[5]), (m[2] - x) / (m[2] - m[4])
	end
	local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
	local function offWay(pts, x, y) -- how far a spot is from the nearest point of a way, walked in steps of 10 yd
		local best = math.huge
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local n = math.max(1, math.ceil(dist(a.x, a.y, b.x, b.y) / 10))
			for k = 0, n do best = math.min(best, dist(x, y, a.x + (b.x - a.x) * k / n, a.y + (b.y - a.y) * k / n)) end
		end
		return best
	end

	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		local s = newSession({ lang = "tr" })
		local R, T = s.Roads, s.Travel
		expect(s.ROADS and s.ROADS[0] and s.ROADS[1] and (s.ROADS[2991] ~= nil) == (toc == 16001),
			name .. ": the road network of this client is loaded, Zephras Isle's only on WoW Forever")

		local from, to = { c = 1, x = 2305, y = -2520 }, { c = 1, x = 6204, y = -1951 }
		local line = dist(from.x, from.y, to.x, to.y)
		local way = R.way(from, to)
		expect(way and #way > 10 and way[1].x == from.x and way[1].y == from.y and way[#way].x == to.x and way[#way].y == to.y,
			name .. ": a way starts at the player and ends at the target")
		expect(way[1].rest > line * 1.5 and way[1].rest < line * 2, name .. ": the road to Talonbranch Glade is much longer than the straight line")
		expect(offWay(way, 5169, -748) < 100, name .. ": it runs through the valley of Felwood")
		expect(offWay(way, 4254, -2235) > 900, name .. ": it stays away from the middle of the straight line, in the mountains")
		local down = true
		for i = 1, #way - 1 do if way[i + 1].rest >= way[i].rest then down = false end end
		expect(down and way[#way].rest == 0, name .. ": the yards left fall all the way to the target")
		local yards = R.yards(from, to)
		expect(math.abs(yards - way[1].rest) < line * 0.05, name .. ": the length used to compare ways is the length of the way drawn")
		expect(R.yards(to, from) == yards, name .. ": the way back is as long")

		-- Following it: the point ahead is on the way, and the yards left shrink by what was walked
		local ax, ay, left, off = R.follow(way, from.x, from.y, 45)
		expect(offWay(way, ax, ay) < 10 and math.abs(left - way[1].rest) < 1 and off < 1, name .. ": at the start the whole way is left")
		local mid = way[math.floor(#way / 2)]
		ax, ay, left, off = R.follow(way, mid.x + 30, mid.y, 45)
		expect(offWay(way, ax, ay) < 10 and off <= 30 and math.abs(left - mid.rest) < 80, name .. ": halfway, beside the road, the point ahead is on the road")
		ax, ay, left = R.follow(way, to.x - 20, to.y, 45)
		expect(ax == to.x and ay == to.y and left < 45, name .. ": close to the end the point ahead is the target")

		-- Rut'theran Village is an island: nobody walks there. Near points and unknown worlds keep the straight line
		expect(R.way(from, { c = 1, x = 8643, y = 841 }) == nil and R.yards(from, { c = 1, x = 8643, y = 841 }) == nil,
			name .. ": no way on foot to an island")
		expect(R.way(from, { c = 0, x = 0, y = 0 }) == nil, name .. ": no way on foot to another continent")
		expect(#R.way(from, { c = 1, x = 2355, y = -2520 }) == 2, name .. ": 50 yd away the way is the straight line")
		expect(R.yards({ c = 7, x = 0, y = 0 }, { c = 7, x = 300, y = 400 }) == 500, name .. ": in a world without roads the straight line counts")

		-- The compass: it points along the road, with the yards along it
		playerMapID = 1440
		playerX, playerY = spot(1440, from.x, from.y)
		local tx, ty = spot(1448, to.x, to.y)
		s.Core.setWaypoint(1448, tx, ty, "Talonbranch", nil, true)
		runTimers()
		local hud = NavigatorForeverTrackerHUD
		hud._OnUpdate(hud, 0.1)
		local target = s.activeTarget
		expect(T.getAdvice(target) == nil and #T.getLegs(target) == 1 and #T.getLegs(target)[1].path > 10,
			name .. ": without a quicker way there is no advice, but a road")
		local rel, yd = T.roadHeading(target, 0)
		local px, py = R.follow(T.getLegs(target)[1].path, from.x, from.y, 45)
		expect(rel and math.abs(rel - s.Explore.worldAngle(px - from.x, py - from.y, 0)) < 0.01 and math.abs(yd - way[1].rest) < 5,
			name .. ": the arrow's angle is the one to the road ahead")
		expect((hud._sub._text or ""):find(s.Explore.formatDistance(yd, true), 1, true) ~= nil, name .. ": the compass shows the yards along the road")

		-- The map: gold dots along the road on both zones' maps, none on the straight line
		for _, mapID in ipairs({ 1440, 1448 }) do
			WorldMapFrame:SetMapID(mapID)
			if not WorldMapFrame:IsShown() then WorldMapFrame:Show() end
			mapExplPin:RefreshOverlays(true)
			runTimers()
			local m, count, worst = maps[mapID], 0, 0
			for _, fr in ipairs(frames) do
				local at = fr._at
				if fr._shown and fr._rgb and at and at[1] == "CENTER" and type(at[2]) == "table" and type(at[4]) == "number"
					and fr._rgb[1] == 1 and fr._rgb[3] < 0.3 and at[3] == "TOPLEFT" then
					count = count + 1
					local cw, ch = at[2]._w or 1002, at[2]._h or 668
					worst = math.max(worst, offWay(way, m[2] + at[5] / ch * (m[2] - m[4]), m[3] - at[4] / cw * (m[3] - m[5])))
				end
			end
			expect(count > 10 and worst < 25, name .. ": map " .. mapID .. " shows the road as dots (" .. count .. ")")
		end

		-- The minimap: the same way as dots on the ground around the player (90 pixels are 180 yd)
		local overlay = NavigatorForeverMinimapOverlay
		local function miniDots(wx, wy) -- each dot: its place on the minimap, and in the world when north is up
			overlay._OnUpdate(overlay, 0.06)
			local out = {}
			for _, t in ipairs(overlay._textures) do
				if t._shown and t._at and t._at[1] == "CENTER" then
					out[#out + 1] = { ox = t._at[4], oy = t._at[5], x = wx + t._at[5] * 2, y = wy - t._at[4] * 2 }
				end
			end
			return out
		end
		local path = T.getLegs(target)[1].path
		local dots = miniDots(from.x, from.y)
		local worst, nearest, edge = 0, math.huge, 0
		for _, d in ipairs(dots) do
			worst = math.max(worst, offWay(path, d.x, d.y))
			nearest = math.min(nearest, math.sqrt(d.ox ^ 2 + d.oy ^ 2))
			edge = math.max(edge, math.abs(d.ox), math.abs(d.oy))
		end
		expect(#dots >= 4 and worst < 6 and edge <= 85, name .. ": the minimap shows the road as dots (" .. #dots .. ")")
		expect(nearest >= 10, name .. ": no dot covers the player's arrow on the minimap")

		-- 70 yd further along the road: the dots stand still on the ground, and those passed are gone
		local wx, wy = R.follow(path, from.x, from.y, 70)
		playerX, playerY = spot(1440, wx, wy)
		local moved, still, ahead = miniDots(wx, wy), true, true
		local _, _, leftNow = R.follow(path, wx, wy, 0)
		for _, d in ipairs(moved) do
			local _, _, l, o = R.follow(path, d.x, d.y, 0)
			if l - o > leftNow + 1 then ahead = false end
			if math.max(math.abs(d.x - from.x), math.abs(d.y - from.y)) < 160 then
				local known = false
				for _, e in ipairs(dots) do if dist(d.x, d.y, e.x, e.y) < 1 then known = true end end
				if not known then still = false end
			end
		end
		expect(#moved >= 4 and still, name .. ": the minimap's dots stand still while the player walks")
		expect(ahead, name .. ": the minimap shows no dot behind the player")

		-- A minimap that turns with the player, and a round one
		local oldFacing = GetPlayerFacing
		GetPlayerFacing = function() return math.pi / 2 end
		mockMiniRotate = true
		local turned, same = miniDots(wx, wy), 0
		for _, d in ipairs(turned) do
			for _, e in ipairs(moved) do
				if math.abs(d.ox - e.oy) < 0.1 and math.abs(d.oy + e.ox) < 0.1 then same = same + 1 end
			end
		end
		expect(#turned == #moved and same == #moved, name .. ": facing west, a turning minimap has the west on top")
		mockMiniRotate, GetPlayerFacing = false, oldFacing
		mockMiniShape = "ROUND"
		local round = 0
		for _, d in ipairs(miniDots(wx, wy)) do round = math.max(round, math.sqrt(d.ox ^ 2 + d.oy ^ 2)) end
		expect(round > 10 and round <= 85, name .. ": on a round minimap the dots stay inside the circle")
		mockMiniShape = "SQUARE"

		-- A near target: straight to it. An island: nothing to walk, so no dots on either map
		playerX, playerY = spot(1440, from.x, from.y)
		local nx, ny = spot(1440, from.x, from.y - 120)
		s.Core.setWaypoint(1440, nx, ny, "Yakin", nil, true)
		dots = miniDots(from.x, from.y)
		local straightOn = #dots >= 3
		for _, d in ipairs(dots) do if math.abs(d.x - from.x) > 0.1 or d.y > from.y or d.y < from.y - 120 then straightOn = false end end
		expect(straightOn, name .. ": a near target gets a straight row of dots on the minimap")
		expect(T.roadHeading(s.activeTarget, 0) == nil, name .. ": and the arrow points straight at it")
		local ix, iy = spot(1438, 8643, 841)
		s.Core.setWaypoint(1438, ix, iy, "Ada", nil, true)
		expect(T.getLegs(s.activeTarget) == nil and #miniDots(from.x, from.y) == 0, name .. ": no dots towards an island nobody can walk to")
		s.Core.setWaypoint(1448, tx, ty, "Talonbranch", nil, true)
		target = s.activeTarget
		expect(#miniDots(from.x, from.y) >= 4, name .. ": back on the first target its dots are back")
		s.db.travelAdvice = false
		expect(#miniDots(from.x, from.y) == 0, name .. ": with the setting off the minimap has no dots")
		s.db.travelAdvice = true

		-- The player leaves the road: a new way from where they stand, at once
		playerX, playerY = spot(1440, 2700, -1400)
		clock = clock + 1.5
		T.roadHeading(target, 0)
		T.roadHeading(target, 0)
		local first = T.getLegs(target)[1].path[1]
		expect(math.abs(first.x - 2700) < 1 and math.abs(first.y + 1400) < 1, name .. ": off the road the way is drawn anew from the player")

		-- The corpse and the setting: no road
		expect(T.getLegs({ mapID = 1448, nx = tx, ny = ty, isCorpse = true }) == nil, name .. ": the way to the corpse stays straight")
		s.db.travelAdvice = false
		expect(T.getLegs(target) == nil and T.roadHeading(target, 0) == nil, name .. ": with the setting off there is no road")
		s.db.travelAdvice = true
		s.Core.clearWaypoint(true)
		runTimers()
		expect(#miniDots(from.x, from.y) == 0, name .. ": without a target the minimap has no dots")
	end

	GetBuildInfo, CreateVector2D, C_TaxiMap = old.build, old.vector, old.taxi
	C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos = old.world, old.mapPos
	playerMapID, playerX, playerY = old.map, old.x, old.y
	if old.shown then WorldMapFrame:SetMapID(old.shown) end
	runTimers()
end)();

-- The minimap button: every click, its tooltip, dragging, and the three ways to hide it and bring it back.
-- On both clients, each as a new install.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local old = { build = GetBuildInfo, cursor = GetCursorPosition }
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		NavigatorForeverMinimapButton = nil
		local s = newSession(nil)
		local db, btn = s.db, NavigatorForeverMinimapButton
		expect(s.isClassicEra == (toc == 11509) and btn ~= nil and btn:IsShown() and db.showMinimapButton == true and db.minimapAngle == 215,
			name .. ": a new install shows the minimap button")
		expect(btn._OnUpdate == nil, name .. ": nothing runs while the button is not dragged")

		local opened, guided = 0, 0
		s.UI.openMenu = function() opened = opened + 1 end
		s.Core.guideNearest = function() guided = guided + 1 end
		btn._OnClick(btn, "LeftButton")
		expect(opened == 1 and guided == 0, name .. ": left click opens the map and menu")
		btn._OnClick(btn, "RightButton")
		expect(opened == 1 and guided == 1, name .. ": right click guides to the nearest discovery point")

		local tip = {}
		GameTooltip.AddLine = function(_, line) tip[#tip + 1] = tostring(line) end
		btn._OnEnter(btn)
		GameTooltip.AddLine = nil
		tip = table.concat(tip, "\n")
		expect(tip:find("Left-click: Map & Menu", 1, true) and tip:find("Right-click: Guide", 1, true)
			and tip:find("Shift+Left-click: Hide this button", 1, true) and tip:find("Drag: Move it", 1, true),
			name .. ": the tooltip names every click, how to hide it and that it can be dragged")

		local cx, cy = Minimap:GetCenter()
		GetCursorPosition = function() return cx, cy + 300 end
		GameTooltip:Show()
		btn._OnDragStart(btn)
		expect(not GameTooltip:IsShown() and btn._OnUpdate ~= nil, name .. ": a drag closes the tooltip and follows the cursor")
		btn._OnUpdate(btn, 0.1)
		btn._OnDragStop(btn)
		expect(math.abs(db.minimapAngle - 90) < 0.01 and btn._OnUpdate == nil, name .. ": dragged to the top, its place is saved and OnUpdate is cleared")
		GetCursorPosition = old.cursor

		btn._OnDragStart(btn)
		local said = #chatLog
		mockShift = true
		GameTooltip:Show()
		btn._OnClick(btn, "LeftButton")
		mockShift = false
		expect(not btn:IsShown() and db.showMinimapButton == false and opened == 1 and guided == 1 and not GameTooltip:IsShown(),
			name .. ": Shift+left click hides it and opens nothing")
		expect(btn._OnUpdate == nil, name .. ": hidden during a drag, OnUpdate is cleared")
		expect(#chatLog == said + 1 and chatLog[#chatLog]:find("/nf minimap or Settings", 1, true) ~= nil, name .. ": one chat line says how to bring it back")
		s.UI.refreshAll()
		expect(not btn:IsShown(), name .. ": it stays hidden after a refresh")

		SlashCmdList["NAVIGATORFOREVER"]("minimap")
		expect(btn:IsShown() and db.showMinimapButton == true and math.abs(db.minimapAngle - 90) < 0.01, name .. ": /nf minimap brings it back to its place")
		SlashCmdList["NAVIGATORFOREVER"]("Minimap")
		expect(not btn:IsShown() and db.showMinimapButton == false, name .. ": /nf minimap again hides it")

		btn = nil
		NavigatorForeverMinimapButton = nil
		s = newSession(db)
		btn = NavigatorForeverMinimapButton
		expect(s.db.showMinimapButton == false and not btn:IsShown(), name .. ": it stays hidden after a /reload")

		s.UI.openMenu("settings")
		local box
		for _, cb in ipairs(NavigatorForeverMenuFrame._settingsHolder._checks) do
			if cb._key == "showMinimapButton" then box = cb end
		end
		expect(box ~= nil and box:GetChecked() == false and box._label:GetText() == "Show the Minimap Button", name .. ": Settings has its box, unticked")
		box:SetChecked(true)
		box._OnClick(box)
		expect(btn:IsShown() and s.db.showMinimapButton == true, name .. ": ticking the box shows the button")
		mockShift = true
		btn._OnClick(btn, "LeftButton")
		mockShift = false
		expect(not btn:IsShown() and box:GetChecked() == false, name .. ": Shift+left click unticks the box while Settings is open")
		box:SetChecked(true)
		box._OnClick(box)
		GetBuildInfo = old.build
	end
end)();

-- Continent & World Map per-dungeon / per-raid collapsible headers: multi-dungeon separation,
-- continent scoping (Kalimdor vs Eastern Kingdoms vs Azeroth), Forever header fallback, Raid icon & caching
(function()
	local origMapInfo = C_Map.GetMapInfo
	local origGetInfo = C_QuestLog.GetInfo
	local origNumEntries = C_QuestLog.GetNumQuestLogEntries
	local origIsOnQuest = C_QuestLog.IsOnQuest
	local origIsComplete = C_QuestLog.IsComplete
	local origQueryQ = mockQuestieMods.QuestieDB.QueryQuestSingle
	local origUiByArea = mockQuestieMods.ZoneDB.GetUiMapIdByAreaId
	local origAreaByUi = mockQuestieMods.ZoneDB.GetAreaIdByUiMapId

	local nsDG = newSession({ lang = "tr" })
	nsDG.UI.openMenu("quests")
	local menuDG = NavigatorForeverMenuFrame

	local mockLog = {
		{ isHeader = true, title = "Maraudon" },
		{ isHeader = false, questID = 7041, title = "Vyletongue Corruption", level = 48 },
		{ isHeader = false, questID = 7046, title = "The Scepter of Celebras", level = 49 },
		-- WoW Forever custom dungeon: Questie resolves zoneOrSort to parent Azshara (16), ONLY header says Blackmaw Hold!
		{ isHeader = true, title = "Blackmaw Hold" },
		{ isHeader = false, questID = 89001, title = "Get to the Roots of It", level = 55 },
		{ isHeader = true, title = "Azshara" },
		{ isHeader = false, questID = 3504, title = "Betrayed", level = 53 },
		-- Eastern Kingdoms dungeon + raid (must NOT show on Kalimdor, MUST show on EK & Azeroth!)
		{ isHeader = true, title = "Blackrock Depths" },
		{ isHeader = false, questID = 4081, title = "KILL ON SIGHT: Dark Iron Dwarves", level = 52 },
		{ isHeader = true, title = "Molten Core" },
		{ isHeader = false, questID = 7487, title = "Attunement to the Core", level = 60 },
	}
	local onLogSet = { [7041] = true, [7046] = true, [89001] = true, [3504] = true, [4081] = true, [7487] = true }
	local completeSet = { [7046] = true } -- Maraudon has 1 ready quest -> floats ahead of Blackmaw Hold!

	C_QuestLog.GetNumQuestLogEntries = function() return #mockLog end
	C_QuestLog.GetInfo = function(idx) return mockLog[idx] end
	C_QuestLog.IsOnQuest = function(qid) return onLogSet[qid] == true end
	C_QuestLog.IsComplete = function(qid) return completeSet[qid] == true end

	C_Map.GetMapInfo = function(mid)
		local extra = {
			[947]  = { mapID = 947,  name = "Azeroth", parentMapID = 946 },
			[1414] = { mapID = 1414, name = "Kalimdor", parentMapID = 947 },
			[1415] = { mapID = 1415, name = "Eastern Kingdoms", parentMapID = 947 },
			[1427] = { mapID = 1427, name = "Searing Gorge", parentMapID = 1415 },
			[1443] = { mapID = 1443, name = "Desolace", parentMapID = 1414 },
			[1447] = { mapID = 1447, name = "Azshara", parentMapID = 1414 },
		}
		if extra[mid] then return extra[mid] end
		return origMapInfo(mid)
	end
	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = function(self, mid)
		if mid == 1427 then return 51 end
		if mid == 1443 then return 405 end
		if mid == 1447 then return 16 end
		return origAreaByUi(self, mid)
	end
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = function(self, aid)
		if aid == 51 then return 1427 end
		if aid == 405 then return 1443 end
		if aid == 16 then return 1447 end
		return origUiByArea(self, aid)
	end
	mockQuestieDungeons[2100] = { "Maraudon", {}, 405, { { 405, 29.1, 62.5 } } }
	mockQuestieDungeons[1584] = { "Blackrock Depths", {}, 51, { { 51, 34.8, 85.3 } } }
	mockQuestieMods.QuestieDB.QueryQuestSingle = function(qid, field)
		local zmap = { [7041] = 2100, [7046] = 2100, [89001] = 16, [3504] = 16, [4081] = 1584, [7487] = 2717 }
		local nmap = {
			[7041] = "Vyletongue Corruption", [7046] = "The Scepter of Celebras",
			[89001] = "Get to the Roots of It", [3504] = "Betrayed",
			[4081] = "KILL ON SIGHT: Dark Iron Dwarves", [7487] = "Attunement to the Core",
		}
		if field == "zoneOrSort" and zmap[qid] then return zmap[qid] end
		if field == "name" and nmap[qid] then return nmap[qid] end
		return origQueryQ(qid, field)
	end

	local function collectDungeonHeaders()
		local names, rows = {}, {}
		for _, ch in ipairs(menuDG._listHolder._children) do
			if ch:IsShown() and ch._item and ch._item.kind == "categoryHeader" and ch._item.isDungeonCat then
				names[#names + 1] = ch._item.display
				rows[ch._item.plainName] = ch
			end
		end
		return names, rows
	end

	nsDG.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1414) -- Kalimdor
	WorldMapFrame:Show()
	nsDG.UI.refreshMenu()
	runTimers(10)

	local kalNames, kalRows = collectDungeonHeaders()
	expect(#kalNames == 2 and kalNames[1] == "Maraudon (2)" and kalNames[2] == "Blackmaw Hold (1)",
		"Kalimdor shows separate headers for Maraudon (2, ready-first) and Forever custom Blackmaw Hold (1), hiding EK dungeons (got=" .. table.concat(kalNames, ", ") .. ")")
	expect(kalRows["Maraudon"]._icon._atlas == "Dungeon" and kalRows["Blackmaw Hold"]._icon._atlas == "Dungeon",
		"Both Kalimdor dungeon headers render native Dungeon atlas icon")

	-- Azshara outdoor zone row only counts Betrayed (1), NOT Blackmaw Hold's quest!
	local azRow = nil
	for _, ch in ipairs(menuDG._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "zone" and ch._item.zoneID == 1447 then azRow = ch; break end
	end
	expect(azRow ~= nil and azRow._item.activeCount == 1 and (azRow._item.sub or ""):find("Betrayed", 1, true) ~= nil,
		"Azshara outdoor zone row keeps only its outdoor quest (Betrayed) without duplicating Blackmaw Hold")

	-- Cache reuse & QUEST_LOG_UPDATE invalidation check (zero-lag guarantee)
	local cached1 = nsDG.Core.getActiveDungeonGroups(1414)
	local cached2 = nsDG.Core.getActiveDungeonGroups(1414)
	expect(cached1 == cached2, "Core.getActiveDungeonGroups(1414) reuses cached table reference across repeated reads")

	-- Eastern Kingdoms (1415): shows Blackrock Depths (Dungeon icon) and Molten Core (Raid icon), hides Kalimdor dungeons
	WorldMapFrame:SetMapID(1415)
	runTimers(10)
	local ekNames, ekRows = collectDungeonHeaders()
	expect(#ekNames == 2 and ekRows["Blackrock Depths"] ~= nil and ekRows["Molten Core"] ~= nil
		and ekRows["Blackrock Depths"]._icon._atlas == "Dungeon" and ekRows["Molten Core"]._icon._atlas == "Raid",
		"Eastern Kingdoms shows separate headers for Blackrock Depths (Dungeon) and Molten Core (Raid), hiding Kalimdor dungeons (got=" .. table.concat(ekNames, ", ") .. ")")

	-- Azeroth World Map (947): surfaces ALL 4 active dungeon/raid headers across both continents!
	WorldMapFrame:SetMapID(947)
	runTimers(10)
	local azAllNames = collectDungeonHeaders()
	expect(#azAllNames == 4,
		"Azeroth world map (947) displays all 4 active dungeon/raid headers from both continents (got=" .. table.concat(azAllNames, ", ") .. ")")

	-- Restore mocks cleanly
	C_Map.GetMapInfo = origMapInfo
	C_QuestLog.GetInfo = origGetInfo
	C_QuestLog.GetNumQuestLogEntries = origNumEntries
	C_QuestLog.IsOnQuest = origIsOnQuest
	C_QuestLog.IsComplete = origIsComplete
	mockQuestieMods.QuestieDB.QueryQuestSingle = origQueryQ
	mockQuestieMods.ZoneDB.GetUiMapIdByAreaId = origUiByArea
	mockQuestieMods.ZoneDB.GetAreaIdByUiMapId = origAreaByUi
	mockQuestieDungeons[2100] = nil
	mockQuestieDungeons[1584] = nil
	nsDG.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)();

-- The world map in combat: an addon may not open it, and on WoW Forever may not switch an open one (its pins call a
-- protected function). The player is told why nothing happens, and no panel opens under the closed map.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		local old = { build = GetBuildInfo, combat = InCombatLockdown, set = WorldMapFrame.SetMapID, toggle = ToggleWorldMap }
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		WorldMapFrame:Hide()
		local s = newSession({ lang = "tr" })
		s.Core.resolveActiveQuestNavTarget = function() return { mapID = 1437, nx = 0.5, ny = 0.5, label = "Hedef" } end
		WorldMapFrame:SetMapID(1429)
		s.UI.openMenu("explore")
		local menu = NavigatorForeverMenuFrame -- before the sessions above open theirs with the map
		runTimers(10)
		expect(WorldMapFrame:IsShown() and menu:IsShown(), name .. ": outside combat a click opens the map with the panel")
		local row
		for _, ch in ipairs(menu._listHolder._children) do if ch._OnClick then row = ch break end end

		local switches, toggles = 0, 0
		WorldMapFrame.SetMapID = function(self, id) switches = switches + 1; return old.set(self, id) end
		ToggleWorldMap = function() toggles = toggles + 1; return old.toggle() end
		local function told()
			local n = 0
			for _, m in ipairs(chatLog) do if m:find("harita açilamaz", 1, true) then n = n + 1 end end
			return n
		end
		local quest = { id = 1003, name = "Gold Dust Exchange", status = "active", targetMapID = 1437 }
		local ways = {
			{ "a zone row", function() row._item = { kind = "zone", zoneID = 1437 }; row._OnClick(row, "LeftButton") end },
			{ "a dungeon group", function()
				row._item = { kind = "categoryHeader", isDungeonCat = true, entranceMapID = 1437, catKey = "x" }
				row._OnClick(row, "RightButton")
			end },
			{ "a profession trainer", function()
				row._item = { kind = "profession", mapID = 1437, prof = { 0.5, 0.5, "Usta" } }
				row._OnClick(row, "LeftButton")
			end },
			{ "the focused quest", function() row._item = { kind = "focusedQuest", quest = quest }; row._OnClick(row, "LeftButton") end },
			{ "the focused quest's target", function() row._item = { kind = "focusedQuest", quest = quest }; row._OnClick(row, "RightButton") end },
			{ "a quest's target", function() row._item = { kind = "quest", quest = quest, mapID = 1429 }; row._OnClick(row, "RightButton") end },
			{ "a quest's arrow", function() s.Core.navigateToQuest(1003, nil, true) end },
			{ "a tracked quest", function()
				local meta = s.Core.getQuestFocusMeta
				s.Core.getQuestFocusMeta = function() return { targetMapID = 1437 } end
				s.Core.openQuestInPanel(1003)
				s.Core.getQuestFocusMeta = meta
			end },
		}
		InCombatLockdown = function() return true end
		for _, way in ipairs(ways) do
			old.set(WorldMapFrame, 1429)
			runTimers(10)
			local before, said = switches, told()
			way[2]()
			if toc == 16001 then
				expect(switches == before and activeMapID == 1429 and told() == said + 1,
					name .. ": in combat " .. way[1] .. " leaves the map as it is and says why")
			else
				expect(switches == before + 1 and activeMapID == 1437 and told() == said,
					name .. ": in combat " .. way[1] .. " still switches the open map")
			end
		end
		old.set(WorldMapFrame, 1437)
		local said = told()
		ways[1][2]()
		expect(told() == said, name .. ": in combat a click on the map already shown says nothing")

		-- The map is closed: the click on the minimap button opens nothing, and the first click after combat opens both
		WorldMapFrame:Hide()
		runTimers()
		said = told()
		s.UI.openMenu("explore")
		runTimers()
		expect(toggles == 0 and not WorldMapFrame:IsShown() and not menu:IsShown() and told() == said + 1,
			name .. ": in combat a click on the minimap button opens no panel under the closed map and says why")
		InCombatLockdown = old.combat
		s.UI.openMenu("explore")
		runTimers()
		expect(toggles == 1 and WorldMapFrame:IsShown() and menu:IsShown(), name .. ": after combat the first click opens map and panel")

		s.Core.clearWaypoint(true)
		WorldMapFrame.SetMapID, ToggleWorldMap, GetBuildInfo = old.set, old.toggle, old.build
		WorldMapFrame:SetMapID(1429)
		runTimers()
	end
end)();

-- A capital is a discovery on its zone's map, while the player inside it is on the city's own map: the target is cleared,
-- or the tour goes on. A change of subzone looks at the map once, and only at the player's own while nothing is new.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		local old = { build = GetBuildInfo, map = playerMapID, x = playerX, y = playerY, outer = playerOuterPos,
			explored = exploredState[1412], textures = C_MapExplorationInfo.GetExploredMapTextures, arrow = blizzWaypoint }
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		WorldMapFrame:Hide()
		blizzWaypoint = nil
		exploredState[1412] = {}
		local s = newSession({ lang = "tr" })
		local function thunderBluff()
			for _, p in ipairs(s.Core.getZoneAnalysis(1412).unexplored) do if p.areaID == 1638 then return p end end
		end
		local city = thunderBluff()
		local found = { { textureWidth = city.w, textureHeight = city.h, offsetX = city.x, offsetY = city.y } }
		local nearest, nearestDist = nil, math.huge
		for _, p in ipairs(s.Core.getZoneAnalysis(1412).unexplored) do
			local d = math.sqrt(((p.nx - city.nx) * 1.5) ^ 2 + (p.ny - city.ny) ^ 2)
			if p ~= city and d < nearestDist then nearest, nearestDist = p, d end
		end
		-- enter: what the game tells on the way into the city. outer: the player's place on the zone's map, if it gives one
		local function walkIn(autoNext, event, outer)
			exploredState[1412], playerOuterPos = {}, nil
			playerMapID, playerX, playerY = 1412, 0.5, 0.9
			fire("ZONE_CHANGED_NEW_AREA")
			s.db.autoNextWaypoint = autoNext
			s.Core.setWaypoint(1412, city.nx, city.ny, city.areaName, city.key, true)
			runTimers()
			playerMapID, playerX, playerY, playerOuterPos = 1456, 0.5, 0.5, outer
			exploredState[1412] = found
			fire(event)
			runTimers()
		end
		walkIn(true, "MAP_EXPLORATION_UPDATED", { [1412] = { city.nx, city.ny } })
		expect(s.activeTarget and s.activeTarget.overlayKey == nearest.key, name .. ": the tour goes on from a capital reached on foot")
		walkIn(true, "MAP_EXPLORATION_UPDATED", nil)
		expect(s.activeTarget and s.activeTarget.overlayKey == nearest.key,
			name .. ": also when the game gives no place of the player on the zone's map")
		walkIn(true, "ZONE_CHANGED", nil)
		expect(s.activeTarget and s.activeTarget.overlayKey == nearest.key, name .. ": a change of subzone inside the city is enough")
		walkIn(false, "MAP_EXPLORATION_UPDATED", nil)
		expect(s.activeTarget == nil, name .. ": without the tour a capital reached on foot clears the target")
		-- The arrow's own check of the last yards comes first
		walkIn(true, "SKILL_LINES_CHANGED", { [1412] = { city.nx, city.ny } })
		s.Core.clearExploreCache()
		s.activeTarget.startedNear = false
		expect(s.Core.checkWaypointArrival(1456, 0.5, 0.5) and s.activeTarget and s.activeTarget.overlayKey == nearest.key,
			name .. ": the tour also goes on when the arrow's arrival check sees the discovery first")
		s.Core.clearWaypoint(true)
		-- A place already discovered (its green pin) is a plain target: it stays until the player is there
		exploredState[1412], playerOuterPos = found, nil
		s.Core.clearExploreCache()
		for _, at in ipairs({ 1429, 1412 }) do
			playerMapID, playerX, playerY = at, 0.5, 0.95
			s.Core.setWaypoint(1412, city.nx, city.ny, city.areaName, city.key, true)
			fire("ZONE_CHANGED")
			fire("MAP_EXPLORATION_UPDATED")
			runTimers()
			expect(s.activeTarget and s.activeTarget.overlayKey == city.key,
				name .. ": a place discovered before stays the target, from " .. (at == 1412 and "its own zone" or "another zone"))
		end
		s.Core.clearWaypoint(true)

		-- Subzones, with the map closed
		playerMapID, playerX, playerY, playerOuterPos = 1412, 0.5, 0.5, nil
		fire("ZONE_CHANGED_NEW_AREA")
		runTimers()
		local reads, refreshes = {}, 0
		local refresh = s.UI.scheduleRefresh
		s.UI.scheduleRefresh = function(...) refreshes = refreshes + 1; return refresh(...) end
		s.Core.getWorldSummary()
		C_MapExplorationInfo.GetExploredMapTextures = function(id) reads[#reads + 1] = id; return old.textures(id) end
		fire("ZONE_CHANGED")
		fire("ZONE_CHANGED")
		runTimers()
		expect(#reads == 1 and reads[1] == 1412 and refreshes == 1, name .. ": a row of subzone changes reads one map, once (" .. #reads .. ")")
		s.Core.getWorldSummary()
		expect(#reads == 1, name .. ": and keeps the counts of every other zone")
		exploredState[1412] = { found[1], { textureWidth = nearest.w, textureHeight = nearest.h, offsetX = nearest.x, offsetY = nearest.y } }
		fire("ZONE_CHANGED")
		runTimers()
		reads = {}
		s.Core.getWorldSummary()
		expect(#reads > 20 and s.Core.getZoneAnalysis(1412).explored == 2, name .. ": a discovery has every zone counted anew")

		s.UI.scheduleRefresh = refresh
		C_MapExplorationInfo.GetExploredMapTextures = old.textures
		GetBuildInfo, playerOuterPos, exploredState[1412], blizzWaypoint = old.build, old.outer, old.explored, old.arrow
		playerMapID, playerX, playerY = old.map, old.x, old.y
		runTimers()
	end
end)();

-- The first way to a target is planned over several frames, the reading of the road network with it; the arrow points
-- straight meanwhile. A target cleared or changed during that time never gets the old way.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		local old = {
			build = GetBuildInfo, world = C_Map.GetWorldPosFromMapPos, mapPos = C_Map.GetMapPosFromWorldPos, pin = blizzWaypoint,
			vector = CreateVector2D, taxi = C_TaxiMap, map = playerMapID, x = playerX, y = playerY, byte = string.byte,
			faction = UnitFactionGroup, guid = UnitGUID, name = UnitName, realm = GetRealmName,
		}
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		CreateVector2D = function(x, y) return { x = x, y = y } end
		UnitFactionGroup = function() return "Horde", "Horde" end
		UnitGUID = function() return "Player-1-0000000" .. toc end
		UnitName, GetRealmName = function() return "Tester" end, function() return "Sim" end
		blizzWaypoint = nil
		WorldMapFrame:Hide()
		-- Each map: continent, then its north, west, south and east edge in world yards
		local maps = {
			[1414] = { 1, 12799.9, 17066.6, -11733.3, -19733.2 },
			[1440] = { 1, 4672.9, 1700.0, 829.2, -4066.7 }, [1448] = { 1, 7133.3, 1641.7, 3300.0, -4108.3 },
		}
		C_Map.GetWorldPosFromMapPos = function(mapID, pos)
			local m = maps[mapID]
			if not m then return nil end
			return m[1], CreateVector2D(m[2] - pos.y * (m[2] - m[4]), m[3] - pos.x * (m[3] - m[5]))
		end
		C_Map.GetMapPosFromWorldPos = function(c, pos, mapID)
			local m = maps[mapID]
			if not m or m[1] ~= c then return nil end
			return mapID, CreateVector2D((m[3] - pos.y) / (m[3] - m[5]), (m[2] - pos.x) / (m[2] - m[4]))
		end
		local function spot(mapID, x, y)
			local m = maps[mapID]
			return (m[3] - y) / (m[3] - m[5]), (m[2] - x) / (m[2] - m[4])
		end
		local function node(id, label, wx, wy)
			local x, y = spot(1414, wx, wy)
			return { nodeID = id, name = label, faction = 1, position = { x = x, y = y } }
		end
		local nodes = { node(61, "Splintertree Post, Ashenvale", 2305, -2520), node(48, "Bloodvenom Post, Felwood", 5064, -337) }
		C_TaxiMap = {
			GetTaxiNodesForMap = function(mapID) return mapID == 1414 and nodes or {} end,
			GetAllTaxiNodes = function(mapID)
				return mapID == 1414 and { { nodeID = 61, name = "a", state = 0 }, { nodeID = 48, name = "b", state = 1 } } or {}
			end,
		}
		local read = 0 -- numbers read from the packed network
		string.byte = function(...) read = read + 1; return old.byte(...) end
		local s = newSession({ lang = "tr" })
		string.byte = old.byte
		fire("TAXIMAP_OPENED")
		runTimers()
		local T = s.Travel
		playerMapID = 1440
		playerX, playerY = spot(1440, 2320, -2510)
		local felwood = { spot(1448, 6204, -1951) }
		local ashenvale = { spot(1440, 3400, 200) }
		local hud = NavigatorForeverTrackerHUD
		-- Frames until the way to the active target is there; the most numbers read in one of them
		local function framesToWay()
			local n, peak = 0, 0
			while not T.getLegs(s.activeTarget) and n < 200 do
				local before = read
				runTimers(1)
				peak, n = math.max(peak, read - before), n + 1
			end
			return n, peak
		end
		local function told(text)
			local n = 0
			for _, m in ipairs(chatLog) do if m:find(text, 1, true) then n = n + 1 end end
			return n
		end

		read, chatLog = 0, {}
		s.Core.setWaypoint(1448, felwood[1], felwood[2], "Felwood", nil, true)
		hud._OnUpdate(hud, 0.1)
		local first = read
		expect(T.getLegs(s.activeTarget) == nil and T.roadHeading(s.activeTarget, 0) == nil and hud:IsShown()
			and (hud._sub._text or ""):find("k?m") ~= nil and told("Yol tarifi") == 0,
			name .. ": a new target has a straight arrow at once, and its way later")
		local n, peak = framesToWay()
		expect(n >= 6 and n < 60 and math.max(first, peak) < read / 3 and told("Yol tarifi") == 1,
			name .. ": reading the roads and the first plan take several frames (" .. n .. ", at most " .. math.max(first, peak) .. " of " .. read .. " numbers in one)")
		local advice = T.getAdvice(s.activeTarget)
		expect(advice and advice.legs == T.getLegs(s.activeTarget) and advice.legs[2].mode == "fly" and #advice.legs[3].path > 2,
			name .. ": and then the whole way is there, its roads with it")
		-- With every flight master closed the advice is to walk to the zone, and the line under the yards is written once
		local rec = s.db.travel[UnitGUID()]
		local open = rec.taxi
		rec.taxi = {}
		playerX, playerY = spot(1440, 1900, -2450)
		T.invalidate()
		T.getAdvice(s.activeTarget)
		runTimers(50)
		local lines, write = {}, hud._detail.SetText
		hud._detail.SetText = function(self, text) lines[#lines + 1] = text; write(self, text) end
		hud._OnUpdate(hud, 0.1)
		hud._detail.SetText = write
		expect(#lines == 1 and lines[1]:find("Bölgeye git", 1, true) ~= nil, name .. ": the compass writes the advice's line once (" .. #lines .. ")")
		rec.taxi = open
		playerX, playerY = spot(1440, 2320, -2510)
		T.invalidate()
		T.getAdvice(s.activeTarget)
		runTimers(50)

		-- Planned anew every few seconds: the last way stays until the new one is ready
		local gap, moved = false, false
		for i = 1, 5 do
			playerX, playerY = spot(1440, 2320 - 30 * i, -2510)
			T.invalidate()
			for _ = 1, 10 do
				gap = gap or T.getAdvice(s.activeTarget) == nil or T.getLegs(s.activeTarget) == nil
				runTimers(1)
			end
			moved = math.abs(T.getLegs(s.activeTarget)[1].from.x - (2320 - 30 * i)) < 1
		end
		expect(not gap and moved, name .. ": while the same target's way is planned anew the last one stays")

		playerX, playerY = spot(1440, 3000, -1000)
		s.Core.setWaypoint(1440, ashenvale[1], ashenvale[2], "Ashenvale", nil, true)
		n, peak = framesToWay()
		expect(n >= 1 and peak < 5000, name .. ": with the roads read, the searches for another target are spread as well (" .. n .. ")")
		playerX, playerY = spot(1440, 2320, -2510)

		-- Another target while the first is planned: only the second one's way arrives
		s = newSession({ lang = "tr" })
		T = s.Travel
		fire("TAXIMAP_OPENED")
		runTimers()
		chatLog = {}
		s.Core.setWaypoint(1448, felwood[1], felwood[2], "Felwood", nil, true)
		T.getAdvice(s.activeTarget)
		runTimers(2)
		s.Core.setWaypoint(1440, ashenvale[1], ashenvale[2], "Ashenvale", nil, true)
		expect(T.getLegs(s.activeTarget) == nil, name .. ": a target changed during planning starts with no way")
		runTimers(100)
		local legs = T.getLegs(s.activeTarget)
		expect(legs and math.abs(legs[#legs].to.x - 3400) < 1 and told("Bloodvenom") == 0,
			name .. ": the way of the target before never arrives")

		-- Cleared while it is planned: nothing arrives, and the same target set again is planned anew
		s = newSession({ lang = "tr" })
		T = s.Travel
		fire("TAXIMAP_OPENED")
		runTimers()
		chatLog = {}
		s.Core.setWaypoint(1448, felwood[1], felwood[2], "Felwood", nil, true)
		T.getAdvice(s.activeTarget)
		runTimers(2)
		s.Core.clearWaypoint(true)
		runTimers(100)
		expect(told("Yol tarifi") == 0 and s.activeTarget == nil, name .. ": a target cleared during planning gets no route in chat")
		s.Core.setWaypoint(1448, felwood[1], felwood[2], "Felwood", nil, true)
		T.getAdvice(s.activeTarget)
		runTimers(100)
		expect(told("Yol tarifi") == 1 and T.getLegs(s.activeTarget) ~= nil, name .. ": set again at once, it is planned from the start")

		s.Core.clearWaypoint(true)
		runTimers()
		GetBuildInfo, CreateVector2D, C_TaxiMap, UnitFactionGroup, UnitGUID = old.build, old.vector, old.taxi, old.faction, old.guid
		C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, blizzWaypoint = old.world, old.mapPos, old.pin
		UnitName, GetRealmName = old.name, old.realm
		playerMapID, playerX, playerY = old.map, old.x, old.y
		runTimers()
	end
end)();

-- Work that is repeated many times a second is done only when there is something new: the minimap's pins and way, the
-- compass's texts, the reading of the quest log. The pictures of the arrow styles wait for Settings.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		local old = { build = GetBuildInfo, map = playerMapID, x = playerX, y = playerY, pin = blizzWaypoint,
			explored = exploredState[1429], info = C_QuestLog.GetInfo, number = C_QuestLog.GetNumQuestLogEntries }
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		blizzWaypoint = nil
		exploredState[1429] = {}
		playerMapID, playerX, playerY = 1429, 0.42, 0.65
		WorldMapFrame:Hide()
		local s = newSession({ lang = "tr" })
		local function counted(object, key) -- counts the calls of a method and lets them through
			local fn, calls = object[key], { n = 0 }
			object[key] = function(...) calls.n = calls.n + 1; return fn(...) end
			return calls
		end

		-- The minimap, with no target: the player's place is read once a tick, and a pin that stays is not styled again
		local near = {}
		for _, p in ipairs(s.Core.getZoneAnalysis(1429).unexplored) do near[#near + 1] = p end
		table.sort(near, function(a, b) return (a.nx - playerX) ^ 2 + (a.ny - playerY) ^ 2 < (b.nx - playerX) ^ 2 + (b.ny - playerY) ^ 2 end)
		playerX, playerY = near[1].nx + 0.005, near[1].ny
		local overlay = NavigatorForeverMinimapOverlay
		local function ticks(n) for _ = 1, n do overlay._OnUpdate(overlay, 0.06) end end
		ticks(1)
		local pin
		for _, ch in ipairs(overlay._children) do if ch:IsShown() and ch._entry and ch._entry.data == near[1] then pin = ch end end
		expect(pin and not pin._glow:IsShown(), name .. ": the discovery beside the player is on the minimap")
		local places, styled = counted(s.Core, "getPlayerMapAndPos"), counted(pin._plain, "SetTexture")
		ticks(20)
		expect(places.n == 20, name .. ": without a target the minimap reads the player's place once a tick (" .. places.n .. " in 20)")
		expect(styled.n == 0 and pin:IsShown(), name .. ": a minimap pin is not styled again while nothing changes (" .. styled.n .. " in 20)")
		s.Core.setWaypoint(1429, near[1].nx, near[1].ny, near[1].areaName, near[1].key, true)
		ticks(1)
		expect(pin._glow:IsShown(), name .. ": it lights up at once as the target")
		s.Core.clearWaypoint(true)
		ticks(1)
		expect(not pin._glow:IsShown(), name .. ": and goes dark with it")
		s.db.discoveryIcon = "spyglass"
		ticks(1)
		expect(pin._plain._tex == s.DISCOVERY_ICONS.spyglass.tex, name .. ": another discovery icon shows on it at once")

		-- The compass: the arrow turns at every tick, the texts are written about five times a second
		local hud = NavigatorForeverTrackerHUD
		playerX, playerY = 0.42, 0.65
		s.Core.setWaypoint(1429, 0.80, 0.30, "Uzak", nil, true)
		hud._OnUpdate(hud, 0.04)
		local turned, title, sub = counted(hud._arrow, "SetTexCoord"), counted(hud._title, "SetText"), counted(hud._sub, "SetText")
		local facing = GetPlayerFacing
		local angles, seen = 0, {}
		for i = 1, 100 do
			GetPlayerFacing = function() return i * 0.06 end
			hud._OnUpdate(hud, 0.04)
			local at = table.concat(hud._arrow._tc, ",")
			if not seen[at] then seen[at], angles = true, angles + 1 end
		end
		GetPlayerFacing = facing
		expect(turned.n == 100 and angles > 20, name .. ": the arrow turns at every tick (" .. angles .. " angles)")
		expect(title.n >= 16 and title.n <= 22 and sub.n == title.n,
			name .. ": in four seconds the texts are written about 20 times, each once (" .. title.n .. ")")
		hud._OnUpdate(hud, 0.04)
		hud._OnUpdate(hud, 0.04)
		s.Core.setWaypoint(1429, 0.10, 0.10, "Yeni", nil, true)
		hud._OnUpdate(hud, 0.04)
		expect(hud._title._text == "Yeni", name .. ": a new target's name is there at the next tick")
		hud:Hide()
		hud._title._text = ""
		hud:Show()
		hud._OnUpdate(hud, 0.04)
		expect(hud._title._text == "Yeni", name .. ": and so are all texts when the compass comes back after combat")
		s.Core.clearWaypoint(true)

		-- The quest log is read once for a burst of events
		C_QuestLog.GetNumQuestLogEntries = function() return 3, 3 end
		local log, reads = { 1003, 1008, 1102 }, 0
		C_QuestLog.GetInfo = function(i)
			reads = reads + 1
			return { questID = log[i], title = "Quest " .. i, level = 7, isHeader = false }
		end
		fire("QUEST_LOG_UPDATE")
		runTimers()
		local once = reads
		reads = 0
		for _ = 1, 10 do fire("QUEST_LOG_UPDATE") end
		runTimers()
		expect(once >= 3 and reads == once, name .. ": ten quest log events in a frame read the log once (" .. reads .. " lines)")
		s.Core.getZoneQuestCounts(1429)
		log[3] = 1010
		fire("QUEST_LOG_UPDATE")
		runTimers()
		local _, kept = s.Core.peekZoneQuestCounts(1429)
		expect(not kept, name .. ": and a changed log still has the zone's quests counted anew")

		-- The pictures of the arrow styles
		s.UI.openMenu("explore")
		local menu = NavigatorForeverMenuFrame
		local function pictures()
			local n = 0
			for _, b in ipairs(menu._settingsHolder._arrowBtns) do
				local st = s.ARROW_STYLES[b._arrowKey]
				if st.is3d and b._preview._tex == st.body then n = n + 1 end
				if st.is3d and b._previewCore._tex == st.core then n = n + 1 end
			end
			return n
		end
		expect(menu:IsShown() and pictures() == 0, name .. ": opening the panel loads no picture of an arrow style (" .. pictures() .. ")")
		s.UI.openMenu("settings")
		expect(menu._settingsHolder:IsShown() and pictures() == 16, name .. ": opening Settings shows all 16")

		C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries = old.info, old.number
		WorldMapFrame:Hide()
		GetBuildInfo, blizzWaypoint, exploredState[1429] = old.build, old.pin, old.explored
		playerMapID, playerX, playerY = old.map, old.x, old.y
		runTimers()
	end
end)();

-- Dungeon quests on the log: where the arrow leads, and that none is counted twice
(function()
	local Q, DB, Z = C_QuestLog, mockQuestieMods.QuestieDB, mockQuestieMods.ZoneDB
	local old = { build = GetBuildInfo, done = IsQuestComplete, map = C_Map.GetMapInfo, info = Q.GetInfo, num = Q.GetNumQuestLogEntries,
		on = Q.IsOnQuest, complete = Q.IsComplete, next = Q.GetNextWaypoint, objectives = Q.GetQuestObjectives, query = DB.QueryQuestSingle,
		area = Z.GetAreaIdByUiMapId, ui = Z.GetUiMapIdByAreaId, zone = mockQuestieMods.QuestieJourney.zoneMap[16] }
	local names = { [1414] = { "Kalimdor", 947 }, [1427] = { "Searing Gorge", 1415 }, [1428] = { "Burning Steppes", 1415 }, [1447] = { "Azshara", 1414 } }
	local areas = { [16] = 1447, [46] = 1428, [51] = 1427 }
	-- Questie names Searing Gorge first for everything inside Blackrock Mountain
	mockQuestieDungeons[1583] = { "Blackrock Spire", {}, 51, { { 51, 34.8, 85.3 }, { 46, 29.4, 38.3 } } }
	mockQuestieDungeons[1584] = { "Blackrock Depths", {}, 51, { { 51, 34.8, 85.3 }, { 46, 29.4, 38.3 } } }
	local log = {
		{ title = "The Deadmines", id = 2040, name = "Underground Assault", level = 20, zone = 1581, finished = true, to = 823 },
		{ title = "The Deadmines", id = 373, name = "The Unsent Letter", level = 22, zone = 1581, to = 823 },
		{ title = "Blackrock Spire", id = 5001, name = "Bijou's Belongings", level = 59, zone = 1583, objective = "Bijou's Belongings: 0/1" },
		{ title = "Blackrock Depths", id = 4081, name = "KILL ON SIGHT", level = 52, zone = 1584, objective = "Anvilrage Guardsman slain: 0/15" },
		-- WoW Forever's own dungeon, which Questie files under the zone around it
		{ title = "Blackmaw Hold", id = 89001, name = "Get to the Roots of It", level = 55, zone = 16, objective = "Root: 0/1" },
		{ title = "Azshara", id = 3504, name = "Betrayed", level = 53, zone = 16, objective = "Letter: 0/1" },
	}
	local quests, entries = {}, {}
	for _, q in ipairs(log) do
		quests[q.id] = q
		entries[#entries + 1] = { isHeader = true, title = q.title }
		entries[#entries + 1] = { isHeader = false, questID = q.id, title = q.name, level = q.level }
	end
	for _, build in ipairs({ { "1.60.1", 16001 }, { "1.15.9", 11509 } }) do
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		local s = newSession({ lang = "en" })
		local era = s.isClassicEra
		local name = era and "Classic Era" or "WoW Forever"
		C_Map.GetMapInfo = function(mid)
			if names[mid] then return { mapID = mid, name = names[mid][1], parentMapID = names[mid][2] } end
			return old.map(mid)
		end
		Z.GetUiMapIdByAreaId = function(self, area) return areas[area] or old.ui(self, area) end
		Z.GetAreaIdByUiMapId = function(self, mid)
			for area, ui in pairs(areas) do if ui == mid then return area end end
			return old.area(self, mid)
		end
		DB.QueryQuestSingle = function(id, field)
			local q = quests[id]
			if not q then return old.query(id, field) end
			if field == "zoneOrSort" then return q.zone end
			if field == "name" then return q.name end
			if field == "finishedBy" then return q.to and { { q.to } } or nil end
			return nil
		end
		mockQuestieMods.QuestieJourney.zoneMap[16] = { [89001] = true, [3504] = true }
		DB.QuestPointers[89001], DB.QuestPointers[3504] = 1, 1
		Q.GetNumQuestLogEntries = function() return #entries end
		Q.GetInfo = function(i) return entries[i] end
		Q.IsOnQuest = function(id) return quests[id] ~= nil end
		Q.GetNextWaypoint = nil
		Q.GetQuestObjectives = function(id)
			local text = quests[id] and quests[id].objective
			return text and { { text = text, finished = false, numFulfilled = 0, numRequired = 1 } } or {}
		end
		-- Classic Era has only the old global
		local function finished(id) return quests[id] ~= nil and quests[id].finished == true end
		if era then Q.IsComplete, IsQuestComplete = nil, finished else Q.IsComplete, IsQuestComplete = finished, nil end
		s.Core.clearQuestCache(true)

		local npc = s.Core.resolveQuestFinishLocation(2040)
		local function target(id)
			local t = s.Core.resolveActiveQuestNavTarget(id)
			return t and t.mapID or 0, t and t.nx or 0, t and t.ny or 0
		end
		local m, x, y = target(2040)
		expect(npc and m == npc.mapID and x == npc.nx and y == npc.ny,
			name .. ": a finished dungeon quest leads to the one who takes it, not to the dungeon")
		m, x, y = target(373)
		expect(npc and m == npc.mapID and x == npc.nx and y == npc.ny,
			name .. ": so does a dungeon quest with nothing to do but to deliver")
		m, x, y = target(5001)
		expect(m == 1427 and math.abs(x - 0.348) < 0.001 and math.abs(y - 0.853) < 0.001,
			name .. ": the entrance of Blackrock Spire is in the right place of its map (" .. m .. " " .. x .. " " .. y .. ")")
		m, x, y = target(4081)
		expect(m == 1427 and math.abs(x - 0.348) < 0.001 and math.abs(y - 0.853) < 0.001,
			name .. ": and so is that of Blackrock Depths")

		-- Classic Era has no Blackmaw Hold: both are the zone's there
		local counts, summary, groups = s.Core.getZoneQuestCounts(1447), s.Core.getZoneQuestSummary(1447), s.Core.getActiveDungeonGroups(1414)
		local zones = era and 2 or 1
		expect(counts and counts.logActive == 2 and counts.zoneLogActive == zones,
			name .. ": a quest under a dungeon's header is not counted for the zone again")
		expect(summary and summary.logActive == 2 and summary.zoneLogActive == zones, name .. ": nor in the zone's full list")
		expect(#groups == 2 - zones and (era or groups[1].name == "Blackmaw Hold" and #groups[1].quests == 1 and groups[1].entranceMapID == 1447),
			name .. ": it stands under the dungeon's header")
	end
	GetBuildInfo, IsQuestComplete, C_Map.GetMapInfo = old.build, old.done, old.map
	Q.GetInfo, Q.GetNumQuestLogEntries, Q.IsOnQuest, Q.IsComplete = old.info, old.num, old.on, old.complete
	Q.GetNextWaypoint, Q.GetQuestObjectives = old.next, old.objectives
	DB.QueryQuestSingle, Z.GetAreaIdByUiMapId, Z.GetUiMapIdByAreaId = old.query, old.area, old.ui
	mockQuestieMods.QuestieJourney.zoneMap[16] = old.zone
	DB.QuestPointers[89001], DB.QuestPointers[3504] = nil, nil
	mockQuestieDungeons[1583], mockQuestieDungeons[1584] = nil, nil
end)();

-- The tour goes on while the compass is the one that sees the arrival: it stays and shows the next target
(function()
	local old = { build = GetBuildInfo, map = playerMapID, x = playerX, y = playerY, explored = exploredState[1412] }
	WorldMapFrame:Hide()
	for _, build in ipairs({ { "1.60.1", 16001 }, { "1.15.9", 11509 } }) do
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		exploredState[1412] = {}
		playerMapID, playerX, playerY = 1412, 0.5, 0.9
		local s = newSession({ lang = "en", showMinimapPins = false, autoNextWaypoint = true })
		local place = s.Core.getZoneAnalysis(1412).unexplored[1]
		s.Core.setWaypoint(1412, place.nx, place.ny, place.areaName, place.key, true)
		runTimers()
		local hud = NavigatorForeverTrackerHUD
		playerX, playerY = place.nx, place.ny
		exploredState[1412] = { { textureWidth = place.w, textureHeight = place.h, offsetX = place.x, offsetY = place.y } }
		s.Core.clearExploreCache()
		hud._OnUpdate(hud, 0.1)
		expect(s.activeTarget and s.activeTarget.overlayKey ~= place.key and hud:IsShown(),
			(s.isClassicEra and "Classic Era" or "WoW Forever") .. ": the compass stays when the tour goes on to the next place")
		s.Core.clearWaypoint(true)
	end
	GetBuildInfo, playerMapID, playerX, playerY, exploredState[1412] = old.build, old.map, old.x, old.y, old.explored
end)();

-- Hidden Passes & Unmarked Tunnels (Plaguemist Ravine routing fix + World Map/Minimap bonus pins + route pass badge)
(function()
	local old = { build = GetBuildInfo, map = playerMapID, x = playerX, y = playerY }
	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		local s = newSession({ lang = "tr", showMinimapPins = true })
		expect(s.db.showHiddenPasses == false and s.db._migratedPassesOff == true, label .. ": a new player gets the passes and tunnels hidden")
		s.db.showHiddenPasses = true

		-- 1. Plaguemist Ravine runtime graph patch cuts Hinterlands <-> WPL from ~4340 yd to ~1050 yd in both directions!
		local south = { c = 0, x = 350, y = -2650 } -- Hinterlands north of Quel'Danil
		local north = { c = 0, x = 1050, y = -2520 } -- WPL south shore of Darrowmere Lake
		local ydSN = s.Roads.yards(south, north)
		local ydNS = s.Roads.yards(north, south)
		expect(ydSN and ydSN < 2100 and ydNS and ydNS < 2100,
			label .. ": Plaguemist Ravine routes Hinterlands <-> WPL directly (" .. tostring(ydSN) .. " / " .. tostring(ydNS) .. " yd, not ~4340 yd detour)")

		local waySN = s.Roads.way(south, north)
		local wayNS = s.Roads.way(north, south)
		expect(waySN and #waySN >= 3 and wayNS and #wayNS >= 3,
			label .. ": Plaguemist Ravine builds full polyline in both directions")
		local passSN = s.Roads.passesOnPath(waySN)
		local passNS = s.Roads.passesOnPath(wayNS)
		expect(passSN and passSN[1] and passSN[1].id == "plaguemist_ravine"
			and passNS and passNS[1] and passNS[1].id == "plaguemist_ravine",
			label .. ": Roads.passesOnPath detects Plaguemist Ravine in both directions")

		-- 2. Existing unmarked tunnels are also detected on walked routes (Terrorweb Tunnel & The Talondeep Path)
		local twWay = s.Roads.way({ c = 0, x = 2620, y = -2380 }, { c = 0, x = 3100, y = -2900 })
		local twPasses = s.Roads.passesOnPath(twWay)
		expect(twPasses and twPasses[1] and twPasses[1].id == "terrorweb_tunnel",
			label .. ": Roads.passesOnPath detects Terrorweb Tunnel on EPL walk")

		local tdWay = s.Roads.way({ c = 1, x = 2020, y = -770 }, { c = 1, x = 1420, y = -500 })
		local tdPasses = s.Roads.passesOnPath(tdWay)
		expect(tdPasses and tdPasses[1] and tdPasses[1].id == "talondeep_path",
			label .. ": Roads.passesOnPath detects The Talondeep Path on Ashenvale -> Stonetalon walk")

		-- 3. World Map pins render cleanly on The Hinterlands (1425), with tooltips & click-to-navigate toggle
		WorldMapFrame:Show()
		WorldMapFrame:SetMapID(1425)
		runTimers()
		local function visibleHiddenPins()
			local out = {}
			local ov = NavigatorForeverCanvasOverlay
			for _, f in ipairs((ov and ov._children) or {}) do
				if f._passEntry and f:IsShown() then out[#out + 1] = f end
			end
			return out
		end
		local hPins = visibleHiddenPins()
		expect(#hPins == 4, label .. ": The Hinterlands shows 4 hidden pass pins (two into other zones, Jintha'Alor, Overlook Cliffs), got=" .. #hPins)
		local plaguePin = nil
		for _, p in ipairs(hPins) do
			if p._passEntry.pass.id == "plaguemist_ravine" then plaguePin = p end
		end
		expect(plaguePin ~= nil, label .. ": Plaguemist Ravine pin present on The Hinterlands")
		local function captureTooltip(pin)
			local lines = {}
			GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
			GameTooltip.ClearLines = function() lines = {} end
			pin._OnEnter(pin)
			pin._OnLeave(pin)
			GameTooltip.AddLine, GameTooltip.ClearLines = nil, nil
			return table.concat(lines, "\n")
		end
		local tipText = captureTooltip(plaguePin)
		expect(tipText:find("Plaguemist Ravine", 1, true) ~= nil and tipText:find("Western Plaguelands", 1, true) ~= nil,
			label .. ": Plaguemist Ravine tooltip shows name and zone connection")

		plaguePin._OnClick(plaguePin, "LeftButton")
		expect(s.activeTarget and s.activeTarget.label == "Plaguemist Ravine" and s.activeTarget.mapID == 1425,
			label .. ": Left-clicking Plaguemist Ravine pin sets 3D arrow to entrance")
		plaguePin._OnClick(plaguePin, "LeftButton")
		expect(s.activeTarget == nil, label .. ": Left-clicking active hidden pass pin again clears 3D arrow")

		-- 4. Gated pass warning (Stonewrought Pass on Loch Modan 1432) & Forever-only filtering on Winterspring (1452)
		WorldMapFrame:SetMapID(1432)
		runTimers()
		local lmPins, swPin = visibleHiddenPins(), nil
		for _, p in ipairs(lmPins) do if p._passEntry.pass.id == "stonewrought_pass" then swPin = p end end
		expect(#lmPins == 3 and swPin ~= nil,
			label .. ": Loch Modan shows the pin of Stonewrought Pass and both mouths of the Stonesplinter tunnel")
		local swTip = captureTooltip(swPin)
		expect(swTip:find("Key to Searing Gorge", 1, true) ~= nil,
			label .. ": Stonewrought Pass tooltip displays Key to Searing Gorge warning")

		WorldMapFrame:SetMapID(1452)
		runTimers()
		local wsPins = visibleHiddenPins()
		local expectedWs = isEra and 10 or 11 -- the tunnel from Darkwhisper Gorge to Hyjal is Forever's only
		expect(#wsPins == expectedWs,
			label .. ": Winterspring shows " .. expectedWs .. " hidden pass pin(s) (got=" .. #wsPins .. ")")

		-- 5. Toggle off/on hides World Map & Minimap hidden pass pins and reuses pooled frames (zero GC frame leak)
		playerMapID, playerX, playerY = 1425, 0.243, 0.369
		WorldMapFrame:SetMapID(1425)
		s.UI.refreshAll()
		runTimers()
		local function visibleMiniHidden()
			local n = 0
			local mov = NavigatorForeverMinimapOverlay
			for _, f in ipairs((mov and mov._children) or {}) do
				if f._entry and f._entry.kind == "hiddenPass" and f:IsShown() then n = n + 1 end
			end
			return n
		end
		expect(visibleMiniHidden() >= 1, label .. ": Minimap displays nearby Plaguemist Ravine pin")
		local framesBefore = #frames
		s.db.showHiddenPasses = false
		s.UI.refreshAll()
		runTimers()
		expect(#visibleHiddenPins() == 0 and visibleMiniHidden() == 0,
			label .. ": Disabling showHiddenPasses hides both World Map and Minimap hidden pass pins")
		s.db.showHiddenPasses = true
		s.UI.refreshAll()
		runTimers()
		expect(#visibleHiddenPins() == 4 and #frames == framesBefore,
			label .. ": Re-enabling showHiddenPasses restores pins reusing pooled frames (zero new frames)")

		-- 6. Travel.formatPassLine localized output
		expect(s.Travel.formatPassLine(passSN) == "Gizli geçit: Plaguemist Ravine",
			label .. ": Travel.formatPassLine formats Turkish hidden pass badge")
		expect(s.Travel.formatPassLine(twPasses) == "Tünel: Terrorweb Tunnel",
			label .. ": Travel.formatPassLine formats Turkish tunnel badge")

		-- The chat names a pass once for a target: the list only gets shorter while the player walks through them
		do
			local passesOnPath, world, vector = s.Roads.passesOnPath, C_Map.GetWorldPosFromMapPos, CreateVector2D
			CreateVector2D = function(x, y) return { x = x, y = y } end
			C_Map.GetWorldPosFromMapPos = function(id) return 0, id == 1425 and { x = south.x, y = south.y } or { x = north.x, y = north.y } end
			local a, b, c = passSN[1], twPasses[1], tdPasses[1]
			local ahead = { a, b, c }
			s.Roads.passesOnPath = function() return ahead end
			playerMapID, playerX, playerY = 1425, 0.243, 0.369
			local from = #chatLog
			s.Core.setWaypoint(1422, 0.678, 0.845, "Yol", nil, true)
			local function told() -- how often chat has named the last pass so far
				s.Travel.invalidate()
				for _ = 1, 12 do s.Travel.getAdvice(s.activeTarget); runTimers() end
				local n = 0
				for i = from + 1, #chatLog do if chatLog[i]:find(c.name, 1, true) then n = n + 1 end end
				return n
			end
			local first = told()
			ahead = { b, c }
			local second = told()
			ahead = { c }
			local third = told()
			expect(first == 1 and second == 1 and third == 1,
				label .. ": Passes ahead are named in chat once, not again after each one (" .. first .. ", " .. second .. ", " .. third .. ")")
			s.Roads.passesOnPath = passesOnPath

			-- A sibling addon with a newer road engine puts its functions into the shared table: the planner and the arrow use them
			local shared, used, kept = NavigatorForeverRoads, {}, {}
			expect(shared == s.Roads and type(shared.version) == "number" and shared.version >= 1 and shared.version % 1 == 0,
				label .. ": the shared road engine tells its version (" .. tostring(shared.version) .. ")")
			for _, name in ipairs({ "yards", "way", "follow" }) do
				local fn = shared[name]
				kept[name] = fn
				shared[name] = function(...) used[name] = true; return fn(...) end
			end
			s.Core.clearWaypoint(true)
			s.Core.setWaypoint(1422, 0.678, 0.845, "Yol", nil, true)
			s.Travel.invalidate() -- the plan of the same target is kept
			for _ = 1, 12 do s.Travel.getAdvice(s.activeTarget); runTimers() end
			s.Travel.roadHeading(s.activeTarget, 0)
			expect(used.yards and used.way and used.follow, label .. ": functions put into the shared road engine after the login are the ones in use (yards "
				.. tostring(used.yards) .. ", way " .. tostring(used.way) .. ", follow " .. tostring(used.follow) .. ")")
			for name, fn in pairs(kept) do shared[name] = fn end
			C_Map.GetWorldPosFromMapPos, CreateVector2D = world, vector
			s.Core.clearWaypoint(true)
		end

		-- 7. Zero-GC & Memory optimizations: unused overlay table released at login, Vector2D reused across calls
		if isEra then
			expect(s.MAP_OVERLAYS_FOREVER == nil and s.MAP_OVERLAYS_CLASSIC ~= nil,
				label .. ": Unused Forever overlay table is released at login on Classic Era")
		else
			expect(s.MAP_OVERLAYS_CLASSIC == nil and s.MAP_OVERLAYS_FOREVER ~= nil,
				label .. ": Unused Classic overlay table is released at login on WoW Forever")
		end
		local origVec = CreateVector2D
		local vecCalls = 0
		CreateVector2D = function(x, y) vecCalls = vecCalls + 1; return origVec(x, y) end
		for i = 1, 20 do s.Core.getWorldPos(1425, 0.2 + i * 0.01, 0.4) end
		CreateVector2D = origVec
		expect(vecCalls <= 1, label .. ": Core.getWorldPos reuses a single Vector2D across 20 calls (allocs=" .. vecCalls .. ")")

		WorldMapFrame:Hide()
	end
	GetBuildInfo, playerMapID, playerX, playerY = old.build, old.map, old.x, old.y
end)();

-- Every pass and tunnel of the list: complete, placed on the map, its pins not on top of each other, and named on the way
(function()
	local old = { build = GetBuildInfo, tex = C_Texture, map = playerMapID, x = playerX, y = playerY }
	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		C_Texture = { GetAtlasInfo = function(name)
			return (name == "poi-door" or name == "FlightMaster_Cave-Taxi_Frame_Gray" and not isEra) and { width = 32 } or nil
		end }
		local s = newSession({ lang = "en", showHiddenPasses = true, showMinimapPins = true })
		expect(s.db.showHiddenPasses == false and s.db._migratedPassesOff == true, label .. ": a player of 0.6.1, who has them saved as shown, gets them hidden once")
		s.db.showHiddenPasses = true

		local shown, tunnels, broken, seen = 0, 0, {}, {}
		for _, p in ipairs(s.HIDDEN_PASSES) do
			local ok = p.id and not seen[p.id] and (p.kind == "tunnel" or p.kind == "pass") and p.name and #p.entries > 0
				and (p.mx ~= nil) == (p.radius ~= nil) and (p.mx ~= nil) == (p.my ~= nil) and (p.contPos or p.c == 2991)
			for _, key in ipairs({ "link", "desc" }) do ok = ok and (p[key .. "Tr"] or "") ~= "" and (p[key .. "En"] or "") ~= "" end
			for _, e in ipairs(p.entries) do
				ok = ok and (e.sideTr or "") ~= "" and (e.sideEn or "") ~= "" and e.nx > 0.02 and e.nx < 0.98 and e.ny > 0.02 and e.ny < 0.98
			end
			if not ok then broken[#broken + 1] = tostring(p.id) end
			seen[p.id] = true
			if not (isEra and p.foreverOnly) then
				shown = shown + 1
				if p.kind == "tunnel" then tunnels = tunnels + 1 end
			end
		end
		expect(#broken == 0, label .. ": every pass has its texts in both languages and its pins inside the map (" .. table.concat(broken, ", ") .. ")")
		expect(shown == (isEra and 48 or 58) and tunnels == (isEra and 28 or 31), label .. ": " .. shown .. " passes, " .. tunnels .. " of them tunnels")

		local close = {}
		for mapID, list in pairs(s.HIDDEN_PASSES_BY_MAP) do
			for i = 1, #list do
				for j = i + 1, #list do
					local a, b = list[i], list[j]
					if not (isEra and (a.pass.foreverOnly or b.pass.foreverOnly))
						and ((a.nx - b.nx) * 1002) ^ 2 + ((a.ny - b.ny) * 668) ^ 2 < 14 ^ 2 then
						close[#close + 1] = mapID .. ": " .. a.pass.name .. " / " .. b.pass.name
					end
				end
			end
		end
		expect(#close == 0, label .. ": no pass pin covers another one (" .. table.concat(close, ", ") .. ")")

		-- Ways that go through a pass name it, also inside one zone
		local function named(c, x1, y1, x2, y2)
			local way = s.Roads.way({ c = c, x = x1, y = y1 }, { c = c, x = x2, y = y2 })
			local ids = {}
			for _, p in ipairs(way and s.Roads.passesOnPath(way) or {}) do ids[#ids + 1] = p.id end
			return way and table.concat(ids, ",") or "no way"
		end
		local wrong, tried = {}, 0
		for _, t in ipairs({
			{ "plaguewood_tunnel", 0, 3335, -3180, 3385, -3040 }, { "stonesplinter_tunnel", 0, -6020, -2810, -6140, -2930 },
			{ "strahnbrad_uplands", 0, 660, -960, 898, -869 }, { "dalaran_lakeside", 0, 265, 723, -148, 98, true },
			{ "jinthaalor_tunnel", 0, -258, -3660, -310, -3790 }, { "overlook_cliffs", 0, -100, -4330, -202, -4560 },
			{ "excavation_gorge", 0, -4085, -2640, -3702, -2302, true }, { "twilight_grove", 0, -10845, -279, -10400, -420 },
			{ "crystal_shore", 0, -13499, 85, -13623, -295 }, { "kroldok_tunnel", 0, -7560, -3735, -7720, -3690, true },
			{ "bristle_hills", 0, -8420, -3350, -8780, -3770, true }, { "windstead_shore", 0, -7419, -5719, -7290, -5902, true },
			{ "hidden_grove", 1, 7750, -4850, 7600, -4960 }, { "kel_theril_stream", 1, 6433, -3896, 6253, -4189 },
			{ "howling_vale", 1, 3180, -1240, 3250, -1390 }, { "nightsong_riverbank", 1, 2250, -3300, 1734, -3896 },
			{ "shattered_strand_descent", 1, 3690, -5290, 3698, -5560 }, { "eldarath_ravine", 1, 3205, -5471, 2934, -5349 },
			{ "ruined_reaches_canyon", 1, 2727, -6731, 2215, -6390 }, { "drygulch_tunnel", 1, 820, -4830, 850, -4660 },
			{ "merchant_coast_gap", 1, -1402, -3660, -1365, -3852 }, { "northwatch_coast", 1, -2060, -3648, -3002, -4002 },
			{ "charred_vale_canyon", 1, 1581, 1119, 948, 1648 }, { "sishir_canyon", 1, 431, 331, 469, 648 },
			{ "greatwood_path", 1, -60, -402, -165, -231 }, { "brambleblade_tunnel", 1, -3120, -1040, -3200, -900 },
			{ "feral_scar_tunnel", 1, -4920, 1720, -5000, 1580 }, { "scalding_ridge", 1, -5252, -4402, -4373, -4469, true },
			{ "shadowgale_gap", 2991, 3540, 690, 3398, 648, true },
		}) do
			if not (isEra and t[7]) then
				tried = tried + 1
				local got = named(t[2], t[3], t[4], t[5], t[6])
				if got ~= t[1] then wrong[#wrong + 1] = t[1] .. " (" .. got .. ")" end
			end
		end
		expect(tried == (isEra and 22 or 29) and #wrong == 0, label .. ": " .. tried .. " ways through a pass name that pass only (" .. table.concat(wrong, ", ") .. ")")

		-- The tunnels of the roads are no secret: a way through them names nothing, and their tooltip says what they are
		expect(named(0, -4584, -2698, -3500, -2400) == "" and named(0, -6240, 330, -5600, -480) == "" and named(0, -13500, 85, -14350, 430) == "",
			label .. ": the road through Dun Algaz, Coldridge Pass and into Booty Bay names no hidden pass")
		WorldMapFrame:Show()
		local function tipOf(mapID, id)
			WorldMapFrame:SetMapID(mapID)
			runTimers()
			for _, f in ipairs(NavigatorForeverCanvasOverlay._children) do
				if f._passEntry and f:IsShown() and f._passEntry.pass.id == id then
					local lines = {}
					GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
					f._OnEnter(f)
					f._OnLeave(f)
					GameTooltip.AddLine = nil
					return table.concat(lines, "\n")
				end
			end
			return ""
		end
		local road, hidden = tipOf(1434, "booty_bay_tunnel"), tipOf(1425, "jinthaalor_tunnel")
		expect(road:find("Road Tunnel", 1, true) and not road:find("Unmarked", 1, true) and hidden:find("Hidden Tunnel (Unmarked on Map)", 1, true),
			label .. ": the tooltip tells a road tunnel from a hidden one")

		-- Boot prints for a pass, a cave mouth for a tunnel (on Classic Era the door: it has no cave), a mark on those with a warning
		local door = isEra and "poi-door" or "FlightMaster_Cave-Taxi_Frame_Gray"
		local function pictureOk(art, pass)
			local isTunnel = pass ~= nil and pass.kind == "tunnel"
			for _, tex in ipairs(art.pass) do
				if tex:IsShown() ~= (pass ~= nil and not isTunnel) then return false end
			end
			return #art.pass == 8 and art.pass[2]._tex == s.PASS_ART.paper and art.pass[2]._appliedMask ~= nil
				and art.pass[3]._tex == s.PASS_ART.print and art.pass[8]._tex == s.PASS_ART.print
				and art.tunnel:IsShown() == isTunnel and art.tunnel._atlas == door
				and art.warn:IsShown() == (pass ~= nil and pass.warnTr ~= nil) and art.warn._tex == s.PASS_ART.warn
		end
		local count, bad = { pass = 0, tunnel = 0, warn = 0 }, {}
		for mapID in pairs(s.HIDDEN_PASSES_BY_MAP) do
			WorldMapFrame:SetMapID(mapID)
			runTimers()
			for _, f in ipairs(NavigatorForeverCanvasOverlay._children) do
				if f._passEntry and f:IsShown() then
					local p = f._passEntry.pass
					count[p.kind] = count[p.kind] + 1
					if p.warnTr then count.warn = count.warn + 1 end
					if not pictureOk(f._passArt, p) then bad[#bad + 1] = mapID .. ": " .. p.id end
				end
			end
		end
		expect(#bad == 0 and count.pass > 20 and count.tunnel > 20 and count.warn > 2, label .. ": " .. count.pass .. " pass pins, " .. count.tunnel
			.. " tunnel pins and " .. count.warn .. " with a warning show the right picture (" .. table.concat(bad, ", ") .. ")")

		-- The minimap's pins are shared: one that showed a pass shows nothing of it when it stands for a trainer
		local function minimapAt(mapID, x, y)
			playerMapID, playerX, playerY = mapID, x, y
			WorldMapFrame:SetMapID(mapID)
			s.UI.refreshAll()
			runTimers()
			local passes, others, ok = 0, 0, true
			for _, f in ipairs(NavigatorForeverMinimapOverlay._children) do
				if f._entry and f:IsShown() then
					local pass = f._entry.kind == "hiddenPass" and f._entry.data.pass or nil
					if pass then passes = passes + 1 elseif f._passArt then others = others + 1 end
					if f._passArt and not pictureOk(f._passArt, pass) then ok = false end
					if pass and (f._border:IsShown() or f._profIcon:IsShown() or f._plain:IsShown()) then ok = false end
					if f._entry.kind == "profession" and not (f._border:IsShown() and f._profIcon:IsShown()) then ok = false end
				end
			end
			return passes, others, ok
		end
		s.db.showProfessions, s.db.onlyMyProfessions = true, false
		local nearPass, _, passOk = minimapAt(1425, 0.243, 0.369)
		local near = s.PROFESSION_NPCS[1455][1] -- a trainer of Ironforge, with the player on the spot
		local left, reused, reusedOk = minimapAt(1455, near[1], near[2])
		expect(nearPass >= 1 and passOk and left == 0 and reused >= 1 and reusedOk,
			label .. ": a minimap pin shows the pass, and nothing of it once it stands for something else (" .. nearPass .. ", " .. left .. ", " .. reused .. ")")

		-- The switch on the plaque: the picture and number of the passes, a click hides and shows them on the map and the minimap
		local bar = NavigatorForeverZoneInfoBar
		local function passesShown()
			local n, mini = 0, 0
			for _, f in ipairs(NavigatorForeverCanvasOverlay._children) do if f._passEntry and f:IsShown() then n = n + 1 end end
			for _, f in ipairs(NavigatorForeverMinimapOverlay._children) do
				if f:IsShown() and f._entry and f._entry.kind == "hiddenPass" then mini = mini + 1 end
			end
			return n, mini
		end
		minimapAt(1425, 0.243, 0.369)
		local onText = "|A:" .. door .. ":14:14:0:0|a |cffffd1404|r"
		local offText = "|A:" .. door .. ":14:14:0:0:118:112:106|a |cff8c82764|r"
		local n, mini = passesShown()
		expect(n == 4 and mini >= 1 and bar._passBtn:IsShown() and bar._text:GetText():find(onText, 1, true) == 1
			and bar._passBtn._at[1] == "LEFT" and bar._discBtn._at[1] == "RIGHT", label .. ": the plaque counts the passes of The Hinterlands at its left end: " .. bar._text:GetText())
		bar._passBtn._OnClick(bar._passBtn, "RightButton")
		expect(s.db.showHiddenPasses == true, label .. ": a right-click on the passes of the plaque does nothing")
		bar._passBtn._OnClick(bar._passBtn, "LeftButton")
		runTimers()
		n, mini = passesShown()
		expect(s.db.showHiddenPasses == false and n == 0 and mini == 0 and bar._passBtn:IsShown() and bar._text:GetText():find(offText, 1, true) == 1
			and s.db.showDiscovery ~= false, label .. ": a click hides them on the map and the minimap, and the switch stays, dimmed")
		local tip = {}
		GameTooltip.AddLine = function(_, line) tip[#tip + 1] = tostring(line) end
		bar._passBtn._OnEnter(bar._passBtn)
		GameTooltip.AddLine = nil
		bar._passBtn._OnLeave(bar._passBtn)
		expect(tip[1] == "Passes and Tunnels: HIDDEN" and tip[2] == "On this map: 4", label .. ": the switch says what it does: " .. table.concat(tip, " / "))
		bar._passBtn._OnClick(bar._passBtn, "LeftButton")
		runTimers()
		n, mini = passesShown()
		expect(s.db.showHiddenPasses == true and n == 4 and mini >= 1 and bar._text:GetText():find(onText, 1, true) == 1, label .. ": another click brings them back")
		WorldMapFrame:SetMapID(1414)
		runTimers()
		n = passesShown()
		expect(bar._passBtn._at[1] == "RIGHT" and bar._discBtn._at[1] == "LEFT" and n > 20 and bar._text:GetText():find("|cffffd140" .. n .. "|r", 1, true) ~= nil,
			label .. ": on Kalimdor the switch stands at the right end and counts " .. n)
		local none
		for mapID in pairs(s.ZONE_INFO) do if not s.HIDDEN_PASSES_BY_MAP[mapID] then none = none or mapID end end
		if none then
			WorldMapFrame:SetMapID(none)
			runTimers()
			expect(not bar._passBtn:IsShown(), label .. ": a map without a pass (" .. none .. ") has no switch for them")
		end
		WorldMapFrame:Hide()
	end
	GetBuildInfo, C_Texture, playerMapID, playerX, playerY = old.build, old.tex, old.map, old.x, old.y
end)();

-- Major Capital Cities high-precision street graph audit (CityRoads.lua — all 6 capitals on WoW Forever & Classic Era):
-- Real street/bridge/canal/ramp/ring/sewer routing, all 3 user-reported regressions (Undercity + Thunder Bluff),
-- overhead bridge & underground sewer outdoor guards, short (<150 yd) canal routing, city<->continent handoffs,
-- Forever-only Stormwind Harbor gating, and zero-GC exit-distance caching.
(function()
	local old = {
		build = GetBuildInfo, world = C_Map.GetWorldPosFromMapPos, mapPos = C_Map.GetMapPosFromWorldPos,
		vector = CreateVector2D, taxi = C_TaxiMap, map = playerMapID, x = playerX, y = playerY,
	}
	CreateVector2D = function(x, y) return { x = x, y = y } end
	-- Exact UiMapAssignment world bounds { c, xMax, yMax, xMin, yMin } for all 6 capitals
	local cityMaps = {
		[1453] = { 0, -7995.8, 1722.9, -9154.2, -14.6 },   -- Stormwind City
		[1454] = { 1, 2273.9, -3680.6, 1338.5, -5083.2 },  -- Orgrimmar
		[1455] = { 0, -4569.2, -713.6, -5096.8, -1504.2 }, -- Ironforge
		[1456] = { 1, -850.0, 516.7, -1545.8, -527.1 },    -- Thunder Bluff
		[1457] = { 1, 10238.3, 2938.4, 9532.6, 1880.0 },   -- Darnassus
		[1458] = { 0, 1877.9, 873.2, 1237.8, -86.2 },      -- Undercity
	}
	local function cpt(mid, px, py)
		local m = cityMaps[mid]
		return {
			c = m[1], mapID = mid,
			x = m[2] - (py / 100) * (m[2] - m[4]),
			y = m[3] - (px / 100) * (m[3] - m[5]),
		}
	end
	C_Map.GetWorldPosFromMapPos = function(mapID, pos)
		local m = cityMaps[mapID]
		if not m then return old.world(mapID, pos) end
		return m[1], CreateVector2D(m[2] - pos.y * (m[2] - m[4]), m[3] - pos.x * (m[3] - m[5]))
	end
	C_Map.GetMapPosFromWorldPos = function(c, pos, mapID)
		local m = cityMaps[mapID]
		if not m or m[1] ~= c then return old.mapPos(c, pos, mapID) end
		return mapID, CreateVector2D((m[3] - pos.y) / (m[3] - m[5]), (m[2] - pos.x) / (m[2] - m[4]))
	end
	C_TaxiMap = nil

	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		local s = newSession({ lang = "tr" })
		local R, T = s.Roads, s.Travel

		-- 1. Undercity (1458): Outer Canal Ring, 4 Cardinal Slime Bridges, Sewers tunnel, Ruins Main Gate & Tirisfal guard
		playerMapID, playerX, playerY = 1458, 0.521, 0.452
		local ucLegs = T.getLegs({ mapID = 1458, nx = 0.489, ny = 0.696, label = "Apothecarium" })
		expect(ucLegs and #ucLegs == 1 and ucLegs[1].path and #ucLegs[1].path >= 3 and ucLegs[1].path[1].rest < 210,
			label .. ": Undercity West Ring (52.1, 45.2) -> Apothecarium follows Outer Canal Ring (" .. tostring(ucLegs and ucLegs[1].path and math.floor(ucLegs[1].path[1].rest)) .. " yd, not 828 yd)")
		local ucTrade = R.way(cpt(1458, 66.0, 44.0), cpt(1458, 48.9, 69.6))
		expect(ucTrade and #ucTrade >= 4 and ucTrade[1].rest < 360,
			label .. ": Undercity Trade Quarter -> Apothecarium crosses a cardinal slime canal bridge (" .. tostring(ucTrade and math.floor(ucTrade[1].rest)) .. " yd)")
		local ucBrill = R.way(cpt(1458, 66.0, 44.0), { c = 0, x = 2245, y = 240, mapID = 1420 })
		expect(ucBrill and #ucBrill >= 6 and ucBrill[1].rest < 850,
			label .. ": Undercity Trade Quarter -> Brill exits cleanly via Ruins Main Gate (" .. tostring(ucBrill and math.floor(ucBrill[1].rest)) .. " yd)")
		playerMapID, playerX, playerY = 1458, 0.24, 0.41
		T.invalidate()
		local sewLegs = T.getLegs({ mapID = 1458, nx = 0.489, ny = 0.696, label = "Apothecarium" })
		expect(sewLegs and #sewLegs == 1 and sewLegs[1].path and #sewLegs[1].path >= 10 and sewLegs[1].path[1].rest < 900,
			label .. ": Undercity Sewers -> Apothecarium follows the Sewers tunnel (" .. tostring(sewLegs and sewLegs[1].path and math.floor(sewLegs[1].path[1].rest)) .. " yd)")
		expect(not R.inCity({ c = 0, x = 1650, y = 520, mapID = 1420 }),
			label .. ": Tirisfal Glades surface highway above Undercity Sewers is never snapped into Undercity")
		expect(R.yards({ c = 0, x = 2271, y = 277, mapID = 1420 }, { c = 0, x = 1507, y = 576, mapID = 1420 }) < 1100,
			label .. ": Tirisfal Glades surface highway west of Ruins of Lordaeron stays unobstructed")

		-- 2. Thunder Bluff (1456): ALL 6 suspension bridges, mid-bridge anti-snap, Mulgore outdoor guard, and 2 lifts
		playerMapID, playerX, playerY = 1456, 0.570, 0.338
		local tbEastLift = T.getLegs({ mapID = 1456, nx = 0.750, ny = 0.290, label = "Elder Rise" })
		expect(tbEastLift and #tbEastLift == 1 and tbEastLift[1].path and tbEastLift[1].path[1].rest < 220,
			label .. ": Thunder Bluff East Lift (57.0, 33.8) -> Elder Rise crosses North bridge directly (" .. tostring(tbEastLift and tbEastLift[1].path and math.floor(tbEastLift[1].path[1].rest)) .. " yd, no U-turn)")
		playerMapID, playerX, playerY = 1456, 0.630, 0.305
		T.invalidate()
		local tbMidBridge = T.getLegs({ mapID = 1456, nx = 0.750, ny = 0.290, label = "Elder Rise" })
		expect(tbMidBridge and #tbMidBridge == 1 and tbMidBridge[1].path and tbMidBridge[1].path[1].rest < 155,
			label .. ": Thunder Bluff mid-bridge (63.0, 30.5) -> Elder Rise stays on bridge (" .. tostring(tbMidBridge and tbMidBridge[1].path and math.floor(tbMidBridge[1].path[1].rest)) .. " yd, never snaps to Mulgore)")
		expect(not R.inCity({ c = 1, x = -1062, y = -140, mapID = 1412 }),
			label .. ": Mulgore ground directly underneath Thunder Bluff Elder Rise bridge stays outdoors")
		local tbHunter = R.way(cpt(1456, 43.2, 58.0), cpt(1456, 58.0, 82.0))
		local tbHighHunter = R.way(cpt(1456, 58.8, 52.0), cpt(1456, 58.0, 82.0))
		local tbElderS = R.way(cpt(1456, 58.8, 52.0), cpt(1456, 75.5, 29.0))
		local tbSpirit = R.way(cpt(1456, 46.6, 49.5), cpt(1456, 25.0, 22.0))
		expect(tbHunter and tbHunter[1].rest < 320 and tbHighHunter and tbHighHunter[1].rest < 320
			and tbElderS and tbElderS[1].rest < 320 and tbSpirit and tbSpirit[1].rest < 420,
			label .. ": Thunder Bluff reaches Spirit, Elder and Hunter Rise over their suspension bridges")
		local tbBloodhoof = R.way(cpt(1456, 46.6, 49.5), { c = 1, x = -2334, y = -365, mapID = 1412 })
		expect(tbBloodhoof and tbBloodhoof[1].rest < 1800,
			label .. ": Thunder Bluff -> Bloodhoof Village exits cleanly via West Lift (" .. tostring(tbBloodhoof and math.floor(tbBloodhoof[1].rest)) .. " yd)")

		-- 3. Stormwind City (1453): Canal bridges, short <150 yd canal routing, Forever Harbor ramp vs Era exclusion
		local swTradeCath = R.way(cpt(1453, 63.0, 71.0), cpt(1453, 52.0, 48.0))
		expect(swTradeCath and #swTradeCath >= 4 and swTradeCath[1].rest < 420,
			label .. ": Stormwind Trade District -> Cathedral Square crosses NW canal bridge (" .. tostring(swTradeCath and math.floor(swTradeCath[1].rest)) .. " yd)")
		playerMapID, playerX, playerY = 1453, 0.610, 0.680
		local swShortCanal = T.getLegs({ mapID = 1453, nx = 0.560, ny = 0.620, label = "Canal West" })
		expect(swShortCanal and #swShortCanal == 1 and swShortCanal[1].path ~= nil,
			label .. ": Stormwind short (<150 yd) cross-canal route still uses CityRoads bridge path")
		local swHarbor = R.way(cpt(1453, 72.0, 91.0), cpt(1453, 23.0, 25.0))
		local swHarborRamp = R.way(cpt(1453, 52.0, 48.0), cpt(1453, 33.0, 28.0))
		if isEra then
			expect(swHarborRamp and #swHarborRamp <= 3,
				label .. ": Stormwind Harbor nodes are excluded on Classic Era")
		else
			expect(swHarbor and #swHarbor >= 12 and swHarbor[1].rest < 1550 and swHarborRamp and #swHarborRamp >= 6,
				label .. ": Stormwind Main Gate -> Harbor North Pier routes down Cathedral ramp (" .. tostring(swHarbor and math.floor(swHarbor[1].rest)) .. " yd)")
		end
		local swGoldshire = R.way(cpt(1453, 63.0, 71.0), { c = 0, x = -9464, y = 62, mapID = 1429 })
		expect(swGoldshire and swGoldshire[1].rest < 1100,
			label .. ": Stormwind Trade District -> Goldshire exits cleanly via Main Gate (" .. tostring(swGoldshire and math.floor(swGoldshire[1].rest)) .. " yd)")

		-- 4. Orgrimmar (1454): The Drag curve, Front Gate & Back Gate handoffs
		local orgHonor = R.way(cpt(1454, 50.0, 68.0), cpt(1454, 73.0, 28.0))
		expect(orgHonor and #orgHonor >= 6 and orgHonor[1].rest < 680,
			label .. ": Orgrimmar Valley of Strength -> Valley of Honor follows The Drag (" .. tostring(orgHonor and math.floor(orgHonor[1].rest)) .. " yd)")
		local orgFront = R.way(cpt(1454, 50.0, 68.0), { c = 1, x = 315, y = -4740, mapID = 1411 })
		local orgBack = R.way(cpt(1454, 35.0, 74.0), { c = 1, x = 2317, y = -2540, mapID = 1440 })
		expect(orgFront and orgFront[1].rest < 1700 and orgBack and orgBack[1].rest < 3300,
			label .. ": Orgrimmar exits via Front Gate to Durotar and Back Gate to Ashenvale (" .. tostring(orgFront and math.floor(orgFront[1].rest)) .. " / " .. tostring(orgBack and math.floor(orgBack[1].rest)) .. " yd)")

		-- 5. Darnassus (1457): All 5 Bank bridges + Main Gate + Rut'theran Portal
		local darEast = R.way(cpt(1457, 39.5, 41.0), cpt(1457, 62.0, 40.5))
		local darNorthSouth = R.way(cpt(1457, 38.0, 80.0), cpt(1457, 37.0, 16.0))
		local darPortYards = R.yards(cpt(1457, 39.5, 41.0), { c = 1, x = 8799, y = 960, mapID = 1438 })
		local darDolanaar = R.way(cpt(1457, 39.5, 41.0), { c = 1, x = 9888, y = 960, mapID = 1438 })
		expect(darEast and darEast[1].rest < 280 and darNorthSouth and #darNorthSouth >= 5 and darNorthSouth[1].rest < 580,
			label .. ": Darnassus crosses dry Bank Island bridges (East/North/South: " .. tostring(darEast and math.floor(darEast[1].rest)) .. " / " .. tostring(darNorthSouth and math.floor(darNorthSouth[1].rest)) .. " yd)")
		expect(darPortYards and darPortYards < 250 and darDolanaar and darDolanaar[1].rest < 2000,
			label .. ": Darnassus uses Rut'theran Portal (" .. tostring(darPortYards and math.floor(darPortYards)) .. " yd) and Teldrassil Main Gate (" .. tostring(darDolanaar and math.floor(darDolanaar[1].rest)) .. " yd)")

		-- 6. Ironforge (1455): Outer Great Ring & Spoke Bridges around central lava pit + Main Gate exit
		local ifRing = R.way(cpt(1455, 27.0, 12.0), cpt(1455, 76.0, 51.0))
		local ifForgeMil = R.way(cpt(1455, 48.0, 48.0), cpt(1455, 70.0, 87.0))
		local ifOut = R.way(cpt(1455, 30.0, 68.0), { c = 0, x = -5596, y = -482, mapID = 1426 })
		expect(ifRing and #ifRing >= 5 and ifRing[1].rest < 600 and ifForgeMil and #ifForgeMil >= 3 and ifForgeMil[1].rest < 450,
			label .. ": Ironforge routes around Great Ring & spoke bridges avoiding central lava pit (" .. tostring(ifRing and math.floor(ifRing[1].rest)) .. " / " .. tostring(ifForgeMil and math.floor(ifForgeMil[1].rest)) .. " yd)")
		expect(ifOut and ifOut[1].rest < 1300,
			label .. ": Ironforge Commons -> Kharanos exits cleanly via Main Gate (" .. tostring(ifOut and math.floor(ifOut[1].rest)) .. " yd)")

		-- 7. Performance & cache reuse sanity: 400 repeated in-city & city->outside Roads.yards calls trigger 0 heavy pauses
		local pA, pB = cpt(1458, 52.1, 45.2), cpt(1458, 48.9, 69.6)
		local pOut = { c = 0, x = 2245, y = 240, mapID = 1420 }
		local yIn0 = R.yards(pA, pB)
		local yOut0 = R.yards(pA, pOut)
		local pauses = 0
		R.pause = function() pauses = pauses + 1 end
		local t0 = os.clock()
		for _ = 1, 200 do
			assert(R.yards(pA, pB) == yIn0)
			assert(R.yards(pA, pOut) == yOut0)
		end
		local elapsed = os.clock() - t0
		R.pause = nil
		expect(pauses == 0 and elapsed < 2.0,
			label .. ": 400 cached city Roads.yards calls trigger 0 overland pauses (" .. string.format("%.3f", elapsed) .. "s)")
	end

	GetBuildInfo, C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos = old.build, old.world, old.mapPos
	CreateVector2D, C_TaxiMap, playerMapID, playerX, playerY = old.vector, old.taxi, old.map, old.x, old.y
end)();

-- Minimap Right-Click Navigation (Empty Minimap Spot + Questie Minimap Icons + Rotate/Round/Square + Drag/Modifier/Combat Guards)
(function()
	local old = {
		build = GetBuildInfo, cursor = GetCursorPosition, facing = GetPlayerFacing,
		combat = InCombatLockdown, shift = IsShiftKeyDown, ctrl = IsControlKeyDown, alt = IsAltKeyDown,
		foci = _G.GetMouseFoci, shape = mockMiniShape, rot = mockMiniRotate, rad = mockMiniRadius,
		map = playerMapID, x = playerX, y = playerY,
	}
	local curX, curY = 500, 400
	GetCursorPosition = function() return curX, curY end
	playerMapID, playerX, playerY = 1429, 0.50, 0.50
	mockMiniRadius = 180

	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label = build[3] and "Classic Era" or "WoW Forever"
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		InCombatLockdown = function() return false end
		IsShiftKeyDown = function() return false end
		IsControlKeyDown = function() return false end
		IsAltKeyDown = function() return false end
		GetPlayerFacing = function() return 0 end
		_G.GetMouseFoci = nil
		mockMiniRotate = false
		mockMiniShape = "ROUND"

		local edgeButtons = { "LFGMinimapFrame", "MiniMapBattlefieldFrame", "MiniMapTracking" }
		for _, name in ipairs(edgeButtons) do
			local b = CreateFrame("Button", name, Minimap)
			_G[name] = b
			b:SetFrameLevel(12)
		end
		local s = newSession({ lang = "tr" })
		local mov = _G.NavigatorForeverMinimapOverlay
		if build[3] then
			local under = 0
			for _, name in ipairs(edgeButtons) do if _G[name]:GetFrameLevel() <= mov:GetFrameLevel() then under = under + 1 end end
			expect(under == 0, label .. ": The game's own minimap buttons stay above the overlay that takes right-clicks (" .. under .. " under it)")
		end
		for _, name in ipairs(edgeButtons) do _G[name] = nil end
		expect(mov and mov._mouseClick == true and mov._mouseMotion == false and mov._propMotion == true and mov._passThrough ~= nil,
			label .. ": Minimap overlay captures RightButton only while passing LeftButton/MiddleButton/hover through")

		-- 1. Empty Minimap Right-Click (East + North of Minimap center 500, 400)
		curX, curY = 545, 445 -- +45 px E, +45 px N (half=90 px -> +90 yd E, +90 yd N)
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget and s.activeTarget.mapID == 1429 and s.activeTarget.nx > 0.50 and s.activeTarget.ny < 0.50,
			label .. ": Right-clicking empty Minimap sets 3D arrow east & north of player")

		-- 2. Round Minimap transparent corner outside circle (r=90 px -> corner +80, +80 = 113 px > 90 px) is ignored
		s.Core.clearWaypoint(true)
		curX, curY = 580, 480
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget == nil,
			label .. ": Right-clicking transparent corner outside Round Minimap does not set a waypoint")

		-- 3. Square Minimap accepts the exact same corner (+80, +80 <= 90 px half-side)
		mockMiniShape = "SQUARE"
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget and s.activeTarget.mapID == 1429 and s.activeTarget.nx > 0.50 and s.activeTarget.ny < 0.50,
			label .. ": Right-clicking corner of Square Minimap sets 3D arrow accurately")

		-- 4. Rotate Minimap = ON, facing West (+pi/2): clicking straight UP (+0, +45) navigates due WEST (nx < 0.50, ny == 0.50)
		s.Core.clearWaypoint(true)
		mockMiniRotate = true
		GetPlayerFacing = function() return math.pi / 2 end
		curX, curY = 500, 445
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget and s.activeTarget.mapID == 1429
			and s.activeTarget.nx < 0.495 and math.abs(s.activeTarget.ny - 0.50) < 0.002,
			label .. ": Rotated Minimap (facing West) right-click UP navigates due West")
		mockMiniRotate = false
		GetPlayerFacing = function() return 0 end

		-- 5. Questie Minimap icon Right-Click sets exact quest label/coords and second Right-Click toggles it off
		s.Core.clearWaypoint(true)
		local qMiniIcon = {
			miniMapIcon = true, hidden = false, x = 48.2, y = 55.4, UiMapID = 1429,
			IsShown = function() return true end, IsVisible = function() return true end,
			IsMouseOver = function() return true end,
			data = { Id = 777, Type = "complete", Name = "Marshal Dughan", QuestData = { name = "Kobold Camp Cleanup" } },
		}
		_G.GetMouseFoci = function() return { qMiniIcon } end
		curX, curY = 510, 410
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget and s.activeTarget.mapID == 1429
			and math.abs(s.activeTarget.nx - 0.482) < 0.001 and math.abs(s.activeTarget.ny - 0.554) < 0.001
			and (s.activeTarget.label or ""):find("Kobold Camp Cleanup", 1, true) ~= nil,
			label .. ": Right-clicking a Questie minimap icon navigates to its exact quest coordinates and name")
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget == nil,
			label .. ": Right-clicking the active Questie minimap icon a second time clears the waypoint")
		_G.GetMouseFoci = nil

		-- A click beyond the edge of the city's map lands on the map outside, not on the city's edge
		do
			local world, mapPos, vector, at, size = C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D, C_Map.GetMapInfoAtPosition, C_Map.GetMapWorldSize
			local maps = { [1414] = { 10000, 10000, 20000 }, [1454] = { 3000, 2000, 1000 }, [1411] = { 2700, 1400, 1000 } } -- north, west edge, yards
			CreateVector2D = function(x, y) return { x = x, y = y } end
			C_Map.GetMapWorldSize = function(id) local m = maps[id]; if m then return m[3], m[3] end end
			C_Map.GetWorldPosFromMapPos = function(id, pos)
				local m = maps[id]
				if m then return 1, CreateVector2D(m[1] - pos.y * m[3], m[2] - pos.x * m[3]) end
			end
			C_Map.GetMapPosFromWorldPos = function(c, pos, id)
				local m = maps[id]
				if m and c == 1 then return id, CreateVector2D((m[2] - pos.y) / m[3], (m[1] - pos.x) / m[3]) end
			end
			C_Map.GetMapInfoAtPosition = function() return { mapID = 1411 } end
			playerMapID, playerX, playerY = 1454, 0.98, 0.5
			s.Core.clearWaypoint(true)
			curX, curY = 545, 400 -- 90 yards east: 70 beyond the city's map
			mov._OnMouseDown(mov, "RightButton")
			mov._OnMouseUp(mov, "RightButton")
			local t = s.activeTarget
			expect(t and t.mapID == 1411 and math.abs(t.nx - 0.47) < 0.01 and math.abs(t.ny - 0.20) < 0.01,
				label .. ": Right-clicking the Minimap beyond the city's map sets the spot outside the city (" .. tostring(t and t.mapID) .. ")")
			C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos, CreateVector2D, C_Map.GetMapInfoAtPosition, C_Map.GetMapWorldSize = world, mapPos, vector, at, size
			playerMapID, playerX, playerY = 1429, 0.50, 0.50
			s.Core.clearWaypoint(true)
		end

		-- 6. Drag guard (>6 px move) & Modifier key guard (Shift/Ctrl/Alt) ignore accidental clicks
		curX, curY = 520, 420
		mov._OnMouseDown(mov, "RightButton")
		curX, curY = 535, 420 -- dragged 15 px
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget == nil,
			label .. ": Dragging RightButton >6 px on Minimap does not place an accidental waypoint")
		IsShiftKeyDown = function() return true end
		curX, curY = 520, 420
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget == nil,
			label .. ": Shift+Right-Click on Minimap is ignored so modifier shortcuts stay intact")
		IsShiftKeyDown = function() return false end

		-- 7. Settings toggle disables Right-Click cleanly; combat /reload defers SetPassThroughButtons until combat ends
		s.db.minimapRightClickNav = false
		s.UI.refreshAll()
		expect(mov._mouseClick == false, label .. ": Disabling minimapRightClickNav turns off overlay right-click capture")
		mov._OnMouseDown(mov, "RightButton")
		mov._OnMouseUp(mov, "RightButton")
		expect(s.activeTarget == nil, label .. ": Right-click does nothing while minimapRightClickNav is disabled")

		-- A settings refresh in combat: the overlay is set up already, so nothing the game blocks in combat is called again
		s.db.minimapRightClickNav = true
		combatBlocked = 0
		InCombatLockdown = function() return true end
		local okC, errC = pcall(s.UI.refreshAll)
		expect(okC and combatBlocked == 0 and mov._mouseClick == true,
			label .. ": Refreshing the settings in combat calls nothing the game blocks on the Minimap overlay: " .. tostring(errC))

		-- Combat-lockdown reload safety: SetPassThroughButtons is never called in combat and activates after PLAYER_REGEN_ENABLED
		local sc = newSession({ lang = "tr" })
		local movC = _G.NavigatorForeverMinimapOverlay
		expect(movC and movC._mouseClick == false and movC._passThrough == nil and combatBlocked == 0,
			label .. ": In-combat login defers SetPassThroughButtons and keeps overlay click-disabled so LeftButton is never blocked")
		InCombatLockdown = function() return false end
		fire("PLAYER_REGEN_ENABLED")
		expect(movC._mouseClick == true and movC._passThrough ~= nil and movC._propMotion == true,
			label .. ": Leaving combat applies SetPassThroughButtons and enables Minimap right-click navigation cleanly")
	end

	GetBuildInfo, GetCursorPosition, GetPlayerFacing = old.build, old.cursor, old.facing
	InCombatLockdown, IsShiftKeyDown, IsControlKeyDown, IsAltKeyDown = old.combat, old.shift, old.ctrl, old.alt
	_G.GetMouseFoci, mockMiniShape, mockMiniRotate, mockMiniRadius = old.foci, old.shape, old.rot, old.rad
	playerMapID, playerX, playerY = old.map, old.x, old.y
end)();

-- Rebuilt road network & Roads.lua routing quality (WoW Forever 1.60.1 & Classic Era 1.15.9)
(function()
	local old = { build = GetBuildInfo }
	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		local s = newSession({ lang = "tr" })
		local R = s.Roads

		-- Orgrimmar back gate exit (gate_b fixed y = -3885, not -4885) routes north cleanly to Ashenvale
		local orgAshen = R.yards({ c = 1, x = 1620, y = -4370, mapID = 1454 }, { c = 1, x = 2400, y = -2800 })
		expect(orgAshen and orgAshen < 3200, label .. ": Orgrimmar -> Ashenvale uses fixed gate_b cleanly (" .. tostring(orgAshen) .. " yd)")

		-- Silithus geodesic road & Cenarion Hold ramp connectivity
		local silWay = R.way({ c = 1, x = -6810, y = 755 }, { c = 1, x = -6280, y = -630 })
		local silAq = R.way({ c = 1, x = -6810, y = 755 }, { c = 1, x = -8080, y = 1520 })
		expect(silWay and #silWay >= 10 and silWay[1].rest < 2000, label .. ": Silithus Cenarion Hold -> Valor's Rest follows geodesic highway")
		expect(silAq and #silAq >= 10 and silAq[1].rest < 2200, label .. ": Silithus Cenarion Hold -> Scarab Wall follows geodesic highway")

		-- Newly linked lifts/dams/tunnels/aviaries are all connected
		local damYd = R.yards({ c = 0, x = -5390, y = -2960 }, { c = 0, x = -4698, y = -3545 })
		local bbYd = R.yards({ c = 0, x = -14150, y = 270 }, { c = 0, x = -14340, y = 445 })
		local fwYd = R.yards({ c = 1, x = -5320, y = -2450 }, { c = 1, x = -5440, y = -2430 })
		local apYd = R.yards({ c = 0, x = 280, y = -2005 }, { c = 0, x = -635, y = -4560 })
		expect(damYd and damYd < 2200, label .. ": Stonewrought Dam links Loch Modan east/west (" .. tostring(damYd) .. " yd)")
		expect(bbYd and bbYd < 800, label .. ": Booty Bay tunnel & town walk connect to pier (" .. tostring(bbYd) .. " yd)")
		expect(fwYd and fwYd < 800, label .. ": Freewind Post lift connects Shimmering Flats to mesa (" .. tostring(fwYd) .. " yd)")
		expect(apYd and apYd < 4500, label .. ": Aerie Peak gryphon aviary connects to Hinterlands (" .. tostring(apYd) .. " yd)")

		-- A search paused for a frame keeps its own city distances while another addon (GoldLoop Forever) asks for a way
		do
			local from, to = { c = 1, x = 1620, y = -4370, mapID = 1454 }, { c = 1, x = 2400, y = -2800 }
			local tb, mulgore = { c = 1, x = -1196, y = 10, mapID = 1456 }, { c = 1, x = -2300, y = -400 }
			for i = 1, 4 do R.yards({ c = 1, x = -440, y = -2600 }, { c = 1, x = -2300 - 500 * i, y = -2000 }) end -- forget the search for it
			local oldPause, mine, paused, got = R.pause, false, 0, nil
			R.pause = function() if mine then paused = paused + 1; coroutine.yield() end end
			local co = coroutine.create(function() got = R.yards(from, to) end)
			while coroutine.status(co) ~= "dead" do
				mine = true
				local ok, err = coroutine.resume(co)
				mine = false
				if not ok then error(err) end
				if coroutine.status(co) ~= "dead" then R.yards(tb, mulgore) end
			end
			R.pause = oldPause
			expect(paused > 0 and got and math.abs(got - orgAshen) < 0.1, label .. ": A paused way out of a city is not spoilt by another call ("
				.. tostring(got) .. " yd, " .. paused .. " pauses)")
		end

		if not isEra then
			local zepYd = R.yards({ c = 2991, x = 2190, y = 1320 }, { c = 2991, x = 1998, y = 1002 })
			expect(zepYd and zepYd < 1000, label .. ": Valanaar Horde skyboat pier connects on Zephras Isle (" .. tostring(zepYd) .. " yd)")
		end
	end
	GetBuildInfo = old.build
end)();

-- Flight Map (TaxiFrame) estimated & live-learned flight duration tooltip (WoW Forever 1.60.1 & Classic Era 1.15.9)
(function()
	local old = {
		build = GetBuildInfo, taxi = C_TaxiMap, num = NumTaxiNodes, getType = TaxiNodeGetType,
		getName = TaxiNodeName, routes = GetNumRoutes, getSlot = TaxiGetNodeSlot,
		onEnter = TaxiNodeOnButtonEnter, take = TakeTaxiNode, onTaxi = UnitOnTaxi,
		dead = UnitIsDeadOrGhost, combat = InCombatLockdown, secret = issecretvalue,
		addLine = GameTooltip.AddLine, showTip = GameTooltip.Show,
		map = playerMapID, x = playerX, y = playerY, worldPos = C_Map.GetWorldPosFromMapPos,
		faction = UnitFactionGroup, vector = CreateVector2D,
	}
	UnitFactionGroup = function() return "Alliance" end
	CreateVector2D = function(x, y) return { x = x, y = y } end

	local mockTaxiNodes, mockRoutes, mockHops = {}, {}, {}
	local onTaxiNow = false
	local tipLines, tipShown = {}, false

	NumTaxiNodes = function() return #mockTaxiNodes end
	TaxiNodeGetType = function(slot) return mockTaxiNodes[slot] and mockTaxiNodes[slot].state or "NONE" end
	TaxiNodeName = function(slot) return mockTaxiNodes[slot] and mockTaxiNodes[slot].name or nil end
	GetNumRoutes = function(slot) return mockRoutes[slot] or 0 end
	TaxiGetNodeSlot = function(slot, i, isSrc)
		local h = mockHops[slot] and mockHops[slot][i]
		return h and (isSrc and h[1] or h[2]) or nil
	end
	UnitOnTaxi = function() return onTaxiNow end
	UnitIsDeadOrGhost = function() return false end
	TaxiNodeOnButtonEnter = function(btn)
		tipLines = {}
		tipShown = true
		GameTooltip._shown = true
		local idx = btn:GetID()
		tipLines[#tipLines + 1] = tostring(TaxiNodeName(idx))
		if TaxiNodeGetType(idx) == "REACHABLE" then
			tipLines[#tipLines + 1] = "Cost: 1s 10c"
		end
	end
	TakeTaxiNode = function(slot) return slot end
	GameTooltip.AddLine = function(_, text) tipLines[#tipLines + 1] = tostring(text) end
	GameTooltip.Show = function(self) self._shown = true; tipShown = true end

	local function makeSlotBtn(id)
		return { GetID = function() return id end }
	end

	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		-- Re-install base global functions fresh per session so hooksecurefunc hooks cleanly each pass
		TaxiNodeOnButtonEnter = function(btn)
			tipLines = {}
			tipShown = true
			GameTooltip._shown = true
			local idx = btn:GetID()
			tipLines[#tipLines + 1] = tostring(TaxiNodeName(idx))
			if TaxiNodeGetType(idx) == "REACHABLE" then
				tipLines[#tipLines + 1] = "Cost: 1s 10c"
			end
		end
		TakeTaxiNode = function(slot) return slot end

		-- Setup Stormwind (2) -> Ironforge (6) direct, Stormwind (2) -> Menethil (7) via Ironforge (2 hops),
		-- plus distant node Aerie Peak (43)
		mockTaxiNodes = {
			[1] = { id = 2,  name = "Stormwind, Elwynn",           state = "CURRENT",   wx = -8835, wy = 490 },
			[2] = { id = 6,  name = "Ironforge, Dun Morogh",       state = "REACHABLE", wx = -4821, wy = -1152 },
			[3] = { id = 7,  name = "Menethil Harbor, Wetlands",   state = "REACHABLE", wx = -3793, wy = -782 },
			[4] = { id = 43, name = "Aerie Peak, The Hinterlands", state = "DISTANT",   wx = 282,   wy = -2005 },
		}
		mockRoutes = { [1] = 0, [2] = 1, [3] = 2, [4] = 0 }
		mockHops = {
			[2] = { { 1, 2 } },
			[3] = { { 1, 2 }, { 2, 3 } },
		}
		C_TaxiMap = {
			GetTaxiNodesForMap = function(cm)
				if cm ~= 1415 then return {} end
				local out = {}
				for idx, n in ipairs(mockTaxiNodes) do
					out[idx] = { nodeID = n.id, name = n.name, faction = 2, position = { x = 0.5, y = 0.5 } }
				end
				return out
			end,
			GetAllTaxiNodes = function(cm)
				if cm ~= 1415 then return {} end
				local out = {}
				for idx, n in ipairs(mockTaxiNodes) do
					local st = n.state == "CURRENT" and 0 or (n.state == "REACHABLE" and 1 or 2)
					out[idx] = { nodeID = n.id, slotIndex = idx, name = n.name, state = st, position = { x = 0.5, y = 0.5 } }
				end
				return out
			end,
		}
		-- World position stub mapping player at Ironforge when landing
		local playerWorldX, playerWorldY = -8835, 490
		C_Map.GetWorldPosFromMapPos = function(mapID, pos)
			if mapID == 1455 then return 0, { x = playerWorldX, y = playerWorldY } end
			if mapID == 1415 then return 0, { x = -4821, y = -1152 } end
			return old.worldPos(mapID, pos)
		end

		local s = newSession({ lang = "tr" })
		fire("TAXIMAP_OPENED")

		-- 1. Direct flight hover shows DB2 3D spline duration right beneath Cost line (Forever 259s = 4 dk 19 sn; Era 258s = 4 dk 18 sn)
		TaxiNodeOnButtonEnter(makeSlotBtn(2))
		local expectSwIf = isEra and "Tahmini uçus: ~4 dk 18 sn" or "Tahmini uçus: ~4 dk 19 sn"
		expect(#tipLines == 3 and tipLines[3] == expectSwIf and tipShown,
			label .. ": Direct flight tooltip shows DB2 spline duration below Cost (" .. tostring(tipLines[3]) .. ")")

		-- 2. Multi-hop flight hover sums exact hops via TaxiGetNodeSlot and appends transfer count
		TaxiNodeOnButtonEnter(makeSlotBtn(3))
		local expectSwMen = isEra and "Tahmini uçus: ~6 dk 27 sn (1 aktarma)" or "Tahmini uçus: ~6 dk 28 sn (1 aktarma)"
		expect(#tipLines == 3 and tipLines[3] == expectSwMen,
			label .. ": Multi-hop flight tooltip sums hops and shows transfer count (" .. tostring(tipLines[3]) .. ")")

		-- 3. English locale formatting
		s.lang = "en"
		TaxiNodeOnButtonEnter(makeSlotBtn(3))
		local expectEn = isEra and "Est. flight: ~6m 27s (1 stop)" or "Est. flight: ~6m 28s (1 stop)"
		expect(#tipLines == 3 and tipLines[3] == expectEn,
			label .. ": English Flight Map tooltip formats cleanly (" .. tostring(tipLines[3]) .. ")")
		s.lang = "tr"

		-- 4. CURRENT and DISTANT nodes never receive a flight duration line
		TaxiNodeOnButtonEnter(makeSlotBtn(1))
		expect(#tipLines == 1, label .. ": CURRENT flight master node adds no duration line")
		TaxiNodeOnButtonEnter(makeSlotBtn(4))
		expect(#tipLines == 1, label .. ": DISTANT flight master node adds no duration line")

		-- 5. Disabling showFlightTimes suppresses the tooltip line
		s.db.showFlightTimes = false
		TaxiNodeOnButtonEnter(makeSlotBtn(2))
		expect(#tipLines == 2, label .. ": showFlightTimes=false suppresses flight duration tooltip")
		s.db.showFlightTimes = true

		-- 6. Live flight learning: TakeTaxiNode -> PLAYER_CONTROL_LOST -> 252s flight -> PLAYER_CONTROL_GAINED near Ironforge
		playerMapID, playerX, playerY = 1455, 0.5, 0.5
		playerWorldX, playerWorldY = -4821, -1152 -- right at Ironforge flight master
		TakeTaxiNode(2)
		fire("TAXIMAP_CLOSED")
		onTaxiNow = true
		fire("PLAYER_CONTROL_LOST")
		clock = clock + 252
		onTaxiNow = false
		fire("PLAYER_CONTROL_GAINED")
		local flavor = isEra and "era" or "forever"
		expect(s.db.flightTimes and s.db.flightTimes[flavor] and s.db.flightTimes[flavor]["2:6"] == 252,
			label .. ": Completing flight records exact measured duration (252s) in SavedVariables")

		-- Subsequent hover displays exact measured time (without ~) and updates multi-hop total too!
		fire("TAXIMAP_OPENED")
		TaxiNodeOnButtonEnter(makeSlotBtn(2))
		expect(tipLines[3] == "Uçus süresi: 4 dk 12 sn",
			label .. ": Learned flight displays exact time without tilde (" .. tostring(tipLines[3]) .. ")")
		TaxiNodeOnButtonEnter(makeSlotBtn(3))
		expect(tipLines[3] == "Tahmini uçus: ~6 dk 21 sn (1 aktarma)",
			label .. ": Multi-hop flight blends learned hop (252s) + DB2 hop (129s) = 6 dk 21 sn (" .. tostring(tipLines[3]) .. ")")

		-- 7. Early dismount ("Request Stop" > 260 yd away from destination) does NOT pollute saved duration
		playerWorldX, playerWorldY = -7500, -1000 -- far away from Ironforge (-4821, -1152)
		TakeTaxiNode(2)
		onTaxiNow = true
		fire("PLAYER_CONTROL_LOST")
		clock = clock + 90
		onTaxiNow = false
		fire("PLAYER_CONTROL_GAINED")
		expect(s.db.flightTimes[flavor]["2:6"] == 252,
			label .. ": Early dismount far from destination preserves previously learned duration (252s)")

		-- A flight that ends where the game tells no position is not kept as an exact time
		s.db.flightTimes[flavor]["2:6"] = nil
		TakeTaxiNode(2)
		onTaxiNow = true
		fire("PLAYER_CONTROL_LOST")
		clock = clock + 90
		onTaxiNow = false
		playerMapID = nil
		fire("PLAYER_CONTROL_GAINED")
		expect(s.db.flightTimes[flavor]["2:6"] == nil, label .. ": A flight whose end is not seen keeps no time")
		playerMapID = 1455
		s.db.flightTimes[flavor]["2:6"] = 252

		-- 8. Combat lockdown & secret slot safety (zero Lua errors)
		InCombatLockdown = function() return true end
		issecretvalue = function(v) return v == 99 end
		local okSec = pcall(function()
			TaxiNodeOnButtonEnter(makeSlotBtn(99))
			TaxiNodeOnButtonEnter(makeSlotBtn(2))
		end)
		expect(okSec == true, label .. ": Taxi tooltip hook is secret-safe and combat-safe")
		InCombatLockdown, issecretvalue = old.combat, old.secret
	end

	GetBuildInfo, C_TaxiMap, NumTaxiNodes, TaxiNodeGetType = old.build, old.taxi, old.num, old.getType
	TaxiNodeName, GetNumRoutes, TaxiGetNodeSlot = old.getName, old.routes, old.getSlot
	TaxiNodeOnButtonEnter, TakeTaxiNode, UnitOnTaxi = old.onEnter, old.take, old.onTaxi
	UnitIsDeadOrGhost, InCombatLockdown, issecretvalue = old.dead, old.combat, old.secret
	GameTooltip.AddLine, GameTooltip.Show = old.addLine, old.showTip
	playerMapID, playerX, playerY, C_Map.GetWorldPosFromMapPos = old.map, old.x, old.y, old.worldPos
	UnitFactionGroup, CreateVector2D = old.faction, old.vector
end)();

-- Continent Hidden Passes (Kalimdor 1414 & EK 1415) and Directional Zone Entrances (WoW Forever 1.60.1 & Classic Era 1.15.9)
(function()
	local old = { build = GetBuildInfo }
	-- Zones whose map has another frame on each client (world yards: south, east, north, west; the game's UiMapAssignment)
	local FRAMES = {
		[1412] = { forever = { -3835.4, -3675.0, 266.7, 2479.2 }, era = { -3697.9, -3089.6, -272.9, 2047.9 } }, -- Mulgore
		[1423] = { forever = { 825.0, -6558.3, 3691.7, -2256.2 }, era = { 1218.8, -6056.2, 3800.0, -2185.4 } }, -- Eastern Plaguelands
		[1433] = { forever = { -10022.9, -3852.1, -8575.0, -1681.2 }, era = { -10022.9, -3741.7, -8575.0, -1570.8 } }, -- Redridge Mountains
		[1453] = { forever = { -9154.2, -14.6, -7995.8, 1722.9 }, era = { -9175.2, 36.7, -8278.9, 1381.0 } }, -- Stormwind City
	}
	local placeOnForever = {}
	for _, build in ipairs({ { "1.60.1", 16001, false }, { "1.15.9", 11509, true } }) do
		local label, isEra = build[3] and "Classic Era" or "WoW Forever", build[3]
		GetBuildInfo = function() return build[1], "1", "", build[2] end
		local s = newSession({ lang = "tr", showHiddenPasses = true, _migratedPassesOff = true, showZoneEntrances = true })
		expect(s.db.showHiddenPasses == true, label .. ": passes the player turned on are still on after the next login")

		-- A pin on such a map stands at the same place in the world on both clients
		local checked, moved = 0, {}
		for mapID, frame in pairs(FRAMES) do
			local f = isEra and frame.era or frame.forever
			for _, lists in ipairs({ s.ZONE_ENTRANCES_BY_MAP, s.HIDDEN_PASSES_BY_MAP }) do
				for _, ent in ipairs(lists[mapID] or {}) do
					if not (ent.foreverOnly or (ent.pass and ent.pass.foreverOnly)) then
						local key = mapID .. (ent.en or (ent.pass.name .. ent.sideEn))
						local x, y = f[3] - ent.ny * (f[3] - f[1]), f[4] - ent.nx * (f[4] - f[2])
						local there = placeOnForever[key]
						if not isEra then
							placeOnForever[key] = { x, y }
						else
							checked = checked + 1
							if not there or math.abs(there[1] - x) > 12 or math.abs(there[2] - y) > 12 then moved[#moved + 1] = key end
						end
					end
				end
			end
		end
		for mapID, frame in pairs(FRAMES) do
			local f = isEra and frame.era or frame.forever
			for _, d in ipairs(s.DUNGEONS[mapID] or {}) do
				local key, x, y = mapID .. d[3], f[3] - d[2] * (f[3] - f[1]), f[4] - d[1] * (f[4] - f[2])
				local there = placeOnForever[key]
				if not isEra then
					placeOnForever[key] = { x, y }
				else
					checked = checked + 1
					if not there or math.abs(there[1] - x) > 12 or math.abs(there[2] - y) > 12 then moved[#moved + 1] = key end
				end
			end
		end
		if isEra then
			expect(checked >= 14 and #moved == 0, label .. ": " .. checked .. " entrance, pass and dungeon pins stand at the same place as on Forever ("
				.. table.concat(moved, ", ") .. ")")
		end

		-- Bounds sanity across every single Zone Entrance coordinate in Data.lua
		local totalBorders, outOfBounds = 0, 0
		for _, list in pairs(s.ZONE_ENTRANCES_BY_MAP or {}) do
			for _, ent in ipairs(list) do
				totalBorders = totalBorders + 1
				if ent.nx < 0.02 or ent.nx > 0.98 or ent.ny < 0.02 or ent.ny > 0.98 then
					outOfBounds = outOfBounds + 1
				end
			end
		end
		local crossings, plateau = 0, 0
		for _, z in ipairs(s.ZONE_ENTRANCES) do if not (isEra and z.foreverOnly) then crossings = crossings + 1 end end
		for _, ent in ipairs(s.ZONE_ENTRANCES_BY_MAP[1412] or {}) do
			if (ent.toMapID == 1442 or ent.toMapID == 1443) and ent.foreverOnly then plateau = plateau + 1 end
		end
		expect(crossings == (isEra and 47 or 54) and plateau == 2,
			label .. ": " .. crossings .. " zone crossings, two of them Forever's from Skywatcher Plateau in Mulgore")
		expect(totalBorders >= 100 and outOfBounds == 0,
			label .. ": All " .. totalBorders .. " directed zone entrance pins sit cleanly inside [0.02..0.98]")

		local function visibleHidden()
			local out = {}
			local ov = NavigatorForeverCanvasOverlay
			for _, f in ipairs((ov and ov._children) or {}) do
				if f._passEntry and f:IsShown() then out[#out + 1] = f end
			end
			return out
		end
		local function visibleEntrances()
			local out = {}
			local ov = NavigatorForeverCanvasOverlay
			for _, f in ipairs((ov and ov._children) or {}) do
				if f._entrance and f:IsShown() then out[#out + 1] = f end
			end
			return out
		end

		-- 1. Continent maps show Hidden Passes (Kalimdor: 29 Forever / 25 Era; EK: 28 / 23)
		WorldMapFrame:Show()
		WorldMapFrame:SetMapID(1414)
		runTimers()
		local kalHP = visibleHidden()
		local wantKalHP, wantEkHP = isEra and 25 or 29, isEra and 23 or 28
		expect(#kalHP == wantKalHP, label .. ": Kalimdor continent map shows " .. wantKalHP .. " hidden passes (got=" .. #kalHP .. ")")

		-- Left-click on a continent hidden-pass pin opens its zone map; Right-click sets 3D arrow directly to it
		local firstHP = kalHP[1]
		firstHP._OnClick(firstHP, "LeftButton")
		expect(WorldMapFrame:GetMapID() == firstHP._passEntry.openMapID,
			label .. ": Left-clicking continent hidden-pass pin opens its zone map (" .. tostring(firstHP._passEntry.openMapID) .. ")")
		WorldMapFrame:SetMapID(1414)
		runTimers()
		firstHP = visibleHidden()[1]
		firstHP._OnClick(firstHP, "RightButton")
		expect(s.activeTarget and s.activeTarget.mapID == firstHP._passEntry.openMapID,
			label .. ": Right-clicking continent hidden-pass pin sets 3D arrow waypoint to the pass")
		s.Core.clearWaypoint(true)

		WorldMapFrame:SetMapID(1415)
		runTimers()
		expect(#visibleHidden() == wantEkHP, label .. ": Eastern Kingdoms continent map shows " .. wantEkHP .. " hidden passes (got=" .. #visibleHidden() .. ")")

		-- 2. Directional Zone Entrances on Kalimdor & EK zones (+ Forever-only Riverglades / Shen'dralas filtering)
		WorldMapFrame:SetMapID(1413) -- The Barrens: 7 border crossings
		runTimers()
		local barEnt = visibleEntrances()
		expect(#barEnt == 7, label .. ": The Barrens displays 7 directional Zone Entrance pins (got=" .. #barEnt .. ")")

		WorldMapFrame:SetMapID(1449) -- Un'Goro Crater: Silithus (1451) + Tanaris (1446)
		runTimers()
		local ugEnt = visibleEntrances()
		expect(#ugEnt == 2, label .. ": Un'Goro Crater displays 2 Zone Entrance pins (Silithus + Tanaris)")
		local silPin = nil
		for _, p in ipairs(ugEnt) do
			if p._entrance.toMapID == 1451 then silPin = p end
		end
		expect(silPin ~= nil and silPin._arrow and silPin._arrow._rot ~= nil,
			label .. ": Un'Goro -> Silithus entrance pin has directional arrow rotation")

		-- Tooltip content, Left-click waypoint toggle, Right-click jump to neighboring zone
		local tipLines = {}
		local oldAdd, oldClear = GameTooltip.AddLine, GameTooltip.ClearLines
		GameTooltip.AddLine = function(_, line) tipLines[#tipLines + 1] = tostring(line) end
		GameTooltip.ClearLines = function() tipLines = {} end
		silPin._OnEnter(silPin)
		silPin._OnLeave(silPin)
		GameTooltip.AddLine, GameTooltip.ClearLines = oldAdd, oldClear
		local tipJoined = table.concat(tipLines, "\n")
		expect(tipJoined:find("Lv 55-60", 1, true) ~= nil and tipJoined:find("Silithus", 1, true) ~= nil,
			label .. ": Zone Entrance tooltip shows destination level range and landmark")

		silPin._OnClick(silPin, "LeftButton")
		expect(s.activeTarget and s.activeTarget.mapID == 1449,
			label .. ": Left-clicking Zone Entrance sets 3D arrow waypoint on current zone")
		silPin._OnClick(silPin, "LeftButton")
		expect(s.activeTarget == nil, label .. ": Left-clicking same Zone Entrance again clears waypoint")

		silPin._OnClick(silPin, "RightButton")
		expect(WorldMapFrame:GetMapID() == 1451,
			label .. ": Right-clicking Zone Entrance opens neighboring Silithus map (1451)")

		-- Forever-only borders (Badlands -> Riverglades, Desolace -> Shen'dralas) hidden on Classic Era
		WorldMapFrame:SetMapID(1418) -- Badlands: 3 Forever / 2 Era
		runTimers()
		expect(#visibleEntrances() == (isEra and 2 or 3),
			label .. ": Badlands shows " .. (isEra and 2 or 3) .. " Zone Entrances (Riverglades filtered on Era)")
		WorldMapFrame:SetMapID(1443) -- Desolace: 4 Forever / 2 Era
		runTimers()
		expect(#visibleEntrances() == (isEra and 2 or 4),
			label .. ": Desolace shows " .. (isEra and 2 or 4) .. " Zone Entrances (Shen'dralas and Skywatcher Plateau filtered on Era)")

		-- Zone Info Bar is a fixed window bezel piece: non-movable, ignores legacy drag offsets,
		-- always stays horizontally centered on QuestLog collapse/expand, resize, and Maximize/Minimize
		local zbar = NavigatorForeverZoneInfoBar
		expect(zbar ~= nil and not zbar:IsMovable() and zbar:GetScript("OnDragStart") == nil
			and zbar._discBtn ~= nil and zbar._discBtn:GetScript("OnDragStart") == nil,
			label .. ": Zone Info Bar is locked as a fixed window piece (never draggable)")
		expect(zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Zone Info Bar docks centered flush underneath map bottom bezel in windowed mode")

		-- Legacy saved drag offset is automatically cleared and ignored on QuestLog collapse/expand
		s.db.infoBarOffset = { -160, -32 }
		zbar._at = nil
		WorldMapFrame.QuestLog:Hide()
		runTimers()
		expect(s.db.infoBarOffset == nil and zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Collapsing right Quest Log clears legacy drag offset and keeps Zone Info Bar dead-center")
		zbar._at = nil
		WorldMapFrame.QuestLog:Show()
		runTimers()
		expect(zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Expanding right Quest Log keeps Zone Info Bar dead-center")

		-- Canvas container resize (OnSizeChanged) also re-centers Zone Info Bar
		local host = WorldMapFrame:GetCanvasContainer()
		zbar._at = nil
		local onSize = host and host:GetScript("OnSizeChanged")
		if onSize then onSize(host, 700, 467) end
		runTimers()
		expect(zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Canvas OnSizeChanged keeps Zone Info Bar dead-center")

		-- Big/maximized map with room below bezel stays bolted flush underneath (never covers entrances);
		-- fullscreen maximized map with no room below tucks cleanly inside bottom-center
		local oldIsMax = WorldMapFrame.IsMaximized
		local oldGetBottom = host.GetBottom
		WorldMapFrame.IsMaximized = function() return true end
		host.GetBottom = function() return 160 end
		WorldMapFrame:Maximize()
		runTimers()
		expect(zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Maximized map with room below keeps Zone Info Bar flush underneath bottom bezel")
		host.GetBottom = function() return 8 end
		WorldMapFrame:Maximize()
		runTimers()
		expect(zbar._at and zbar._at[1] == "BOTTOM" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Maximized fullscreen map with no room below tucks Zone Info Bar inside bottom-center")
		if isEra then
			local coords = nil -- the last one: earlier sessions of this run left theirs on the same map
			for _, f in ipairs(host._children or {}) do if f._w == 270 and f._h == 22 then coords = f end end
			expect(coords and coords._at[1] == "BOTTOM" and coords._at[5] >= zbar._at[5] + 28,
				label .. ": The coordinates bar stands above the Zone Info Bar, not on it (" .. tostring(coords and coords._at[5]) .. ")")
		end
		host.GetBottom = oldGetBottom
		WorldMapFrame.IsMaximized = oldIsMax
		WorldMapFrame:Minimize()
		runTimers()
		expect(zbar._at and zbar._at[1] == "TOP" and zbar._at[3] == "BOTTOM" and zbar._at[4] == 0,
			label .. ": Minimizing map returns Zone Info Bar flush underneath bottom bezel")

		-- Settings toggle hides all Zone Entrance pins
		s.db.showZoneEntrances = false
		s.UI.refreshAll()
		expect(#visibleEntrances() == 0, label .. ": showZoneEntrances=false hides all Zone Entrance pins")
		WorldMapFrame:Hide()
	end
	GetBuildInfo = old.build
end)();

print("SIM DONE")
