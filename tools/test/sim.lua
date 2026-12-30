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
	MAP_EXPLORATION_UPDATED = true, ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true,
	SKILL_LINES_CHANGED = true,
	QUEST_TURNED_IN = true, QUEST_ACCEPTED = true, QUEST_REMOVED = true, QUEST_LOG_UPDATE = true,
	PLAYER_LEVEL_UP = true,
	PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true,
	USER_WAYPOINT_UPDATED = true,
	SUPER_TRACKING_CHANGED = true,
	TAXIMAP_OPENED = true, TAXIMAP_CLOSED = true, HEARTHSTONE_BOUND = true, UI_INFO_MESSAGE = true,
	PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true,
	GET_ITEM_INFO_RECEIVED = true, GLOBAL_MOUSE_DOWN = true,
}
		if k == "RegisterEvent" then return function(self, ev)
			if not VALID_EVENTS[ev] then error("Attempt to register unknown event: " .. tostring(ev), 2) end
			self._events = self._events or {}
			self._events[ev] = true
		end end
		if k == "UnregisterEvent" then return function(self, ev) if self._events then self._events[ev] = nil end end end
		if k == "CreateTexture" then return function(self)
			local t = frameStub()
			t._parent = self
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
		if k == "SetBackdropBorderColor" then return function(self, r, g, b, a) self._edge = { r, g, b, a } end end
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
		if k == "GetSize" then return function(self) return self:GetWidth(), self:GetHeight() end end
		if k == "GetParent" then return function(self) return self._parent end end
		if k == "SetParent" then return function(self, parent)
			local from = self._parent and self._parent._children or {}
			for i = #from, 1, -1 do
				if from[i] == self then table.remove(from, i) end
			end
			self._parent = parent
			if parent then parent._children[#parent._children + 1] = self end
		end end
		if k == "SetEnabled" then return function(self, v) self._enabled = v and true or false end end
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
		if k == "SetUserPlaced" then return function(self)
			if not self._movable then error("SetUserPlaced(): Frame is not movable or resizable") end
		end end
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
	f._parent = parent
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

-- The game's Edit Mode, as LibEditMode (libs/LibEditMode, loaded for real) reads it: showing EditModeManagerFrame opens
-- it, editLayouts is what the game answers. (A function: the main chunk has no locals to spare.)
editLayouts = { active = 1, layouts = {} }
;(function()
	Mixin = function(t, ...)
		for _, m in ipairs({ ... }) do for k, v in pairs(m) do t[k] = v end end
		return t
	end
	CopyTable = function(t)
		local c = {}
		for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end
		return c
	end
	securecallfunction = function(fn, ...) return fn(...) end
	GenerateClosure = function(fn, ...)
		local bound = { ... }
		return function(...) return fn(unpack(bound), ...) end
	end
	Enum = { EditModeSettingDisplayType = { Dropdown = 0, Checkbox = 1, Slider = 2 } }
	EDIT_MODE_MODERN_SYSTEM_MAP = {} -- the one preset layout here: 1 is "Modern", 2... are the player's
	HEADER_COLON, RESET_TO_DEFAULT, HUD_EDIT_MODE_RESET_POSITION = ":", "Reset To Default", "Reset Position"
	C_EditMode = { GetLayouts = function()
		local l = {}
		for i, name in ipairs(editLayouts.layouts) do l[i] = { layoutName = name } end
		return { activeLayout = editLayouts.active, layouts = l }
	end }
	CreateUnsecuredObjectPool = function(create, reset)
		local pool = { free = {}, active = {} }
		function pool:Acquire()
			local o = table.remove(self.free)
			local new = o == nil
			if new then o = create(self) end
			self.active[#self.active + 1] = o
			return o, new
		end
		function pool:ReleaseAll()
			for _, o in ipairs(self.active) do
				if reset then reset(self, o) end
				self.free[#self.free + 1] = o
			end
			self.active = {}
		end
		return pool
	end
	local create = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		local f = create(kind, name, parent, template)
		if type(template) == "string" and template:find("^EditModeSystemSelection") then -- Edit Mode's box over a frame
			f.parent = parent
			f.ShowHighlighted = function(self) self.isSelected = false; self:Show() end
			f.ShowSelected = function(self) self.isSelected = true; self:Show() end
		end
		return f
	end
	-- Edit Mode's own frames, anew: only what loads from here on listens to them
	function freshEditMode()
		EventRegistry = { _cb = {} }
		function EventRegistry:RegisterCallback(event, fn, owner)
			self._cb[event] = self._cb[event] or {}
			table.insert(self._cb[event], function(...) fn(owner, ...) end)
		end
		function EventRegistry:TriggerEvent(event, ...) for _, fn in ipairs(self._cb[event] or {}) do fn(...) end end
		EventRegistry.RegisterFrameEventAndCallback = EventRegistry.RegisterCallback
		EditModeManagerFrame = frameStub("EditModeManagerFrame")
		EditModeManagerFrame.IsSnapEnabled = function() return true end
		EditModeManagerFrame.Grid = frameStub("EditModeGrid")
		EditModeSystemSettingsDialog = frameStub("EditModeSystemSettingsDialog")
	end
	freshEditMode()
end)()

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
	-- WoW Forever: fires WORLD_MAP_OPEN, and the game's own handler opens the map. Not in combat.
	OpenWorldMap = function(id)
		if InCombatLockdown and InCombatLockdown() then error("OpenWorldMap in combat", 2) end
		gameRuns = (gameRuns or 0) + 1 -- a global: the main chunk is at its limit of 200 locals
		WorldMapFrame:Show()
		if id then WorldMapFrame:SetMapID(id) end
		gameRuns = gameRuns - 1
	end,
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

local loadedChunks = {}
local ns = {}
for _, f in ipairs(files) do
	local chunk, err = loadfile(dir .. "/" .. f)
	if not chunk then error("load " .. f .. ": " .. tostring(err)) end
	loadedChunks[f] = chunk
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
for _, line in ipairs(chatLog) do if tostring(line):find("/nf lang tr", 1, true) then sawLangHint = true end end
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

-- What the Quests tab shows, read from the rows on the screen, top to bottom (a global: the main chunk is at its limit of
-- 200 locals)
QL = {}
-- QL.menu: the panel to read when an older session's opened after it and took its global name
function QL.rows()
	local m, out = QL.menu or NavigatorForeverMenuFrame, {}
	for _, ch in ipairs(m._listHolder._children) do
		if ch:IsShown() and ch._item then out[#out + 1] = ch end
	end
	if m._listDivider and m._listDivider:IsShown() then out[#out + 1] = m._listDivider end
	table.sort(out, function(a, b) return a._at[5] > b._at[5] end)
	return out
end
-- "[-] Elwynn Forest, 1003, ---, [+] Westfall": a bar with its sign, a quest by its number, a zone as z1429
function QL.list()
	local out = {}
	for i, row in ipairs(QL.rows()) do
		local it = row._item
		out[i] = not it and "---" or it.kind == "header" and ((it.expanded and "[-] " or "[+] ") .. row._name._text)
			or it.kind == "zone" and ("z" .. it.zoneID) or tostring(it.quest and it.quest.id)
	end
	return table.concat(out, ", ")
end
function QL.quest(qid)
	for _, row in ipairs(QL.rows()) do
		if row._item and row._item.kind == "quest" and row._item.quest.id == qid then return row end
	end
end
function QL.header(title)
	for _, row in ipairs(QL.rows()) do
		if row._item and row._item.kind == "header" and row._name._text:find(title, 1, true) == 1 then return row end
	end
end
function QL.zone(mapID)
	for _, row in ipairs(QL.rows()) do
		if row._item and row._item.kind == "zone" and row._item.zoneID == mapID then return row end
	end
end
function QL.click(title, button)
	local row = QL.header(title)
	row._OnClick(row, button or "LeftButton")
	runTimers(10)
end
function QL.unfold(title)
	if not QL.header(title)._item.expanded then QL.click(title) end
end
-- The lines under a quest's name, "a | b"
function QL.lines(row)
	local out = {}
	for _, ln in ipairs(row._lines) do
		if ln.text:IsShown() then out[#out + 1] = ln.text._text end
	end
	return table.concat(out, " | ")
end
function QL.tip(row)
	local lines = {}
	GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
	row._OnEnter(row)
	GameTooltip.AddLine = nil
	row._OnLeave(row)
	return table.concat(lines, "\n")
end
function QL.search(text)
	local eb = (QL.menu or NavigatorForeverMenuFrame)._searchBox
	eb:SetText(text)
	if eb._OnTextChanged then eb._OnTextChanged(eb) end
	runTimers(10)
end

WorldMapFrame:SetMapID(1429)
runTimers()
if not (NavigatorForeverMenuFrame and NavigatorForeverMenuFrame:IsShown()) then
	ns.UI.openMenu()
end
expect(NavigatorForeverMenuFrame ~= nil and NavigatorForeverMenuFrame:IsShown() == true, "Native QuestLog side panel opened")
expect(NavigatorForeverMenuFrame._isDocked == true, "Panel docks flush over WorldMapFrame.QuestLog on WoW Forever")
expect(NavigatorForeverMenuFrame._tabs.quests._active == true and NavigatorForeverMenuFrame._subBars.explore:IsShown() == false
	and NavigatorForeverMenuFrame._hdr:IsShown() == false, "Opens on Quests tab when Questie is active: the list alone, under the tabs")
expect(QL.list() == "[-] Elwynn Forest, 1003, [+] Alinabilir Görevler (1), [+] Henüz Alinamayanlar (1)",
	"The map opens on the zone's quest of the log (1003); what can be picked up waits folded under it (" .. QL.list() .. ")")

do
	local function reopenWorldMap()
		WorldMapFrame:Hide()
		WorldMapFrame:Show()
		WorldMapFrame:SetMapID(1429)
		runTimers()
		if not NavigatorForeverMenuFrame:IsShown() then ns.UI.openMenu("quests") end
	end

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
	expect(QL.list() == "[-] Alinabilir Görevler (1), 1002, [+] Henüz Alinamayanlar (1)",
		"With no quest of the log in the zone, the map opens on the quests to pick up (" .. QL.list() .. ")")
	ns.Core.getZoneQuestSummary = origZoneSummary
	reopenWorldMap()

	-- A click on a bar folds and unfolds it, and it stays that way
	QL.click("Alinabilir")
	QL.click("Henüz")
	local all = "[-] Elwynn Forest, 1003, [-] Alinabilir Görevler (1), 1002, [-] Henüz Alinamayanlar (1), 1004"
	expect(QL.list() == all, "A click unfolds a bar: the 3 remaining Elwynn quests are listed (" .. QL.list() .. ")")
	reopenWorldMap()
	expect(QL.list() == all and ns.db.questFolds.available == true and ns.db.questFolds.later == true,
		"Bars the player opened are open when the map opens again")
	QL.click("Elwynn")
	expect(QL.header("Elwynn")._item.expanded == false and QL.quest(1003) == nil and ns.db.questFolds["log:Elwynn Forest"] == nil,
		"A header of the log folds too, but only until the next login")
	QL.click("Elwynn")

	-- Low-level (gray) quests: player is Lv 10 -> greenRange=6 -> quest 1002 (Lv 3) is low-level, 1004 (Lv 5) and 1003 (in the log) stay
	ns.db.hideLowLevelQuests = true
	ns.UI.refreshMenu()
	expect(QL.list() == "[-] Elwynn Forest, 1003, [-] Henüz Alinamayanlar (1), 1004",
		"With low-level quests hidden the gray one is not listed (" .. QL.list() .. ")")
	expect(QL.tip(QL.header("Henüz")):find("1 düsük seviyeli görev gizli", 1, true) ~= nil,
		"... and the bar's tooltip says that one is hidden (" .. QL.tip(QL.header("Henüz")) .. ")")
	ns.db.hideLowLevelQuests = false
	ns.UI.refreshMenu()
	expect(QL.list() == all, "Without the setting all 3 quests are back")
	QL.click("Alinabilir")
	QL.click("Henüz")
end

-- Left-click active quest -> its page in our panel, never the game's (see "The game's quest tracker" at the end)
QL.quest(1003)._OnClick(QL.quest(1003), "LeftButton")
expect(mockOpenedBlizzQuest == nil and NavigatorForeverMenuFrame:IsShown() and NavigatorForeverMenuFrame._detailHolder:IsShown()
	and NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Gold Dust Exchange", "Left-clicking active quest opens it on our own page")
expect(NavigatorForeverMenuFrame._subHost:IsShown(), "The quest's page has its row of buttons")
NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
expect(not NavigatorForeverMenuFrame._detailHolder:IsShown() and QL.quest(1003) ~= nil and not NavigatorForeverMenuFrame._subHost:IsShown(),
	"Its Back button returns to the bare list")

-- The game's own page of a quest, opened by the player in the game's Quest Log: the panel makes way for it
QuestMapFrame_OpenToQuestDetails(1003)
expect(NavigatorForeverMenuFrame:IsShown() == false, "When the game opens its own quest page, the panel over it closes")
QuestMapFrame_ReturnFromQuestDetails()
runTimers()
expect(NavigatorForeverMenuFrame:IsShown() == false, "Blizzard Back button stays in Blizzard Quest Log")
mockOpenedBlizzQuest = nil

-- Re-open & test Right-click waypoint on locked quest 1004 (routes to chain starter 1002 = Deputy Willem)
ns.UI.openMenu("quests")
QL.search("Garrick")
expect(QL.list() == "[-] Henüz Alinamayanlar (1), 1004", "Top SearchBox filters quests live and unfolds the bar they are under (" .. QL.list() .. ")")
local lockedRow = QL.quest(1004)
lockedRow._OnClick(lockedRow, "LeftButton")
expect(mockOpenedQuestieDetail == nil and NavigatorForeverMenuFrame._detailHolder:IsShown() == true and NavigatorForeverMenuFrame._subBars.detail:IsShown() == true, "Left-clicking unaccepted quest opens native in-panel Quest Detail view (no AceGUI popup)")
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Bounty on Garrick Padfoot", "In-panel Quest Detail displays quest title cleanly")
do
	local dh = NavigatorForeverMenuFrame._detailHolder
	local card = dh._cards[1]
	expect(card ~= nil and card:IsShown() and card._name:GetText() == "Deputy Willem" and card._npcId == 823 and card._model ~= nil
		and card._role:GetText():find("Kobold Camp Cleanup", 1, true) ~= nil and not (dh._cards[2] and dh._cards[2]:IsShown()),
		"A locked quest's Where card shows who starts its chain, with that NPC's face (" .. tostring(card and card._role:GetText()) .. ")")
	expect(card._ico:IsShown() and not card._model:IsShown(), "Until the game has drawn the face, the quest mark stands in for it")
	card._model.GetModelFileID = function() return 123456 end
	card._model._OnModelLoaded(card._model)
	expect(card._model:IsShown() and not card._ico:IsShown(), "Once the face is there it shows, in place of the mark")
	card._model.GetModelFileID = nil
	expect(dh._reqHeader:IsShown() and dh._reqText:GetText():find("ReadyCheck", 1, true) ~= nil and dh._reqText:GetText():find("4", 1, true) ~= nil
		and dh._infoText:GetText():find("1004", 1, true) ~= nil and dh._descText:GetText():find("Garrick Padfoot", 1, true) ~= nil,
		"The details say what the quest asks, its requirements with the game's marks, and its number")
end
-- Click prerequisite chain row (1002 -> Kobold Camp Cleanup) inside detail view
local preRow = NavigatorForeverMenuFrame._detailHolder._chainRows[1]
expect(preRow ~= nil and preRow:IsShown() == true and preRow._qid == 1002, "In-panel Quest Detail renders clickable prerequisite chain row")
preRow._OnClick(preRow)
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Kobold Camp Cleanup", "Clicking prerequisite row drills into prerequisite details inside our panel")
do
	local dh = NavigatorForeverMenuFrame._detailHolder
	local card = dh._cards[1]
	expect(card:IsShown() and card._npcId == 823 and card._place:GetText() ~= "" and not (dh._cards[2] and dh._cards[2]:IsShown())
		and dh._rewText:GetText():find("1,250", 1, true) ~= nil,
		"Who gives and takes back a quest is one card when it is the same NPC; rewards read 1,250 (" .. tostring(dh._rewText:GetText()) .. ")")
	ns.Core.clearWaypoint(true)
	card._OnClick(card)
	expect(ns.activeTarget ~= nil and ns.activeTarget.label:find("Deputy Willem", 1, true) ~= nil, "A click on the card sets the arrow to that NPC")
	ns.Core.clearWaypoint(true)
end
-- Click Start Navigation button inside detail view -> sets 3D arrow to Deputy Willem
NavigatorForeverMenuFrame._subBars.detail._navBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._navBtn)
expect(ns.activeTarget ~= nil and ns.activeTarget.label:find("Deputy Willem") ~= nil, "In-panel Start Navigation button routes 3D arrow to quest giver")
-- Click < Back twice: 1002 -> 1004 -> back to Quest List
NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
expect(NavigatorForeverMenuFrame._detailHolder._title:GetText() == "Bounty on Garrick Padfoot", "< Back steps cleanly back through chain history")
NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
expect(NavigatorForeverMenuFrame._detailHolder:IsShown() == false and NavigatorForeverMenuFrame._listHolder:IsShown() == true, "< Back returns cleanly to Quest List")
expect(NavigatorForeverTrackerHUD._OnEnter == nil, "3D Navigation Compass HUD stays minimal without hover tooltip box")

ns.Core.clearWaypoint(true)
lockedRow._OnClick(lockedRow, "RightButton")
do
	local cm = _G.NavigatorForeverQuestMenu
	local navBtn = nil
	for _, b in ipairs(cm and cm._rows or {}) do
		if b:IsShown() and b._entryKey == "nav" then navBtn = b; break end
	end
	expect(cm ~= nil and cm:IsShown() and navBtn ~= nil and ns.activeTarget == nil,
		"Plain Right-clicking locked chain quest opens quest menu instead of navigating immediately")
	navBtn._OnClick(navBtn, "LeftButton")
end
expect(ns.activeTarget ~= nil and ns.activeTarget.label:find("Deputy Willem") ~= nil, "Clicking Chain Starter inside quest menu routes 3D arrow to chain starter")
NavigatorForeverMenuFrame._searchBox:SetText("")
if NavigatorForeverMenuFrame._searchBox._OnTextChanged then
	NavigatorForeverMenuFrame._searchBox._OnTextChanged(NavigatorForeverMenuFrame._searchBox)
end

-- Switch to Explore & Settings tabs via slash commands and verify floating fallback when QuestLog hides
ns.UI.openMenu("explore")
expect(NavigatorForeverMenuFrame._subBars.explore:IsShown() == true and NavigatorForeverMenuFrame._tabs.quests._active == false
	and NavigatorForeverMenuFrame._hdr:IsShown() == true, "Switches cleanly to Explore tab, with the zone's name above the list")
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
expect(ns.db.navArrow == "tomtom" and chatLog[#chatLog]:find("/nf arrow compass", 1, true) ~= nil, "Unknown /nf ok argument prints English usage and keeps the choice")
SlashCmdList["NAVIGATORFOREVER"]("yardim")
expect(chatLog[#chatLog]:find("/nf arrow compass", 1, true) ~= nil and chatLog[#chatLog]:find("/nf dungeon", 1, true) ~= nil, "Commands help line lists English shortcuts (/nf arrow compass|tomtom and /nf dungeon)")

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
		loadedChunks[f](ADDON, ns2)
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
QL.unfold("Alinabilir")
QL.unfold("Henüz")
do
	-- Elwynn Forest mock quests 1003 (Lv 7, in the log) and 1002 (Lv 3) are trivial gray for Lv 46!
	local function isColor(row, r, g, b)
		local c = row._name._textColor
		return math.abs(c[1] - r) < 0.02 and math.abs(c[2] - g) < 0.02 and math.abs(c[3] - b) < 0.02
	end
	expect(isColor(QL.quest(1003), 0.62, 0.62, 0.62), "Gray active quest displays entire title in WoW gray (NOT hardcoded green)")
	expect(isColor(QL.quest(1002), 0.62, 0.62, 0.62) and QL.quest(1002)._icon._desat == true, "A gray quest to pick up has a gray exclamation mark")

	-- For a Level 7 player, Lv 7 active quest 1003 displays in exact WoW yellow (normal difficulty)
	UnitLevel = function() return 7 end
	GetQuestDifficultyColor = function(lvl)
		if lvl == 7 or lvl == 3 then return { r = 1.0, g = 1.0, b = 0.0 } end
		return { r = 0.5, g = 0.5, b = 0.5 }
	end
	nsC.UI.refreshAll()
	expect(isColor(QL.quest(1003), 1, 1, 0) and isColor(QL.quest(1002), 1, 1, 0) and QL.quest(1002)._icon._desat == false,
		"Level-appropriate quests display in exact Blizzard GetQuestDifficultyColor (yellow) with a bright icon")

	-- A locked quest (1004, prerequisite missing) is grey, with the quest that comes first under its name
	expect(isColor(QL.quest(1004), 0.5, 0.5, 0.5) and QL.quest(1004)._name._text == "[5] Bounty on Garrick Padfoot"
		and QL.lines(QL.quest(1004)) == "Ön görev: [3] Kobold Camp Cleanup",
		"A quest that cannot be picked up yet is grey and names the one that comes first (" .. QL.lines(QL.quest(1004)) .. ")")
end
UnitLevel, GetQuestDifficultyColor = origUnitLevel, origGetDiff

-- Scenario 15: A dungeon's active quest shows in the Quests tab of the zone its entrance is in
WorldMapFrame:SetMapID(2548)
runTimers()
-- openMenu toggles: it would close the panel Scenario 14 left open
if not NavigatorForeverMenuFrame:IsShown() then nsC.UI.openMenu("quests") end
expect(NavigatorForeverMenuFrame:IsShown() == true, "The Navigator panel is open on Riverglades")
local kiRow = QL.quest(1102)
expect(kiRow ~= nil and kiRow._right._text == "(Zindan)" and kiRow._name._text == "[41] Key Ingredients" and QL.lines(kiRow) == "0/4 Thick Leather",
	"Key Ingredients (Krol'dok Stronghold) is listed in Riverglades with what is left to do under its name (" .. QL.lines(kiRow) .. ")")
local npRow = QL.quest(1101)
expect(npRow ~= nil and npRow._name._text == "[38+] Not My Circus" and npRow._right._text == "(Elit)",
	"An elite zone quest shows [38+], as in Questie, and (Elite), as in the game's log")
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
local hintIdx = tipLineIndex(kiTip, "Görev detay")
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

-- The dungeon's quests come after the zone's own, with the dungeon's name under theirs
expect(QL.list() == "[-] Zone 2548, 1102, [-] Alinabilir Görevler (2), 1101, 1103",
	"The quests to pick up: the zone's, then the dungeon's (" .. QL.list() .. ")")
expect(QL.lines(QL.quest(1103)) == "Krol'dok Stronghold" and QL.quest(1103)._right._text == "(Zindan)" and QL.lines(npRow) == "",
	"A dungeon's quest to pick up names its dungeon")

-- An active quest whose objectives are done says so under its name, and its tooltip too
mockReadyTurnIn[1102] = true
nsC.UI.refreshMenu()
expect(QL.quest(1102)._item.complete == true and QL.lines(QL.quest(1102)) == "Teslim edilmeye hazir",
	"A completed quest says that it is ready to turn in instead of its objectives (" .. QL.lines(QL.quest(1102)) .. ")")
do -- the client's own words where it has them
	GetQuestLogCompletionText = function(idx) return idx == 4 and "Return to Jasper." or "" end
	local oldIndex = C_QuestLog.GetLogIndexForQuestID
	C_QuestLog.GetLogIndexForQuestID = function(qid) return qid == 1102 and 4 or nil end
	nsC.UI.refreshMenu()
	expect(QL.lines(QL.quest(1102)) == "Return to Jasper.", "... in the game's own words where it has them")
	GetQuestLogCompletionText, C_QuestLog.GetLogIndexForQuestID = nil, oldIndex
	nsC.UI.refreshMenu()
end
expect(QL.tip(QL.quest(1102)):find("Teslim edilmeye haz", 1, true) ~= nil, "The completed quest's tooltip says it is complete and ready to turn in")
mockReadyTurnIn[1102] = nil
nsC.UI.refreshMenu()
-- Scenario 15b: Questie 12.19+ compatibility, standalone Dungeon Book Forever companion card & two-way API bridge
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

	local savedMap = WorldMapFrame:GetMapID()
	local savedLang = nsC.lang
	local savedLetters = nsC.realLetters
	local m = NavigatorForeverMenuFrame
	local tab = m._tabs.dungeons

	-- 1. Without DungeonBookForever installed: Dungeons tab opens native bilingual companion recommendation card
	DungeonBookForeverAPI = nil
	tab._OnClick(tab, "LeftButton")
	runTimers()
	local card = m._dungeonCompanionCard
	expect(card ~= nil and card:IsShown() and QL.list() == "" and not m._emptyText:IsShown(),
		"Without DungeonBookForever, clicking Dungeons shows the companion recommendation card cleanly")
	expect((card._title._text or "") == "Dungeon Book Forever"
		and (card._body._text or ""):find("37", 1, true) ~= nil,
		"Companion card presents Dungeon Book Forever clearly in the active language")
	expect(tab._glow:IsShown() and not m._tabs.quests._glow:IsShown(),
		"Dungeons tab stays highlighted while the companion card is open")

	-- Back to Quests button returns cleanly to regular quests and its list
	card._backBtn._OnClick(card._backBtn, "LeftButton")
	runTimers()
	expect(not card:IsShown() and QL.quest(1102) ~= nil and m._tabs.quests._glow:IsShown() and not tab._glow:IsShown(),
		"Back to Quests button hides the companion card and restores normal quest rows")

	-- /nf dungeon without DungeonBookForever prints a friendly note and opens the companion card
	local chatBefore = #chatLog
	SlashCmdList["NAVIGATORFOREVER"]("dungeon")
	runTimers()
	local sawHint = false
	for ci = chatBefore + 1, #chatLog do
		if tostring(chatLog[ci]):find("Dungeon Book Forever", 1, true) then sawHint = true end
	end
	expect(sawHint and card:IsShown(),
		"/nf dungeon without DungeonBookForever prints a recommendation in chat and shows the companion card")

	-- 2. With DungeonBookForeverAPI installed: two-way companion bridge works seamlessly
	local dbfState = { shown = false, openedArg = nil, toggles = 0, syncedLang = nil, syncedLetters = nil }
	DungeonBookForeverAPI = {
		version = "0.1.0",
		open = function(arg)
			dbfState.shown = true
			dbfState.openedArg = arg
			if NavigatorForeverAPI and NavigatorForeverAPI.onDungeonBookToggle then
				NavigatorForeverAPI.onDungeonBookToggle(true)
			end
			return true
		end,
		toggle = function()
			dbfState.toggles = dbfState.toggles + 1
			dbfState.shown = not dbfState.shown
			if NavigatorForeverAPI and NavigatorForeverAPI.onDungeonBookToggle then
				NavigatorForeverAPI.onDungeonBookToggle(dbfState.shown)
			end
			return true
		end,
		isShown = function() return dbfState.shown end,
		setLanguage = function(lang) dbfState.syncedLang = lang end,
		setRealLetters = function(on) dbfState.syncedLetters = on end,
	}

	-- Clicking Dungeons tab now invokes DungeonBookForeverAPI.toggle() directly and hides the fallback card
	tab._OnClick(tab, "LeftButton")
	runTimers()
	expect(dbfState.toggles == 1 and dbfState.shown == true and not card:IsShown() and tab._glow:IsShown(),
		"With DungeonBookForever installed, clicking Dungeons toggles it directly and highlights the tab")
	tab._OnClick(tab, "LeftButton")
	runTimers()
	expect(dbfState.toggles == 2 and dbfState.shown == false and not tab._glow:IsShown(),
		"Clicking Dungeons again closes DungeonBookForever and clears the tab highlight")

	-- /nf dungeon brd forwards the search query directly to DungeonBookForeverAPI.open("brd")
	SlashCmdList["NAVIGATORFOREVER"]("dungeon brd")
	runTimers()
	expect(dbfState.shown == true and dbfState.openedArg == "brd" and tab._glow:IsShown(),
		"/nf dungeon brd forwards directly to DungeonBookForeverAPI.open('brd')")

	-- Language & Turkish letters sync forward to DungeonBookForeverAPI
	nsC.Core.setLanguage("en")
	expect(dbfState.syncedLang == "en", "Core.setLanguage forwards language changes to DungeonBookForeverAPI")
	SlashCmdList["NAVIGATORFOREVER"]("letters")
	expect(dbfState.syncedLetters == nsC.realLetters, "/nf letters forwards real-letter toggle to DungeonBookForeverAPI")

	-- 3. Public NavigatorForeverAPI contract (consumed by Dungeon Book Forever)
	expect(type(NavigatorForeverAPI) == "table" and type(NavigatorForeverAPI.version) == "string",
		"Global NavigatorForeverAPI is exported with version")
	expect(NavigatorForeverAPI.getLang() == "en" and NavigatorForeverAPI.isRealLetters() == nsC.realLetters,
		"NavigatorForeverAPI reports current language and real-letters setting")

	NavigatorForeverAPI.setWaypoint(1429, 0.42, 0.65, "Bridge Target")
	local act = NavigatorForeverAPI.getActiveTarget()
	expect(act ~= nil and act.mapID == 1429 and act.label == "Bridge Target",
		"NavigatorForeverAPI.setWaypoint sets activeTarget and drives 3D arrow")
	NavigatorForeverAPI.clearWaypoint(true)
	expect(NavigatorForeverAPI.getActiveTarget() == nil,
		"NavigatorForeverAPI.clearWaypoint clears activeTarget")

	expect(NavigatorForeverAPI.openQuestDetails(1002, 1429, "available", false) == true and m._detailHolder:IsShown(),
		"NavigatorForeverAPI.openQuestDetails opens Navigator Forever's in-panel Quest Details")
	-- Regression: WoW Forever fires OnModelLoaded synchronously inside PlayerModel:SetShown(true);
	-- clipDetailPortraits must not recurse into a C stack overflow when opening Quest Details externally.
	do
		local c0 = m._detailHolder and m._detailHolder._cards and m._detailHolder._cards[1]
		local mdl = c0 and c0._model
		if mdl then
			local origSetShown = mdl.SetShown
			local loadDepth = 0
			mdl.SetShown = function(self, v)
				origSetShown(self, v)
				if v and self._scripts and self._scripts.OnModelLoaded then
					loadDepth = loadDepth + 1
					if loadDepth > 10 then error("C stack overflow regression in clipDetailPortraits") end
					self._scripts.OnModelLoaded(self)
				end
			end
			mdl:Hide()
			local okClip, errClip = pcall(NavigatorForeverAPI.openQuestDetails, 1002, 1429, "available", false)
			mdl.SetShown = origSetShown
			expect(okClip, "Synchronous OnModelLoaded during PlayerModel:SetShown does not stack-overflow: " .. tostring(errClip))
			expect(loadDepth <= 2, "clipDetailPortraits skips redundant SetShown(true) once model is shown (calls=" .. tostring(loadDepth) .. ")")
		end
	end
	NavigatorForeverAPI.showMapAtQuest(1429, 1003)
	runTimers()
	expect(WorldMapFrame:GetMapID() == 1429 and not m._detailHolder:IsShown(),
		"NavigatorForeverAPI.showMapAtQuest switches World Map and returns to Quests list")

	local f1 = NavigatorForeverAPI.toggleQuestFocus(1003)
	expect(f1 == true and NavigatorForeverAPI.getFocusedQuestID() == 1003,
		"NavigatorForeverAPI.toggleQuestFocus focuses active quest 1003")
	NavigatorForeverAPI.toggleQuestFocus(1003)
	expect(NavigatorForeverAPI.getFocusedQuestID() == nil,
		"NavigatorForeverAPI.toggleQuestFocus toggles focus back off")

	-- Clean up & restore state for subsequent scenarios
	DungeonBookForeverAPI = nil
	nsC.lang = savedLang
	if nsC.db then
		nsC.db.lang = savedLang
		nsC.db.realLetters = savedLetters
	end
	nsC.realLetters = savedLetters
	WorldMapFrame:SetMapID(savedMap)
	runTimers()
end)()
expect(QL.quest(1102)._item.complete == false and QL.lines(QL.quest(1102)) == "0/4 Thick Leather", "An unfinished active quest lists its objectives again")

-- A timed quest's tag is its countdown, which runs while the panel is open, and its tooltip says how long is left
;(function()
	mockQuestTimers = { { questID = 1102, questTimer = 2070 } }
	nsC.UI.refreshMenu()
	local timedRow = QL.quest(1102)
	local timedColor = timedRow and timedRow._right._textColor
	expect(timedRow ~= nil and timedRow._right._text == "Kalan Süre: 34:30" and timedRow._item.timerQid == 1102
		and timedColor ~= nil and timedColor[3] > 0.9 and timedColor[1] < 0.6,
		"A timed quest shows its time left, Kalan Süre: 34:30, in light blue")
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
	timedRow = QL.quest(1102)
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
	onScreen.GetRight = function() return 300 end -- (the window hangs by its right side)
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
		local pt = nsC.db.editPlaces.Modern.questTimerPoint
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
	timedRow = QL.quest(1102)
	expect(timedRow ~= nil and timedRow._right._text == "(Zindan)" and timedRow._item.timerQid == nil,
		"When the timer is gone the list refreshes and the quest has its tag again")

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

-- Scenario 16: The log's own headers for crafting, professions and classes, on every map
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

	local origLogInfo, origLogCount = C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries
	local log = {
		{ isHeader = true, title = "Crafting" },
		{ questID = 94004, title = "Craftsman's Writ: Elixir of Ogre's Strength", level = 60 },
		{ isHeader = true, title = "Elwynn Forest" },
		{ questID = 1003, title = "Gold Dust Exchange", level = 7 },
		{ isHeader = true, title = "Fishing" },
		{ questID = 6607, title = "Nat Pagle, Angler Extreme", level = 45 },
		{ isHeader = true, title = "Mage" },
		{ questID = 1951, title = "Rituals of Power", level = 40 },
	}
	C_QuestLog.GetInfo = function(i) return log[i] end
	C_QuestLog.GetNumQuestLogEntries = function() return #log, 4 end

	nsC.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429) -- Elwynn Forest
	runTimers()
	if not NavigatorForeverMenuFrame:IsShown() then nsC.UI.openMenu("quests") end
	runTimers()

	-- Elwynn Forest (1429): Fishing (6607) has work here -> open, on top; the pick-ups with Leatherworking's (2847) after it;
	-- Crafting (94004) & Mage (1951) lead to Riverglades -> folded under the line. The unowned writ 94005 is nowhere.
	expect(QL.list() == "[-] Elwynn Forest, 1003, [-] Fishing, 6607, [-] Alinabilir Görevler (2), 1002, 2847, "
		.. "[-] Henüz Alinamayanlar (1), 1004, ---, [+] Crafting, [+] Mage",
		"The headers with work on the map are open on top, what can be picked up follows, the rest is folded below a line (" .. QL.list() .. ")")
	expect(QL.quest(2847)._right._text == "(Dericilik)", "A profession's quest to pick up names its profession (" .. tostring(QL.quest(2847)._right._text) .. ")")

	-- Click Crafting (+) to open it
	QL.click("Crafting")
	local writRow = QL.quest(94004)
	expect(QL.header("Crafting")._item.expanded == true and writRow ~= nil and writRow._name._text == "[60] Craftsman's Writ: Elixir of Ogre's Strength",
		"Clicking the folded Crafting (+) header opens it and shows its quest")

	-- Tooltip on other-zone active Crafting quest names category, Riverglades coordinates, and Right-click Quest menu hint
	local writTip = {}
	GameTooltip.AddLine = function(_, line) writTip[#writTip + 1] = tostring(line) end
	writRow._OnEnter(writRow)
	GameTooltip.AddLine = nil
	expect(tipHasLine(writTip, "Kategori: Zanaat") ~= nil
		and tipHasLine(writTip, "Riverglades (51.2, 28.4)") ~= nil
		and tipHasLine(writTip, "<Sag tik: Görev menüsü>") ~= nil,
		"Active Crafting quest tooltip shows category, customer NPC coordinates in Riverglades, and Right-click quest menu hint")

	-- Right-clicking the other-zone Crafting quest opens the quest menu; clicking Point 3D Arrow switches WorldMapFrame to Riverglades (2548) and sets 3D arrow!
	writRow._OnClick(writRow, "RightButton")
	do
		local cm = _G.NavigatorForeverQuestMenu
		local navBtn = nil
		for _, b in ipairs(cm and cm._rows or {}) do
			if b:IsShown() and b._entryKey == "nav" then navBtn = b; break end
		end
		expect(cm ~= nil and cm:IsShown() and navBtn ~= nil,
			"Right-clicking other-zone Crafting quest opens Quest Action Menu")
		navBtn._OnClick(navBtn, "LeftButton")
	end
	runTimers()
	expect(WorldMapFrame:GetMapID() == 2548 and nsC.activeTarget ~= nil and nsC.activeTarget.mapID == 2548,
		"Clicking Point 3D Arrow inside menu jumps World Map to Riverglades and activates 3D arrow to customer NPC")

	-- On Riverglades (2548): Crafting (94004) & Mage (1951) are here; unowned 94005 & Elwynn's 2847 are absent
	expect(QL.list():find("[-] Crafting, 94004, [-] Mage, 1951, ", 1, true) == 1 and QL.quest(94005) == nil and QL.quest(2847) == nil
		and QL.list():find("---, [+] Elwynn Forest, [+] Fishing", 1, true) ~= nil,
		"On Riverglades the Crafting and Mage headers are on top and Elwynn's go below the line (" .. QL.list() .. ")")

	-- Fold Crafting again, switch to Eastern Kingdoms continent map (1415): the whole log on top, folded, then the zones
	QL.click("Crafting")
	WorldMapFrame:SetMapID(1415) -- Eastern Kingdoms
	runTimers()
	expect(QL.list():find("[+] Crafting, [+] Elwynn Forest, [+] Fishing, [+] Mage, ---, [+] Eastern Kingdoms Bölgeleri", 1, true) == 1,
		"A continent's map lists the log's headers folded, then its zones (" .. QL.list() .. ")")

	-- Searching 'craft' opens the folded Crafting header even though the player folded it
	QL.search("craft")
	expect(QL.list() == "[-] Crafting, 94004", "Searching 'craft' opens the folded Crafting header to reveal matching quests (" .. QL.list() .. ")")
	QL.click("Crafting")
	expect(QL.quest(94004) ~= nil, "While searching, a click does not fold a bar")
	QL.search("")
	expect(QL.header("Crafting")._item.expanded == false, "After the search it is folded as before")

	C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries = origLogInfo, origLogCount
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
	runTimers()
	local findRowByQid = QL.quest

	-- 1. Clicking the round mark in front of an active row syncs two-way to Questie Tracker & Blizzard SuperTrack!
	local rFirst = findRowByQid(95001)
	expect(rFirst ~= nil and rFirst._mark:IsShown() and not rFirst._icon:IsShown(), "Active quest row has a clickable round mark")
	rFirst._mark._OnClick(rFirst._mark, "LeftButton")
	runTimers()
	rFirst = findRowByQid(95001)
	expect(nsC.Core.getFocusedQuestID() == 95001 and _G.Questie.db.char.TrackerFocus == 95001 and mockSuperQ == 95001,
		"Clicking the mark focuses quest in Core, Questie.db.char.TrackerFocus, and Blizzard C_SuperTrack")
	expect(toggleNotesLog[#toggleNotesLog] == false and trackerUpdateCount >= 1,
		"Focusing from panel filters Questie map icons (ToggleQuestNotes(false)) and refreshes QuestieTracker")
	expect(rFirst ~= nil and rFirst._pinned == true and rFirst._hl:IsShown() and rFirst._mark._focused == true
		and not findRowByQid(95002)._hl:IsShown(), "The focused quest's row is lit, and so is its mark")

	-- Clicking the mark again unfocuses cleanly across Core, Questie, and Blizzard SuperTrack
	rFirst._mark._OnClick(rFirst._mark, "LeftButton")
	runTimers()
	rFirst = findRowByQid(95001)
	expect(nsC.Core.getFocusedQuestID() == nil and _G.Questie.db.char.TrackerFocus == nil and mockSuperQ == 0
		and toggleNotesLog[#toggleNotesLog] == true and rFirst._pinned == false and not rFirst._hl:IsShown(),
		"Clicking the mark a second time unfocuses everywhere and restores Questie map icons")

	-- 2. Questie Tracker Focus -> switches tab back to Quests, opens the quest's folded header, clears blocking search, highlights & scrolls!
	QL.click("Diger Görevler") -- quests the log lists under no header
	expect(findRowByQid(95012) == nil, "The header of the quests is folded")
	QL.search("nomatch")
	NavigatorForeverMenuFrame._tabs.explore._OnClick(NavigatorForeverMenuFrame._tabs.explore)
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	runTimers()

	mockTU:FocusQuest(95012) -- 12th active quest, well below the 180px scroll viewport!
	runTimers()
	local rDeep = findRowByQid(95012)
	expect(NavigatorForeverMenuFrame._tabs.quests._active and rDeep ~= nil and rDeep._pinned == true and rDeep._hl:IsShown() and rDeep._mark._focused == true,
		"Focusing a quest in Questie Tracker switches panel to Quests tab, reveals it past a folded header and a search, and highlights it")
	expect((NavigatorForeverMenuFrame._scroll._vScroll or 0) > 60,
		"Panel automatically scrolls down to bring the Questie-focused quest into view (scroll=" .. tostring(NavigatorForeverMenuFrame._scroll._vScroll) .. ")")

	-- 3. Questie Tracker Left-click (ShowQuestLog) -> selects, highlights, and scrolls to that quest!
	mockTU:UnFocus()
	runTimers()
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	mockTU:ShowQuestLog({ Id = 95011 })
	runTimers()
	local rSel = findRowByQid(95011)
	expect(rSel ~= nil and rSel._pinned == true and rSel._hl:IsShown()
		and (NavigatorForeverMenuFrame._scroll._vScroll or 0) > 40,
		"Clicking a quest in Questie Tracker (ShowQuestLog) highlights and scrolls directly to that quest in our panel")

	-- 4. Blizzard World Map POI click (SUPER_TRACKING_CHANGED) -> highlights and scrolls right to that quest!
	NavigatorForeverMenuFrame._scroll:SetVerticalScroll(0)
	mockSuperQ = 95010
	fire("SUPER_TRACKING_CHANGED")
	runTimers()
	local rSt = findRowByQid(95010)
	expect(nsC.Core.getFocusedQuestID() == 95010 and rSt ~= nil and rSt._pinned == true
		and rSt._mark._focused == true and (NavigatorForeverMenuFrame._scroll._vScroll or 0) > 20,
		"Clicking a Blizzard quest POI on the map (SUPER_TRACKING_CHANGED) focuses, highlights, and scrolls to that quest")

	-- 5. On another map the focused quest's header stays open, whatever the map is about
	WorldMapFrame:SetMapID(1415)
	runTimers()
	expect(QL.quest(95010) ~= nil and QL.quest(95010)._pinned == true and QL.quest(95010)._mark._alpha == 1,
		"On another map the focused quest is still in view, lit under its open header")
	do
		local lit = 0
		for _, row in ipairs(QL.rows()) do if row._item and row._pinned then lit = lit + 1 end end
		expect(lit == 1, "... and it is listed once")
	end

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

	-- 2. Navigator Forever's own Camelot Quest Action Menu on our panel rows (plain Right-click, no menu button)
	NavigatorForeverMenuFrame._tabs.quests._OnClick(NavigatorForeverMenuFrame._tabs.quests)
	runTimers()
	QL.unfold("Alinabilir")
	local row1003, rowAvail = nil, nil
	for _, ch in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if ch:IsShown() and ch._item and ch._item.kind == "quest" then
			if ch._item.quest.id == 1003 then row1003 = ch
			elseif ch._item.quest.status == "available" and not rowAvail then rowAvail = ch end
		end
	end
	local function rightClick(row)
		row._OnClick(row, "RightButton")
	end
	expect(row1003 ~= nil and row1003._menuBtn == nil, "Quest rows have no '...' button")
	local rowTip = {}
	GameTooltip.AddLine = function(_, line) rowTip[#rowTip + 1] = tostring(line) end
	row1003._OnEnter(row1003)
	GameTooltip.AddLine = nil
	local rowTipJoined = table.concat(rowTip, "\n")
	expect(rowTipJoined:find("<Sag tik: Görev menüsü>", 1, true) ~= nil and rowTipJoined:find("Ctrl+Sag", 1, true) == nil,
		"The row's tooltip names plain Right-click for its quest menu (no Ctrl required)")
	-- Hovering an available quest row (1002 -> Deputy Willem=823) primes pooled 3D NPC portrait beside GameTooltip and hides it on menu open
	if rowAvail then
		rowAvail._OnEnter(rowAvail)
		local qTipPort = _G.NavigatorForeverTipPortrait
		expect(qTipPort ~= nil and qTipPort._npcId == 823, "Hovering quest 1002 primes quest giver NPC 3D portrait (Deputy Willem=823)")
		qTipPort._model.GetModelFileID = function() return 456789 end
		qTipPort._model._OnModelLoaded(qTipPort._model)
		expect(qTipPort:IsShown() and qTipPort._loaded == true and (qTipPort._alpha or 0) == 1,
			"Loaded quest NPC 3D portrait appears beside GameTooltip")
		qTipPort._model.GetModelFileID = nil
		rightClick(rowAvail)
		expect(not qTipPort:IsShown(), "Opening Quest Action Menu hides hover NPC 3D portrait")
		rightClick(rowAvail)
	end
	rightClick(row1003)

	local ctxMenu = _G.NavigatorForeverQuestMenu
	expect(ctxMenu ~= nil and ctxMenu:IsShown() == true, "Plain Right-clicking a quest row opens Navigator Forever's Camelot Quest Action Menu")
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
	rightClick(row1003)
	expect(not ctxMenu:IsShown(), "A second Right-click closes the menu")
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
	rightClick(row1003)
	expect(ctxMenu:IsShown() and at[1] == "TOPRIGHT" and at[2] == row1003 and at[3] == "TOPLEFT" and at[4] == -29 and at[5] == -10,
		"The menu opens on the map side of the panel, where the row's tooltip stood")
	rightClick(row1003)
	menuTop = 200
	rightClick(row1003)
	expect(at[5] == 96, "A menu that would run past the window's bottom is lifted just enough to stay inside")
	for _, f in ipairs({ WorldMapFrame, NavigatorForeverMenuFrame }) do f.GetBottom, f.GetTop = nil, nil end
	ctxMenu.SetPoint, ctxMenu.GetHeight, row1003.GetTop, row1003.GetLeft = nil, nil, nil, nil
	objBtn1 = findCtxBtn("obj_1")

	-- Click per-objective entry in our own menu -> points 3D arrow straight to Harpy (31.5, 42.0) and closes menu
	objBtn1._OnClick(objBtn1, "LeftButton")
	expect(not ctxMenu:IsShown() and nsC.activeTarget ~= nil
		and math.abs(nsC.activeTarget.nx - 0.315) < 0.002 and math.abs(nsC.activeTarget.ny - 0.420) < 0.002,
		"Clicking an objective inside Navigator Forever's Quest Menu sets 3D arrow to that objective and closes menu")

	rightClick(row1003)

	-- A single objective gets no line of its own: "3D Ok Koy" points there
	rightClick(row1003)
	mockQuestObj.Objectives = { objHarpy }
	rightClick(row1003)
	expect(findCtxBtn("nav") ~= nil and findCtxBtn("obj_1") == nil, "A quest with one objective shows one 3D arrow line")
	mockQuestObj.Objectives = { objHarpy, objRogue }
	rightClick(row1003)

	-- Test Share Quest and Abandon Quest (Blizzard confirmation popup)
	rightClick(row1003)
	findCtxBtn("share")._OnClick(findCtxBtn("share"), "LeftButton")
	expect(pushedQuest == 1003, "Share Quest selects and pushes the pushable quest to group")

	rightClick(row1003)
	findCtxBtn("abandon")._OnClick(findCtxBtn("abandon"), "LeftButton")
	expect(abandonSelected == 1003 and abandonPopup ~= nil and abandonPopup.which == "ABANDON_QUEST",
		"Abandon Quest opens Blizzard's native ABANDON_QUEST confirmation popup")

	-- Classic Era: no C_QuestLog functions for this. The old ones work on the quest selected in the Quest Log.
	do
		local Core, old, oldC = nsC.Core, {}, {}
		local names = { "GetQuestLogIndexByID", "SelectQuestLogEntry", "GetQuestLogSelection", "GetQuestLogPushable", "SetAbandonQuest",
			"GetAbandonQuestName", "GetAbandonQuestItems", "QuestLogPushQuest", "StaticPopup_Show" }
		local newNames = { "GetLogIndexForQuestID", "IsPushableQuest", "SetSelectedQuest", "GetSelectedQuest", "SetAbandonQuest", "GetAbandonQuestItems" }
		for _, k in ipairs(names) do old[k] = _G[k] end
		for _, k in ipairs(newNames) do oldC[k], C_QuestLog[k] = C_QuestLog[k], nil end
		local selected, marked, pushed, popup, items = 2, nil, nil, nil, nil
		GetQuestLogIndexByID = function(id) return id == 1003 and 5 or 0 end
		SelectQuestLogEntry = function(i) selected = i end
		GetQuestLogSelection = function() return selected end
		GetQuestLogPushable = function() return selected == 5 and 1 or nil end
		QuestLogPushQuest = function() pushed = selected end
		SetAbandonQuest = function() marked = selected end
		GetAbandonQuestName = function() return "Quest at " .. tostring(marked) end
		GetAbandonQuestItems = function() return items end
		StaticPopup_Show = function(which, a, b) popup = which .. ":" .. tostring(a) .. ":" .. tostring(b) end

		expect(Core.canShareQuest(1003) == true and selected == 2, "Classic Era: a quest that can be shared is known, and the selected quest stays")
		expect(Core.shareQuest(1003) == true and pushed == 5 and selected == 2, "Classic Era: Share Quest shares the clicked quest, not the selected one")
		expect(Core.abandonQuest(1003) == true and marked == 5 and selected == 2 and popup == "ABANDON_QUEST:Quest at 5:nil",
			"Classic Era: Abandon Quest asks for the clicked quest, not the selected one")
		items = "Harpy Feather"
		Core.abandonQuest(1003)
		expect(popup == "ABANDON_QUEST_WITH_ITEMS:Quest at 5:Harpy Feather", "Classic Era: the items that go with the quest are named")
		GetQuestLogPushable = function() return nil end
		expect(Core.canShareQuest(1003) == false, "Classic Era: a quest that cannot be shared has no Share line")
		GetQuestLogIndexByID = function() return 0 end
		marked, pushed, popup = nil, nil, nil
		expect(Core.abandonQuest(1003) == false and Core.shareQuest(1003) == false and Core.canShareQuest(1003) == false
			and marked == nil and pushed == nil and popup == nil, "Classic Era: a quest not found in the log touches no other quest")

		for _, k in ipairs(names) do _G[k] = old[k] end
		for _, k in ipairs(newNames) do C_QuestLog[k] = oldC[k] end
	end

	-- An available quest's row (an active one is lit all the time) stays lit while its menu is open, and no longer
	expect(rowAvail ~= nil and not rowAvail._pinned, "There is an available quest's row to test the menu on")
	rowAvail._OnEnter(rowAvail)
	rightClick(rowAvail)
	rowAvail._OnLeave(rowAvail)
	expect(ctxMenu:IsShown() and rowAvail._hl:IsShown(), "The row stays lit while its menu is open")
	ctxMenu:Hide() -- Esc
	expect(not rowAvail._hl:IsShown() and ctxMenu._anchorRow == nil, "Closing the menu with Esc puts the row's light out")
	rowAvail._OnEnter(rowAvail)
	rowAvail._OnLeave(rowAvail)
	expect(not rowAvail._hl:IsShown(), "Without a menu the light goes out with the mouse")

	-- Available quest row menu offers Quest Giver 3D arrow + Open Details, without Abandon/Share
	if rowAvail then
		rightClick(rowAvail)
		expect(ctxMenu:IsShown() and findCtxBtn("nav") ~= nil and findCtxBtn("details") ~= nil
			and findCtxBtn("abandon") == nil and findCtxBtn("share") == nil,
			"Available quest action menu offers Quest Giver 3D arrow & Details without Abandon/Share")
		rightClick(rowAvail)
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
	rowOf(1003)._mark._OnClick(rowOf(1003)._mark, "LeftButton")
	expect(#inserted == 2 and nsC.Core.getFocusedQuestID() == nil and NavigatorForeverMenuFrame:IsShown() and detailsOpened == 0,
		"Shift+click on the round mark links too; neither click changes the focus or opens the details")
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
	expect(#inserted == count and NavigatorForeverMenuFrame._detailHolder:IsShown(), "A plain click while typing opens the details as before")
	NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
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
	QL.unfold("Eastern Kingdoms Bölgeleri")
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

	local mapFramesBefore = #WorldMapFrame._children
	local nsD = newSession({ lang = "tr" })
	nsD.UI.openMenu("quests")
	local m = NavigatorForeverMenuFrame
	QL.menu = m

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

	expect(QL.list() == "[-] Maraudon, 7041, 7046, 7099, [-] Desolace, 7100, [+] Alinabilir: Maraudon (1)",
		"Inside Maraudon its quests are on top, the one of Desolace's header for its boss too, what can be picked up below (" .. QL.list() .. ")")
	expect(QL.quest(7041)._item.mapID == 1443 and QL.quest(7100)._item.mapID == 1443, "They belong to Desolace's map, where the entrance is")

	-- Clicking Dungeons inside Maraudon opens Dungeon Book Forever when installed (or shows companion card when absent)
	local tabDungeons = m._tabs.dungeons
	local maraToggles = 0
	DungeonBookForeverAPI = {
		toggle = function() maraToggles = maraToggles + 1; return true end,
		isShown = function() return maraToggles % 2 == 1 end,
	}
	tabDungeons._OnClick(tabDungeons, "LeftButton")
	runTimers()
	expect(maraToggles == 1, "Inside Maraudon clicking Dungeons invokes DungeonBookForeverAPI.toggle() when installed")
	DungeonBookForeverAPI = nil

	QL.click("Alinabilir: Maraudon")
	expect(QL.quest(7044) ~= nil and QL.lines(QL.quest(7044)) == "" and QL.tip(QL.header("Alinabilir")):find("Maraudon: 1/", 1, true) ~= nil,
		"Its bar opens on the available Maraudon quest (7044), and its tooltip says how many are done (" .. QL.tip(QL.header("Alinabilir")) .. ")")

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

	-- One frame of the game with the map open, for what this session put on the map; and the map opened anew
	local function look()
		for i = mapFramesBefore + 1, #WorldMapFrame._children do
			local fr = WorldMapFrame._children[i]
			if fr._OnUpdate then fr._OnUpdate(fr, 1) end
		end
	end
	local function reopen(mapID)
		WorldMapFrame:SetMapID(mapID)
		for i = mapFramesBefore + 1, #WorldMapFrame._children do
			local fr = WorldMapFrame._children[i]
			if fr._OnShow then fr._OnShow(fr) end
		end
		look()
	end

	-- The dungeon's map, drawn by us: no other addon does
	;(function()
		local before = #scrollContainer._children
		reopen(947)
		local toggle, cover
		for i = before + 1, #scrollContainer._children do
			local fr = scrollContainer._children[i]
			if fr._tiles then cover = fr elseif fr._OnClick then toggle = fr end
		end
		expect(cover and cover:IsShown() and toggle:IsShown(), "In a dungeon the World Map opens on the dungeon's own drawing")
		local rock = cover._parts[1]
		expect(#cover._parts == 2 and cover._corner == 36 and not cover._OnMouseUp and not cover._OnMouseWheel
			and cover._parts[2]._OnMouseUp and cover._parts[2]._OnMouseWheel,
			"... and leaves the lower right corner free, where the game's button for the Quest Log stands")
		local tiles = cover._tiles
		expect(#tiles == 12 and tiles[1]._tex == 449676 and tiles[2]._tex == 449680 and tiles[9]._tex == 449687 and tiles[10]._tex == 449677 and tiles[12]._tex == 449679,
			"... laid from its 12 files in the order of their names")
		expect(tiles[4]._w == 1002 - 768 and tiles[12]._h == 668 - 512 and tiles[12]._tc[2] == 234 / 256 and tiles[12]._tc[4] == 156 / 256,
			"... cut to the size of the drawing")
		expect(math.abs(cover._page._scale - 640 / 668) < 0.001, "... as large as the map window lets it be, under the strip with the buttons")
		local function word(b) return (b._label or b):GetText() end
		expect(word(toggle) == nsD.T("Dünya Haritası") and cover._floorText:GetText() == "Caverns of Maraudon  (1/2)"
			and cover._prev._enabled == false and cover._next._enabled == true, "The strip names the floor and leads to the next one and to the world")
		local function boss(name)
			for _, layer in ipairs(cover._page._children) do
				if layer:IsShown() then
					for _, p in ipairs(layer._children) do
						if p:IsShown() then
							for _, b in ipairs(p._bosses) do if b.name == name then return p end end
						end
					end
				end
			end
		end
		expect(boss("Noxxion") ~= nil and boss("Princess Theradras") == nil, "The bosses of that floor stand on it")
		do -- the Dungeon Book comes, in a fight: the game does not let us pass a mark's right-click on
			expect(boss("Noxxion")._mouseClick == false and boss("Noxxion")._light:IsShown() == false, "Without the Dungeon Book a click goes to the map under a boss")
			local oldCombat, loot = InCombatLockdown, nil
			DungeonBookForeverAPI = { getActiveRun = function() end, showBossLoot = function(_, bosses) loot = bosses[1].name; return true end }
			InCombatLockdown = function() return true end
			look()
			rock._OnMouseWheel(rock, -1)
			local pin = boss("Princess Theradras")
			expect(pin._mouseClick == true and pin._passThrough == nil, "Met in a fight, a boss on our drawing takes its clicks at once, and nothing the game blocks is called")
			pin._OnClick(pin, "LeftButton")
			expect(loot == "Princess Theradras", "... a left-click asks for its loot")
			pin._OnClick(pin, "RightButton")
			expect(not cover:IsShown(), "... and a right-click shows the world, as beside it")
			toggle._OnClick(toggle)
			InCombatLockdown = oldCombat
			fire("PLAYER_REGEN_ENABLED")
			look()
			expect(boss("Princess Theradras")._passThrough[1] == "RightButton", "After the fight the right-click goes to the map itself")
			DungeonBookForeverAPI = nil
			rock._OnMouseWheel(rock, 1)
			expect(boss("Noxxion")._mouseClick == false, "Without the Book again the clicks are the map's")
		end

		-- Floors: the wheel, the arrows, the room the player is in
		rock._OnMouseWheel(rock, -1)
		expect(tiles[1]._tex == 449688 and boss("Princess Theradras") ~= nil and boss("Noxxion") == nil and cover._next._enabled == false,
			"The wheel turns to the next floor, with its bosses")
		rock._OnMouseWheel(rock, -1)
		expect(tiles[1]._tex == 449688, "... and stops at the last one")
		cover._prev._OnClick(cover._prev)
		expect(tiles[1]._tex == 449676, "The arrow leads back")
		local oldMini, oldSub, room = GetMinimapZoneText, GetSubZoneText, "Zaetar's Grave"
		GetMinimapZoneText, GetSubZoneText = function() return room end, function() return "" end
		look()
		expect(tiles[1]._tex == 449676, "A floor the player picked stays while the map is open")
		reopen(947)
		expect(tiles[1]._tex == 449688, "Opened again, the map shows the floor the player stands on")
		room = "FOULSPORE CAVERN "
		look()
		expect(tiles[1]._tex == 449676, "... and follows to another floor")
		room = "A room nobody knows"
		look()
		expect(tiles[1]._tex == 449676, "A room the table does not have changes nothing")

		-- A room on two floors
		local realInfo, where = GetInstanceInfo, 289
		GetInstanceInfo = function() return "x", "party", 1, "Normal", 5, false, false, where end
		room = "Headmaster's Study"
		look()
		expect(tiles[1]._tex == 5332448, "A room on two floors opens the one named after it")
		rock._OnMouseWheel(rock, -1)
		nsD.UI.refreshAll()
		reopen(947)
		expect(tiles[1]._tex == 5332460, "... and leaves the player on the other, if that one is open")
		nsD.isClassicEra = true
		look()
		expect(not cover:IsShown() and not toggle:IsShown(), "Classic Era does not hold Scholomance's drawings: the world's map stays")
		nsD.isClassicEra = false
		where = 90
		look()
		expect(cover:IsShown() and tiles[1]._tex == 449580 and tiles[8]._tex == 449590 and tiles[9]._tex == 449627, "A file out of the order is found (Gnomeregan)")
		where = 43
		look()
		expect(tiles[1]._tex == 448454 and not cover._next:IsShown() and cover._floorText:GetText() == "", "A dungeon of one floor has no arrows")
		where = 9999
		look()
		expect(not cover:IsShown() and not toggle:IsShown(), "A dungeon without a drawing leaves the map as it is")
		GetInstanceInfo, GetMinimapZoneText, GetSubZoneText = realInfo, oldMini, oldSub

		-- The world and back
		reopen(947)
		expect(cover:IsShown(), "Back in Maraudon its drawing is there")
		rock._OnMouseUp(rock, "LeftButton")
		expect(cover:IsShown(), "A left-click does nothing")
		rock._OnMouseUp(rock, "RightButton")
		look()
		expect(not cover:IsShown() and word(toggle) == nsD.T("Zindan Haritası") and toggle:IsShown(), "A right-click shows the world, as on the game's maps")
		toggle._OnClick(toggle)
		expect(cover:IsShown(), "The button leads back to the dungeon")
		WorldMapFrame:SetMapID(1443)
		look()
		expect(not cover:IsShown(), "A zone opened from the panel is not covered")
		toggle._OnClick(toggle)
		look()
		expect(cover:IsShown(), "... and the button works there too")
		WorldMapFrame:SetMapID(947)
		look()
		expect(not cover:IsShown(), "... until the map moves on")
		reopen(1443)
		expect(not cover:IsShown() and toggle:IsShown(), "A map opened on a zone shows the zone")

		-- Under the drawing the world keeps quiet
		reopen(947)
		local oldCursor, oldAt = WorldMapFrame.GetNormalizedCursorPosition, C_Map.GetMapInfoAtPosition
		local asked = 0
		WorldMapFrame.GetNormalizedCursorPosition = function() asked = asked + 1; return 0.3, 0.5 end
		look()
		expect(asked == 0, "The plaque does not name the continent under the drawing")
		rock._OnMouseUp(rock, "RightButton")
		look()
		expect(asked > 0, "... and does again on the world's map")
		WorldMapFrame.GetNormalizedCursorPosition, C_Map.GetMapInfoAtPosition = oldCursor, oldAt

		-- A window whose size is secret in a fight
		reopen(947)
		local realSecret, secret = issecretvalue, {}
		issecretvalue = function(v) return v == secret or (realSecret and realSecret(v)) or false end
		cover.GetSize = function() return secret, secret end
		look()
		expect(cover:IsShown() and math.abs(cover._page._scale - 640 / 668) < 0.001, "In a fight the drawing keeps the size it had")
		cover.GetSize = nil
		issecretvalue = realSecret

		-- The setting, and addons with a map of their own
		nsD.db.showDungeonMap = false
		look()
		expect(not cover:IsShown() and not toggle:IsShown(), "The setting turns the dungeon's map off")
		nsD.db.showDungeonMap = true
		local oldAddOns, addon = C_AddOns, "ForeverDungeonJournal"
		C_AddOns = { IsAddOnLoaded = function(name) return name == addon end }
		ForeverDungeonJournalDB = {}
		look()
		expect(not cover:IsShown() and not toggle:IsShown(), "The Forever Dungeon Journal's own map goes first")
		ForeverDungeonJournalDB.worldMapOverlay = false
		look()
		expect(toggle:IsShown(), "... unless the player turned that one off")
		addon, LeaMapsDB = "Leatrix_Maps", { ShowDungeonMaps = "On" }
		look()
		expect(not toggle:IsShown(), "So does the one of Leatrix Maps")
		C_AddOns, ForeverDungeonJournalDB, LeaMapsDB = oldAddOns, nil, nil
		inDungeon = false
		look()
		expect(not cover:IsShown() and not toggle:IsShown(), "Outside a dungeon there is neither a drawing nor a button")
		inDungeon = true
		reopen(947)
		expect(cover:IsShown(), "In again, it is there again")

		-- The room the player is in: the game says its name, and nothing else about the place
		local function mark()
			for _, layer in ipairs(cover._page._children) do
				if layer._ring and layer:IsShown() then return layer._ring end
			end
		end
		local words, seat = cover._roomText, nsD.DUNGEON_ROOMS[349]["vyletongue seat"][449676]
		room = "Maraudon"
		GetMinimapZoneText, GetSubZoneText = function() return room end, function() return "" end
		reopen(947)
		expect(mark() == nil and words:GetText() == "", "Before the first room with a name nothing is marked")
		room = " Vyletongue Seat"
		look()
		local ring = mark()
		expect(ring and math.abs(ring._at[4] - seat[1] * 1002) < 0.01 and math.abs(ring._at[5] + seat[2] * 668) < 0.01
			and math.abs(ring._w - seat[3] * 1002 * 1.25) < 0.01 and ring._alpha == 1, "A ring goes around the room the player is in")
		expect(words:GetText() == nsD.T("Yeriniz: Vyletongue Seat"), "... and the strip says its name")
		local beats = 0
		ring._parent._beat = { Play = function() beats = beats + 1 end, Stop = function() beats = -1 end }
		look()
		expect(beats == 0, "... drawn once while the player stays there")
		room = "Maraudon"
		look()
		expect(mark() == ring and ring._alpha == 0.4 and beats == -1 and words:GetText() == nsD.T("Son oda: Vyletongue Seat"),
			"In a passage without a name the last room stays, faint")
		room = "Vyletongue Seat"
		look()
		expect(ring._alpha == 1 and beats == 0, "... and beats again when the player is back in it")
		rock._OnMouseWheel(rock, -1)
		expect(mark() == nil and words:GetText() == nsD.T("Yeriniz: Vyletongue Seat"), "Another floor does not show a room that is not on it")

		-- Rooms are noted while the map is closed
		room = "Zaetar's Grave"
		fire("ZONE_CHANGED_INDOORS")
		room = "Maraudon"
		fire("ZONE_CHANGED_INDOORS")
		reopen(947)
		expect(tiles[1]._tex == 449688 and mark() and words:GetText() == nsD.T("Son oda: Zaetar's Grave"),
			"Opened in a passage, the map shows the floor and the room the player came from")

		-- While the game keeps the name secret nothing changes
		local hidden = {}
		issecretvalue = function(v) return v == hidden or (realSecret and realSecret(v)) or false end
		room = hidden
		look()
		expect(mark() and words:GetText() == nsD.T("Son oda: Zaetar's Grave"), "A name the game keeps secret changes nothing")
		issecretvalue = realSecret

		room = "Zaetar's Grave"
		nsD.db.showDungeonRoom = false
		look()
		expect(mark() == nil and words:GetText() == "" and tiles[1]._tex == 449688, "The setting turns the ring off, not the floor")
		nsD.db.showDungeonRoom = true
		look()
		expect(mark() ~= nil, "... and on again")

		-- A small room keeps a ring that can be seen
		GetInstanceInfo = function() return "x", "party", 1, "Normal", 5, false, false, 329 end
		room = "Alonsus Chapel"
		reopen(947)
		expect(tiles[1]._tex == 448334 and mark()._w == 56 and mark()._h == 56, "The ring around a small room is large enough to be seen")
		GetInstanceInfo = realInfo

		-- Out and in again: the room of the last visit is forgotten
		room = "Zaetar's Grave"
		look()
		inDungeon, room = false, "Desolace"
		fire("ZONE_CHANGED_NEW_AREA")
		inDungeon, room = true, "Maraudon"
		reopen(947)
		expect(mark() == nil and tiles[1]._tex == 449676, "The next visit starts without a room")
		GetMinimapZoneText, GetSubZoneText = oldMini, oldSub
	end)()

	-- Bosses on the drawing another addon laid: FlareUI's cover with the drawing's 12 files goes before ours
	;(function()
		local ours
		for _, fr in ipairs(scrollContainer._children) do
			if fr._tiles and fr:IsShown() then ours = fr end
		end

		local page, cover = frameStub("FlarePage"), frameStub("FlareCover")
		local tiles = {}
		for i = 1, 12 do
			tiles[i] = page:CreateTexture()
			tiles[i]:SetSize(256, 256)
			tiles[i].GetTextureFileID = function(self) return self._tex end
			tiles[i]:Show()
		end
		page.GetRegions = function() return unpack(tiles) end
		cover.GetChildren = function() return page end
		page:Show()
		scrollContainer.GetChildren = function() return canvasFrame, cover end
		canvasFrame.GetRegions = function() error("The world's own canvas is not searched") end

		local function floor(first) for i = 1, 12 do tiles[i]:SetTexture(first + i - 1) end end
		local function pins()
			local list, layer = {}, nil
			for _, child in ipairs(page._children) do
				if child._pins then layer = child end
			end
			if layer and layer:IsShown() then
				for _, p in ipairs(layer._children) do
					if p:IsShown() then
						for _, b in ipairs(p._bosses) do list[b.name] = p end
						list[#list + 1] = p
					end
				end
			end
			return list
		end

		floor(449676)
		look()
		expect(#page._children == 0 and ours:IsShown(), "While FlareUI's cover is hidden ours is there")
		cover:Show()
		look()
		expect(not ours:IsShown(), "Once FlareUI shows its own, ours goes")
		local p = pins()
		expect(#p == 4 and p["Noxxion"] and p["Razorlash"] and p["Lord Vyletongue"] and p["Tinkerer Gizlock"],
			"The first floor of Maraudon shows its four bosses, without the Dungeon Book too")
		local at = p["Noxxion"]._at
		expect(math.abs(at[4] - 0.362 * 1002) < 0.01 and math.abs(at[5] + 0.098 * 668) < 0.01, "... each in its place on the drawing")
		expect(p["Noxxion"]._mouseClick == false and p["Noxxion"]._cross:IsShown() == false
			and p["Noxxion"]._face._tex == "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
			"... as the game's skull, without an X, and a click goes to the map under it")

		-- The Book's run: faces, levels and who is dead
		local run = { instanceID = 349, bosses = {
			{ name = "Noxxion", encounterId = 422, npcId = 13282, displayId = 11172, level = 48, killed = true, killedAt = 300 },
			{ name = "Razorlash", encounterId = 423, npcId = 12258, displayId = 12389, level = 48, killed = false },
			{ name = "LORD VYLETONGUE", npcId = 12236, displayId = 12334, level = 47, killed = true, killedAt = 500 },
			{ name = "Princess Theradras", encounterId = 429, npcId = 12201, displayId = 12292, level = 51, killed = false },
		} }
		DungeonBookForeverAPI = { getActiveRun = function() return run end }
		local faces, oldPortrait = {}, SetPortraitTextureFromCreatureDisplayID
		SetPortraitTextureFromCreatureDisplayID = function(tex, id) faces[tex] = id end
		look()
		p = pins()
		expect(p["Noxxion"]._cross:IsShown() and p["Noxxion"]._face._desat == true, "A boss the Dungeon Book saw die gets an X and goes grey")
		expect(p["Lord Vyletongue"]._cross:IsShown(), "... found by its name when the encounter's number is another one")
		expect(not p["Razorlash"]._cross:IsShown() and p["Razorlash"]._face._desat == false and not p["Tinkerer Gizlock"]._cross:IsShown(),
			"... and those who live, or the Book does not know, get none")
		expect(faces[p["Razorlash"]._face] == 12389, "With the Book a boss has its own face")

		local tip = {}
		GameTooltip.AddDoubleLine = function(_, a, b) tip[#tip + 1] = a .. "|" .. b end
		p["Noxxion"]._OnEnter(p["Noxxion"])
		p["Razorlash"]._OnEnter(p["Razorlash"])
		p["Tinkerer Gizlock"]._OnEnter(p["Tinkerer Gizlock"])
		expect(tip[1]:find("^Noxxion|Öld") and tip[2] == "Razorlash|Seviye 48" and tip[3] == "Tinkerer Gizlock| ",
			"Pointed at, a boss says its name and level, or that it is dead")

		run.bosses[2].killed = true
		look()
		expect(pins()["Razorlash"]._cross:IsShown(), "A boss that dies while the map is open gets its X at once")

		-- A click on a boss: what it drops, in the Dungeon Book
		local book, asked, opened, closed, has = DungeonBookForeverAPI, nil, {}, 0, true
		local function click(name) p = pins(); p[name]._OnClick(p[name], "LeftButton") end
		p = pins()
		expect(p["Noxxion"]._mouseClick and p["Noxxion"]._light:IsShown() and p["Noxxion"]._passThrough[1] == "RightButton" and #p["Noxxion"]._passThrough == 4,
			"With the Book a left-click on a boss is ours; the other buttons go to the map under it")
		local lines = {}
		GameTooltip.AddLine = function(_, a) lines[#lines + 1] = a end
		p["Noxxion"]._OnEnter(p["Noxxion"])
		expect(#lines == 1 and lines[1] == nsD.T("Tıkla: düşen eşyalar"), "... and its tooltip says what a click does")
		GameTooltip.AddLine = nil
		book.open = function(key) opened[#opened + 1] = key or "here" end
		click("Noxxion")
		expect(#opened == 1 and opened[1] == "here", "A Book without the loot window opens on the dungeon the player is in")
		book.showBossLoot = function(inst, bosses, anchor) asked = { inst = inst, bosses = bosses, anchor = anchor }; return has end
		book.hideBossLoot = function() closed = closed + 1 end
		click("Noxxion")
		local b = asked.bosses[1]
		expect(#opened == 1 and asked.inst == 349 and #asked.bosses == 1 and b.name == "Noxxion" and b.encounterId == 422 and b.npcId == 13282 and asked.anchor == p["Noxxion"],
			"A Book with it shows the boss's loot beside the mark")
		click("Tinkerer Gizlock")
		b = asked.bosses[1]
		expect(b.name == "Tinkerer Gizlock" and type(b.encounterId) == "number", "... also of a boss that is not in the Book's run")
		has = false
		click("Tinkerer Gizlock")
		expect(#opened == 2, "Without loot of that boss the dungeon's page opens")
		has = true
		book.showBossLoot = function() error("broken") end
		click("Noxxion")
		expect(#opened == 3, "... and when the Book fails")
		expect(closed == 0, "While the floor stays, so does the loot")

		-- In a fight, before the game let us say which clicks are ours
		local oldCombat = InCombatLockdown
		local function repaint() for _, l in ipairs(page._children) do if l._pins then l._state = nil end end look() end
		for _, l in ipairs(page._children) do for _, pin in ipairs(l._pins or {}) do pin._passes = nil end end
		InCombatLockdown = function() return true end
		repaint()
		expect(pins()["Noxxion"]._mouseClick == false, "In a fight a mark on another addon's drawing leaves its clicks to the map")
		InCombatLockdown = oldCombat
		fire("PLAYER_REGEN_ENABLED")
		look()
		expect(pins()["Noxxion"]._mouseClick == true, "... and takes them when the fight is over")

		-- Another floor: another file in the same textures
		floor(449688)
		look()
		p = pins()
		expect(#p == 4 and p["Princess Theradras"] and p["Rotgrip"] and not p["Noxxion"] and not p["Princess Theradras"]._cross:IsShown(),
			"The second floor shows its own bosses")
		expect(closed == 1, "... and the loot of the first one's boss goes")

		-- The room the player is in, on that drawing
		local oldMini = GetMinimapZoneText
		GetMinimapZoneText = function() return "Zaetar's Grave" end
		look()
		local ring
		for _, layer in ipairs(page._children) do
			if layer._ring and layer:IsShown() then ring = layer._ring end
		end
		local grave = nsD.DUNGEON_ROOMS[349]["zaetar's grave"][449688]
		expect(ring and math.abs(ring._at[4] - grave[1] * 1002) < 0.01 and #pins() == 4, "The room is marked on FlareUI's drawing too, with its bosses")
		GetMinimapZoneText = oldMini

		-- A run of another dungeon says nothing about this one
		run.instanceID = 48
		floor(449676)
		look()
		p = pins()
		expect(#p == 4 and not p["Noxxion"]._cross:IsShown() and p["Noxxion"]._face._desat == false, "A run of another dungeon puts no X here")

		-- Two bosses in one place, on a drawing that is half as large
		for i = 1, 12 do tiles[i]:SetSize(128, 128) end
		run.instanceID = 209
		run.bosses = { { name = "Nekrum Gutchewer", encounterId = 598, killed = true }, { name = "Shadowpriest Sezz'ziz", encounterId = 599, killed = false } }
		floor(449820)
		look()
		p = pins()
		local pair = p["Nekrum Gutchewer"]
		expect(#p == 7 and pair == p["Shadowpriest Sezz'ziz"] and not pair._cross:IsShown(), "Two bosses in one place share a mark, without an X while one lives")
		expect(math.abs(pair._at[4] - 0.296 * 501) < 0.01, "... and the marks follow the size of the drawing")
		run.bosses[2].killed = true
		look()
		expect(pins()["Nekrum Gutchewer"]._cross:IsShown(), "... with the X when both are dead")
		book.showBossLoot = function(_, bosses) asked = bosses; return true end
		click("Nekrum Gutchewer")
		expect(#asked == 2 and asked[1].name == "Nekrum Gutchewer" and asked[2].encounterId == 599, "... and a click asks for the loot of both")

		-- A drawing without known bosses, the setting, a Book that fails, outside
		floor(777001)
		look()
		expect(#pins() == 0, "A drawing we do not know has no bosses")
		floor(449820)
		look()
		expect(#pins() == 7, "... and they come back with one we know")

		-- Razorfen Kraul: WoW Forever moved Roogug, and each client shows its own place of him only
		local oldForever, oldEra = nsD.isForever, nsD.isClassicEra
		local function kraul(forever)
			nsD.isForever, nsD.isClassicEra = forever, not forever
			floor(777001)
			look()
			floor(448106)
			look()
			local list = pins()
			return #list, list["Roogug"] and list["Roogug"]._at[4] / 501 or 0, list["Overlord Ramtusk"] and list["Overlord Ramtusk"]._at[4] / 501 or 0
		end
		local many, x, ramtusk = kraul(true)
		expect(many == 6 and x > 0.3 and x < ramtusk - 0.1, "On WoW Forever Roogug has one mark, behind Overlord Ramtusk's bridge")
		many, x, ramtusk = kraul(false)
		expect(many == 6 and x > ramtusk + 0.05, "... and one in the yard near the entrance on Classic Era")
		nsD.isForever, nsD.isClassicEra = oldForever, oldEra

		-- The Stockade: who is in one of several cells has a fainter mark in each of them
		run.instanceID = 34
		run.bosses = { { name = "Targorr the Dread", encounterId = 2756, killed = false }, { name = "Bazil Thredd", encounterId = 2760, killed = true } }
		floor(455959)
		look()
		local function said(pin)
			local lines = {}
			GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
			pin._OnEnter(pin)
			GameTooltip.AddLine = nil
			return table.concat(lines, "|")
		end
		local cells, wrong = {}, 0
		for _, pin in ipairs(pins()) do
			local name = pin._bosses[1].name
			cells[name] = (cells[name] or 0) + 1
			local sure = name == "Hamhock" or name == "Kam Deepfury"
			if (pin._alpha == 1) ~= sure then wrong = wrong + 1 end
			local maybe = said(pin):find("Burada olabilir", 1, true) ~= nil
			if maybe ~= (not sure and name ~= "Bazil Thredd") then wrong = wrong + 1 end
			if pin._cross:IsShown() ~= (name == "Bazil Thredd") then wrong = wrong + 1 end
		end
		expect(cells["Targorr the Dread"] == 4 and cells["Dextren Ward"] == 3 and cells["Bazil Thredd"] == 3 and cells["Hamhock"] == 1 and cells["Kam Deepfury"] == 1,
			"A boss in one of several places is marked in each of them")
		expect(wrong == 0, "... fainter and with 'May be here', until he is dead; the others are marked as before")
		floor(449820)
		look()
		wrong = 0
		for _, pin in ipairs(pins()) do
			if pin._alpha ~= 1 or said(pin):find("Burada olabilir", 1, true) then wrong = wrong + 1 end
		end
		expect(wrong == 0 and #pins() == 7, "... and none of it stays on the marks of the next drawing")
		run.instanceID = 209
		run.bosses = { { name = "Nekrum Gutchewer", encounterId = 598, killed = true }, { name = "Shadowpriest Sezz'ziz", encounterId = 599, killed = true } }
		nsD.db.showBossPins = false
		look()
		nsD.db.showBossPins = true
		look()
		nsD.db.showBossPins = false
		look()
		expect(#pins() == 0, "The setting turns the bosses off")
		nsD.db.showBossPins = true
		DungeonBookForeverAPI = { getActiveRun = function() error("broken") end }
		look()
		expect(#pins() == 7 and not pins()["Nekrum Gutchewer"]._cross:IsShown(), "An error in the Dungeon Book leaves the places, without an X")
		cover:Hide()
		look()
		expect(#pins() == 0 and not ours:IsShown(), "Back on the world's map the bosses are gone, and ours does not come in FlareUI's place")
		cover:Show()
		look()
		inDungeon = false
		look()
		expect(#pins() == 0, "Outside a dungeon there are none")
		inDungeon = true

		DungeonBookForeverAPI = nil
		SetPortraitTextureFromCreatureDisplayID = oldPortrait
		GameTooltip.AddDoubleLine = nil
		scrollContainer.GetChildren, canvasFrame.GetRegions = nil, nil
		cover:Hide()
	end)()

	-- Every place of the table is on the drawing and names its bosses
	do
		local bad, bosses = 0, 0
		for file, places in pairs(nsD.BOSS_PINS) do
			if type(file) ~= "number" or type(places.inst) ~= "number" or #places == 0 then bad = bad + 1 end
			for _, pl in ipairs(places) do
				if pl[1] <= 0 or pl[1] >= 1 or pl[2] <= 0 or pl[2] >= 1 or not pl[3] then bad = bad + 1 end
				for j = 3, #pl do
					bosses = bosses + 1
					if type(pl[j][1]) ~= "number" or type(pl[j][2]) ~= "string" then bad = bad + 1 end
				end
			end
		end
		expect(bad == 0 and bosses > 200, "The table of the bosses' places is whole (" .. bosses .. " bosses)")
		-- Ragefire Chasm: two skulls of the drawing are bosses of the later dungeon, ours stand elsewhere
		local chasm, onLater = {}, 0
		for _, pl in ipairs(nsD.BOSS_PINS[449736]) do
			for j = 3, #pl do chasm[pl[j][1]] = pl end
			for _, skull in ipairs({ { 694, 432 }, { 540, 196 } }) do
				if math.abs(pl[1] * 1002 - skull[1]) < 25 and math.abs(pl[2] * 668 - skull[2]) < 25 then onLater = onLater + 1 end
			end
		end
		expect(chasm[2732] and chasm[2733] and chasm[2734] and chasm[2735] and onLater == 0,
			"Ragefire Chasm shows all four bosses, none of them on a skull of the later dungeon")
		expect(chasm[2735][1] > chasm[2734][1] and chasm[2735][2] > chasm[2734][2] and chasm[2732][2] < chasm[2733][2],
			"... Bazzalan on the walkway behind Jergosh, Oggleflint in the cave before the lava")
		-- Rooms without a skull in the drawing, read from guides that agree
		local function at(file, id)
			for _, pl in ipairs(nsD.BOSS_PINS[file]) do
				for j = 3, #pl do if pl[j][1] == id then return pl[1] * 1002, pl[2] * 668 end end
			end
			return 0, 0
		end
		local function inside(file, id, left, top, right, bottom)
			local x, y = at(file, id)
			return x > left and x < right and y > top and y < bottom
		end
		expect(inside(448238, 2749, 430, 120, 540, 215), "Shadowfang Keep: Razorclaw stands in the kitchen before the dining hall")
		expect(inside(455959, 2757, 670, 175, 715, 235), "The Stockade: Kam Deepfury is in the second northern cell of the right corridor")
		expect(inside(448094, 2781, 435, 120, 500, 180), "Razorfen Downs: Plaguemaw is marked in the room of Belnistrasz's ritual")
		-- "Maybe" is for a boss with several places, and he has no other
		local maybes, sures, lone = {}, {}, 0
		for _, places in pairs(nsD.BOSS_PINS) do
			for _, pl in ipairs(places) do
				for j = 3, #pl do
					local key = places.inst .. pl[j][2]
					if pl.maybe then maybes[key] = (maybes[key] or 0) + 1 else sures[key] = true end
				end
			end
		end
		for key, n in pairs(maybes) do if n < 2 or sures[key] then lone = lone + 1 end end
		expect(next(maybes) and lone == 0, "Who can be in one of several places has at least two marks, all of them faint")
		local drawings, floorOf = 0, {}
		for inst, floors in pairs(nsD.DUNGEON_MAPS) do
			for _, floor in ipairs(floors) do
				drawings = drawings + 1
				if floorOf[floor[1]] or type(floor[2]) ~= "string" then bad = bad + 1 end
				floorOf[floor[1]] = inst
			end
		end
		local rooms, marked = 0, {}
		for inst, here in pairs(nsD.DUNGEON_ROOMS) do
			for name, places in pairs(here) do
				rooms = rooms + 1
				if name ~= name:lower() or not next(places) then bad = bad + 1 end
				for file, pl in pairs(places) do
					marked[file .. name] = true
					if floorOf[file] ~= inst or #pl ~= 4 then bad = bad + 1 end
					if pl[1] <= 0 or pl[1] >= 1 or pl[2] <= 0 or pl[2] >= 1 or pl[3] <= 0 or pl[3] > 1 or pl[4] <= 0 or pl[4] > 1 then bad = bad + 1 end
				end
			end
		end
		expect(bad == 0 and rooms > 150, "Every room lies on a floor of its dungeon (" .. rooms .. " rooms)")
		local unmarked = {}
		for _, floors in pairs(nsD.DUNGEON_MAPS) do
			for _, floor in ipairs(floors) do
				for _, name in ipairs(floor.rooms or {}) do
					if not marked[floor[1] .. name:lower()] then unmarked[#unmarked + 1] = name end
				end
			end
		end
		table.sort(unmarked)
		expect(table.concat(unmarked, ", ") == "Dig One, The Forgotten Pool, The Grand Vestibule", "... and every room that opens a floor is marked on it, but for three the drawings do not show there")
		for file, places in pairs(nsD.BOSS_PINS) do
			if floorOf[file] ~= places.inst then bad = bad + 1 end
		end
		expect(bad == 0 and drawings == 68, "... and every one of them stands on a floor of its dungeon (" .. drawings .. " drawings)")
	end

	QL.menu = nil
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

-- Scenario 26: A continent's map lists the whole log, folded, and its zones under a bar of their own (marks, counts, search, tooltips)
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
	QL.menu = NavigatorForeverMenuFrame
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

	expect(QL.list() == "[+] Feralas, [+] Maraudon, [+] Orgrimmar, [+] Mage, ---, [+] Kalimdor Bölgeleri",
		"Kalimdor's map lists the headers of the log, folded, then a bar with its zones (" .. QL.list() .. ")")

	-- Its zones by name, each with how many quests are done
	QL.click("Kalimdor Bölgeleri")
	expect(fullSummaryCalls == 0, "The zones make zero heavy getZoneQuestSummary calls (full=" .. tostring(fullSummaryCalls) .. ")")
	local names = {}
	for _, row in ipairs(QL.rows()) do
		if row._item and row._item.kind == "zone" then names[#names + 1] = row._name._text end
	end
	local sorted = { unpack(names) }
	table.sort(sorted)
	expect(#names >= 4 and table.concat(names, ",") == table.concat(sorted, ","), "The zones stand by name (" .. table.concat(names, ",") .. ")")
	local ferRow, desRow, orgRow, durRow = QL.zone(1444), QL.zone(1443), QL.zone(1454), QL.zone(1411)
	expect(ferRow ~= nil and ferRow._right._text == "1/3" and ferRow._icon:IsShown()
		and ferRow._icon._tex == "Interface\\GossipFrame\\ActiveQuestIcon" and ferRow._icon._desat == false,
		"Feralas has 1 of 3 quests done and the golden '?' of a quest to turn in (" .. tostring(ferRow and ferRow._right._text) .. ")")
	expect(orgRow ~= nil and orgRow._icon:IsShown() and orgRow._icon._desat == true,
		"Orgrimmar capital city is listed with a grey '?' when the player has an unfinished quest there")
	expect(desRow ~= nil and not desRow._icon:IsShown(), "Maraudon's quest does not count for Desolace")
	expect(durRow ~= nil and not durRow._icon:IsShown() and durRow._right._text == "0/2" and not durRow._sub:IsShown(),
		"Durotar (no quests of the log) has no mark")

	-- Hovering Maraudon's header says its levels, its entrance and where a right-click leads
	local mTip = QL.tip(QL.header("Maraudon"))
	expect(mTip:find("Zindan, seviye 46-55", 1, true) ~= nil and mTip:find("Giris: Desolace", 1, true) ~= nil
		and mTip:find("<Sag tik: Desolace haritasini aç>", 1, true) ~= nil,
		"Hovering Maraudon's header shows its levels, its entrance and the right-click hint (" .. mTip .. ")")
	do
		local mage = QL.header("Mage")
		GameTooltip:Hide()
		mage._OnEnter(mage)
		expect(not GameTooltip:IsShown() and mage._name._textColor[1] == 1, "A header that is no place only lights up")
		mage._OnLeave(mage)
		expect(mage._name._textColor[1] == 0.5, "... and goes back to grey")
	end

	-- Left-clicking Maraudon's header opens it; the menu of its quest sets the 3D arrow to the entrance
	QL.click("Maraudon")
	local maraQRow = QL.quest(7041)
	expect(maraQRow ~= nil and maraQRow._name._text == "[48] Vyletongue Corruption" and maraQRow._right._text == "(Zindan)" and maraQRow._mark._alpha == 1,
		"Maraudon's header opens on '[48] Vyletongue Corruption (Dungeon)'")
	maraQRow._OnClick(maraQRow, "RightButton")
	do
		local cm = _G.NavigatorForeverQuestMenu
		local navBtn = nil
		for _, b in ipairs(cm and cm._rows or {}) do
			if b:IsShown() and b._entryKey == "nav" then navBtn = b; break end
		end
		expect(cm ~= nil and cm:IsShown() and navBtn ~= nil,
			"Right-clicking an incomplete dungeon quest on a continent's map opens Quest Action Menu")
		navBtn._OnClick(navBtn, "LeftButton")
	end
	expect(nsE.activeTarget ~= nil and nsE.activeTarget.mapID == 1443
		and nsE.activeTarget.label:find("Maraudon", 1, true) ~= nil,
		"Clicking Point 3D Arrow inside menu routes 3D arrow to the Maraudon entrance in Desolace")
	nsE.Core.clearWaypoint(true)
	runTimers(5)
	expect(QL.list():find("[-] Maraudon, 7041, ", 1, true) == 1, "On Desolace's map Maraudon's quest is on top (" .. QL.list() .. ")")
	WorldMapFrame:SetMapID(1414)
	runTimers(5)
	QL.click("Maraudon")
	expect(QL.header("Maraudon")._item.expanded == false, "Clicking the open Maraudon header folds it")
	QL.click("Maraudon", "RightButton")
	expect(WorldMapFrame:GetMapID() == 1443, "Right-clicking Maraudon's header opens its entrance zone map (Desolace)")
	WorldMapFrame:SetMapID(1414)
	runTimers(5)
	QL.click("Feralas", "RightButton")
	expect(WorldMapFrame:GetMapID() == 1444, "Right-clicking a zone's header opens its map (Feralas)")
	WorldMapFrame:SetMapID(1414)
	runTimers(5)
	QL.click("Mage", "RightButton")
	expect(WorldMapFrame:GetMapID() == 1414 and QL.header("Mage")._item.expanded == false, "Right-clicking a header that is no place does nothing")

	-- Hovering Feralas lists its active quests and completion state in tooltip
	local zTip = QL.tip(QL.zone(1444))
	expect(zTip:find("The Ogres of Feralas[^\n]*Tamamland") ~= nil and zTip:find("Testing the Vessel", 1, true) ~= nil,
		"Hovering a zone on Kalimdor lists its active quests and Complete status in tooltip")

	-- A search goes through the names of quests, headers and zones
	QL.search("vyletongue")
	expect(QL.list() == "[-] Maraudon, 7041", "Searching dungeon quest 'vyletongue' on Kalimdor opens Maraudon's header on it (" .. QL.list() .. ")")
	QL.search("feralas")
	expect(QL.list() == "[-] Feralas, 2980, 3123, ---, [-] Kalimdor Bölgeleri, z1444",
		"Searching 'feralas' finds all quests of its header, and the zone (" .. QL.list() .. ")")
	QL.search("vessel")
	expect(QL.list() == "[-] Feralas, 3123", "Searching a quest's name shows that quest alone under its header (" .. QL.list() .. ")")
	QL.search("zzz")
	expect(QL.list() == "" and QL.menu._emptyText:IsShown() and QL.menu._emptyText._text == "Aramaya uygun görev bulunamadi.", "A search without a hit says so")

	-- Restore mocks cleanly
	QL.search("")
	QL.menu = nil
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
	QL.menu = menuX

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

	expect(QL.list():find("[-] The Hinterlands, 2995, [-] Feralas, 3123, [-] Stranglethorn Vale, 580, ", 1, true) == 1,
		"The Hinterlands lists its own quest (2995) and those of other headers with work here, Testing the Vessel (3123) and "
		.. "Whiskey Slim's Lost Grog (580), each under its header (" .. QL.list() .. ")")
	expect(QL.quest(580)._pinned == true and QL.quest(2995)._pinned == false, "The focused one (580) is lit in its place")
	do
		local seen = {}
		for _, row in ipairs(QL.rows()) do
			local q = row._item and row._item.quest
			if q then seen[q.id] = (seen[q.id] or 0) + 1 end
		end
		local twice = 0
		for _, n in pairs(seen) do if n > 1 then twice = twice + 1 end end
		expect(twice == 0 and select(2, QL.list():gsub("%] Mage", "")) == 1, "No quest and no header is listed twice")
	end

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
	QL.unfold("Eastern Kingdoms Bölgeleri")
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
	QL.menu = nil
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

-- The log's headers on the maps of continents: dungeons, raids and a dungeon of Forever that only the log's header names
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
	QL.menu = NavigatorForeverMenuFrame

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

	nsDG.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1414) -- Kalimdor
	WorldMapFrame:Show()
	nsDG.UI.refreshMenu()
	runTimers(10)

	local all = "[+] Maraudon, [+] Blackmaw Hold, [+] Azshara, [+] Blackrock Depths, [+] Molten Core"
	expect(QL.list() == all .. ", ---, [+] Kalimdor Bölgeleri", "Kalimdor lists the whole log, in the log's own order (" .. QL.list() .. ")")
	expect(QL.tip(QL.header("Blackmaw Hold")):find("Giris: Azshara", 1, true) ~= nil
		and QL.tip(QL.header("Molten Core")):find("Baskin, seviye", 1, true) ~= nil,
		"Blackmaw Hold's header knows its entrance, Molten Core's that it is a raid (" .. QL.tip(QL.header("Molten Core")) .. ")")
	QL.click("Molten Core")
	expect(QL.quest(7487)._right._text == "(Baskin)", "A raid's quest is marked as one")
	QL.click("Molten Core")

	-- Azshara outdoor zone row only counts Betrayed (1), NOT Blackmaw Hold's quest!
	QL.click("Kalimdor Bölgeleri")
	local azRow = QL.zone(1447)
	expect(azRow ~= nil and azRow._item.activeCount == 1, "Azshara's row counts only its outdoor quest (Betrayed), not Blackmaw Hold's")

	WorldMapFrame:SetMapID(1415)
	runTimers(10)
	expect(QL.list():find(all .. ", ---, [-] Eastern Kingdoms Bölgeleri, z", 1, true) == 1, "Eastern Kingdoms lists the same log (" .. QL.list() .. ")")
	WorldMapFrame:SetMapID(947)
	runTimers(10)
	expect(QL.list() == all, "So does the world's map, which has no zones to list (" .. QL.list() .. ")")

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
	QL.menu = nil
	nsDG.Core.clearQuestCache(true)
	WorldMapFrame:SetMapID(1429)
	runTimers()
end)();

-- The world map in combat: an addon may not open it, and on WoW Forever may not switch an open one (its pins call a
-- protected function). The player is told why nothing happens, and no panel opens under the closed map.
(function()
	for _, toc in ipairs({ 16001, 11509 }) do
		local name = toc == 11509 and "Classic Era" or "WoW Forever"
		local old = { build = GetBuildInfo, combat = InCombatLockdown, set = WorldMapFrame.SetMapID, toggle = ToggleWorldMap,
			open = C_Map.OpenWorldMap }
		GetBuildInfo = function() return toc == 11509 and "1.15.9" or "1.60.1", "1", "", toc end
		WorldMapFrame:Hide()
		local s = newSession({ lang = "tr" })
		s.Core.resolveActiveQuestNavTarget = function() return { mapID = 1437, nx = 0.5, ny = 0.5, label = "Hedef" } end
		WorldMapFrame:SetMapID(1429)
		s.UI.openMenu("quests")
		local menu = NavigatorForeverMenuFrame -- before the sessions above open theirs with the map
		runTimers(10)
		expect(WorldMapFrame:IsShown() and menu:IsShown(), name .. ": outside combat a click opens the map with the panel")
		QL.menu = menu
		local headerRow, questRow = QL.rows()[1], QL.quest(1003)
		QL.menu = nil
		menu._tabs.explore._OnClick(menu._tabs.explore)
		runTimers(10)
		local row
		for _, ch in ipairs(menu._listHolder._children) do if ch._sub and ch._OnClick then row = ch break end end

		local switches, toggles = 0, 0
		WorldMapFrame.SetMapID = function(self, id) switches = switches + 1; return old.set(self, id) end
		ToggleWorldMap = function() toggles = toggles + 1; return old.toggle() end
		C_Map.OpenWorldMap = function(id)
			if not WorldMapFrame:IsShown() then toggles = toggles + 1 end
			return old.open(id)
		end
		local function told()
			local n = 0
			for _, m in ipairs(chatLog) do if m:find("harita açilamaz", 1, true) then n = n + 1 end end
			return n
		end
		local quest = { id = 1003, name = "Gold Dust Exchange", status = "active", targetMapID = 1437 }
		local ways = {
			{ "a zone row", function() row._item = { kind = "zone", zoneID = 1437 }; row._OnClick(row, "LeftButton") end },
			{ "a header of the log", function()
				headerRow._item = { kind = "header", key = "log:Westfall", title = s.Core.getMapName(1437), quests = { { id = 1003 } } }
				headerRow._OnClick(headerRow, "RightButton")
			end },
			{ "a profession trainer", function()
				row._item = { kind = "profession", mapID = 1437, prof = { 0.5, 0.5, "Usta" } }
				row._OnClick(row, "LeftButton")
			end },
			{ "a quest's target", function()
				questRow._item = { kind = "quest", quest = quest, mapID = 1429 }
				questRow._OnClick(questRow, "RightButton")
				for _, b in ipairs((_G.NavigatorForeverQuestMenu and _G.NavigatorForeverQuestMenu._rows) or {}) do
					if b:IsShown() and b._entryKey == "nav" then b._OnClick(b, "LeftButton"); break end
				end
			end },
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
		WorldMapFrame.SetMapID, ToggleWorldMap, GetBuildInfo, C_Map.OpenWorldMap = old.set, old.toggle, old.build, old.open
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
		local counts, summary = s.Core.getZoneQuestCounts(1447), s.Core.getZoneQuestSummary(1447)
		local place = s.Core.getLogHeaderPlace("Blackmaw Hold", { { id = 89001 } })
		local zones = era and 2 or 1
		expect(counts and counts.logActive == 2 and counts.zoneLogActive == zones,
			name .. ": a quest under a dungeon's header is not counted for the zone again")
		expect(summary and summary.logActive == 2 and summary.zoneLogActive == zones, name .. ": nor in the zone's full list")
		expect(era and place == nil or not era and place.dungeon == true and place.mapID == 1447,
			name .. (era and ": the header is no place there" or ": the header leads to the dungeon's entrance"))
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

-- The game's quest tracker reads what the map and the game's Quest Log keep. Whatever an addon's own call writes there is
-- marked as the addon's, the tracker with it, and in combat the game stops the tracker ("Auras cannot be accessed when
-- secret while tainted by 'NavigatorForever'", seen on reaching level 14). So on WoW Forever nothing here may call these
-- functions itself: the game's code does it, through C_Map.OpenWorldMap.
(function()
	local direct = {}
	local owners = {
		{ _G, "ToggleWorldMap" }, { _G, "QuestMapFrame_OpenToQuestDetails" }, { _G, "QuestMapFrame_ShowQuestDetails" },
		{ WorldMapFrame, "SetMapID" }, { WorldMapFrame, "HandleUserActionOpenQuestLog" },
	}
	local old = { build = GetBuildInfo, log = C_QuestLog.GetLogIndexForQuestID, text = GetQuestLogQuestText, open = C_Map.OpenWorldMap }
	for _, o in ipairs(owners) do
		local owner, name = o[1], o[2]
		local fn = owner[name]
		o.fn = fn
		owner[name] = function(...)
			if (gameRuns or 0) == 0 then direct[#direct + 1] = name end
			if fn then return fn(...) end
		end
	end
	local function clean(what)
		runTimers()
		expect(#direct == 0, what .. " (" .. table.concat(direct, ", ") .. ")")
		direct = {}
	end
	local function game(fn) gameRuns = (gameRuns or 0) + 1; fn(); gameRuns = gameRuns - 1 end

	GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
	C_QuestLog.GetLogIndexForQuestID = function(id) return (id == 1003 or id == 1008) and 5 or nil end
	GetQuestLogQuestText = function(idx) if idx == 5 then return "The kobolds took it all.", "Bring the dust to Remy." end end
	game(function() WorldMapFrame:Hide(); WorldMapFrame:SetMapID(1429) end)
	local s = newSession({ lang = "tr" })
	s.Core.resolveActiveQuestNavTarget = function() return { mapID = 1437, nx = 0.4, ny = 0.6, label = "Hedef" } end
	direct = {}

	s.UI.openMenu("quests")
	local menu = NavigatorForeverMenuFrame
	expect(WorldMapFrame:IsShown() and menu:IsShown(), "The panel's button opens the closed map with the panel")
	clean("... and the game opens the map, not the addon")

	local dh = menu._detailHolder
	local row = QL.quest(1003)
	row._OnClick(row, "LeftButton")
	expect(menu:IsShown() and dh:IsShown() and dh._title:GetText() == "Gold Dust Exchange", "A click on a quest the player has opens it on our own page")
	clean("... without the game's quest page")
	expect(dh._descText:GetText():find("Bring the dust to Remy.", 1, true) and dh._storyText:IsShown()
		and dh._storyText:GetText():find("The kobolds took it all.", 1, true), "The page shows the quest's text from the game's Quest Log")
	do -- a client that does not heed the number gives the words of the quest selected in its log
		local heeds, selected = GetQuestLogQuestText, C_QuestLog.GetSelectedQuest
		local picked = 1008
		C_QuestLog.GetSelectedQuest = function() return picked end
		local goal, story = s.Core.getQuestLogText(1003)
		expect(goal == "Bring the dust to Remy." and story == "The kobolds took it all.", "With another quest selected in the log, the words are still this quest's")
		GetQuestLogQuestText = function() return "Another tale.", "Do something else." end
		goal, story = s.Core.getQuestLogText(1003)
		expect(goal == nil and story == nil, "... and none at all when the game gives those of the selected quest instead")
		picked = 1003
		goal = s.Core.getQuestLogText(1003)
		expect(goal == "Do something else.", "The selected quest's own words are taken as they come")
		GetQuestLogQuestText, C_QuestLog.GetSelectedQuest = heeds, selected
	end
	menu._subBars.detail._navBtn._OnClick(menu._subBars.detail._navBtn)
	expect(s.activeTarget and s.activeTarget.mapID == 1437 and s.activeTarget.label == "Hedef" and activeMapID == 1437,
		"Its button sets the arrow to what the quest asks for, not to who gave it, and shows that map")
	clean("... and the game switches the map, not the addon")

	s.Core.showMap(1429)
	expect(activeMapID == 1429, "A switch to another map reaches the map")
	s.UI.openQuestDetailsExternal(1003, 1429, "active")
	expect(dh:IsShown(), "Another addon's request for a quest the player has opens our page")
	NavigatorForeverAPI.showMap(1437)
	clean("Switching the map and opening quests from outside the panel stay with the game too")

	game(function() WorldMapFrame:Hide() end)
	runTimers()
	s.Core.openQuestInPanel(1003, 1429)
	expect(WorldMapFrame:IsShown() and menu:IsShown(), "A quest clicked in the tracker opens the closed map")
	clean("... through the game")
	game(function() WorldMapFrame:Hide() end)
	runTimers()
	local hud = NavigatorForeverTrackerHUD
	hud._OnClick(hud, "LeftButton")
	expect(WorldMapFrame:IsShown() and activeMapID == 1437, "A click on the arrow opens the map at its target")
	clean("... through the game")

	-- Where the call does nothing, the map still opens, the old way
	C_Map.OpenWorldMap = function() end
	game(function() WorldMapFrame:Hide() end)
	expect(s.Core.openMap(1429) == true and WorldMapFrame:IsShown() and activeMapID == 1429, "Should the game's call do nothing, the map opens the old way")

	s.Core.clearWaypoint(true)
	for _, o in ipairs(owners) do o[1][o[2]] = o.fn end
	GetBuildInfo, C_QuestLog.GetLogIndexForQuestID, GetQuestLogQuestText, C_Map.OpenWorldMap = old.build, old.log, old.text, old.open
	WorldMapFrame:Hide()
end)();

-- TranslateForever's translations on our quest details page (its table TranslateForeverAPI), with a stand-in that keeps
-- what it was asked. The table comes after our files are loaded, as it does when that addon loads later.
(function()
	local old = { build = GetBuildInfo, log = C_QuestLog.GetLogIndexForQuestID, text = GetQuestLogQuestText, objectives = mockQuestObjectives[1003] }
	GetBuildInfo = function() return "1.60.1", "1", "", 16001 end
	C_QuestLog.GetLogIndexForQuestID = function(id) return id == 1003 and 5 or nil end
	GetQuestLogQuestText = function(idx) if idx == 5 then return "The kobolds took it all.", "Bring the dust to Remy." end end
	mockQuestObjectives[1003] = { { text = "Gold Dust: 3/10", finished = false, numFulfilled = 3, numRequired = 10 } }
	local s = newSession({ lang = "en" })
	WorldMapFrame:SetMapID(1429)
	s.UI.openMenu("quests")
	s.UI.openQuestDetailsExternal(1003, 1429, "active")
	runTimers()
	local dh = NavigatorForeverMenuFrame._detailHolder
	local function words(title, goal, story, what)
		expect(dh._title:GetText() == title and dh._descText:GetText():sub(1, #goal) == goal
			and dh._descText:GetText():find("- Gold Dust: 3/10", 1, true) and dh._storyText:GetText() == story, what)
	end
	local EN = { "Gold Dust Exchange", "Bring the dust to Remy.", "The kobolds took it all." }
	local TR = { "Altin Tozu", "Tozu Remy'ye getir.", "Kobold'lar hepsini aldi." }
	expect(dh:IsShown(), "The page of a quest the player has is open")
	words(EN[1], EN[2], EN[3], "Without TranslateForever the page is in the original")
	expect(not (dh._langBtn and dh._langBtn:IsShown()), "... and has no language button")

	local state, tr, font, asked, clicks, watchers = "translated", nil, nil, {}, {}, {}
	local all = { title = TR[1], objective = TR[2], description = TR[3] }
	tr = all
	local function changed() for _, fn in ipairs(watchers) do fn() end end
	TranslateForeverAPI = {
		version = 1,
		Quest = function(id, texts) asked[#asked + 1] = { id = id, texts = texts } return tr, state end,
		ClickQuest = function(id, texts, frame)
			clicks[#clicks + 1] = { id = id, texts = texts, frame = frame }
			if state == "off" then tr, state = all, "translated" else tr, state = nil, "off" end
			changed()
			changed()
		end,
		QuestTag = function() return "TR" end,
		QuestTip = function(_, texts) return { state == "off" and "Translate" or "Original text", "About " .. tostring(texts.title) } end,
		QuestFont = function() if font then return font, 2 end end,
		OnQuestChange = function(fn) watchers[#watchers + 1] = fn end,
	}
	local function button(text, r, what)
		local b = dh._langBtn
		expect(b and b:IsShown() and b._label:GetText() == text and b._label._textColor[1] == r, what)
	end
	local function original(texts)
		local n = 0
		for _ in pairs(texts) do n = n + 1 end
		return n == 3 and texts.title == EN[1] and texts.objective == EN[2] and texts.description == EN[3]
	end
	local GOLD, BLUE = 1, 0.37

	-- Its height follows the text: a longer story makes a longer page
	dh._storyText.GetStringHeight = function(self) return #(self._text or "") * 2 end
	s.UI.refreshAll()
	words(TR[1], TR[2], TR[3], "With TranslateForever the title, what the quest asks and its story are translated, the progress stays the game's")
	button("[TR]", GOLD, "... with its button in gold")
	expect(#watchers == 1 and asked[#asked].id == 1003 and original(asked[#asked].texts), "It is asked with the original texts, without the progress lines")
	local short = dh._h
	all.description = TR[3]:rep(5)
	changed()
	runTimers()
	expect(dh._storyText:GetText() == all.description and dh._h == short + #TR[3] * 4 * 2, "The page grows with a longer translation")
	all.description = TR[3]
	s.UI.refreshAll()
	expect(original(asked[#asked].texts) and #watchers == 1, "Drawn again, it still asks with the original texts, and is told of changes once")

	-- A click goes back to the original, another one translates again; however many calls come, the page is drawn once
	local b, n = dh._langBtn, #asked
	b._OnClick(b)
	expect(#clicks == 1 and clicks[1].id == 1003 and clicks[1].frame == dh and original(clicks[1].texts), "A click on the button is handed to TranslateForever")
	expect(#asked == n, "... and nothing is drawn within its call")
	runTimers()
	expect(#asked == n + 1, "... but once, after it")
	words(EN[1], EN[2], EN[3], "The original is back")
	button("[TR]", BLUE, "... with the button in blue")
	b._OnClick(b)
	runTimers()
	words(TR[1], TR[2], TR[3], "Another click translates again")

	-- The button's hover
	local lines = {}
	local oldAdd, oldOwned = rawget(GameTooltip, "AddLine"), rawget(GameTooltip, "IsOwned")
	GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
	b._OnEnter(b)
	expect(b._label._textColor[1] == 1 and b._label._textColor[2] == 1 and b._label._textColor[3] == 1
		and lines[1] == "Original text" and lines[2] == "About " .. EN[1], "Pointed at, the button is white and says what a click does")
	GameTooltip.IsOwned = function(_, owner) return owner == b end
	lines = {}
	b._OnClick(b)
	runTimers()
	expect(lines[1] == "Translate", "After a click its tooltip says the new thing")
	b._OnLeave(b)
	button("[TR]", BLUE, "Left again, it has its colour back")
	GameTooltip.AddLine, GameTooltip.IsOwned = oldAdd, oldOwned

	-- Some of it only, waiting for the rest, nothing at all
	tr, state = { title = TR[1], description = "" }, "partial"
	changed()
	runTimers()
	words(TR[1], EN[2], EN[3], "What has no translation stays in the original")
	button("[TR]", GOLD, "... with the button in gold")
	tr, state = { title = TR[1] }, "waiting"
	changed()
	runTimers()
	words(TR[1], EN[2], EN[3], "While the rest is on its way, what there is stays")
	button("[...]", GOLD, "... and the button shows the wait")
	tr, state = all, "translated"
	changed()
	runTimers()
	words(TR[1], TR[2], TR[3], "The translation that came is on the page")
	tr, state = nil, "none"
	changed()
	runTimers()
	words(EN[1], EN[2], EN[3], "A quest without a translation stays in the original")
	button("[TR]", BLUE, "... and keeps the button, to ask for one")

	-- A language whose letters the game's font does not have
	local own = { dh._title:GetFont() }
	tr, state, font = { title = TR[1], description = TR[3] }, "partial", "Fonts\\Open.ttf"
	changed()
	runTimers()
	local tf, ts = dh._title:GetFont()
	local sf, ss = dh._storyText:GetFont()
	expect(tf == font and ts == 15 and sf == font and ss == 13 and dh._descText:GetFont() == own[1],
		"A translation is written in the font TranslateForever names, the original in the page's own")
	tr, state = nil, "off"
	changed()
	runTimers()
	tf, ts = dh._title:GetFont()
	sf, ss = dh._storyText:GetFont()
	expect(tf == own[1] and ts == 13 and sf == own[1] and ss == 11, "Back in the original, the page's own font is back")
	font = nil

	-- A title of two lines does not lie on the line under it, nor on the button
	local metaY, lineY, btnY = dh._meta._at[3], dh._topLine._at[5], b._at[5]
	dh._title.GetStringHeight = function() return 27 end
	s.UI.refreshAll()
	expect(dh._meta._at[3] == metaY - 14 and dh._topLine._at[5] == lineY - 14 and b._at[5] == btnY - 14, "A title of two lines moves what is under it down")
	dh._title.GetStringHeight = nil

	-- Errors on the other side
	tr, state = all, "translated"
	local api = TranslateForeverAPI
	TranslateForeverAPI = { version = 1, Quest = function() error("broken") end, OnQuestChange = function() error("broken") end }
	s.UI.refreshAll()
	words(EN[1], EN[2], EN[3], "An error over there leaves the page in the original")
	expect(not b:IsShown(), "... without the button")
	TranslateForeverAPI = { version = 1, Quest = api.Quest }
	s.UI.refreshAll()
	b._OnEnter(b)
	b._OnClick(b)
	runTimers()
	words(TR[1], TR[2], TR[3], "Functions that are missing over there do no harm")
	TranslateForeverAPI = api

	-- A closed page is not drawn
	NavigatorForeverMenuFrame._subBars.detail._backBtn._OnClick(NavigatorForeverMenuFrame._subBars.detail._backBtn)
	runTimers()
	n = #asked
	changed()
	runTimers()
	expect(not dh:IsShown() and #asked == n, "News for a page that is closed draws nothing")

	-- A quest nobody has a word about: nothing to translate, no button
	s.UI.openQuestDetailsExternal(987654, 1429, "available")
	runTimers()
	expect(dh:IsShown() and dh._title:GetText() == "Quest #987654" and #asked == n and not b:IsShown(), "A page without a text has no button")

	TranslateForeverAPI = nil
	mockQuestObjectives[1003] = old.objectives
	GetBuildInfo, C_QuestLog.GetLogIndexForQuestID, GetQuestLogQuestText = old.build, old.log, old.text
	WorldMapFrame:Hide()
end)();

-- The Quests tab next to the game's own Quest Log: its art, its order, what stands under a quest, and what a client without
-- that art or with a folded log gets
;(function()
	local Q, DB = C_QuestLog, mockQuestieMods.QuestieDB
	local old = {
		atlas = C_Texture.GetAtlasInfo, info = Q.GetInfo, num = Q.GetNumQuestLogEntries, on = Q.IsOnQuest, complete = Q.IsComplete,
		tag = Q.GetQuestTagInfo, objectives = Q.GetQuestObjectives, doable = DB.IsDoableVerbose, build = GetBuildInfo, title = GetQuestLogTitle,
		loader = QuestieLoader, inInstance = IsInInstance,
	}
	local entries = {
		{ isHeader = true, title = "Westfall" },
		{ questID = 9201, title = "Red Leather Bandanas", level = 15 },
		{ isHeader = true, title = "Elwynn Forest" },
		{ questID = 1003, title = "Gold Dust Exchange", level = 7 },
		{ questID = 9202, title = "Hogger", level = 11 },
		{ questID = 9203, title = "A hidden one", level = 11, isHidden = true },
		{ isHeader = true, title = "Empty Header" },
		{ isHeader = true, title = "Warsong Gulch" },
		{ questID = 9204, title = "Fight for Warsong Gulch", level = 10 },
	}
	local inLog = { [9201] = true, [1003] = true, [9202] = true, [9203] = true, [9204] = true }
	Q.GetNumQuestLogEntries = function() return #entries, 4 end
	Q.GetInfo = function(i) return entries[i] end
	Q.IsOnQuest = function(id) return inLog[id] == true end
	Q.IsComplete = function() return false end
	Q.GetQuestTagInfo = function(id) return id == 9202 and { tagID = 1 } or id == 9204 and { tagID = 41 } or nil end
	Q.GetQuestObjectives = function(id)
		if id == 1003 then
			return { { text = "0/10 Gold Dust", type = "item", finished = false, numFulfilled = 0, numRequired = 10 },
				{ text = "3/3 Candle", type = "item", finished = true, numFulfilled = 3, numRequired = 3 },
				{ text = "Speak with Remy", type = "event", finished = false, numFulfilled = 0, numRequired = 1 } }
		end
	end
	local states = {}
	DB.IsDoableVerbose = function(id, ...)
		if states[id] then return false, nil, states[id] end
		if inLog[id] then return false, nil, 2 end
		return old.doable(id, ...)
	end
	local art = false
	C_Texture.GetAtlasInfo = function(name)
		if art == "forever" and (name:find("^common%-button%-list%-") or name:find("^UI%-QuestPoi%-") or name:find("^UI%-QuestIcon%-")
			or name:find("^Quest%-In%-Progress%-Icon%-")) then return { width = 32, height = 32 } end
		if art == "era" and name:find("Options_ListExpand_", 1, true) then return { width = 32, height = 32 } end
		return old.atlas(name)
	end
	local function open(db)
		WorldMapFrame:Hide()
		WorldMapFrame:SetMapID(1429)
		local s = newSession(db)
		s.Core.clearQuestFocus()
		s.UI.openMenu("quests")
		QL.menu = NavigatorForeverMenuFrame
		runTimers(10)
		return s, QL.menu
	end

	art = "forever"
	local s, m = open({ lang = "en" })
	expect(QL.list() == "[-] Elwynn Forest, 1003, 9202, [+] Available Quests (1), [+] Not Yet Available (1), ---, [+] Westfall, [+] Warsong Gulch",
		"The header of the zone on the map is open on top, the rest of the log stands folded below a line; a hidden quest and an empty "
		.. "header are left out (" .. QL.list() .. ")")
	local elwynn, westfall, dust, hogger = QL.header("Elwynn"), QL.header("Westfall"), QL.quest(1003), QL.quest(9202)
	expect(elwynn._sign._atlas == "common-button-list-minus" and westfall._sign._atlas == "common-button-list-plus"
		and elwynn._textures[1]._atlas == "common-button-list-collapseExpand", "The bars have the game's own art, its minus and its plus")
	expect(elwynn._name._textColor[1] > 0.9 and westfall._name._textColor[1] == 0.5, "The header with work on the map is bright, the others grey")
	expect(QL.lines(dust) == "0/10 Gold Dust | Speak with Remy" and dust._lines[1].dash:IsShown() and dust._lines[1].dash._text == "- ",
		"Under a quest stands what is left to do, a line each; what is done is not there (" .. QL.lines(dust) .. ")")
	expect(dust._name._text == "[7] Gold Dust Exchange" and not dust._right:IsShown() and QL.lines(hogger) == "", "A plain quest has its level and name, no more")
	expect(hogger._name._text == "[11+] Hogger" and hogger._right._text == "(Elite)" and hogger._right:IsShown(), "An elite one has the game's tag")
	expect(dust._mark._round and dust._mark._base._atlas == "UI-QuestPoi-QuestNumber" and dust._mark._sign._atlas == "Quest-In-Progress-Icon-yellow"
		and not dust._mark._glow:IsShown(), "A quest of the log has the game's round mark")

	-- The mark sets the focus, in the game's own colours
	dust._mark._OnClick(dust._mark, "LeftButton")
	runTimers()
	dust = QL.quest(1003)
	expect(s.Core.getFocusedQuestID() == 1003 and dust._mark._glow:IsShown() and dust._mark._base._atlas == "UI-QuestPoi-QuestNumber-SuperTracked"
		and dust._hl:IsShown() and not QL.quest(9202)._hl:IsShown(), "A click on the mark focuses the quest: it glows, and its row is lit")
	QL.click("Elwynn")
	expect(QL.quest(1003) == nil, "The focused quest's header folds when the player folds it")
	QL.click("Elwynn")
	s.Core.clearQuestFocus()
	runTimers()

	-- What folds and unfolds, and what is remembered
	QL.header("Available")._over = true
	QL.click("Available Quests")
	expect(QL.header("Available")._name._textColor[3] == 1, "The bar under the mouse stays lit when a click folds or unfolds it")
	QL.header("Available")._over = false
	QL.click("Warsong")
	expect(QL.quest(9204)._right._text == "(PvP)" and QL.quest(9204)._mark._alpha == 1 and s.db.questFolds.available == true
		and s.db.questFolds["log:Warsong Gulch"] == nil, "A battleground's quest is marked PvP; only our own bars are saved")
	expect(QL.tip(QL.header("Available")):find("Elwynn Forest: 1/", 1, true) ~= nil, "The pick-ups' bar says how much of the zone is done (" .. QL.tip(QL.header("Available")) .. ")")
	local saved = s.db
	entries[#entries + 1] = { questID = 9205, title = "Another one", level = 10 }
	inLog[9205] = true
	s.Core.clearQuestCache(true)
	s.UI.refreshMenu()
	expect(QL.list():find("Warsong Gulch, 9204, 9205", 1, true) ~= nil, "A new quest of the log is listed at once")
	entries[#entries], inLog[9205] = nil, nil

	-- A quest whose parent quest is under way can be picked up; it is not in the log (Questie: PARENT_ACTIVE)
	states[1002] = DB.DoableStates.PARENT_ACTIVE
	s.Core.clearQuestCache(true)
	s.UI.refreshMenu()
	expect(QL.quest(1002) ~= nil and QL.quest(1002)._icon:IsShown() and not QL.quest(1002)._mark:IsShown()
		and QL.list():find("Available Quests (1), 1002", 1, true) ~= nil, "A quest that comes with another one under way is among those to pick up")
	states[1002] = nil

	-- Long names wrap and the row grows with them
	do
		local row = QL.quest(1003)
		local before = row._h
		row._name.GetStringHeight = function() return 26 end
		row._lines[1].text.GetStringHeight = function() return 24 end
		s.UI.refreshMenu()
		expect(row._item.quest.id == 1003 and row._h == before + 12 + 10 and row._lines[1].text._at[5] == -37,
			"A name or an objective on two lines makes its row as much higher (" .. tostring(row._h) .. " after " .. tostring(before) .. ")")
		row._name.GetStringHeight, row._lines[1].text.GetStringHeight = nil, nil
	end
	m:Hide()

	-- The next login: our own bars as they were left, the log's headers as at first
	s, m = open(saved)
	expect(QL.list() == "[-] Elwynn Forest, 1003, 9202, [-] Available Quests (1), 1002, [+] Not Yet Available (1), ---, [+] Westfall, [+] Warsong Gulch",
		"After a new login the bar of the pick-ups is still open and the log's headers follow the map (" .. QL.list() .. ")")
	m:Hide()

	-- Without Questie the list is the game's log
	QuestieLoader = nil
	s, m = open({ lang = "en" })
	expect(QL.list():find("Elwynn Forest", 1, true) and QL.list():find("Westfall", 1, true) and QL.list():find("Warsong Gulch", 1, true)
		and not QL.list():find("Available", 1, true), "Without Questie the tab lists the log's headers (" .. QL.list() .. ")")
	m._tabs.quests._OnClick(m._tabs.quests)
	for _, title in ipairs({ "Elwynn", "Westfall" }) do QL.unfold(title) end
	expect(QL.quest(1003) ~= nil and QL.quest(9201) ~= nil and QL.lines(QL.quest(1003)) == "0/10 Gold Dust | Speak with Remy",
		"... with their quests and what is left to do")
	local kept = entries
	entries = {}
	s.Core.clearQuestCache(true)
	inLog = {}
	s.UI.refreshMenu()
	expect(QL.list() == "" and m._emptyText:IsShown() and m._emptyText._text:find("install Questie", 1, true) ~= nil,
		"With an empty log it says what Questie would add (" .. tostring(m._emptyText._text) .. ")")
	m:Hide()
	QuestieLoader, entries = old.loader, kept
	inLog = { [9201] = true, [1003] = true, [9202] = true, [9204] = true }

	-- Classic Era: other art for the bars, no round marks, and a header folded in the game's own log keeps its quests back
	art = "era"
	GetBuildInfo = function() return "1.15.9", "1", "", 11509 end
	Q.GetInfo, Q.GetNumQuestLogEntries, Q.GetQuestTagInfo = nil, nil, nil
	local eraLog = {
		{ "Elwynn Forest", 0, nil, true, false }, { "Gold Dust Exchange", 7, nil, false, false, nil, nil, 1003 },
		{ "Westfall", 0, nil, true, true },
		{ "Duskwood", 0, nil, true, false },
	}
	GetNumQuestLogEntries = function() return #eraLog, 2 end
	GetQuestLogTitle = function(i) return unpack(eraLog[i], 1, 8) end
	s, m = open({ lang = "en" })
	expect(QL.list():find("[-] Elwynn Forest, 1003, ", 1, true) == 1 and QL.list():find(", ---, [+] Westfall", 1, true) ~= nil and not QL.list():find("Duskwood", 1, true),
		"Classic Era: the log's headers, the folded one too (" .. QL.list() .. ")")
	elwynn, westfall, dust = QL.header("Elwynn"), QL.header("Westfall"), QL.quest(1003)
	expect(elwynn._sign == nil and elwynn._endPiece._atlas == "Options_ListExpand_Right_Expanded" and westfall._endPiece._atlas == "Options_ListExpand_Right",
		"Classic Era: the bars are those of the game's Settings window")
	expect(not dust._mark._round and dust._mark._sign._tex == "Interface\\GossipFrame\\ActiveQuestIcon" and dust._mark:IsShown(),
		"Classic Era: a quest of the log has the question mark")
	QL.click("Westfall")
	local told = false
	for _, f in ipairs(frames) do
		if f._shown and f._text and tostring(f._text):find("folded in the game's own log", 1, true) then told = true end
	end
	expect(QL.header("Westfall")._item.expanded and told, "Classic Era: under a header folded in the game's log the list says where its quests are")
	QL.click("Westfall")
	told = false
	for _, f in ipairs(frames) do
		if f._shown and f._text and tostring(f._text):find("folded in the game's own log", 1, true) then told = true end
	end
	expect(not told, "... and folding it takes the note away")
	m:Hide()

	-- With none of that art the plain plus and minus stand in
	art = false
	s, m = open({ lang = "en" })
	expect(QL.header("Elwynn")._sign._tex == "Interface\\Buttons\\UI-MinusButton-Up" and QL.header("Westfall")._sign._tex == "Interface\\Buttons\\UI-PlusButton-Up",
		"A client without either art has the game's old plus and minus")
	m:Hide()

	QL.menu = nil
	C_Texture.GetAtlasInfo, GetBuildInfo = old.atlas, old.build
	Q.GetInfo, Q.GetNumQuestLogEntries, Q.IsOnQuest, Q.IsComplete = old.info, old.num, old.on, old.complete
	Q.GetQuestTagInfo, Q.GetQuestObjectives, DB.IsDoableVerbose = old.tag, old.objectives, old.doable
	GetNumQuestLogEntries, GetQuestLogTitle = nil, old.title
	WorldMapFrame:Hide()
end)();

-- The World Map's window: the player drags it by its title bar, and it is see-through while the player moves
(function()
	local old = { build = GetBuildInfo, map = WorldMapFrame, moving = IsPlayerMoving, cvarBool = GetCVarBool, cvar = C_CVar, combat = InCombatLockdown,
		w = UIParent._w, h = UIParent._h, button = WorldMapTitleButton, reset = WorldMapTitleDropdown_Reset }
	UIParent:SetSize(1920, 1080)
	local moving, fighting, cvar, large = false, false, { mapFade = true }, false
	IsPlayerMoving = function() return moving end
	InCombatLockdown = function() return fighting end
	GetCVarBool = function(name) return cvar[name] or false end
	C_CVar = { SetCVar = function(name, v) cvar[name] = v == "1" end }

	-- A map that no session before has touched; its corner is where its last SetPoint put it
	local map, watch
	local function start(era, db, before)
		GetBuildInfo = function() return era and "1.15.9" or "1.60.1", "1", "", era and 11509 or 16001 end
		map = frameStub("WorldMapFrame")
		for _, k in ipairs({ "ScrollContainer", "QuestLog", "GetCanvas", "GetCanvasContainer", "GetCanvasScale", "GetMapID", "AddMaskableTexture",
			"GetPinFrameLevelsManager", "AddCanvasClickHandler", "ProcessCanvasClickHandlers" }) do map[k] = old.map[k] end
		map._canvasClickHandlers = {}
		map.BorderFrame = not era and frameStub("WorldMapBorderFrame") or nil
		map.OnMapChanged, map.OnCanvasScaleChanged = function() end, function() end
		map.SetMapID = function(self, id) activeMapID = id; self:OnMapChanged() end
		map.IsMaximized = function() return large end
		map.game = function() map:ClearAllPoints(); map:SetPoint("TOPLEFT", "UIParent", "TOPLEFT", 16 / map:GetScale(), -104 / map:GetScale()) end
		map.Maximize = function() large = true; map:SetSize(1500, 1000); map:SetPoint("TOP", "UIParent", "TOP", 0, 0) end
		map.Minimize = function() large = false; map:SetSize(1160, 610); map.game() end
		map.GetLeft = function(self) return self._at[4] end
		map.GetTop = function(self) return 1080 / self:GetScale() + self._at[5] end
		map.StartMoving = function(self) assert(self._movable, "Frame is not movable"); self._drags = true end
		map.StopMovingOrSizing = function(self) self._drags = false end
		map.SetClampedToScreen = function(self, v) self._clamped = v end
		map.SetUserPlaced = function(self, v) self._userPlaced = v end
		map._OnShow = function(self) self.game() end
		large = false
		map:SetSize(1160, 610)
		WorldMapFrame = map
		if before then before(map) end
		local s = newSession(db)
		watch = nil
		for _, fr in ipairs(map._children) do watch = watch or (fr._OnUpdate and fr) end
		map:Show()
		runTimers()
		return s, s.db
	end
	local function at(x, y) return map._at[1] == "TOPLEFT" and math.abs(map._at[4] - x) < 0.01 and math.abs(map._at[5] - y) < 0.01 end
	local function bar()
		if WorldMapTitleButton then return WorldMapTitleButton end
		for _, fr in ipairs(map.BorderFrame._children) do if fr._OnDragStart then return fr end end
	end
	-- The game moves the frame itself while the mouse holds it: no SetPoint is called
	local function drag(x, y)
		local b = bar()
		b._OnDragStart(b, "LeftButton")
		if map._drags then map._at = { "TOPLEFT", UIParent, "TOPLEFT", x, y } end
		local held = map._drags
		b._OnDragStop(b)
		return held
	end
	local function check(name)
		for _, cb in ipairs(NavigatorForeverMenuFrame._settingsHolder._checks) do if cb._key == name then return cb end end
	end
	local function set(cb, on) cb:SetChecked(on); cb._OnClick(cb) end

	for _, era in ipairs({ false, true }) do
		local client = era and "Classic Era" or "WoW Forever"
		WorldMapTitleButton = era and frameStub("WorldMapTitleButton") or nil
		WorldMapTitleDropdown_Reset = era and function() map:ClearAllPoints(); map:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -104); map:SetUserPlaced(false) end or nil
		local s, db = start(era, { lang = "en" })
		expect(at(16, -104) and db.mapPoint == nil, client .. ": the map opens where the game puts it")
		if not era then
			local b = bar()
			expect(b:IsShown() and #b._textures == 0 and b._level == map.BorderFrame:GetFrameLevel(), "The title bar has a part to drag, without a picture and below the bar's own buttons")
		end
		expect(drag(700, -300) and at(700, -300) and db.mapPoint[1] == 700 and db.mapPoint[2] == -300, client .. ": dragged by its title bar, the map stays where it was let go")
		expect(map._drags == false and map._clamped == false and map._userPlaced == false, "... and the game keeps no place of its own for it")
		map:Hide()
		map:Show()
		expect(at(700, -300), "... also when it is opened again")
		map:game()
		expect(at(700, -300), "... and when the game places its windows anew")

		drag(5000, -5000)
		expect(at(1920 - 1160, 610 - 1080), "A place past the edge of the screen is brought back into it")
		drag(-300, 90)
		expect(at(0, 0), "... on every side")

		-- Scale: the corner stays, in the units of the screen
		drag(400, -200)
		db.mapScale = 0.8
		s.UI.applyMapScale()
		expect(at(500, -250), "Another scale leaves the map's corner where it is")
		db.mapScale = 1
		s.UI.applyMapScale()
		-- Wider with the Quest Log open, and back
		drag(1000, -200)
		expect(db.mapPoint[1] == 1000 and at(760, -200), "The place let go of is kept, the map in sight")
		map:SetSize(700, 610)
		map._OnSizeChanged(map, 700, 610)
		expect(at(1000, -200), "With the Quest Log folded it is there")
		map:SetSize(1160, 610)
		map._OnSizeChanged(map, 1160, 610)
		expect(at(760, -200), "... and with it open again the map moves only as far as it must")

		-- The large map
		map:Maximize()
		expect(map._at[1] == "TOP" and not drag(10, -10) and map._at[1] == "TOP", "The large map stays where the game has it")
		if not era then expect(not bar():IsShown(), "... without a part to drag") end
		map:Minimize()
		expect(at(760, -200) and drag(300, -100), "Small again, it is back in the player's place, and can be dragged")

		-- The setting and the reset
		s.UI.openMenu("settings")
		local holder = NavigatorForeverMenuFrame._settingsHolder
		expect(check("moveMap"):GetChecked() == true, "The settings have a line for it, turned on")
		set(check("moveMap"), false)
		expect(at(16, -104) and not drag(50, -50) and at(16, -104) and db.mapPoint[1] == 300, "Turned off, the map goes back to the game's place and cannot be dragged")
		set(check("moveMap"), true)
		expect(at(300, -100), "Turned on, it is where the player had it")
		SlashCmdList.NAVIGATORFOREVER("reset")
		expect(at(16, -104) and db.mapPoint == nil, "The reset gives it back to the game")
		if era then
			drag(300, -100)
			WorldMapTitleDropdown_Reset()
			expect(at(16, -104) and db.mapPoint == nil, "The reset in the game's own menu of the title bar does too")
		end

		-- Combat: a frame the game protects waits, any other moves
		drag(300, -100)
		map.IsProtected = function() return true end
		fighting = true
		map:game()
		expect(at(16, -104) and not drag(9, -9), "In a fight a protected map stays where the game puts it")
		fighting = false
		fire("PLAYER_REGEN_ENABLED")
		expect(at(300, -100), "... and goes to its place when the fight is over")
		map.IsProtected = nil
		fighting = true
		map:game()
		expect(at(300, -100), "A map the game does not protect is in its place in a fight too")
		local realSecret, hidden = issecretvalue, {}
		issecretvalue = function(v) return v == hidden or (realSecret and realSecret(v)) or false end
		map.GetWidth, map.GetHeight, map.IsMouseOver = function() return hidden end, function() return hidden end, function() return hidden end
		map:game()
		watch._OnUpdate(watch, 0.02)
		expect(at(300, -100), "... also while the game keeps the window's size secret")
		issecretvalue, map.GetWidth, map.GetHeight, map.IsMouseOver = realSecret, nil, nil, nil
		fighting = false

		-- Closed while the mouse holds it
		local b = bar()
		b._OnDragStart(b, "LeftButton")
		map:Hide()
		expect(map._drags == false, "Closing the map ends the drag")
		map:Show()

		-- See-through while moving. The game's own fade on WoW Forever writes the opacity on every frame.
		local base = 1
		if era then
			base = 0.8
			map:SetAlpha(base) -- the opacity Classic Era's own menu gives the map
		end
		local function frame(n)
			for _ = 1, n or 40 do
				if not era then map:SetAlpha(map:GetAlpha() + ((moving and cvar.mapFade and not map._over) and 0.5 or 1) * 0.1 - map:GetAlpha() * 0.1) end
				watch._OnUpdate(watch, 0.02)
			end
		end
		local function alpha(v) return math.abs(map:GetAlpha() - v) < 0.021 end
		frame()
		expect(alpha(base), client .. ": the map is opaque while the player stands")
		moving = true
		frame(1)
		expect(map:GetAlpha() < base and map:GetAlpha() > 0.55, "When the player starts to move it fades, and does not jump")
		frame()
		expect(alpha(era and 0.45 or 0.5), "... to the opacity of the setting")
		map._over = true
		frame()
		expect(alpha(base), "With the mouse on it the map is opaque")
		map._over = false
		frame()
		local minus, plus, fade = holder._fadeMinus, holder._fadePlus, holder._fadeCheck
		s.UI.openMenu("settings")
		expect(fade:GetChecked() == true and holder._fadeText:GetText() == (era and "45%" or "50%"), "The settings show the fade and its opacity")
		for _ = 1, 4 do minus._OnClick(minus) end
		frame()
		expect(holder._fadeText:GetText() == (era and "25%" or "30%") and alpha(era and 0.25 or 0.30), "A lower opacity is there at once")
		moving = false
		frame()
		expect(alpha(era and 0.25 or 0.30), "... and the map shows it for a moment to a player who stands")
		clock = clock + 2
		frame()
		expect(alpha(base), "... then it is as it was")
		for _ = 1, 30 do plus._OnClick(plus) end
		expect(holder._fadeText:GetText() == "95%", "The highest opacity is 95%")
		for _ = 1, 30 do minus._OnClick(minus) end
		expect(holder._fadeText:GetText() == "10%", "... the lowest 10%")
		clock = clock + 2
		frame()
		moving = true
		set(fade, false)
		if not era then expect(cvar.mapFade == false, "On WoW Forever the box is the game's own setting") end
		frame()
		expect(alpha(base), "Turned off, the map stays opaque")
		set(fade, true)
		frame()
		expect(alpha(0.10), "... and on again it fades")
		map:Hide()
		expect(alpha(base), "Closed, the map gets its opacity back")
		moving, cvar.mapFade = false, true
		NavigatorForeverMenuFrame:Hide()
	end

	-- Another addon that moves the map goes first
	WorldMapTitleButton = nil
	local _, db = start(false, { lang = "en", mapPoint = { 300, -100 } }, function(m) m:SetMovable(true) end)
	expect(at(16, -104) and bar() == nil and db.mapPoint[1] == 300, "Where another addon moves the map we leave its place alone")
	map:Hide()

	WorldMapFrame, GetBuildInfo, IsPlayerMoving, GetCVarBool, C_CVar, InCombatLockdown = old.map, old.build, old.moving, old.cvarBool, old.cvar, old.combat
	WorldMapTitleButton, WorldMapTitleDropdown_Reset, UIParent._w, UIParent._h = old.button, old.reset, old.w, old.h
end)();

-- The theme of PWui Forever: with it (on, changed, off) our frames, borders and plaques follow; without it nothing changes
(function()
	local ROCK, RING = "Interface\\FrameGeneral\\UI-Background-Rock", "Interface\\Minimap\\MiniMap-TrackingBorder"
	local function fakePWui()
		local P = { on = true, rgb = { 0.2, 0.2, 0.2 }, area = {}, calls = {}, fns = {} }
		P.Dark = function(tex, area) P.area[tex] = area; P.calls[tex] = (P.calls[tex] or 0) + 1 end
		P.Tint = function()
			if not P.on then return false, false, 1, 1, 1 end
			return true, true, P.rgb[1], P.rgb[2], P.rgb[3]
		end
		P.Color = function(_, r, g, b)
			if not P.on then return r, g, b end
			return P.rgb[1], P.rgb[2], P.rgb[3]
		end
		P.OnChange = function(fn) P.fns[#P.fns + 1] = fn; fn() end
		P.change = function(on, r, g, b)
			P.on, P.rgb = on, { r, g, b }
			for _, fn in ipairs(P.fns) do fn() end
		end
		return P
	end
	local function is(t, r, g, b)
		return t ~= nil and math.abs(t[1] - r) < 0.001 and math.abs(t[2] - g) < 0.001 and math.abs(t[3] - b) < 0.001
	end
	local function find(frame, field, value)
		for _, t in ipairs(frame._textures) do if t[field] == value then return t end end
	end
	local function open()
		mockQuestTimers = { { questID = 1102, questTimer = 600 } }
		DungeonBookForeverAPI = nil
		WorldMapFrame:Hide()
		WorldMapFrame:SetMapID(1429)
		local s = newSession({ lang = "en" })
		WorldMapFrame:Show()
		runTimers()
		-- the map opens the panel by itself; openMenu on an open panel would close it
		if not (NavigatorForeverMenuFrame and NavigatorForeverMenuFrame:IsShown()) then s.UI.openMenu("quests") end
		s.UI.refreshAll()
		runTimers()
		local m = NavigatorForeverMenuFrame
		m._tabs.dungeons._OnClick(m._tabs.dungeons, "LeftButton")
		runTimers()
		return m, NavigatorForeverQuestTimers, NavigatorForeverZoneInfoBar, m._dungeonCompanionCard
	end

	local P = fakePWui()
	PWui = P
	local m, timers, bar, card = open()
	local border = m._borderFrame._textures
	expect(#border == 3 and P.area[border[1]] == "windows" and P.area[border[2]] == "windows" and P.area[border[3]] == "windows",
		"PWui: the panel's frame and its two corners follow the theme of the windows")
	local well = m._wellBorder._textures
	expect(P.area[well[1]] == "windows" and P.area[well[2]] == "windows" and P.area[well[3]] == nil,
		"PWui: the list's frame and its filigree follow, the scroll shade is left alone")
	local rock = find(m, "_tex", ROCK)
	expect(is(rock._rgb, 0.2, 0.2, 0.2) and rock._desat == true and is(m._maskBg._rgb, 0.2, 0.2, 0.2),
		"PWui: the panel's stone takes the theme's colour")
	expect(card ~= nil and is(card._edge, 0.2, 0.2, 0.2) and card._edge[4] == 0.95,
		"PWui: a bronze backdrop border takes the theme's colour and keeps its alpha")
	local row = timers._rows[1]
	expect(timers:IsShown() and P.area[timers._borderFrame._textures[1]] == "bars" and row ~= nil
		and P.area[row._textures[1]] == "bars" and P.area[row._textures[2]] == "bars" and P.area[row._sb._textures[1]] == "bars",
		"PWui: the quest timer window and its bars follow the theme of the bars")
	expect(P.area[find(NavigatorForeverMinimapButton, "_tex", RING)] == "hud"
		and P.area[find(NavigatorForeverMapButton, "_tex", RING)] == nil,
		"PWui: the minimap button's ring follows, the button on the map is left alone")
	local twice = false
	for _, n in pairs(P.calls) do twice = twice or n > 1 end
	expect(not twice, "PWui: each texture is handed over once")
	expect(is(bar._slices[1]._rgb, 0.2, 0.2, 0.2) and bar._slices[1]._desat == true, "PWui: the plaque under the map takes the theme")
	bar._OnEnter(bar)
	expect(is(bar._slices[3]._rgb, 0.2 * 1.16, 0.2 * 1.10, 0.2 * 0.98), "PWui: the plaque still lights up under the mouse")
	bar._OnLeave(bar)
	expect(is(bar._slices[1]._rgb, 0.2, 0.2, 0.2) and is(bar._slices[3]._rgb, 0.2, 0.2, 0.2) and bar._slices[3]._desat == true,
		"PWui: and is back in the theme when the mouse has left")

	P.change(true, 0.4, 0.1, 0.1)
	expect(is(rock._rgb, 0.4, 0.1, 0.1) and is(card._edge, 0.4, 0.1, 0.1) and is(bar._slices[2]._rgb, 0.4, 0.1, 0.1),
		"PWui: a new theme repaints what we colour ourselves")
	P.change(false, 1, 1, 1)
	expect(is(rock._rgb, 0.55, 0.50, 0.45) and rock._desat == false and is(card._edge, 0.62, 0.48, 0.26)
		and is(bar._slices[2]._rgb, 1, 1, 1) and bar._slices[2]._desat == false,
		"PWui: with the theme off our own colours are back")

	PWui = nil
	m, timers, bar, card = open()
	rock = find(m, "_tex", ROCK)
	expect(is(rock._rgb, 0.55, 0.50, 0.45) and rock._desat == nil and is(card._edge, 0.62, 0.48, 0.26)
		and is(bar._slices[1]._rgb, 1, 1, 1) and bar._slices[1]._desat == nil and timers:IsShown(),
		"Without PWui nothing is themed and our colours are as before")

	mockQuestTimers = {}
	m:Hide()
	WorldMapFrame:Hide()
end)();

-- The game's Edit Mode: the arrow and the quest timers are moved and sized there, each on its own, for each layout
(function()
	freshEditMode()
	editLayouts = { active = 1, layouts = {} }
	mockQuestTimers = {}
	WorldMapFrame:Hide()
	local s = newSession({ lang = "en", hudPoint = { "TOP", "TOP", 100, -200 }, questTimerPoint = { "TOPRIGHT", "TOPRIGHT", -300, -400 } })
	s.Core.clearWaypoint()
	runTimers()
	local lem, hud, timers = s.LibEditMode, NavigatorForeverTrackerHUD, NavigatorForeverQuestTimers
	local function at(f, point, x, y)
		return f._at and f._at[1] == point and math.abs(f._at[4] - x) < 0.001 and math.abs(f._at[5] - y) < 0.001
	end
	local function is(t, point, x, y)
		return t ~= nil and t[1] == point and math.abs(t[3] - x) < 0.001 and math.abs(t[4] - y) < 0.001
	end
	local function open(on)
		if on then EditModeManagerFrame:Show() else EditModeManagerFrame:Hide() end
		runTimers()
	end
	local function use(active, names)
		editLayouts = { active = active, layouts = names }
		EventRegistry:TriggerEvent("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts())
		runTimers()
	end

	local boxH, boxT = lem.frameSelections[hud], lem.frameSelections[timers]
	expect(boxH ~= nil and boxT ~= nil and boxH.system.GetSystemName() == "Navigator Forever: Arrow"
		and boxT.system.GetSystemName() == "Navigator Forever: Quest Timers",
		"Edit Mode: the arrow and the quest timers each have a box of their own, with a name")
	expect(ForeverSnapFrames[hud] and ForeverSnapFrames[timers], "Edit Mode: both take part in the magnets")
	expect(at(hud, "TOP", 100, -200) and at(timers, "TOPRIGHT", -300, -400) and hud:GetScale() == 1 and timers:GetScale() == 1,
		"Edit Mode: with the update both stay where they were, in the size they had")

	local arrowSettings, timerSettings = lem.frameSettings[hud], lem.frameSettings[timers]
	arrowSettings[2].set(nil, 120)
	runTimers()
	expect(hud:GetScale() == 1.2 and timers:GetScale() == 1 and at(hud, "TOP", 100 / 1.2, -200 / 1.2),
		"Edit Mode: the arrow grows on its own and keeps its place; the timers do not change")
	timerSettings[3].set(nil, 80)
	runTimers()
	expect(timers:GetScale() == 0.8 and hud:GetScale() == 1.2 and at(timers, "TOPRIGHT", -375, -500),
		"Edit Mode: and the timers have a size of their own")
	timerSettings[3].set(nil, 100)

	expect(not hud:IsShown() and not timers:IsShown(), "Edit Mode: with nowhere to go and no timed quest both are hidden")
	open(true)
	hud._OnUpdate(hud, 0.05)
	expect(hud:IsShown() and hud._title._text == "Sample destination", "Edit Mode: the arrow stands in its box with an example")
	expect(timers:IsShown() and timers._rows[1]:IsShown() and timers._rows[1]._name._text == "Sample quest"
		and s.db.questTimerTotals[0] == nil,
		"Edit Mode: the timers too, with an example that is not saved")
	open(false)
	expect(not hud:IsShown() and not timers:IsShown(), "Edit Mode: the examples go when it closes")

	-- A real target takes the example's place
	s.Core.setWaypoint(1429, 0.30, 0.70, "Real target", nil, true)
	hud._OnUpdate(hud, 0.05)
	expect(hud:IsShown() and hud._title._text == "Real target", "Edit Mode: a real target is shown instead of the example")
	open(true)
	local arrived = s.Core.checkWaypointArrival
	s.Core.checkWaypointArrival = function() s.Core.clearWaypoint(); return true end
	hud._OnUpdate(hud, 0.05)
	s.Core.checkWaypointArrival = arrived
	hud._OnUpdate(hud, 0.05)
	expect(hud:IsShown() and hud._title._text == "Sample destination",
		"Edit Mode: arriving while it is open leaves the box, with the example again")
	open(false)
	s.Core.clearWaypoint()

	-- Dragged by the box: the library reads the place, it is kept for this layout
	open(true)
	for _, f in ipairs({ hud, timers }) do
		f.GetRight = function() return 700 end
		f.GetBottom = function() return 300 end
		f.GetTop = function() return 500 end
		f.GetLeft = function() return 500 end
	end
	boxH._OnDragStart(boxH)
	boxH._OnDragStop(boxH)
	local own = s.db.editPlaces and s.db.editPlaces.Modern
	expect(own ~= nil and own.hudPoint ~= nil and own.questTimerPoint == nil and s.db.hudPoint[3] == 100,
		"Edit Mode: a drag of the arrow's box keeps its place for this layout only, and moves nothing else")
	boxT._OnDragStart(boxT)
	boxT._OnDragStop(boxT)
	expect(is(own.questTimerPoint, "TOPRIGHT", 700, 500), "Edit Mode: the timers are kept hung by their top right corner")
	lem.frameCallbacks[hud](hud, "Modern", "BOTTOMLEFT", 50, 60)
	expect(is(own.hudPoint, "BOTTOMLEFT", 60, 72), "Edit Mode: places are kept in the screen's units, whatever the size")

	-- Alignment: the edge that stays
	timerSettings[2].set(nil, "LEFT")
	expect(is(own.questTimerPoint, "TOPLEFT", 500, 500), "Edit Mode: aligned left, the window hangs by its left side")
	timerSettings[2].set(nil, "CENTER")
	expect(own.questTimerPoint[1] == "TOP", "Edit Mode: aligned in the middle, by its top's middle")
	timerSettings[2].set(nil, "RIGHT")
	open(false)

	-- Another layout has places of its own
	use(2, { "Raid" })
	expect(at(hud, "TOP", 100 / 1.2, -200 / 1.2) and at(timers, "TOPRIGHT", -300, -400),
		"Edit Mode: a layout without places of its own has the plain ones")
	lem.frameCallbacks[hud](hud, "Raid", "TOPLEFT", 10, -20)
	use(1, { "Raid" })
	expect(at(hud, "BOTTOMLEFT", 50, 60), "Edit Mode: back in the first layout the arrow is where it was left there")
	use(2, { "Raid" })
	expect(at(hud, "TOPLEFT", 10, -20) and s.db.editPlaces.Raid.questTimerPoint == nil,
		"Edit Mode: and in the second where it was left there")

	-- A new layout starts with the places of the one it is made from. The game: the window for the copy, the list saved
	-- with the new one in it, the new one in use
	local function create(source, active, names)
		EditModeManagerFrame:ShowNewLayoutDialog(source and { layoutName = source })
		editLayouts = { active = editLayouts.active, layouts = names }
		EventRegistry:TriggerEvent("EditMode.SavedLayouts")
		use(active, names)
	end
	create(nil, 3, { "Raid", "Solo" })
	expect(at(hud, "TOPLEFT", 10, -20) and s.db.editPlaces.Solo.hudPoint ~= s.db.editPlaces.Raid.hudPoint,
		"Edit Mode: a new layout gets a copy of the places of the one in use")
	-- The library calls the game's own layouts by their English names, the game in the client's language
	LAYOUT_STYLE_MODERN = "Moderno"
	create("Moderno", 4, { "Raid", "Solo", "Copia" })
	expect(at(hud, "BOTTOMLEFT", 50, 60), "Edit Mode: a copy of the game's own layout gets its places in any language")
	-- An account's layout goes before the characters' own, and the library takes the last of the list for the new one
	create("Raid", 3, { "Raid", "Arena", "Solo", "Copia" })
	expect(at(hud, "TOPLEFT", 10, -20), "Edit Mode: a new layout in the middle of the list gets its places too")
	expect(s.db.editPlaces.Copia and is(s.db.editPlaces.Copia.hudPoint, "BOTTOMLEFT", 60, 72), "Edit Mode: and the last one keeps its own")
	-- A layout of the player's that has the name of the game's own one
	create("Raid", 6, { "Raid", "Arena", "Solo", "Copia", "Moderno" })
	create("Moderno", 7, { "Raid", "Arena", "Solo", "Copia", "Moderno", "Last" })
	expect(at(hud, "TOPLEFT", 10, -20), "Edit Mode: a copy of the player's own 'Moderno' is not taken for the game's")
	LAYOUT_STYLE_MODERN = nil
	use(2, { "Raid" })

	-- When to show
	expect(arrowSettings[1].get() == "peace", "Edit Mode: the arrow's When to show is the combat setting")
	arrowSettings[1].set(nil, "always")
	expect(s.db.hideHudInCombat == false and arrowSettings[1].get() == "always", "Edit Mode: and writes it")
	mockQuestTimers = { { questID = 1102, questTimer = 600 } }
	s.UI.refreshAll()
	expect(timers:IsShown(), "Edit Mode: a running timer shows")
	timerSettings[1].set(nil, "peace")
	fire("PLAYER_REGEN_DISABLED")
	runTimers()
	expect(not timers:IsShown(), "Edit Mode: 'Out of a fight' hides the timers in a fight")
	fire("PLAYER_REGEN_ENABLED")
	runTimers()
	expect(timers:IsShown(), "Edit Mode: and brings them back after it")
	IsInInstance = function() return true, "party" end
	timerSettings[1].set(nil, "outside")
	expect(not timers:IsShown(), "Edit Mode: 'Outside dungeons and raids' hides them in a dungeon")
	IsInInstance = nil
	s.UI.refreshAll()
	expect(timers:IsShown(), "Edit Mode: and shows them outside")
	timerSettings[1].set(nil, "always")

	-- The arrow's own drag (Alt) goes on as before, and is kept for the layout
	local alt = IsAltKeyDown
	hud.GetPoint = function() return "CENTER", UIParent, "CENTER", 10, 20 end
	hud:SetMovable(false) -- so the library leaves the frame that was picked when Edit Mode closes
	hud._OnDragStart(hud)
	expect(pcall(hud._OnDragStop, hud), "Edit Mode: a drag without Alt after it is no Lua error")
	expect(is(s.db.editPlaces.Raid.hudPoint, "TOPLEFT", 12, -24), "Edit Mode: a drag without Alt moves and saves nothing")
	IsAltKeyDown = function() return true end
	hud._OnDragStart(hud)
	hud._OnDragStop(hud)
	expect(is(s.db.editPlaces.Raid.hudPoint, "CENTER", 12, 24), "Edit Mode: Alt + drag keeps the arrow's place in this layout")
	IsAltKeyDown, hud.GetPoint = alt, nil

	-- The reset, and the box's button to the settings
	SlashCmdList.NAVIGATORFOREVER("reset")
	expect(s.db.editPlaces == nil and s.db.hudScale == 1 and at(hud, "TOP", 0, -90) and at(timers, "TOP", 0, -232)
		and hud:GetScale() == 1, "Edit Mode: /nf reset gives first places and sizes, in every layout")
	-- (WoW Forever's Edit Mode lets no other window open beside it, so not the map with our panel either)
	local menu = NavigatorForeverMenuFrame
	if menu then menu:Hide() end
	WorldMapFrame:Hide()
	local function closed() return not WorldMapFrame:IsShown() and not (NavigatorForeverMenuFrame and NavigatorForeverMenuFrame:IsShown()) end
	local function said(text) return (chatLog[#chatLog] or ""):find(text, 1, true) ~= nil end
	open(true)
	SlashCmdList.NAVIGATORFOREVER("")
	expect(closed() and said("while Edit Mode is open"), "Edit Mode: /nf says that the map cannot open beside it")
	lem.frameButtons[hud][1].click()
	runTimers()
	expect(closed() and said("once you close Edit Mode"), "Edit Mode: the box's button says when the settings open")
	open(false)
	expect(NavigatorForeverMenuFrame:IsShown() and NavigatorForeverMenuFrame._settingsHolder:IsShown(),
		"Edit Mode: and they do, once it is closed")
	NavigatorForeverMenuFrame:Hide()
	WorldMapFrame:Hide()
	open(true)
	open(false)
	expect(closed(), "Edit Mode: only that once")
	s.isForever, s.isClassicEra = false, true
	open(true)
	expect(not s.Core.editModeOpen(), "Edit Mode: Classic Era's keeps no window closed")
	open(false)
	s.isForever, s.isClassicEra = true, false
	lem.frameButtons[hud][1].click()
	runTimers()
	expect(NavigatorForeverMenuFrame:IsShown() and NavigatorForeverMenuFrame._settingsHolder:IsShown(),
		"Edit Mode: with it closed the button opens them at once")

	mockQuestTimers = {}
	NavigatorForeverMenuFrame:Hide()
	WorldMapFrame:Hide()
end)();

-- The map key in a fight, on a zone with many quests. The game stops an addon that works too long in one go ("script ran
-- too long"). The clock here moves with the addon's work: a look into Questie's data and a new frame take their time, and
-- after 200 ms in one go the next new frame or quest row fails like in the game
(function()
	local ZONES = { [1429] = { area = 12, first = 5000, count = 80 }, [1436] = { area = 9040, first = 6000, count = 50 } }
	local quests, taken = {}, {} -- [quest] = true
	local now, from, longest, looks, limit = 0, 0, 0, 0, 200
	local function spend(ms)
		now = now + ms
		longest = math.max(longest, now - from)
	end
	local function check() if now - from > limit then error("script ran too long", 0) end end

	local mods, old = mockQuestieMods, { log = C_QuestLog, map = WorldMapFrame, qmf = QuestMapFrame, combat = InCombatLockdown, create = CreateFrame,
		menu = QL.menu, zone12 = mockQuestieMods.QuestieJourney.zoneMap[12], area = mockQuestieMods.ZoneDB.GetAreaIdByUiMapId,
		clock = debugprofilestop }
	local QDB = mods.QuestieDB
	old.query, old.doable, old.pointers = QDB.QueryQuestSingle, QDB.IsDoableVerbose, QDB.QuestPointers
	QDB.QuestPointers = setmetatable({}, { __index = function(_, id) return quests[id] and 1 or old.pointers[id] end })
	mods.QuestieJourney.zoneMap[9040] = {}
	mods.QuestieJourney.zoneMap[12] = {}
	for _, z in pairs(ZONES) do
		for id = z.first + 1, z.first + z.count do
			quests[id] = true
			mods.QuestieJourney.zoneMap[z.area][id] = true
		end
	end
	mods.ZoneDB.GetAreaIdByUiMapId = function(_, mid) return ZONES[mid] and ZONES[mid].area end
	QDB.QueryQuestSingle = function(id, field)
		looks = looks + 1
		spend(0.5)
		if field == "name" then return "Task " .. id end
		if field == "questLevel" then return 10 end
	end
	QDB.IsDoableVerbose = function(id) spend(0.2); return not taken[id], nil, taken[id] and 2 or 0 end
	C_QuestLog = {
		IsQuestFlaggedCompleted = function() return false end,
		IsOnQuest = function(id) return taken[id] == true end,
		IsComplete = function() return false end,
		GetTitleForQuestID = function(id) return "Task " .. id end,
		GetMaxNumQuestsCanAccept = function() return 40 end,
		GetNumQuestLogEntries = function() return (next(taken) and 1 or 0) end,
		GetInfo = function() local id = next(taken); return id and { questID = id, title = "Task " .. id, level = 10 } end,
	}
	InCombatLockdown = function() return true end
	CreateFrame = function(...) spend(0.1); check(); return old.create(...) end
	debugprofilestop = function() now = now + 0.01; return now end

	-- A map and a Quest Log of its own, which no session before has hooked
	QuestMapFrame = frameStub("QuestMapFrame")
	QuestMapFrame:SetSize(333, 506)
	QuestMapFrame.QuestsFrame, QuestMapFrame.DetailsFrame = frameStub("QuestMapQuestsFrame"), frameStub("QuestMapDetailsFrame")
	local map = frameStub("WorldMapFrame")
	for _, k in ipairs({ "BorderFrame", "ScrollContainer", "GetCanvas", "GetCanvasContainer", "GetCanvasScale", "GetMapID", "AddMaskableTexture",
		"GetPinFrameLevelsManager", "AddCanvasClickHandler", "ProcessCanvasClickHandlers", "IsMaximized" }) do map[k] = old.map[k] end
	map._canvasClickHandlers = {}
	map.QuestLog = QuestMapFrame
	map.OnMapChanged, map.OnCanvasScaleChanged, map.Maximize, map.Minimize = function() end, function() end, function() end, function() end
	map.SetMapID = function(self, id) activeMapID = id; self:OnMapChanged() end
	WorldMapFrame = map
	activeMapID = 1429
	local s = newSession({ lang = "en", questFolds = { available = true } })
	QL.menu = nil

	local function go(fn) from = now; fn() end
	-- One frame of the game: every timer is a go of its own. Returns whether there was one
	local function frame()
		local list = timers
		timers = {}
		for _, fn in ipairs(list) do go(fn) end
		return #list > 0
	end
	local function settle(each)
		local n = 0
		while n < 400 and frame() do
			n = n + 1
			if each then each(n) end
		end
		return n
	end
	local function openMap() go(function() map:Show(); QuestMapFrame:Show() end) end
	local function closeMap() go(function() QuestMapFrame:Hide(); map:Hide() end); settle() end
	-- The numbers of the first and the last quest in the list and how many there are, in order and none twice
	local function shown()
		local ids, seen = {}, {}
		for _, row in ipairs(NavigatorForeverMenuFrame and QL.rows() or {}) do
			local q = row._item and row._item.quest
			if q then
				if seen[q.id] then return "twice " .. q.id end
				seen[q.id], ids[#ids + 1] = true, q.id
			end
		end
		return #ids .. (#ids > 0 and (" from " .. ids[1] .. " to " .. ids[#ids]) or "")
	end
	local function errors()
		for _, line in ipairs(chatLog) do if line:find("ran too long", 1, true) or line:find("Error (UI)", 1, true) then return line end end
	end
	local FULL, OTHER = "80 from 5001 to 5080", "50 from 6001 to 6050"

	-- The first time in the session
	longest, looks = 0, 0
	openMap()
	expect(looks == 0 and longest < 5, "Map in a fight: opening it looks up no quest and builds no window in the key press")
	local waited = false
	local frames = settle(function()
		local m = NavigatorForeverMenuFrame
		if m and m._emptyText:IsShown() and m._emptyText._text == "Loading..." then waited = shown() == "0" end
	end)
	expect(shown() == FULL, "Map in a fight: the zone's list fills by itself to the end (" .. shown() .. ")")
	expect(frames > 5 and longest < 40, "Map in a fight: spread over frames, no go comes near the game's limit ("
		.. frames .. " frames, longest " .. string.format("%.0f", longest) .. " ms)")
	expect(waited and not NavigatorForeverMenuFrame._emptyText:IsShown(), "Map in a fight: a longer wait says so, until the list comes")
	expect(QL.header("Available Quests (80)") ~= nil, "Map in a fight: its bar counts them all")

	-- Again: everything is still known, one drawing is enough
	closeMap()
	looks, longest = 0, 0
	openMap()
	local first, drawn = QL.rows()[2]._name, 0
	first.SetText = function(self, text) drawn = drawn + 1; self._text = text end
	settle()
	expect(looks == 0 and drawn == 1 and shown() == FULL, "Map opened again: nothing is looked up twice and the list is drawn once ("
		.. looks .. " looks, " .. drawn .. " drawings)")
	first.SetText = nil

	-- Another map in the middle of the filling, with the panel open
	s.Core.clearQuestCache()
	go(function() map:SetMapID(1436) end)
	for _ = 1, 3 do frame() end
	go(function() map:SetMapID(1429) end)
	for _ = 1, 3 do frame() end
	longest = 0
	go(function() map:SetMapID(1436) end)
	settle()
	expect(shown() == OTHER and QL.header("Available Quests (50)") ~= nil and longest < 40,
		"Changing the map while the list fills: the last map's list, whole and alone (" .. shown() .. ")")

	-- Another tab in the middle of it, and back
	s.Core.clearQuestCache()
	go(function() map:SetMapID(1429) end)
	for _ = 1, 3 do frame() end
	local tabs = NavigatorForeverMenuFrame._tabs
	go(function() tabs.explore._OnClick(tabs.explore, "LeftButton") end)
	settle()
	local points = 0
	for _, row in ipairs(NavigatorForeverMenuFrame._listHolder._children) do
		if row:IsShown() then points = points + (row._item.kind == "point" and 1 or 1000) end
	end
	expect(points > 0 and points < 1000, "Changing the tab while the list fills: Explore shows its places and no quest")
	go(function() tabs.quests._OnClick(tabs.quests, "LeftButton") end)
	settle()
	expect(shown() == FULL, "Back on Quests the list is whole (" .. shown() .. ")")

	-- A continent: its zones are counted one after another, also with the map changed to it in the middle of a list
	s.Core.clearQuestCache()
	s.db.questFolds.zones = true
	go(s.UI.refreshAll)
	frame()
	longest = 0
	go(function() map:SetMapID(1415) end)
	settle()
	local open = 0
	for _, row in ipairs(QL.rows()) do if row._right and row._right._text == "..." then open = open + 1 end end
	expect(open == 0 and QL.zone(1429)._right._text == "0/80" and QL.zone(1436)._right._text == "0/50" and longest < 40,
		"A continent's zones are all counted in the end, in small steps (longest go " .. string.format("%.0f", longest) .. " ms)")
	go(function() map:SetMapID(1429) end)
	settle()

	-- The fight goes on: a refresh in every frame, then quests that change again before the list can be whole
	s.Core.clearQuestCache()
	go(s.UI.refreshAll)
	local n = settle(function(i) if i < 60 then s.UI.scheduleRefresh() end end)
	expect(shown() == FULL and n < 100, "A refresh in every frame does not keep the list from its end")
	s.Core.clearQuestCache()
	local full
	go(function() map:SetMapID(1436) end)
	longest = 0
	settle(function(i)
		if i < 100 and i % 5 == 0 then s.Core.clearQuestCache(); s.UI.scheduleRefresh() end
		if not full and shown() == OTHER then full = i end
	end)
	expect(full and full < 100 and shown() == OTHER and longest < 100, "Nor do quests that change all the time (whole in frame "
		.. tostring(full) .. ", longest go " .. string.format("%.0f", longest) .. " ms)")

	-- A quest accepted while the list fills: worked out anew, nothing of before is kept
	go(function() map:SetMapID(1429) end)
	for _ = 1, 6 do frame() end
	taken[5040] = true
	go(function() fire("QUEST_ACCEPTED", 5040) end)
	settle()
	closeMap()
	openMap()
	settle()
	expect(QL.header("Available Quests (79)") ~= nil and QL.quest(5040)._item.inLog == true, "A quest accepted while the list fills is in the log's part afterwards")
	taken[5040] = nil
	s.Core.clearQuestCache()

	-- Something else used up the time before our work came: the list comes in the next frame. An error of our own is told
	local headers = s.Core.getQuestLogHeaders
	s.Core.getQuestLogHeaders = function() s.Core.getQuestLogHeaders = headers; error("script ran too long", 0) end
	go(s.UI.refreshAll)
	settle()
	expect(shown() == FULL and not errors(), "Stopped by the game in the middle, the list completes itself (" .. shown() .. ")")
	s.Core.getQuestLogHeaders = function() error("broken", 0) end
	s.UI.scheduleRefresh()
	settle()
	expect((errors() or ""):find("broken", 1, true) ~= nil, "A real error is still told in chat")
	s.Core.getQuestLogHeaders = headers
	chatLog[#chatLog] = "" -- the one asked for

	-- Closing the map ends the work
	s.Core.clearQuestCache()
	go(s.UI.refreshAll)
	frame()
	closeMap()
	looks = 0
	for _ = 1, 5 do frame() end
	expect(looks == 0, "With the map closed nothing goes on working")

	C_QuestLog, WorldMapFrame, QuestMapFrame, InCombatLockdown, CreateFrame, debugprofilestop = old.log, old.map, old.qmf, old.combat, old.create, old.clock
	QDB.QueryQuestSingle, QDB.IsDoableVerbose, QDB.QuestPointers = old.query, old.doable, old.pointers
	mods.QuestieJourney.zoneMap[12], mods.QuestieJourney.zoneMap[9040], mods.ZoneDB.GetAreaIdByUiMapId = old.zone12, nil, old.area
	QL.menu = old.menu
end)();

print("SIM DONE")
