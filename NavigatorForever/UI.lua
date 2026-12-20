local ADDON, ns = ...

local UI = {}
ns.UI = UI

local Core = ns.Core
local Explore = ns.Explore
local L, T = ns.L, ns.T

local FONT = "Fonts\\FRIZQT__.TTF"
local NUM_FONT = "Fonts\\ARIALN.TTF"
local atan2 = math.atan2 or math.atan
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROCK_BG = "Interface\\FrameGeneral\\UI-Background-Rock"
local LEVEL_ICON_TAG = "|TInterface\\Icons\\INV_Sword_04:13:13:0:0:64:64:6:58:6:58|t"
local FISH_ICON_TAG = "|TInterface\\Icons\\Trade_Fishing:13:13:0:0:64:64:5:59:5:59|t"
local QUEST_ICON_TAG = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:0|t"
local BD = BackdropTemplateMixin and "BackdropTemplate" or nil

-- Unified WoW Forever Camelot + FlareUI bronze palette
local C_GROUND   = { 0.05, 0.04, 0.03 }
local C_BRONZE2  = { 0.50, 0.38, 0.21 }
local C_BRONZE3  = { 0.65, 0.49, 0.27 }
local C_TITLE    = { 1.00, 0.82, 0.00 }
local C_PARCH    = { 0.93, 0.85, 0.68 }
local C_MUTED    = { 0.56, 0.51, 0.46 }
local CYAN_RGB   = { 0.22, 0.91, 1.00 }
local ACTIVE_RGB = { 1.00, 0.89, 0.42 }
local GREEN_RGB  = { 0.28, 0.90, 0.42 }

local PANEL_BACKDROP = {
	bgFile = WHITE,
	edgeFile = WHITE,
	edgeSize = 1,
	insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local HEAVY = {
	border = "heavybronze-frame-basic",
	tl = "heavybronze-horz-cornerbracket-TL",
	br = "heavybronze-horz-cornerbracket-BR",
}

-- Grouped UI state & widget tables (keeps chunk active locals well below Lua 5.1's 200 limit)
local W = {}
local S = {
	refreshPending = false,
	pinsRefreshPending = false,
	worldMapHooked = false,
	lastMapID = nil,
	fadeApplied = false,
	activeTab = nil,         -- "quests" | "explore" | "professions" | "settings"
	questFilter = nil,       -- nil = automatic (active, else available) | "all" | "available" | "active" | "locked" | "dungeons"
	dungeonPick = nil,       -- the dungeon opened in the Dungeons list (its key); false = closed by the player
	dungeonSteps = {},       -- [quest id] = true: its long row of pre-quests is shown whole
	dungeonScroll = false,   -- one-shot: bring the opened dungeon (or the first of the player's level) into view
	profFilter = "mine",     -- "mine" | "tier150" | "tier225" | "all"
	searchQuery = "",
	hoverZoneID = nil,
	catExpanded = {},        -- [catKey] = true/false explicit user toggle for collapsible quest categories
	pendingScrollQuestId = nil,   -- one-shot scroll target when focused/selected externally
	trackerSelectedQuestId = nil, -- transient quest selected from Questie Tracker (cleared on map hide)
	forceQuestsTabOnce = false,   -- ensure Quests tab opens when jumping from Questie Tracker
	suppressSearchUpdate = false,
	contBatchGen = 0,             -- cancels in-flight progressive continent quest-count batches
}
local Pools = {
	discovery = {},
	flights = {},
	dungeons = {},
	professions = {},
	hiddenPasses = {},
	zoneEntrances = {},
	questGivers = {},
	miniPins = {},
	miniDots = {},
	listRows = {},
	texts = {},
}
local H = {}

-- Splits a "a / b / c" (or "a, b, c") list into lines of at most maxLen characters, breaking only between items,
-- so a long reward list wraps cleanly in a tooltip: { "+37.5 Horde / +37.5 Undercity", "+37.5 Orgrimmar / ..." }
function H.packList(text, maxLen)
	local items = {}
	local sep = text:find(" / ", 1, true) and " / " or ", "
	local pos = 1
	while true do
		local a, b = text:find(sep, pos, true)
		if not a then
			items[#items + 1] = text:sub(pos)
			break
		end
		items[#items + 1] = text:sub(pos, a - 1)
		pos = b + 1
	end
	local lines, cur = {}, nil
	for _, item in ipairs(items) do
		if cur and #cur + #sep + #item > maxLen then
			lines[#lines + 1] = cur
			cur = item
		else
			cur = cur and (cur .. sep .. item) or item
		end
	end
	if cur then lines[#lines + 1] = cur end
	return lines
end

function H.getDiscoveryIcon()
	local key = ns.db and ns.db.discoveryIcon or "logo"
	return (ns.DISCOVERY_ICONS and ns.DISCOVERY_ICONS[key]) or (ns.DISCOVERY_ICONS and ns.DISCOVERY_ICONS.logo) or {
		tex = ns.DISCOVERY_PIN_TEX, r = 1, g = 1, b = 1, ar = 1, ag = 0.96, ab = 0.84,
	}
end

function H.getDiscoveryIconTag(size, dimmed)
	local ic = H.getDiscoveryIcon()
	local sz = size or 15
	if dimmed then
		return string.format("|T%s:%d:%d:0:0:64:64:0:64:0:64:118:112:106|t", ic.tex, sz, sz)
	end
	if ic.r < 0.99 or ic.g < 0.99 or ic.b < 0.99 then
		return string.format(
			"|T%s:%d:%d:0:0:64:64:0:64:0:64:%d:%d:%d|t",
			ic.tex, sz, sz,
			math.floor(ic.r * 255 + 0.5),
			math.floor(ic.g * 255 + 0.5),
			math.floor(ic.b * 255 + 0.5)
		)
	end
	return string.format("|T%s:%d:%d:0:0|t", ic.tex, sz, sz)
end

function H.getArrowStyle()
	local key = (ns.db and ns.db.arrowStyle) or "crest3d"
	return (ns.ARROW_STYLES and ns.ARROW_STYLES[key]) or (ns.ARROW_STYLES and ns.ARROW_STYLES.crest3d) or {
		is3d = false, body = ns.ARROW_TEX, core = ns.ARROW_GEM_TEX,
	}
end

function H.applyHudArrowStyle(hud, st)
	if not hud then return end
	st = st or H.getArrowStyle()
	hud._appliedStyle = st
	if st.is3d then
		if hud._ring then hud._ring:Hide() end
		hud._arrow:ClearAllPoints()
		hud._arrow:SetSize(78, 56)
		hud._arrow:SetPoint("TOP", hud, "TOP", 0, -4)
		hud._arrow:SetTexture(st.body)
		if hud._arrow.SetRotation then hud._arrow:SetRotation(0) end
		if hud._gem then
			hud._gem:ClearAllPoints()
			hud._gem:SetSize(78, 56)
			hud._gem:SetPoint("CENTER", hud._arrow, "CENTER", 0, 0)
			hud._gem:SetTexture(st.core)
			if hud._gem.SetRotation then hud._gem:SetRotation(0) end
			hud._gem:Show()
		end
		if hud._title then
			hud._title:ClearAllPoints()
			hud._title:SetPoint("TOP", hud._arrow, "BOTTOM", 0, -2)
		end
	else
		if hud._ring then hud._ring:Show() end
		hud._arrow:ClearAllPoints()
		hud._arrow:SetSize(64, 64)
		hud._arrow:SetPoint("CENTER", hud._ring, "CENTER", 0, 0)
		hud._arrow:SetTexture(st.body or ns.ARROW_TEX)
		if hud._arrow.SetTexCoord then hud._arrow:SetTexCoord(0, 1, 0, 1) end
		if hud._gem then
			hud._gem:ClearAllPoints()
			hud._gem:SetSize(64, 64)
			hud._gem:SetPoint("CENTER", hud._ring, "CENTER", 0, 0)
			hud._gem:SetTexture(st.core or ns.ARROW_GEM_TEX)
			if hud._gem.SetTexCoord then hud._gem:SetTexCoord(0, 1, 0, 1) end
			hud._gem:Show()
		end
		if hud._title then
			hud._title:ClearAllPoints()
			hud._title:SetPoint("TOP", hud._ring, "BOTTOM", 0, -3)
		end
	end
end

local function atlasExists(name)
	if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
	local ok, info = pcall(C_Texture.GetAtlasInfo, name)
	return ok and info ~= nil
end

local function setAtlas(tex, atlas, useAtlasSize)
	return atlas ~= nil and tex.SetAtlas ~= nil and pcall(tex.SetAtlas, tex, atlas, useAtlasSize) == true
end

local function hasHeavyBronze()
	return atlasExists(HEAVY.border)
end

local function setTextureOrAtlas(tex, atlasName, fallbackPath, fallbackCoords)
	if atlasName and atlasExists(atlasName) and setAtlas(tex, atlasName, false) then
		return true
	end
	tex:SetTexture(fallbackPath)
	if fallbackCoords and tex.SetTexCoord then
		tex:SetTexCoord(fallbackCoords[1], fallbackCoords[2], fallbackCoords[3], fallbackCoords[4])
	elseif tex.SetTexCoord then
		tex:SetTexCoord(0, 1, 0, 1)
	end
	return false
end

local function num(v)
	if v == nil or ns.isSecret(v) then return nil end
	return tonumber(v)
end

-- Puts a panel row's tooltip beside the row with their tops level, a small gap away from the panel's left edge, so it
-- opens downwards inside the map window; lifts it when it would run past the window's bottom (never above its top).
-- Another frame can take the tooltip's place: edgeX and edgeY are how far its border reaches past it
local ROW_TIP_GAP = 10
function H.placeRowTip(owner, frame, edgeX, edgeY)
	local tip = frame or GameTooltip
	edgeX, edgeY = edgeX or 0, edgeY or 0
	if not tip or not owner or not tip.ClearAllPoints then return end
	local tScale = num(tip.GetEffectiveScale and tip:GetEffectiveScale())
	local oScale = num(owner.GetEffectiveScale and owner:GetEffectiveScale())
	-- How far the row's left edge sits inside the panel, so the gap is measured from the panel's border
	local x = -ROW_TIP_GAP - edgeX
	local menu = W.menu
	if tScale and tScale > 0 and oScale and menu and menu.IsShown and menu:IsShown() then
		local mLeft, mScale = num(menu:GetLeft()), num(menu:GetEffectiveScale())
		local oLeft = num(owner.GetLeft and owner:GetLeft())
		if mLeft and mScale and oLeft then
			local inset = oLeft * oScale - mLeft * mScale
			if inset > 0 then x = x - inset / tScale end
		end
	end
	tip:ClearAllPoints()
	tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", x, -edgeY)
	local oTop = num(owner.GetTop and owner:GetTop())
	local h = num(tip.GetHeight and tip:GetHeight())
	if not tScale or not oScale or not oTop or not h or tScale <= 0 then return end
	local winBottom, winTop
	for _, f in ipairs({ WorldMapFrame, W.menu }) do
		if f and f.IsShown and f:IsShown() then
			local fScale = num(f:GetEffectiveScale())
			local b, t = num(f:GetBottom()), num(f:GetTop())
			if fScale and b and t then
				b, t = b * fScale, t * fScale
				winBottom = winBottom and math.min(winBottom, b) or b
				winTop = winTop and math.max(winTop, t) or t
			end
		end
	end
	if not winBottom then return end
	local margin = 6 * tScale
	local top = oTop * oScale
	local bottom = top - (h + 2 * edgeY) * tScale
	if bottom < winBottom + margin then
		local lift = (winBottom + margin) - bottom
		lift = math.min(lift, math.max(0, winTop - margin - top))
		if lift > 0 then
			tip:ClearAllPoints()
			tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", x, lift / tScale - edgeY)
		end
	end
end

local function rgbHex(r, g, b)
	return string.format("|cff%02x%02x%02x",
		math.floor((r or 1) * 255 + 0.5),
		math.floor((g or 1) * 255 + 0.5),
		math.floor((b or 1) * 255 + 0.5))
end

local function edgeLines(f, inset, sub)
	local t = {}
	for i = 1, 4 do
		t[i] = f:CreateTexture(nil, "BORDER", nil, sub)
		t[i]:SetTexture(WHITE)
	end
	t[1]:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
	t[1]:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, -inset)
	t[1]:SetHeight(1)
	t[2]:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
	t[2]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", inset, inset)
	t[2]:SetWidth(1)
	t[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", inset, inset)
	t[3]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
	t[3]:SetHeight(1)
	t[4]:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, -inset)
	t[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
	t[4]:SetWidth(1)
	return t
end

-- Authentic WoW Forever + FlareUI unified Camelot panel chrome (rock + dark wash + heavybronze border overlay)
local function styleCamelotWindow(frame)
	if hasHeavyBronze() and frame.CreateTexture then
		if frame.SetBackdrop then
			frame:SetBackdrop(PANEL_BACKDROP)
			frame:SetBackdropColor(0, 0, 0, 0)
			frame:SetBackdropBorderColor(0, 0, 0, 0)
		end
		local rock = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		rock:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
		rock:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
		rock:SetTexture(ROCK_BG, "REPEAT", "REPEAT")
		if rock.SetHorizTile then rock:SetHorizTile(true) end
		if rock.SetVertTile then rock:SetVertTile(true) end
		rock:SetVertexColor(0.55, 0.50, 0.45, 0.96)

		local wash = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
		wash:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
		wash:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
		wash:SetTexture(WHITE)
		wash:SetVertexColor(0.05, 0.038, 0.026, 0.68)

		-- Dedicated border overlay frame so heavybronze-frame-basic frames everything crisply
		local bFrame = CreateFrame("Frame", nil, frame)
		bFrame:SetAllPoints(frame)
		bFrame:SetFrameLevel((frame:GetFrameLevel() or 10) + 18)

		local border = bFrame:CreateTexture(nil, "BORDER", nil, 1)
		border:SetPoint("TOPLEFT", frame, "TOPLEFT", -7, 10)
		border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 7, -10)
		setAtlas(border, HEAVY.border, false)

		-- TL & BR rivets only (leave TR open for UIPanelCloseButton!)
		frame._rivets = {}
		for _, pair in ipairs({ { HEAVY.tl, "TOPLEFT" }, { HEAVY.br, "BOTTOMRIGHT" } }) do
			local rv = bFrame:CreateTexture(nil, "ARTWORK", nil, 2)
			frame._rivets[#frame._rivets + 1] = rv
			if setAtlas(rv, pair[1], true) then
				local rw, rh = rv:GetSize()
				if type(rw) == "number" and rw > 24 and type(rh) == "number" then
					rv:SetSize(24, 24 * rh / rw)
				end
				rv:SetPoint(pair[2], border, pair[2], 0, 0)
			end
		end

		if frame.SetClampRectInsets then frame:SetClampRectInsets(-8, 8, 10, -10) end
		frame._borderFrame = bFrame
		return
	end

	-- Classic Era fallback: crisp 3-layer dark bronze bevel
	if frame.SetBackdrop then
		frame:SetBackdrop(PANEL_BACKDROP)
		frame:SetBackdropColor(0.08, 0.058, 0.036, 0.96)
		frame:SetBackdropBorderColor(0, 0, 0, 0)
	end
	if frame.CreateTexture then
		local outer = edgeLines(frame, 0, 5)
		local mid = edgeLines(frame, 1, 6)
		local inner = edgeLines(frame, 2, 7)
		for i = 1, 4 do
			outer[i]:SetVertexColor(0, 0, 0, 0.92)
			inner[i]:SetVertexColor(0.20, 0.13, 0.07, 1)
			if i <= 2 then
				mid[i]:SetVertexColor(0.82, 0.64, 0.38, 1)
			else
				mid[i]:SetVertexColor(0.46, 0.33, 0.18, 1)
			end
		end
	end
end

local function styleTranslucentPill(frame)
	if frame.SetBackdrop then
		frame:SetBackdrop(PANEL_BACKDROP)
		frame:SetBackdropColor(C_GROUND[1], C_GROUND[2], C_GROUND[3], 0.84)
		frame:SetBackdropBorderColor(C_BRONZE3[1], C_BRONZE3[2], C_BRONZE3[3], 0.78)
	end
end

-- Resolve the game's live UI font (matches Blizzard Quest Log & FlareUI custom font dynamically!)
function H.getUiFont()
	local qmf = QuestMapFrame or (WorldMapFrame and WorldMapFrame.QuestLog)
	local qf = qmf and (type(qmf.QuestsFrame) == "table" or type(qmf.QuestsFrame) == "userdata") and qmf.QuestsFrame or nil
	local sb = (qf and (type(qf.SearchBox) == "table" or type(qf.SearchBox) == "userdata") and qf.SearchBox)
		or (qmf and (type(qmf.SearchBox) == "table" or type(qmf.SearchBox) == "userdata") and qmf.SearchBox)
		or nil
	if sb and sb.GetFont then
		local ok, f = pcall(sb.GetFont, sb)
		if ok and type(f) == "string" and f ~= "" then return f end
	end
	if _G and _G.GameFontNormal and _G.GameFontNormal.GetFont then
		local ok, f = pcall(_G.GameFontNormal.GetFont, _G.GameFontNormal)
		if ok and type(f) == "string" and f ~= "" then return f end
	end
	if _G and _G.GameFontHighlightSmall and _G.GameFontHighlightSmall.GetFont then
		local ok, f = pcall(_G.GameFontHighlightSmall.GetFont, _G.GameFontHighlightSmall)
		if ok and type(f) == "string" and f ~= "" then return f end
	end
	if _G and type(_G.STANDARD_TEXT_FONT) == "string" and _G.STANDARD_TEXT_FONT ~= "" then
		return _G.STANDARD_TEXT_FONT
	end
	return FONT
end

function H.refreshFonts()
	local liveFont = H.getUiFont()
	if not liveFont or liveFont == S.lastUiFont then return end
	S.lastUiFont = liveFont
	for i = 1, #Pools.texts do
		local rec = Pools.texts[i]
		if rec and rec.fs and rec.fs.SetFont then
			pcall(rec.fs.SetFont, rec.fs, liveFont, rec.size, rec.flags)
		end
	end
end

local function makeText(parent, size, fontPath, r, g, b, flags)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	local useLive = (fontPath == nil or fontPath == FONT or fontPath == NUM_FONT)
	local path = useLive and H.getUiFont() or fontPath
	local sz = size or 12
	local fl = flags or ""
	fs:SetFont(path, sz, fl)
	if useLive then
		Pools.texts[#Pools.texts + 1] = { fs = fs, size = sz, flags = fl }
	end
	fs:SetTextColor(r or C_PARCH[1], g or C_PARCH[2], b or C_PARCH[3])
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.95)
	return fs
end

-- Native Camelot button (common-dropdown-c-button on Forever, UIPanelButtonTemplate on Classic Era)
local function makeCamelotButton(parent, width, height, text, onClick)
	if atlasExists("common-dropdown-c-button") then
		local b = CreateFrame("Button", nil, parent)
		b:SetSize(width, height)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetPoint("TOPLEFT", -6, 6)
		bg:SetPoint("BOTTOMRIGHT", 6, -6)
		setAtlas(bg, "common-dropdown-c-button", false)
		b._bg = bg

		local fs = makeText(b, 11, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
		fs:SetPoint("CENTER", 0, 0)
		fs:SetText(T(text))
		b._label = fs

		b:SetScript("OnEnter", function(self)
			if self.IsEnabled and not self:IsEnabled() then return end
			setAtlas(self._bg, "common-dropdown-c-button-hover-1", false)
			self._label:SetTextColor(1, 1, 1)
		end)
		b:SetScript("OnLeave", function(self)
			if self.IsEnabled and not self:IsEnabled() then return end
			setAtlas(self._bg, "common-dropdown-c-button", false)
			self._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		end)
		b:SetScript("OnMouseDown", function(self)
			if self.IsEnabled and not self:IsEnabled() then return end
			setAtlas(self._bg, "common-dropdown-c-button-pressed-1", false)
			self._label:SetPoint("CENTER", (self._labelOffX or 0) + 1, -1)
		end)
		b:SetScript("OnMouseUp", function(self)
			self._label:SetPoint("CENTER", self._labelOffX or 0, 0)
			if self.IsEnabled and not self:IsEnabled() then return end
			setAtlas(self._bg, "common-dropdown-c-button", false)
		end)
		b:SetScript("OnClick", onClick)
		return b
	end

	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, height)
	b:SetText(T(text))
	b:SetScript("OnClick", onClick)
	return b
end

-- Native WoW Forever QuestLog checkbox (exact questlog-icon-ticksquare + checkmark-yellow from QuestMapFrame!)
local function makeCamelotCheck(parent, labelText, onClick)
	local hasQLCheck = atlasExists("questlog-icon-ticksquare") and atlasExists("questlog-icon-checkmark-yellow")
	local hasMin = (not hasQLCheck) and atlasExists("checkbox-minimal") and atlasExists("checkmark-minimal")
	local cb
	if hasQLCheck then
		cb = CreateFrame("CheckButton", nil, parent)
		cb:SetSize(18, 18)
		local box = cb:CreateTexture(nil, "BACKGROUND")
		box:SetAllPoints(cb)
		setAtlas(box, "questlog-icon-ticksquare", false)
		local chk = cb:CreateTexture(nil, "OVERLAY")
		chk:SetPoint("CENTER", 1, 1)
		chk:SetSize(16, 16)
		setAtlas(chk, "questlog-icon-checkmark-yellow", false)
		cb:SetCheckedTexture(chk)
		local hl = cb:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints(cb)
		setAtlas(hl, "questlog-icon-ticksquare", false)
		hl:SetBlendMode("ADD")
		hl:SetAlpha(0.38)
	elseif hasMin then
		cb = CreateFrame("CheckButton", nil, parent)
		cb:SetSize(18, 18)
		local box = cb:CreateTexture(nil, "BACKGROUND")
		box:SetAllPoints(cb)
		setAtlas(box, "checkbox-minimal", false)
		local chk = cb:CreateTexture(nil, "OVERLAY")
		chk:SetPoint("CENTER", 0, 0)
		chk:SetSize(15, 15)
		setAtlas(chk, "checkmark-minimal", false)
		cb:SetCheckedTexture(chk)
		local hl = cb:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints(cb)
		hl:SetTexture(WHITE)
		hl:SetVertexColor(1, 0.85, 0.45, 0.16)
	else
		cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
		cb:SetSize(20, 20)
	end
	local lbl = makeText(parent, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	lbl:SetPoint("LEFT", cb, "RIGHT", 6, 0)
	lbl:SetText(T(labelText))
	cb._label = lbl
	cb:SetScript("OnClick", onClick)
	return cb
end

local function getCanvas()
	if not WorldMapFrame then return nil end
	if WorldMapFrame.GetCanvas then
		local ok, c = pcall(WorldMapFrame.GetCanvas, WorldMapFrame)
		if ok and c then return c end
	end
	if WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child then
		return WorldMapFrame.ScrollContainer.Child
	end
	return WorldMapFrame
end

local function getCanvasContainer()
	if not WorldMapFrame then return nil end
	if WorldMapFrame.GetCanvasContainer then
		local ok, cc = pcall(WorldMapFrame.GetCanvasContainer, WorldMapFrame)
		if ok and cc then return cc end
	end
	return WorldMapFrame.ScrollContainer or WorldMapFrame
end

local function getCanvasScale()
	if WorldMapFrame and WorldMapFrame.GetCanvasScale then
		local ok, sc = pcall(WorldMapFrame.GetCanvasScale, WorldMapFrame)
		if ok and type(sc) == "number" and sc > 0 then return sc end
	end
	return 1
end

local function getPinScale()
	local sc = getCanvasScale()
	local inv = 1 / sc
	if inv < 0.45 then inv = 0.45 elseif inv > 1.35 then inv = 1.35 end
	return inv
end

-- Exact FrameLevel sweet spot:
-- ABOVE MapExploration (2002) and Questie (2016..2024), BELOW Player Arrow & Party Dots (PIN_FRAME_LEVEL_GROUP_MEMBER)!
local function getOverlayFrameLevel()
	if WorldMapFrame and WorldMapFrame.GetPinFrameLevelsManager then
		local ok, mgr = pcall(WorldMapFrame.GetPinFrameLevelsManager, WorldMapFrame)
		if ok and mgr and mgr.GetValidFrameLevel then
			local ok2, grp = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_GROUP_MEMBER")
			if ok2 and type(grp) == "number" and grp > 2060 then
				return math.max(2035, grp - 40)
			end
			local ok3, top = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_TOPMOST")
			if ok3 and type(top) == "number" and top >= 2000 then
				return math.max(2035, top - 10)
			end
		end
	end
	return 2045
end

local function getHoverFrameLevel()
	if WorldMapFrame and WorldMapFrame.GetPinFrameLevelsManager then
		local ok, mgr = pcall(WorldMapFrame.GetPinFrameLevelsManager, WorldMapFrame)
		if ok and mgr and mgr.GetValidFrameLevel then
			local ok2, lvl = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_MAP_EXPLORATION")
			if ok2 and type(lvl) == "number" and lvl >= 2000 then
				return lvl + 4
			end
		end
	end
	return 2006
end

local function hidePool(list)
	for i = 1, #list do
		if list[i] then list[i]:Hide() end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Organic Region Hover Highlight (renders the EXACT Blizzard WorldMapOverlayTile shape the pin unlocks!)

local function hideRegionPool(prefix)
	if W[prefix .. "Base"] then hidePool(W[prefix .. "Base"]) end
	if W[prefix .. "Glow"] then hidePool(W[prefix .. "Glow"]) end
	if W[prefix .. "Mask"] then hidePool(W[prefix .. "Mask"]) end
end

local function hideHoverRegion()
	hideRegionPool("hoverTiles")
end

local function hideActiveRegion()
	hideRegionPool("activeTiles")
end

local function renderRegionSilhouette(point, prefix, alphaScale)
	hideRegionPool(prefix)
	if not ns.db or not ns.db.showRegionHover or not point or not point.fileDataIDs or not W.hoverOverlay then
		return
	end
	local canvas = getCanvas()
	if not canvas then return end
	local cw = num(canvas:GetWidth()) or 1002
	local ch = num(canvas:GetHeight()) or 668
	if cw <= 0 or ch <= 0 then return end

	local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	local tileW, tileH = 256, 256
	local lw, lh = point.lw or 1002, point.lh or 668
	if mapID and C_Map and C_Map.GetMapArtLayers then
		local layerIndex = 1
		local cc = getCanvasContainer()
		if cc and cc.GetCurrentLayerIndex then
			local okL, idx = pcall(cc.GetCurrentLayerIndex, cc)
			if okL and idx then layerIndex = idx end
		end
		local okA, layers = pcall(C_Map.GetMapArtLayers, mapID)
		local layerInfo = okA and layers and layers[layerIndex]
		if layerInfo then
			tileW = layerInfo.tileWidth or tileW
			tileH = layerInfo.tileHeight or tileH
			lw = layerInfo.layerWidth or lw
			lh = layerInfo.layerHeight or lh
		end
	end

	local slices = Explore.computeTileSlices(point.w, point.h, point.x, point.y, tileW, tileH, point.fileDataIDs)
	if not slices or #slices == 0 then return end

	W.hoverOverlay:SetAllPoints(canvas)
	W.hoverOverlay:SetFrameLevel(getHoverFrameLevel())
	W.hoverOverlay:Show()

	local basePool = W[prefix .. "Base"] or {}; W[prefix .. "Base"] = basePool
	local glowPool = W[prefix .. "Glow"] or {}; W[prefix .. "Glow"] = glowPool
	local maskPool = W[prefix .. "Mask"] or {}; W[prefix .. "Mask"] = maskPool

	local sx = cw / lw
	local sy = ch / lh
	local canMask = W.hoverOverlay.CreateMaskTexture ~= nil
	local aMul = alphaScale or 1.0

	for i = 1, #slices do
		local s = slices[i]
		local fileW = s.fileW or (s.uRight and s.uRight > 0 and (s.pxW / s.uRight)) or tileW
		local fileH = s.fileH or (s.vBottom and s.vBottom > 0 and (s.pxH / s.vBottom)) or tileH

		local mask = nil
		if canMask then
			mask = maskPool[i]
			if not mask then
				mask = W.hoverOverlay:CreateMaskTexture()
				maskPool[i] = mask
			end
			if mask and mask.SetTexture then
				mask:ClearAllPoints()
				mask:SetPoint("TOPLEFT", W.hoverOverlay, "TOPLEFT", s.offX * sx, s.offY * sy)
				mask:SetSize(fileW * sx, fileH * sy)
				mask:SetTexture(s.fid, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				if mask.Show then mask:Show() end
			else
				mask = nil
			end
		end

		-- Pure flat translucent color masked ONLY by the region's alpha silhouette (zero terrain art revealed!)
		local base = basePool[i]
		if not base then
			base = W.hoverOverlay:CreateTexture(nil, "ARTWORK", nil, 0)
			basePool[i] = base
			if WorldMapFrame and WorldMapFrame.AddMaskableTexture then
				pcall(WorldMapFrame.AddMaskableTexture, WorldMapFrame, base)
			end
		end
		if mask and not base._regionMasked and base.AddMaskTexture then
			base:AddMaskTexture(mask)
			base._regionMasked = true
		end
		base:ClearAllPoints()
		base:SetPoint("TOPLEFT", W.hoverOverlay, "TOPLEFT", s.offX * sx, s.offY * sy)
		base:SetSize(s.pxW * sx, s.pxH * sy)
		if mask then
			base:SetTexCoord(0, 1, 0, 1)
			base:SetTexture(WHITE)
		else
			base:SetTexCoord(0, s.uRight, 0, s.vBottom)
			base:SetTexture(s.fid, nil, nil, "TRILINEAR")
			if base.SetDesaturated then base:SetDesaturated(true) end
		end
		base:SetBlendMode("BLEND")
		if point.explored then
			base:SetVertexColor(0.20, 0.80, 0.44, 0.30 * aMul)
		else
			base:SetVertexColor(0.24, 0.50, 1.00, 0.38 * aMul)
		end
		base:Show()

		-- Soft additive sky-blue / emerald aura (also pure flat WHITE8X8 masked by alpha — matches Blizzard quest blob!)
		local glow = glowPool[i]
		if not glow then
			glow = W.hoverOverlay:CreateTexture(nil, "OVERLAY", nil, 1)
			glowPool[i] = glow
			if WorldMapFrame and WorldMapFrame.AddMaskableTexture then
				pcall(WorldMapFrame.AddMaskableTexture, WorldMapFrame, glow)
			end
		end
		if mask and not glow._regionMasked and glow.AddMaskTexture then
			glow:AddMaskTexture(mask)
			glow._regionMasked = true
		end
		glow:ClearAllPoints()
		glow:SetPoint("TOPLEFT", W.hoverOverlay, "TOPLEFT", s.offX * sx, s.offY * sy)
		glow:SetSize(s.pxW * sx, s.pxH * sy)
		if mask then
			glow:SetTexCoord(0, 1, 0, 1)
			glow:SetTexture(WHITE)
		else
			glow:SetTexCoord(0, s.uRight, 0, s.vBottom)
			glow:SetTexture(s.fid, nil, nil, "TRILINEAR")
			if glow.SetDesaturated then glow:SetDesaturated(true) end
		end
		glow:SetBlendMode("ADD")
		if point.explored then
			glow:SetVertexColor(0.18, 0.85, 0.48, 0.14 * aMul)
		else
			glow:SetVertexColor(0.22, 0.54, 1.00, 0.18 * aMul)
		end
		glow:Show()
	end
end

local function showHoverRegion(point)
	renderRegionSilhouette(point, "hoverTiles", 1.0)
end

local function showActiveRegion(point)
	renderRegionSilhouette(point, "activeTiles", 0.72)
end

function H.isProfessionNpcVisible(pr, myFac, myProfs, ignoreMyFilter)
	if not pr then return false end
	local fac = pr[6]
	if not (ns.db and ns.db.showOtherFactionProfessions) and (fac ~= 3) and (fac ~= myFac) then
		return false
	end
	if not ignoreMyFilter and ns.db and ns.db.onlyMyProfessions then
		if not myProfs or not myProfs[pr[4]] then
			return false
		end
	end
	return true
end

function H.professionKindLabel(kind)
	if kind == "book" then
		return L("Uzman Kitap Satıcısı (125-225)", "Expert Book Vendor (125-225)")
	elseif kind == "expert" then
		return L("Uzman Meslek Eğitmeni (125-225)", "Expert Profession Trainer (125-225)")
	elseif kind == "quest" then
		return L("Artisan Meslek Görevi (225-300)", "Artisan Profession Quest (225-300)")
	elseif kind == "spec" then
		return L("Meslek Uzmanlığı (225+)", "Profession Specialization (225+)")
	end
	return L("Artisan Meslek Eğitmeni (225-300)", "Artisan Profession Trainer (225-300)")
end

function H.populateDiscoveryTooltip(owner, anchor, pt, mapID, includeHoverHint)
	if not pt or not GameTooltip then return end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(pt.areaName), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	if pt.extraNames then
		GameTooltip:AddLine(T(table.concat(pt.extraNames, ", ")), C_PARCH[1], C_PARCH[2], C_PARCH[3])
	end
	if pt.explored then
		GameTooltip:AddLine(T(L("Durum: Keşfedildi", "Status: Explored")), GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
	else
		GameTooltip:AddLine(T(L("Keşfedilmedi (Bölge Merkezi)", "Unexplored (Area Center)")), 0.96, 0.84, 0.48)
		if includeHoverHint then
			GameTooltip:AddLine(T(L("Mavi alanın içine girince tüm bölge açılır.", "Step inside the highlighted area to discover it.")), C_MUTED[1], C_MUTED[2], C_MUTED[3])
		end
	end
	GameTooltip:AddLine(T(L("Koordinat: ", "Coordinates: ")) .. Explore.formatCoords(pt.nx, pt.ny), 0.78, 0.88, 0.98)

	local px, py = Core.getPlayerPosOnMap(mapID)
	if px and py then
		local ww, wh = Core.getMapWorldSize(mapID)
		local yd = Explore.estimateYards(px, py, pt.nx, pt.ny, ww, wh)
		if yd then
			local dStr = Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd")
			GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. dStr), 0.75, 0.94, 0.75)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(T(L("Sol tık: 3D ok koy / Kaldır | Shift+Tık: En yakın", "Left-click: Set / Clear 3D arrow | Shift-click: Nearest")), 0.65, 0.75, 0.85)
	GameTooltip:Show()
end

function H.populateFlightTooltip(owner, anchor, fl, mapID)
	if not fl or not GameTooltip then return end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(fl[4]), 1, 1, 1)
	local facText = (fl[3] == 1) and L("Uçuş Noktası (Alliance)", "Flight Master (Alliance)")
		or (fl[3] == 2) and L("Uçuş Noktası (Horde)", "Flight Master (Horde)")
		or L("Uçuş Noktası (Tarafsız)", "Flight Master (Neutral)")
	GameTooltip:AddLine(T(facText), 0.75, 0.88, 1.0)
	GameTooltip:AddLine(T(L("Koordinat: ", "Coords: ")) .. Explore.formatCoords(fl[1], fl[2]), 0.8, 0.8, 0.8)
	local px, py = Core.getPlayerPosOnMap(mapID)
	if px and py then
		local ww, wh = Core.getMapWorldSize(mapID)
		local yd = Explore.estimateYards(px, py, fl[1], fl[2], ww, wh)
		if yd then
			GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))), 0.75, 0.94, 0.75)
		end
	end
	GameTooltip:AddLine(T(L("Sol tık: 3D ok koy", "Left-click: Set 3D arrow")), 0.65, 0.75, 0.85)
	GameTooltip:Show()
end

function H.populateDungeonTooltip(owner, anchor, dg, mapID)
	if not dg or not GameTooltip then return end
	local r, g, b = Explore.levelColor(dg[4], dg[5], Core.getPlayerLevel())
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(dg[3]), 1, 1, 1)
	local kind = dg[6] and L("Raid", "Raid") or L("Zindan", "Dungeon")
	local lvlText = (dg[4] == dg[5]) and tostring(dg[4]) or (tostring(dg[4]) .. "-" .. tostring(dg[5]))
	GameTooltip:AddLine(T(string.format("%s (%s %s)", kind, L("Seviye", "Level"), lvlText)), r, g, b)
	GameTooltip:AddLine(T(L("Koordinat: ", "Coords: ")) .. Explore.formatCoords(dg[1], dg[2]), 0.8, 0.8, 0.8)
	local px, py = Core.getPlayerPosOnMap(mapID)
	if px and py then
		local ww, wh = Core.getMapWorldSize(mapID)
		local yd = Explore.estimateYards(px, py, dg[1], dg[2], ww, wh)
		if yd then
			GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))), 0.75, 0.94, 0.75)
		end
	end
	if Core.getDungeonJournalKey(dg[3]) then
		GameTooltip:AddLine(T(L("Sol tık: 3D ok koy", "Left-click: Set 3D arrow")), 0.65, 0.75, 0.85)
		GameTooltip:AddLine(T(L("Shift+Tık: Dungeon Journal'da aç", "Shift-click: Open in Dungeon Journal")), 0.65, 0.75, 0.85)
	else
		GameTooltip:AddLine(T(L("Sol tık: 3D ok koy", "Left-click: Set 3D arrow")), 0.65, 0.75, 0.85)
	end
	GameTooltip:Show()
end

function H.populateProfessionTooltip(owner, anchor, pr, mapID, myProfs)
	if not pr or not GameTooltip then return end
	local profs = myProfs or Core.getPlayerProfessions()
	local pm = ns.PROF_META and ns.PROF_META[pr[4]]
	local profName = pm and L(pm.tr, pm.en) or tostring(pr[4])

	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(pr[3]), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	GameTooltip:AddLine(T(H.professionKindLabel(pr[5])), 0.78, 0.92, 1.0)
	GameTooltip:AddLine(T(L(pr[7], pr[8])), C_PARCH[1], C_PARCH[2], C_PARCH[3])

	local learned = profs and profs[pr[4]]
	if learned then
		local modStr = (learned.mod and learned.mod > 0) and (" +" .. tostring(learned.mod)) or ""
		GameTooltip:AddLine(T(string.format(
			L("Senin Mesleğin: %s (%d%s / %d)", "Your Profession: %s (%d%s / %d)"),
			profName, learned.rank, modStr, learned.maxRank
		)), GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
	else
		GameTooltip:AddLine(T(string.format(
			L("Meslek: %s (Sende yok)", "Profession: %s (Not learned)"),
			profName
		)), C_MUTED[1], C_MUTED[2], C_MUTED[3])
	end

	local facText = (pr[6] == 1) and L("Taraf: Alliance", "Faction: Alliance")
		or (pr[6] == 2) and L("Taraf: Horde", "Faction: Horde")
		or L("Taraf: Tarafsız (İki Irk)", "Faction: Neutral (Both)")
	local fr, fg, fb = (pr[6] == 1) and 0.45 or (pr[6] == 2 and 1.0 or 0.85),
		(pr[6] == 1) and 0.72 or (pr[6] == 2 and 0.42 or 0.85),
		(pr[6] == 1) and 1.0 or (pr[6] == 2 and 0.40 or 0.65)
	GameTooltip:AddLine(T(facText), fr, fg, fb)
	GameTooltip:AddLine(T(L("Konum: ", "Location: ") .. Core.getMapName(mapID) .. " (" .. Explore.formatCoords(pr[1], pr[2]) .. ")"), 0.80, 0.84, 0.90)

	local px, py = Core.getPlayerPosOnMap(mapID)
	if px and py then
		local ww, wh = Core.getMapWorldSize(mapID)
		local yd = Explore.estimateYards(px, py, pr[1], pr[2], ww, wh)
		if yd then
			GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))), 0.75, 0.94, 0.75)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(T(L("Sol tık: 3D ok koy", "Left-click: Point 3D arrow")), 0.65, 0.78, 0.92)
	GameTooltip:Show()
end

function H.applyProfessionBadge(badge, kind)
	if not badge then return end
	if kind == "quest" or kind == "spec" then
		badge:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		if badge.SetTexCoord then badge:SetTexCoord(0, 1, 0, 1) end
		badge:Show()
	elseif kind == "book" then
		badge:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
		if badge.SetTexCoord then badge:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		badge:Show()
	else
		badge:Hide()
	end
end

function H.populateHiddenPassTooltip(owner, anchor, entry, mapID)
	local p = entry and entry.pass
	if not p or not GameTooltip then return end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(p.name), 0.36, 0.96, 0.72)
	local kindTxt = p.road and L("Yol Tüneli", "Road Tunnel")
		or p.kind == "tunnel" and L("Gizli Tünel (Haritada Çizili Değil)", "Hidden Tunnel (Unmarked on Map)")
		or L("Gizli Geçit (Haritada Çizili Değil)", "Hidden Pass (Unmarked on Map)")
	GameTooltip:AddLine(T(kindTxt), 0.72, 0.92, 0.86)
	local linkTxt = L(p.linkTr, p.linkEn)
	if linkTxt then
		GameTooltip:AddLine(T(L("Bağlantı: ", "Connects: ") .. linkTxt), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	end
	local sideTxt = L(entry.sideTr, entry.sideEn)
	if sideTxt then
		GameTooltip:AddLine(T(sideTxt), 0.85, 0.94, 0.98)
	end
	local descTxt = L(p.descTr, p.descEn)
	if descTxt then
		GameTooltip:AddLine(T(descTxt), C_PARCH[1], C_PARCH[2], C_PARCH[3], true)
	end
	local warnTxt = L(p.warnTr, p.warnEn)
	if warnTxt then
		GameTooltip:AddLine(T(L("Uyarı: ", "Note: ") .. warnTxt), 1.0, 0.78, 0.28, true)
	end
	if entry.isContinent and entry.openMapID then
		GameTooltip:AddLine(T(L("Konum: ", "Location: ") .. Core.getMapName(entry.openMapID) .. " (" .. Explore.formatCoords(entry.openNx, entry.openNy) .. ")"), 0.80, 0.84, 0.90)
	else
		GameTooltip:AddLine(T(L("Konum: ", "Location: ") .. Core.getMapName(mapID) .. " (" .. Explore.formatCoords(entry.nx, entry.ny) .. ")"), 0.80, 0.84, 0.90)
		local px, py = Core.getPlayerPosOnMap(mapID)
		if px and py then
			local ww, wh = Core.getMapWorldSize(mapID)
			local yd = Explore.estimateYards(px, py, entry.nx, entry.ny, ww, wh)
			if yd then
				GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))), 0.75, 0.94, 0.75)
			end
		end
	end
	GameTooltip:AddLine(" ")
	if entry.isContinent and entry.openMapID then
		GameTooltip:AddLine(T(L("Sol tık: Bölge haritasını aç", "Left-click: Open zone map")), 0.65, 0.78, 0.92)
		GameTooltip:AddLine(T(L("Sağ tık: 3D ok ve yol rotası koy", "Right-click: Set 3D arrow & road route")), 0.65, 0.78, 0.92)
	else
		GameTooltip:AddLine(T(L("Sol tık: 3D ok koy / Kaldır", "Left-click: Set / Clear 3D arrow")), 0.65, 0.78, 0.92)
	end
	GameTooltip:Show()
end

function H.populateZoneEntranceTooltip(owner, anchor, entry, mapID)
	if not entry or not GameTooltip then return end
	local destName = Core.getMapName(entry.toMapID)
	local header = "-> " .. destName
	local hr, hg, hb = C_TITLE[1], C_TITLE[2], C_TITLE[3]
	local zInfo = ns.ZONE_INFO and ns.ZONE_INFO[entry.toMapID]
	if zInfo then
		local zMin, zMax = Explore.resolveZoneLevels(zInfo, Core.getPlayerFactionBit())
		if zMin and zMax then
			local lv = (zMin == zMax) and tostring(zMin) or (tostring(zMin) .. "-" .. tostring(zMax))
			header = header .. " (Lv " .. lv .. ")"
			hr, hg, hb = Explore.levelColor(zMin, zMax, Core.getPlayerLevel())
		end
	end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(header), hr, hg, hb)
	local roadName = L(entry.tr, entry.en)
	if roadName and roadName ~= "" then
		GameTooltip:AddLine(T(roadName), C_PARCH[1], C_PARCH[2], C_PARCH[3])
	end
	local curName = Core.getMapName(mapID)
	GameTooltip:AddLine(T(L("Bölge Girişi: ", "Zone Entrance: ") .. curName .. " -> " .. destName), 0.68, 0.86, 0.96)
	local px, py = Core.getPlayerPosOnMap(mapID)
	if px and py then
		local ww, wh = Core.getMapWorldSize(mapID)
		local yd = Explore.estimateYards(px, py, entry.nx, entry.ny, ww, wh)
		if yd then
			GameTooltip:AddLine(T(L("Mesafe: ~", "Distance: ~") .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))), 0.75, 0.94, 0.75)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(T(L("Sol tık: 3D ok koy / Kaldır", "Left-click: Set / Clear 3D arrow")), 0.65, 0.78, 0.92)
	GameTooltip:AddLine(T(string.format(L("Sağ tık: %s haritasını aç", "Right-click: Open %s map"), destName)), 0.65, 0.78, 0.92)
	GameTooltip:Show()
end

function H.getVisibleDungeonsForMap(mapID, checkWorldMapPins)
	local dungeons = ns.DUNGEONS and ns.DUNGEONS[mapID]
	if not dungeons then return nil end

	local blizzDungeons = nil
	local blizzNames = nil
	if C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap then
		local okJ, list = pcall(C_EncounterJournal.GetDungeonEntrancesForMap, mapID)
		if okJ and type(list) == "table" then
			for j = 1, #list do
				local ent = list[j]
				if ent then
					if type(ent.name) == "string" and ent.name ~= "" then
						blizzNames = blizzNames or {}
						blizzNames[ent.name:lower()] = true
					end
					if ent.position and ent.position.GetXY then
						local okXY, bx, by = pcall(ent.position.GetXY, ent.position)
						bx, by = okXY and num(bx) or nil, okXY and num(by) or nil
						if bx and by then
							blizzDungeons = blizzDungeons or {}
							blizzDungeons[#blizzDungeons + 1] = { bx, by }
						end
					end
				end
			end
		end
	end
	if checkWorldMapPins and WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate then
		local okE, iter = pcall(WorldMapFrame.EnumeratePinsByTemplate, WorldMapFrame, "DungeonEntrancePinTemplate")
		if okE and iter then
			for bPin in iter do
				if bPin and (not bPin.IsShown or bPin:IsShown()) then
					local bx, by = nil, nil
					if bPin.GetPosition then
						local okP, px, py = pcall(bPin.GetPosition, bPin)
						if okP then bx, by = num(px), num(py) end
					end
					if not bx or not by then
						bx, by = num(bPin.normalizedX), num(bPin.normalizedY)
					end
					if bx and by then
						blizzDungeons = blizzDungeons or {}
						blizzDungeons[#blizzDungeons + 1] = { bx, by }
					end
				end
			end
		end
	end

	local out = {}
	for i = 1, #dungeons do
		local dg = dungeons[i]
		local allowed = (not dg[7]) or ns.isForever
		if allowed and blizzNames and type(dg[3]) == "string" then
			local low = dg[3]:lower()
			if blizzNames[low] then
				allowed = false
			else
				for bn in pairs(blizzNames) do
					if low:find(bn, 1, true) or bn:find(low, 1, true) then
						allowed = false
						break
					end
				end
			end
		end
		if allowed and blizzDungeons then
			for j = 1, #blizzDungeons do
				local dx = blizzDungeons[j][1] - dg[1]
				local dy = blizzDungeons[j][2] - dg[2]
				if (dx * dx + dy * dy) < (0.08 * 0.08) then
					allowed = false
					break
				end
			end
		end
		if allowed then
			out[#out + 1] = dg
		end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Discovery Pins (WoW-native antique bronze spyglass & lantern medallion, matched 20x20 POI size)

-- The slow pulse behind the one pin the player is after (pin._pulse, pin._pulseAnim)
function H.addPulse(pin, size)
	local pulse = pin:CreateTexture(nil, "BACKGROUND")
	pulse:SetPoint("CENTER")
	pulse:SetSize(size, size)
	pulse:SetTexture("Interface\\Minimap\\Ping\\ping2")
	pulse:SetBlendMode("ADD")
	pulse:Hide()
	pin._pulse = pulse

	if pulse.CreateAnimationGroup then
		local ag = pulse:CreateAnimationGroup()
		if ag and ag.SetLooping and ag.CreateAnimation then
			ag:SetLooping("REPEAT")
			local sc = ag:CreateAnimation("Scale")
			if sc and sc.SetScaleFrom then
				sc:SetScaleFrom(0.85, 0.85)
				sc:SetScaleTo(1.36, 1.36)
				sc:SetDuration(1.15)
			end
			local al = ag:CreateAnimation("Alpha")
			if al and al.SetFromAlpha then
				al:SetFromAlpha(0.90)
				al:SetToAlpha(0.10)
				al:SetDuration(1.15)
			end
			pin._pulseAnim = ag
		end
	end
end

local function acquireDiscoveryPin(idx)
	local pin = Pools.discovery[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(20, 20)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	H.addPulse(pin, 28)

	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	icon:SetSize(20, 20)
	icon:SetTexture(H.getDiscoveryIcon().tex)
	pin._icon = icon

	pin:SetScript("OnEnter", function(self)
		local pt = self._point
		if not pt then return end
		showHoverRegion(pt)
		H.populateDiscoveryTooltip(self, "ANCHOR_RIGHT", pt, self._mapID, true)
	end)

	pin:SetScript("OnLeave", function()
		hideHoverRegion()
		if GameTooltip then GameTooltip:Hide() end
	end)

	pin:SetScript("OnClick", function(self, btn)
		local pt = self._point
		if not pt then return end
		if btn == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
			Core.guideNearest(self._mapID)
		elseif ns.activeTarget and ns.activeTarget.overlayKey == pt.key and ns.activeTarget.mapID == self._mapID then
			Core.clearWaypoint()
		else
			Core.setWaypoint(self._mapID, pt.nx, pt.ny, pt.areaName, pt.key)
		end
	end)

	Pools.discovery[idx] = pin
	return pin
end

local function acquireFlightPin(idx)
	local pin = Pools.flights[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(20, 20)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(pin)
	pin._icon = icon

	pin:SetScript("OnEnter", function(self)
		H.populateFlightTooltip(self, "ANCHOR_RIGHT", self._flight, self._mapID)
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self)
		if self._flight then Core.setWaypoint(self._mapID, self._flight[1], self._flight[2], self._flight[4], nil) end
	end)

	Pools.flights[idx] = pin
	return pin
end

local function acquireDungeonPin(idx)
	local pin = Pools.dungeons[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(22, 22)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(pin)
	pin._icon = icon

	pin:SetScript("OnEnter", function(self)
		H.populateDungeonTooltip(self, "ANCHOR_RIGHT", self._dungeon, self._mapID)
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self)
		local dg = self._dungeon
		if not dg then return end
		if IsShiftKeyDown and IsShiftKeyDown() and Core.openDungeonJournal(dg[3]) then return end
		Core.setWaypoint(self._mapID, dg[1], dg[2], dg[3], nil)
	end)

	Pools.dungeons[idx] = pin
	return pin
end

local function acquireProfessionPin(idx)
	local pin = Pools.professions[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(22, 22)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local bg = pin:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(17, 17)
	bg:SetPoint("TOPLEFT", 2, -3)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetSize(14, 14)
	icon:SetPoint("TOPLEFT", 4, -4)
	if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	if pin.CreateMaskTexture then
		local mask = pin:CreateMaskTexture()
		if mask and mask.SetTexture then
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(icon)
			if icon.AddMaskTexture then icon:AddMaskTexture(mask) end
		end
	end
	pin._icon = icon

	local border = pin:CreateTexture(nil, "OVERLAY", nil, 1)
	border:SetSize(38, 38)
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	-- Compact corner sub-badge: golden ! for 225+ quests/specializations, mini book for 150-225 Expert books
	local badge = pin:CreateTexture(nil, "OVERLAY", nil, 2)
	badge:SetSize(11, 11)
	badge:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 2, -2)
	badge:Hide()
	pin._badge = badge

	pin:SetScript("OnEnter", function(self)
		H.populateProfessionTooltip(self, "ANCHOR_RIGHT", self._prof, self._mapID)
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self)
		if self._prof then
			Core.setWaypoint(self._mapID, self._prof[1], self._prof[2], self._prof[3], nil)
		end
	end)

	Pools.professions[idx] = pin
	return pin
end

-- The picture of a hidden pass or tunnel, for the world map and the minimap. PASS_ART.size is about the size of the game's
-- own marks on the map (mailbox, quest), so a pass does not push itself before them. The parts are laid out on a grid of 20.
function H.createPassArt(pin)
	local art, src = { pass = {} }, ns.PASS_ART
	local k = src.size / 20

	local disc = pin:CreateTexture(nil, "BACKGROUND")
	disc:SetSize(20 * k, 20 * k)
	disc:SetPoint("CENTER")
	disc:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	art.pass[1] = disc

	local paper = pin:CreateTexture(nil, "BORDER")
	paper:SetSize(17 * k, 17 * k)
	paper:SetPoint("CENTER")
	paper:SetTexture(src.paper)
	if paper.SetTexCoord then paper:SetTexCoord(0.37, 0.62, 0, 1) end
	if pin.CreateMaskTexture then
		local mask = pin:CreateMaskTexture()
		if mask and mask.SetTexture then
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(paper)
			if paper.AddMaskTexture then paper:AddMaskTexture(mask) end
		end
	end
	art.pass[2] = paper

	-- One step: the left print behind, its mirror image ahead. The game's print is faint, so each is laid down three times.
	for side = -1, 1, 2 do
		for _ = 1, 3 do
			local foot = pin:CreateTexture(nil, "ARTWORK")
			foot:SetSize(10 * k, 10 * k)
			foot:SetPoint("CENTER", side * 3.6 * k, side * 2.4 * k)
			foot:SetTexture(src.print)
			if side == 1 and foot.SetTexCoord then foot:SetTexCoord(1, 0, 0, 1) end
			art.pass[#art.pass + 1] = foot
		end
	end

	local tunnel = pin:CreateTexture(nil, "ARTWORK")
	tunnel:SetPoint("CENTER")
	for _, a in ipairs(src.tunnel) do
		if atlasExists(a[1]) and setAtlas(tunnel, a[1], false) then
			tunnel:SetSize(a[2] * k, a[3] * k)
			break
		end
	end
	art.tunnel = tunnel

	local warn = pin:CreateTexture(nil, "OVERLAY", nil, 2)
	warn:SetSize(9, 9)
	warn:SetPoint("BOTTOMRIGHT", disc, "BOTTOMRIGHT", 3, -2)
	warn:SetTexture(src.warn)
	art.warn = warn
	return art
end

-- Shows the picture of this pass; nil hides all of it (a pooled minimap pin that now shows something else).
function H.setPassArt(art, pass)
	local isTunnel = pass ~= nil and pass.kind == "tunnel"
	for _, tex in ipairs(art.pass) do tex:SetShown(pass ~= nil and not isTunnel) end
	art.tunnel:SetShown(isTunnel)
	art.warn:SetShown(pass ~= nil and pass.warnTr ~= nil)
end

function H.acquireHiddenPassPin(idx)
	local pin = Pools.hiddenPasses[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(16, 16)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	pin._passArt = H.createPassArt(pin)

	pin:SetScript("OnEnter", function(self)
		H.populateHiddenPassTooltip(self, "ANCHOR_RIGHT", self._passEntry, self._mapID)
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self, btn)
		local entry = self._passEntry
		if not entry or not entry.pass then return end
		if entry.isContinent and entry.openMapID then
			if btn == "RightButton" then
				Core.setWaypoint(entry.openMapID, entry.openNx, entry.openNy, entry.pass.name, nil)
			else
				Core.showMap(entry.openMapID)
			end
			return
		end
		local same = ns.activeTarget and ns.activeTarget.mapID == self._mapID
			and not ns.activeTarget.isCorpse
			and math.abs((ns.activeTarget.nx or -9) - entry.nx) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - entry.ny) < 0.005
		if same then
			Core.clearWaypoint()
		else
			Core.setWaypoint(self._mapID, entry.nx, entry.ny, entry.pass.name, nil)
		end
	end)

	Pools.hiddenPasses[idx] = pin
	return pin
end

function H.acquireZoneEntrancePin(idx)
	local pin = Pools.zoneEntrances[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(20, 20)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local arrow = pin:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(18, 20)
	arrow:SetPoint("CENTER", pin, "CENTER", 0, 0)
	if atlasExists("bags-greenarrow") and setAtlas(arrow, "bags-greenarrow", false) then
		arrow:SetVertexColor(1.0, 1.0, 1.0, 1.0)
	else
		arrow:SetTexture(ns.ARROW_TEX or "Interface\\Minimap\\MinimapArrow")
		arrow:SetVertexColor(0.24, 0.94, 0.38, 1.0)
	end
	pin._arrow = arrow

	local hl = pin:CreateTexture(nil, "HIGHLIGHT")
	hl:SetSize(22, 24)
	hl:SetPoint("CENTER", pin, "CENTER", 0, 0)
	if atlasExists("bags-greenarrow") and setAtlas(hl, "bags-greenarrow", false) then
		hl:SetBlendMode("ADD")
		hl:SetVertexColor(0.55, 1.0, 0.60, 0.55)
	else
		hl:SetTexture(ns.ARROW_TEX or "Interface\\Minimap\\MinimapArrow")
		hl:SetBlendMode("ADD")
		hl:SetVertexColor(0.55, 1.0, 0.60, 0.55)
	end
	pin._hl = hl

	pin:SetScript("OnEnter", function(self)
		H.populateZoneEntranceTooltip(self, "ANCHOR_RIGHT", self._entrance, self._mapID)
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self, btn)
		local entry = self._entrance
		if not entry then return end
		if btn == "RightButton" then
			Core.showMap(entry.toMapID)
			return
		end
		local same = ns.activeTarget and ns.activeTarget.mapID == self._mapID
			and not ns.activeTarget.isCorpse
			and math.abs((ns.activeTarget.nx or -9) - entry.nx) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - entry.ny) < 0.005
		if same then
			Core.clearWaypoint()
		else
			local destName = Core.getMapName(entry.toMapID)
			local roadName = L(entry.tr, entry.en)
			local label = (roadName and roadName ~= "") and (destName .. " (" .. roadName .. ")") or destName
			Core.setWaypoint(self._mapID, entry.nx, entry.ny, label, nil)
		end
	end)

	Pools.zoneEntrances[idx] = pin
	return pin
end

-- A giver of the picked dungeon's quests (the Dungeons list): the game's own "!", with the dungeon's door at its corner
-- so it is told from the "!" Questie may have at the same place. The giver of the quest whose details are open is bigger
-- and pulses, in every list.
function H.acquireQuestGiverPin(idx)
	local pin = Pools.questGivers[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.overlay)
	pin:SetSize(20, 20)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	H.addPulse(pin, 40)
	pin._pulse:SetVertexColor(1.0, 0.82, 0.20, 1)

	local icon = pin:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")

	local hl = pin:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
	hl:SetBlendMode("ADD")

	local badge = pin:CreateTexture(nil, "OVERLAY")
	badge:SetSize(13, 13)
	badge:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 5, -4)
	pin._badge = badge

	pin:SetScript("OnEnter", function(self) H.populateQuestGiverTooltip(self) end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self, btn)
		local spot = self._spot
		if not spot then return end
		local first = spot.picked or spot.quests[1].quest
		if spot.loc.mapID ~= self._mapID and btn ~= "RightButton" then
			H.showMapAtQuest(spot.loc.mapID, first.id)
			return
		end
		local at = ns.activeTarget
		if at and at.mapID == spot.loc.mapID and not at.isCorpse
			and math.abs((at.nx or -9) - spot.loc.nx) < 0.005 and math.abs((at.ny or -9) - spot.loc.ny) < 0.005 then
			Core.clearWaypoint()
		else
			Core.setWaypoint(spot.loc.mapID, spot.loc.nx, spot.loc.ny,
				spot.loc.giverName and (first.name .. " (" .. spot.loc.giverName .. ")") or first.name, nil)
		end
	end)

	Pools.questGivers[idx] = pin
	return pin
end

-- Who gives the quest whose details are open (for a locked one, the first quest before it): place, quest, the quest it is
-- for. nil when that one is in the Quest Log already, or has no place.
function H.getDetailGiver()
	local m = W.menu
	local d = S.detailQuest and m and m:IsShown() and m._detailHolder
	if not d or not d:IsShown() or not d._navQuest then return nil end
	return d._navLoc, d._navQuest, d._navFor
end

-- The mark on the map follows the details
function H.syncGiverMark()
	local loc = H.getDetailGiver()
	local key = loc and (loc.mapID .. ":" .. loc.nx .. ":" .. loc.ny) or false
	if key == (S.giverMark or false) then return end
	S.giverMark = key
	H.schedulePinsRefresh()
end

-- The givers on the map shown; a continent and the world map have them at their place in the world
function H.placeQuestGiverPins(mapID, cw, ch, pScale, baseLvl)
	local dungeon = S.questFilter == "dungeons" and H.getPickedDungeon() or nil
	local spots = dungeon and H.getDungeonGivers(dungeon) or {}
	local pickLoc, pickQuest, pickFor = H.getDetailGiver()
	if pickLoc then
		local at
		for _, spot in ipairs(spots) do
			if spot.loc.mapID == pickLoc.mapID and math.abs(spot.loc.nx - pickLoc.nx) < 0.005
				and math.abs(spot.loc.ny - pickLoc.ny) < 0.005 then at = spot end
		end
		if not at then
			at = { loc = pickLoc, quests = { { quest = pickQuest, forName = pickFor } } }
			spots[#spots + 1] = at
		end
		at.picked = pickQuest
	end
	local Travel = ns.Travel
	local wide = ns.CONTINENT_MAPS[mapID] and Travel ~= nil
	local mapCont = wide and mapID ~= 947 and Core.getWorldPos(mapID, 0, 0) or nil
	local n = 0
	for _, spot in ipairs(spots) do
		local loc = spot.loc
		local x, y
		if loc.mapID == mapID then
			x, y = loc.nx, loc.ny
		elseif wide then
			local c, wx, wy = Core.getWorldPos(loc.mapID, loc.nx, loc.ny)
			if c and (c == mapCont or mapID == 947) then x, y = Travel.mapPos({ c = c, x = wx, y = wy }, mapID) end
		end
		if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			n = n + 1
			local pin = H.acquireQuestGiverPin(n)
			pin._spot, pin._dungeon, pin._mapID = spot, dungeon, mapID
			if dungeon then
				setTextureOrAtlas(pin._badge, dungeon.isRaid and "Raid" or "Dungeon",
					dungeon.isRaid and "Interface\\Minimap\\Raid_Icon" or "Interface\\Minimap\\Dungeon_Icon")
			end
			pin._badge:SetShown(dungeon ~= nil)
			local picked = spot.picked ~= nil
			pin:SetSize(picked and 27 or 20, picked and 27 or 20)
			pin._pulse:SetShown(picked)
			if pin._pulseAnim and pin._pulseAnim.Play then
				if picked then pin._pulseAnim:Play() else pin._pulseAnim:Stop() end
			end
			pin:SetScale(pScale)
			pin:SetFrameLevel(baseLvl + (picked and 13 or 9))
			pin:ClearAllPoints()
			-- Someone inside the dungeon is marked at its door, beside the door's own icon
			local off = loc.inside and 13 or 0
			pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (x * cw) / pScale + off, -(y * ch) / pScale + off)
			pin:Show()
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Refresh map canvas pins

-- The way to the target on the world map: a row of dots per leg (gold on foot, along the road; blue in flight, green by
-- zeppelin or boat), drawn with the game's own party dot, and an icon at each stop (the flight master, the zeppelin tower or
-- pier, the Hearthstone's inn, the teleport's city). Only what lies on the continent of the map shown: a point of
-- another continent has no place on it.
local routeDots, routeIcons = {}, { plain = {}, round = {}, shadows = {}, tiles = {} }
local ROUTE_RGB = { walk = { 1.0, 0.82, 0.2 }, fly = { 0.4, 0.75, 1.0 }, zeppelin = { 0.35, 0.95, 0.65 }, boat = { 0.35, 0.95, 0.65 } }
local ROUTE_DOT = "WhiteCircle-RaidBlips" -- a white dot with a dark rim; tinted per leg
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- On screen, at every zoom of the map
local ROUTE_ICON_SIZE, ROUTE_DOT_SIZE, ROUTE_DOT_GAP, ROUTE_DOT_MAX = 24, 9, 15, 600
-- The zeppelin picture is wider than tall, and as pale as the map: a dark copy under it sets it off
local ROUTE_PICTURE_HEIGHT, ROUTE_SHADOW = 36, 1.5

function H.hideRoute()
	for i = 1, #routeDots do routeDots[i]:Hide() end
	for _, pool in pairs(routeIcons) do
		for i = 1, #pool do pool[i]:Hide() end
	end
end

-- The n-th dot of a pool on a frame, made on first use
function H.routeDot(pool, parent, n)
	local dot = pool[n]
	if not dot then
		dot = parent:CreateTexture(nil, "OVERLAY", nil, 5)
		if not dot then return nil end
		if not (atlasExists(ROUTE_DOT) and setAtlas(dot, ROUTE_DOT, false)) then
			dot:SetColorTexture(1, 1, 1, 1)
			if dot.SetMask then pcall(dot.SetMask, dot, ROUND_MASK) end
		end
		pool[n] = dot
	end
	return dot
end

local function routeIcon(round, n)
	local pool = round and routeIcons.round or routeIcons.plain
	local tex = pool[n]
	if not tex then
		tex = W.overlay:CreateTexture(nil, "OVERLAY", nil, 6)
		if round and tex.SetMask then pcall(tex.SetMask, tex, ROUND_MASK) end
		pool[n] = tex
	end
	return tex
end

-- Lays a picture made of tiles (Travel.ZEPPELIN) on textures texs[first..], its box centred on (cx, cy) from parent's
-- point relPoint and height tall; a tile outside the box is hidden, the rest cut to it
function H.layPicture(texs, first, parent, relPoint, cx, cy, pic, height)
	local x0, y0, x1, y1 = pic.box[1], pic.box[2], pic.box[3], pic.box[4]
	local k, size = height / (y1 - y0), pic.tile
	local left, top = cx - (x1 - x0) * k / 2, cy + height / 2
	for i = 1, #pic.files do
		local tex = texs[first + i - 1]
		if tex then
			local tx, ty = ((i - 1) % pic.cols) * size, math.floor((i - 1) / pic.cols) * size
			local ix0, iy0 = math.max(x0, tx), math.max(y0, ty)
			local ix1, iy1 = math.min(x1, tx + size), math.min(y1, ty + size)
			if ix1 > ix0 and iy1 > iy0 then
				tex:SetTexture(pic.files[i])
				if tex.SetTexCoord then
					tex:SetTexCoord((ix0 - tx) / size, (ix1 - tx) / size, (iy0 - ty) / size, (iy1 - ty) / size)
				end
				tex:SetSize((ix1 - ix0) * k, (iy1 - iy0) * k)
				tex:ClearAllPoints()
				tex:SetPoint("TOPLEFT", parent, relPoint, left + (ix0 - x0) * k, top - (iy0 - y0) * k)
				tex:Show()
			else
				tex:Hide()
			end
		end
	end
end

-- The n-th picture on the route, centred on (cx, cy) of the map, with its shadow
local function routePicture(n, pic, cx, cy, scale)
	local shadows, tiles, first = routeIcons.shadows, routeIcons.tiles, (n - 1) * #pic.files + 1
	for i = first, first + #pic.files - 1 do
		if not tiles[i] then
			shadows[i] = W.overlay:CreateTexture(nil, "OVERLAY", nil, 6)
			shadows[i]:SetVertexColor(0, 0, 0, 0.75)
			tiles[i] = W.overlay:CreateTexture(nil, "OVERLAY", nil, 7)
		end
	end
	local height, off = ROUTE_PICTURE_HEIGHT / scale, ROUTE_SHADOW / scale
	H.layPicture(shadows, first, W.overlay, "TOPLEFT", cx + off, cy - off, pic, height)
	H.layPicture(tiles, first, W.overlay, "TOPLEFT", cx, cy, pic, height)
end

-- Dots evenly along a leg, ROUTE_DOT_GAP apart on screen, none at its ends (where the stop icons stand) and none off
-- the map. They are counted from the far end, so they stand still while the player walks towards it. pts: the leg's
-- points on the map, x1, y1, x2, y2... Returns how many dots are now shown.
local function dotLeg(n, pts, rgb, cw, ch, scale)
	local size = ROUTE_DOT_SIZE / scale
	local nextAt, walked = ROUTE_DOT_GAP / 2, 0
	for i = #pts - 1, 3, -2 do
		local ax, ay, bx, by = pts[i], pts[i + 1], pts[i - 2], pts[i - 1]
		local part = math.sqrt(((bx - ax) * cw) ^ 2 + ((by - ay) * ch) ^ 2) * scale
		while nextAt < walked + part do
			local t = (nextAt - walked) / part
			local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
			if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				local dot = n < ROUTE_DOT_MAX and H.routeDot(routeDots, W.overlay, n + 1)
				if not dot then return n end
				n = n + 1
				dot:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
				dot:SetSize(size, size)
				dot:ClearAllPoints()
				dot:SetPoint("CENTER", W.overlay, "TOPLEFT", x * cw, -y * ch)
				dot:Show()
			end
			nextAt = nextAt + ROUTE_DOT_GAP
		end
		walked = walked + part
	end
	return n
end

-- The points of a leg on a map: its road on foot, else its two ends. A map lies straight in the world, so its two
-- corners (c1x, c1y and c2x, c2y in world yards) place every point.
local function legOnMap(leg, c1x, c1y, c2x, c2y)
	local path = leg.path or { leg.from, leg.to }
	local pts = {}
	for i = 1, #path do
		pts[2 * i - 1] = (c1y - path[i].y) / (c1y - c2y)
		pts[2 * i] = (c1x - path[i].x) / (c1x - c2x)
	end
	return pts
end

function H.drawRoute(mapID, cw, ch)
	H.hideRoute()
	local Travel, target = ns.Travel, ns.activeTarget
	if not Travel or not target or not W.overlay then return end
	W.routeMap, W.routeW, W.routeH = mapID, cw, ch
	local legs = Travel.getLegs(target)
	if not legs then return end
	local mapCont, c1x, c1y = Core.getWorldPos(mapID, 0, 0)
	local cont2, c2x, c2y = Core.getWorldPos(mapID, 1, 1)
	if not mapCont or cont2 ~= mapCont or c1x == c2x or c1y == c2y then return end
	local scale = getCanvasScale()
	local n = 0
	local stops, seen = {}, {}
	local function addStop(pt)
		if pt and not seen[pt] and pt.c == mapCont then
			seen[pt] = true
			stops[#stops + 1] = pt
		end
	end
	for i = 1, #legs do
		local leg = legs[i]
		local rgb = ROUTE_RGB[leg.mode]
		if rgb and leg.from.c == mapCont and leg.to.c == mapCont then
			n = dotLeg(n, legOnMap(leg, c1x, c1y, c2x, c2y), rgb, cw, ch, scale)
		end
		if leg.mode ~= "walk" then
			if leg.mode == "fly" or leg.mode == "zeppelin" or leg.mode == "boat" then addStop(leg.from) end
			addStop(leg.to)
		end
	end
	local count = { plain = 0, round = 0, pictures = 0 }
	for i = 1, #stops do
		local pt = stops[i]
		local x, y = Travel.mapPos(pt, mapID)
		local icon = Travel.iconFor(pt)
		if x and icon and icon.picture then
			count.pictures = count.pictures + 1
			routePicture(count.pictures, icon.picture, x * cw, -y * ch, scale)
		elseif x and icon and (icon.atlas or icon.file) then
			local useAtlas = icon.atlas and atlasExists(icon.atlas)
			local shape = (icon.round and not useAtlas) and "round" or "plain"
			count[shape] = count[shape] + 1
			local tex = routeIcon(shape == "round", count[shape])
			setTextureOrAtlas(tex, useAtlas and icon.atlas or nil, icon.file)
			local size = ROUTE_ICON_SIZE * (useAtlas and icon.size or 1) / scale
			tex:SetSize(size, size)
			tex:ClearAllPoints()
			tex:SetPoint("CENTER", W.overlay, "TOPLEFT", x * cw, -y * ch)
			tex:Show()
		end
	end
end

-- The icon of a travel step for a line of text (the compass), or "" (also for a picture, which a line of text cannot
-- hold: H.showDetailPicture draws it beside the line)
function H.travelIconText(pt)
	if not pt or not ns.Travel then return "" end
	local icon = ns.Travel.iconFor(pt)
	if not icon or icon.picture then return "" end
	if icon.atlas and atlasExists(icon.atlas) then
		local px = (icon.size or 1) > 1 and 20 or 16
		return "|A:" .. icon.atlas .. ":" .. px .. ":" .. px .. "|a "
	end
	if not icon.file then return "" end
	if icon.round then return "|T" .. icon.file .. ":16:16:0:0:64:64:5:59:5:59|t " end
	return "|T" .. icon.file .. ":16:16|t "
end

-- The compass's travel line with a picture (the zeppelin) just left of its text, or the picture hidden
local DETAIL_PICTURE_HEIGHT = 15
function H.showDetailPicture(hud, pt)
	local icon = pt and ns.Travel and ns.Travel.iconFor(pt)
	local pic = icon and icon.picture
	hud._detailPic = hud._detailPic or {}
	local texs = hud._detailPic
	if not pic then
		for i = 1, #texs do texs[i]:Hide() end
		return false
	end
	for i = 1, #pic.files do
		if not texs[i] then texs[i] = hud:CreateTexture(nil, "OVERLAY") end
	end
	local d = hud._detail
	local textW = math.min((d.GetStringWidth and d:GetStringWidth()) or 0, d.GetWidth and d:GetWidth() or 240)
	local picW = (pic.box[3] - pic.box[1]) * DETAIL_PICTURE_HEIGHT / (pic.box[4] - pic.box[2])
	H.layPicture(texs, 1, d, "CENTER", -textW / 2 - 3 - picW / 2, 0, pic, DETAIL_PICTURE_HEIGHT)
	return true
end

-- The steps of the way in a row under the compass ("Flight > Boat > Flight"), each with its icon: the current one
-- bright, the later ones dim. One step alone needs no row: the line above already names it.
local STEP_PICTURE_HEIGHT = 20
function H.showSteps(hud, steps)
	if not steps or #steps < 2 then steps = {} end
	local keys = {}
	for i = 1, #steps do keys[i] = steps[i].name .. ":" .. tostring(steps[i].pt.faction or "") end
	local key = table.concat(keys, ">")
	if hud._stepsKey == key then return end
	hud._stepsKey = key
	hud._steps = hud._steps or {}
	local row = hud._steps
	for i = 1, #row do
		row[i].text:Hide()
		for k = 1, #row[i].texs do row[i].texs[k]:Hide() end
	end
	local width, GAP = 0, 3
	for i = 1, #steps do
		local item = row[i]
		if not item then
			item = { text = makeText(hud, 11, FONT, 1, 1, 1, "OUTLINE"), texs = {} }
			row[i] = item
		end
		local icon = ns.Travel.iconFor(steps[i].pt)
		item.pic = icon and icon.picture or nil
		item.picW = item.pic and (item.pic.box[3] - item.pic.box[1]) * STEP_PICTURE_HEIGHT / (item.pic.box[4] - item.pic.box[2]) or 0
		if i == 1 then
			item.text:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		else
			item.text:SetTextColor(0.72, 0.74, 0.78)
		end
		item.text:SetText(H.travelIconText(steps[i].pt) .. T(steps[i].name) .. (i < #steps and "  >" or ""))
		item.w = (item.pic and item.picW + GAP or 0) + (num(item.text:GetStringWidth()) or 0)
		width = width + item.w + (i > 1 and 2 * GAP or 0)
	end
	local x = -width / 2
	for i = 1, #steps do
		local item = row[i]
		if item.pic then
			for k = 1, #item.pic.files do
				if not item.texs[k] then item.texs[k] = hud:CreateTexture(nil, "OVERLAY") end
			end
			H.layPicture(item.texs, 1, hud._detail, "BOTTOM", x + item.picW / 2, -12, item.pic, STEP_PICTURE_HEIGHT)
		end
		item.text:ClearAllPoints()
		item.text:SetPoint("LEFT", hud._detail, "BOTTOM", x + (item.pic and item.picW + GAP or 0), -12)
		item.text:Show()
		x = x + item.w + 2 * GAP
	end
end

function UI.onTravelAdviceChanged()
	S.miniWayLegs = nil
	if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() and H.schedulePinsRefresh then
		H.schedulePinsRefresh()
	end
end

-- The same way, but the player is further along it: only the way on the open map is drawn anew
function UI.onWayMoved()
	S.miniWayLegs = nil
	if not W.routeMap or S.pinsRefreshPending then return end
	if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
		pcall(H.drawRoute, W.routeMap, W.routeW, W.routeH)
	end
end

local function refreshCanvasPins()
	if not W.overlay or not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then
		return
	end
	H.hideRoute()
	hidePool(Pools.discovery)
	hidePool(Pools.flights)
	hidePool(Pools.dungeons)
	hidePool(Pools.professions)
	hidePool(Pools.hiddenPasses)
	hidePool(Pools.zoneEntrances)
	hidePool(Pools.questGivers)
	hideHoverRegion()
	hideActiveRegion()

	local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	S.lastMapID = mapID
	if not mapID or not ns.db then return end

	local canvas = getCanvas()
	if not canvas then return end
	local cw = num(canvas:GetWidth()) or 1002
	local ch = num(canvas:GetHeight()) or 668
	if cw <= 0 or ch <= 0 then return end

	-- Sweet spot: above MapExploration (2002) & Questie (2016..2024), below Player/Party dots!
	local baseLvl = getOverlayFrameLevel()
	W.overlay:SetAllPoints(canvas)
	W.overlay:SetFrameLevel(baseLvl)
	W.overlay:Show()

	local pScale = getPinScale()

	-- 1. Discovery Pins ("Harita Açma Noktaları")
	local analysis = Core.getZoneAnalysis(mapID)
	if analysis and ns.db.showDiscovery then
		local count = 0
		local function placeDiscovery(pt, isExplored)
			count = count + 1
			local pin = acquireDiscoveryPin(count)
			pin._point = pt
			pin._mapID = mapID
			local isActive = ns.activeTarget and ns.activeTarget.mapID == mapID and ns.activeTarget.overlayKey == pt.key
			local scale = pScale * (isActive and 1.18 or (isExplored and 0.78 or 1.0))
			pin:SetScale(scale)
			pin:SetFrameLevel(baseLvl + (isActive and 14 or (isExplored and 0 or 8)))
			pin:ClearAllPoints()
			pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (pt.nx * cw) / scale, -(pt.ny * ch) / scale)

			if isExplored then
				pin._icon:SetSize(14, 14)
				pin._icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
				pin._icon:SetVertexColor(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3], 0.76)
				pin._pulse:Hide()
				if pin._pulseAnim and pin._pulseAnim.Stop then pin._pulseAnim:Stop() end
			else
				local ic = H.getDiscoveryIcon()
				pin._icon:SetSize(20, 20)
				pin._icon:SetTexture(ic.tex)
				if isActive then
					pin._icon:SetVertexColor(ic.ar, ic.ag, ic.ab, 1.0)
					pin._pulse:SetVertexColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3], 0.88)
					pin._pulse:Show()
					if pin._pulseAnim and pin._pulseAnim.Play then pin._pulseAnim:Play() end
				else
					pin._icon:SetVertexColor(ic.r, ic.g, ic.b, 1.0)
					pin._pulse:Hide()
					if pin._pulseAnim and pin._pulseAnim.Stop then pin._pulseAnim:Stop() end
				end
			end
			pin:Show()
		end

		local activePoint = nil
		for i = 1, #analysis.unexplored do
			local up = analysis.unexplored[i]
			placeDiscovery(up, false)
			if ns.activeTarget and ns.activeTarget.mapID == mapID and ns.activeTarget.overlayKey == up.key then
				activePoint = up
			end
		end
		if activePoint then
			showActiveRegion(activePoint)
		end
		if ns.db.showExploredPins then
			for i = 1, #analysis.exploredList do
				placeDiscovery(analysis.exploredList[i], true)
			end
		end
	end

	-- 2. Flight Masters (Classic Era only; WoW Forever displays them natively)
	if ns.isClassicEra and ns.db.showFlights then
		local flights = Explore.getFlightsForMap(mapID, false)
		if flights then
			local myFac = Core.getPlayerFactionBit()
			local fCount = 0
			for i = 1, #flights do
				local fl = flights[i]
				local fac = fl[3]
				if ns.db.showOtherFactionFlights or (fac == 3) or (fac == myFac) then
					fCount = fCount + 1
					local pin = acquireFlightPin(fCount)
					pin._flight = fl
					pin._mapID = mapID
					pin:SetScale(pScale)
					pin:SetFrameLevel(baseLvl + 3)
					pin:ClearAllPoints()
					pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (fl[1] * cw) / pScale, -(fl[2] * ch) / pScale)
					if fac == 1 then
						setTextureOrAtlas(pin._icon, "TaxiNode_Alliance", "Interface\\TaxiFrame\\UI-Taxi-Icon-Blue")
					elseif fac == 2 then
						setTextureOrAtlas(pin._icon, "TaxiNode_Horde", "Interface\\TaxiFrame\\UI-Taxi-Icon-Red")
					else
						setTextureOrAtlas(pin._icon, "TaxiNode_Neutral", "Interface\\TaxiFrame\\UI-Taxi-Icon-Yellow")
					end
					pin:Show()
				end
			end
		end
	end

	-- 3. Dungeon & Raid Entrances (Classic Era default; on Forever checks Blizzard's native entrances to never cover/duplicate them)
	if ns.db.showDungeons then
		local visibleDungeons = H.getVisibleDungeonsForMap(mapID, true)
		if visibleDungeons then
			for i = 1, #visibleDungeons do
				local dg = visibleDungeons[i]
				local pin = acquireDungeonPin(i)
				pin._dungeon = dg
				pin._mapID = mapID
				pin:SetScale(pScale)
				pin:SetFrameLevel(baseLvl + 4)
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (dg[1] * cw) / pScale, -(dg[2] * ch) / pScale)
				if dg[6] then
					setTextureOrAtlas(pin._icon, "Raid", "Interface\\Minimap\\Raid_Icon")
				else
					setTextureOrAtlas(pin._icon, "Dungeon", "Interface\\Minimap\\Dungeon_Icon")
				end
				pin:Show()
			end
		end
	end

	-- 4. Artisan Profession Trainers (225-300), Spec Quests & Expert Book/Trainers (125-225)
	if ns.db.showProfessions and ns.PROFESSION_NPCS then
		local profs = ns.PROFESSION_NPCS[mapID]
		if profs then
			local myFac = Core.getPlayerFactionBit()
			local myProfs = ns.db.onlyMyProfessions and Core.getPlayerProfessions() or nil
			local pCount = 0
			for i = 1, #profs do
				local pr = profs[i]
				if H.isProfessionNpcVisible(pr, myFac, myProfs, false) then
					pCount = pCount + 1
					local pin = acquireProfessionPin(pCount)
					pin._prof = pr
					pin._mapID = mapID
					pin:SetScale(pScale)
					pin:SetFrameLevel(baseLvl + 6)
					pin:ClearAllPoints()
					pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (pr[1] * cw) / pScale, -(pr[2] * ch) / pScale)
					local tex = (ns.PROF_ICONS and ns.PROF_ICONS[pr[4]]) or "Interface\\Icons\\INV_Misc_Book_09"
					pin._icon:SetTexture(tex)
					H.applyProfessionBadge(pin._badge, pr[5])
					pin:Show()
				end
			end
		end
	end

	-- 4b. Hidden Passes & Unmarked Tunnels (Bonus layer)
	if ns.db.showHiddenPasses and ns.HIDDEN_PASSES_BY_MAP then
		local hpList = ns.HIDDEN_PASSES_BY_MAP[mapID]
		if hpList then
			local hpCount = 0
			for i = 1, #hpList do
				local entry = hpList[i]
				local p = entry.pass
				if p and ((not p.foreverOnly) or ns.isForever) then
					hpCount = hpCount + 1
					local pin = H.acquireHiddenPassPin(hpCount)
					pin._passEntry = entry
					pin._mapID = mapID
					pin:SetScale(pScale)
					pin:SetFrameLevel(baseLvl + 5)
					pin:ClearAllPoints()
					pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (entry.nx * cw) / pScale, -(entry.ny * ch) / pScale)
					H.setPassArt(pin._passArt, p)
					pin:Show()
				end
			end
		end
	end

	-- 4c. Zone Entrances / Border Roads (directional arrows to neighboring zones)
	if ns.db.showZoneEntrances ~= false and ns.ZONE_ENTRANCES_BY_MAP then
		local zeList = ns.ZONE_ENTRANCES_BY_MAP[mapID]
		if zeList then
			local zeCount = 0
			for i = 1, #zeList do
				local entry = zeList[i]
				if (not entry.foreverOnly) or ns.isForever then
					zeCount = zeCount + 1
					local pin = H.acquireZoneEntrancePin(zeCount)
					pin._entrance = entry
					pin._mapID = mapID
					pin:SetScale(pScale)
					pin:SetFrameLevel(baseLvl + 4)
					pin:ClearAllPoints()
					pin:SetPoint("CENTER", W.overlay, "TOPLEFT", (entry.nx * cw) / pScale, -(entry.ny * ch) / pScale)
					if pin._arrow and pin._arrow.SetRotation then
						pin._arrow:SetRotation(entry.rot or 0)
					end
					if pin._hl and pin._hl.SetRotation then
						pin._hl:SetRotation(entry.rot or 0)
					end
					pin:Show()
				end
			end
		end
	end

	-- 4d. Who gives the quests of the dungeon picked in the Dungeons list, and the quest whose details are open
	H.placeQuestGiverPins(mapID, cw, ch, pScale, baseLvl)

	-- 5. The travel advice's route
	pcall(H.drawRoute, mapID, cw, ch)
end

-- ---------------------------------------------------------------------------------------------
-- Integrated Bottom-Center Zone Info Bar (Quest Level + Fishing + Quest Count + Exploration %!)
-- Bolted flush underneath GetCanvasContainer() — fixed integral part of WorldMapFrame, always centered!

local function formatZoneInfoLine(mapID, includeName)
	local info = Core.getZoneInfo(mapID)
	local analysis = Core.getZoneAnalysis(mapID)
	local qSum = nil
	if ns.db.showQuestCounts then
		qSum = Core.getZoneQuestCounts and Core.getZoneQuestCounts(mapID) or nil
	end
	local minL, maxL = Core.getZoneLevels(mapID)
	local parts = {}

	if includeName then
		parts[#parts + 1] = rgbHex(C_TITLE[1], C_TITLE[2], C_TITLE[3]) .. T(Core.getMapName(mapID)) .. "|r"
	end

	if ns.db.showZoneLevels and minL and maxL then
		local r, g, b = Explore.levelColor(minL, maxL, Core.getPlayerLevel())
		local lv = (minL == maxL) and tostring(minL) or (minL .. "-" .. maxL)
		parts[#parts + 1] = string.format("%s %sLv %s|r", LEVEL_ICON_TAG, rgbHex(r, g, b), lv)
	end

	if ns.db.showFishing and info and info.fishMin then
		local skill = Core.getPlayerFishingSkill()
		local r, g, b = Explore.fishingColor(info.fishMin, info.fishMax, skill)
		local fStr = info.fishMax
			and string.format("%s %s%d (%d)|r", FISH_ICON_TAG, rgbHex(r, g, b), info.fishMin, info.fishMax)
			or string.format("%s %s%d|r", FISH_ICON_TAG, rgbHex(r, g, b), info.fishMin)
		parts[#parts + 1] = fStr
	end

	if qSum then
		local r, g, b = Explore.questProgressColor(qSum.completed, qSum.total)
		parts[#parts + 1] = string.format("%s %s%d/%d|r", QUEST_ICON_TAG, rgbHex(r, g, b), qSum.completed, qSum.total)
	end

	local discPart = nil
	if ns.db.showZoneProgress and analysis then
		local pinsOn = ns.db.showDiscovery ~= false
		local hex = (not pinsOn) and "|cff8c8276" or ((analysis.remaining == 0) and "|cff47e66b" or "|cffffd140")
		discPart = string.format("%s %s%d/%d (%d%%)|r", H.getDiscoveryIconTag(15, not pinsOn), hex, analysis.explored, analysis.total, analysis.percent)
		parts[#parts + 1] = discPart
	end

	if #parts == 0 then return nil, nil end
	return table.concat(parts, "  |cff7f6b4e|||r  "), discPart
end

-- The passes and tunnels of this map as a part of the plaque: their picture and number, dimmed while the pins are hidden
function H.getPassBarText(mapID)
	local n = 0
	for _, entry in ipairs((ns.HIDDEN_PASSES_BY_MAP and ns.HIDDEN_PASSES_BY_MAP[mapID]) or {}) do
		if entry.pass and (ns.isForever or not entry.pass.foreverOnly) then n = n + 1 end
	end
	if n == 0 then return nil, 0 end
	local on, icon = ns.db.showHiddenPasses, ""
	for _, a in ipairs(ns.PASS_ART.tunnel) do
		if atlasExists(a[1]) then
			icon = "|A:" .. a[1] .. ":14:14:0:0" .. (on and "" or ":118:112:106") .. "|a "
			break
		end
	end
	return icon .. (on and "|cffffd140" or "|cff8c8276") .. n .. "|r", n
end

-- Lays a switch of the plaque over its part of the text, which stands at the text's left or right end
function H.placeBarSegment(bar, btn, text, side, minWidth)
	if not text then btn:Hide() return end
	bar._measure:SetText(text)
	local w = bar._measure.GetStringWidth and num(bar._measure:GetStringWidth())
	btn:ClearAllPoints()
	btn:SetPoint(side, bar._text, side, side == "LEFT" and -4 or 4, 0)
	btn:SetSize(math.max(minWidth, ((w and w > 20) and w or minWidth) + 10), 22)
	btn:Show()
end

local function updateZoneInfoBar(overrideMapID, isContinentHover)
	local bar = W.zoneBar
	if not bar or not ns.db then return end
	if not ns.db.showZoneInfoBar then
		bar:Hide()
		return
	end

	local mapID = overrideMapID or (WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
	if not mapID then
		bar:Hide()
		return
	end

	bar._targetMapID = mapID
	local line, discText, discSide = nil, nil, "RIGHT"

	if not isContinentHover and ns.CONTINENT_MAPS[mapID] then
		local summary = Core.getWorldSummary()
		if summary then
			local pinsOn = ns.db.showDiscovery ~= false
			local numHex = pinsOn and "|cffffd140" or "|cff8c8276"
			discText = string.format(
				"%s %sAzeroth:|r %s%d/%d (%d%%)|r",
				H.getDiscoveryIconTag(15, not pinsOn), rgbHex(C_TITLE[1], C_TITLE[2], C_TITLE[3]),
				numHex, summary.explored, summary.total, summary.percent
			)
			discSide = "LEFT"
			line = string.format(
				"%s  |cff7f6b4e|||r  |cffedd9ad%d/%d %s|r",
				discText, summary.doneZones, summary.totalZones, T(L("bölge", "zones"))
			)
		end
	else
		line, discText = formatZoneInfoLine(mapID, isContinentHover)
	end

	-- The passes stand at the end the discovery part is not at, so each of the two switches has an edge to hold on to
	local passText = not isContinentHover and H.getPassBarText(mapID) or nil
	local passSide = discSide == "LEFT" and "RIGHT" or "LEFT"
	if passText then
		local first, last = passText, line
		if passSide == "RIGHT" then first, last = line, passText end
		line = (first and last) and (first .. "  |cff7f6b4e|||r  " .. last) or passText
	end

	if not line then
		bar:Hide()
		return
	end

	bar._text:SetText(line)
	local tw = (bar._text.GetStringWidth and num(bar._text:GetStringWidth())) or 220
	bar:SetWidth(math.max(168, math.min(560, tw + 64)))
	H.placeBarSegment(bar, bar._discBtn, discText, discSide, 54)
	H.placeBarSegment(bar, bar._passBtn, passText, passSide, 26)
	bar:Show()
end

function H.placeCoordsBar()
	local bar = W.coordsBar
	if not bar then return end
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOM", getCanvasContainer(), "BOTTOM", 0, S.coordsBarY or 6)
end

local function positionZoneInfoBar()
	local bar = W.zoneBar
	if not bar or not WorldMapFrame then return end
	local host = getCanvasContainer()
	if not host then return end
	local sc = (ns.db and num(ns.db.infoBarScale)) or 1.0
	if sc < 0.70 then sc = 0.70 elseif sc > 1.40 then sc = 1.40 end
	-- Fixed window bezel component: clear any legacy dragged offset so it ALWAYS stays centered on the map
	if ns.db and ns.db.infoBarOffset ~= nil then
		ns.db.infoBarOffset = nil
	end
	bar:SetScale(sc)
	bar:ClearAllPoints()
	local isMax = WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
	local dockBelow = true
	if isMax then
		-- Big/maximized map: dock flush under the bottom bezel when there is screen room below;
		-- if the maximized map fills the screen vertically (e.g. Classic Era fullscreen or high UI scale),
		-- tuck cleanly inside the bottom-center edge so it never clips off-screen.
		local hBottom = host.GetBottom and num(host:GetBottom())
		if hBottom then
			local hScale = (host.GetEffectiveScale and num(host:GetEffectiveScale())) or 1
			local wfScale = (WorldMapFrame.GetEffectiveScale and num(WorldMapFrame:GetEffectiveScale())) or hScale
			if hScale <= 0 then hScale = 1 end
			if wfScale <= 0 then wfScale = hScale end
			dockBelow = (hBottom * hScale) >= ((28 * sc + 6) * wfScale)
		else
			dockBelow = false
		end
	end
	if dockBelow then
		-- Dock flush underneath the bottom bronze bezel, always horizontally centered on the map canvas
		bar:SetPoint("TOP", host, "BOTTOM", 0, -3 / sc)
	else
		-- Fullscreen maximized fallback: flush bottom-center inside the map canvas
		bar:SetPoint("BOTTOM", host, "BOTTOM", 0, 2 / sc)
	end
	-- The coordinates bar (Classic Era) stands at the same edge: it makes room for this one
	S.coordsBarY = (not dockBelow and ns.db and ns.db.showZoneInfoBar) and (2 + 28 * sc + 4) or 6
	H.placeCoordsBar()
end

function H.runZoneBarPosition()
	S.zoneBarPosPending = false
	pcall(positionZoneInfoBar)
end

function H.scheduleZoneBarPosition()
	positionZoneInfoBar()
	if S.zoneBarPosPending then return end
	if C_Timer and C_Timer.After then
		S.zoneBarPosPending = true
		C_Timer.After(0, H.runZoneBarPosition)
	end
end

function UI.resetInfoBarPosition()
	positionZoneInfoBar()
end

local function buildZoneInfoBar()
	if W.zoneBar or not WorldMapFrame then return end
	-- Parent to WorldMapFrame (not ScrollContainer) so docking underneath the bottom bezel is never clipped!
	-- Fixed window piece: never movable/draggable.
	local bar = CreateFrame("Button", "NavigatorForeverZoneInfoBar", WorldMapFrame)
	bar:SetSize(280, 28)
	bar:SetFrameStrata("HIGH")
	bar:SetFrameLevel(3010)
	if bar.SetClampedToScreen then bar:SetClampedToScreen(true) end
	bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local capW = 36
	local capL = bar:CreateTexture(nil, "BACKGROUND")
	capL:SetSize(capW, 28)
	capL:SetPoint("LEFT", bar, "LEFT", 0, 0)
	capL:SetTexture(ns.INFO_BAR_TEX)
	capL:SetTexCoord(0, 0.21, 0, 1)

	local capR = bar:CreateTexture(nil, "BACKGROUND")
	capR:SetSize(capW, 28)
	capR:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	capR:SetTexture(ns.INFO_BAR_TEX)
	capR:SetTexCoord(0.79, 1, 0, 1)

	local mid = bar:CreateTexture(nil, "BACKGROUND")
	mid:SetPoint("TOPLEFT", capL, "TOPRIGHT", 0, 0)
	mid:SetPoint("BOTTOMRIGHT", capR, "BOTTOMLEFT", 0, 0)
	mid:SetTexture(ns.INFO_BAR_TEX)
	mid:SetTexCoord(0.21, 0.79, 0, 1)
	bar._slices = { capL, mid, capR }

	local function tintBar(r, g, b)
		for i = 1, 3 do bar._slices[i]:SetVertexColor(r, g, b, 1) end
	end

	local fs = makeText(bar, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	fs:SetPoint("CENTER", 0, 0)
	bar._text = fs

	local measure = makeText(bar, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	measure:Hide()
	bar._measure = measure

	local function getBarTipAnchor()
		return "ANCHOR_TOP"
	end

	-- A part of the plaque's text that is a switch: left-click shows or hides one kind of pins (ns.db[key])
	local function makeSegment(key, showTip)
		local seg = CreateFrame("Button", nil, bar)
		seg:SetFrameLevel((bar:GetFrameLevel() or 3010) + 4)
		seg:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		seg:Hide()
		local hl = seg:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints(seg)
		hl:SetTexture(WHITE)
		hl:SetVertexColor(1.0, 0.85, 0.42, 0.14)
		local under = seg:CreateTexture(nil, "HIGHLIGHT")
		under:SetPoint("BOTTOMLEFT", 2, 1)
		under:SetPoint("BOTTOMRIGHT", -2, 1)
		under:SetHeight(1)
		under:SetTexture(WHITE)
		under:SetVertexColor(C_TITLE[1], C_TITLE[2], C_TITLE[3], 0.85)
		seg:SetScript("OnMouseDown", function() tintBar(0.86, 0.82, 0.78) end)
		seg:SetScript("OnMouseUp", function() tintBar(1, 1, 1) end)
		seg:SetScript("OnClick", function(self, btn)
			if not ns.db or btn ~= "LeftButton" then return end
			ns.db[key] = not (ns.db[key] ~= false)
			UI.refreshAll()
			if not self.IsMouseOver or self:IsMouseOver() then
				showTip(self)
			end
		end)
		seg:SetScript("OnEnter", function(self)
			tintBar(1.16, 1.10, 0.98)
			showTip(self)
		end)
		seg:SetScript("OnLeave", function()
			tintBar(1, 1, 1)
			if GameTooltip then GameTooltip:Hide() end
		end)
		return seg
	end

	local function showDiscTooltip(owner)
		if not GameTooltip then return end
		local mapID = bar._targetMapID or (WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
		local pinsOn = ns.db and ns.db.showDiscovery ~= false
		GameTooltip:SetOwner(owner, getBarTipAnchor())
		GameTooltip:ClearLines()
		if pinsOn then
			GameTooltip:AddLine(T(L("Keşif Noktaları: AÇIK", "Discovery Points: SHOWN")), GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
		else
			GameTooltip:AddLine(T(L("Keşif Noktaları: GİZLİ", "Discovery Points: HIDDEN")), 0.72, 0.68, 0.62)
		end
		local analysis = mapID and Core.getZoneAnalysis(mapID) or nil
		if analysis then
			local r, g, b = (analysis.remaining == 0) and GREEN_RGB[1] or CYAN_RGB[1],
				(analysis.remaining == 0) and GREEN_RGB[2] or CYAN_RGB[2],
				(analysis.remaining == 0) and GREEN_RGB[3] or CYAN_RGB[3]
			GameTooltip:AddLine(T(string.format(
				L("%s: %d/%d (%%%d) - %d kaldı", "%s: %d/%d (%d%%) - %d left"),
				Core.getMapName(mapID), analysis.explored, analysis.total, analysis.percent, analysis.remaining
			)), r, g, b)
		else
			local summary = Core.getWorldSummary()
			if summary then
				GameTooltip:AddLine(T(string.format(
					L("Azeroth: %d/%d (%%%d) | %d/%d bölge", "Azeroth: %d/%d (%d%%) | %d/%d zones"),
					summary.explored, summary.total, summary.percent, summary.doneZones, summary.totalZones
				)), C_PARCH[1], C_PARCH[2], C_PARCH[3])
			end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(T(L("Sol tık: Keşif noktalarını aç / gizle", "Left-click: Toggle discovery points")), 0.78, 0.94, 0.78)
		GameTooltip:Show()
	end

	local function showPassTooltip(owner)
		if not GameTooltip then return end
		GameTooltip:SetOwner(owner, getBarTipAnchor())
		GameTooltip:ClearLines()
		if ns.db.showHiddenPasses then
			GameTooltip:AddLine(T(L("Geçitler ve Tüneller: AÇIK", "Passes and Tunnels: SHOWN")), GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
		else
			GameTooltip:AddLine(T(L("Geçitler ve Tüneller: GİZLİ", "Passes and Tunnels: HIDDEN")), 0.72, 0.68, 0.62)
		end
		local _, n = H.getPassBarText(bar._targetMapID)
		GameTooltip:AddLine(T(string.format(L("Bu haritada: %d", "On this map: %d"), n)), C_PARCH[1], C_PARCH[2], C_PARCH[3])
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(T(L("Sol tık: Harita ve Minimap'te aç / gizle", "Left-click: Show or hide them on the map and the Minimap")), 0.78, 0.94, 0.78)
		GameTooltip:Show()
	end

	bar._discBtn = makeSegment("showDiscovery", showDiscTooltip)
	bar._passBtn = makeSegment("showHiddenPasses", showPassTooltip)

	bar:SetScript("OnMouseDown", function() tintBar(0.86, 0.82, 0.78) end)
	bar:SetScript("OnMouseUp", function() tintBar(1, 1, 1) end)
	bar:SetScript("OnClick", function(_, btn)
		if btn ~= "LeftButton" then return end
		if IsShiftKeyDown and IsShiftKeyDown() then
			Core.guideNearest()
		else
			UI.openMenu()
		end
	end)

	bar:SetScript("OnEnter", function(self)
		tintBar(1.16, 1.10, 0.98)
		if not GameTooltip then return end
		local mapID = self._targetMapID or (WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
		if not mapID then return end
		local info = Core.getZoneInfo(mapID)
		local analysis = Core.getZoneAnalysis(mapID)
		local qSum = Core.getZoneQuestCounts and Core.getZoneQuestCounts(mapID) or nil
		local minL, maxL = Core.getZoneLevels(mapID)

		GameTooltip:SetOwner(self, getBarTipAnchor())
		GameTooltip:ClearLines()
		GameTooltip:AddLine(T(Core.getMapName(mapID)), C_TITLE[1], C_TITLE[2], C_TITLE[3])

		if minL and maxL then
			local r, g, b = Explore.levelColor(minL, maxL, Core.getPlayerLevel())
			local lv = (minL == maxL) and tostring(minL) or (minL .. "-" .. maxL)
			GameTooltip:AddLine(T(L("Görev Seviyesi: ", "Quest Level: ")) .. lv, r, g, b)
			if info and (info.aLvl or info.hLvl) then
				local parts = {}
				if info.aLvl then parts[#parts + 1] = string.format("Alliance %d-%d", info.aLvl[1], info.aLvl[2]) end
				if info.hLvl then parts[#parts + 1] = string.format("Horde %d-%d", info.hLvl[1], info.hLvl[2]) end
				GameTooltip:AddLine("  " .. table.concat(parts, " | "), C_MUTED[1], C_MUTED[2], C_MUTED[3])
			end
		end

		if info and info.fishMin then
			local skill = Core.getPlayerFishingSkill()
			local r, g, b = Explore.fishingColor(info.fishMin, info.fishMax, skill)
			local skillNote = skill and string.format(L(" (Sen: %d)", " (Yours: %d)"), skill) or ""
			GameTooltip:AddLine(T(string.format(
				L("Balıkçılık: Min %d | Kaçırmadan %d%s", "Fishing: Min %d | 100%% Catch %d%s"),
				info.fishMin, info.fishMax or info.fishMin, skillNote
			)), r, g, b)
			if info.fishSub then
				for i = 1, #info.fishSub do
					local sub = info.fishSub[i]
					local sr, sg, sb = Explore.fishingColor(sub[2], sub[3], skill)
					GameTooltip:AddLine(T(string.format("  %s: %d (%d)", sub[1], sub[2], sub[3])), sr, sg, sb)
				end
			end
		elseif info then
			GameTooltip:AddLine(T(L("Balıkçılık: Bu bölgede balık tutulacak su yok", "Fishing: No fishable water in this zone")), C_MUTED[1], C_MUTED[2], C_MUTED[3])
		end

		if qSum then
			local r, g, b = Explore.questProgressColor(qSum.completed, qSum.total)
			GameTooltip:AddLine(T(string.format(
				L("Görevler: %d/%d (%%%d) - %d alınabilir, %d aktif, %d ön görev", "Quests: %d/%d (%d%%) - %d available, %d active, %d chain"),
				qSum.completed, qSum.total, qSum.percent, qSum.available, qSum.active, qSum.locked
			)), r, g, b)
		end

		if analysis then
			local r, g, b = (analysis.remaining == 0) and GREEN_RGB[1] or CYAN_RGB[1],
				(analysis.remaining == 0) and GREEN_RGB[2] or CYAN_RGB[2],
				(analysis.remaining == 0) and GREEN_RGB[3] or CYAN_RGB[3]
			GameTooltip:AddLine(T(string.format(
				L("Keşif: %d/%d (%%%d) - %d kaldı", "Explored: %d/%d (%d%%) - %d left"),
				analysis.explored, analysis.total, analysis.percent, analysis.remaining
			)), r, g, b)
		end

		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(T(L("Sol tık: Menü | Shift+Tık: En yakın", "Left-click: Menu | Shift-click: Nearest")), 0.65, 0.75, 0.85)
		if analysis or ns.CONTINENT_MAPS[mapID] then
			GameTooltip:AddLine(T(L("Keşif simgesi: Sol tık Aç / Gizle", "Discovery icon: Left-click Toggle")), 0.78, 0.90, 0.78)
		end
		GameTooltip:Show()
	end)
	bar:SetScript("OnLeave", function(self)
		if self._slices then
			for i = 1, 3 do self._slices[i]:SetVertexColor(1, 1, 1, 1) end
		end
		if GameTooltip then GameTooltip:Hide() end
	end)

	-- Zero-collision Continent hover tracker: updates the same TOPRIGHT pill with hovered zone's info!
	local acc = 0
	local watcher = CreateFrame("Frame", nil, WorldMapFrame)
	local function tickContinentHover()
		if not ns.db or not ns.db.showContinentBadges then return end
		local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
		if not mapID or ns.isSecret(mapID) or not ns.CONTINENT_MAPS[mapID] then
			S.hoverZoneID = nil
			return
		end
		local cx, cy = nil, nil
		if WorldMapFrame.GetNormalizedCursorPosition then
			local ok, nx, ny = pcall(WorldMapFrame.GetNormalizedCursorPosition, WorldMapFrame)
			if ok then cx, cy = num(nx), num(ny) end
		end
		if not cx or not cy or cx < 0 or cx > 1 or cy < 0 or cy > 1 then
			if S.hoverZoneID ~= nil then
				S.hoverZoneID = nil
				updateZoneInfoBar(mapID, false)
			end
			return
		end
		local hoveredID = nil
		if C_Map and C_Map.GetMapInfoAtPosition then
			local ok, hit = pcall(C_Map.GetMapInfoAtPosition, mapID, cx, cy)
			local hid = (ok and hit and hit.mapID and not ns.isSecret(hit.mapID)) and hit.mapID or nil
			if hid and hid ~= mapID then
				hoveredID = hid
			end
		end
		if hoveredID ~= S.hoverZoneID then
			S.hoverZoneID = hoveredID
			if hoveredID then
				updateZoneInfoBar(hoveredID, true)
			else
				updateZoneInfoBar(mapID, false)
			end
		end
	end
	watcher:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + (elapsed or 0)
		if acc < 0.08 then return end
		acc = 0
		pcall(tickContinentHover)
	end)

	W.zoneBar = bar
	positionZoneInfoBar()
end

-- ---------------------------------------------------------------------------------------------
-- Native Blizzard QuestLog-Grade Right-Docked Panel (reuses QuestMapFrame's exact WoW Forever
-- atlases & templates: SearchBoxTemplate, QuestLog-main-background, questlog-frame,
-- questlog-frame-filigree, QuestLog-frame-devider, MinimalScrollBar, questlog-quest-glow-yellow!)

local function hasQuestLogArt()
	return atlasExists("QuestLog-main-background") and atlasExists("questlog-frame")
end

local function setCamelotButtonText(btn, text)
	local s = T(text)
	if btn._label and btn._label.SetText then
		btn._label:SetText(s)
	elseif btn.SetText then
		btn:SetText(s)
	end
end

-- Sculpted Blizzard QuestLog bronze divider hairline (fallback to muted bronze 1px on Classic Era)
local function makeQuestLogDivider(parent, yOff)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, yOff)
	line:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, yOff)
	if atlasExists("QuestLog-frame-devider") and setAtlas(line, "QuestLog-frame-devider", false) then
		line:SetHeight(4)
		line:SetAlpha(0.92)
	else
		line:SetHeight(1)
		line:SetTexture(WHITE)
		line:SetVertexColor(C_BRONZE2[1], C_BRONZE2[2], C_BRONZE2[3], 0.58)
	end
	return line
end

-- Borderless native Blizzard header/tab link with questlog-header-glow-yellow active highlight
local function makeNativeTextTab(parent, text, fontSize, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(22)
	local glow = b:CreateTexture(nil, "BACKGROUND")
	glow:SetPoint("BOTTOMLEFT", -2, -2)
	glow:SetPoint("BOTTOMRIGHT", 2, -2)
	glow:SetHeight(14)
	if atlasExists("questlog-header-glow-yellow") and setAtlas(glow, "questlog-header-glow-yellow", false) then
		glow:SetBlendMode("ADD")
		glow:SetAlpha(0.75)
	else
		glow:SetHeight(2)
		glow:SetTexture(WHITE)
		glow:SetVertexColor(C_TITLE[1], C_TITLE[2], C_TITLE[3], 0.90)
	end
	glow:Hide()
	b._glow = glow

	local fs = makeText(b, fontSize or 11, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
	fs:SetPoint("CENTER", 0, 1)
	fs:SetText(T(text))
	b._label = fs

	b:SetScript("OnEnter", function(self)
		if not self._active then self._label:SetTextColor(1, 0.96, 0.84) end
	end)
	b:SetScript("OnLeave", function(self)
		if self._active then
			self._label:SetTextColor(self._activeR or C_TITLE[1], self._activeG or C_TITLE[2], self._activeB or C_TITLE[3])
		else
			self._label:SetTextColor(0.68, 0.62, 0.54)
		end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

local function styleNativeTextTab(btn, active, rgb)
	if not btn then return end
	btn._active = active and true or false
	local c = rgb or C_TITLE
	btn._activeR, btn._activeG, btn._activeB = c[1], c[2], c[3]
	if btn._label then
		if active then
			btn._label:SetTextColor(c[1], c[2], c[3])
		else
			btn._label:SetTextColor(0.68, 0.62, 0.54)
		end
	end
	if btn._glow then
		btn._glow:SetShown(active)
	end
end

-- The room a text needs on one line; 0 when the game does not tell
function H.textWidth(fs)
	local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	return (type(w) == "number" and not ns.isSecret(w)) and w or 0
end

function H.setTextSize(fs, size)
	if fs._size == size then return end
	fs._size = size
	fs:SetFont(H.getUiFont(), size, "")
	for i = #Pools.texts, 1, -1 do
		if Pools.texts[i].fs == fs then
			Pools.texts[i].size = size
			break
		end
	end
end

-- Shares a row of text tabs out by what each one says, so a long count gets the room a short word leaves. Should even
-- that be too tight, the letters get a point smaller.
function H.fitTextTabs(host, tabs)
	local room = num(host:GetWidth()) or 0
	if room < 200 or room > 400 then room = 301 end
	room = room - 2 * (#tabs - 1)
	local widths, pad
	for size = 10, 9, -1 do
		local sum = 0
		widths = {}
		for i, b in ipairs(tabs) do
			H.setTextSize(b._label, size)
			widths[i] = H.textWidth(b._label)
			if widths[i] <= 0 then return end
			sum = sum + widths[i]
		end
		pad = (room - sum) / #tabs
		if pad >= 5 then break end
	end
	for i, b in ipairs(tabs) do b:SetWidth(widths[i] + pad) end
end

-- Attach Blizzard's real MinimalScrollBar to a ScrollFrame (graceful wheel-only fallback on Classic Era)
local function attachNativeScrollBar(scroll, host)
	local bar = nil
	if hasQuestLogArt() then
		local ok, sb = pcall(CreateFrame, "EventFrame", nil, host, "MinimalScrollBar")
		if ok and sb and sb.RegisterCallback then
			bar = sb
			bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 4)
			bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, -4)
		end
	end

	local syncing = false
	local function syncScrollBar()
		local range = (scroll.GetVerticalScrollRange and num(scroll:GetVerticalScrollRange())) or 0
		local viewH = (scroll.GetHeight and num(scroll:GetHeight())) or 340
		if viewH > 600 or viewH < 40 then viewH = 340 end
		if not bar then return end
		if range <= 1 then
			bar:Hide()
			return
		end
		bar:Show()
		syncing = true
		local vis = math.max(0.08, math.min(1, viewH / (viewH + range)))
		local cur = (scroll.GetVerticalScroll and num(scroll:GetVerticalScroll())) or 0
		local pos = math.max(0, math.min(1, cur / range))
		if bar.SetVisibleExtentPercentage then bar:SetVisibleExtentPercentage(vis) end
		if bar.SetPanExtentPercentage then bar:SetPanExtentPercentage(math.max(0.05, vis * 0.25)) end
		if bar.SetScrollPercentage then bar:SetScrollPercentage(pos, true) end
		syncing = false
	end

	if bar and bar.RegisterCallback then
		bar:RegisterCallback("OnScroll", function(_, pos)
			if syncing then return end
			local range = (scroll.GetVerticalScrollRange and num(scroll:GetVerticalScrollRange())) or 0
			if scroll.SetVerticalScroll then
				scroll:SetVerticalScroll(math.max(0, math.min(range, (pos or 0) * range)))
			end
		end, bar)
	end

	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = (self.GetVerticalScrollRange and num(self:GetVerticalScrollRange())) or 0
		if range <= 0 then return end
		local cur = (self.GetVerticalScroll and num(self:GetVerticalScroll())) or 0
		local nextPos = math.max(0, math.min(range, cur - (delta or 0) * 44))
		if self.SetVerticalScroll then self:SetVerticalScroll(nextPos) end
		syncScrollBar()
	end)
	if scroll.HookScript then
		scroll:HookScript("OnVerticalScroll", syncScrollBar)
		scroll:HookScript("OnScrollRangeChanged", syncScrollBar)
		scroll:HookScript("OnSizeChanged", syncScrollBar)
	end
	return bar, syncScrollBar
end

local function formatQuestSubtitle(q)
	if not q then return nil end
	local parts = {}
	if q.specialCat then
		if not q.onMap and q.targetZonesText and q.targetZonesText ~= "" then
			parts[#parts + 1] = "|cff66c8ff" .. T(q.targetZonesText) .. "|r"
		elseif q.onMap and q.status == "active" then
			parts[#parts + 1] = "|cff5ce68a" .. T(L("Bu bölgede", "Here")) .. "|r"
		end
	elseif q.contDungeon and q.targetZonesText and q.targetZonesText ~= "" then
		parts[#parts + 1] = "|cff66c8ff" .. T(q.targetZonesText) .. "|r"
	elseif q.fromZone and q.fromZone ~= "" then
		parts[#parts + 1] = "|cff66c8ff" .. T(q.fromZone) .. "|r"
	end
	if q.status == "locked" and q.preHintName then
		local pl = (q.preHintLvl and q.preHintLvl > 0) and ("[" .. tostring(q.preHintLvl) .. "] ") or ""
		parts[#parts + 1] = "|cffcbb998" .. T(L("Ön görev: ", "Requires: ") .. pl .. q.preHintName) .. "|r"
	else
		if q.isChainStart then
			parts[#parts + 1] = "|cffffd866" .. T(L("Zincir başlangıcı", "Chain starter")) .. "|r"
		elseif q.hasPre and q.preHintName then
			parts[#parts + 1] = "|cffc8beaa" .. T(L("Zincir: ", "Chain: ") .. q.preHintName) .. "|r"
		end
		if q.xp and q.xp > 0 then
			parts[#parts + 1] = string.format("|cffb49cff%d XP|r", q.xp)
		end
		if q.money and q.money > 0 then
			local mStr = Core.formatMoney(q.money, true)
			if mStr then parts[#parts + 1] = mStr end
		end
		if q.repText and q.repText ~= "" then
			local shortRep = q.repText:match("^[^,]+") or q.repText
			parts[#parts + 1] = "|cff7cb4ff" .. T(shortRep) .. "|r"
		end
	end
	if #parts == 0 then return nil end
	return " - " .. table.concat(parts, "  |cff776b5e|||r  ")
end

-- A pre-quest in the Dungeons list stands a little to the right, under the quest it leads to
function H.indentRow(row, it)
	if it.kind == "categoryHeader" then return end
	local x = it.indent or 0
	row._icon:ClearAllPoints()
	row._icon:SetPoint("TOPLEFT", 4 + x, -5)
	if row._focusBtn then
		row._focusBtn:ClearAllPoints()
		row._focusBtn:SetPoint("TOPLEFT", 2 + x, -3)
	end
end

-- Style/reset Blizzard Quest Log style collapsible header bar chrome on a pooled list row
function H.applyCategoryChrome(row, show, hasHere, expanded, hovered)
	if not row then return end
	if row._focusBtn then row._focusBtn:Hide() end
	if row._focusEdge then row._focusEdge:Hide() end
	if row._icon then row._icon:Show() end
	if row._catTick then row._catTick:Hide() end
	if not show then
		if row._catBg then row._catBg:Hide() end
		if row._catEdges then
			for i = 1, #row._catEdges do row._catEdges[i]:Hide() end
		end
		if row._catToggle then row._catToggle:Hide() end
		if row._right then
			row._right:ClearAllPoints()
			row._right:SetPoint("TOPRIGHT", -4, -6)
			row._right:Show()
		end
		if row._icon then
			row._icon:ClearAllPoints()
			row._icon:SetSize(15, 15)
			row._icon:SetPoint("TOPLEFT", 4, -5)
		end
		if row._name and row._icon and row._right then
			row._name:ClearAllPoints()
			row._name:SetPoint("TOPLEFT", row._icon, "TOPRIGHT", 6, -1)
			row._name:SetPoint("RIGHT", row._right, "LEFT", -6, 0)
		end
		return
	end

	if row._hl then row._hl:Hide() end
	if row._right then row._right:Hide() end
	if row._icon then
		row._icon:ClearAllPoints()
		row._icon:SetSize(14, 14)
		row._icon:SetPoint("LEFT", row, "LEFT", 9, 0)
	end
	if row._name and row._icon and row._catToggle then
		row._name:ClearAllPoints()
		row._name:SetPoint("LEFT", row._icon, "RIGHT", 6, 0)
		row._name:SetPoint("RIGHT", row._catToggle, "LEFT", -6, 0)
	end

	local bgR, bgG, bgB, bgA
	local edR, edG, edB, edA
	local nmR, nmG, nmB
	local tgR, tgG, tgB
	if hasHere then
		if hovered then
			bgR, bgG, bgB, bgA = 0.17, 0.13, 0.09, 0.96
			edR, edG, edB, edA = 0.82, 0.64, 0.32, 0.98
			nmR, nmG, nmB = 1.00, 1.00, 1.00
			tgR, tgG, tgB = 1.00, 0.96, 0.28
		else
			bgR, bgG, bgB, bgA = 0.11, 0.08, 0.06, 0.92
			edR, edG, edB, edA = 0.52, 0.40, 0.24, 0.85
			nmR, nmG, nmB = 0.98, 0.94, 0.84
			tgR, tgG, tgB = 1.00, 0.88, 0.12
		end
	else
		if hovered then
			bgR, bgG, bgB, bgA = 0.14, 0.11, 0.08, 0.94
			edR, edG, edB, edA = 0.68, 0.53, 0.28, 0.95
			nmR, nmG, nmB = 0.96, 0.94, 0.88
			tgR, tgG, tgB = 1.00, 0.88, 0.15
		else
			bgR, bgG, bgB, bgA = 0.07, 0.06, 0.05, 0.88
			edR, edG, edB, edA = 0.32, 0.26, 0.19, 0.72
			nmR, nmG, nmB = 0.62, 0.60, 0.56
			tgR, tgG, tgB = 0.88, 0.60, 0.08
		end
	end

	if row._catBg then
		row._catBg:SetVertexColor(bgR, bgG, bgB, bgA)
		row._catBg:Show()
	end
	if row._catEdges then
		for i = 1, #row._catEdges do
			row._catEdges[i]:SetVertexColor(edR, edG, edB, edA)
			row._catEdges[i]:Show()
		end
	end
	if row._name then row._name:SetTextColor(nmR, nmG, nmB) end
	if row._catToggle then
		row._catToggle:SetText(expanded and "-" or "+")
		row._catToggle:SetTextColor(tgR, tgG, tgB)
		row._catToggle:Show()
		local it = row._item
		if it and it.pickKey then
			-- A dungeon of the Dungeons list: name, quests left, toggle; a tick in the toggle's place when none is left
			row._catToggle:SetShown(not it.allDone)
			if it.allDone then
				if not row._catTick then
					row._catTick = row:CreateTexture(nil, "ARTWORK")
					row._catTick:SetSize(14, 14)
					row._catTick:SetPoint("CENTER", row._catToggle, "CENTER", 0, 0)
					row._catTick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
				end
				row._catTick:Show()
			end
			row._right:ClearAllPoints()
			row._right:SetPoint("RIGHT", row._catToggle, "LEFT", 1, 0)
			row._right:SetWidth(it.right ~= "" and math.ceil(H.textWidth(row._right)) + 1 or 1)
			row._right:SetTextColor(nmR, nmG, nmB)
			row._right:Show()
			row._name:SetPoint("RIGHT", row._right, "LEFT", -4, 0)
		end
	end
end

local updateMenuContent
local openInPanelQuestDetail
local closeInPanelQuestDetail

-- Pooled native Blizzard QuestLog row button (1-line or 2-line, real questlog-quest-glow-yellow hover!)
-- Counts the timed quests' tags down while the panel is open; a timer that ran out refreshes the list once
function H.tickQuestTimers(_, elapsed)
	H.timerAcc = (H.timerAcc or 0) + (elapsed or 0)
	if H.timerAcc < 0.5 then return end
	H.timerAcc = 0
	local expired = false
	for i = 1, #Pools.listRows do
		local row = Pools.listRows[i]
		local it = row and row:IsShown() and row._item
		if it and it.timerQid then
			local secs = Core.getQuestTimeLeft(it.timerQid)
			if secs then
				H.setQuestTimerTag(row, it, secs)
				if H.tipTimerLine and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(row) then
					local fs = _G["GameTooltipTextLeft" .. H.tipTimerLine]
					if fs and fs.SetText then
						fs:SetText(T(L("Kalan süre: ", "Time left: ") .. H.formatQuestTimerWords(secs)))
					end
				end
			else
				it.timerQid = nil
				expired = true
			end
		end
	end
	if expired then UI.scheduleRefresh() end
end

-- Switches the map to a quest's map, where the list then scrolls to the quest. Refused in combat: no scrolling either.
function H.showMapAtQuest(mapID, questId)
	local before = S.pendingScrollQuestId
	S.pendingScrollQuestId = questId
	if not Core.showMap(mapID) then S.pendingScrollQuestId = before end
end

-- The tooltip of a quest's row: in the panel's lists, and (it.tracked) in the dungeon tracker's window
function H.showQuestTip(self, it)
	local q = it.quest
	local inLog = (it.kind == "focusedQuest") or q.status == "active" or Core.isQuestInLog(q.id)
	local isFocusedRow = inLog and Core.getFocusedQuestID and (Core.getFocusedQuestID() == q.id) or false
	local navLoc = inLog and Core.resolveActiveQuestNavTarget(q.id, q.targetMapID or it.mapID) or nil
	local loc, starterItem = Core.getQuestGiver(q.id, it.mapID)
	local det = Core.getQuestDetails(q.id, it.mapID)
	GameTooltip:SetOwner(self, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -4, 0)
	GameTooltip:ClearLines()
	-- Laid out like the game's own Quest Log tooltip: the quest's name in gold, its objective summary in white,
	-- the objectives as "- 0/5 ..." (grey once done), then our extras, then the click hints in green
	local lastBlank = true
	local function add(text, r, g, b, wrap)
		GameTooltip:AddLine(text, r, g, b, wrap)
		lastBlank = false
	end
	local function gap()
		if not lastBlank then
			GameTooltip:AddLine(" ")
			lastBlank = true
		end
	end
	local GREEN = { 0.10, 1.00, 0.10 }
	local GREY = { 0.50, 0.50, 0.50 }

	add(T(q.name), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	if q.dungeon then
		add(T(L("Zindan: ", "Dungeon: ") .. q.dungeon), 1, 1, 1)
	elseif q.specialCatName then
		add(T(L("Kategori: ", "Category: ") .. q.specialCatName), 0.78, 0.88, 1.0)
	elseif q.fromZone and q.fromZone ~= "" then
		add(T(L("Görev Günlüğü: ", "Quest Log: ") .. q.fromZone), 0.62, 0.85, 1.0)
	end
	H.tipTimerLine = nil
	local timeLeft = it.timerQid and Core.getQuestTimeLeft(it.timerQid)
	if timeLeft then
		add(T(L("Kalan süre: ", "Time left: ") .. H.formatQuestTimerWords(timeLeft)), 0.53, 0.81, 0.98)
		H.tipTimerLine = GameTooltip.NumLines and GameTooltip:NumLines() or nil
	end
	if it.stepFor then
		add(T(string.format(L("Ön görev %d/%d: ", "Pre-quest %d/%d for: "), it.stepNo, it.stepCount) .. it.stepFor), 1.0, 0.85, 0.40)
	end
	if q.status == "locked" and not (q.steps and #q.steps == 0 and (q.needLevel or q.needReputation)) then
		add(T(L("Önce bir ön görev gerekiyor", "Requires a prerequisite quest")), 1.00, 0.13, 0.13)
	end
	if q.needLevel then
		add(T(string.format(L("%d. seviye gerekiyor", "Requires level %d"), q.needLevel)), 1.00, 0.13, 0.13)
	end
	if q.needReputation then
		add(T(L("Daha yüksek itibar gerekiyor", "Requires a higher reputation")), 1.00, 0.13, 0.13)
	end
	gap()

	if inLog and Core.isQuestComplete(q.id) then
		add(T(L("Teslim edilmeye hazır", "Ready for turn-in")), GREEN[1], GREEN[2], GREEN[3])
		gap()
	else
		local objText = Core.getQuestObjectivesText(q.id)
		if objText then
			for _, s in ipairs(objText) do add(T(s), 1, 1, 1, true) end
			gap()
		end
		-- The game's live progress for a quest in the log, with how many are left
		local objs = inLog and Core.getQuestObjectives(q.id) or nil
		if objs and #objs > 0 then
			for _, o in ipairs(objs) do
				local line = "- " .. T(o.text)
				if not o.done and o.have and o.need and o.need > 1 and o.need > o.have then
					line = line .. "  |cffffd100" .. T(string.format(L("(%d kaldı)", "(%d left)"), o.need - o.have)) .. "|r"
				end
				if o.done then
					add(line, GREY[1], GREY[2], GREY[3], true)
				else
					add(line, 1, 1, 1, true)
				end
			end
			gap()
		end
	end

	-- Chain prerequisites & upcoming chain steps
	if q.steps and #q.steps > 0 then
		-- From the Dungeons list: everything that comes first, in the order it is to be done
		add(T(string.format(L("Önce yapılacaklar (%d):", "To be done first (%d):"), #q.steps)), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		for i = 1, math.min(#q.steps, 10) do
			local st = q.steps[i]
			local mark = st.status == "active" and ("|cff5cc8ff" .. T(L("[Aktif]", "[Active]")) .. "|r ")
				or st.status == "available" and "|cffffd140[!]|r " or ""
			local pl = (st.level and st.level > 0) and ("[" .. tostring(st.level) .. "] ") or ""
			add("  " .. i .. ". " .. mark .. T(pl .. st.name), 1, 1, 1)
		end
		if #q.steps > 10 then
			add(T(string.format(L("  ... +%d görev daha", "  ... +%d more quests"), #q.steps - 10)), GREY[1], GREY[2], GREY[3])
		end
	elseif det and det.preQuests and #det.preQuests > 0 then
		local reqHdr = (det.preMode == "all")
			and L("Gerekli Ön Görevler (Hepsi):", "Requires All Pre-Quests:")
			or L("Başlangıç / Ön Görev:", "Prerequisite / Chain Start:")
		add(T(reqHdr), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		for pi = 1, math.min(#det.preQuests, 4) do
			local pq = det.preQuests[pi]
			local mark = pq.done and "|cff47e66b[OK]|r "
				or pq.active and ("|cff5cc8ff" .. T(L("[Aktif]", "[Active]")) .. "|r ")
				or "|cffffd140[!]|r "
			local pl = (pq.level and pq.level > 0) and ("[" .. tostring(pq.level) .. "] ") or ""
			add("  " .. mark .. T(pl .. pq.name), 1, 1, 1)
		end
	end
	if det and det.nextChain and #det.nextChain > 0 then
		add(T(string.format(L("Zincir Devamı (%d görev):", "Next in Chain (%d quests):"), #det.nextChain)), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		for ni = 1, math.min(#det.nextChain, 3) do
			local nq = det.nextChain[ni]
			local nl = (nq.level and nq.level > 0) and ("[" .. tostring(nq.level) .. "] ") or ""
			add("  -> " .. T(nl .. nq.name), 1, 1, 1)
		end
		if #det.nextChain > 3 then
			add(T(string.format(L("  ... +%d görev daha", "  ... +%d more quests"), #det.nextChain - 3)), GREY[1], GREY[2], GREY[3])
		end
	end
	gap()

	-- Rewards: XP, coin, reputation, items
	if det and ((det.xp and det.xp > 0) or (det.money and det.money > 0) or det.repText or (det.items and #det.items > 0)) then
		add(T(L("Ödüller:", "Rewards:")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		local rLine = {}
		if det.xp and det.xp > 0 then rLine[#rLine + 1] = string.format("|cffb49cff%d XP|r", det.xp) end
		if det.money and det.money > 0 then
			local mStr = Core.formatMoney(det.money, true)
			if mStr then rLine[#rLine + 1] = mStr end
		end
		if #rLine > 0 then
			add("  " .. table.concat(rLine, "   "), 1, 1, 1)
		end
		if det.repText and det.repText ~= "" then
			for _, rl in ipairs(H.packList(T(det.repText), 46)) do
				add("  " .. rl, 0.48, 0.72, 1.0)
			end
		end
		if det.items and #det.items > 0 then
			for ii = 1, #det.items do
				local rew = det.items[ii]
				local ic = rew.icon and ("|T" .. tostring(rew.icon) .. ":13:13:0:0|t ") or ""
				local cnt = (rew.count and rew.count > 1) and (" x" .. tostring(rew.count)) or ""
				local chTag = rew.isChoice and (" " .. T(L("(Seçim)", "(Choice)"))) or ""
				add("  " .. ic .. T(rew.name) .. cnt .. chTag, 1, 1, 1)
			end
		end
		gap()
	end

	-- Who gives the quest and where (the chain's first quest for a locked one, or active target/turn-in)
	local hints
	local showLoc = (inLog and navLoc) or loc
	if q.status == "locked" and det and det.chainRoot and det.chainRoot.loc then
		local rl = det.chainRoot.loc
		add(T(L("Zincir Başlangıcı: ", "Chain Starter: ") .. det.chainRoot.name), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		if rl.giverName then
			add(T(L("Görev Veren: ", "Quest Giver: ") .. H.giverName(rl)), 1, 1, 1)
		end
		add(T(L("Konum: ", "Location: ") .. Core.getMapName(rl.mapID) .. " (" .. Explore.formatCoords(rl.nx, rl.ny) .. ")"), 0.80, 0.80, 0.80)
		hints = {
			L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>"),
			L("<Sağ tık: Zincir başlangıcına waypoint>", "<Right-click: Waypoint to chain starter>"),
		}
	elseif showLoc then
		if not inLog and loc and loc.giverName then
			add(T(L("Görev Veren: ", "Quest Giver: ") .. H.giverName(loc)), 1, 1, 1)
		elseif inLog and loc and loc.giverName and (not navLoc or navLoc.mapID == loc.mapID) then
			add(T(L("Görev Veren: ", "Quest Giver: ") .. loc.giverName), 1, 1, 1)
		end
		local where = L("Konum: ", "Location: ") .. Core.getMapName(showLoc.mapID) .. " (" .. Explore.formatCoords(showLoc.nx, showLoc.ny) .. ")"
		local px, py = Core.getPlayerPosOnMap(showLoc.mapID)
		if px and py then
			local ww, wh = Core.getMapWorldSize(showLoc.mapID)
			local yd = Explore.estimateYards(px, py, showLoc.nx, showLoc.ny, ww, wh)
			if yd then
				where = where .. ", ~" .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd"))
			end
		end
		add(T(where), 0.80, 0.80, 0.80)
		if inLog then
			local curWm = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or it.mapID
			local navHint = (showLoc.mapID ~= curWm)
				and L("<Sağ tık: Haritaya git ve 3D ok>", "<Right-click: Go to map & 3D arrow>")
				or L("<Sağ tık: 3D ok ve waypoint>", "<Right-click: 3D arrow & waypoint>")
			local leftHint = (it.kind == "focusedQuest" and q.targetMapID and q.targetMapID ~= it.mapID)
				and L("<Sol tık: Görev bölgesine git>", "<Left-click: Go to quest zone>")
				or L("<Sol tık: Görev Günlüğünde aç>", "<Left-click: Open in Quest Log>")
			hints = { leftHint, navHint }
		else
			hints = {
				L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>"),
				L("<Sağ tık: Görev verene waypoint>", "<Right-click: Waypoint to quest giver>"),
			}
		end
	else
		add(T(starterItem and (L("Bir eşyadan başlıyor: ", "Starts from an item: ") .. starterItem)
			or L("Haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "No static map starter (may start from an item/drop).")), GREY[1], GREY[2], GREY[3], true)
		if inLog then
			hints = { L("<Sol tık: Görev Günlüğünde aç>", "<Left-click: Open in Quest Log>") }
		else
			hints = { L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>") }
		end
	end
	gap()
	if it.tracked then
		hints = {
			L("<Sol tık: 3D ok sıradaki yere götürsün>", "<Left-click: 3D arrow to its next place>"),
			inLog and L("<Sağ tık: Görev Günlüğünde aç>", "<Right-click: Open in Quest Log>")
				or L("<Sağ tık: Haritada aç>", "<Right-click: Open on the map>"),
		}
	end
	if Core.isChatInputOpen() then
		hints[#hints + 1] = L("<Shift+Sol tık: Sohbete bağla>", "<Shift+Left-click: Link to chat>")
	elseif inLog and not it.tracked then
		hints[#hints + 1] = isFocusedRow
			and L("<Shift+Sol tık veya simge: Odaktan çık>", "<Shift+Left-click or icon: Unfocus>")
			or L("<Shift+Sol tık veya simge: Göreve odaklan>", "<Shift+Left-click or icon: Focus quest>")
	end
	if not it.tracked then hints[#hints + 1] = L("<Ctrl+Sağ tık: Görev menüsü>", "<Ctrl+Right-click: Quest menu>") end
	-- Click hints in green, like the game's "<Click to view Quest Details>"
	for _, h in ipairs(hints) do add(T(h), GREEN[1], GREEN[2], GREEN[3]) end
	GameTooltip:Show()
	if it.tracked then H.placeTrackerTip(self) else H.placeRowTip(self) end
end

-- Sets the 3D arrow to where a quest goes on: its objective or turn-in, its giver, or for a locked one the first quest
-- before it. True when there is such a place.
function H.goToQuest(it)
	local inLog = (it.quest.status == "active") or Core.isQuestInLog(it.quest.id)
	local loc, label = nil, it.quest.name
	if inLog then
		local nav = Core.resolveActiveQuestNavTarget(it.quest.id, it.quest.targetMapID or it.mapID)
		if nav then
			loc = nav
			label = nav.label or it.quest.name
		end
	end
	if not loc and it.quest.status == "locked" then
		local det = Core.getQuestDetails(it.quest.id, it.mapID)
		if det and det.chainRoot and det.chainRoot.loc then
			loc = det.chainRoot.loc
			label = loc.giverName and (det.chainRoot.name .. " (" .. loc.giverName .. ")") or det.chainRoot.name
		end
	end
	if not loc then
		loc = Core.getQuestGiver(it.quest.id, it.mapID)
		if loc and loc.giverName then
			label = it.quest.name .. " (" .. loc.giverName .. ")"
		end
	end
	if loc then
		Core.setWaypoint(loc.mapID, loc.nx, loc.ny, label, nil)
		if not it.tracked then Core.showMap(loc.mapID) end
		return true
	else
		Core.print(L("Bu görevin haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "This quest has no static map start location (may start from an item/drop)."))
	end
	return false
end

local function acquireListRow(idx, parent)
	local row = Pools.listRows[idx]
	if row then
		if row.GetParent and row:GetParent() ~= parent and row.SetParent then
			row:SetParent(parent)
		end
		H.applyCategoryChrome(row, false)
		return row
	end

	row = CreateFrame("Button", nil, parent)
	row:SetHeight(26)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local hl = row:CreateTexture(nil, "BACKGROUND")
	hl:SetPoint("TOPLEFT", -2, 1)
	hl:SetPoint("BOTTOMRIGHT", 2, -1)
	if atlasExists("questlog-quest-glow-yellow") and setAtlas(hl, "questlog-quest-glow-yellow", false) then
		hl:SetBlendMode("ADD")
		hl:SetAlpha(0.55)
	else
		hl:SetTexture(WHITE)
		hl:SetVertexColor(1, 0.85, 0.42, 0.18)
	end
	hl:Hide()
	row._hl = hl

	-- Blizzard Quest Log style collapsible header bar chrome (shown only for categoryHeader rows)
	local catBg = row:CreateTexture(nil, "BACKGROUND")
	catBg:SetTexture(WHITE)
	catBg:SetPoint("TOPLEFT", 2, -2)
	catBg:SetPoint("BOTTOMRIGHT", -2, 2)
	catBg:Hide()
	row._catBg = catBg

	local eTop = row:CreateTexture(nil, "BORDER")
	eTop:SetTexture(WHITE); eTop:SetHeight(1)
	eTop:SetPoint("TOPLEFT", catBg, "TOPLEFT", 0, 0); eTop:SetPoint("TOPRIGHT", catBg, "TOPRIGHT", 0, 0); eTop:Hide()
	local eBot = row:CreateTexture(nil, "BORDER")
	eBot:SetTexture(WHITE); eBot:SetHeight(1)
	eBot:SetPoint("BOTTOMLEFT", catBg, "BOTTOMLEFT", 0, 0); eBot:SetPoint("BOTTOMRIGHT", catBg, "BOTTOMRIGHT", 0, 0); eBot:Hide()
	local eLeft = row:CreateTexture(nil, "BORDER")
	eLeft:SetTexture(WHITE); eLeft:SetWidth(1)
	eLeft:SetPoint("TOPLEFT", catBg, "TOPLEFT", 0, 0); eLeft:SetPoint("BOTTOMLEFT", catBg, "BOTTOMLEFT", 0, 0); eLeft:Hide()
	local eRight = row:CreateTexture(nil, "BORDER")
	eRight:SetTexture(WHITE); eRight:SetWidth(1)
	eRight:SetPoint("TOPRIGHT", catBg, "TOPRIGHT", 0, 0); eRight:SetPoint("BOTTOMRIGHT", catBg, "BOTTOMRIGHT", 0, 0); eRight:Hide()
	row._catEdges = { eTop, eBot, eLeft, eRight }

	local catToggle = makeText(row, 15, FONT, 1.0, 0.85, 0.10, "OUTLINE")
	catToggle:SetPoint("RIGHT", row, "RIGHT", -9, 0)
	catToggle:SetWidth(18)
	catToggle:SetJustifyH("CENTER")
	catToggle:Hide()
	row._catToggle = catToggle

	local ico = row:CreateTexture(nil, "ARTWORK")
	ico:SetSize(15, 15)
	ico:SetPoint("TOPLEFT", 4, -5)
	row._icon = ico

	-- Left vertical focus/selection accent stripe (shown on focused or Questie Tracker-selected rows)
	local fEdge = row:CreateTexture(nil, "OVERLAY")
	fEdge:SetTexture(WHITE)
	fEdge:SetWidth(3)
	fEdge:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
	fEdge:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 2)
	fEdge:Hide()
	row._focusEdge = fEdge

	-- Clickable Quest Focus badge on active quest rows (syncs two-way with Questie Tracker & Blizzard SuperTrack)
	local fBtn = CreateFrame("Button", nil, row)
	fBtn:SetSize(19, 19)
	fBtn:SetPoint("TOPLEFT", 2, -3)
	fBtn:SetFrameLevel(((row.GetFrameLevel and num(row:GetFrameLevel())) or 10) + 5)
	fBtn:RegisterForClicks("LeftButtonUp")
	local fGlow = fBtn:CreateTexture(nil, "BACKGROUND")
	fGlow:SetSize(24, 24)
	fGlow:SetPoint("CENTER", 0, 0)
	fGlow:SetTexture(ns.COMPASS_RING_TEX or WHITE)
	fGlow:SetBlendMode("ADD")
	fGlow:SetVertexColor(1.0, 0.82, 0.20, 0.58)
	fGlow:Hide()
	fBtn._glow = fGlow

	local fRing = fBtn:CreateTexture(nil, "BORDER")
	fRing:SetSize(20, 20)
	fRing:SetPoint("CENTER", 0, 0)
	fRing:SetTexture(ns.COMPASS_RING_TEX or WHITE)
	fBtn._ring = fRing

	local fGlyph = fBtn:CreateTexture(nil, "ARTWORK")
	fGlyph:SetSize(14, 14)
	fGlyph:SetPoint("CENTER", 0, 0)
	fGlyph:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
	fBtn._glyph = fGlyph

	local fHl = fBtn:CreateTexture(nil, "HIGHLIGHT")
	fHl:SetSize(22, 22)
	fHl:SetPoint("CENTER", 0, 0)
	fHl:SetTexture(ns.COMPASS_RING_TEX or WHITE)
	fHl:SetBlendMode("ADD")
	fHl:SetVertexColor(1.0, 0.90, 0.35, 0.65)

	fBtn:SetScript("OnClick", function(self)
		if not self._questId or Core.tryLinkQuestToChat(self._questId) then return end
		if Core.toggleQuestFocus then Core.toggleQuestFocus(self._questId) end
	end)
	fBtn:SetScript("OnEnter", function(self)
		if row._hl then row._hl:Show() end
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_NONE")
			GameTooltip:ClearAllPoints()
			GameTooltip:SetPoint("TOPRIGHT", row, "TOPLEFT", -4, 0)
			GameTooltip:ClearLines()
			if self._focused then
				GameTooltip:AddLine(T(L("Odaktaki Görev", "Focused Quest")), 1.0, 0.86, 0.25)
				GameTooltip:AddLine(T(L("Bu görev haritada ve Questie Tracker'da odakta.", "This quest is focused on the map and Questie Tracker.")), 0.90, 0.90, 0.90, true)
				GameTooltip:AddLine(T(L("<Sol tık: Odaktan çık>", "<Left-click: Unfocus quest>")), 0.10, 1.00, 0.10)
			else
				GameTooltip:AddLine(T(L("Göreve Odaklan", "Focus Quest")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
				GameTooltip:AddLine(T(L("Haritada ve Questie Tracker'da bu görevi öne çıkarır.", "Focuses this quest on the map and Questie Tracker.")), 0.90, 0.90, 0.90, true)
				GameTooltip:AddLine(T(L("<Sol tık: Göreve odaklan>", "<Left-click: Focus quest>")), 0.10, 1.00, 0.10)
			end
			GameTooltip:Show()
			H.placeRowTip(row)
		end
	end)
	fBtn:SetScript("OnLeave", function()
		if row._hl and not row._pinned then row._hl:Hide() end
		if GameTooltip then GameTooltip:Hide() end
	end)
	fBtn:Hide()
	row._focusBtn = fBtn

	local rright = makeText(row, 11, FONT, 0.72, 0.82, 0.72)
	rright:SetPoint("TOPRIGHT", -4, -6)
	rright:SetWidth(72)
	rright:SetJustifyH("RIGHT")
	if rright.SetWordWrap then rright:SetWordWrap(false) end
	row._right = rright

	local rname = makeText(row, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	rname:SetPoint("TOPLEFT", ico, "TOPRIGHT", 6, -1)
	rname:SetPoint("RIGHT", rright, "LEFT", -6, 0)
	rname:SetJustifyH("LEFT")
	if rname.SetWordWrap then rname:SetWordWrap(false) end
	row._name = rname

	-- Indented Blizzard QuestLog-style 2nd line (rewards / chain prerequisite)
	local rsub = makeText(row, 11, FONT, 0.76, 0.72, 0.64)
	rsub:SetPoint("TOPLEFT", rname, "BOTTOMLEFT", 0, -2)
	rsub:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	rsub:SetJustifyH("LEFT")
	if rsub.SetWordWrap then rsub:SetWordWrap(false) end
	rsub:Hide()
	row._sub = rsub

	row:SetScript("OnEnter", function(self)
		local it = self._item
		if not it or it.kind == "dungeonHeader" then return end
		if it.kind == "categoryHeader" then
			H.applyCategoryChrome(self, true, it.hasHere, it.expanded, true)
			if GameTooltip then
				GameTooltip:SetOwner(self, "ANCHOR_NONE")
				GameTooltip:ClearAllPoints()
				GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -4, 0)
				GameTooltip:ClearLines()
				if it.isDungeonCat then
					local hdr = T(it.plainName)
					if it.minLvl and it.maxLvl then
						local lv = (it.minLvl == it.maxLvl) and tostring(it.minLvl) or (tostring(it.minLvl) .. "-" .. tostring(it.maxLvl))
						hdr = hdr .. " (Lv " .. lv .. ")"
					end
					GameTooltip:AddLine(hdr, C_TITLE[1], C_TITLE[2], C_TITLE[3])
					if it.entranceZoneName and it.entranceZoneName ~= "" then
						GameTooltip:AddLine(
							T((it.isRaid and L("Baskın Girişi: ", "Raid Entrance: ") or L("Giriş: ", "Entrance: ")) .. it.entranceZoneName),
							0.90, 0.85, 0.72
						)
					end
					if it.counts then
						GameTooltip:AddLine(" ")
						for _, part in ipairs({
							{ it.counts.active, L("Devam eden: %d", "In your Quest Log: %d"), 0.46, 0.85, 1.0 },
							{ it.counts.available, L("Alınabilir: %d", "Available: %d"), 0.54, 0.84, 0.54 },
							{ it.counts.locked, L("Önce başka görev veya seviye isteyen: %d", "Needs another quest or a level first: %d"), 0.80, 0.73, 0.60 },
							{ it.counts.completed, L("Tamamlanan: %d", "Completed: %d"), 0.62, 0.62, 0.62 },
						}) do
							if part[1] > 0 then GameTooltip:AddLine(T(string.format(part[2], part[1])), part[3], part[4], part[5]) end
						end
					end
					if it.quests and #it.quests > 0 then
						GameTooltip:AddLine(" ")
						local actHdr = (it.completeCount and it.completeCount > 0)
							and string.format(L("Aktif Görevler (%d | %d teslime hazır):", "Active Quests (%d | %d ready):"), #it.quests, it.completeCount)
							or string.format(L("Aktif Görevler (%d):", "Active Quests (%d):"), #it.quests)
						GameTooltip:AddLine(T(actHdr), 0.46, 0.85, 1.0)
						local shownMax = math.min(#it.quests, 10)
						for qi = 1, shownMax do
							local dq = it.quests[qi]
							local lvlStr = (dq.level and dq.level > 0) and ("[" .. tostring(dq.level) .. (dq.elite and "+" or "") .. "] ") or ""
							local tagD = dq.raid and "R " or "D "
							local doneNow = Core.isQuestComplete(dq.id)
							local line = "  " .. lvlStr .. tagD .. T(dq.name)
							if doneNow then
								line = line .. " - " .. T(L("Tamamlandı", "Complete"))
								GameTooltip:AddLine(line, 0.40, 0.95, 0.40)
							else
								local qr, qg, qb = H.getQuestDifficultyColor(dq.level)
								GameTooltip:AddLine(line, qr, qg, qb)
							end
						end
						if #it.quests > shownMax then
							GameTooltip:AddLine(
								T(string.format(L("  ... (+%d görev daha)", "  ... (+%d more)"), #it.quests - shownMax)),
								0.72, 0.68, 0.60
							)
						end
					end
					GameTooltip:AddLine(" ")
					local openHint = it.expanded and L("<Sol tık: Daralt>", "<Left-click: Collapse>") or L("<Sol tık: Genişlet>", "<Left-click: Expand>")
					if it.pickKey and not it.picked then
						openHint = L("<Sol tık: Görevlerini ve görevi verenleri göster>", "<Left-click: Show its quests and who gives them>")
					end
					if not it.allDone then GameTooltip:AddLine(T(openHint), 0.10, 1.00, 0.10) end
					if it.entranceMapID and it.entranceZoneName and it.entranceZoneName ~= "" then
						GameTooltip:AddLine(
							T(string.format(L("<Sağ tık: %s haritasını aç>", "<Right-click: Open %s map>"), it.entranceZoneName)),
							0.10, 1.00, 0.10
						)
					end
				else
					GameTooltip:AddLine(T(it.plainName), C_TITLE[1], C_TITLE[2], C_TITLE[3])
					local parts = {}
					if (it.hereCount or 0) > 0 then
						parts[#parts + 1] = string.format(L("%d görev bu bölgede", "%d in this zone"), it.hereCount)
					end
					if (it.otherCount or 0) > 0 then
						parts[#parts + 1] = string.format(L("%d başka bölgede", "%d in other zones"), it.otherCount)
					end
					if #parts > 0 then
						GameTooltip:AddLine(T(table.concat(parts, " | ")), 0.85, 0.85, 0.85)
					end
					GameTooltip:AddLine(
						T(it.expanded and L("<Sol tık: Daralt>", "<Left-click: Collapse>") or L("<Sol tık: Genişlet>", "<Left-click: Expand>")),
						0.10, 1.00, 0.10
					)
				end
				GameTooltip:Show()
				H.placeRowTip(self)
			end
			return
		end
		if self._hl then self._hl:Show() end
		if it.kind == "point" then
			showHoverRegion(it.point)
		elseif (it.kind == "quest" or it.kind == "focusedQuest") and GameTooltip then
			H.showQuestTip(self, it)
		elseif it.kind == "profession" and GameTooltip then
			H.populateProfessionTooltip(self, "ANCHOR_NONE", it.prof, it.mapID, it.myProfs)
			H.placeRowTip(self)
		elseif it.kind == "zone" and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_NONE")
			GameTooltip:ClearAllPoints()
			GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -4, 0)
			GameTooltip:ClearLines()
			local zHeader = T(it.plainName)
			local zInfo = ns.ZONE_INFO and ns.ZONE_INFO[it.zoneID]
			if zInfo then
				local zMin, zMax = Explore.resolveZoneLevels(zInfo, Core.getPlayerFactionBit())
				if zMin and zMax then
					zHeader = zHeader .. string.format(" (Lv %d-%d)", zMin, zMax)
				end
			end
			GameTooltip:AddLine(zHeader, it.diffR or C_TITLE[1], it.diffG or C_TITLE[2], it.diffB or C_TITLE[3])
			if it.questCounts then
				local zc = it.questCounts
				local prog = string.format(L("Görev: %d/%d (%%%d)", "Quests: %d/%d (%d%%)"), zc.completed, zc.total, zc.percent)
				if it.activeCount and it.activeCount > 0 then
					if it.completeCount and it.completeCount > 0 then
						prog = prog .. " | " .. string.format(
							L("Aktif: %d (%d hazır)", "Active: %d (%d ready)"),
							it.activeCount, it.completeCount
						)
					else
						prog = prog .. " | " .. string.format(L("Aktif: %d", "Active: %d"), it.activeCount)
					end
				end
				GameTooltip:AddLine(T(prog), 0.90, 0.85, 0.72)
			elseif it.activeCount and it.activeCount > 0 then
				local actLine = (it.completeCount and it.completeCount > 0)
					and string.format(L("Aktif görev: %d (%d teslime hazır)", "Active quests: %d (%d ready)"), it.activeCount, it.completeCount)
					or string.format(L("Aktif görev: %d", "Active quests: %d"), it.activeCount)
				GameTooltip:AddLine(T(actLine), 0.62, 0.88, 1.0)
			end
			if it.activeQuests and #it.activeQuests > 0 then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(
					T(string.format(L("Aktif Görevler (%d):", "Active Quests (%d):"), #it.activeQuests)),
					0.46, 0.85, 1.0
				)
				local shownMax = math.min(#it.activeQuests, 10)
				for qi = 1, shownMax do
					local aq = it.activeQuests[qi]
					local lvlStr = (aq.level and aq.level > 0) and ("[" .. tostring(aq.level) .. "] ") or ""
					local dgPrefix = aq.dungeon and "D " or ""
					local dgSuffix = aq.dungeon and (" (" .. T(aq.dungeon) .. ")") or ""
					local line = "  " .. lvlStr .. dgPrefix .. T(aq.name) .. dgSuffix
					if aq.complete then
						line = line .. " - " .. T(L("Tamamlandı", "Complete"))
						GameTooltip:AddLine(line, 0.40, 0.95, 0.40)
					else
						local qr, qg, qb = H.getQuestDifficultyColor(aq.level)
						GameTooltip:AddLine(line, qr, qg, qb)
					end
				end
				if #it.activeQuests > shownMax then
					GameTooltip:AddLine(
						T(string.format(L("  ... (+%d görev daha)", "  ... (+%d more)"), #it.activeQuests - shownMax)),
						0.72, 0.68, 0.60
					)
				end
			end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(T(L("<Sol tık: Bölge haritasını aç>", "<Left-click: Open zone map>")), 0.40, 0.95, 0.40)
			GameTooltip:Show()
			H.placeRowTip(self)
		end
	end)
	row:SetScript("OnLeave", function(self)
		if self._item and self._item.kind == "categoryHeader" then
			H.applyCategoryChrome(self, true, self._item.hasHere, self._item.expanded, false)
		end
		if self._focusBtn and self._focusBtn.IsMouseOver and self._focusBtn:IsMouseOver() then return end
		-- The row stays lit while its menu is open beside the panel
		local menuOpen = W.questCtxMenu and W.questCtxMenu:IsShown() and W.questCtxMenu._anchorRow == self
		if self._hl and not self._pinned and not menuOpen then self._hl:Hide() end
		hideHoverRegion()
		if GameTooltip then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function(self, btn)
		local it = self._item
		if not it then return end
		if (it.kind == "quest" or it.kind == "focusedQuest") and Core.tryLinkQuestToChat(it.quest.id) then return end
		if it.kind == "categoryHeader" then
			if btn == "LeftButton" and it.pickKey then
				if not it.allDone then H.pickDungeon(it.pickKey) end
			elseif btn == "LeftButton" and it.catKey then
				S.catExpanded[it.catKey] = not it.expanded
				updateMenuContent()
			elseif btn == "RightButton" and it.isDungeonCat then
				Core.showMap(it.entranceMapID)
			end
			return
		elseif it.kind == "moreSteps" then
			S.dungeonSteps[it.questId] = not it.open or nil
			updateMenuContent()
		elseif it.kind == "trackDungeon" then
			H.trackDungeon(not it.on and it.trackKey or nil)
		elseif it.kind == "point" then
			Core.setWaypoint(it.mapID, it.point.nx, it.point.ny, it.point.areaName, it.point.key)
		elseif it.kind == "profession" and it.prof then
			Core.setWaypoint(it.mapID, it.prof[1], it.prof[2], it.prof[3], nil)
			Core.showMap(it.mapID)
		elseif it.kind == "focusedQuest" then
			if btn == "RightButton" and IsControlKeyDown and IsControlKeyDown() and H.openQuestContextMenu then
				H.openQuestContextMenu(self, it)
				return
			end
			if btn == "RightButton" then
				local nav = Core.resolveActiveQuestNavTarget(it.quest.id, it.quest.targetMapID)
				if nav then
					Core.setWaypoint(nav.mapID, nav.nx, nav.ny, nav.label or it.quest.name, nil)
					Core.showMap(nav.mapID)
				else
					Core.print(L("Bu görev için harita koordinatı bulunamadı.", "No map coordinates found for this quest."))
				end
			elseif IsShiftKeyDown and IsShiftKeyDown() then
				if Core.clearQuestFocus then Core.clearQuestFocus() end
			elseif it.quest.targetMapID and WorldMapFrame and WorldMapFrame.SetMapID
				and it.quest.targetMapID ~= (WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()) then
				H.showMapAtQuest(it.quest.targetMapID, it.quest.id)
			else
				local prevTab = S.activeTab or "quests"
				local prevScroll = (W.menu and W.menu._scroll and W.menu._scroll.GetVerticalScroll)
					and (num(W.menu._scroll:GetVerticalScroll()) or 0) or 0
				if W.menu then W.menu:Hide() end
				local opened = Core.openQuestDetails(it.quest.id)
				if opened then
					S.returnToMenu = { tab = prevTab, scroll = prevScroll }
				end
			end
		elseif it.kind == "quest" then
			if btn == "RightButton" and IsControlKeyDown and IsControlKeyDown() and H.openQuestContextMenu then
				H.openQuestContextMenu(self, it)
				return
			end
			if btn == "RightButton" then
				H.goToQuest(it)
			else
				-- Shift+Left-click on active quest toggles Focus; plain Left-click opens details
				local inLog = (it.quest.status == "active") or Core.isQuestInLog(it.quest.id)
				if inLog and IsShiftKeyDown and IsShiftKeyDown() and Core.toggleQuestFocus then
					Core.toggleQuestFocus(it.quest.id)
					return
				end
				local prevTab = S.activeTab or "quests"
				local prevScroll = (W.menu and W.menu._scroll and W.menu._scroll.GetVerticalScroll)
					and (num(W.menu._scroll:GetVerticalScroll()) or 0) or 0
				if inLog then
					if W.menu then W.menu:Hide() end
					local opened = Core.openQuestDetails(it.quest.id)
					if opened then
						S.returnToMenu = { tab = prevTab, scroll = prevScroll }
					end
				else
					openInPanelQuestDetail(it.quest.id, it.mapID, it.quest.status, false, prevScroll)
				end
			end
		elseif it.kind == "zone" then
			Core.showMap(it.zoneID)
		end
	end)

	Pools.listRows[idx] = row
	return row
end

local function setSearchPlaceholder(tabKey)
	local eb = W.menu and W.menu._searchBox
	if not eb then return end
	local ph = (tabKey == "explore") and L("Bölge / nokta ara...", "Search areas...")
		or (tabKey == "professions") and L("Meslek / NPC / bölge ara...", "Search prof / NPC / zone...")
		or (tabKey == "settings") and L("Ayar ara...", "Search settings...")
		or L("Görev ara...", "Search quests...")
	if (type(eb.Instructions) == "table" or type(eb.Instructions) == "userdata") and eb.Instructions.SetText then
		eb.Instructions:SetText(T(ph))
	elseif eb._placeholder and eb._placeholder.SetText then
		eb._placeholder:SetText(T(ph))
	end
end

function H.getQuestGreenRange()
	if GetQuestGreenRange then
		local ok, gr = pcall(GetQuestGreenRange)
		gr = ok and num(gr) or nil
		if gr and gr > 0 then return gr end
	end
	return nil
end

-- Matches Blizzard's own Quest Log difficulty color for a quest level (Gray / Green / Yellow / Orange / Red)
function H.getQuestDifficultyColor(questLvl)
	if type(questLvl) ~= "number" or questLvl <= 0 then
		return C_TITLE[1], C_TITLE[2], C_TITLE[3], false
	end
	local pLvl = Core.getPlayerLevel()
	local gr = H.getQuestGreenRange()
	local isGray = Explore.isLowLevelQuest(questLvl, pLvl, gr)
	if GetQuestDifficultyColor then
		local ok, c = pcall(GetQuestDifficultyColor, questLvl)
		if ok and type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
			and not ns.isSecret(c.r) and not ns.isSecret(c.g) and not ns.isSecret(c.b) then
			if c.r <= 0.55 and c.g <= 0.55 and c.b <= 0.55 then
				return 0.62, 0.62, 0.62, true
			end
			return c.r, c.g, c.b, false
		end
	end
	local r, g, b = Explore.questDifficultyColor(questLvl, pLvl, gr)
	return r, g, b, isGray
end

function H.layoutSubArea(tall)
	local m = W.menu
	if not m or not m._well then return end
	local divY = tall and -117 or -95
	local scrY = tall and -121 or -99
	if m._subDivider then
		m._subDivider:ClearAllPoints()
		m._subDivider:SetPoint("TOPLEFT", m._well, "TOPLEFT", 4, divY)
		m._subDivider:SetPoint("TOPRIGHT", m._well, "TOPRIGHT", -4, divY)
	end
	if m._scroll then
		m._scroll:ClearAllPoints()
		m._scroll:SetPoint("TOPLEFT", m._well, "TOPLEFT", 6, scrY)
		m._scroll:SetPoint("BOTTOMRIGHT", m._well, "BOTTOMRIGHT", -6, 6)
	end
end

local function setActiveTab(tabKey)
	S.contBatchGen = (S.contBatchGen or 0) + 1
	if H.closeQuestContextMenu then H.closeQuestContextMenu() end
	if tabKey ~= "quests" and tabKey ~= "explore" and tabKey ~= "professions" and tabKey ~= "settings" then
		tabKey = Core.hasQuestTracker() and "quests" or "explore"
	end
	S.activeTab = tabKey
	S.detailQuest = nil
	S.detailHistory = nil
	if not W.menu then return end
	if W.menu._tabs then
		styleNativeTextTab(W.menu._tabs.quests, tabKey == "quests", C_TITLE)
		styleNativeTextTab(W.menu._tabs.explore, tabKey == "explore", C_TITLE)
		styleNativeTextTab(W.menu._tabs.professions, tabKey == "professions", C_TITLE)
		styleNativeTextTab(W.menu._tabs.settings, tabKey == "settings", C_TITLE)
	end
	if W.menu._subBars then
		W.menu._subBars.quests:SetShown(tabKey == "quests")
		W.menu._subBars.explore:SetShown(tabKey == "explore")
		if W.menu._subBars.professions then W.menu._subBars.professions:SetShown(tabKey == "professions") end
		W.menu._subBars.settings:SetShown(tabKey == "settings")
		if W.menu._subBars.detail then W.menu._subBars.detail:Hide() end
	end
	H.layoutSubArea(tabKey == "quests")
	if W.menu._settingsHolder then
		W.menu._settingsHolder:SetShown(tabKey == "settings")
	end
	if W.menu._detailHolder then
		W.menu._detailHolder:Hide()
	end
	if W.menu._listHolder then
		W.menu._listHolder:SetShown(tabKey ~= "settings")
	end
	if W.menu._scroll and W.menu._scroll.SetVerticalScroll then
		W.menu._scroll:SetVerticalScroll(0)
	end
	setSearchPlaceholder(tabKey)
	hideHoverRegion()
	updateMenuContent()
end

-- A quest timer as a clock: 34:30, or 1:05:12 past an hour
function H.formatQuestTimer(secs)
	secs = math.max(0, math.floor(secs))
	local h = math.floor(secs / 3600)
	local mm = math.floor((secs % 3600) / 60)
	local ss = secs % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, mm, ss) end
	return string.format("%d:%02d", mm, ss)
end

-- A quest timer in words for the tooltip: "34 min 30 sec", "1 hr 5 min"
function H.formatQuestTimerWords(secs)
	secs = math.max(0, math.floor(secs))
	local h = math.floor(secs / 3600)
	local mm = math.floor((secs % 3600) / 60)
	local ss = secs % 60
	if h > 0 then return string.format(L("%d sa %d dk", "%d hr %d min"), h, mm) end
	if mm > 0 then return string.format(L("%d dk %d sn", "%d min %d sec"), mm, ss) end
	return string.format(L("%d sn", "%d sec"), ss)
end

-- A timer as time left: "Kalan 34:30" / "34:30 left"
function H.formatQuestTimerTag(secs)
	return string.format(L("Kalan Süre: %s", "Time Left: %s"), H.formatQuestTimer(secs))
end

-- A timer's colour: light blue like Questie's timer, green once the quest is complete, red in its last minute
function H.questTimerColor(secs, complete)
	if secs < 60 then return 1.00, 0.35, 0.30 end
	if complete then return 0.40, 0.95, 0.40 end
	return 0.53, 0.81, 0.98
end

-- A row's right tag takes the room its text needs ("Kalan Süre: 40:15"), never less than 72 px; the name gives way.
-- Rounded up to 6 px so a countdown's changing digits do not make the name jitter.
function H.fitRightTag(row)
	row._right:SetWidth(math.max(72, math.ceil((H.textWidth(row._right) + 2) / 6) * 6))
end

-- A timed quest's countdown in its row's tag
function H.setQuestTimerTag(row, it, secs)
	row._right:SetText(T(H.formatQuestTimerTag(secs)))
	H.fitRightTag(row)
	row._right:SetTextColor(H.questTimerColor(secs, it.complete))
end

-- In a list of one dungeon's quests (ownList) the "D" after the level says nothing
function H.buildQuestListItem(q, mapID, ownList)
	local tag
	local isDone = q.status == "active" and Core.isQuestComplete(q.id)
	local timeLeft = q.status == "active" and Core.getQuestTimeLeft(q.id) or nil
	if timeLeft then
		tag = H.formatQuestTimerTag(timeLeft)
	elseif isDone then
		tag = L("Tamamlandı", "Complete")
	elseif q.status == "active" then
		tag = L("Aktif", "Active")
	elseif q.status == "locked" then
		tag = L("Ön görev", "Locked")
	elseif q.isChainStart then
		tag = L("Zincir başı", "Chain 1+")
	elseif q.isChain then
		tag = L("Zincir", "Chain")
	else
		tag = L("Alınabilir", "Available")
	end
	local qr, qg, qb, isGray = H.getQuestDifficultyColor(q.level)
	-- An elite (group) quest gets a "+" in its level, as in Questie: [46+] The Mind's Eye
	local lvlPrefix = (q.level and q.level > 0) and ("[" .. tostring(q.level) .. (q.elite and "+" or "") .. "] ") or ""
	-- A dungeon's quest gets a "D" after its level (a raid's an "R"): [41] D Key Ingredients
	local dTag = (q.dungeon and not ownList) and (q.raid and "R " or "D ") or ""
	-- A locked quest keeps a dim name; only its level shows the difficulty colour
	local display = lvlPrefix .. dTag .. T(q.name)
	if q.status == "locked" and lvlPrefix ~= "" then
		display = rgbHex(qr, qg, qb) .. lvlPrefix .. "|r" .. dTag .. T(q.name)
	end
	return {
		kind = "quest",
		mapID = mapID,
		quest = q,
		display = display,
		plainName = lvlPrefix .. dTag .. q.name,
		sub = formatQuestSubtitle(q),
		right = tag,
		complete = isDone,
		timerQid = timeLeft and q.id or nil,
		diffR = qr,
		diffG = qg,
		diffB = qb,
		isGray = isGray,
	}
end

function H.clearSearchBoxSilently()
	S.searchQuery = ""
	local eb = W.menu and W.menu._searchBox
	if not eb then return end
	S.suppressSearchUpdate = true
	if eb.SetText then eb:SetText("") end
	if eb._placeholder and eb._placeholder.Show then eb._placeholder:Show() end
	S.suppressSearchUpdate = false
end

function H.styleFocusButton(btn, isFocused, isSelected, isComplete, isGray)
	if not btn then return end
	btn._focused = isFocused and true or false
	btn._complete = isComplete and true or false
	btn._isGray = isGray and true or false
	if btn._glow then
		btn._glow:SetShown(isFocused and true or false)
	end
	if btn._ring then
		if isFocused then
			btn._ring:SetVertexColor(1.0, 0.88, 0.24, 1.0)
		elseif isSelected then
			btn._ring:SetVertexColor(0.38, 0.86, 1.0, 0.90)
		else
			btn._ring:SetVertexColor(0.76, 0.66, 0.44, 0.36)
		end
	end
	if btn._glyph then
		btn._glyph:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
		if btn._glyph.SetDesaturated then
			btn._glyph:SetDesaturated((not isFocused) and (isGray == true))
		end
		if isFocused then
			btn._glyph:SetVertexColor(1.0, 0.96, 0.55, 1.0)
		elseif isGray then
			btn._glyph:SetVertexColor(0.72, 0.72, 0.72, 0.90)
		else
			btn._glyph:SetVertexColor(1, 1, 1, 1)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The Dungeons list (the Quests tab's last filter): the dungeons and raids of the continent on the map, on the world map
-- all of them, by level; the one the player picks opens, with its quests and, under a quest that needs others first, those
-- in their order. The givers of what can be taken now are marked on the map (H.placeQuestGiverPins).

-- Rows of pre-quests shown under one quest until the player asks for the rest
H.STEPS_SHOWN = 5

-- The name of a giver; someone inside a dungeon has the dungeon's entrance for a place
function H.giverName(loc)
	return loc.giverName .. (loc.inside and L(" (zindanın içinde)", " (inside the dungeon)") or "")
end

-- The dungeon opened in the list; before the player has picked one, the one they are in
function H.getPickedDungeon()
	if S.dungeonPick == false then return nil end
	local inst = S.dungeonPick == nil and Core.getCurrentInstanceInfo() or nil
	for _, d in ipairs(Core.getDungeonList()) do
		if d.key == S.dungeonPick then return d end
		for _, aid in ipairs(inst and inst.areaIds or {}) do
			if d.areaIds[aid] then return d end
		end
	end
	return nil
end

-- The continent of the map shown; nil on the world map
function H.getShownContinent()
	return Core.getContinentOf(WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
end

-- Opens a dungeon, or closes the one that is open
function H.pickDungeon(key)
	local cur = H.getPickedDungeon()
	local close = cur ~= nil and cur.key == key
	S.dungeonPick = not close and key or false
	S.dungeonScroll = not close
	updateMenuContent()
	H.schedulePinsRefresh()
	if not close then H.showDungeonGivers() end
end

-- A zone's map with none of the opened dungeon's givers on it makes way for the continent that has most of them
function H.showDungeonGivers()
	local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	local dungeon = H.getPickedDungeon()
	if not mapID or not dungeon or ns.CONTINENT_MAPS[mapID] or (InCombatLockdown and InCombatLockdown()) then return end
	local count, best = {}, nil
	for _, spot in ipairs(H.getDungeonGivers(dungeon)) do
		if spot.loc.mapID == mapID then return end
		local cont = Core.getContinentOf(spot.loc.mapID)
		if cont then
			count[cont] = (count[cont] or 0) + 1
			if not best or count[cont] > count[best] then best = cont end
		end
	end
	if best then Core.showMap(best) end
end

-- Opens the dungeon that has a quest among the ones known so far, all its pre-quests shown; false when none has it
function H.revealDungeonQuest(questId)
	local picked = H.getPickedDungeon()
	local list = { picked }
	for _, d in ipairs(Core.getDungeonList()) do
		if d ~= picked then list[#list + 1] = d end
	end
	for _, d in ipairs(list) do
		local sum = d.questIds[questId] and Core.getDungeonQuests(d) or Core.peekDungeonQuests(d)
		for _, q in ipairs(sum and sum.quests or {}) do
			local here = q.id == questId
			for _, st in ipairs(q.steps) do
				if st.id == questId then
					here = true
					S.dungeonSteps[q.id] = true
				end
			end
			if here then
				S.dungeonPick = d.key
				return true
			end
		end
	end
	return false
end

-- A quest picked outside the list (Questie's tracker) that no dungeon has: back to the quests of the map
function H.leaveDungeonsFor(questId)
	if S.questFilter ~= "dungeons" then return end
	H.clearSearchBoxSilently()
	if not H.revealDungeonQuest(questId) then S.questFilter = "active" end
	H.schedulePinsRefresh()
end

-- Who gives a quest of the list (or nil) and the item it starts from, looked up once
function H.getListedGiver(q, dungeon)
	if q.giver == nil then
		local loc, item = Core.getQuestGiver(q.id, dungeon.mapID)
		q.giver, q.giverItem = loc or false, item
	end
	return q.giver or nil, q.giverItem
end

function H.isHiddenLow(q)
	return ns.db.hideLowLevelQuests == true and q.status ~= "active"
		and Explore.isLowLevelQuest(q.level, Core.getPlayerLevel(), H.getQuestGreenRange())
end

-- Where the picked dungeon's quests, and the ones before them, can be taken now: { loc, quests = { { quest, forName } } }
function H.getDungeonGivers(dungeon)
	local sum = Core.getDungeonQuests(dungeon)
	local spots, byPlace, seen = {}, {}, {}
	local function add(q, forName)
		if q.status ~= "available" or seen[q.id] then return end
		seen[q.id] = true
		local loc = H.getListedGiver(q, dungeon)
		if not loc then return end
		local place = loc.mapID .. ":" .. math.floor(loc.nx * 250 + 0.5) .. ":" .. math.floor(loc.ny * 250 + 0.5)
		local spot = byPlace[place]
		if not spot then
			spot = { loc = loc, quests = {} }
			byPlace[place] = spot
			spots[#spots + 1] = spot
		end
		spot.quests[#spot.quests + 1] = { quest = q, forName = forName }
	end
	local shown = {}
	for _, q in ipairs(sum and sum.quests or {}) do
		if not H.isHiddenLow(q) then
			shown[#shown + 1] = q
			add(q)
		end
	end
	for _, q in ipairs(shown) do
		for _, st in ipairs(q.steps) do add(st, q.name) end
	end
	return spots
end

function H.populateQuestGiverTooltip(pin)
	local spot = pin._spot
	if not spot or not GameTooltip then return end
	local loc = spot.loc
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	GameTooltip:AddLine(T(loc.giverName and H.giverName(loc) or L("Görev Veren", "Quest Giver")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	if pin._dungeon then
		GameTooltip:AddLine(T((pin._dungeon.isRaid and L("Baskın: ", "Raid: ") or L("Zindan: ", "Dungeon: ")) .. pin._dungeon.name), 1, 1, 1)
	end
	for i = 1, math.min(#spot.quests, 8) do
		local e = spot.quests[i]
		local q = e.quest
		local r, g, b = H.getQuestDifficultyColor(q.level)
		local lvl = (q.level and q.level > 0) and ("[" .. q.level .. (q.elite and "+" or "") .. "] ") or ""
		GameTooltip:AddLine(lvl .. T(q.name), r, g, b)
		if e.forName then GameTooltip:AddLine("    " .. T(L("Şunun ön görevi: ", "Pre-quest for: ") .. e.forName), 0.80, 0.73, 0.60) end
	end
	if #spot.quests > 8 then
		GameTooltip:AddLine(T(string.format(L("... +%d görev daha", "... +%d more quests"), #spot.quests - 8)), 0.62, 0.62, 0.62)
	end
	GameTooltip:AddLine(T(L("Konum: ", "Location: ") .. Core.getMapName(loc.mapID) .. " (" .. Explore.formatCoords(loc.nx, loc.ny) .. ")"), 0.80, 0.84, 0.90)
	GameTooltip:AddLine(" ")
	if loc.mapID ~= pin._mapID then
		GameTooltip:AddLine(T(L("Sol tık: Bölge haritasını aç", "Left-click: Open zone map")), 0.65, 0.78, 0.92)
		GameTooltip:AddLine(T(L("Sağ tık: 3D ok ve yol rotası koy", "Right-click: Set 3D arrow & road route")), 0.65, 0.78, 0.92)
	else
		GameTooltip:AddLine(T(L("Sol tık: 3D ok koy / Kaldır", "Left-click: Set / Clear 3D arrow")), 0.65, 0.78, 0.92)
	end
	GameTooltip:Show()
end

-- A row of the list: a quest of the dungeon, or (with its number) one of the quests before another
function H.buildDungeonQuestItem(q, dungeon, forQuest, stepNo)
	local it = H.buildQuestListItem(q, nil, true)
	local loc, starterItem = H.getListedGiver(q, dungeon)
	it.mapID = loc and loc.mapID or dungeon.mapID
	local parts = {}
	if q.status == "active" then
		if it.complete then
			local to = Core.resolveQuestFinishLocation(q.id, dungeon.mapID)
			if to then
				parts[1] = "|cff66c8ff" .. T(Core.getMapName(to.mapID)) .. "|r"
				parts[2] = to.giverName and ("|cff66f266" .. T(L("Teslim: ", "Turn in: ") .. to.giverName) .. "|r") or nil
			end
		else
			for _, o in ipairs(Core.getQuestObjectives(q.id) or {}) do
				if not o.done then parts[#parts + 1] = "|cffc8beaa" .. T(o.text) .. "|r" end
			end
		end
	else
		if q.status == "locked" then
			it.right = q.needLevel and (L("Sv ", "Lv ") .. q.needLevel)
				or q.needReputation and L("İtibar", "Reputation")
				or forQuest and "" or it.right
		end
		if #q.steps > 0 then
			parts[1] = "|cffffd866" .. T(string.format(#q.steps == 1 and L("%d ön görev kaldı", "%d pre-quest left")
				or L("%d ön görev kaldı", "%d pre-quests left"), #q.steps)) .. "|r"
		end
		-- A step that cannot be taken yet keeps to one line
		if q.status == "available" or not forQuest then
			if loc then
				parts[#parts + 1] = "|cff66c8ff" .. T(Core.getMapName(loc.mapID)) .. "|r"
				if loc.giverName then parts[#parts + 1] = "|cffc8beaa" .. T(loc.giverName) .. "|r" end
			elseif starterItem then
				parts[#parts + 1] = "|cffc8beaa" .. T(L("Eşyadan başlar: ", "From an item: ") .. starterItem) .. "|r"
			end
		end
	end
	local bar = "  |cff776b5e|||r  "
	it.sub = #parts > 0 and table.concat(parts, bar) or nil
	-- The same for the narrow window: a line for each objective, and one for the quests before it
	if q.status == "active" and not it.complete then
		it.lines = #parts > 0 and table.concat(parts, "\n") or nil
	elseif #q.steps > 0 and #parts > 1 then
		it.lines = parts[1] .. "\n" .. table.concat(parts, bar, 2)
	else
		it.lines = it.sub
	end
	if forQuest then
		it.indent = 16
		it.stepFor, it.stepNo, it.stepCount, it.stepForId = forQuest.name, stepNo, #forQuest.steps, forQuest.id
		it.display = "|cff8c8276" .. stepNo .. ".|r " .. it.display
	end
	return it
end

-- The rows of a dungeon's quests: each with the ones to be done before it under it (all of them when `whole`)
function H.addDungeonQuestRows(rows, quests, d, whole)
	local listed = {}
	for _, q in ipairs(quests) do listed[q.id] = true end
	for _, q in ipairs(quests) do
		rows[#rows + 1] = H.buildDungeonQuestItem(q, d)
		-- A step that is in the list already, as a quest of the dungeon or before an earlier one, is not repeated
		local steps = {}
		for i, st in ipairs(q.steps) do
			if not listed[st.id] then
				listed[st.id] = true
				steps[#steps + 1] = H.buildDungeonQuestItem(st, d, q, i)
			end
		end
		local long = #steps > H.STEPS_SHOWN + 1 and not whole
		local open = not long or S.dungeonSteps[q.id] == true
		for i = 1, open and #steps or H.STEPS_SHOWN do rows[#rows + 1] = steps[i] end
		if long then
			rows[#rows + 1] = {
				kind = "moreSteps", questId = q.id, open = open, indent = 16, right = "",
				display = T(open and L("Daha az göster", "Show less")
					or string.format(L("+%d ön görev daha", "+%d more pre-quests"), #steps - H.STEPS_SHOWN)),
			}
		end
	end
end

-- The dungeons the list has for a map: those of its continent, on the world map all of them. The open one always stays:
-- its quests may lead to the other continent.
function H.getDungeonsFor(mapID, picked)
	local cont = Core.getContinentOf(mapID)
	local out = {}
	for _, d in ipairs(Core.getDungeonList()) do
		if not cont or d == picked or not d.mapID or Core.getContinentOf(d.mapID) == cont then out[#out + 1] = d end
	end
	return out
end

-- The rows, how many low-level quests are left out, and whether some dungeons are still to be worked out (a few a frame).
-- A search goes through all of them, whatever the map.
function H.buildDungeonRows(query, mapID)
	local rows, lowCount, pending = {}, 0, false
	local picked = H.getPickedDungeon()
	local pLvl = Core.getPlayerLevel()
	local hideLow = ns.db.hideLowLevelQuests == true
	local profFn = _G.debugprofilestop
	local t0 = type(profFn) == "function" and profFn() or nil
	local computed = 0
	local function has(text) return text ~= nil and text:lower():find(query, 1, true) ~= nil end

	for _, d in ipairs(query == "" and H.getDungeonsFor(mapID, picked) or Core.getDungeonList()) do
		local sum, known = Core.peekDungeonQuests(d)
		if not known then
			if d == picked or (computed < 6 and (not t0 or profFn() - t0 < 3.5)) then
				sum, known = Core.getDungeonQuests(d), true
				computed = computed + 1
			else
				pending = true
			end
		end

		-- Searched for: the dungeon by its name, or a quest of it (its pre-quests count as its part)
		local nameHit = query == "" or has(d.name) or query == "zindan" or query == "dungeon"
			or (d.isRaid and (query == "raid" or query == "baskın"))
		local quests = {}
		for _, q in ipairs(sum and sum.quests or {}) do
			local low = q.status ~= "active" and Explore.isLowLevelQuest(q.level, pLvl, H.getQuestGreenRange())
			if low then lowCount = lowCount + 1 end
			if not (low and hideLow) then
				local hit = nameHit or has(q.name)
				for _, st in ipairs(q.steps) do hit = hit or has(st.name) end
				if hit then quests[#quests + 1] = q end
			end
		end

		local allDone = known and sum ~= nil and #sum.quests == 0
		if (nameHit and (not known or allDone)) or #quests > 0 then
			local open = #quests > 0 and (d == picked or not nameHit)
			local lv = d.minLvl and ((d.minLvl == d.maxLvl) and tostring(d.minLvl) or (d.minLvl .. "-" .. d.maxLvl)) or nil
			rows[#rows + 1] = {
				kind = "categoryHeader",
				isDungeonCat = true,
				isRaid = d.isRaid,
				pickKey = d.key,
				picked = d == picked,
				allDone = allDone,
				-- Lit: the open one and the ones of the player's level
				hasHere = not allDone and (open or (d.minLvl ~= nil and type(pLvl) == "number" and pLvl >= d.minLvl and pLvl <= d.maxLvl)),
				expanded = open,
				entranceMapID = d.mapID,
				entranceZoneName = d.mapID and Core.getMapName(d.mapID) or nil,
				minLvl = d.minLvl,
				maxLvl = d.maxLvl,
				counts = sum,
				display = (lv and (rgbHex(Explore.levelColor(d.minLvl, d.maxLvl, pLvl)) .. "[" .. lv .. "]|r ") or "") .. T(d.name),
				plainName = d.name,
				-- How many quests are left has its own place, so a long name does not push it out; a tick when none is
				right = (known and not allDone) and "(" .. #quests .. ")" or "",
			}
			if open then
				-- Out of the panel and beside the game: the same quests in a window of their own
				local on = H.getTrackedKey() == d.key
				rows[#rows + 1] = {
					kind = "trackDungeon", trackKey = d.key, on = on, right = "",
					display = T(on and L("Ayrı penceresini kapat", "Close its own window")
						or L("Ayrı pencerede takip et", "Track in its own window")),
				}
				H.addDungeonQuestRows(rows, quests, d)
			end
		end
	end
	return rows, lowCount, pending
end

local function refreshQuestsList(mapID, qSum)
	local m = W.menu
	if not m then return end
	local sub = m._subBars.quests
	local query = (S.searchQuery or ""):lower():match("^%s*(.-)%s*$")
	local hideLow = ns.db and ns.db.hideLowLevelQuests == true
	local pLvl = Core.getPlayerLevel()
	local greenRange = H.getQuestGreenRange()
	local specialGroups = Core.getSpecialQuestGroups and Core.getSpecialQuestGroups(mapID) or {}
	local isContView = (not qSum) and mapID and ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[mapID]
	local contDungeonGroups = (isContView and Core.getActiveDungeonGroups) and Core.getActiveDungeonGroups(mapID) or {}
	local focusedId = Core.getFocusedQuestID and Core.getFocusedQuestID() or nil
	local scrollTargetId = S.pendingScrollQuestId
	local dungeonsMode = S.questFilter == "dungeons"
	if dungeonsMode and scrollTargetId and not H.revealDungeonQuest(scrollTargetId) then
		scrollTargetId, S.pendingScrollQuestId = nil, nil
	end

	-- Pre-check whether the focused or pending-scroll quest lives on this map (or in a collapsible category):
	-- auto-expand its category, ensure active filter reveals it, and clear any blocking search filter.
	local focusedOnThisMap = false
	if not dungeonsMode and (focusedId or scrollTargetId) then
		local function scanMatch(q, sg, checkContFilter)
			if scrollTargetId and q.id == scrollTargetId then
				if sg and sg.catKey then
					S.catExpanded[sg.catKey] = true
				end
				if q.status == "active" and (S.questFilter == "available" or S.questFilter == "locked") then
					S.questFilter = "active"
				end
				if query ~= "" then
					local nm = (q.name and q.name:lower()) or ""
					local cn = (sg and sg.name and sg.name:lower()) or ""
					if not nm:find(query, 1, true) and not (cn ~= "" and cn:find(query, 1, true)) then
						query = ""
						H.clearSearchBoxSilently()
					end
				end
			end
			if focusedId and q.id == focusedId then
				local curFlt = S.questFilter or "all"
				if (not checkContFilter) or (curFlt ~= "available" and curFlt ~= "locked") then
					focusedOnThisMap = true
				end
			end
		end
		local list = qSum and qSum.missing or {}
		for i = 1, #list do scanMatch(list[i], nil, false) end
		for gi = 1, #specialGroups do
			local sg = specialGroups[gi]
			for qi = 1, #sg.quests do scanMatch(sg.quests[qi], sg, false) end
		end
		for gi = 1, #contDungeonGroups do
			local dg = contDungeonGroups[gi]
			for qi = 1, #dg.quests do scanMatch(dg.quests[qi], dg, true) end
		end
	end

	-- Until the player picks a filter, show the quests they are on here; with none, the ones they can pick up.
	-- On continent maps, default to All so every zone stays visible with active-quest zones highlighted at the top.
	local flt = S.questFilter
	if not flt then
		flt = "all"
		if not isContView then
			local hasAvail, hasOtherActive = false, false
			local list = qSum and qSum.missing or {}
			for i = 1, #list do
				local q = list[i]
				if q.status == "active" then
					flt = "active"
					break
				elseif q.status == "available" and not (hideLow and Explore.isLowLevelQuest(q.level, pLvl, greenRange)) then
					hasAvail = true
				end
			end
			if flt ~= "active" then
				for gi = 1, #specialGroups do
					local qs = specialGroups[gi].quests
					for qi = 1, #qs do
						local q = qs[qi]
						if q.status == "active" then
							if q.onMap then
								flt = "active"
								break
							else
								hasOtherActive = true
							end
						elseif q.status == "available" and q.onMap and not (hideLow and Explore.isLowLevelQuest(q.level, pLvl, greenRange)) then
							hasAvail = true
						end
					end
					if flt == "active" then break end
				end
			end
			if flt == "all" and hasAvail then
				flt = "available"
			elseif flt == "all" and hasOtherActive then
				flt = "active"
			end
		end
	end

	if sub._hideLowCheck then
		sub._hideLowCheck:SetChecked(hideLow)
	end

	local visAvail, visActive, visLocked, lowCount = 0, 0, 0, 0
	local items = {}
	-- A dungeon's quests go under a header with its name, after the zone's own quests
	local dungeonGroups, dungeonGroupByName = {}, {}
	local questMapID = (qSum and qSum.entranceMapID) or mapID
	if qSum and qSum.missing and #qSum.missing > 0 then
		for i = 1, #qSum.missing do
			local q = qSum.missing[i]
			local isLow = (q.status ~= "active") and Explore.isLowLevelQuest(q.level, pLvl, greenRange)
			if isLow then lowCount = lowCount + 1 end
			if not (hideLow and isLow) then
				if q.status == "available" then visAvail = visAvail + 1
				elseif q.status == "active" then visActive = visActive + 1
				else visLocked = visLocked + 1 end

				if flt == "all" or q.status == flt then
					local matchQ = (query == "")
						or (q.name and q.name:lower():find(query, 1, true))
						or (q.preHintName and q.preHintName:lower():find(query, 1, true))
						or (q.dungeon and q.dungeon:lower():find(query, 1, true))
						or (q.fromZone and q.fromZone:lower():find(query, 1, true))
						or (q.level and tostring(q.level):find(query, 1, true))
					if matchQ then
						local list = items
						if q.dungeon and not qSum.isInstance and not q.crossZone then
							local grp = dungeonGroupByName[q.dungeon]
							if not grp then
								grp = { name = q.dungeon, items = {} }
								dungeonGroupByName[q.dungeon] = grp
								dungeonGroups[#dungeonGroups + 1] = grp
							end
							list = grp.items
						end
						list[#list + 1] = H.buildQuestListItem(q, questMapID)
					end
				end
			end
		end
		for _, grp in ipairs(dungeonGroups) do
			items[#items + 1] = { kind = "dungeonHeader", display = T(grp.name), plainName = grp.name, right = "" }
			for _, qi in ipairs(grp.items) do items[#items + 1] = qi end
		end
	elseif mapID and ns.CONTINENT_MAPS[mapID] then
		local cz = Explore.getContinentZones(mapID, ns.isForever)
		if cz then
			local activeByZone = Core.getActiveQuestsByZone and Core.getActiveQuestsByZone() or {}
			local capParent = {
				[1453] = 1415, [1455] = 1415, [1458] = 1415, -- Stormwind, Ironforge, Undercity -> Eastern Kingdoms
				[1454] = 1414, [1456] = 1414, [1457] = 1414, -- Orgrimmar, Thunder Bluff, Darnassus -> Kalimdor
			}
			local zoneList, inZoneList = {}, {}
			-- Compute zones with outdoor active quests FIRST so they appear complete on Frame 1
			for i = 1, #cz do
				local zid = cz[i][1]
				if activeByZone[zid] and (activeByZone[zid].outdoorCount or 0) > 0 then
					zoneList[#zoneList + 1] = zid
					inZoneList[zid] = true
				end
			end
			for zid, ab in pairs(activeByZone) do
				if ab and (ab.outdoorCount or 0) > 0 and not inZoneList[zid] then
					local pMap = capParent[zid]
					if not pMap and C_Map and C_Map.GetMapInfo then
						local okI, minfo = pcall(C_Map.GetMapInfo, zid)
						if okI and type(minfo) == "table" then pMap = minfo.parentMapID end
					end
					if pMap == mapID then
						zoneList[#zoneList + 1] = zid
						inZoneList[zid] = true
					end
				end
			end
			for i = 1, #cz do
				local zid = cz[i][1]
				if not inZoneList[zid] then
					zoneList[#zoneList + 1] = zid
					inZoneList[zid] = true
				end
			end

			local profFn = _G.debugprofilestop
			local t0 = type(profFn) == "function" and profFn() or nil
			local computed, pending = 0, false
			for i = 1, #zoneList do
				local zid = zoneList[i]
				local az = activeByZone[zid]
				local zq, hit = nil, false
				if Core.peekZoneQuestCounts then
					zq, hit = Core.peekZoneQuestCounts(zid)
				else
					zq, hit = Core.getZoneQuestSummary(zid), true
				end
				if not hit then
					local withinTime = (not t0) or ((profFn() - t0) < 3.5)
					if computed < 6 and withinTime then
						zq = Core.getZoneQuestCounts(zid)
						hit = true
						computed = computed + 1
					else
						pending = true
					end
				end

				local activeCount = az and (az.outdoorCount or 0) or 0
				local zLogAct = (hit and zq) and (zq.zoneLogActive ~= nil and zq.zoneLogActive or zq.logActive or 0) or 0
				if zLogAct > activeCount then
					activeCount = zLogAct
				end
				local zLogComp = (hit and zq) and (zq.zoneLogComplete ~= nil and zq.zoneLogComplete or zq.logComplete or 0) or 0
				local completeCount = (az and (az.outdoorCount or 0) > 0) and (az.outdoorComplete or 0) or zLogComp
				local activeQuests = az and az.outdoorQuests or nil

				visActive = visActive + activeCount
				if hit and zq then
					visAvail = visAvail + (zq.available or 0)
					visLocked = visLocked + (zq.locked or 0)
				end

				local includeZone = false
				if flt == "active" then
					includeZone = (activeCount > 0)
				elseif flt == "available" then
					includeZone = (not hit) or (zq ~= nil and (zq.available or 0) > 0)
				elseif flt == "locked" then
					includeZone = (not hit) or (zq ~= nil and (zq.locked or 0) > 0)
				else
					includeZone = (activeCount > 0) or (not hit) or (zq ~= nil and zq.remaining > 0)
				end

				if includeZone and not dungeonsMode then
					local zName = Core.getMapName(zid)
					local matchZ = (query == "") or (zName:lower():find(query, 1, true) ~= nil)
					if not matchZ and activeQuests then
						for qi = 1, #activeQuests do
							local aq = activeQuests[qi]
							if (aq.name and aq.name:lower():find(query, 1, true))
								or (aq.dungeon and aq.dungeon:lower():find(query, 1, true)) then
								matchZ = true
								break
							end
						end
					end
					if matchZ then
						local subText = nil
						if activeCount > 0 then
							if activeCount == 1 and activeQuests and activeQuests[1] then
								local q1 = activeQuests[1]
								local lvlPrefix = (q1.level and q1.level > 0) and ("[" .. tostring(q1.level) .. "] ") or ""
								local dTag = q1.dungeon and "D " or ""
								local badge = q1.complete
									and ("|cff66f266" .. T(L("1 aktif (Tamam)", "1 active (Done)")) .. "|r")
									or ("|cff6fd8ff" .. T(L("1 aktif", "1 active")) .. "|r")
								subText = badge .. " |cff776b5e|||r |cffedd9ad" .. lvlPrefix .. dTag .. T(q1.name) .. "|r"
							elseif completeCount > 0 then
								subText = "|cff6fd8ff" .. T(string.format(L("%d aktif görev", "%d active quests"), activeCount)) .. "|r"
									.. " |cff776b5e|||r |cff66f266"
									.. T(string.format(L("%d teslime hazır", "%d ready"), completeCount)) .. "|r"
							else
								subText = "|cff6fd8ff" .. T(string.format(
									activeCount == 1 and L("1 aktif görev", "1 active quest") or L("%d aktif görev", "%d active quests"),
									activeCount
								)) .. "|r"
							end
						end
						local rightStr = (hit and zq) and string.format("%d/%d (%d%%)", zq.completed, zq.total, zq.percent)
							or ((not hit) and "..." or "")
						items[#items + 1] = {
							kind = "zone",
							zoneID = zid,
							display = T(zName),
							plainName = zName,
							sub = subText,
							right = rightStr,
							questCounts = (hit and zq) or nil,
							activeCount = activeCount,
							completeCount = completeCount,
							activeQuests = activeQuests,
							sortKey = (hit and zq) and zq.percent or (200 + i),
						}
					end
				end
			end
			table.sort(items, function(a, b)
				local aAct = (a.activeCount or 0) > 0
				local bAct = (b.activeCount or 0) > 0
				if aAct ~= bAct then return aAct end
				if aAct and bAct then
					local aComp = (a.completeCount or 0) > 0
					local bComp = (b.completeCount or 0) > 0
					if aComp ~= bComp then return aComp end
					if a.activeCount ~= b.activeCount then return a.activeCount > b.activeCount end
				end
				if a.sortKey ~= b.sortKey then return a.sortKey < b.sortKey end
				return (a.plainName or "") < (b.plainName or "")
			end)
			if pending and C_Timer and C_Timer.After then
				local gen = (S.contBatchGen or 0) + 1
				S.contBatchGen = gen
				local targetMap = mapID
				C_Timer.After(0.01, function()
					if S.contBatchGen ~= gen then return end
					if not W.menu or not W.menu:IsShown() or S.activeTab ~= "quests" then return end
					if WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() ~= targetMap then return end
					updateMenuContent()
				end)
			end
		end
	end

	-- Collapsible non-zone category sections (Crafting, Camping, Professions, Class) on every map
	local specialRows = {}
	for gi = 1, #specialGroups do
		local sg = specialGroups[gi]
		local sgItems = {}
		local hereCount, otherCount = 0, 0
		local catLow = (sg.name and sg.name:lower()) or ""
		local catEnLow = (sg.enName and sg.enName:lower()) or ""
		local isCraftCat = not sg.classToken
		local catMatch = (query ~= "") and (
			catLow:find(query, 1, true)
			or catEnLow:find(query, 1, true)
			or (isCraftCat and (query == "craft" or query == "zanaat" or query == "meslek"))
		)
		for qi = 1, #sg.quests do
			local q = sg.quests[qi]
			local isLow = (q.status ~= "active") and Explore.isLowLevelQuest(q.level, pLvl, greenRange)
			if isLow then lowCount = lowCount + 1 end
			if not (hideLow and isLow) then
				if q.status == "available" then visAvail = visAvail + 1
				elseif q.status == "active" then visActive = visActive + 1
				else visLocked = visLocked + 1 end

				if isContView or flt == "all" or q.status == flt then
					local matchQ = (query == "")
						or catMatch
						or (q.name and q.name:lower():find(query, 1, true))
						or (q.preHintName and q.preHintName:lower():find(query, 1, true))
						or (q.targetZonesText and q.targetZonesText:lower():find(query, 1, true))
						or (q.level and tostring(q.level):find(query, 1, true))
					if matchQ then
						if q.onMap then hereCount = hereCount + 1 else otherCount = otherCount + 1 end
						sgItems[#sgItems + 1] = H.buildQuestListItem(q, mapID)
					end
				end
			end
		end
		if #sgItems > 0 then
			local hasHere = (not isContView) and (hereCount > 0) or (isContView and sg.hasHere)
			local expanded
			if query ~= "" then
				expanded = true
			elseif S.catExpanded[sg.catKey] ~= nil then
				expanded = S.catExpanded[sg.catKey]
			else
				expanded = (not isContView) and (hereCount > 0)
			end
			specialRows[#specialRows + 1] = {
				kind = "categoryHeader",
				catKey = sg.catKey,
				icon = sg.icon,
				classToken = sg.classToken,
				hasHere = hasHere,
				expanded = expanded,
				hereCount = hereCount,
				otherCount = otherCount,
				count = #sgItems,
				display = T(sg.name) .. " (" .. tostring(#sgItems) .. ")",
				plainName = sg.name,
				right = "",
			}
			if expanded then
				for si = 1, #sgItems do
					specialRows[#specialRows + 1] = sgItems[si]
				end
			end
		end
	end
	-- Collapsible per-dungeon / per-raid sections on continent & world maps (Kalimdor, Eastern Kingdoms, Azeroth)
	if isContView and #contDungeonGroups > 0 then
		for gi = 1, #contDungeonGroups do
			local dg = contDungeonGroups[gi]
			local dgItems = {}
			local dgLow = (dg.name and dg.name:lower()) or ""
			local entLow = (dg.entranceZoneName and dg.entranceZoneName:lower()) or ""
			local dgCatMatch = (query ~= "") and (
				dgLow:find(query, 1, true)
				or (entLow ~= "" and entLow:find(query, 1, true))
				or query == "dungeon" or query == "zindan"
				or (dg.isRaid and (query == "raid" or query == "baskin" or query == "baskın"))
			)
			for qi = 1, #dg.quests do
				local q = dg.quests[qi]
				visActive = visActive + 1
				if flt == "all" or flt == "active" then
					local matchQ = (query == "")
						or dgCatMatch
						or (q.name and q.name:lower():find(query, 1, true))
						or (q.preHintName and q.preHintName:lower():find(query, 1, true))
						or (q.targetZonesText and q.targetZonesText:lower():find(query, 1, true))
						or (q.level and tostring(q.level):find(query, 1, true))
					if matchQ then
						dgItems[#dgItems + 1] = H.buildQuestListItem(q, q.targetMapID or dg.entranceMapID or mapID)
					end
				end
			end
			if #dgItems > 0 then
				local expanded
				if query ~= "" then
					expanded = true
				elseif S.catExpanded[dg.catKey] ~= nil then
					expanded = S.catExpanded[dg.catKey]
				else
					expanded = false
				end
				specialRows[#specialRows + 1] = {
					kind = "categoryHeader",
					isDungeonCat = true,
					isRaid = dg.isRaid == true,
					catKey = dg.catKey,
					hasHere = true,
					expanded = expanded,
					entranceMapID = dg.entranceMapID,
					entranceZoneName = dg.entranceZoneName,
					minLvl = dg.minLvl,
					maxLvl = dg.maxLvl,
					completeCount = dg.completeCount or 0,
					quests = dg.quests,
					count = #dgItems,
					display = T(dg.name) .. " (" .. tostring(#dgItems) .. ")",
					plainName = dg.name,
					right = "",
				}
				if expanded then
					for si = 1, #dgItems do
						specialRows[#specialRows + 1] = dgItems[si]
					end
				end
			end
		end
	end

	if #specialRows > 0 then
		if isContView then
			-- On continent maps, show collapsible Crafting/Profession/Class & Dungeon bars right at the top
			for i = 1, #items do specialRows[#specialRows + 1] = items[i] end
			items = specialRows
		else
			for i = 1, #specialRows do items[#items + 1] = specialRows[i] end
		end
	end

	-- Cross-zone Focused Quest pinned card: when the focused quest belongs to another zone (or is absent from this map's list),
	-- surface it right at the top so the player always knows what is focused and can jump to its zone or unfocus in 1 click.
	if focusedId and not focusedOnThisMap and not dungeonsMode and Core.getQuestFocusMeta then
		local fmeta = Core.getQuestFocusMeta(focusedId)
		if fmeta then
			local matchF = (query == "")
				or (fmeta.name and fmeta.name:lower():find(query, 1, true))
				or (fmeta.zoneName and fmeta.zoneName:lower():find(query, 1, true))
				or (fmeta.level and tostring(fmeta.level):find(query, 1, true))
			if matchF then
				local fqr, fqg, fqb, fisGray = H.getQuestDifficultyColor(fmeta.level)
				local flvlPrefix = (fmeta.level and fmeta.level > 0) and ("[" .. tostring(fmeta.level) .. "] ") or ""
				local fSub = "|cffffd140" .. T(L("Odaktaki görev", "Focused quest")) .. "|r"
				if fmeta.zoneName and fmeta.zoneName ~= "" then
					fSub = fSub .. " |cff776b5e|||r |cffedd9ad" .. T(fmeta.zoneName) .. "|r"
				end
				local fTag = fmeta.timeLeft and H.formatQuestTimerTag(fmeta.timeLeft)
					or (fmeta.complete and L("Odak | Tamam", "Focus | Done") or L("Odakta", "Focused"))
				table.insert(items, 1, {
					kind = "focusedQuest",
					mapID = fmeta.targetMapID or mapID,
					quest = fmeta,
					display = flvlPrefix .. T(fmeta.name),
					plainName = flvlPrefix .. fmeta.name,
					sub = fSub,
					right = fTag,
					complete = fmeta.complete,
					timerQid = fmeta.timeLeft and fmeta.id or nil,
					diffR = fqr,
					diffG = fqg,
					diffB = fqb,
					isGray = fisGray,
				})
			end
		end
	end

	local dungeonsPending = false
	if dungeonsMode then
		items, lowCount, dungeonsPending = H.buildDungeonRows(query, mapID)
		if dungeonsPending and C_Timer and C_Timer.After then
			local gen = (S.contBatchGen or 0) + 1
			S.contBatchGen = gen
			C_Timer.After(0.01, function()
				if S.contBatchGen ~= gen or S.questFilter ~= "dungeons" then return end
				if W.menu and W.menu:IsShown() and S.activeTab == "quests" then updateMenuContent() end
			end)
		end
	end

	if qSum or #specialGroups > 0 or #contDungeonGroups > 0 or (isContView and (visAvail + visActive + visLocked) > 0) then
		setCamelotButtonText(sub._fltAll, L("Tümü", "All"))
		setCamelotButtonText(sub._fltAvail, string.format(L("Alınabilir (%d)", "Avail (%d)"), visAvail))
		setCamelotButtonText(sub._fltActive, string.format(L("Aktif (%d)", "Active (%d)"), visActive))
		setCamelotButtonText(sub._fltLocked, string.format(L("Ön (%d)", "Chain (%d)"), visLocked))
		if m._tabs and m._tabs.quests then
			setCamelotButtonText(m._tabs.quests, string.format(L("Görev (%d)", "Quests (%d)"), visAvail + visActive + visLocked))
		end
	else
		setCamelotButtonText(sub._fltAll, L("Tümü", "All"))
		setCamelotButtonText(sub._fltAvail, L("Alınabilir", "Avail"))
		setCamelotButtonText(sub._fltActive, L("Aktif", "Active"))
		setCamelotButtonText(sub._fltLocked, L("Ön Görev", "Chain"))
	end
	H.fitTextTabs(sub, { sub._fltAll, sub._fltAvail, sub._fltActive, sub._fltLocked, sub._fltDungeons })
	if sub._lowCountText then
		if lowCount > 0 then
			sub._lowCountText:SetText(T(string.format(
				hideLow and L("(%d gizli)", "(%d hidden)") or L("(%d düşük)", "(%d low)"),
				lowCount
			)))
			sub._lowCountText:Show()
		else
			sub._lowCountText:Hide()
		end
	end
	styleNativeTextTab(sub._fltAll, flt == "all", C_TITLE)
	styleNativeTextTab(sub._fltAvail, flt == "available", GREEN_RGB)
	styleNativeTextTab(sub._fltActive, flt == "active", C_PARCH)
	styleNativeTextTab(sub._fltLocked, flt == "locked", C_PARCH)
	styleNativeTextTab(sub._fltDungeons, dungeonsMode, C_TITLE)

	hidePool(Pools.listRows)
	local holder = m._listHolder
	local y = -2
	local totalH = 4
	local scrollTargetTop, scrollTargetH = nil, nil
	for i = 1, #items do
		local it = items[i]
		local row = acquireListRow(i, holder)
		local rowH = (it.kind == "categoryHeader") and 25 or ((it.sub and it.sub ~= "") and 36 or 25)
		row._item = it
		row._pinned = false
		if row._hl then row._hl:Hide() end
		row:SetHeight(rowH)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, y)
		row:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, y)
		row._name:SetText(it.display)
		row._right:SetText(T(it.right))
		H.fitRightTag(row)
		if it.sub and it.sub ~= "" then
			row._sub:SetText(it.sub)
			row._sub:Show()
		else
			row._sub:Hide()
		end

		if scrollTargetId and it.quest and it.quest.id == scrollTargetId then
			scrollTargetTop = -y
			scrollTargetH = rowH
		elseif S.dungeonScroll and dungeonsMode and it.pickKey and not scrollTargetId
			and (it.picked or (it.hasHere and not scrollTargetTop)) then
			scrollTargetTop = -y
		end
		H.indentRow(row, it)

		if row._icon.SetTexCoord then row._icon:SetTexCoord(0, 1, 0, 1) end
		if it.kind == "quest" or it.kind == "focusedQuest" then
			local st = (it.kind == "focusedQuest") and "active" or it.quest.status
			local qr = it.diffR or C_TITLE[1]
			local qg = it.diffG or C_TITLE[2]
			local qb = it.diffB or C_TITLE[3]
			if st == "available" then
				row._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
				if row._icon.SetDesaturated then row._icon:SetDesaturated(it.isGray == true) end
				if it.isGray then
					row._icon:SetVertexColor(0.68, 0.68, 0.68, 0.85)
				else
					row._icon:SetVertexColor(1, 1, 1, 1)
				end
				row._name:SetTextColor(qr, qg, qb)
				if it.isGray then
					row._right:SetTextColor(0.58, 0.56, 0.54)
				elseif it.quest.isChainStart then
					row._right:SetTextColor(1.0, 0.85, 0.36)
				elseif it.quest.isChain then
					row._right:SetTextColor(0.80, 0.88, 0.48)
				else
					row._right:SetTextColor(0.54, 0.84, 0.54)
				end
			elseif st == "active" then
				local isFocused = (it.kind == "focusedQuest") or (focusedId ~= nil and it.quest.id == focusedId)
				local isSelected = (not isFocused) and (S.trackerSelectedQuestId ~= nil and it.quest.id == S.trackerSelectedQuestId)
				row._icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
				if row._icon.SetDesaturated then row._icon:SetDesaturated((not isFocused) and (it.isGray == true)) end
				if it.isGray and not isFocused then
					row._icon:SetVertexColor(0.72, 0.72, 0.72, 0.90)
				else
					row._icon:SetVertexColor(1, 1, 1, 1)
				end
				if row._focusBtn then
					row._icon:Hide()
					row._focusBtn._questId = it.quest.id
					H.styleFocusButton(row._focusBtn, isFocused, isSelected, it.complete, it.isGray)
					row._focusBtn:Show()
				end
				row._name:SetTextColor(qr, qg, qb)
				local secs = it.timerQid and Core.getQuestTimeLeft(it.timerQid)
				if secs then
					H.setQuestTimerTag(row, it, secs)
				elseif isFocused then
					row._right:SetText(T(it.complete and L("Odak | Tamam", "Focus | Done") or L("Odakta", "Focused")))
					H.fitRightTag(row)
					if it.complete then
						row._right:SetTextColor(0.50, 0.98, 0.45)
					else
						row._right:SetTextColor(1.0, 0.86, 0.25)
					end
				elseif it.complete then
					row._right:SetTextColor(0.40, 0.95, 0.40)
				else
					row._right:SetTextColor(0.68, 0.84, 0.92)
				end
				if isFocused then
					row._pinned = true
					if row._hl then row._hl:Show() end
					if row._focusEdge then
						row._focusEdge:SetVertexColor(1.0, 0.84, 0.22, 0.98)
						row._focusEdge:Show()
					end
				elseif isSelected then
					row._pinned = true
					if row._hl then row._hl:Show() end
					if row._focusEdge then
						row._focusEdge:SetVertexColor(0.38, 0.84, 1.0, 0.92)
						row._focusEdge:Show()
					end
				end
			else
				row._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
				if row._icon.SetDesaturated then row._icon:SetDesaturated(true) end
				row._icon:SetVertexColor(0.65, 0.62, 0.58, 0.58)
				row._name:SetTextColor(0.62, 0.58, 0.52)
				row._right:SetTextColor(0.55, 0.51, 0.46)
			end
		elseif it.kind == "categoryHeader" then
			if it.isDungeonCat then
				setTextureOrAtlas(row._icon, it.isRaid and "Raid" or "Dungeon",
					it.isRaid and "Interface\\Minimap\\Raid_Icon" or "Interface\\Minimap\\Dungeon_Icon")
			elseif it.classToken and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[it.classToken] then
				local tc = CLASS_ICON_TCOORDS[it.classToken]
				row._icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
				if row._icon.SetTexCoord then
					row._icon:SetTexCoord(tc[1] + 0.015, tc[2] - 0.015, tc[3] + 0.015, tc[4] - 0.015)
				end
			else
				row._icon:SetTexture(it.icon or "Interface\\Icons\\Trade_BlackSmithing")
				if row._icon.SetTexCoord then row._icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			end
			if row._icon.SetDesaturated then row._icon:SetDesaturated(not it.hasHere) end
			row._icon:SetVertexColor(1, 1, 1, it.hasHere and 1 or 0.72)
			H.applyCategoryChrome(row, true, it.hasHere, it.expanded, false)
		elseif it.kind == "moreSteps" then
			row._icon:SetTexture(it.open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
			if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
			row._icon:SetVertexColor(1, 1, 1, 0.9)
			row._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
		elseif it.kind == "trackDungeon" then
			local art = H.RED_BUTTON[it.on and "close" or "expand"]
			setTextureOrAtlas(row._icon, art[1], art[3])
			if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
			row._icon:SetVertexColor(1, 1, 1, 1)
			row._name:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		elseif it.kind == "dungeonHeader" then
			setTextureOrAtlas(row._icon, "Dungeon", "Interface\\Minimap\\Dungeon_Icon")
			if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
			row._icon:SetVertexColor(1, 1, 1, 1)
			row._name:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		elseif it.kind == "zone" and it.activeCount and it.activeCount > 0 then
			row._icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
			if it.completeCount and it.completeCount > 0 then
				if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
				row._icon:SetVertexColor(1, 1, 1, 1)
				row._name:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
			else
				if row._icon.SetDesaturated then row._icon:SetDesaturated(true) end
				row._icon:SetVertexColor(0.58, 0.88, 1.0, 1)
				row._name:SetTextColor(1.0, 0.96, 0.82)
			end
			row._right:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		else
			row._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
			if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
			row._icon:SetVertexColor(1, 1, 1, 0.92)
			row._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
			row._right:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		end
		row:Show()
		y = y - rowH
		totalH = totalH + rowH
	end

	if #items == 0 then
		local msg
		if not Core.hasQuestTracker() then
			msg = L("Görev takibi için Questie gerekli.", "Install Questie for per-zone quest counts.")
		elseif dungeonsPending then
			msg = L("Zindan görevleri aranıyor...", "Looking up the dungeon quests...")
		elseif query ~= "" then
			msg = L("Aramaya uygun görev bulunamadı.", "No quests match your search.")
		elseif dungeonsMode then
			msg = lowCount > 0 and L("Kalan zindan görevlerinin tümü düşük seviyeli (gizli).", "All remaining dungeon quests are low-level (hidden).")
				or L("Questie bu karakter için zindan görevi bilmiyor.", "Questie knows no dungeon quests for this character.")
		elseif qSum and qSum.remaining == 0 then
			msg = qSum.isInstance
				and L("Bu zindandaki tüm görevler tamamlandı!", "All doable quests in this dungeon completed!")
				or L("Bu bölgedeki tüm görevler tamamlandı!", "All doable quests in this zone completed!")
		elseif qSum and hideLow and lowCount > 0 and (visAvail + visActive + visLocked) == 0 then
			msg = qSum.isInstance
				and L("Bu zindandaki kalan görevlerin tümü düşük seviyeli (gizli).", "All remaining quests in this dungeon are low-level (hidden).")
				or L("Bu bölgedeki kalan görevlerin tümü düşük seviyeli (gizli).", "All remaining quests in this zone are low-level (hidden).")
		elseif qSum and flt == "available" then
			msg = L("Hemen alınabilir görev yok. 'Tümü' veya 'Aktif' filtresine bak.", "No immediately available quests. Try 'All' or 'Active'.")
		elseif qSum and flt == "active" then
			msg = qSum.isInstance
				and L("Bu zindanda görev günlüğünde aktif görev yok.", "No active quests in your log for this dungeon.")
				or L("Bu bölgede görev günlüğünde aktif görev yok.", "No active quests in your log for this zone.")
		elseif qSum and flt == "locked" then
			msg = L("Ön görev bekleyen kilitli görev yok.", "No prerequisite-locked quests here.")
		elseif isContView and flt == "active" then
			msg = L("Bu kıtada görev günlüğünde aktif görev yok.", "No active quests in your log on this continent.")
		else
			msg = L("Eksik görevleri görmek için bir bölge aç.", "Open a zone to view missing quests.")
		end
		m._emptyText:SetText(T(msg))
		m._emptyText:Show()
	else
		m._emptyText:Hide()
	end

	local contentH = math.max(10, totalH + 6)
	m._scrollChild:SetHeight(contentH)
	m._syncScrollBar()

	-- Smoothly bring newly focused or Questie Tracker-selected quest row into view (one-shot, never fights manual scrolling)
	if scrollTargetTop and m._scroll and m._scroll.SetVerticalScroll then
		local viewH = (m._scroll.GetHeight and num(m._scroll:GetHeight())) or 300
		if viewH <= 20 then viewH = 300 end
		local maxScroll = math.max(0, contentH - viewH)
		-- A quest comes to the upper third, a dungeon's header to the top
		local desired = scrollTargetTop - (scrollTargetH and math.floor(math.max(0, (viewH - scrollTargetH) * 0.35)) or 2)
		desired = math.max(0, math.min(maxScroll, desired))
		m._scroll:SetVerticalScroll(desired)
		m._syncScrollBar()
		S.pendingScrollQuestId = nil
	end
	-- Dungeons still to be worked out may drop out of the list (nothing for this character): the place is found again then
	if not dungeonsPending then S.dungeonScroll = false end
end

local function refreshExploreList(mapID, analysis)
	local m = W.menu
	if not m then return end
	local sub = m._subBars.explore
	local query = (S.searchQuery or ""):lower():match("^%s*(.-)%s*$")

	if sub._clearBtn then
		sub._clearBtn:SetEnabled(ns.activeTarget ~= nil)
		sub._clearBtn:SetAlpha(ns.activeTarget and 1.0 or 0.45)
	end

	local items = {}
	if analysis and analysis.remaining > 0 then
		local px, py = Core.getPlayerPosOnMap(mapID)
		local ww, wh = Core.getMapWorldSize(mapID)
		local isTr = ns.isTr()
		for i = 1, #analysis.unexplored do
			local pt = analysis.unexplored[i]
			if query == "" or (pt.areaName and pt.areaName:lower():find(query, 1, true)) then
				local yd = (px and py) and Explore.estimateYards(px, py, pt.nx, pt.ny, ww, wh) or nil
				items[#items + 1] = {
					kind = "point",
					mapID = mapID,
					point = pt,
					plainName = pt.areaName,
					right = yd and (Explore.formatDistance(yd, isTr) or (tostring(yd) .. " yd")) or Explore.formatCoords(pt.nx, pt.ny),
					sortKey = yd or (i * 10000),
				}
			end
		end
		table.sort(items, function(a, b) return a.sortKey < b.sortKey end)
	elseif mapID and ns.CONTINENT_MAPS[mapID] then
		local cz = Explore.getContinentZones(mapID, ns.isForever)
		if cz then
			for i = 1, #cz do
				local zid = cz[i][1]
				local za = Core.getZoneAnalysis(zid)
				if za and za.remaining > 0 then
					local zName = Core.getMapName(zid)
					if query == "" or zName:lower():find(query, 1, true) then
						items[#items + 1] = {
							kind = "zone",
							zoneID = zid,
							plainName = zName,
							right = string.format("%d%% (%d/%d)", za.percent, za.explored, za.total),
							sortKey = za.percent,
						}
					end
				end
			end
			table.sort(items, function(a, b) return a.sortKey < b.sortKey end)
		end
	end

	hidePool(Pools.listRows)
	local holder = m._listHolder
	local y = -2
	for i = 1, #items do
		local it = items[i]
		local row = acquireListRow(i, holder)
		row._item = it
		local isActive = it.kind == "point" and ns.activeTarget
			and ns.activeTarget.mapID == it.mapID
			and ns.activeTarget.overlayKey == it.point.key
		row._pinned = isActive and true or false
		if row._hl then row._hl:SetShown(isActive) end
		row:SetHeight(25)
		if row._sub then row._sub:Hide() end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, y)
		row:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, y)
		local ic = H.getDiscoveryIcon()
		row._icon:SetTexture(ic.tex)
		if row._icon.SetTexCoord then row._icon:SetTexCoord(0, 1, 0, 1) end
		if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
		if isActive then
			row._icon:SetVertexColor(ic.ar, ic.ag, ic.ab, 1)
		else
			row._icon:SetVertexColor(ic.r, ic.g, ic.b, 1)
		end
		row._name:SetText(T(it.plainName))
		row._right:SetText(T(it.right))
		H.fitRightTag(row)
		if isActive then
			row._name:SetTextColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3])
			row._right:SetTextColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3])
		else
			row._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
			row._right:SetTextColor(0.76, 0.84, 0.90)
		end
		row:Show()
		y = y - 26
	end

	if #items == 0 then
		local msg = (query ~= "") and L("Aramaya uygun keşif noktası yok.", "No discovery points match your search.")
			or (analysis and analysis.remaining == 0) and L("Bu bölgedeki tüm noktalar açıldı!", "All discovery points in this zone explored!")
			or L("Keşif noktalarını görmek için bir bölge aç.", "Open a zone to see remaining discovery points.")
		m._emptyText:SetText(T(msg))
		m._emptyText:Show()
	else
		m._emptyText:Hide()
	end

	m._scrollChild:SetHeight(math.max(10, #items * 26 + 8))
	m._syncScrollBar()
end

function H.refreshProfessionsList(mapID, myProfs)
	local m = W.menu
	if not m then return end
	local sub = m._subBars and m._subBars.professions
	local profs = myProfs or Core.getPlayerProfessions()
	local onlyMine = ns.db and ns.db.onlyMyProfessions == true
	local flt = S.profFilter or (onlyMine and "mine" or "all")
	if flt == "mine" and not onlyMine then
		flt = "all"
	elseif flt == "all" and onlyMine then
		flt = "mine"
	end
	local query = (S.searchQuery or ""):lower():match("^%s*(.-)%s*$")

	if sub then
		styleNativeTextTab(sub._fltMine, flt == "mine", GREEN_RGB)
		styleNativeTextTab(sub._flt150, flt == "tier150", CYAN_RGB)
		styleNativeTextTab(sub._flt225, flt == "tier225", C_TITLE)
		styleNativeTextTab(sub._fltAll, flt == "all", C_PARCH)
	end

	local myFac = Core.getPlayerFactionBit()
	local playerMap = select(1, Core.getPlayerMapAndPos())
	local items = {}

	if ns.PROFESSION_NPCS then
		for zMapID, list in pairs(ns.PROFESSION_NPCS) do
			local zName = Core.getMapName(zMapID)
			for i = 1, #list do
				local pr = list[i]
				local facOk = (ns.db and ns.db.showOtherFactionProfessions) or (pr[6] == 3) or (pr[6] == myFac)
				local mineOk = (flt == "all") or (not onlyMine) or (profs[pr[4]] ~= nil)
				local kind = pr[5]
				local tierOk = true
				if flt == "tier150" then
					tierOk = (kind == "book" or kind == "expert")
				elseif flt == "tier225" then
					tierOk = (kind == "quest" or kind == "artisan" or kind == "spec")
				end

				if facOk and mineOk and tierOk then
					local pm = ns.PROF_META and ns.PROF_META[pr[4]]
					local pTr = pm and pm.tr or pr[4]
					local pEn = pm and pm.en or pr[4]
					local note = L(pr[7], pr[8]) or ""
					local matchQ = (query == "")
						or (pr[3] and pr[3]:lower():find(query, 1, true))
						or (pTr and pTr:lower():find(query, 1, true))
						or (pEn and pEn:lower():find(query, 1, true))
						or (zName and zName:lower():find(query, 1, true))
						or (note:lower():find(query, 1, true))

					if matchQ then
						local tag, tr, tg, tb
						if kind == "book" then
							tag, tr, tg, tb = L("150 Kitap", "150 Book"), 0.45, 0.88, 1.0
						elseif kind == "expert" then
							tag, tr, tg, tb = L("150 Usta", "150 Expert"), 0.45, 0.88, 1.0
						elseif kind == "quest" then
							tag, tr, tg, tb = L("225 Görev", "225 Quest"), 1.0, 0.84, 0.30
						elseif kind == "spec" then
							tag, tr, tg, tb = L("Uzmanlık", "Spec 225+"), 1.0, 0.72, 0.38
						else
							tag, tr, tg, tb = L("225 Usta", "225 Artisan"), 0.45, 0.90, 0.56
						end

						local learned = profs[pr[4]]
						local skillNote = learned
							and string.format(" |cff47e66b(%d/%d)|r", learned.rank, learned.maxRank)
							or ""
						local subLine = string.format(
							"%s (%s)  |cff776b5e|||r  %s%s",
							T(zName), Explore.formatCoords(pr[1], pr[2]), T(L(pTr, pEn)), skillNote
						)
						local inViewed = (zMapID == mapID)
						local inPlayer = (zMapID == playerMap)
						local tierRank = (kind == "book" or kind == "expert") and 1 or 2
						items[#items + 1] = {
							kind = "profession",
							mapID = zMapID,
							prof = pr,
							myProfs = profs,
							inViewed = inViewed,
							plainName = pr[3],
							sub = subLine,
							right = tag,
							tr = tr, tg = tg, tb = tb,
							sortZone = inViewed and 0 or (inPlayer and 1 or 2),
							sortTier = tierRank,
							sortProf = L(pTr, pEn),
						}
					end
				end
			end
		end
	end

	table.sort(items, function(a, b)
		if a.sortZone ~= b.sortZone then return a.sortZone < b.sortZone end
		if a.sortTier ~= b.sortTier then return a.sortTier < b.sortTier end
		if a.sortProf ~= b.sortProf then return a.sortProf < b.sortProf end
		return (a.plainName or "") < (b.plainName or "")
	end)

	hidePool(Pools.listRows)
	local holder = m._listHolder
	local y = -2
	local totalH = 4
	for i = 1, #items do
		local it = items[i]
		local row = acquireListRow(i, holder)
		local rowH = 36
		row._item = it
		local isActive = ns.activeTarget and ns.activeTarget.mapID == it.mapID
			and math.abs((ns.activeTarget.nx or -9) - it.prof[1]) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - it.prof[2]) < 0.005
		row._pinned = isActive and true or false
		if row._hl then row._hl:SetShown(isActive) end
		row:SetHeight(rowH)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, y)
		row:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, y)
		row._icon:SetTexture((ns.PROF_ICONS and ns.PROF_ICONS[it.prof[4]]) or "Interface\\Icons\\INV_Misc_Book_09")
		if row._icon.SetTexCoord then row._icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		if row._icon.SetDesaturated then row._icon:SetDesaturated(false) end
		row._icon:SetVertexColor(1, 1, 1, 1)
		row._name:SetText(T(it.plainName))
		if isActive then
			row._name:SetTextColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3])
		elseif it.inViewed then
			row._name:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		else
			row._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
		end
		row._right:SetText(T(it.right))
		H.fitRightTag(row)
		row._right:SetTextColor(it.tr, it.tg, it.tb)
		row._sub:SetText(it.sub)
		row._sub:Show()
		row:Show()
		y = y - rowH
		totalH = totalH + rowH
	end

	if #items == 0 then
		local msg
		if query ~= "" then
			msg = L("Aramaya uygun meslek NPC'si bulunamadı.", "No profession NPCs match your search.")
		elseif onlyMine and flt ~= "all" then
			msg = L(
				"Öğrendiğin mesleklere uygun 150/225 NPC yok.\nTüm meslekleri görmek için 'Tümü' filtresine tıkla.",
				"No 150/225 NPCs match your learned professions.\nClick 'All' to browse every profession."
			)
		else
			msg = L("Bu filtrede meslek NPC'si bulunamadı.", "No profession NPCs in this filter.")
		end
		m._emptyText:SetText(T(msg))
		m._emptyText:Show()
	else
		m._emptyText:Hide()
	end

	m._scrollChild:SetHeight(math.max(10, totalH + 6))
	m._syncScrollBar()
end

local function refreshQuestDetailContent()
	local m = W.menu
	local d = m and m._detailHolder
	local dq = S.detailQuest
	if not d or not dq then return end
	m._emptyText:Hide()

	local det = Core.getQuestDetails(dq.id, dq.mapID, true)
	local pLvl = Core.getPlayerLevel()
	local qName = (det and det.name) or Core.getQuestTitle(dq.id) or ("Quest #" .. tostring(dq.id))
	local qLvl = det and det.level
	local reqLvl = det and det.requiredLevel

	-- Determine primary navigation target (chain starter if locked, otherwise quest giver)
	local navLoc, navLabel = nil, qName
	local isLocked = (dq.status == "locked") or (det and not det.done and not det.active and det.chainRoot ~= nil)
	if isLocked and det and det.chainRoot and det.chainRoot.loc then
		navLoc = det.chainRoot.loc
		navLabel = navLoc.giverName and (det.chainRoot.name .. " (" .. navLoc.giverName .. ")") or det.chainRoot.name
	elseif det and det.startLoc then
		navLoc = det.startLoc
		navLabel = navLoc.giverName and (qName .. " (" .. navLoc.giverName .. ")") or qName
	end
	d._navLoc = navLoc
	d._navLabel = navLabel
	-- The mark on the map (H.getDetailGiver): not for a quest before it that is in the log, whose place is its target
	d._navQuest, d._navFor = nil, nil
	if navLoc and navLoc == (det.chainRoot and det.chainRoot.loc) then
		if not Core.isQuestInLog(det.chainRoot.id) then d._navQuest, d._navFor = det.chainRoot, qName end
	elseif navLoc then
		d._navQuest = { id = dq.id, name = qName, level = qLvl }
	end

	local navBtn = m._subBars and m._subBars.detail and m._subBars.detail._navBtn
	if navBtn then
		if navLoc then
			setCamelotButtonText(navBtn, isLocked and L("Zincir Başına Git", "Guide to Starter") or L("Navigasyon Başlat", "Start Navigation"))
			navBtn:SetAlpha(1.0)
		else
			setCamelotButtonText(navBtn, L("Sabit Konum Yok", "No Static Coord"))
			navBtn:SetAlpha(0.55)
		end
	end

	-- Icon + Title + Level/Status meta
	local qr, qg, qb, isGray = H.getQuestDifficultyColor(qLvl)
	if det and det.done then
		d._icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(false) end
		d._icon:SetVertexColor(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3], 1)
	elseif isLocked then
		d._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(true) end
		d._icon:SetVertexColor(0.68, 0.64, 0.56, 0.90)
	elseif det and det.active then
		d._icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(isGray == true) end
		d._icon:SetVertexColor(isGray and 0.72 or 1, isGray and 0.72 or 1, isGray and 0.72 or 1, 1)
	else
		d._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(isGray == true) end
		d._icon:SetVertexColor(isGray and 0.68 or 1, isGray and 0.68 or 1, isGray and 0.68 or 1, 1)
	end
	d._title:SetText(T(qName))
	d._title:SetTextColor(qr, qg, qb)

	local meta = {}
	if qLvl and qLvl > 0 then
		meta[#meta + 1] = rgbHex(qr, qg, qb) .. T(L("Seviye ", "Level ") .. tostring(qLvl)) .. "|r"
	end
	if reqLvl and reqLvl > 0 then
		meta[#meta + 1] = "|cffcbb998" .. T(L("Min ", "Min ") .. tostring(reqLvl)) .. "|r"
	end
	local statusStr = (det and det.done) and ("|cff47e66b" .. T(L("Tamamlandı", "Completed")) .. "|r")
		or (det and det.active) and ("|cffffd140" .. T(L("Aktif Görev", "In Quest Log")) .. "|r")
		or isLocked and ("|cffff9d47" .. T(L("Ön Görev Gerekli", "Prerequisite Needed")) .. "|r")
		or ("|cff47e66b" .. T(L("Alınabilir", "Available")) .. "|r")
	meta[#meta + 1] = statusStr
	meta[#meta + 1] = "|cff7c7266#" .. tostring(dq.id) .. "|r"
	d._meta:SetText(table.concat(meta, "  |cff776b5e|||r  "))

	local y = -48
	local function placeBlock(fs, text, r, g, b, padBottom)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", d, "TOPLEFT", 4, y)
		fs:SetPoint("TOPRIGHT", d, "TOPRIGHT", -4, y)
		fs:SetText(T(text))
		if r then fs:SetTextColor(r, g, b) end
		fs:Show()
		local h = (fs.GetStringHeight and num(fs:GetStringHeight())) or 14
		if h < 13 then h = 13 end
		y = y - h - (padBottom or 6)
	end

	-- 1. Quest Description / Objectives text
	if det and det.objectivesText and #det.objectivesText > 0 then
		placeBlock(d._descHeader, L("Görev Özeti", "Quest Summary"), C_TITLE[1], C_TITLE[2], C_TITLE[3], 3)
		placeBlock(d._descText, table.concat(det.objectivesText, "\n"), C_PARCH[1], C_PARCH[2], C_PARCH[3], 10)
	else
		d._descHeader:Hide()
		d._descText:Hide()
	end

	-- 2. Rewards (XP / Coin / Reputation)
	local rewParts = {}
	if det and det.xp and det.xp > 0 then
		rewParts[#rewParts + 1] = string.format("|cffb49cff%d XP|r", det.xp)
	end
	if det and det.money and det.money > 0 then
		local mStr = Core.formatMoney(det.money, true)
		if mStr then rewParts[#rewParts + 1] = mStr end
	end
	if det and det.repText and det.repText ~= "" then
		rewParts[#rewParts + 1] = "|cff7cb4ff" .. T(det.repText) .. "|r"
	end
	if #rewParts > 0 then
		placeBlock(d._rewHeader, L("Ödüller", "Rewards"), C_TITLE[1], C_TITLE[2], C_TITLE[3], 3)
		placeBlock(d._rewText, table.concat(rewParts, "   "), 1, 1, 1, 10)
	else
		d._rewHeader:Hide()
		d._rewText:Hide()
	end

	-- 3. Quest Giver & Turn-in NPC/Object Info
	placeBlock(d._locHeader, L("Görev Veren & Teslim", "Quest Giver & Turn-in"), C_TITLE[1], C_TITLE[2], C_TITLE[3], 4)
	local locLines = {}
	if isLocked and det and det.chainRoot and det.chainRoot.loc then
		local rl = det.chainRoot.loc
		local rName = rl.giverName or L("Başlangıç NPC", "Starter NPC")
		locLines[#locLines + 1] = "|cffffd866" .. T(L("Zincir Başı: ", "Chain Starter: ") .. det.chainRoot.name) .. "|r"
		locLines[#locLines + 1] = T(L("Veren: ", "Giver: ") .. rName .. " — " .. Core.getMapName(rl.mapID) .. " (" .. Explore.formatCoords(rl.nx, rl.ny) .. ")")
	elseif det and det.startLoc then
		local sl = det.startLoc
		local sName = sl.giverName and H.giverName(sl) or L("Görev Veren", "Quest Giver")
		local dNote = ""
		local px, py = Core.getPlayerPosOnMap(sl.mapID)
		if px and py then
			local ww, wh = Core.getMapWorldSize(sl.mapID)
			local yd = Explore.estimateYards(px, py, sl.nx, sl.ny, ww, wh)
			if yd then
				dNote = "  |cff9de89d(~" .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd")) .. ")|r"
			end
		end
		locLines[#locLines + 1] = T(L("Veren: ", "Giver: ") .. sName)
		locLines[#locLines + 1] = "|cffb9d4f2" .. T(Core.getMapName(sl.mapID) .. " (" .. Explore.formatCoords(sl.nx, sl.ny) .. ")") .. "|r" .. dNote
	else
		locLines[#locLines + 1] = "|cff92887b" .. T(L("Haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "No static map starter (may start from an item/drop).")) .. "|r"
	end

	local showFinishBtn = false
	if det and det.finishLoc then
		local fl = det.finishLoc
		local fName = fl.giverName or L("Teslim NPC", "Turn-in NPC")
		local sameAsStart = det.startLoc and det.startLoc.giverName == fl.giverName
			and det.startLoc.mapID == fl.mapID
			and math.abs((det.startLoc.nx or 0) - fl.nx) < 0.01
			and math.abs((det.startLoc.ny or 0) - fl.ny) < 0.01
		if not sameAsStart then
			locLines[#locLines + 1] = "|cffffe28a" .. T(L("Teslim: ", "Turn-in: ") .. fName .. " — " .. Core.getMapName(fl.mapID) .. " (" .. Explore.formatCoords(fl.nx, fl.ny) .. ")") .. "|r"
			d._finishLoc = fl
			d._finishLabel = L("Teslim: ", "Turn in: ") .. qName .. (fl.giverName and (" (" .. fl.giverName .. ")") or "")
			showFinishBtn = true
		else
			locLines[#locLines + 1] = "|cff92887b" .. T(L("Teslim: Aynı NPC (", "Turn-in: Same NPC (") .. fName .. ")") .. "|r"
			d._finishLoc = nil
		end
	else
		d._finishLoc = nil
	end
	placeBlock(d._locText, table.concat(locLines, "\n"), C_PARCH[1], C_PARCH[2], C_PARCH[3], showFinishBtn and 6 or 10)

	if showFinishBtn and d._finishBtn then
		d._finishBtn:ClearAllPoints()
		d._finishBtn:SetPoint("TOPLEFT", d, "TOPLEFT", 4, y)
		d._finishBtn:Show()
		y = y - 26
	elseif d._finishBtn then
		d._finishBtn:Hide()
	end

	-- 4. Clickable Quest Chain (Prerequisites + Next Steps)
	local chainItems = {}
	if det and det.preQuests and #det.preQuests > 0 then
		for i = 1, #det.preQuests do
			local pq = det.preQuests[i]
			chainItems[#chainItems + 1] = {
				id = pq.id,
				name = pq.name,
				level = pq.level,
				prefix = L("Ön: ", "Pre: "),
				tag = pq.done and L("Tamam", "Done") or (pq.active and L("Aktif", "Active") or L("Eksik", "Missing")),
				tagColor = pq.done and GREEN_RGB or (pq.active and ACTIVE_RGB or { 1.0, 0.45, 0.35 }),
			}
		end
	end
	if det and det.nextChain and #det.nextChain > 0 then
		for i = 1, math.min(#det.nextChain, 5) do
			local nq = det.nextChain[i]
			chainItems[#chainItems + 1] = {
				id = nq.id,
				name = nq.name,
				level = nq.level,
				prefix = L("Sonraki: ", "Next: "),
				tag = "",
				tagColor = C_MUTED,
			}
		end
	end

	hidePool(d._chainRows)
	if #chainItems > 0 then
		local hdr = (det and det.preMode == "any" and #det.preQuests > 1)
			and L("Görev Zinciri (Ön görevlerden biri)", "Quest Chain (Any prerequisite)")
			or L("Görev Zinciri (Tıkla -> Detay)", "Quest Chain (Click -> Details)")
		placeBlock(d._chainHeader, hdr, C_TITLE[1], C_TITLE[2], C_TITLE[3], 4)
		for i = 1, #chainItems do
			local ci = chainItems[i]
			local r = d._chainRows[i]
			if not r then
				r = CreateFrame("Button", nil, d)
				r:SetHeight(22)
				local hl = r:CreateTexture(nil, "BACKGROUND")
				hl:SetAllPoints(r)
				if atlasExists("questlog-quest-glow-yellow") and setAtlas(hl, "questlog-quest-glow-yellow", false) then
					hl:SetBlendMode("ADD")
					hl:SetAlpha(0.45)
				else
					hl:SetTexture(WHITE)
					hl:SetVertexColor(1, 0.85, 0.42, 0.16)
				end
				hl:Hide()
				r._hl = hl
				local lbl = makeText(r, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
				lbl:SetPoint("LEFT", 4, 0)
				lbl:SetPoint("RIGHT", -52, 0)
				lbl:SetJustifyH("LEFT")
				if lbl.SetWordWrap then lbl:SetWordWrap(false) end
				r._lbl = lbl
				local tg = makeText(r, 10, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
				tg:SetPoint("RIGHT", -4, 0)
				tg:SetWidth(48)
				tg:SetJustifyH("RIGHT")
				r._tg = tg
				r:SetScript("OnEnter", function(self) if self._hl then self._hl:Show() end end)
				r:SetScript("OnLeave", function(self) if self._hl then self._hl:Hide() end end)
				r:SetScript("OnClick", function(self)
					if not self._qid or Core.tryLinkQuestToChat(self._qid) then return end
					if Core.isQuestInLog(self._qid) then
						if W.menu then W.menu:Hide() end
						if Core.openQuestDetails(self._qid) then
							S.returnToMenu = { tab = "quests", scroll = 0 }
						end
					else
						openInPanelQuestDetail(self._qid, dq.mapID, nil, true)
					end
				end)
				d._chainRows[i] = r
			end
			r._qid = ci.id
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", d, "TOPLEFT", 2, y)
			r:SetPoint("TOPRIGHT", d, "TOPRIGHT", -2, y)
			local lp = (ci.level and ci.level > 0) and ("[" .. tostring(ci.level) .. "] ") or ""
			local cr, cg, cb = H.getQuestDifficultyColor(ci.level)
			r._lbl:SetText(T(ci.prefix) .. rgbHex(cr, cg, cb) .. T(lp .. (ci.name or ("#" .. tostring(ci.id)))) .. "|r")
			r._lbl:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
			r._tg:SetText(T(ci.tag))
			r._tg:SetTextColor(ci.tagColor[1], ci.tagColor[2], ci.tagColor[3])
			r:Show()
			y = y - 23
		end
	else
		d._chainHeader:Hide()
	end

	local totalH = math.max(120, math.abs(y) + 16)
	d:SetHeight(totalH)
	m._scrollChild:SetHeight(totalH)
	m._syncScrollBar()
end

openInPanelQuestDetail = function(questId, mapID, status, pushHistory, savedScroll)
	if not questId then return false end
	local m = W.menu
	if not m then return false end
	if pushHistory and S.detailQuest then
		S.detailHistory = S.detailHistory or {}
		S.detailHistory[#S.detailHistory + 1] = S.detailQuest
	elseif not pushHistory then
		S.detailHistory = {}
		S.detailReturnScroll = savedScroll or 0
		S.detailReturnCont = H.getShownContinent()
	end
	S.detailQuest = {
		id = questId,
		mapID = mapID or (WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()),
		status = status,
	}
	if m._subBars then
		m._subBars.quests:Hide()
		m._subBars.explore:Hide()
		if m._subBars.professions then m._subBars.professions:Hide() end
		m._subBars.settings:Hide()
		if m._subBars.detail then m._subBars.detail:Show() end
	end
	H.layoutSubArea(false)
	if m._listHolder then m._listHolder:Hide() end
	if m._settingsHolder then m._settingsHolder:Hide() end
	if m._detailHolder then m._detailHolder:Show() end
	if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
	hideHoverRegion()
	refreshQuestDetailContent()
	H.syncGiverMark()
	-- The Dungeons list has quests from all over the world: the map goes to the one who gives this one
	local loc = S.questFilter == "dungeons" and H.getDetailGiver()
	if loc and not (InCombatLockdown and InCombatLockdown()) then Core.showMap(loc.mapID) end
	return true
end

closeInPanelQuestDetail = function()
	local m = W.menu
	if S.detailHistory and #S.detailHistory > 0 then
		local prev = table.remove(S.detailHistory)
		S.detailQuest = prev
		if m and m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
		refreshQuestDetailContent()
		H.syncGiverMark()
		return
	end
	-- The map went to another continent, whose dungeons are others: the quest is looked up in the list anew
	if S.questFilter == "dungeons" and S.detailQuest and H.getShownContinent() ~= S.detailReturnCont then
		S.pendingScrollQuestId, S.detailReturnScroll = S.detailQuest.id, nil
	end
	S.detailQuest = nil
	S.detailHistory = nil
	if not m then return end
	if m._detailHolder then m._detailHolder:Hide() end
	if m._subBars then
		if m._subBars.detail then m._subBars.detail:Hide() end
		m._subBars.quests:SetShown((S.activeTab or "quests") == "quests")
		m._subBars.explore:SetShown(S.activeTab == "explore")
		if m._subBars.professions then m._subBars.professions:SetShown(S.activeTab == "professions") end
		m._subBars.settings:SetShown(S.activeTab == "settings")
	end
	H.layoutSubArea((S.activeTab or "quests") == "quests")
	if m._listHolder then m._listHolder:SetShown(S.activeTab ~= "settings") end
	if m._settingsHolder then m._settingsHolder:SetShown(S.activeTab == "settings") end
	updateMenuContent()
	if S.detailReturnScroll and S.detailReturnScroll > 0 and m._scroll and m._scroll.SetVerticalScroll then
		m._scroll:SetVerticalScroll(S.detailReturnScroll)
	end
	S.detailReturnScroll = nil
end

local function buildQuestDetailHolder(parent)
	local d = CreateFrame("Frame", nil, parent)
	d:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, 0)
	d:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, 0)
	d:SetHeight(240)
	d:Hide()
	d._chainRows = {}

	local ico = d:CreateTexture(nil, "ARTWORK")
	ico:SetSize(18, 18)
	ico:SetPoint("TOPLEFT", 2, -4)
	d._icon = ico

	local title = makeText(d, 13, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	title:SetPoint("TOPLEFT", 24, -4)
	title:SetPoint("TOPRIGHT", -4, -4)
	title:SetJustifyH("LEFT")
	if title.SetWordWrap then title:SetWordWrap(true) end
	d._title = title

	local meta = makeText(d, 10, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	meta:SetPoint("TOPLEFT", 4, -26)
	meta:SetPoint("TOPRIGHT", -4, -26)
	meta:SetJustifyH("LEFT")
	d._meta = meta

	makeQuestLogDivider(d, -42)

	local function makeDetailFS(size, r, g, b)
		local fs = makeText(d, size, FONT, r, g, b)
		fs:SetJustifyH("LEFT")
		if fs.SetWordWrap then fs:SetWordWrap(true) end
		fs:Hide()
		return fs
	end

	d._descHeader = makeDetailFS(11, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._descText   = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._rewHeader  = makeDetailFS(11, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._rewText    = makeDetailFS(11, 1, 1, 1)
	d._locHeader  = makeDetailFS(11, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._locText    = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._chainHeader = makeDetailFS(11, C_TITLE[1], C_TITLE[2], C_TITLE[3])

	local finBtn = makeCamelotButton(d, 132, 20, L("Teslime Git", "Guide to Turn-in"), function()
		if d._finishLoc then
			Core.setWaypoint(d._finishLoc.mapID, d._finishLoc.nx, d._finishLoc.ny, d._finishLabel, nil)
			Core.showMap(d._finishLoc.mapID)
		end
	end)
	finBtn:Hide()
	d._finishBtn = finBtn

	return d
end

local function refreshSettingsContent()
	local m = W.menu
	local s = m and m._settingsHolder
	if not s or not ns.db then return end
	m._emptyText:Hide()
	for i = 1, #s._checks do
		local cb = s._checks[i]
		cb:SetChecked(ns.db[cb._key] == true)
	end
	if s._tomtomCheck then
		s._tomtomCheck:SetChecked(Core.usingTomTom())
	end
	for i = 1, #s._swatches do
		local sw = s._swatches[i]
		local active = ns.db.tintPreset == sw._preset
		if sw._glow then sw._glow:SetShown(active) end
		if sw._label then
			if active then sw._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
			else sw._label:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3]) end
		end
	end
	if s._iconBtns then
		local curIcon = ns.db.discoveryIcon or "logo"
		for i = 1, #s._iconBtns do
			local ib = s._iconBtns[i]
			local active = curIcon == ib._iconKey
			if ib._glow then ib._glow:SetShown(active) end
			if ib._label then
				if active then ib._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
				else ib._label:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3]) end
			end
		end
	end
	if s._arrowBtns then
		local curArrow = ns.db.arrowStyle or "crest3d"
		for i = 1, #s._arrowBtns do
			local ab = s._arrowBtns[i]
			local active = curArrow == ab._arrowKey
			if ab._glow then ab._glow:SetShown(active) end
			if ab._label then
				if active then ab._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
				else ab._label:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3]) end
			end
		end
	end
	if s._scaleText then
		s._scaleText:SetText(string.format("%d%%", math.floor((ns.db.mapScale or 1) * 100 + 0.5)))
	end
	if s._infoScaleText then
		s._infoScaleText:SetText(string.format("%d%%", math.floor((ns.db.infoBarScale or 1) * 100 + 0.5)))
	end
	if s._lettersBtn then
		setCamelotButtonText(s._lettersBtn, ns.realLetters
			and L("Harf: Gerçek", "Letters: TR")
			or L("Harf: s g i", "Letters: ASCII"))
	end
	m._scrollChild:SetHeight(s._contentH or 380)
	m._syncScrollBar()
end

updateMenuContent = function()
	local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	if not S.hoverZoneID then
		updateZoneInfoBar(mapID, false)
	end

	if W.mapBtn and W.mapBtn._activeGlow then
		W.mapBtn._activeGlow:SetShown(W.menu and W.menu:IsShown() or false)
	end

	local m = W.menu
	if not m or not m:IsShown() then return end

	local analysis = mapID and Core.getZoneAnalysis(mapID) or nil
	local isContMap = mapID and ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[mapID] or false
	local qSum = (mapID and not isContMap) and Core.getZoneQuestSummary(mapID) or nil
	local info = mapID and Core.getZoneInfo(mapID) or nil
	local minL, maxL = Core.getZoneLevels(mapID)

	-- Inside a dungeon/raid (no WoW UiMap -> WorldMap opens on Azeroth 947), surface the current instance's quests
	local instSum = nil
	if not qSum and ((not mapID) or mapID == 947 or mapID == 946 or (not isContMap and not analysis and not info)) then
		instSum = Core.getInstanceQuestSummary and Core.getInstanceQuestSummary() or nil
		if instSum then
			qSum = instSum
		end
	end

	-- Sync scrollChild width to actual visible scroll width
	local sw = m._scroll and m._scroll.GetWidth and num(m._scroll:GetWidth())
	if sw and sw > 120 and sw < 600 then
		m._scrollChild:SetWidth(sw - 2)
	else
		m._scrollChild:SetWidth(288)
	end

	local tab = S.activeTab or ((Core.hasQuestTracker() or instSum) and "quests" or "explore")
	local myProfs = (tab == "professions") and Core.getPlayerProfessions() or nil

	-- Top Blizzard count capsule (exact match to Blizzard's "Quests: 40/40" Quest Log counter!)
	if m._countText then
		local curQ, maxQ = Core.getQuestLogCounts()
		m._countText:SetText(string.format("|cffffd100%s|r |cffffffff%d/%d|r", T(L("Görev:", "Quests:")), curQ, maxQ))
	end

	-- Sculpted Zone Header inside the well (mirrors "Stranglethorn Vale" header in QuestMapFrame)
	if tab == "professions" then
		m._zoneTitle:SetText(T(L("Meslekler (150 Kitap & 225+)", "Professions (150 Books & 225+)")))
		m._zoneLevel:SetText(T(ns.db and ns.db.onlyMyProfessions and L("Bende", "Mine") or L("Tümü", "All")))
		m._zoneLevel:SetTextColor(ns.db and ns.db.onlyMyProfessions and GREEN_RGB[1] or C_TITLE[1],
			ns.db and ns.db.onlyMyProfessions and GREEN_RGB[2] or C_TITLE[2],
			ns.db and ns.db.onlyMyProfessions and GREEN_RGB[3] or C_TITLE[3])

		local pSummary = {}
		if myProfs and ns.PROF_META then
			for pk, pInfo in pairs(myProfs) do
				local pm = ns.PROF_META[pk]
				if pm then
					pSummary[#pSummary + 1] = {
						name = L(pm.tr, pm.en),
						text = string.format("|cffedd9ad%s|r |cff47e66b%d|r", T(L(pm.tr, pm.en)), pInfo.rank),
					}
				end
			end
			table.sort(pSummary, function(a, b) return a.name < b.name end)
		end
		if #pSummary > 0 then
			local pOut = {}
			for i = 1, #pSummary do pOut[i] = pSummary[i].text end
			m._metaLine:SetText(table.concat(pOut, "  |cff8f8275|||r  "))
			m._metaLine:SetTextColor(1, 1, 1)
		else
			m._metaLine:SetText(T(L("Öğrenilmiş 150/225 meslek bulunamadı.", "No learned 150/225 professions detected.")))
			m._metaLine:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
		end
	else
		local showInstHeader = (instSum ~= nil) and (tab == "quests" or (S.detailQuest and m._detailHolder and m._detailHolder:IsShown()))
		if showInstHeader then
			m._zoneTitle:SetText(T(instSum.instanceName or (mapID and Core.getMapName(mapID)) or "Azeroth"))
			if instSum.minLvl and instSum.maxLvl then
				local r, g, b = Explore.levelColor(instSum.minLvl, instSum.maxLvl, Core.getPlayerLevel())
				local lv = (instSum.minLvl == instSum.maxLvl) and tostring(instSum.minLvl) or (instSum.minLvl .. "-" .. instSum.maxLvl)
				m._zoneLevel:SetText("Lv " .. lv)
				m._zoneLevel:SetTextColor(r, g, b)
			else
				m._zoneLevel:SetText("")
			end

			local metaParts = {}
			if not instSum.fromLogOnly then
				local qr, qg, qb = Explore.questProgressColor(instSum.completed, instSum.total)
				metaParts[#metaParts + 1] = string.format("%s %s%d/%d (%d%%)|r", QUEST_ICON_TAG, rgbHex(qr, qg, qb), instSum.completed, instSum.total, instSum.percent)
			else
				metaParts[#metaParts + 1] = string.format("%s |cffffd140%s|r", QUEST_ICON_TAG, T(string.format(L("%d aktif görev", "%d active quests"), instSum.active)))
			end
			metaParts[#metaParts + 1] = "|cffedd9ad" .. T(instSum.isRaid and L("Baskın", "Raid") or L("Zindan", "Dungeon")) .. "|r"
			if instSum.entranceMapID then
				metaParts[#metaParts + 1] = "|cffcbb998" .. T(Core.getMapName(instSum.entranceMapID)) .. "|r"
			end
			m._metaLine:SetText(table.concat(metaParts, "  |cff8f8275|||r  "))
			m._metaLine:SetTextColor(1, 1, 1)
		else
			m._zoneTitle:SetText(T(mapID and Core.getMapName(mapID) or "Azeroth"))
			if minL and maxL then
				local r, g, b = Explore.levelColor(minL, maxL, Core.getPlayerLevel())
				local lv = (minL == maxL) and tostring(minL) or (minL .. "-" .. maxL)
				m._zoneLevel:SetText("Lv " .. lv)
				m._zoneLevel:SetTextColor(r, g, b)
			else
				m._zoneLevel:SetText("")
			end

			local metaParts = {}
			if info and info.fishMin then
				local skill = Core.getPlayerFishingSkill()
				local r, g, b = Explore.fishingColor(info.fishMin, info.fishMax, skill)
				metaParts[#metaParts + 1] = string.format("%s %s%d (%d)|r", FISH_ICON_TAG, rgbHex(r, g, b), info.fishMin, info.fishMax or info.fishMin)
			end
			if qSum and qSum.total and qSum.total > 0 then
				local qr, qg, qb = Explore.questProgressColor(qSum.completed, qSum.total)
				metaParts[#metaParts + 1] = string.format("%s %s%d/%d (%d%%)|r", QUEST_ICON_TAG, rgbHex(qr, qg, qb), qSum.completed, qSum.total, qSum.percent)
			end
			if analysis then
				local hex = (analysis.remaining == 0) and "|cff47e66b" or "|cffffd140"
				metaParts[#metaParts + 1] = string.format("%s %s%d/%d (%d%%)|r", H.getDiscoveryIconTag(13), hex, analysis.explored, analysis.total, analysis.percent)
			end
			if #metaParts > 0 then
				m._metaLine:SetText(table.concat(metaParts, "  |cff8f8275|||r  "))
				m._metaLine:SetTextColor(1, 1, 1)
			else
				local summary = Core.getWorldSummary()
				if summary then
					m._metaLine:SetText(T(string.format(
						L("Azeroth: %d/%d (%%%d) | %d/%d bölge", "Azeroth: %d/%d (%d%%) | %d/%d zones"),
						summary.explored, summary.total, summary.percent, summary.doneZones, summary.totalZones
					)))
				else
					m._metaLine:SetText(T(L("Bölge seçerek görevleri ve keşfi incele.", "Select a zone to inspect quests & exploration.")))
				end
				m._metaLine:SetTextColor(C_MUTED[1], C_MUTED[2], C_MUTED[3])
			end
		end
	end

	if m._tabs then
		setCamelotButtonText(m._tabs.quests, qSum
			and string.format(L("Görev (%d)", "Quests (%d)"), qSum.remaining)
			or L("Görevler", "Quests"))
		setCamelotButtonText(m._tabs.explore, analysis
			and string.format(L("Keşif (%d)", "Explore (%d)"), analysis.remaining)
			or L("Keşif", "Explore"))
	end

	if S.detailQuest and m._detailHolder and m._detailHolder:IsShown() then
		refreshQuestDetailContent()
	elseif tab == "quests" then
		refreshQuestsList(mapID, qSum)
	elseif tab == "explore" then
		refreshExploreList(mapID, analysis)
	elseif tab == "professions" then
		H.refreshProfessionsList(mapID, myProfs)
	else
		refreshSettingsContent()
	end
	H.syncGiverMark()
end

local function buildTopToolbar(m)
	local bar = CreateFrame("Frame", nil, m)
	bar:SetPoint("TOPLEFT", m, "TOPLEFT", 6, -3)
	bar:SetPoint("TOPRIGHT", m, "TOPRIGHT", -4, -3)
	bar:SetHeight(22)

	-- 3. Native Blizzard Settings Gear button (exact same far-right slot as QuestMapFrame's gear!)
	local gear = CreateFrame("Button", nil, bar)
	gear:SetSize(22, 22)
	gear:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	gear:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local gTex = gear:CreateTexture(nil, "ARTWORK")
	gTex:SetPoint("CENTER")
	gTex:SetSize(19, 19)
	if not (atlasExists("questlog-icon-setting") and setAtlas(gTex, "questlog-icon-setting", false)) then
		gTex:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	end
	local gHl = gear:CreateTexture(nil, "HIGHLIGHT")
	gHl:SetAllPoints(gTex)
	gHl:SetTexture(WHITE)
	gHl:SetVertexColor(1, 0.85, 0.4, 0.25)
	gHl:SetBlendMode("ADD")
	gear:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			m:Hide()
		else
			setActiveTab((S.activeTab == "settings") and (Core.hasQuestTracker() and "quests" or "explore") or "settings")
		end
	end)
	gear:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:ClearLines()
		GameTooltip:AddLine(T(L("Navigator Forever Ayarları", "Navigator Forever Settings")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		GameTooltip:AddLine(T(L("Sol tık: Ayarlar | Sağ tık: Blizzard Görev Günlüğü", "Left-click: Settings | Right-click: Blizzard Quest Log")), C_PARCH[1], C_PARCH[2], C_PARCH[3])
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	-- 2. Native Blizzard Quest Log count capsule (exact 22px octagonal frame matching "Quests: 40/40"!)
	local cnt = CreateFrame("Button", nil, bar)
	cnt:SetSize(104, 22)
	cnt:SetPoint("RIGHT", gear, "LEFT", -3, 0)

	local cBg = cnt:CreateTexture(nil, "BACKGROUND", nil, -1)
	cBg:SetPoint("TOPLEFT", 3, -2)
	cBg:SetPoint("BOTTOMRIGHT", -3, 2)
	cBg:SetTexture(WHITE)
	cBg:SetVertexColor(0.04, 0.03, 0.02, 0.78)

	local cL = cnt:CreateTexture(nil, "BORDER")
	local cR = cnt:CreateTexture(nil, "BORDER")
	local cC = cnt:CreateTexture(nil, "BORDER")

	local cHl = cnt:CreateTexture(nil, "HIGHLIGHT")
	cHl:SetPoint("TOPLEFT", 3, -2)
	cHl:SetPoint("BOTTOMRIGHT", -3, 2)
	cHl:SetTexture(WHITE)
	cHl:SetVertexColor(1, 0.85, 0.45, 0.14)
	cHl:SetBlendMode("ADD")

	local cText = makeText(cnt, 12, FONT, 1, 1, 1)
	cText:SetPoint("CENTER", 0, 0)
	m._countText = cText
	m._countBtn = cnt

	cnt:SetScript("OnClick", function()
		m:Hide()
	end)
	cnt:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		local curQ, maxQ = Core.getQuestLogCounts()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:ClearLines()
		GameTooltip:AddLine(T(string.format(L("Görev Günlüğü: %d/%d", "Quest Log: %d/%d"), curQ, maxQ)), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		GameTooltip:AddLine(T(L("Tıkla: Blizzard Görev Günlüğüne geç (Esc)", "Click: Switch to Blizzard Quest Log (Esc)")), C_PARCH[1], C_PARCH[2], C_PARCH[3])
		GameTooltip:Show()
	end)
	cnt:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	-- 1. Native Blizzard SearchBoxTemplate (22px tall, stretches cleanly right up to the count capsule!)
	local eb = nil
	if hasQuestLogArt() then
		local ok, box = pcall(CreateFrame, "EditBox", nil, bar, "SearchBoxTemplate")
		if ok and box then
			eb = box
			eb:SetHeight(22)
			eb:SetPoint("LEFT", bar, "LEFT", 6, 0)
			eb:SetPoint("RIGHT", cnt, "LEFT", -6, 0)
			eb:SetAutoFocus(false)
			if eb.SetMaxLetters then eb:SetMaxLetters(48) end
			if eb.HookScript then
				eb:HookScript("OnTextChanged", function(self)
					if S.suppressSearchUpdate then return end
					S.searchQuery = self:GetText() or ""
					updateMenuContent()
				end)
				eb:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
				eb:HookScript("OnEnterPressed", function(self) self:ClearFocus() end)
			end
		end
	end
	if not eb then
		local wrap = CreateFrame("Frame", nil, bar, BD)
		wrap:SetHeight(22)
		wrap:SetPoint("LEFT", bar, "LEFT", 4, 0)
		wrap:SetPoint("RIGHT", cnt, "LEFT", -4, 0)
		styleTranslucentPill(wrap)
		eb = CreateFrame("EditBox", nil, wrap)
		eb:SetPoint("TOPLEFT", 6, -2)
		eb:SetPoint("BOTTOMRIGHT", -6, 2)
		eb:SetFont(H.getUiFont(), 12, "")
		eb:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
		eb:SetAutoFocus(false)
		local ph = makeText(wrap, 11, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
		ph:SetPoint("LEFT", 6, 0)
		eb._placeholder = ph
		eb:SetScript("OnTextChanged", function(self)
			if S.suppressSearchUpdate then return end
			local t = self:GetText() or ""
			S.searchQuery = t
			ph:SetShown(t == "")
			updateMenuContent()
		end)
		eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	end
	m._searchBox = eb

	-- Copy the exact 3-slice beveled border from Blizzard's SearchBoxTemplate so Görev: 40/40 matches Quests: 40/40 pixel-for-pixel!
	local function applyBoxPiece(dst, src, fallbackAtlas)
		if src and (type(src) == "table" or type(src) == "userdata") then
			if src.GetAtlas then
				local okA, a = pcall(src.GetAtlas, src)
				if okA and type(a) == "string" and a ~= "" and setAtlas(dst, a, false) then
					return true
				end
			end
			if src.GetTexture and src.GetTexCoord then
				local okT, tex = pcall(src.GetTexture, src)
				local okC, ulx, uly, llx, lly, urx, ury, lrx, lry = pcall(src.GetTexCoord, src)
				if okT and tex and okC and type(ulx) == "number" then
					dst:SetTexture(tex)
					if dst.SetTexCoord then dst:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry) end
					return true
				end
			end
		end
		if fallbackAtlas and atlasExists(fallbackAtlas) then
			return setAtlas(dst, fallbackAtlas, false)
		end
		return false
	end

	local srcL = eb and (type(eb.Left) == "table" or type(eb.Left) == "userdata") and eb.Left or nil
	local srcM = eb and (type(eb.Middle) == "table" or type(eb.Middle) == "userdata") and eb.Middle or nil
	local srcR = eb and (type(eb.Right) == "table" or type(eb.Right) == "userdata") and eb.Right or nil
	local okL = applyBoxPiece(cL, srcL, "common-search-border-left")
	local okM = applyBoxPiece(cC, srcM, "common-search-border-middle")
	local okR = applyBoxPiece(cR, srcR, "common-search-border-right")

	if okL and okM and okR then
		local capW = (srcL and srcL.GetWidth and num(srcL:GetWidth())) or 8
		if capW < 5 or capW > 14 then capW = 8 end
		cL:SetPoint("LEFT", cnt, "LEFT", 0, 0)
		cL:SetSize(capW, 22)
		cR:SetPoint("RIGHT", cnt, "RIGHT", 0, 0)
		cR:SetSize(capW, 22)
		cC:SetPoint("LEFT", cL, "RIGHT", 0, 0)
		cC:SetPoint("RIGHT", cR, "LEFT", 0, 0)
		cC:SetHeight(22)
	else
		-- Crisp 1px antique bronze border fallback (e.g. Classic Era)
		cL:Hide(); cC:Hide(); cR:Hide()
		local lines = edgeLines(cnt, 0, 1)
		for i = 1, 4 do
			lines[i]:SetVertexColor(C_BRONZE3[1], C_BRONZE3[2], C_BRONZE3[3], 0.85)
		end
	end
end

local function buildSettingsHolder(parent)
	local s = CreateFrame("Frame", nil, parent)
	s:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, 0)
	s:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, 0)
	s:Hide()
	s._checks = {}
	s._swatches = {}
	s._iconBtns = {}
	s._arrowBtns = {}

	local y = -4
	local function addHeader(text)
		local fs = makeText(s, 11, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
		fs:SetPoint("TOPLEFT", s, "TOPLEFT", 2, y)
		fs:SetText(T(text))
		makeQuestLogDivider(s, y - 14)
		y = y - 22
	end

	local function addCheck(key, labelText, affectsFog)
		local cb = makeCamelotCheck(s, labelText, function(self)
			if not ns.db then return end
			ns.db[key] = self:GetChecked() and true or false
			if key == "onlyMyProfessions" then
				if ns.db.onlyMyProfessions and S.profFilter == "all" then
					S.profFilter = "mine"
				elseif not ns.db.onlyMyProfessions and S.profFilter == "mine" then
					S.profFilter = "all"
				end
			end
			if affectsFog then Core.refreshFog() end
			UI.refreshAll()
		end)
		cb:SetPoint("TOPLEFT", 2, y)
		cb._key = key
		s._checks[#s._checks + 1] = cb
		y = y - 23
	end

	addHeader(L("Keşif & Harita Sisi", "Exploration & Fog of War"))
	addCheck("showDiscovery",    L("Keşif Noktaları (Harita Açma)", "Discovery Points (Explore Pins)"))
	addCheck("showExploredPins", L("Açılmış Noktaları da Göster", "Also Show Explored Points"))
	addCheck("showRegionHover",  L("Üzerine Gelince Alanı Vurgula", "Highlight Area on Hover"))
	addCheck("autoNextWaypoint", L("Otomatik Sıradaki Keşif Turu", "Auto-Next Explorer Tour"))
	addCheck("revealFog",        L("Harita Sisini Kaldır", "Reveal Unexplored Fog"), true)
	addCheck("tintFog",          L("Açılmamış Alanı Tonla", "Tint Unexplored Areas"), true)

	-- Sculpted Camelot color preset chips (zero flat rectangles!)
	local sx = 2
	for j = 1, #ns.TINT_ORDER do
		local pk = ns.TINT_ORDER[j]
		local preset = ns.TINT_PRESETS[pk]
		local sw = makeCamelotButton(s, 52, 20, L(preset.tr, preset.en), function()
			if not ns.db then return end
			ns.db.tintPreset = pk
			ns.db.tintFog = (pk ~= "none")
			Core.refreshFog()
			UI.refreshAll()
		end)
		sw:SetPoint("TOPLEFT", sx, y - 2)
		sw._preset = pk
		local dot = sw:CreateTexture(nil, "OVERLAY")
		dot:SetSize(6, 6)
		dot:SetPoint("LEFT", 5, 0)
		dot:SetTexture(WHITE)
		dot:SetVertexColor(preset.r, preset.g, preset.b, 1)
		if sw._label then
			sw._labelOffX = 4
			sw._label:SetPoint("CENTER", 4, 0)
		end
		local gl = sw:CreateTexture(nil, "OVERLAY")
		gl:SetPoint("BOTTOMLEFT", 4, 1)
		gl:SetPoint("BOTTOMRIGHT", -4, 1)
		gl:SetHeight(2)
		gl:SetTexture(WHITE)
		gl:SetVertexColor(C_TITLE[1], C_TITLE[2], C_TITLE[3], 0.95)
		gl:Hide()
		sw._glow = gl
		s._swatches[#s._swatches + 1] = sw
		sx = sx + 56
	end
	y = y - 28

	local iconLbl = makeText(s, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	iconLbl:SetPoint("TOPLEFT", 2, y)
	iconLbl:SetText(T(L("Keşif İkonu:", "Discovery Icon:")))
	y = y - 16

	local ix = 2
	for j = 1, #ns.DISCOVERY_ICON_ORDER do
		local ik = ns.DISCOVERY_ICON_ORDER[j]
		local ic = ns.DISCOVERY_ICONS[ik]
		local ib = makeCamelotButton(s, 66, 22, L(ic.tr, ic.en), function()
			if not ns.db then return end
			ns.db.discoveryIcon = ik
			UI.refreshAll()
		end)
		ib:SetPoint("TOPLEFT", ix, y - 2)
		ib._iconKey = ik
		local ico = ib:CreateTexture(nil, "OVERLAY")
		ico:SetSize(14, 14)
		ico:SetPoint("LEFT", 4, 0)
		ico:SetTexture(ic.tex)
		ico:SetVertexColor(ic.r, ic.g, ic.b, 1)
		ib._preview = ico
		if ib._label then
			ib._labelOffX = 8
			ib._label:SetPoint("CENTER", 8, 0)
			if ib._label.SetFont then
				ib._label:SetFont(H.getUiFont(), 10, "")
			end
			for ti = #Pools.texts, 1, -1 do
				if Pools.texts[ti].fs == ib._label then
					Pools.texts[ti].size = 10
					break
				end
			end
		elseif ib.GetFontString then
			local fs = ib:GetFontString()
			if fs then
				fs:ClearAllPoints()
				fs:SetPoint("LEFT", ico, "RIGHT", 2, 0)
			end
		end
		local gl = ib:CreateTexture(nil, "OVERLAY")
		gl:SetPoint("BOTTOMLEFT", 4, 1)
		gl:SetPoint("BOTTOMRIGHT", -4, 1)
		gl:SetHeight(2)
		gl:SetTexture(WHITE)
		gl:SetVertexColor(C_TITLE[1], C_TITLE[2], C_TITLE[3], 0.95)
		gl:Hide()
		ib._glow = gl
		if ib.HookScript then
			ib:HookScript("OnLeave", function(self)
				if not self._label then return end
				local cur = (ns.db and ns.db.discoveryIcon) or "logo"
				if cur == self._iconKey then
					self._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
				else
					self._label:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
				end
			end)
		end
		s._iconBtns[#s._iconBtns + 1] = ib
		ix = ix + 70
	end
	y = y - 34

	addHeader(L("Harita & Pusula", "Map & Compass"))
	addCheck("openPanelWithMap",            L("Harita Açılınca Navigator Forever Paneli Gelsin", "Open Navigator Forever Panel with World Map"))
	addCheck("hideLowLevelQuests",          L("Düşük Seviye (Gri) Görevleri Gizle", "Hide Low-Level (Gray) Quests"))
	addCheck("showZoneInfoBar",             L("Bölge Bilgi Çubuğu (Lvl / Balık / Görev)", "Zone Info Bar (Lvl / Fishing / Quests)"))
	addCheck("showProfessions",             L("Meslek Eğitmenleri (225+) & Uzman Kitaplar", "Artisan Trainers (225+) & Expert Books"))
	addCheck("onlyMyProfessions",           L("Sadece Bende Olan Meslekler (150/225)", "Only My Learned Professions (150/225)"))
	addCheck("showOtherFactionProfessions", L("Karşı Taraf Meslek NPC'lerini de Göster", "Show Opposite Faction Profession NPCs"))
	addCheck("showMinimapPins",             L("Minimap'te Pinleri Göster (Meslek & Keşif)", "Show Pins on Minimap (Prof & Explore)"))
	addCheck("showMinimapButton",           L("Minimap Düğmesini Göster", "Show the Minimap Button"))
	addCheck("showDungeons",                L("Zindan ve Raid Girişleri", "Dungeon & Raid Entrances"))
	addCheck("showHiddenPasses",            L("Gizli Geçitler & Tüneller (Bonus)", "Hidden Passes & Tunnels (Bonus)"))
	addCheck("showZoneEntrances",           L("Bölge Girişleri & Sınır Yolları", "Zone Entrances & Border Roads"))
	addCheck("showTrackerHUD",              L("3D Navigasyon Oku (Pusula)", "3D Navigation Arrow HUD"))

	-- 3D Navigation Arrow style picker (8 true-3D sprite-sheet arrows + classic Compass Ring, live-switchable!)
	if ns.ARROW_STYLE_ORDER and ns.ARROW_STYLES then
		local arrLbl = makeText(s, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
		arrLbl:SetPoint("TOPLEFT", 2, y)
		arrLbl:SetText(T(L("Navigasyon Oku Stili:", "Navigation Arrow Style:")))
		y = y - 16

		-- Each 3D style's two sheets are 2 MB: the pictures are set when Settings is first opened, not with the panel
		local pictures = {}
		s:SetScript("OnShow", function(self)
			self:SetScript("OnShow", nil)
			for tex, file in pairs(pictures) do tex:SetTexture(file) end
		end)
		local spec = ns.ARROW3D_SPEC
		local uR = spec and (spec.cellW / spec.texW) or (64 / 512)
		local vB = spec and (spec.cellH / spec.texH) or (46 / 512)
		for j = 1, #ns.ARROW_STYLE_ORDER do
			local ak = ns.ARROW_STYLE_ORDER[j]
			local st = ns.ARROW_STYLES[ak]
			local col = (j - 1) % 3
			local row = math.floor((j - 1) / 3)
			local ax = 2 + col * 94
			local ay = y - row * 25
			local ab = makeCamelotButton(s, 90, 22, L(st.tr, st.en), function()
				if not ns.db then return end
				ns.db.arrowStyle = ak
				if W.hud then H.applyHudArrowStyle(W.hud) end
				UI.refreshAll()
			end)
			ab:SetPoint("TOPLEFT", ax, ay - 2)
			ab._arrowKey = ak
			local ico = ab:CreateTexture(nil, "OVERLAY")
			if st.is3d then
				ico:SetSize(20, 15)
				ico:SetPoint("LEFT", 4, 0)
				pictures[ico] = st.body
				if ico.SetTexCoord then ico:SetTexCoord(0, uR, 0, vB) end
				local icoCore = ab:CreateTexture(nil, "OVERLAY", nil, 1)
				icoCore:SetSize(20, 15)
				icoCore:SetPoint("CENTER", ico, "CENTER", 0, 0)
				pictures[icoCore] = st.core
				if icoCore.SetTexCoord then icoCore:SetTexCoord(0, uR, 0, vB) end
				icoCore:SetVertexColor(0.20, 0.94, 0.44, 1)
				ab._previewCore = icoCore
			else
				ico:SetSize(15, 15)
				ico:SetPoint("LEFT", 5, 0)
				ico:SetTexture(ns.COMPASS_RING_TEX)
				local icoArr = ab:CreateTexture(nil, "OVERLAY", nil, 1)
				icoArr:SetSize(13, 13)
				icoArr:SetPoint("CENTER", ico, "CENTER", 0, 0)
				icoArr:SetTexture(ns.ARROW_TEX)
				ab._previewCore = icoArr
			end
			ab._preview = ico
			if ab._label then
				ab._labelOffX = 11
				ab._label:SetPoint("CENTER", 11, 0)
				if ab._label.SetFont then
					ab._label:SetFont(H.getUiFont(), 10, "")
				end
				for ti = #Pools.texts, 1, -1 do
					if Pools.texts[ti].fs == ab._label then
						Pools.texts[ti].size = 10
						break
					end
				end
			elseif ab.GetFontString then
				local fs = ab:GetFontString()
				if fs then
					fs:ClearAllPoints()
					fs:SetPoint("LEFT", ico, "RIGHT", 3, 0)
				end
			end
			local gl = ab:CreateTexture(nil, "OVERLAY")
			gl:SetPoint("BOTTOMLEFT", 4, 1)
			gl:SetPoint("BOTTOMRIGHT", -4, 1)
			gl:SetHeight(2)
			gl:SetTexture(WHITE)
			gl:SetVertexColor(C_TITLE[1], C_TITLE[2], C_TITLE[3], 0.95)
			gl:Hide()
			ab._glow = gl
			if ab.HookScript then
				ab:HookScript("OnLeave", function(self)
					if not self._label then return end
					local cur = (ns.db and ns.db.arrowStyle) or "crest3d"
					if cur == self._arrowKey then
						self._label:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
					else
						self._label:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
					end
				end)
			end
			s._arrowBtns[#s._arrowBtns + 1] = ab
		end
		local arrowRows = math.ceil(#ns.ARROW_STYLE_ORDER / 3)
		y = y - (arrowRows * 25) - 6
	end
	-- Arrow choice (db.navArrow "own" / "tomtom"); the row exists only when TomTom is loaded
	if Core.hasTomTom() then
		local ttCheck = makeCamelotCheck(s, L("Pusula Yerine TomTom Okunu Kullan", "Use TomTom Arrow Instead of Compass"), function(self)
			Core.setNavArrow(self:GetChecked() and "tomtom" or "own")
		end)
		ttCheck:SetPoint("TOPLEFT", 2, y)
		s._tomtomCheck = ttCheck
		y = y - 23
	end
	addCheck("hideHudInCombat",             L("Savaşta Navigasyon Okunu Gizle", "Hide Navigation Arrow in Combat"))
	addCheck("autoClearOnArrival",          L("Hedefe Gelince 3D Oku Otomatik Kaldır", "Auto-Clear 3D Arrow on Arrival"))
	addCheck("travelAdvice",                L("Yol Tarifi (Yollar, Kuşçu, Hearthstone, Zeplin)", "Directions (Roads, Flights, Hearthstone, Boats)"))
	addCheck("showFlightTimes",             L("Uçuş Haritasında Tahmini Uçuş Süresi", "Show Flight Duration on Flight Map"))
	addCheck("rightClickQuestNav",          L("Haritada Görev/Pin Sağ Tık & Shift+Tık Navigasyon", "Right-Click / Shift-Click Map Quests to Navigate"))
	addCheck("minimapRightClickNav",        L("Minimap'te Sağ Tıkla Navigasyon (Nokta & Questie)", "Right-Click Minimap to Navigate (Spot & Questie)"))
	addCheck("trackCorpse",                 L("Ölünce Cesedi Göster", "Track Corpse on Death"))
	addCheck("showQuestTimers",             L("Görev Sürelerini Ekranda Göster", "Show Quest Timers on Screen"))
	if ns.isClassicEra then
		addCheck("showFlights",             L("Uçuş Noktaları (Flight Master)", "Flight Masters"))
		addCheck("showOtherFactionFlights", L("Karşı Taraf Uçuşlarını da Göster", "Opposite Faction Flights"))
		addCheck("showCoords",              L("Koordinat Çubuğu", "Coordinates Bar"))
		addCheck("fadeWhileMoving",         L("Hareket Ederken Şeffaflaş", "Fade Map While Moving"))
	end
	y = y - 6

	addHeader(L("Görünüm & Araçlar", "Appearance & Tools"))
	local scLabel = makeText(s, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	scLabel:SetPoint("TOPLEFT", 2, y - 4)
	scLabel:SetText(T(L("Harita Ölçeği:", "Map Scale:")))

	local minusBtn = makeCamelotButton(s, 22, 20, "-", function()
		if not ns.db then return end
		ns.db.mapScale = math.max(0.7, math.floor(((ns.db.mapScale or 1) - 0.05) * 100 + 0.5) / 100)
		UI.applyMapScale()
		updateMenuContent()
	end)
	minusBtn:SetPoint("LEFT", scLabel, "RIGHT", 6, 0)

	local scText = makeText(s, 11, NUM_FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	scText:SetPoint("LEFT", minusBtn, "RIGHT", 4, 0)
	scText:SetWidth(36)
	scText:SetJustifyH("CENTER")
	scText:SetText("100%")
	s._scaleText = scText

	local plusBtn = makeCamelotButton(s, 22, 20, "+", function()
		if not ns.db then return end
		ns.db.mapScale = math.min(1.3, math.floor(((ns.db.mapScale or 1) + 0.05) * 100 + 0.5) / 100)
		UI.applyMapScale()
		updateMenuContent()
	end)
	plusBtn:SetPoint("LEFT", scText, "RIGHT", 4, 0)

	local resetBtn = makeCamelotButton(s, 86, 20, L("Sıfırla", "Reset"), function()
		if not ns.db then return end
		ns.db.mapScale = 1.0
		ns.db.infoBarScale = 1.0
		ns.db.infoBarOffset = nil
		ns.db.hudPoint = nil
		ns.db.questTimerPoint = nil
		ns.db.dungeonTrackerPoint = nil
		UI.applyMapScale()
		UI.resetHudPosition()
		UI.resetQuestTimerPosition()
		UI.resetDungeonTrackerPosition()
		UI.resetInfoBarPosition()
		Core.print(L("Harita ölçeği ve konumlar sıfırlandı.", "Map scale and positions reset."))
		updateMenuContent()
	end)
	resetBtn:SetPoint("TOPRIGHT", s, "TOPRIGHT", -2, y)
	y = y - 26

	local ibLabel = makeText(s, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	ibLabel:SetPoint("TOPLEFT", 2, y - 4)
	ibLabel:SetText(T(L("Bilgi Çubuğu:", "Info Bar:")))

	local ibMinus = makeCamelotButton(s, 22, 20, "-", function()
		if not ns.db then return end
		ns.db.infoBarScale = math.max(0.70, math.floor(((ns.db.infoBarScale or 1) - 0.05) * 100 + 0.5) / 100)
		positionZoneInfoBar()
		updateMenuContent()
	end)
	ibMinus:SetPoint("LEFT", ibLabel, "RIGHT", 6, 0)
	s._infoScaleMinus = ibMinus

	local ibText = makeText(s, 11, NUM_FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	ibText:SetPoint("LEFT", ibMinus, "RIGHT", 4, 0)
	ibText:SetWidth(36)
	ibText:SetJustifyH("CENTER")
	ibText:SetText("100%")
	s._infoScaleText = ibText

	local ibPlus = makeCamelotButton(s, 22, 20, "+", function()
		if not ns.db then return end
		ns.db.infoBarScale = math.min(1.40, math.floor(((ns.db.infoBarScale or 1) + 0.05) * 100 + 0.5) / 100)
		positionZoneInfoBar()
		updateMenuContent()
	end)
	ibPlus:SetPoint("LEFT", ibText, "RIGHT", 4, 0)
	s._infoScalePlus = ibPlus
	y = y - 28

	local langBtn = makeCamelotButton(s, 88, 22, ns.lang == "tr" and "Dil: TR / EN" or "Lang: EN / TR", function()
		Core.setLanguage(ns.lang == "tr" and "en" or "tr")
	end)
	langBtn:SetPoint("TOPLEFT", 2, y)

	local lettersBtn = makeCamelotButton(s, 92, 22, L("Harf: s g i", "Letters: ASCII"), function()
		if not ns.db then return end
		ns.db.realLetters = not ns.db.realLetters
		ns.realLetters = ns.db.realLetters
		Core.print(ns.realLetters
			and L("Gerçek Türkçe harfler (ş ğ ı): AÇIK", "Real Turkish letters: ON")
			or L("Uyumlu Türkçe harfler (s g i): AÇIK", "Compatible Turkish letters (s g i): ON"))
		UI.refreshAll()
	end)
	lettersBtn:SetPoint("LEFT", langBtn, "RIGHT", 6, 0)
	s._lettersBtn = lettersBtn

	local statusBtn = makeCamelotButton(s, 88, 22, L("Durum", "Status"), function()
		Core.printZoneStatus()
	end)
	statusBtn:SetPoint("TOPRIGHT", s, "TOPRIGHT", -2, y)

	s._contentH = math.abs(y) + 34
	s:SetHeight(s._contentH)
	return s
end

local function buildMenu()
	if W.menu then return W.menu end

	local m = CreateFrame("Frame", "NavigatorForeverMenuFrame", WorldMapFrame or UIParent, BD)
	m:SetSize(333, 506)
	m:SetFrameStrata("HIGH")
	m:SetClampedToScreen(true)
	m:EnableMouse(true)
	m:EnableMouseWheel(true)
	m:SetScript("OnMouseWheel", function() end) -- prevents clicks/scrolls reaching QuestLog behind
	styleCamelotWindow(m)
	m:Hide()

	-- Solid obsidian-stone backing fill (fully masks QuestLog underneath when docked without double border lines!)
	local maskBg = m:CreateTexture(nil, "BACKGROUND", nil, -7)
	maskBg:SetAllPoints(m)
	maskBg:SetTexture(ROCK_BG, "REPEAT", "REPEAT")
	maskBg:SetVertexColor(0.32, 0.28, 0.25, 1.0)
	m._maskBg = maskBg

	if UISpecialFrames then
		tinsert(UISpecialFrames, "NavigatorForeverMenuFrame")
	end

	m:HookScript("OnHide", function()
		if H.closeQuestContextMenu then H.closeQuestContextMenu() end
		hideHoverRegion()
		if m._searchBox and m._searchBox.ClearFocus then m._searchBox:ClearFocus() end
		if W.mapBtn and W.mapBtn._activeGlow then W.mapBtn._activeGlow:Hide() end
		H.syncGiverMark()
	end)

	-- 1. Top Toolbar (exact Blizzard SearchBoxTemplate + Count Capsule + Settings Gear + Close!)
	buildTopToolbar(m)

	-- 2. Main Sculpted Blizzard QuestLog Well (leaves exact 18px right gutter for MinimalScrollBar)
	local well = CreateFrame("Frame", nil, m)
	well:SetPoint("TOPLEFT", m, "TOPLEFT", 5, -28)
	well:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -20, 5)
	m._well = well

	local wellBg = well:CreateTexture(nil, "BACKGROUND")
	wellBg:SetAllPoints(well)
	if not (atlasExists("QuestLog-main-background") and setAtlas(wellBg, "QuestLog-main-background", false)) then
		wellBg:SetTexture(WHITE)
		wellBg:SetVertexColor(0.05, 0.04, 0.03, 0.92)
	end

	-- Sculpted Blizzard questlog-frame + filigree + bottom scroll fade overlay
	local wellBorder = CreateFrame("Frame", nil, well)
	wellBorder:SetAllPoints(well)
	wellBorder:SetFrameLevel((well:GetFrameLevel() or 3060) + 15)
	if atlasExists("questlog-frame") then
		local qf = wellBorder:CreateTexture(nil, "BORDER")
		qf:SetPoint("TOPLEFT", well, "TOPLEFT", -3, 3)
		qf:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", 3, -3)
		setAtlas(qf, "questlog-frame", false)
		if atlasExists("questlog-frame-filigree") then
			local fil = wellBorder:CreateTexture(nil, "ARTWORK")
			fil:SetPoint("TOP", well, "TOP", 0, 2)
			setAtlas(fil, "questlog-frame-filigree", true)
		end
		if atlasExists("questlog-frame-gradient-bottom") then
			local grad = wellBorder:CreateTexture(nil, "BACKGROUND")
			grad:SetPoint("BOTTOMLEFT", well, "BOTTOMLEFT", 2, 2)
			grad:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -2, 2)
			grad:SetHeight(24)
			setAtlas(grad, "questlog-frame-gradient-bottom", false)
		end
	end
	m._wellBorder = wellBorder

	-- 3. Borderless Native Blizzard Navigation Tabs inside top of Well (clear of top filigree!)
	local nav = CreateFrame("Frame", nil, well)
	nav:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -8)
	nav:SetPoint("TOPRIGHT", well, "TOPRIGHT", -6, -8)
	nav:SetHeight(22)

	local tQuests = makeNativeTextTab(nav, L("Görevler", "Quests"), 11, function() setActiveTab("quests") end)
	tQuests:SetPoint("TOPLEFT", 0, 0)
	tQuests:SetWidth(86)

	local tExplore = makeNativeTextTab(nav, L("Keşif", "Explore"), 11, function() setActiveTab("explore") end)
	tExplore:SetPoint("LEFT", tQuests, "RIGHT", 2, 0)
	tExplore:SetWidth(76)

	local tProf = makeNativeTextTab(nav, L("Meslek", "Profs"), 11, function() setActiveTab("professions") end)
	tProf:SetPoint("LEFT", tExplore, "RIGHT", 2, 0)
	tProf:SetWidth(64)

	local tSettings = makeNativeTextTab(nav, L("Ayarlar", "Settings"), 11, function() setActiveTab("settings") end)
	tSettings:SetPoint("LEFT", tProf, "RIGHT", 2, 0)
	tSettings:SetPoint("RIGHT", nav, "RIGHT", 0, 0)
	m._tabs = { quests = tQuests, explore = tExplore, professions = tProf, settings = tSettings }

	makeQuestLogDivider(well, -29)

	-- 4. Sculpted Zone Header Band (mirrors Blizzard's "Stranglethorn Vale" header!)
	local hdr = CreateFrame("Frame", nil, well)
	hdr:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -34)
	hdr:SetPoint("TOPRIGHT", well, "TOPRIGHT", -6, -34)
	hdr:SetHeight(34)
	if atlasExists("StoryHeader-BG") then
		local hbg = hdr:CreateTexture(nil, "BACKGROUND")
		hbg:SetPoint("TOPLEFT", -2, 2)
		hbg:SetPoint("BOTTOMRIGHT", 2, -1)
		setAtlas(hbg, "StoryHeader-BG", false)
		hbg:SetAlpha(0.35)
	end

	local zLvl = makeText(hdr, 11, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	zLvl:SetPoint("TOPRIGHT", -4, -3)
	zLvl:SetJustifyH("RIGHT")
	m._zoneLevel = zLvl

	local zTitle = makeText(hdr, 13, FONT, 1, 0.96, 0.86)
	zTitle:SetPoint("TOPLEFT", 4, -2)
	zTitle:SetPoint("RIGHT", zLvl, "LEFT", -6, 0)
	zTitle:SetJustifyH("LEFT")
	if zTitle.SetWordWrap then zTitle:SetWordWrap(false) end
	m._zoneTitle = zTitle

	local metaLine = makeText(hdr, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	metaLine:SetPoint("BOTTOMLEFT", 4, 2)
	metaLine:SetPoint("BOTTOMRIGHT", -4, 2)
	metaLine:SetJustifyH("LEFT")
	if metaLine.SetWordWrap then metaLine:SetWordWrap(false) end
	m._metaLine = metaLine

	-- 5. Contextual Sub-Bar (Quests inline filters / Explore action buttons / Settings banner)
	local subHost = CreateFrame("Frame", nil, well)
	subHost:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -70)
	subHost:SetPoint("TOPRIGHT", well, "TOPRIGHT", -6, -70)
	subHost:SetHeight(24)

	local qSub = CreateFrame("Frame", nil, subHost)
	qSub:SetPoint("TOPLEFT", subHost, "TOPLEFT", 0, 0)
	qSub:SetPoint("TOPRIGHT", subHost, "TOPRIGHT", 0, 0)
	qSub:SetHeight(46)
	local function setFlt(k)
		local pins = k == "dungeons" or S.questFilter == "dungeons"
		S.questFilter = k
		S.dungeonScroll = k == "dungeons"
		if pins then H.schedulePinsRefresh() end
		if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
		updateMenuContent()
	end
	local fAll = makeNativeTextTab(qSub, L("Tümü", "All"), 10, function() setFlt("all") end)
	fAll:SetPoint("TOPLEFT", 0, 0)
	fAll:SetWidth(34)
	local fAvail = makeNativeTextTab(qSub, L("Alınabilir", "Avail"), 10, function() setFlt("available") end)
	fAvail:SetPoint("LEFT", fAll, "RIGHT", 2, 0)
	fAvail:SetWidth(84)
	local fActive = makeNativeTextTab(qSub, L("Aktif", "Active"), 10, function() setFlt("active") end)
	fActive:SetPoint("LEFT", fAvail, "RIGHT", 2, 0)
	fActive:SetWidth(60)
	local fLocked = makeNativeTextTab(qSub, L("Ön Görev", "Chain"), 10, function() setFlt("locked") end)
	fLocked:SetPoint("TOPLEFT", fActive, "TOPRIGHT", 2, 0)
	fLocked:SetWidth(58)
	local fDungeons = makeNativeTextTab(qSub, L("Zindan", "Dungeons"), 10, function() setFlt("dungeons") end)
	fDungeons:SetPoint("TOPLEFT", fLocked, "TOPRIGHT", 2, 0)
	fDungeons:SetPoint("TOPRIGHT", qSub, "TOPRIGHT", 0, 0)
	qSub._fltAll, qSub._fltAvail, qSub._fltActive, qSub._fltLocked = fAll, fAvail, fActive, fLocked
	qSub._fltDungeons = fDungeons

	local hideLowCb = makeCamelotCheck(qSub, L("Düşük seviye görevleri gizle", "Hide low-level quests"), function(self)
		if not ns.db then return end
		ns.db.hideLowLevelQuests = self:GetChecked() and true or false
		if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
		UI.refreshAll()
	end)
	hideLowCb:SetPoint("TOPLEFT", qSub, "TOPLEFT", 2, -25)
	qSub._hideLowCheck = hideLowCb

	local lowCnt = makeText(qSub, 10, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
	lowCnt:SetPoint("RIGHT", qSub, "RIGHT", -2, -11)
	lowCnt:SetJustifyH("RIGHT")
	lowCnt:Hide()
	qSub._lowCountText = lowCnt

	local eSub = CreateFrame("Frame", nil, subHost)
	eSub:SetAllPoints(subHost)
	eSub:Hide()
	local guideBtn = makeCamelotButton(eSub, 178, 20, L("Sıradaki Noktaya Git", "Guide to Nearest"), function()
		Core.guideNearest()
	end)
	guideBtn:SetPoint("LEFT", 2, 0)
	local clearBtn = makeCamelotButton(eSub, 98, 20, L("Temizle", "Clear"), function()
		Core.clearWaypoint()
	end)
	clearBtn:SetPoint("RIGHT", -2, 0)
	eSub._clearBtn = clearBtn

	local pSub = CreateFrame("Frame", nil, subHost)
	pSub:SetAllPoints(subHost)
	pSub:Hide()
	local function setProfFlt(k)
		S.profFilter = k
		if ns.db then
			if k == "mine" then
				ns.db.onlyMyProfessions = true
			elseif k == "all" then
				ns.db.onlyMyProfessions = false
			end
		end
		if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
		UI.refreshAll()
	end
	local pMine = makeNativeTextTab(pSub, L("Bende Olanlar", "My Profs"), 10, function() setProfFlt("mine") end)
	pMine:SetPoint("LEFT", 0, 0)
	pMine:SetWidth(92)
	local p150 = makeNativeTextTab(pSub, L("150 Kitap", "150 Book"), 10, function() setProfFlt("tier150") end)
	p150:SetPoint("LEFT", pMine, "RIGHT", 2, 0)
	p150:SetWidth(68)
	local p225 = makeNativeTextTab(pSub, L("225+ Görev", "225+ Quest"), 10, function() setProfFlt("tier225") end)
	p225:SetPoint("LEFT", p150, "RIGHT", 2, 0)
	p225:SetWidth(76)
	local pAll = makeNativeTextTab(pSub, L("Tümü", "All"), 10, function() setProfFlt("all") end)
	pAll:SetPoint("LEFT", p225, "RIGHT", 2, 0)
	pAll:SetPoint("RIGHT", pSub, "RIGHT", 0, 0)
	pSub._fltMine, pSub._flt150, pSub._flt225, pSub._fltAll = pMine, p150, p225, pAll

	local sSub = CreateFrame("Frame", nil, subHost)
	sSub:SetAllPoints(subHost)
	sSub:Hide()
	local sTitle = makeText(sSub, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	sTitle:SetPoint("LEFT", 4, 0)
	sTitle:SetText(T(L("Navigator Forever Ayarları", "Navigator Forever Settings") .. "  (v" .. ns.VERSION .. ")"))

	local dSub = CreateFrame("Frame", nil, subHost)
	dSub:SetAllPoints(subHost)
	dSub:Hide()
	local backBtn = makeCamelotButton(dSub, 78, 20, L("< Geri", "< Back"), function()
		closeInPanelQuestDetail()
	end)
	backBtn:SetPoint("LEFT", 2, 0)
	local navBtn = makeCamelotButton(dSub, 152, 20, L("Navigasyon Başlat", "Start Navigation"), function()
		local dh = m._detailHolder
		if dh and dh._navLoc then
			Core.setWaypoint(dh._navLoc.mapID, dh._navLoc.nx, dh._navLoc.ny, dh._navLabel, nil)
			Core.showMap(dh._navLoc.mapID)
		else
			Core.print(L("Bu görevin haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "This quest has no static map start location (may start from an item/drop)."))
		end
	end)
	navBtn:SetPoint("RIGHT", -2, 0)
	dSub._backBtn = backBtn
	dSub._navBtn = navBtn

	m._subBars = { quests = qSub, explore = eSub, professions = pSub, settings = sSub, detail = dSub }
	m._subDivider = makeQuestLogDivider(well, -95)

	-- 6. Native ScrollFrame + Blizzard MinimalScrollBar (smooth pixel scrolling for all 3 tabs!)
	local scroll = CreateFrame("ScrollFrame", nil, well)
	scroll:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -99)
	scroll:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -6, 6)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(288, 360)
	if scroll.SetScrollChild then scroll:SetScrollChild(child) end
	m._scroll = scroll
	m._scrollChild = child

	local scrollBar, syncScrollBar = attachNativeScrollBar(scroll, m)
	m._scrollBar = scrollBar
	m._syncScrollBar = syncScrollBar

	local listHolder = CreateFrame("Frame", nil, child)
	listHolder:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
	listHolder:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, 0)
	listHolder:SetHeight(10)
	m._listHolder = listHolder

	local emptyText = makeText(well, 11, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
	emptyText:SetPoint("CENTER", scroll, "CENTER", 0, 12)
	emptyText:SetWidth(250)
	emptyText:SetJustifyH("CENTER")
	emptyText:Hide()
	m._emptyText = emptyText

	m._settingsHolder = buildSettingsHolder(child)
	m._detailHolder = buildQuestDetailHolder(child)

	m:HookScript("OnUpdate", H.tickQuestTimers)

	W.menu = m
	return m
end

local function positionMenu()
	local m = W.menu
	if not m then return end
	m:ClearAllPoints()

	local ql = WorldMapFrame and WorldMapFrame.QuestLog
	local isMax = WorldMapFrame and WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
	local parent = getCanvasContainer()
	local docked = false

	if not ns.isClassicEra and ql and ql.IsShown and ql:IsShown() and not isMax then
		-- Dock 100% flush over Blizzard's right-hand Quest Log panel (0% map covered, zero taint!)
		docked = true
		m:SetFrameStrata("HIGH")
		local qlLvl = (ql.GetFrameLevel and num(ql:GetFrameLevel())) or 20
		local lvl = math.max(qlLvl + 30, 3050)
		m:SetFrameLevel(lvl)
		m:SetPoint("TOPLEFT", ql, "TOPLEFT", 0, 0)
		m:SetPoint("BOTTOMRIGHT", ql, "BOTTOMRIGHT", 0, 0)
	elseif parent and parent.IsVisible and parent:IsVisible() then
		-- Never float outside WorldMapFrame! Dock cleanly inside the canvas container when QuestLog is collapsed or on Classic Era
		m:SetFrameStrata("DIALOG")
		m:SetFrameLevel(3050)
		m:SetSize(338, 506)
		m:SetPoint("TOPRIGHT", parent, "TOPRIGHT", ns.isClassicEra and -44 or -10, -8)
	else
		m:SetFrameStrata("DIALOG")
		m:SetFrameLevel(3050)
		m:SetSize(338, 506)
		m:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	end

	local lvl = (m.GetFrameLevel and num(m:GetFrameLevel())) or 3050
	if m._borderFrame then
		m._borderFrame:SetFrameLevel(lvl + 18)
		m._borderFrame:SetShown(not docked)
	end
	if m._wellBorder then
		m._wellBorder:SetFrameLevel(lvl + 16)
	end
	m._isDocked = docked
end

function UI.openMenu(initialTab)
	-- The map stays closed in combat: no panel then either, it would open under the hidden map
	if WorldMapFrame and WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and Core.mapLocked(true) then return end
	S.returnToMenu = nil
	S.reopenWithQuestLog = nil
	if WorldMapFrame and WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and ToggleWorldMap then
		pcall(ToggleWorldMap)
	end
	if not ns.isClassicEra and WorldMapFrame and WorldMapFrame.QuestLog and WorldMapFrame.QuestLog.IsShown
		and not WorldMapFrame.QuestLog:IsShown()
		and not (WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized())
		and not (InCombatLockdown and InCombatLockdown())
		and WorldMapFrame.HandleUserActionOpenQuestLog then
		pcall(WorldMapFrame.HandleUserActionOpenQuestLog, WorldMapFrame)
	end
	local m = buildMenu()
	if m:IsShown() then
		if initialTab and initialTab ~= S.activeTab then
			setActiveTab(initialTab)
		else
			m:Hide()
		end
	else
		positionMenu()
		m:Show()
		setActiveTab(initialTab or S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"))
	end
end

function UI.refreshMenu()
	updateMenuContent()
end

-- Called by Core when Quest Focus changes (via Blizzard SuperTrack, Questie Tracker, or our own Focus button)
function UI.onQuestFocused(questId, source)
	local qid = tonumber(questId)
	if qid and qid > 0 then
		S.trackerSelectedQuestId = nil
		if source ~= "panel" then
			S.pendingScrollQuestId = qid
		end
		if source == "trackerFocus" then
			S.forceQuestsTabOnce = true
			H.leaveDungeonsFor(qid)
		end
		if W.menu and W.menu:IsShown() then
			if source == "trackerFocus" then
				if S.detailQuest or S.activeTab ~= "quests" then
					S.detailQuest = nil
					S.detailHistory = nil
					setActiveTab("quests")
				else
					updateMenuContent()
				end
			elseif source == "supertrack" then
				if S.activeTab == "quests" and not S.detailQuest then
					updateMenuContent()
				end
			else
				updateMenuContent()
			end
		end
	else
		S.pendingScrollQuestId = nil
		if W.menu and W.menu:IsShown() and S.activeTab == "quests" and not S.detailQuest then
			updateMenuContent()
		end
	end
end

-- Called by Core when player clicks/selects a quest from Questie Tracker (ShowQuestLog / ShowQuestOnMap / etc.)
function UI.onQuestSelectedFromTracker(questId)
	local qid = tonumber(questId)
	if not qid or qid <= 0 then return end
	S.trackerSelectedQuestId = qid
	S.pendingScrollQuestId = qid
	S.forceQuestsTabOnce = true
	H.leaveDungeonsFor(qid)
	if W.menu and W.menu:IsShown() then
		if S.detailQuest or S.activeTab ~= "quests" then
			S.detailQuest = nil
			S.detailHistory = nil
			setActiveTab("quests")
		else
			updateMenuContent()
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Native Camelot Quest Action Menu (zero UIDropDownMenu taint, per-objective 3D arrow, Focus, Share, Abandon)

function H.closeQuestContextMenu()
	local prevRow = W.questCtxMenu and W.questCtxMenu._anchorRow
	if W.questCtxMenu then
		W.questCtxMenu._anchorRow = nil
		W.questCtxMenu:Hide()
	end
	if W.questCtxCatcher then
		W.questCtxCatcher:Hide()
	end
	if prevRow then
		if prevRow._hl and not prevRow._pinned and not (prevRow.IsMouseOver and prevRow:IsMouseOver()) then
			prevRow._hl:Hide()
		end
	end
end

function H.buildQuestContextMenu()
	if W.questCtxMenu then return W.questCtxMenu end

	local catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:SetFrameLevel(10)
	catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	catcher:SetScript("OnClick", H.closeQuestContextMenu)
	catcher:Hide()
	W.questCtxCatcher = catcher

	local menu = CreateFrame("Frame", "NavigatorForeverQuestMenu", UIParent, BD)
	menu:SetSize(228, 120)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:SetFrameLevel(20)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	styleCamelotWindow(menu)
	local bg = menu:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", 4, -4)
	bg:SetPoint("BOTTOMRIGHT", -4, 4)
	bg:SetTexture(WHITE)
	bg:SetVertexColor(0.06, 0.05, 0.04, 0.96)
	menu._rows = {}
	menu:SetScript("OnHide", H.closeQuestContextMenu) -- Esc hides only the menu itself
	menu:Hide()
	if UISpecialFrames then
		tinsert(UISpecialFrames, "NavigatorForeverQuestMenu")
	end
	W.questCtxMenu = menu
	return menu
end

function H.openQuestContextMenu(anchorRow, item)
	if not item or not item.quest then return end
	local q = item.quest
	local qid = q.id
	if not qid then return end

	if W.questCtxMenu and W.questCtxMenu:IsShown() and W.questCtxMenu._anchorRow == anchorRow then
		H.closeQuestContextMenu()
		return
	end
	H.closeQuestContextMenu()

	local menu = H.buildQuestContextMenu()
	local inLog = (item.kind == "focusedQuest") or (q.status == "active") or Core.isQuestInLog(qid)
	local isFocused = inLog and Core.getFocusedQuestID and (Core.getFocusedQuestID() == qid) or false
	local curMapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or item.mapID
	local entries = {}

	local titlePrefix = (q.level and q.level > 0) and ("[" .. tostring(q.level) .. "] ") or ""
	entries[#entries + 1] = {
		kind = "title",
		text = titlePrefix .. (q.name or Core.getQuestTitle(qid) or ("Quest #" .. tostring(qid))),
		r = C_TITLE[1], g = C_TITLE[2], b = C_TITLE[3],
	}

	if inLog then
		entries[#entries + 1] = {
			key = "nav",
			text = L("3D Ok Koy", "Point 3D Arrow"),
			r = 0.35, g = 0.85, b = 1.0,
			func = function()
				Core.navigateToQuest(qid, q.targetMapID or item.mapID, true)
			end,
		}
		local objs = Core.getNavigableQuestObjectives and Core.getNavigableQuestObjectives(qid, q.targetMapID or item.mapID) or {}
		-- A single objective is where the line above points anyway
		if #objs > 1 then
			for oi = 1, #objs do
				local o = objs[oi]
				entries[#entries + 1] = {
					key = "obj_" .. tostring(oi),
					text = "   - " .. o.text,
					r = 0.82, g = 0.92, b = 0.98,
					func = function()
						Core.navigateToQuestObjective(qid, o.objective, q.targetMapID or item.mapID, true)
					end,
				}
			end
		end
		entries[#entries + 1] = { kind = "sep" }
		entries[#entries + 1] = {
			key = "focus",
			text = isFocused and L("Odaktan Çık", "Unfocus Quest") or L("Göreve Odaklan", "Focus Quest"),
			r = 1.0, g = 0.86, b = 0.28,
			func = function()
				if Core.toggleQuestFocus then Core.toggleQuestFocus(qid) end
			end,
		}
		local destMap = q.targetMapID
		if not destMap and Core.getQuestFocusMeta then
			local fm = Core.getQuestFocusMeta(qid)
			destMap = fm and fm.targetMapID or nil
		end
		if destMap and destMap ~= curMapID and WorldMapFrame and WorldMapFrame.SetMapID then
			entries[#entries + 1] = {
				key = "showMap",
				text = L("Bölgeye Git: ", "Show on Map: ") .. Core.getMapName(destMap),
				r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
				func = function()
					H.showMapAtQuest(destMap, qid)
				end,
			}
		end
		entries[#entries + 1] = {
			key = "openLog",
			text = L("Görev Günlüğünde Aç", "Open in Quest Log"),
			r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
			func = function()
				local prevTab = S.activeTab or "quests"
				local prevScroll = (W.menu and W.menu._scroll and W.menu._scroll.GetVerticalScroll)
					and (num(W.menu._scroll:GetVerticalScroll()) or 0) or 0
				if W.menu then W.menu:Hide() end
				if Core.openQuestDetails(qid) then
					S.returnToMenu = { tab = prevTab, scroll = prevScroll }
				end
			end,
		}
		if Core.canShareQuest and Core.canShareQuest(qid) then
			entries[#entries + 1] = {
				key = "share",
				text = L("Görevi Paylaş", "Share Quest"),
				r = 0.55, g = 0.94, b = 0.58,
				func = function()
					Core.shareQuest(qid)
				end,
			}
		end
		entries[#entries + 1] = { kind = "sep" }
		entries[#entries + 1] = {
			key = "abandon",
			text = L("Görevi Bırak", "Abandon Quest"),
			r = 1.0, g = 0.44, b = 0.40,
			func = function()
				if Core.abandonQuest then Core.abandonQuest(qid) end
			end,
		}
	else
		entries[#entries + 1] = {
			key = "nav",
			text = (q.status == "locked")
				and L("3D Ok: Zincir Başı", "3D Arrow: Chain Starter")
				or L("3D Ok: Görev Veren", "3D Arrow: Quest Giver"),
			r = 0.35, g = 0.85, b = 1.0,
			func = function()
				local loc, label = nil, q.name
				if q.status == "locked" then
					local det = Core.getQuestDetails(qid, item.mapID)
					if det and det.chainRoot and det.chainRoot.loc then
						loc = det.chainRoot.loc
						label = loc.giverName and (det.chainRoot.name .. " (" .. loc.giverName .. ")") or det.chainRoot.name
					end
				end
				if not loc then
					loc = Core.getQuestGiver(qid, item.mapID)
					if loc and loc.giverName then label = q.name .. " (" .. loc.giverName .. ")" end
				end
				if loc then
					Core.setWaypoint(loc.mapID, loc.nx, loc.ny, label, nil)
					Core.showMap(loc.mapID)
				else
					Core.print(L("Bu görevin haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "This quest has no static map start location (may start from an item/drop)."))
				end
			end,
		}
		entries[#entries + 1] = {
			key = "details",
			text = L("Görev Detayını Aç", "Open Quest Details"),
			r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
			func = function()
				local prevScroll = (W.menu and W.menu._scroll and W.menu._scroll.GetVerticalScroll)
					and (num(W.menu._scroll:GetVerticalScroll()) or 0) or 0
				openInPanelQuestDetail(qid, item.mapID, q.status, false, prevScroll)
			end,
		}
	end

	-- Hide previous pooled rows
	for i = 1, #menu._rows do menu._rows[i]:Hide() end

	local y = -8
	local maxW = 196
	for i = 1, #entries do
		local e = entries[i]
		local b = menu._rows[i]
		if not b then
			b = CreateFrame("Button", nil, menu)
			b:RegisterForClicks("LeftButtonUp")
			local hl = b:CreateTexture(nil, "BACKGROUND")
			hl:SetAllPoints(b)
			hl:SetTexture(WHITE)
			hl:SetVertexColor(1.0, 0.84, 0.32, 0.18)
			hl:Hide()
			b._hl = hl
			local sep = b:CreateTexture(nil, "ARTWORK")
			sep:SetPoint("LEFT", 6, 0)
			sep:SetPoint("RIGHT", -6, 0)
			sep:SetHeight(1)
			sep:SetTexture(WHITE)
			sep:SetVertexColor(0.55, 0.44, 0.26, 0.45)
			sep:Hide()
			b._sep = sep
			local fs = makeText(b, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
			fs:SetPoint("LEFT", 10, 0)
			fs:SetPoint("RIGHT", -10, 0)
			fs:SetJustifyH("LEFT")
			if fs.SetWordWrap then fs:SetWordWrap(false) end
			b._label = fs
			b:SetScript("OnEnter", function(self)
				if self._clickable and self._hl then self._hl:Show() end
			end)
			b:SetScript("OnLeave", function(self)
				if self._hl then self._hl:Hide() end
			end)
			b:SetScript("OnClick", function(self)
				if not self._clickable then return end
				local fn = self._fn
				H.closeQuestContextMenu()
				if type(fn) == "function" then fn() end
			end)
			menu._rows[i] = b
		end

		b._entryKey = e.key
		b._fn = e.func
		b._hl:Hide()
		b:ClearAllPoints()
		if e.kind == "sep" then
			b._clickable = false
			b._label:Hide()
			b._sep:Show()
			b:SetHeight(7)
			b:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, y)
			b:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -6, y)
			y = y - 7
		else
			b._clickable = e.kind ~= "title"
			b._sep:Hide()
			b._label:SetText(T(e.text or ""))
			b._label:SetTextColor(e.r or C_PARCH[1], e.g or C_PARCH[2], e.b or C_PARCH[3])
			b._label:Show()
			local rowH = (e.kind == "title") and 22 or 20
			b:SetHeight(rowH)
			b:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, y)
			b:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -6, y)
			local sw = b._label.GetStringWidth and num(b._label:GetStringWidth()) or 0
			if sw and (sw + 32) > maxW then maxW = sw + 32 end
			y = y - rowH
		end
		b:Show()
	end

	menu:SetSize(math.min(276, math.max(198, maxW)), math.abs(y) + 8)
	menu._anchorRow = anchorRow
	menu:ClearAllPoints()
	if anchorRow then
		-- Where the row's tooltip stood, on the map side of the panel (styleCamelotWindow's border reaches 7 and 10 px out)
		H.placeRowTip(anchorRow, menu, 7, 10)
	else
		menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
	if GameTooltip then GameTooltip:Hide() end
	if W.questCtxCatcher then W.questCtxCatcher:Show() end
	menu:Show()
end

-- ---------------------------------------------------------------------------------------------
-- Coordinates bar (Classic Era only — WoW Forever already includes built-in coordinates)

local function buildCoordsBar()
	if W.coordsBar or not WorldMapFrame or not ns.isClassicEra then return end
	local parent = getCanvasContainer()
	local bar = CreateFrame("Frame", nil, parent, BD)
	bar:SetSize(270, 22)
	bar:SetFrameStrata("HIGH")
	bar:SetFrameLevel(3010)
	styleTranslucentPill(bar)

	local fs = makeText(bar, 11, NUM_FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	fs:SetPoint("CENTER")
	bar._text = fs

	local elapsedSum = 0
	local function tickCoords(self)
		if not ns.db or not ns.db.showCoords then
			self:Hide()
			return
		end
		local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
		if ns.isSecret(mapID) then return end
		local px, py = Core.getPlayerPosOnMap(mapID)
		local pStr = Explore.formatCoords(px, py)

		local cx, cy = nil, nil
		local canvas = getCanvas()
		if canvas and GetCursorPosition and canvas.GetLeft and canvas.GetTop then
			local mx, my = GetCursorPosition()
			mx, my = num(mx), num(my)
			local sc = num(canvas.GetEffectiveScale and canvas:GetEffectiveScale()) or 1
			local left, top = num(canvas:GetLeft()), num(canvas:GetTop())
			local cw, ch = num(canvas:GetWidth()), num(canvas:GetHeight())
			if mx and my and left and top and cw and ch and cw > 0 and ch > 0 and sc > 0 then
				local rx = (mx / sc - left) / cw
				local ry = (top - my / sc) / ch
				if rx >= 0 and rx <= 1 and ry >= 0 and ry <= 1 then
					cx, cy = rx, ry
				end
			end
		end
		local cStr = Explore.formatCoords(cx, cy)
		self._text:SetText(T(string.format(L("Oyuncu: %s   |   İmleç: %s", "Player: %s   |   Cursor: %s"), pStr, cStr)))
	end
	bar:SetScript("OnUpdate", function(self, elapsed)
		elapsedSum = elapsedSum + (elapsed or 0)
		if elapsedSum < 0.08 then return end
		elapsedSum = 0
		pcall(tickCoords, self)
	end)

	W.coordsBar = bar
	H.placeCoordsBar()
end

-- ---------------------------------------------------------------------------------------------
-- Explorer Compass HUD (WoW-native carved-bronze ring + forged-iron spearhead + inlaid gem)

local function isPlayerInCombat()
	if S.inCombat then return true end
	if InCombatLockdown and InCombatLockdown() then return true end
	if UnitAffectingCombat then
		local ok, c = pcall(UnitAffectingCombat, "player")
		if ok and not ns.isSecret(c) and c then return true end
	end
	return false
end

-- Turns the compass arrow to an angle (as Explore.relativeAngle) and colours it by it, or in the colour given
function H.pointArrow(hud, rel, isCorpse, overrideR, overrideG, overrideB)
	local st = H.getArrowStyle()
	if hud._appliedStyle ~= st then
		H.applyHudArrowStyle(hud, st)
	end
	local arrow, gem = hud._arrow, hud._gem
	local r, g, b = Explore.headingColor(rel)
	if overrideR then r, g, b = overrideR, overrideG, overrideB end
	if st.is3d and ns.ARROW3D_SPEC then
		local spec = ns.ARROW3D_SPEC
		local twoPi = 2 * math.pi
		local norm = (rel or 0) % twoPi
		local idx = math.floor((norm / twoPi) * spec.count + 0.5) % spec.count
		local col = idx % spec.cols
		local row = math.floor(idx / spec.cols)
		local l = (col * spec.cellW) / spec.texW
		local rr = ((col + 1) * spec.cellW) / spec.texW
		local tt = (row * spec.cellH) / spec.texH
		local bb = ((row + 1) * spec.cellH) / spec.texH
		if arrow.SetRotation then arrow:SetRotation(0) end
		if gem and gem.SetRotation then gem:SetRotation(0) end
		if arrow.SetTexCoord then arrow:SetTexCoord(l, rr, tt, bb) end
		if gem and gem.SetTexCoord then gem:SetTexCoord(l, rr, tt, bb) end
		if isCorpse then
			arrow:SetVertexColor(1.0, 0.88, 0.84, 1.0)
			if gem then gem:SetVertexColor(1.0, 0.22, 0.22, 1.0) end
		else
			arrow:SetVertexColor(1.0, 1.0, 1.0, 1.0)
			if gem then gem:SetVertexColor(r, g, b, 1.0) end
		end
	else
		if arrow.SetTexCoord then arrow:SetTexCoord(0, 1, 0, 1) end
		if gem and gem.SetTexCoord then gem:SetTexCoord(0, 1, 0, 1) end
		if arrow.SetRotation then arrow:SetRotation(rel) end
		if gem and gem.SetRotation then gem:SetRotation(rel) end
		if isCorpse then
			arrow:SetVertexColor(1.0, 0.86, 0.82, 1.0)
			if gem then gem:SetVertexColor(1.0, 0.24, 0.28, 1.0) end
		else
			arrow:SetVertexColor(0.90 + 0.10 * r, 0.90 + 0.10 * g, 0.90 + 0.10 * b, 1.0)
			if gem then gem:SetVertexColor(r, g, b, 1.0) end
		end
	end
end

-- Where the compass points and how far that is: kind, angle (as Explore.relativeAngle), yards. Where there is a road to
-- walk, both are those along it. kind: "stop", the first stop of the travel advice (a flight master or a dock); "here", a
-- target on the player's map; "far", one on another map of the same continent; "corpse", a corpse on another map, seen on
-- the continent's map; nil when the game cannot place one of the two.
function H.compassHeading(target, advice, pMap, px, py, facing)
	local roadRel, roadYd = nil, nil
	if not target.isCorpse and ns.Travel then roadRel, roadYd = ns.Travel.roadHeading(target, facing) end
	if advice and advice.stop then
		if roadRel then return "stop", roadRel, roadYd end
		local rel, yd = ns.Travel.headingTo(advice.stop, facing)
		if rel then return "stop", rel, yd end
	end
	if pMap == target.mapID and px and py then
		local ww, wh = Core.getMapWorldSize(target.mapID)
		return "here", roadRel or Explore.relativeAngle(px, py, target.nx, target.ny, facing, ww, wh),
			roadYd or Explore.estimateYards(px, py, target.nx, target.ny, ww, wh)
	end
	if target.isCorpse and pMap then
		local parentA = Core.getParentMapID(pMap)
		local parentB = Core.getParentMapID(target.mapID)
		if parentA and parentA == parentB then
			local cpx, cpy = Core.getPlayerPosOnMap(parentA)
			local ccx, ccy = Core.getCorpsePosOnMap(parentA)
			if cpx and cpy and ccx and ccy then
				local ww, wh = Core.getMapWorldSize(parentA)
				return "corpse", Explore.relativeAngle(cpx, cpy, ccx, ccy, facing, ww, wh),
					Explore.estimateYards(cpx, cpy, ccx, ccy, ww, wh)
			end
		end
	end
	if pMap and px and py then
		local rel, yd = Core.getCrossMapHeading(pMap, px, py, target.mapID, target.nx, target.ny, facing)
		if rel then return "far", roadRel or rel, roadYd or yd end
	end
	return nil
end

-- The compass's texts: the target's name, the yards with the time they take, a line below them and the steps of the way
function H.writeCompass(hud, target, advice, pMap, kind, yd, speed)
	local isTr = ns.isTr()
	-- Title styling: coral-red for Corpse, bright gold for normal waypoints
	if target.isCorpse then
		hud._title:SetTextColor(1.0, 0.48, 0.42)
		local tName = (pMap and pMap ~= target.mapID)
			and (L("Cesedin", "Your Corpse") .. " (" .. Core.getMapName(target.mapID) .. ")")
			or L("Cesedin", "Your Corpse")
		hud._title:SetText(T(tName))
	else
		hud._title:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
		hud._title:SetText(T(target.label or ""))
	end

	local spot = kind ~= "here" and kind ~= "stop"
		and Core.getMapName(target.mapID) .. " (" .. Explore.formatCoords(target.nx, target.ny) .. ")" or nil
	local dist = yd and Explore.formatDistance(yd, isTr)
	if not kind then
		hud._sub:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
		hud._sub:SetText(T(spot))
	elseif kind == "here" and yd and yd <= 40 then
		hud._sub:SetTextColor(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
		local closeLabel = target.isCorpse
			and L("Canlanabilirsin!", "In rez range!")
			or (target.overlayKey and L("Bölge çevresi (içine gir)", "Near area (step inside)"))
			or L("Çok yakın!", "Almost there!")
		hud._sub:SetText(T(dist .. "  (" .. closeLabel .. ")"))
	else
		if kind == "corpse" then hud._sub:SetTextColor(1.0, 0.86, 0.65) else hud._sub:SetTextColor(0.96, 0.97, 1.0) end
		if not dist then
			dist = kind == "here" and Explore.formatCoords(target.nx, target.ny) or kind == "corpse" and Core.getMapName(target.mapID) or ""
		end
		local eta = yd and Explore.formatETA(yd, speed, isTr)
		hud._sub:SetText(T(eta and (dist .. "  (" .. eta .. ")") or dist))
	end

	local detail = nil
	if advice and advice.text then
		hud._detail:SetTextColor(0.55, 0.85, 1.0)
		detail = H.travelIconText(advice.iconPt) .. T(advice.text)
	else
		local passes = (kind == "here" or kind == "far") and (not target.isCorpse) and ns.Travel and ns.Travel.getRoutePasses and ns.Travel.getRoutePasses(target) or nil
		local passLine = passes and ns.Travel.formatPassLine and ns.Travel.formatPassLine(passes) or nil
		if passLine then
			hud._detail:SetTextColor(0.38, 0.96, 0.72)
			detail = (kind == "far" and spot) and T(spot .. " | " .. passLine) or T(passLine)
		else
			hud._detail:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
			if kind == "here" and not target.isCorpse and target.overlayKey then
				local analysis = Core.getZoneAnalysis(target.mapID)
				if analysis and analysis.remaining > 0 then
					detail = T(string.format(L("%d keşif noktası kaldı", "%d discovery points left"), analysis.remaining))
				end
			elseif kind == "far" or kind == "corpse" then
				detail = T(spot)
			end
		end
	end
	if detail then
		hud._detail:SetText(detail)
		hud._detail:Show()
	else
		hud._detail:Hide()
	end
	H.showDetailPicture(hud, advice and advice.text and advice.iconPt or nil)
	H.showSteps(hud, not target.isCorpse and ns.Travel and ns.Travel.getSteps(target) or nil)
end

local function buildTrackerHUD()
	if W.hud then return W.hud end
	local hud = CreateFrame("Button", "NavigatorForeverTrackerHUD", UIParent)
	hud:SetSize(220, 132)
	hud:SetFrameStrata("MEDIUM")
	hud:SetClampedToScreen(true)
	hud:SetMovable(true)
	hud:EnableMouse(true)
	hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	hud:RegisterForDrag("LeftButton")
	if hud.SetDontSavePosition then hud:SetDontSavePosition(true) end
	hud:Hide()

	local ring = hud:CreateTexture(nil, "BACKGROUND")
	ring:SetSize(74, 74)
	ring:SetPoint("TOP", hud, "TOP", 0, -2)
	ring:SetTexture(ns.COMPASS_RING_TEX)
	hud._ring = ring

	local arrow = hud:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(64, 64)
	arrow:SetPoint("CENTER", ring, "CENTER", 0, 0)
	arrow:SetTexture(ns.ARROW_TEX)
	hud._arrow = arrow

	-- Inlaid faceted crystal overlay: rotates in lockstep with the forged spearhead & glows Emerald/Amber/Ruby
	local gem = hud:CreateTexture(nil, "OVERLAY")
	gem:SetSize(64, 64)
	gem:SetPoint("CENTER", ring, "CENTER", 0, 0)
	gem:SetTexture(ns.ARROW_GEM_TEX)
	hud._gem = gem

	-- Line 1: Destination / Corpse name (crisp FRIZQT outline)
	local title = makeText(hud, 13, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3], "OUTLINE")
	title:SetPoint("TOP", ring, "BOTTOM", 0, -3)
	title:SetWidth(240)
	title:SetJustifyH("CENTER")
	hud._title = title

	-- Line 2: Clear distance + live ETA ("1.4 km  (~2 dk 10 sn)" or "240 m  (~22 sn)")
	local sub = makeText(hud, 12, FONT, 0.96, 0.96, 0.96, "OUTLINE")
	sub:SetPoint("TOP", title, "BOTTOM", 0, -2)
	sub:SetWidth(240)
	sub:SetJustifyH("CENTER")
	hud._sub = sub

	-- Line 3: Clear context line (only for discovery targets: "13 keşif noktası kaldı")
	local detail = makeText(hud, 10, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3], "OUTLINE")
	detail:SetPoint("TOP", sub, "BOTTOM", 0, -2)
	detail:SetWidth(240)
	detail:SetJustifyH("CENTER")
	detail:Hide()
	hud._detail = detail

	H.applyHudArrowStyle(hud)

	hud:SetScript("OnDragStart", function(self)
		if IsAltKeyDown and IsAltKeyDown() and not InCombatLockdown() then
			self:StartMoving()
		end
	end)
	hud:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		if ns.db then
			local p, _, rp, x, y = self:GetPoint()
			ns.db.hudPoint = { p, rp, x, y }
		end
	end)
	hud:SetScript("OnClick", function(_, btn)
		if InCombatLockdown and InCombatLockdown() then return end
		if btn == "RightButton" then
			Core.clearWaypoint()
		elseif IsShiftKeyDown and IsShiftKeyDown() then
			Core.guideNearest()
		elseif ns.activeTarget and WorldMapFrame then
			if WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and ToggleWorldMap then
				pcall(ToggleWorldMap)
			end
			Core.showMap(ns.activeTarget.mapID)
		end
	end)

	local tick, textAge = 0, 1
	local textFor, textAdvice, textKind, textPasses = nil, nil, nil, nil -- what the texts were written for
	local lastSpeed = 7.0
	local lastFacing = 0
	local function updateCompassTick(self)
		local target = ns.activeTarget
		local hideForCombat = isPlayerInCombat() and ns.db and ns.db.hideHudInCombat ~= false
		if not target or not ns.db or not ns.db.showTrackerHUD or hideForCombat or Core.usingTomTom() then
			self:Hide()
			return
		end

		-- Track player's live speed (yd/s); GetUnitSpeed can return a secret value in combat on WoW Forever 1.60+!
		if GetUnitSpeed then
			local okSp, spd = pcall(GetUnitSpeed, "player")
			spd = okSp and num(spd) or nil
			if spd and spd >= 1.5 then
				lastSpeed = spd
			end
			if ns.Travel then ns.Travel.noteSpeed(spd) end
		end

		local pMap, px, py = Core.getPlayerMapAndPos()
		if Core.checkWaypointArrival(pMap, px, py) then
			-- The explorer tour may have set the next target: the compass stays, a hidden one would not tick again
			if not ns.activeTarget then self:Hide() end
			return
		end
		if GetPlayerFacing then
			local okF, f = pcall(GetPlayerFacing)
			local fn = okF and num(f) or nil
			if fn then lastFacing = fn end
		end

		local advice = (not target.isCorpse) and ns.Travel and ns.Travel.getAdvice(target) or nil
		local passes = (not target.isCorpse) and ns.Travel and ns.Travel.getRoutePasses and ns.Travel.getRoutePasses(target) or nil
		local kind, rel, yd = H.compassHeading(target, advice, pMap, px, py, lastFacing)
		if kind then
			H.pointArrow(self, rel, target.isCorpse)
		else
			H.pointArrow(self, 0, target.isCorpse, 1.0, 0.82, 0.32)
		end
		-- The arrow turns at every tick; the texts keep up with a few times a second, and with every new target or advice
		if textAge >= 0.2 or textFor ~= target or textAdvice ~= advice or textKind ~= kind or textPasses ~= passes then
			textAge, textFor, textAdvice, textKind, textPasses = 0, target, advice, kind, passes
			local speed = target.isCorpse and math.max(lastSpeed, 8.75) or lastSpeed
			H.writeCompass(self, target, advice, pMap, kind, yd, speed)
		end
	end
	hud:SetScript("OnShow", function() textAge = 1 end)
	hud:SetScript("OnUpdate", function(self, elapsed)
		tick = tick + (elapsed or 0)
		if tick < 0.03 then return end
		textAge = textAge + tick
		tick = 0
		pcall(updateCompassTick, self)
	end)

	W.hud = hud
	UI.resetHudPosition(true)
	return hud
end

-- On-screen quest timers: a small window in the game's own frame art, like its Clock and Stopwatch, with the
-- quest's name and a bar per timed quest that empties as the time runs out ("Kalan 24:50" on it). Drag it to move
-- it; the button at its top right shrinks it to its title row and brings it back.
local TIMER = { w = 240, head = 32, row = 46, pad = 12,
	-- Forever's own timer-bar fills (its breath bar's, a channel's green, an interrupted cast's red)
	fill = { normal = "ui-castingbar-filling-applyingcrafting", done = "ui-castingbar-filling-channel", low = "ui-castingbar-interrupted" },
}

-- The buttons at a window's top right in the game's own art: the world map's red buttons on Forever (atlas, pressed
-- atlas), its older ones on Classic Era (texture, pressed texture)
H.RED_BUTTON = {
	condense = { "RedButton-Condense", "RedButton-Condense-Pressed",
		"Interface\\Buttons\\UI-Panel-SmallerButton-Up", "Interface\\Buttons\\UI-Panel-SmallerButton-Down" },
	expand = { "RedButton-Expand", "RedButton-Expand-Pressed",
		"Interface\\Buttons\\UI-Panel-BiggerButton-Up", "Interface\\Buttons\\UI-Panel-BiggerButton-Down" },
	close = { "RedButton-Exit", "RedButton-exit-pressed",
		"Interface\\Buttons\\UI-Panel-MinimizeButton-Up", "Interface\\Buttons\\UI-Panel-MinimizeButton-Down" },
}

-- A window that stays on the screen, moved by dragging it; its place is kept in ns.db[pointKey]. pinTop: it hangs from
-- its top right corner, so that the title row stays where it is while the window gets taller or shorter.
function H.makeScreenWindow(name, w, h, pointKey, pinTop)
	local f = CreateFrame("Frame", name, UIParent, BD)
	f:SetSize(w, h)
	-- In the minimap cluster's own layer (LOW) at its lowest level, so the minimap and anything opened from it (button
	-- bins, menus, layer lines) draws over the window whole; the game's own quest timer frame sits low as well
	f:SetFrameStrata("LOW")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	styleCamelotWindow(f)
	-- Keep the whole window within a few frame levels (border just above the bars, button above the border), so another
	-- addon's menu opened over it, such as a minimap button bin, covers it whole instead of slipping between its layers
	if f._borderFrame then f._borderFrame:SetFrameLevel((f:GetFrameLevel() or 1) + 3) end
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		if ns.db then
			local p, _, rp, x, y = self:GetPoint()
			ns.db[pointKey] = { p, rp, x, y }
			if pinTop then H.pinTopRight(self, pointKey) end
		end
	end)
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("TOPLEFT", f, "TOPLEFT", TIMER.pad, -9)
	f._icon = icon
	return f
end

-- Hangs a window from its top right corner, at the place it is at
function H.pinTopRight(f, pointKey)
	if f:GetPoint() == "TOPRIGHT" then return end
	local x, y = f:GetRight(), f:GetTop()
	if x and y then
		f:ClearAllPoints()
		f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x, y)
		ns.db[pointKey] = { "TOPRIGHT", "BOTTOMLEFT", x, y }
	end
end

-- Puts a window to its kept place; false when it has none
function H.placeScreenWindow(f, pointKey)
	f:ClearAllPoints()
	local pt = pointKey and ns.db and ns.db[pointKey]
	if not (pt and pt[1]) then return false end
	f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
	return true
end

-- A red button of a window, above its border art
function H.makeRedButton(f, art, onClick)
	local b = CreateFrame("Button", nil, f)
	b:SetSize(22, 22)
	b:SetFrameLevel((f:GetFrameLevel() or 1) + 4)
	b._atlas = atlasExists(art[1]) and atlasExists(art[2])
	b._normal = b:CreateTexture(nil, "ARTWORK")
	b._normal:SetAllPoints(b)
	b:SetNormalTexture(b._normal)
	b._pushed = b:CreateTexture(nil, "ARTWORK")
	b._pushed:SetAllPoints(b)
	b:SetPushedTexture(b._pushed)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(b)
	if not (b._atlas and atlasExists("RedButton-Highlight") and setAtlas(hl, "RedButton-Highlight", false)) then
		hl:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
	end
	if hl.SetBlendMode then hl:SetBlendMode("ADD") end
	b:SetHighlightTexture(hl)
	b:SetScript("OnClick", onClick)
	H.paintRedButton(b, art)
	return b
end

function H.paintRedButton(b, art)
	if b._atlas then
		setAtlas(b._normal, art[1], false)
		setAtlas(b._pushed, art[2], false)
	else
		b._normal:SetTexture(art[3])
		b._pushed:SetTexture(art[4])
	end
end

-- The minimize button's art: condense while the window is whole, expand while it is minimized
function H.paintMiniButton(b, minimized)
	minimized = minimized == true
	H.paintRedButton(b, H.RED_BUTTON[minimized and "expand" or "condense"])
	b._minimized = minimized
end

local function buildQuestTimerFrame()
	local f = H.makeScreenWindow("NavigatorForeverQuestTimers", TIMER.w, TIMER.head + TIMER.row + 6, "questTimerPoint")
	local icon = f._icon
	icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
	if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	local title = makeText(f, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	title:SetText(T(L("Görev Süreleri", "Quest Timers")))
	f._title = title

	-- One button at the title row's right end, above the border art: minimize / restore, in the world map's own art.
	-- There is no X: the window never hides while a timer runs (Settings > Show Quest Timers on Screen turns it off).
	-- Minimized, only the title row stays, with the time left of the timer that runs out first.
	local mini = H.makeRedButton(f, H.RED_BUTTON.condense, function()
		H.setQuestTimersMinimized(not (ns.db and ns.db.questTimersMinimized == true))
	end)
	mini:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -6)
	H.paintMiniButton(mini, ns.db and ns.db.questTimersMinimized == true)
	f._mini = mini

	-- Minimized: the time left, between the title and the buttons
	local left = makeText(f, 12, FONT, 1, 1, 1)
	left:SetPoint("RIGHT", mini, "LEFT", -4, 0)
	left:SetJustifyH("RIGHT")
	left:Hide()
	f._left = left

	f:SetScript("OnUpdate", function(self, elapsed)
		self._acc = (self._acc or 0) + (elapsed or 0)
		if self._acc < 0.5 then return end
		self._acc = 0
		H.updateQuestTimerFrame()
	end)
	f._rows = {}
	f:Hide()
	W.questTimers = f
	UI.resetQuestTimerPosition(true)
	return f
end

-- One quest's row: its name in gold, then a bar in the game's own timer-bar art (as its breath bar and cast bar
-- draw it on Forever: fill, background, frame, and the text box under the bar with the time left in it).
-- Classic Era, without those atlases, gets a plain bar in the same place.
function H.getQuestTimerRow(f, i)
	local r = f._rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, f)
	r:SetSize(TIMER.w - TIMER.pad * 2, TIMER.row)
	r:SetPoint("TOPLEFT", f, "TOPLEFT", TIMER.pad, -TIMER.head - (i - 1) * TIMER.row)
	local name = makeText(r, 11, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	name:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	name:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	name:SetJustifyH("LEFT")
	if name.SetWordWrap then name:SetWordWrap(false) end
	r._name = name

	local sb = CreateFrame("StatusBar", nil, r)
	sb:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -16)
	sb:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	sb:SetHeight(13)
	sb:SetMinMaxValues(0, 1)
	sb:SetValue(1)
	r._sb = sb
	r._art = atlasExists(TIMER.fill.normal) and atlasExists("ui-castingbar-frame")

	local textBox = r:CreateTexture(nil, "BACKGROUND", nil, 0)
	textBox:SetPoint("TOPLEFT", sb, "TOPLEFT", 0, 0)
	textBox:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, -14)
	local bg = r:CreateTexture(nil, "BACKGROUND", nil, 1)
	bg:SetPoint("TOPLEFT", sb, "TOPLEFT", -1, 1)
	bg:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 1, -1)
	if r._art then
		setAtlas(textBox, "ui-castingbar-textbox", false)
		setAtlas(bg, "ui-castingbar-background", false)
		-- The frame sits above the fill, as on the game's bar
		local border = sb:CreateTexture(nil, "OVERLAY")
		border:SetPoint("TOPLEFT", sb, "TOPLEFT", -2, 2)
		border:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 2, -2)
		setAtlas(border, "ui-castingbar-frame", false)
	else
		textBox:SetTexture(WHITE)
		textBox:SetVertexColor(0, 0, 0, 0.45)
		bg:SetTexture(WHITE)
		bg:SetVertexColor(0, 0, 0, 0.65)
		sb:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	end

	local timeText = makeText(r, 10, FONT, 1, 1, 1)
	timeText:SetPoint("TOPLEFT", sb, "BOTTOMLEFT", 0, 0)
	timeText:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, -12)
	timeText:SetJustifyH("CENTER")
	r._time = timeText
	f._rows[i] = r
	return r
end

-- Which fill a timer bar gets: red in its last minute, green once the quest is complete, else the breath bar's
function H.questTimerBarKind(secs, complete)
	if secs < 60 then return "low" end
	if complete then return "done" end
	return "normal"
end

-- The plain bar's colour for each kind (Classic Era)
function H.questTimerBarColor(secs, complete)
	local kind = H.questTimerBarKind(secs, complete)
	if kind == "low" then return 0.85, 0.12, 0.10 end
	if kind == "done" then return 0.15, 0.72, 0.15 end
	return 0.20, 0.52, 0.95
end

-- Paints a row's bar: the game's fill atlas for its kind, or the plain bar's colour
function H.paintQuestTimerBar(r, secs, complete)
	if r._art then
		local kind = H.questTimerBarKind(secs, complete)
		if r._fill ~= kind then
			r._fill = kind
			pcall(r._sb.SetStatusBarTexture, r._sb, TIMER.fill[kind])
			r._sb:SetStatusBarColor(1, 1, 1)
		end
	else
		r._sb:SetStatusBarColor(H.questTimerBarColor(secs, complete))
	end
end

-- Minimizes the window to its title row (true) or brings its rows back (false); kept over a reload
function H.setQuestTimersMinimized(on)
	if not ns.db then return end
	ns.db.questTimersMinimized = on == true
	local f = W.questTimers
	-- Pinned by its top right corner, so the window shrinks and grows around its button: the button stays under the mouse
	-- and the title row stays at its height
	if f then H.pinTopRight(f, "questTimerPoint") end
	H.updateQuestTimerFrame()
end

-- Shows a row per running quest timer; hidden when none runs or the setting is off.
-- Minimized, the title row only, with the time left of the timer that runs out first.
function H.updateQuestTimerFrame()
	local f = W.questTimers
	if not f then return end
	if not ns.db or ns.db.showQuestTimers == false then
		f:Hide()
		return
	end
	local timers = Core.getQuestTimers(true)
	if #timers == 0 then
		f:Hide()
		return
	end
	local running = {}
	for _, t in ipairs(timers) do running[t.id] = true end

	-- The bar's full length: the game's time allowed, else the longest time left seen (kept over a reload)
	ns.db.questTimerTotals = ns.db.questTimerTotals or {}
	local totals = ns.db.questTimerTotals
	for id in pairs(totals) do
		if not running[id] then totals[id] = nil end
	end
	local mini = ns.db.questTimersMinimized == true
	local first
	for i, t in ipairs(timers) do
		local total = Core.getQuestTimeAllowed(t.id) or math.max(totals[t.id] or 0, t.secs)
		totals[t.id] = total
		if not first or t.secs < first.secs then first = t end
		if not mini then
			local r = H.getQuestTimerRow(f, i)
			r._name:SetText(T(t.name or ("#" .. tostring(t.id))))
			r._time:SetText(T(H.formatQuestTimerTag(t.secs)))
			r._sb:SetValue(math.max(0, math.min(1, t.secs / total)))
			H.paintQuestTimerBar(r, t.secs, Core.isQuestComplete(t.id))
			r:Show()
		end
	end
	for i = (mini and 1 or #timers + 1), #f._rows do f._rows[i]:Hide() end
	if f._mini._minimized ~= mini then H.paintMiniButton(f._mini, mini) end
	-- The corner rivets are left out on the small title row, as on a minimized dock
	for _, rv in ipairs(f._rivets or {}) do rv:SetShown(not mini) end
	if mini then
		f._left:SetText(T(H.formatQuestTimer(first.secs)))
		f._left:SetTextColor(H.questTimerColor(first.secs, Core.isQuestComplete(first.id)))
		f._left:Show()
		f:SetSize(H.questTimerMiniWidth(f), TIMER.head + 2)
	else
		f._left:Hide()
		f:SetSize(TIMER.w, TIMER.head + #timers * TIMER.row + 6)
	end
	f:Show()
end

-- The minimized window is just as wide as its title row needs, with no empty room between the title and the time:
-- the title's left edge (pad, icon, 6 px), the title, 10 px, the time, 4 px, the button and its 5 px margin. The
-- time's room is rounded up to 6 px, so the countdown's changing digits do not make the window jitter.
function H.questTimerMiniWidth(f)
	local function width(fs)
		local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
		return (type(w) == "number" and not ns.isSecret(w) and w > 0) and w or nil
	end
	local tw, lw = width(f._title), width(f._left)
	if not tw or not lw then return TIMER.w end
	local need = TIMER.pad + 18 + 6 + tw + 10 + math.ceil((lw + 2) / 6) * 6 + 4 + 22 + 5
	return math.min(TIMER.w, math.ceil(need))
end

function UI.resetQuestTimerPosition(useSaved)
	local f = W.questTimers
	if not f then return end
	if not H.placeScreenWindow(f, useSaved and "questTimerPoint") then
		-- Below the navigation arrow's default place
		f:SetPoint("TOP", UIParent, "TOP", 0, -232)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The dungeon tracker: a window beside the game, map open or closed, with every quest of the dungeon the player follows:
-- what is left to do for the ones in the log, who gives the others, and under a locked one the quests that come first.
-- A click leads the arrow to a quest's next place, and from there on it goes on by itself as the quest does: from the
-- giver to the objectives, to the turn-in, and from a pre-quest to the next. Opened from the dungeon's own place in the
-- Dungeons list; each character has a dungeon of its own.
H.TRACKER = { w = 300, head = 32, pad = 12, gutter = 12, list = 360, empty = 34 }

function H.getCharKey()
	local ok, guid = pcall(UnitGUID, "player")
	return ok and type(guid) == "string" and not ns.isSecret(guid) and guid or "?"
end

-- The key of the dungeon this character follows, or nil
function H.getTrackedKey()
	local all = ns.db and ns.db.trackedDungeons
	return type(all) == "table" and all[H.getCharKey()] or nil
end

-- Follows a dungeon in the window, or closes it (nil)
function H.trackDungeon(key)
	if not ns.db then return end
	ns.db.trackedDungeons = type(ns.db.trackedDungeons) == "table" and ns.db.trackedDungeons or {}
	ns.db.trackedDungeons[H.getCharKey()] = key
	if key then ns.db.dungeonTrackerMinimized = false end
	S.follow = nil
	if W.dungeonTracker then W.dungeonTracker._scroll:SetVerticalScroll(0) end
	UI.updateDungeonTracker()
	if W.menu and W.menu:IsShown() then updateMenuContent() end
end

function H.buildDungeonTracker()
	local K = H.TRACKER
	local f = H.makeScreenWindow("NavigatorForeverDungeonTracker", K.w, K.head + K.empty, "dungeonTrackerPoint", true)

	local close = H.makeRedButton(f, H.RED_BUTTON.close, function() H.trackDungeon(nil) end)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -6)
	f._close = close
	local mini = H.makeRedButton(f, H.RED_BUTTON.condense, function()
		if not ns.db then return end
		ns.db.dungeonTrackerMinimized = not ns.db.dungeonTrackerMinimized
		UI.updateDungeonTracker()
	end)
	mini:SetPoint("RIGHT", close, "LEFT", 1, 0)
	f._mini = mini

	-- How many of the dungeon's quests are done, and its name in the room that is left
	local count = makeText(f, 12, FONT, 1, 1, 1)
	count:SetPoint("RIGHT", mini, "LEFT", -5, 0)
	count:SetJustifyH("RIGHT")
	f._count = count
	local title = makeText(f, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	title:SetPoint("LEFT", f._icon, "RIGHT", 6, 0)
	title:SetPoint("RIGHT", count, "LEFT", -6, 0)
	title:SetJustifyH("LEFT")
	if title.SetWordWrap then title:SetWordWrap(false) end
	f._title = title

	local scroll = CreateFrame("ScrollFrame", nil, f)
	scroll:SetPoint("TOPLEFT", f, "TOPLEFT", K.pad - 4, -K.head)
	scroll:SetSize(K.w - K.pad - K.gutter, K.empty)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(K.w - K.pad - K.gutter, K.empty)
	scroll:SetScrollChild(child)
	f._scroll, f._child = scroll, child
	f._bar, f._syncBar = attachNativeScrollBar(scroll, f)
	if f._bar then
		f._bar:ClearAllPoints()
		f._bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", -1, -2)
		f._bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", -1, 4)
	end

	local empty = makeText(child, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	empty:SetPoint("TOPLEFT", child, "TOPLEFT", 6, -6)
	empty:SetWidth(K.w - K.pad - K.gutter - 12)
	empty:SetJustifyH("LEFT")
	f._empty = empty

	f._rows, f._items = {}, {}
	f:Hide()
	W.dungeonTracker = f
	UI.resetDungeonTrackerPosition(true)
	return f
end

function UI.resetDungeonTrackerPosition(useSaved)
	local f = W.dungeonTracker
	if not f then return end
	if not H.placeScreenWindow(f, useSaved and "dungeonTrackerPoint") then
		-- To the right of the party's frames, which stand at the left edge
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 190, -200)
	end
end

function H.getTrackerRow(f, i)
	local r = f._rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, f._child)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- The window moves from its rows as well
	r:RegisterForDrag("LeftButton")
	r:SetScript("OnDragStart", function() local fn = f:GetScript("OnDragStart") if fn then fn(f) end end)
	r:SetScript("OnDragStop", function() local fn = f:GetScript("OnDragStop") if fn then fn(f) end end)

	local hl = r:CreateTexture(nil, "BACKGROUND")
	hl:SetAllPoints(r)
	if atlasExists("questlog-quest-glow-yellow") and setAtlas(hl, "questlog-quest-glow-yellow", false) then
		hl:SetBlendMode("ADD")
	else
		hl:SetTexture(WHITE)
		hl:SetVertexColor(1, 0.85, 0.42, 0.30)
	end
	hl:Hide()
	r._hl = hl
	local icon = r:CreateTexture(nil, "ARTWORK")
	icon:SetSize(14, 14)
	r._icon = icon
	local right = makeText(r, 11, FONT, 0.75, 0.70, 0.62)
	right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -4)
	r._right = right
	-- A long name goes on in a second line
	local name = makeText(r, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 5, -1)
	name:SetJustifyH("LEFT")
	r._name = name
	local under = makeText(r, 11, FONT, 0.76, 0.72, 0.64)
	under:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
	under:SetJustifyH("LEFT")
	if under.SetSpacing then under:SetSpacing(1) end
	r._sub = under

	r:SetScript("OnEnter", function(self)
		if not self._item then return end
		self._hl:SetAlpha(0.55)
		self._hl:Show()
		if GameTooltip then H.showQuestTip(self, self._item) end
	end)
	r:SetScript("OnLeave", function(self)
		H.lightTrackerRow(self)
		if GameTooltip then GameTooltip:Hide() end
	end)
	r:SetScript("OnClick", function(self, btn)
		local it = self._item
		if not it or Core.tryLinkQuestToChat(it.quest.id) then return end
		if btn == "RightButton" then
			H.openTrackedQuest(it)
		else
			H.followQuest(it)
			UI.updateDungeonTracker()
		end
	end)
	f._rows[i] = r
	return r
end

-- The quest the arrow follows stays lit
function H.lightTrackerRow(r)
	local on = S.follow ~= nil and r._item ~= nil and S.follow.id == r._item.quest.id
	r._hl:SetAlpha(0.40)
	r._hl:SetShown(on)
end

-- Beside the window, on the side that has more room
function H.placeTrackerTip(row)
	local f = W.dungeonTracker
	local cx, half = num(f:GetCenter()), num(UIParent:GetWidth())
	GameTooltip:ClearAllPoints()
	if cx and half and cx > half / 2 then
		GameTooltip:SetPoint("TOPRIGHT", row, "TOPLEFT", -18, 0)
	else
		GameTooltip:SetPoint("TOPLEFT", row, "TOPRIGHT", 22, 0)
	end
end

function H.getTrackedItem(id)
	for _, it in ipairs(W.dungeonTracker and W.dungeonTracker._items or {}) do
		if it.quest.id == id then return it end
	end
	return nil
end

-- How far a quest of the player's is: 0 locked, 1 to be taken, 2 in the log (a little more with each objective done, a
-- little less while it has none: just taken, the game may not have them yet), 3 to be turned in
function H.getQuestStage(it)
	local st = it.quest.status
	if st ~= "active" then return st == "available" and 1 or 0 end
	if it.complete then return 3 end
	local objectives, done = Core.getQuestObjectives(it.quest.id) or {}, 0
	for _, o in ipairs(objectives) do
		if o.done then done = done + 1 end
	end
	return (#objectives > 0 and 2 or 1.9) + done / 100
end

-- Leads the arrow to a quest and stays with it. A locked one starts with the first quest before it that can be done now.
function H.followQuest(it)
	local rootId = it.stepForId or it.quest.id
	if it.quest.status == "locked" then
		local root = H.getTrackedItem(rootId)
		for _, st in ipairs(root and root.quest.steps or {}) do
			local step = st.status ~= "locked" and H.getTrackedItem(st.id)
			if step then
				it = step
				break
			end
		end
	end
	S.follow = nil
	if H.goToQuest(it) then
		S.follow = { id = it.quest.id, root = rootId, stage = H.getQuestStage(it), target = ns.activeTarget }
	end
end

-- Called when something changed in the quests: the arrow goes on with the quest it follows. It stops once the player
-- takes it away or points it somewhere else.
function H.followOn()
	local fo = S.follow
	if not fo then return end
	local at = ns.activeTarget
	-- Dead, the arrow leads to the corpse; after that it comes back to the same place
	if at and at.isCorpse then return end
	if at and at.mapID == fo.target.mapID and at.nx == fo.target.nx and at.ny == fo.target.ny then fo.target = at end
	if at ~= fo.target and not (at == nil and ns.arrivedAt == fo.target) then
		S.follow = nil
		return
	end
	local it = H.getTrackedItem(fo.id)
	if it then
		if it.quest.status == "locked" then
			-- None of the ones before it could be taken when it was clicked, or Questie heard late that one was turned in
			local root = H.getTrackedItem(fo.root)
			for _, st in ipairs(root and root.quest.steps or {}) do
				if st.status ~= "locked" and H.getTrackedItem(st.id) then
					H.followQuest(root)
					return
				end
			end
		end
		local stage = H.getQuestStage(it)
		if stage <= fo.stage then return end
		if stage < 3 and fo.stage > 1 then
			-- One objective done: on to the next one, unless that is at the same place. Inside the dungeon there is
			-- nothing to lead to: looked at again outside, or once the quest is to be turned in
			if Core.getCurrentInstanceInfo() then return end
			local nav = Core.resolveActiveQuestNavTarget(fo.id, it.mapID)
			local t = fo.target
			if not nav or nav.mapID == t.mapID and math.abs(nav.nx - t.nx) < 0.01 and math.abs(nav.ny - t.ny) < 0.01 then
				fo.stage = stage
				return
			end
		end
		it.stepForId = fo.root
		H.followQuest(it)
		return
	end
	-- It is done: the quest it was for, or the next one before that
	local root = fo.root ~= fo.id and H.getTrackedItem(fo.root)
	if root then
		H.followQuest(root)
	else
		S.follow = nil
	end
end

-- Opens a quest of the window on the map: in the Quest Log, or its details in the panel with its giver marked
function H.openTrackedQuest(it)
	local q = it.quest
	if Core.mapLocked(true) then return end
	if q.status == "active" then
		Core.openQuestDetails(q.id)
		return
	end
	S.questFilter, S.dungeonPick = "dungeons", H.getTrackedKey()
	-- Opening the map can open the panel by itself, and openMenu would then close it again
	for _ = 1, 2 do
		if not (W.menu and W.menu:IsShown()) then UI.openMenu("quests") end
	end
	if not (W.menu and W.menu:IsShown()) then return end
	setActiveTab("quests")
	openInPanelQuestDetail(q.id, it.mapID, q.status, false, 0)
end

-- Fills the window, or hides it when this character follows no dungeon
function UI.updateDungeonTracker()
	local f = W.dungeonTracker
	if not f then return end
	local key = H.getTrackedKey()
	local dungeon
	for _, d in ipairs(key and Core.getDungeonList() or {}) do
		if d.key == key then dungeon = d end
	end
	if not dungeon then
		f:Hide()
		-- Questie needs a while after the login: looked for again until it is there
		if key and #Core.getDungeonList() == 0 and (S.trackerTries or 0) < 60 and not S.trackerWaiting
			and C_Timer and C_Timer.After then
			S.trackerTries, S.trackerWaiting = (S.trackerTries or 0) + 1, true
			C_Timer.After(2, function()
				S.trackerWaiting = false
				UI.updateDungeonTracker()
			end)
		end
		return
	end
	S.trackerTries = 0

	local K = H.TRACKER
	local sum = Core.getDungeonQuests(dungeon)
	local quests, items = {}, {}
	for _, q in ipairs(sum and sum.quests or {}) do
		if not H.isHiddenLow(q) then quests[#quests + 1] = q end
	end
	H.addDungeonQuestRows(items, quests, dungeon, true)
	for _, it in ipairs(items) do it.tracked = true end
	f._items = items
	H.followOn()

	setTextureOrAtlas(f._icon, dungeon.isRaid and "Raid" or "Dungeon",
		dungeon.isRaid and "Interface\\Minimap\\Raid_Icon" or "Interface\\Minimap\\Dungeon_Icon")
	f._title:SetText(T(dungeon.name))
	local done = sum and sum.completed or 0
	f._count:SetText(done .. "/" .. (done + #(sum and sum.quests or {})))

	local mini = ns.db.dungeonTrackerMinimized == true
	if f._mini._minimized ~= mini then H.paintMiniButton(f._mini, mini) end
	for _, rv in ipairs(f._rivets or {}) do rv:SetShown(not mini) end
	f._scroll:SetShown(not mini)
	if mini then
		if f._bar then f._bar:Hide() end
		f:SetSize(K.w, K.head + 2)
		f:Show()
		return
	end

	local rowW, y = K.w - K.pad - K.gutter, 0
	for i, it in ipairs(items) do
		local r = H.getTrackerRow(f, i)
		r._item = it
		local x = it.indent or 0
		local st = it.quest.status
		r._icon:ClearAllPoints()
		r._icon:SetPoint("TOPLEFT", r, "TOPLEFT", 4 + x, -3)
		-- The game's own marks: a yellow ? to turn in, a grey one while it is under way, ! to be taken, a dim one later
		r._icon:SetTexture(st ~= "active" and "Interface\\GossipFrame\\AvailableQuestIcon"
			or it.complete and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\IncompleteQuestIcon")
		if r._icon.SetDesaturated then r._icon:SetDesaturated(st == "locked") end
		if st == "locked" then
			r._icon:SetVertexColor(0.65, 0.62, 0.58, 0.58)
			r._name:SetTextColor(0.62, 0.58, 0.52)
		else
			r._icon:SetVertexColor(1, 1, 1, 1)
			r._name:SetTextColor(it.diffR, it.diffG, it.diffB)
		end
		-- Only what its icon does not say: the level or the reputation a locked one needs
		local need = (st == "locked" and (it.quest.needLevel or it.quest.needReputation)) and T(it.right) or ""
		r._right:SetText(need)
		local needW = need ~= "" and math.ceil(H.textWidth(r._right)) + 1 or 1
		r._right:SetWidth(needW)
		r._name:SetWidth(rowW - 31 - x - needW)
		r._name:SetText(it.display)
		local text = it.lines or ""
		r._sub:SetWidth(rowW - 27 - x)
		r._sub:SetText(text)
		r._sub:SetShown(text ~= "")
		local h = 8 + math.max(12, r._name.GetStringHeight and num(r._name:GetStringHeight()) or 12)
		if text ~= "" then
			local _, breaks = text:gsub("\n", "")
			h = h + (r._sub.GetStringHeight and num(r._sub:GetStringHeight()) or (breaks + 1) * 12) + 3
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f._child, "TOPLEFT", 0, -y)
		r:SetSize(rowW, h)
		H.lightTrackerRow(r)
		r:Show()
		y = y + h
	end
	for i = #items + 1, #f._rows do
		f._rows[i]._item = nil
		f._rows[i]:Hide()
	end
	f._empty:SetShown(#items == 0)
	if #items == 0 then
		f._empty:SetText(T(#(sum and sum.quests or {}) > 0
			and L("Kalan zindan görevlerinin tümü düşük seviyeli (gizli).", "All remaining dungeon quests are low-level (hidden).")
			or L("Bu zindanın bütün görevleri tamam!", "Every quest of this dungeon is done!")))
		y = K.empty
	end

	local view = math.min(y, K.list)
	f._child:SetHeight(y)
	f._scroll:SetHeight(view)
	f:SetSize(K.w, K.head + view + 10)
	if f._scroll:GetVerticalScroll() > y - view then f._scroll:SetVerticalScroll(math.max(0, y - view)) end
	f._syncBar()
	f:Show()
end

function UI.resetHudPosition(useSaved)
	if not W.hud then return end
	W.hud:ClearAllPoints()
	local pt = useSaved and ns.db and ns.db.hudPoint
	if pt and pt[1] then
		W.hud:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
	else
		W.hud:SetPoint("TOP", UIParent, "TOP", 0, -90)
	end
end

local function updateTrackerHUDVisibility()
	if not W.hud then return end
	local hideForCombat = isPlayerInCombat() and ns.db and ns.db.hideHudInCombat ~= false
	-- TomTom's arrow replaces our compass when the player chose it (Core.usingTomTom)
	local show = ns.activeTarget ~= nil and ns.db and ns.db.showTrackerHUD == true and not hideForCombat
		and not Core.usingTomTom()
	W.hud:SetShown(show)
end

function UI.setCombatState(inCombat)
	S.inCombat = inCombat == true
	if not S.inCombat and S.miniClickPending then
		H.syncMinimapRightClick()
	end
	updateTrackerHUDVisibility()
end

-- ---------------------------------------------------------------------------------------------
-- WorldMap scale & Classic-only fade-while-moving

function UI.applyMapScale()
	if not WorldMapFrame or not ns.db then return end
	if InCombatLockdown and InCombatLockdown() then return end
	local isMax = WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
	if isMax then
		WorldMapFrame:SetScale(1.0)
	else
		WorldMapFrame:SetScale(ns.db.mapScale or 1.0)
	end
	H.scheduleZoneBarPosition()
end

local function buildFadeWatcher()
	if W.fadeWatcher or not ns.isClassicEra then return end
	local f = CreateFrame("Frame", nil, WorldMapFrame)
	local acc = 0
	f:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + (elapsed or 0)
		if acc < 0.08 then return end
		acc = 0
		if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
		if not ns.db or not ns.db.fadeWhileMoving then
			if S.fadeApplied then
				WorldMapFrame:SetAlpha(1.0)
				S.fadeApplied = false
			end
			return
		end
		local moving = IsPlayerMoving and IsPlayerMoving()
		local over = WorldMapFrame.IsMouseOver and WorldMapFrame:IsMouseOver()
		if moving and not over then
			WorldMapFrame:SetAlpha(ns.db.fadeAlpha or 0.45)
			S.fadeApplied = true
		elseif S.fadeApplied then
			WorldMapFrame:SetAlpha(1.0)
			S.fadeApplied = false
		end
	end)
	W.fadeWatcher = f
end

-- ---------------------------------------------------------------------------------------------
-- Minimap button (works on BOTH WoW Forever and Classic Era)

local function positionMinimapButton()
	if not W.miniBtn or not Minimap then return end
	local angle = math.rad((ns.db and ns.db.minimapAngle) or 215)
	local mw = (Minimap.GetWidth and num(Minimap:GetWidth())) or 140
	local mh = (Minimap.GetHeight and num(Minimap:GetHeight())) or mw
	if mw <= 0 then mw = 140 end
	if mh <= 0 then mh = mw end
	local rx = (mw * 0.5) + 6
	local ry = (mh * 0.5) + 6
	local cx, cy = math.cos(angle), math.sin(angle)
	local x, y
	if H.isMinimapSquare and H.isMinimapSquare() then
		local diag = 1.41421356
		x = math.max(-rx, math.min(rx, cx * rx * diag))
		y = math.max(-ry, math.min(ry, cy * ry * diag))
	else
		x = cx * rx
		y = cy * ry
	end
	W.miniBtn:ClearAllPoints()
	W.miniBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function buildMinimapButton()
	if W.miniBtn or not Minimap then return end
	local btn = CreateFrame("Button", "NavigatorForeverMinimapButton", Minimap)
	btn:SetSize(31, 31)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("LeftButton")
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = btn:CreateTexture(nil, "BACKGROUND")
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER", 0, 0)
	icon:SetTexture(ns.LOGO)

	local border = btn:CreateTexture(nil, "OVERLAY")
	border:SetSize(52, 52)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	local function hideTip() if GameTooltip then GameTooltip:Hide() end end
	local function followCursor()
		if not GetCursorPosition or not Minimap.GetCenter then return end
		local mx, my = GetCursorPosition()
		local sc = Minimap.GetEffectiveScale and Minimap:GetEffectiveScale() or 1
		local cx, cy = Minimap:GetCenter()
		if not cx or not cy or sc == 0 then return end
		local ang = math.deg(atan2((my / sc) - cy, (mx / sc) - cx))
		if ns.db then ns.db.minimapAngle = ang end
		positionMinimapButton()
	end
	-- OnUpdate runs during a drag only; a button hidden in the middle of one gets no OnDragStop
	local function stopDrag(self) self:SetScript("OnUpdate", nil) end
	btn:SetScript("OnDragStart", function(self)
		hideTip()
		self:SetScript("OnUpdate", followCursor)
	end)
	btn:SetScript("OnDragStop", stopDrag)
	btn:SetScript("OnHide", stopDrag)
	btn:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			Core.guideNearest()
		elseif IsShiftKeyDown and IsShiftKeyDown() then
			hideTip()
			Core.setMinimapButton(false)
		else
			UI.openMenu()
		end
	end)
	btn:SetScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:ClearLines()
		GameTooltip:AddLine("Navigator Forever " .. ns.VERSION, C_TITLE[1], C_TITLE[2], C_TITLE[3])
		GameTooltip:AddLine(T(L("Sol tık: Harita & Menü", "Left-click: Map & Menu")), 0.9, 0.9, 0.9)
		GameTooltip:AddLine(T(L("Sağ tık: En yakın keşif noktasına yönlendir", "Right-click: Guide to nearest discovery point")), 0.78, 0.92, 1.0)
		GameTooltip:AddLine(T(L("Shift+Sol tık: Bu düğmeyi gizle", "Shift+Left-click: Hide this button")), 0.9, 0.9, 0.9)
		GameTooltip:AddLine(T(L("Sürükle: Yerini değiştir", "Drag: Move it")), 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", hideTip)

	W.miniBtn = btn
	positionMinimapButton()
	if Minimap.HookScript then
		pcall(Minimap.HookScript, Minimap, "OnSizeChanged", positionMinimapButton)
	end
	btn:SetShown(ns.db and ns.db.showMinimapButton ~= false)
end

-- ---------------------------------------------------------------------------------------------
-- Minimap Pin Layer (mirrors ALL Navigator Forever world-map pins onto Minimap: Professions, Discovery, Dungeons, Flights)

local MINI_OUTDOOR_RADII = { [0] = 233.33333, [1] = 200, [2] = 166.66667, [3] = 133.33333, [4] = 100, [5] = 66.66667 }
local MINI_INDOOR_RADII  = { [0] = 150, [1] = 120, [2] = 90, [3] = 60, [4] = 40, [5] = 25 }

function H.getMinimapViewRadius()
	if C_Minimap and type(C_Minimap.GetViewRadius) == "function" then
		local ok, r = pcall(C_Minimap.GetViewRadius)
		r = ok and num(r) or nil
		if r and r > 0 then return r end
	end
	local zoom = (Minimap and Minimap.GetZoom) and num(Minimap:GetZoom()) or 0
	local indoors = false
	if type(IsIndoors) == "function" then
		local ok, ind = pcall(IsIndoors)
		if ok and not ns.isSecret(ind) and ind then indoors = true end
	end
	local tbl = indoors and MINI_INDOOR_RADII or MINI_OUTDOOR_RADII
	return tbl[zoom] or tbl[0] or 233.33333
end

function H.isRotateMinimap()
	if type(GetCVarBool) == "function" then
		local ok, v = pcall(GetCVarBool, "rotateMinimap")
		if ok and not ns.isSecret(v) then return v == true end
	end
	if type(GetCVar) == "function" then
		local ok, v = pcall(GetCVar, "rotateMinimap")
		if ok and not ns.isSecret(v) then return v == "1" end
	end
	return false
end

function H.isMinimapSquare()
	local fn = _G and _G.GetMinimapShape
	if type(fn) == "function" then
		local ok, sh = pcall(fn)
		if ok and type(sh) == "string" then
			return sh == "SQUARE"
		end
	end
	return false
end

function H.acquireMinimapPin(idx)
	local pin = Pools.miniPins[idx]
	if pin then return pin end

	pin = CreateFrame("Button", nil, W.miniOverlay)
	pin:SetSize(18, 18)
	if pin.EnableMouse then pin:EnableMouse(true) end
	if pin.SetMouseClickEnabled then pin:SetMouseClickEnabled(true) end
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local glow = pin:CreateTexture(nil, "BACKGROUND", nil, -1)
	glow:SetPoint("CENTER")
	glow:SetSize(24, 24)
	glow:SetTexture("Interface\\Minimap\\Ping\\ping2")
	glow:SetBlendMode("ADD")
	glow:Hide()
	pin._glow = glow

	-- Plain icon for Discovery / Dungeon / Flight / Waypoint pins (unmasked)
	local plain = pin:CreateTexture(nil, "ARTWORK")
	plain:SetPoint("CENTER")
	plain:SetSize(16, 16)
	plain:Hide()
	pin._plain = plain

	-- Medallion layers for Profession pins (exact match to World Map profession pin design)
	local bg = pin:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(14, 14)
	bg:SetPoint("TOPLEFT", 2, -2)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:Hide()
	pin._bg = bg

	local pIcon = pin:CreateTexture(nil, "ARTWORK")
	pIcon:SetSize(12, 12)
	pIcon:SetPoint("TOPLEFT", 3, -3)
	if pIcon.SetTexCoord then pIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	if pin.CreateMaskTexture then
		local mask = pin:CreateMaskTexture()
		if mask and mask.SetTexture then
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(pIcon)
			if pIcon.AddMaskTexture then pIcon:AddMaskTexture(mask) end
		end
	end
	pIcon:Hide()
	pin._profIcon = pIcon

	local border = pin:CreateTexture(nil, "OVERLAY", nil, 1)
	border:SetSize(31, 31)
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:Hide()
	pin._border = border

	local badge = pin:CreateTexture(nil, "OVERLAY", nil, 2)
	badge:SetSize(10, 10)
	badge:SetPoint("BOTTOMRIGHT", pin, "BOTTOMRIGHT", 2, -2)
	badge:Hide()
	pin._badge = badge

	pin:SetScript("OnEnter", function(self)
		local e = self._entry
		if not e then return end
		if e.kind == "profession" then
			H.populateProfessionTooltip(self, "ANCHOR_LEFT", e.data, e.mapID)
		elseif e.kind == "discovery" then
			H.populateDiscoveryTooltip(self, "ANCHOR_LEFT", e.data, e.mapID, false)
		elseif e.kind == "dungeon" then
			H.populateDungeonTooltip(self, "ANCHOR_LEFT", e.data, e.mapID)
		elseif e.kind == "hiddenPass" then
			H.populateHiddenPassTooltip(self, "ANCHOR_LEFT", e.data, e.mapID)
		elseif e.kind == "flight" then
			H.populateFlightTooltip(self, "ANCHOR_LEFT", e.data, e.mapID)
		elseif e.kind == "waypoint" and GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:ClearLines()
			GameTooltip:AddLine(T(e.data.label or L("Hedef", "Waypoint")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
			GameTooltip:AddLine(T(L("Koordinat: ", "Coords: ")) .. Explore.formatCoords(e.nx, e.ny), 0.78, 0.88, 0.98)
			GameTooltip:AddLine(T(L("Sağ tık: Temizle", "Right-click: Clear")), 0.65, 0.75, 0.85)
			GameTooltip:Show()
		end
	end)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	pin:SetScript("OnClick", function(self, btn)
		local e = self._entry
		if not e then return end
		local sameCoordTarget = ns.activeTarget and ns.activeTarget.mapID == e.mapID
			and not ns.activeTarget.isCorpse
			and math.abs((ns.activeTarget.nx or -9) - (e.nx or -99)) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - (e.ny or -99)) < 0.005
		if e.kind == "profession" then
			if sameCoordTarget then
				Core.clearWaypoint()
			else
				Core.setWaypoint(e.mapID, e.data[1], e.data[2], e.data[3], nil)
			end
		elseif e.kind == "discovery" then
			local pt = e.data
			local isActivePt = ns.activeTarget and ns.activeTarget.overlayKey == pt.key and ns.activeTarget.mapID == e.mapID
			if btn == "LeftButton" and IsShiftKeyDown and IsShiftKeyDown() then
				Core.guideNearest(e.mapID)
			elseif btn == "RightButton" then
				if isActivePt then
					Core.clearWaypoint()
				else
					Core.guideNearest(e.mapID)
				end
			elseif isActivePt then
				Core.clearWaypoint()
			else
				Core.setWaypoint(e.mapID, pt.nx, pt.ny, pt.areaName, pt.key)
			end
		elseif e.kind == "dungeon" then
			if not (IsShiftKeyDown and IsShiftKeyDown() and Core.openDungeonJournal(e.data[3])) then
				if sameCoordTarget then
					Core.clearWaypoint()
				else
					Core.setWaypoint(e.mapID, e.data[1], e.data[2], e.data[3], nil)
				end
			end
		elseif e.kind == "hiddenPass" then
			if sameCoordTarget then
				Core.clearWaypoint()
			else
				Core.setWaypoint(e.mapID, e.nx, e.ny, e.data.pass.name, nil)
			end
		elseif e.kind == "flight" then
			if sameCoordTarget then
				Core.clearWaypoint()
			else
				Core.setWaypoint(e.mapID, e.data[1], e.data[2], e.data[4], nil)
			end
		elseif e.kind == "waypoint" then
			Core.clearWaypoint()
		end
	end)

	Pools.miniPins[idx] = pin
	return pin
end

function H.rebuildMinimapEntries(mapID)
	S.miniMapID = mapID
	S.miniDirty = false
	local entries = {}
	S.miniEntries = entries
	if not mapID or not ns.db or ns.db.showMinimapPins == false then
		return entries
	end

	-- 1. Profession Trainers (225-300), Spec Quests & Expert Book/Trainers (125-225)
	if ns.db.showProfessions and ns.PROFESSION_NPCS and ns.PROFESSION_NPCS[mapID] then
		local profs = ns.PROFESSION_NPCS[mapID]
		local myFac = Core.getPlayerFactionBit()
		local myProfs = ns.db.onlyMyProfessions and Core.getPlayerProfessions() or nil
		for i = 1, #profs do
			local pr = profs[i]
			if H.isProfessionNpcVisible(pr, myFac, myProfs, false) then
				entries[#entries + 1] = {
					kind = "profession",
					mapID = mapID,
					nx = pr[1],
					ny = pr[2],
					data = pr,
				}
			end
		end
	end

	-- 2. Discovery Points ("Harita Açma Noktaları")
	if ns.db.showDiscovery then
		local analysis = Core.getZoneAnalysis(mapID)
		if analysis then
			for i = 1, #analysis.unexplored do
				local up = analysis.unexplored[i]
				entries[#entries + 1] = {
					kind = "discovery",
					mapID = mapID,
					nx = up.nx,
					ny = up.ny,
					data = up,
					explored = false,
				}
			end
			if ns.db.showExploredPins then
				for i = 1, #analysis.exploredList do
					local ep = analysis.exploredList[i]
					entries[#entries + 1] = {
						kind = "discovery",
						mapID = mapID,
						nx = ep.nx,
						ny = ep.ny,
						data = ep,
						explored = true,
					}
				end
			end
		end
	end

	-- 3. Dungeon & Raid Entrances
	if ns.db.showDungeons then
		local dgs = H.getVisibleDungeonsForMap(mapID, false)
		if dgs then
			for i = 1, #dgs do
				local dg = dgs[i]
				entries[#entries + 1] = {
					kind = "dungeon",
					mapID = mapID,
					nx = dg[1],
					ny = dg[2],
					data = dg,
				}
			end
		end
	end

	-- 3b. Hidden Passes & Unmarked Tunnels (Bonus)
	if ns.db.showHiddenPasses and ns.HIDDEN_PASSES_BY_MAP and ns.HIDDEN_PASSES_BY_MAP[mapID] then
		local hpList = ns.HIDDEN_PASSES_BY_MAP[mapID]
		for i = 1, #hpList do
			local entry = hpList[i]
			if entry.pass and not entry.isContinent and ((not entry.pass.foreverOnly) or ns.isForever) then
				entries[#entries + 1] = {
					kind = "hiddenPass",
					mapID = mapID,
					nx = entry.nx,
					ny = entry.ny,
					data = entry,
				}
			end
		end
	end

	-- 4. Flight Masters (Classic Era)
	if ns.isClassicEra and ns.db.showFlights then
		local flights = Explore.getFlightsForMap(mapID, false)
		if flights then
			local myFac = Core.getPlayerFactionBit()
			for i = 1, #flights do
				local fl = flights[i]
				if ns.db.showOtherFactionFlights or (fl[3] == 3) or (fl[3] == myFac) then
					entries[#entries + 1] = {
						kind = "flight",
						mapID = mapID,
						nx = fl[1],
						ny = fl[2],
						data = fl,
					}
				end
			end
		end
	end

	-- 5. Active custom/quest waypoint on Classic Era (Forever displays Blizzard's native SuperTracked user waypoint)
	if ns.isClassicEra and ns.activeTarget and ns.activeTarget.mapID == mapID
		and not ns.activeTarget.isCorpse and not ns.activeTarget.overlayKey then
		entries[#entries + 1] = {
			kind = "waypoint",
			mapID = mapID,
			nx = ns.activeTarget.nx,
			ny = ns.activeTarget.ny,
			data = ns.activeTarget,
		}
	end

	return entries
end

function H.styleMinimapPin(pin, e, baseLvl)
	pin._entry = e
	pin._glow:Hide()
	local isPass = e.kind == "hiddenPass"
	if isPass and not pin._passArt then pin._passArt = H.createPassArt(pin) end
	if pin._passArt then H.setPassArt(pin._passArt, isPass and e.data.pass or nil) end
	if e.kind == "profession" or isPass then
		pin._plain:Hide()
		pin._bg:SetShown(not isPass)
		pin._profIcon:SetShown(not isPass)
		pin._border:SetShown(not isPass)
		if not isPass then
			local pr = e.data
			pin._profIcon:SetTexture((ns.PROF_ICONS and ns.PROF_ICONS[pr[4]]) or "Interface\\Icons\\INV_Misc_Book_09")
			pin._border:SetVertexColor(1, 1, 1, 1)
			H.applyProfessionBadge(pin._badge, pr[5])
		else
			pin._badge:Hide()
		end
		local isActive = ns.activeTarget and ns.activeTarget.mapID == e.mapID
			and math.abs((ns.activeTarget.nx or -9) - e.nx) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - e.ny) < 0.005
		if isActive then
			pin._glow:SetVertexColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3], 0.85)
			pin._glow:Show()
		end
		local lvl = baseLvl + (isActive and 8 or 5)
		if pin._lastLvl ~= lvl then
			pin:SetFrameLevel(lvl)
			pin._lastLvl = lvl
		end
		return
	end

	pin._bg:Hide()
	pin._profIcon:Hide()
	pin._border:Hide()
	pin._badge:Hide()
	pin._plain:Show()
	if pin._plain.SetTexCoord then pin._plain:SetTexCoord(0, 1, 0, 1) end

	local lvl = baseLvl + 4
	if e.kind == "discovery" then
		local pt = e.data
		local isActive = ns.activeTarget and ns.activeTarget.mapID == e.mapID and ns.activeTarget.overlayKey == pt.key
		if e.explored then
			pin._plain:SetSize(12, 12)
			pin._plain:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
			pin._plain:SetVertexColor(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3], 0.78)
			lvl = baseLvl + 1
		else
			local ic = H.getDiscoveryIcon()
			pin._plain:SetSize(isActive and 17 or 15, isActive and 17 or 15)
			pin._plain:SetTexture(ic.tex)
			if isActive then
				pin._plain:SetVertexColor(ic.ar, ic.ag, ic.ab, 1)
				pin._glow:SetVertexColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3], 0.88)
				pin._glow:Show()
			else
				pin._plain:SetVertexColor(ic.r, ic.g, ic.b, 1)
			end
			lvl = baseLvl + (isActive and 9 or 4)
		end
	elseif e.kind == "dungeon" then
		pin._plain:SetSize(16, 16)
		pin._plain:SetVertexColor(1, 1, 1, 1)
		if e.data[6] then
			setTextureOrAtlas(pin._plain, "Raid", "Interface\\Minimap\\Raid_Icon")
		else
			setTextureOrAtlas(pin._plain, "Dungeon", "Interface\\Minimap\\Dungeon_Icon")
		end
		lvl = baseLvl + 3
	elseif e.kind == "flight" then
		pin._plain:SetSize(15, 15)
		pin._plain:SetVertexColor(1, 1, 1, 1)
		local fac = e.data[3]
		if fac == 1 then
			setTextureOrAtlas(pin._plain, "TaxiNode_Alliance", "Interface\\TaxiFrame\\UI-Taxi-Icon-Blue")
		elseif fac == 2 then
			setTextureOrAtlas(pin._plain, "TaxiNode_Horde", "Interface\\TaxiFrame\\UI-Taxi-Icon-Red")
		else
			setTextureOrAtlas(pin._plain, "TaxiNode_Neutral", "Interface\\TaxiFrame\\UI-Taxi-Icon-Yellow")
		end
		lvl = baseLvl + 2
	else
		local ic = H.getDiscoveryIcon()
		pin._plain:SetSize(15, 15)
		pin._plain:SetTexture(ic.tex)
		pin._plain:SetVertexColor(ic.ar, ic.ag, ic.ab, 1)
		pin._glow:SetVertexColor(ACTIVE_RGB[1], ACTIVE_RGB[2], ACTIVE_RGB[3], 0.85)
		pin._glow:Show()
		lvl = baseLvl + 7
	end
	if pin._lastLvl ~= lvl then
		pin:SetFrameLevel(lvl)
		pin._lastLvl = lvl
	end
end

-- Classic Era's own buttons at the edge of the minimap that answer a right-click (group finder, battleground queue,
-- tracking) lie partly under the overlay, which would take that click: they go above it
H.MINIMAP_BUTTONS = { "LFGMinimapFrame", "MiniMapBattlefieldFrame", "MiniMapTracking" }
function H.raiseMinimapButtons()
	local level = W.miniOverlay and W.miniOverlay._lastLvl
	if not level or not ns.isClassicEra then return end
	for i = 1, #H.MINIMAP_BUTTONS do
		local b = _G[H.MINIMAP_BUTTONS[i]]
		local now = type(b) == "table" and b.SetFrameLevel and b.GetFrameLevel and num(b:GetFrameLevel())
		if now and now <= level and not (InCombatLockdown and InCombatLockdown() and b.IsProtected and b:IsProtected()) then
			b:SetFrameLevel(level + 1)
		end
	end
end

-- What the minimap shows now: its pixels per yard, how it is turned, its edge and the frame level for what is drawn on
-- it; nil when that cannot be told
function H.readMinimapView()
	local mw = (Minimap.GetWidth and num(Minimap:GetWidth())) or 140
	local mh = (Minimap.GetHeight and num(Minimap:GetHeight())) or 140
	local radius = H.getMinimapViewRadius()
	if mw <= 0 or mh <= 0 or not radius or radius <= 0 then return nil end

	local view = S.miniView or {}
	S.miniView = view
	view.cosF, view.sinF = 1, 0
	if H.isRotateMinimap() and GetPlayerFacing then
		local okF, f = pcall(GetPlayerFacing)
		local fn = okF and num(f) or nil
		if fn then S.miniLastFacing = fn end
		local ang = S.miniLastFacing or 0
		view.cosF, view.sinF = math.cos(ang), math.sin(ang)
	end

	local maxEdge = 0.94
	local half = math.min(mw, mh) * 0.5
	view.square = H.isMinimapSquare()
	view.pxPerYd, view.radius = half / radius, radius
	view.limX, view.limY, view.limR = mw * 0.5 * maxEdge, mh * 0.5 * maxEdge, half * maxEdge
	-- Sit above Minimap click-capture overlays (e.g. FlareUI square minimap surface at Minimap + 10)
	-- while staying in Minimap's own strata (below MEDIUM/HIGH/DIALOG buttons, drawers and menus).
	view.level = ((Minimap.GetFrameLevel and num(Minimap:GetFrameLevel())) or 5) + 12
	if W.miniOverlay._lastLvl ~= view.level then
		W.miniOverlay:SetFrameLevel(view.level)
		W.miniOverlay._lastLvl = view.level
		H.raiseMinimapButtons()
	end
	return view
end

-- Where a spot so many yards east and north of the player lies on the minimap, in pixels from its middle; nil outside it
function H.onMinimap(view, east, north)
	local ox = (east * view.cosF + north * view.sinF) * view.pxPerYd
	local oy = (north * view.cosF - east * view.sinF) * view.pxPerYd
	if view.square then
		if math.abs(ox) > view.limX or math.abs(oy) > view.limY then return nil end
	elseif ox * ox + oy * oy > view.limR * view.limR then
		return nil
	end
	return ox, oy
end

-- The way on foot on the minimap: the world map's gold dots, smaller. They are counted from the end of the way, so they
-- stand still on the ground and the player walks along them; those already passed are gone.
local MINI_DOT_SIZE, MINI_DOT_GAP, MINI_DOT_FREE = 7, 12, 10 -- pixels; free: around the player's arrow in the middle
local MINI_STRAIGHT_PTS = { { x = 0, y = 0, rest = 0 }, { x = 0, y = 0, rest = 0 } }

-- pts: the way, each point with .rest, the yards left from there; left: the yards the player still has on it
function H.dotMinimapWay(n, pts, left, view, x, y)
	local gap = MINI_DOT_GAP / view.pxPerYd
	local reach = view.radius * (view.square and 1.5 or 1)
	local rgb = ROUTE_RGB.walk
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local span = a.rest - b.rest
		-- Most of a long way is far outside the minimap
		if span > 0 and b.rest < left and math.min(a.x, b.x) - x < reach and x - math.max(a.x, b.x) < reach
			and math.min(a.y, b.y) - y < reach and y - math.max(a.y, b.y) < reach then
			local rest = (math.ceil(b.rest / gap - 0.5) + 0.5) * gap
			while rest < a.rest and rest < left do
				local t = (rest - b.rest) / span
				local ox, oy = H.onMinimap(view, y - (b.y + (a.y - b.y) * t), b.x + (a.x - b.x) * t - x)
				if ox and ox * ox + oy * oy > MINI_DOT_FREE * MINI_DOT_FREE then
					local dot = H.routeDot(Pools.miniDots, W.miniOverlay, n + 1)
					if not dot then return n end
					n = n + 1
					dot:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
					dot:SetSize(MINI_DOT_SIZE, MINI_DOT_SIZE)
					dot:ClearAllPoints()
					dot:SetPoint("CENTER", W.miniOverlay, "CENTER", ox, oy)
					dot:Show()
				end
				rest = rest + gap
			end
		end
	end
	return n
end

function H.hideMinimapDots(from)
	for i = from, S.miniDotsShown or 0 do Pools.miniDots[i]:Hide() end
	S.miniDotsShown = from - 1
end

function H.updateMinimapWay(pMap, px, py, view)
	if not W.miniOverlay or not Minimap or (Minimap.IsShown and not Minimap:IsShown()) then return end
	local legs = ns.Travel and ns.Travel.getLegs(ns.activeTarget)
	if not legs then
		S.miniWayLegs = nil
		H.hideMinimapDots(1)
		return
	end
	if not pMap then pMap, px, py = Core.getPlayerMapAndPos() end
	if not view then view = H.readMinimapView() end
	if not view or not pMap or not px then
		S.miniWayLegs = nil
		H.hideMinimapDots(1)
		return
	end
	-- Short-circuit when standing still & minimap view/route unchanged (0 world-pos calls, 0 layout churn)
	if S.miniWayLegs == legs and S.miniWayMap == pMap and S.miniWayPx == px and S.miniWayPy == py
		and S.miniWayCos == view.cosF and S.miniWaySin == view.sinF
		and S.miniWayRad == view.radius and S.miniWaySq == view.square then
		return
	end
	local c, x, y = Core.getWorldPos(pMap, px, py)
	if not c then
		S.miniWayLegs = nil
		H.hideMinimapDots(1)
		return
	end
	S.miniWayLegs, S.miniWayMap, S.miniWayPx, S.miniWayPy = legs, pMap, px, py
	S.miniWayCos, S.miniWaySin, S.miniWayRad, S.miniWaySq = view.cosF, view.sinF, view.radius, view.square
	local n = 0
	for i = 1, #legs do
		local leg = legs[i]
		if leg.mode == "walk" and leg.to.c == c then
			local pts, left = leg.path, math.huge
			if not pts then -- the target is near: straight to it (reuses scratch points table)
				left = math.sqrt((leg.to.x - x) ^ 2 + (leg.to.y - y) ^ 2)
				MINI_STRAIGHT_PTS[1].x, MINI_STRAIGHT_PTS[1].y, MINI_STRAIGHT_PTS[1].rest = x, y, left
				MINI_STRAIGHT_PTS[2].x, MINI_STRAIGHT_PTS[2].y, MINI_STRAIGHT_PTS[2].rest = leg.to.x, leg.to.y, 0
				pts = MINI_STRAIGHT_PTS
			elseif i == 1 then
				local _, _, yards, off = ns.Roads.follow(pts, x, y, 0)
				left = yards - off
			end
			n = H.dotMinimapWay(n, pts, left, view, x, y)
		end
	end
	S.miniDotsShown = math.max(n, S.miniDotsShown or 0)
	H.hideMinimapDots(n + 1)
end

function H.updateMinimapPins(forceRebuild)
	if not W.miniOverlay or not Minimap then return end
	local showPins = ns.db and ns.db.showMinimapPins ~= false
	local needArrival = ns.activeTarget ~= nil and ns.db and ns.db.autoClearOnArrival ~= false
	if not showPins and not needArrival then
		hidePool(Pools.miniPins)
		return
	end

	local pMap, px, py = Core.getPlayerMapAndPos()
	if needArrival and pMap and px and py then
		if Core.checkWaypointArrival(pMap, px, py) then
			forceRebuild = true
		end
	end

	if not showPins then
		hidePool(Pools.miniPins)
		return
	end
	if Minimap.IsShown and not Minimap:IsShown() then
		return
	end
	if not pMap or not px or not py then
		hidePool(Pools.miniPins)
		return
	end

	local ww, wh = Core.getMapWorldSize(pMap)
	if not ww or not wh or ww <= 0 or wh <= 0 then
		hidePool(Pools.miniPins)
		return
	end

	if forceRebuild or S.miniDirty or S.miniMapID ~= pMap or not S.miniEntries then
		H.rebuildMinimapEntries(pMap)
	end

	local entries = S.miniEntries
	if not entries or #entries == 0 then
		hidePool(Pools.miniPins)
		return
	end

	local view = H.readMinimapView()
	if not view then return pMap, px, py, nil end

	local icon = H.getDiscoveryIcon()
	if not forceRebuild and not S.miniDirty and S.miniPinRendered
		and S.miniLastMap == pMap and S.miniLastPx == px and S.miniLastPy == py
		and S.miniLastCos == view.cosF and S.miniLastSin == view.sinF
		and S.miniLastRad == view.radius and S.miniLastSq == view.square
		and S.miniLastTarget == ns.activeTarget and S.miniLastIcon == icon
		and S.miniLastLvl == view.level then
		return pMap, px, py, view
	end
	S.miniPinRendered = true
	S.miniLastMap, S.miniLastPx, S.miniLastPy = pMap, px, py
	S.miniLastCos, S.miniLastSin, S.miniLastRad, S.miniLastSq = view.cosF, view.sinF, view.radius, view.square
	S.miniLastTarget, S.miniLastIcon, S.miniLastLvl = ns.activeTarget, icon, view.level
	local shownCount = 0
	for i = 1, #entries do
		local e = entries[i]
		local ox, oy = H.onMinimap(view, (e.nx - px) * ww, (py - e.ny) * wh)
		if ox then
			shownCount = shownCount + 1
			local pin = H.acquireMinimapPin(shownCount)
			-- Its looks depend on these alone
			if pin._entry ~= e or pin._target ~= ns.activeTarget or pin._icon ~= icon or pin._base ~= view.level then
				H.styleMinimapPin(pin, e, view.level)
				pin._target, pin._icon, pin._base = ns.activeTarget, icon, view.level
			end
			if not pin:IsShown()
				or math.abs(ox - (pin._lastOx or -9999)) > 0.25
				or math.abs(oy - (pin._lastOy or -9999)) > 0.25 then
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", W.miniOverlay, "CENTER", ox, oy)
				pin._lastOx = ox
				pin._lastOy = oy
			end
			pin:Show()
		end
	end

	for i = shownCount + 1, #Pools.miniPins do
		if Pools.miniPins[i] then Pools.miniPins[i]:Hide() end
	end
	return pMap, px, py, view
end

-- Inverse of H.onMinimap: converts a screen cursor position over Minimap into (mapID, nx, ny), or nil outside the map.
function H.minimapCursorToMapPos(cursorX, cursorY)
	if not Minimap or (Minimap.IsShown and not Minimap:IsShown()) then return nil end
	local mx, my = num(cursorX), num(cursorY)
	if (not mx or not my) and GetCursorPosition then
		local okG, gx, gy = pcall(GetCursorPosition)
		if okG then mx, my = num(gx), num(gy) end
	end
	if not mx or not my then return nil end
	local sc = (Minimap.GetEffectiveScale and num(Minimap:GetEffectiveScale())) or 1
	if sc <= 0 then return nil end
	local cx, cy = nil, nil
	if Minimap.GetCenter then
		local okC, x, y = pcall(Minimap.GetCenter, Minimap)
		if okC then cx, cy = num(x), num(y) end
	end
	if not cx or not cy then return nil end

	local view = H.readMinimapView()
	if not view or not view.pxPerYd or view.pxPerYd <= 0 then return nil end
	local mw = (Minimap.GetWidth and num(Minimap:GetWidth())) or 140
	local mh = (Minimap.GetHeight and num(Minimap:GetHeight())) or 140
	local ox, oy = (mx / sc) - cx, (my / sc) - cy
	if view.square then
		if math.abs(ox) > mw * 0.5 or math.abs(oy) > mh * 0.5 then return nil end
	else
		local r = math.min(mw, mh) * 0.5
		if ox * ox + oy * oy > r * r then return nil end
	end

	local pMap, px, py = Core.getPlayerMapAndPos()
	if not pMap or not px or not py then return nil end
	local ww, wh = Core.getMapWorldSize(pMap)
	if not ww or not wh or ww <= 0 or wh <= 0 then return nil end

	local ux, uy = ox / view.pxPerYd, oy / view.pxPerYd
	local east = ux * view.cosF - uy * view.sinF
	local north = ux * view.sinF + uy * view.cosF
	local nx = px + east / ww
	local ny = py - north / wh
	-- Beyond the edge of this map, as at a city's gate: the place on the map next to it
	if nx < 0 or nx > 1 or ny < 0 or ny > 1 then
		local far, fx, fy = nil, nil, nil
		if ns.Travel and ns.Travel.spotBeyond then far, fx, fy = ns.Travel.spotBeyond(pMap, px, py, north, east) end
		return far, fx, fy
	end
	if nx < 0.002 then nx = 0.002 elseif nx > 0.998 then nx = 0.998 end
	if ny < 0.002 then ny = 0.002 elseif ny > 0.998 then ny = 0.998 end
	return pMap, nx, ny
end

-- Plain Right-Click on Minimap: prefers a hovered Questie minimap icon (toggleable), else navigates to the clicked spot.
function H.onMinimapRightClick(cursorX, cursorY)
	if not ns.db or ns.db.minimapRightClickNav == false then return false end
	if (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then
		return false
	end

	local pMap = Core.getPlayerMapAndPos()
	local qMap, qx, qy, qLabel = H.findHoveredQuestieTarget(pMap, true)
	if qMap and qx and qy then
		local same = ns.activeTarget and ns.activeTarget.mapID == qMap
			and not ns.activeTarget.isCorpse
			and math.abs((ns.activeTarget.nx or -9) - qx) < 0.005
			and math.abs((ns.activeTarget.ny or -9) - qy) < 0.005
		if same then
			Core.clearWaypoint()
		else
			Core.setWaypoint(qMap, qx, qy, qLabel, nil)
		end
		return true
	end

	local mapID, nx, ny = H.minimapCursorToMapPos(cursorX, cursorY)
	if not mapID then return false end
	local label = Core.getMapName(mapID) or L("Minimap Noktası", "Minimap Point")
	Core.setWaypoint(mapID, nx, ny, label, nil)
	return true
end

-- Enables RightButton-only capture on W.miniOverlay (sits at Minimap+12, above both Blizzard Minimap & FlareUI surface)
-- while letting LeftButton pings, MiddleButton menus, mouse wheel zoom, and all hover tooltips pass straight through.
function H.syncMinimapRightClick()
	local overlay = W.miniOverlay
	if not overlay then return end
	H.raiseMinimapButtons()
	local on = (not ns.db) or ns.db.minimapRightClickNav ~= false
	if overlay.SetPassThroughButtons and overlay.SetMouseClickEnabled and overlay.SetMouseMotionEnabled then
		overlay:SetMouseMotionEnabled(false)
		if overlay.EnableMouseWheel then overlay:EnableMouseWheel(false) end
		-- The game blocks SetPropagateMouseMotion and SetPassThroughButtons in combat: called once, outside of it
		if not S.miniPassSet then
			if InCombatLockdown and InCombatLockdown() then
				overlay:SetMouseClickEnabled(false)
				S.miniClickPending = true
				return
			end
			if overlay.SetPropagateMouseMotion then pcall(overlay.SetPropagateMouseMotion, overlay, true) end
			pcall(overlay.SetPassThroughButtons, overlay, "LeftButton", "MiddleButton", "Button4", "Button5")
			S.miniPassSet = true
		end
		S.miniClickPending = nil
		overlay:SetMouseClickEnabled(on)
	end
end

function H.buildMinimapPins()
	if W.miniOverlay or not Minimap then return end
	local overlay = CreateFrame("Frame", "NavigatorForeverMinimapOverlay", Minimap)
	overlay:SetAllPoints(Minimap)
	local initLvl = ((Minimap.GetFrameLevel and num(Minimap:GetFrameLevel())) or 5) + 12
	overlay:SetFrameLevel(initLvl)
	overlay._lastLvl = initLvl
	if overlay.EnableMouse then overlay:EnableMouse(false) end

	local function onMiniDown(_, btn)
		if btn ~= "RightButton" then return end
		if GetCursorPosition then
			local okG, gx, gy = pcall(GetCursorPosition)
			if okG then S.miniDownX, S.miniDownY = num(gx), num(gy) end
		end
		S.miniDownT = (GetTime and GetTime()) or 0
	end
	local function onMiniUp(_, btn)
		if btn ~= "RightButton" then return end
		local dx, dy, dt = 0, 0, 0
		if S.miniDownX and S.miniDownY and GetCursorPosition then
			local okG, gx, gy = pcall(GetCursorPosition)
			if okG and num(gx) and num(gy) then
				local sc = (Minimap.GetEffectiveScale and num(Minimap:GetEffectiveScale())) or 1
				if sc <= 0 then sc = 1 end
				dx = math.abs(gx - S.miniDownX) / sc
				dy = math.abs(gy - S.miniDownY) / sc
			end
		end
		if S.miniDownT and S.miniDownT > 0 and GetTime then
			dt = (GetTime() or 0) - S.miniDownT
		end
		S.miniDownX, S.miniDownY, S.miniDownT = nil, nil, nil
		-- Ignore drags / long holds so accidental drags never place a waypoint
		if dx > 6 or dy > 6 or dt > 0.45 then return end
		pcall(H.onMinimapRightClick)
	end

	if overlay.SetPassThroughButtons and overlay.SetMouseClickEnabled and overlay.SetMouseMotionEnabled then
		overlay:SetScript("OnMouseDown", onMiniDown)
		overlay:SetScript("OnMouseUp", onMiniUp)
	elseif Minimap.HookScript then
		pcall(Minimap.HookScript, Minimap, "OnMouseDown", onMiniDown)
		pcall(Minimap.HookScript, Minimap, "OnMouseUp", onMiniUp)
	end

	local acc = 0
	overlay:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + (elapsed or 0)
		if acc < 0.05 then return end
		acc = 0
		local okP, pMap, px, py, view = pcall(H.updateMinimapPins, false)
		if okP then
			pcall(H.updateMinimapWay, pMap, px, py, view)
		else
			pcall(H.updateMinimapWay)
		end
	end)

	W.miniOverlay = overlay
	H.syncMinimapRightClick()
	S.miniDirty = true
	pcall(H.updateMinimapPins, true)
end

-- ---------------------------------------------------------------------------------------------
-- Native 32x32 Circular Bronze Map Button (slots cleanly under Blizzard TrackingPin & Questie!)

local function positionMapButton()
	if not W.mapBtn or not WorldMapFrame then return end
	local parent = getCanvasContainer()
	W.mapBtn:ClearAllPoints()
	if ns.isClassicEra then
		W.mapBtn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -6, -6)
		return
	end

	-- Dynamically find the lowest circular button along the TOPLEFT stack (Blizzard TrackingPin,
	-- Questie/Krowi buttons, etc.) using actual screen geometry so chained anchors are caught too!
	local pLeft = parent.GetLeft and num(parent:GetLeft())
	local pTop = parent.GetTop and num(parent:GetTop())
	local lowestOffset = nil

	local function inspectFrame(f)
		local tf = type(f)
		if (tf ~= "table" and tf ~= "userdata") or f == W.mapBtn or (f.IsShown and not f:IsShown()) then return end
		local w = f.GetWidth and num(f:GetWidth())
		local h = f.GetHeight and num(f:GetHeight())
		if not w or not h or w < 22 or w > 48 or h < 22 or h > 48 then return end

		if pLeft and pTop and f.GetLeft and f.GetTop and f.GetBottom then
			local fl = num(f:GetLeft())
			local ft = num(f:GetTop())
			local fb = num(f:GetBottom())
			if fl and ft and fb and fl >= (pLeft - 8) and fl <= (pLeft + 36) and ft <= (pTop + 10) and ft >= (pTop - 260) then
				local off = fb - pTop
				if not lowestOffset or off < lowestOffset then lowestOffset = off end
				return
			end
		end

		if f.GetPoint then
			local ok, pt, rel, relPt, x, y = pcall(f.GetPoint, f, 1)
			if ok and pt == "TOPLEFT" and relPt == "TOPLEFT" and (rel == parent or rel == WorldMapFrame) then
				x = tonumber(x) or 0
				y = tonumber(y) or 0
				if x >= -4 and x <= 20 and y <= 4 and y > -260 then
					local off = y - h
					if not lowestOffset or off < lowestOffset then lowestOffset = off end
				end
			end
		end
	end

	if WorldMapFrame.WorldMapTrackingPinButton then
		inspectFrame(WorldMapFrame.WorldMapTrackingPinButton)
	end
	if WorldMapFrame.overlayFrames then
		for i = 1, #WorldMapFrame.overlayFrames do
			inspectFrame(WorldMapFrame.overlayFrames[i])
		end
	end
	if WorldMapFrame.GetChildren then
		local ok, kids = pcall(function() return { WorldMapFrame:GetChildren() } end)
		if ok and kids then
			for i = 1, #kids do inspectFrame(kids[i]) end
		end
	end
	if parent and parent ~= WorldMapFrame and parent.GetChildren then
		local ok, kids = pcall(function() return { parent:GetChildren() } end)
		if ok and kids then
			for i = 1, #kids do inspectFrame(kids[i]) end
		end
	end

	local nextY = lowestOffset and (lowestOffset - 2) or -32
	W.mapBtn:SetPoint("TOPLEFT", parent, "TOPLEFT", 3, nextY)
end

local function buildMapButton()
	if W.mapBtn or not WorldMapFrame then return end
	local parent = getCanvasContainer()
	local btn = CreateFrame("Button", "NavigatorForeverMapButton", parent)
	btn:SetSize(32, 32)
	btn:SetFrameStrata("HIGH")
	btn:SetFrameLevel(3015)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(25, 25)
	bg:SetPoint("TOPLEFT", 3, -4)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

	local ico = btn:CreateTexture(nil, "ARTWORK")
	ico:SetSize(20, 20)
	ico:SetPoint("TOPLEFT", 6, -6)
	ico:SetTexture(ns.LOGO)
	if btn.CreateMaskTexture then
		local mask = btn:CreateMaskTexture()
		if mask and mask.SetTexture then
			mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(ico)
			if ico.AddMaskTexture then ico:AddMaskTexture(mask) end
		end
	end

	local border = btn:CreateTexture(nil, "OVERLAY", nil, 1)
	border:SetSize(54, 54)
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	local glow = btn:CreateTexture(nil, "OVERLAY", nil, 2)
	glow:SetSize(37, 37)
	glow:SetPoint("TOPLEFT", border, "TOPLEFT", -2, 1)
	glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Toggle")
	glow:SetBlendMode("ADD")
	glow:Hide()
	btn._activeGlow = glow

	btn:SetScript("OnEnter", function(self)
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:ClearLines()
			GameTooltip:AddLine("Navigator Forever " .. ns.VERSION, C_TITLE[1], C_TITLE[2], C_TITLE[3])
			GameTooltip:AddLine(T(L("Sol tık: Keşif Paneli & Ayarlar", "Left-click: Explorer Panel & Settings")), 0.92, 0.92, 0.92)
			GameTooltip:AddLine(T(L("Shift+Tık: En yakın keşif noktasına yönlendir", "Shift-click: Guide to nearest discovery point")), 0.78, 0.92, 1.0)
			GameTooltip:Show()
		end
	end)
	btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	btn:SetScript("OnClick", function(_, b)
		if b ~= "LeftButton" then return end
		if IsShiftKeyDown and IsShiftKeyDown() then Core.guideNearest() else UI.openMenu() end
	end)

	W.mapBtn = btn
	positionMapButton()
end

-- ---------------------------------------------------------------------------------------------
-- Taint-free World Map Right-Click & Shift+Click Navigation (Blizzard quest icons, Questie icons, blue areas & POIs)
-- Uses Blizzard's official AddCanvasClickHandler / AddGlobalPinMouseActionHandler:
-- - Right-Click over a quest/Questie/POI target sets our 3D arrow and blocks zoom-out; empty map Right-Click still zooms out.
-- - Shift+Click over Blizzard quest icons/blobs/POIs also sets our 3D arrow (or opens Dungeon Journal on dungeon entrances),
--   while leaving Questie's own Shift+Click (hide quest) and chat-open Shift+Click (quest link) untouched.

local BLIZZ_QUEST_PIN_TEMPLATES = {
	"QuestPinTemplate",
	"QuestOfferPinTemplate",
	"StorylineQuestPinTemplate",
	"BonusObjectivePinTemplate",
	"WorldQuestPinTemplate",
}

local BLIZZ_POI_PIN_TEMPLATES = {
	"DungeonEntrancePinTemplate",
	"FlightPointPinTemplate",
	"AreaPOIPinTemplate",
}

local function getBlizzPinPos(pin, fallbackX, fallbackY)
	local px, py = nil, nil
	if pin.GetGlobalPosition then
		local ok, gx, gy = pcall(pin.GetGlobalPosition, pin)
		if ok then px, py = num(gx), num(gy) end
	end
	if (not px or not py) and pin.GetPosition then
		local ok, gx, gy = pcall(pin.GetPosition, pin)
		if ok then px, py = num(gx), num(gy) end
	end
	if not px or not py then
		px, py = num(pin.normalizedX), num(pin.normalizedY)
	end
	if px and py and px >= 0 and px <= 1 and py >= 0 and py <= 1 then
		return px, py
	end
	return fallbackX, fallbackY
end

local function isPinUnderCursor(pin)
	if not pin then return false end
	if pin.IsShown and not pin:IsShown() then return false end
	if pin.IsVisible and not pin:IsVisible() then return false end
	if pin.IsMouseOver then
		local ok, over = pcall(pin.IsMouseOver, pin)
		if ok and over then return true end
	end
	return false
end

function H.extractQuestieIconTarget(f, mapID, wantMinimap)
	local tf = type(f)
	if tf ~= "table" and tf ~= "userdata" then return nil end
	if f.hidden or type(f.data) ~= "table" then return nil end
	if wantMinimap then
		if not f.miniMapIcon then return nil end
	elseif f.miniMapIcon then
		return nil
	end
	if f.IsShown and not f:IsShown() then return nil end
	if f.IsVisible and not f:IsVisible() then return nil end
	local fx, fy = num(f.x), num(f.y)
	if not fx or not fy then return nil end
	if not f.IsMouseOver then return nil end
	local okO, over = pcall(f.IsMouseOver, f)
	if not okO or not over then return nil end

	local targetMap = num(f.UiMapID) or mapID
	local tx, ty = fx / 100, fy / 100
	if not targetMap or tx < 0 or tx > 1 or ty < 0 or ty > 1 then return nil end

	local d = f.data
	local qid = num(d.Id)
	local qName = (type(d.QuestData) == "table" and type(d.QuestData.name) == "string" and d.QuestData.name ~= "" and d.QuestData.name)
		or (qid and Core.getQuestTitle(qid))
		or nil
	local dName = (type(d.Name) == "string" and d.Name ~= "") and d.Name or nil
	local typ = d.Type
	local label
	if typ == "complete" then
		label = L("Teslim: ", "Turn in: ") .. (qName or dName or L("Görev Teslimi", "Quest Turn-in"))
	elseif typ == "available" then
		label = L("Görev: ", "Quest: ") .. (qName or dName or L("Yeni Görev", "Available Quest"))
	elseif typ == "manual" then
		local mTitle = type(d.ManualTooltipData) == "table" and type(d.ManualTooltipData.Title) == "string" and d.ManualTooltipData.Title
		label = mTitle or dName or L("Harita Noktası", "Map Point")
	else
		if qName and dName and dName ~= qName then
			label = qName .. " (" .. dName .. ")"
		else
			label = qName or dName or L("Görev Hedefi", "Quest Objective")
		end
	end
	return targetMap, tx, ty, label
end

function H.findHoveredQuestieTarget(mapID, wantMinimap)
	-- Fast O(1) check via WoW's mouse focus stack first
	local getFoci = _G.GetMouseFoci
	if type(getFoci) == "function" then
		local okF, foci = pcall(getFoci)
		if okF and type(foci) == "table" then
			for i = 1, #foci do
				local tm, tx, ty, lbl = H.extractQuestieIconTarget(foci[i], mapID, wantMinimap)
				if tm then return tm, tx, ty, lbl end
			end
		end
	else
		local getFocus = _G.GetMouseFocus
		if type(getFocus) == "function" then
			local okF, focus = pcall(getFocus)
			if okF and focus then
				local tm, tx, ty, lbl = H.extractQuestieIconTarget(focus, mapID, wantMinimap)
				if tm then return tm, tx, ty, lbl end
			end
		end
	end

	-- Fallback scan over QuestieMap's active icon tables (world map or minimap depending on wantMinimap)
	local qLoader = _G.QuestieLoader
	if not qLoader or not qLoader.ImportModule then return nil end
	local okM, QMap = pcall(qLoader.ImportModule, qLoader, "QuestieMap")
	if not okM or type(QMap) ~= "table" then return nil end

	local function checkFrameRef(ref)
		local f = (type(ref) == "string") and _G[ref] or ref
		return H.extractQuestieIconTarget(f, mapID, wantMinimap)
	end

	if type(QMap.questIdFrames) == "table" then
		for _, frameMap in pairs(QMap.questIdFrames) do
			if type(frameMap) == "table" then
				for _, ref in pairs(frameMap) do
					local tm, tx, ty, lbl = checkFrameRef(ref)
					if tm then return tm, tx, ty, lbl end
				end
			end
		end
	end
	if type(QMap.manualFrames) == "table" then
		for _, byId in pairs(QMap.manualFrames) do
			if type(byId) == "table" then
				for _, frameMap in pairs(byId) do
					if type(frameMap) == "table" then
						for _, ref in pairs(frameMap) do
							local tm, tx, ty, lbl = checkFrameRef(ref)
							if tm then return tm, tx, ty, lbl end
						end
					end
				end
			end
		end
	end
	return nil
end

local function tryNavClickMapTarget(mapCanvas, cursorX, cursorY, allowQuestie, allowDungeonJournal)
	local wm = mapCanvas or WorldMapFrame
	if not wm then return false end
	local mapID = wm.GetMapID and wm:GetMapID()
	if not mapID then return false end

	local nx, ny = num(cursorX), num(cursorY)
	if (not nx or not ny) and wm.GetNormalizedCursorPosition then
		local okC, cx, cy = pcall(wm.GetNormalizedCursorPosition, wm)
		if okC then nx, ny = num(cx), num(cy) end
	end

	-- 1. Blizzard Native Quest Pins (? turn-ins, ... active objectives, ! available offers)
	if wm.EnumeratePinsByTemplate then
		local bestPin, bestTpl, bestX, bestY, bestD2 = nil, nil, nil, nil, 99
		for i = 1, #BLIZZ_QUEST_PIN_TEMPLATES do
			local tpl = BLIZZ_QUEST_PIN_TEMPLATES[i]
			local okE, iter = pcall(wm.EnumeratePinsByTemplate, wm, tpl)
			if okE and iter then
				for pin in iter do
					if isPinUnderCursor(pin) then
						local px, py = getBlizzPinPos(pin, nx, ny)
						if px and py then
							local d2 = (nx and ny) and ((px - nx) * (px - nx) + (py - ny) * (py - ny)) or 0
							if d2 < bestD2 then
								bestPin, bestTpl, bestX, bestY, bestD2 = pin, tpl, px, py, d2
							end
						end
					end
				end
			end
		end
		if bestPin and bestX and bestY then
			local qid = nil
			if bestPin.GetQuestID then
				local okQ, id = pcall(bestPin.GetQuestID, bestPin)
				if okQ then qid = num(id) end
			end
			qid = qid or num(bestPin.questID) or (type(bestPin.info) == "table" and num(bestPin.info.questID))
			local title = (qid and Core.getQuestTitle(qid))
				or (type(bestPin.name) == "string" and bestPin.name ~= "" and bestPin.name)
				or (type(bestPin.info) == "table" and type(bestPin.info.questName) == "string" and bestPin.info.questName)
				or nil

			local isTurnIn = false
			if POIButtonUtil and POIButtonUtil.Style and bestPin.GetStyle then
				local okS, st = pcall(bestPin.GetStyle, bestPin)
				if okS and st == POIButtonUtil.Style.QuestComplete then isTurnIn = true end
			end
			if not isTurnIn and qid and C_QuestLog and C_QuestLog.IsComplete then
				local okC, comp = pcall(C_QuestLog.IsComplete, qid)
				if okC and comp then isTurnIn = true end
			end

			local label
			if isTurnIn then
				label = L("Teslim: ", "Turn in: ") .. (title or L("Görev Teslimi", "Quest Turn-in"))
			elseif bestTpl == "QuestOfferPinTemplate" then
				label = L("Görev: ", "Quest: ") .. (title or L("Yeni Görev", "Available Quest"))
			else
				label = title or L("Görev Hedefi", "Quest Objective")
			end
			return Core.setWaypoint(mapID, bestX, bestY, label, nil)
		end
	end

	-- 2. Questie World Map Icons (Right-click only, so Questie keeps its own Shift+Click hide feature)
	if allowQuestie then
		local qMap, qx, qy, qLabel = H.findHoveredQuestieTarget(mapID)
		if qMap and qx and qy then
			return Core.setWaypoint(qMap, qx, qy, qLabel, nil)
		end
	end

	-- 3. Blizzard Blue Quest Objective Area Blobs (QuestBlobPinTemplate)
	if wm.EnumeratePinsByTemplate and nx and ny and nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
		local okB, iterB = pcall(wm.EnumeratePinsByTemplate, wm, "QuestBlobPinTemplate")
		if okB and iterB then
			for blob in iterB do
				if blob and (not blob.IsShown or blob:IsShown()) and blob.UpdateMouseOverTooltip then
					local okT, qid = pcall(blob.UpdateMouseOverTooltip, blob, nx, ny)
					if okT and type(qid) == "number" and qid > 0 then
						local title = Core.getQuestTitle(qid) or L("Görev Alanı", "Quest Area")
						return Core.setWaypoint(mapID, nx, ny, title, nil)
					end
				end
			end
		end
	end

	-- 4. Blizzard Native Map POIs (Dungeon entrances open Dungeon Journal on Shift+Click, set 3D arrow on Right-click)
	if wm.EnumeratePinsByTemplate then
		for i = 1, #BLIZZ_POI_PIN_TEMPLATES do
			local okE, iter = pcall(wm.EnumeratePinsByTemplate, wm, BLIZZ_POI_PIN_TEMPLATES[i])
			if okE and iter then
				for pin in iter do
					if isPinUnderCursor(pin) then
						local px, py = getBlizzPinPos(pin, nx, ny)
						local name = (type(pin.name) == "string" and pin.name ~= "" and pin.name)
							or (type(pin.poiInfo) == "table" and type(pin.poiInfo.name) == "string" and pin.poiInfo.name)
							or (type(pin.taxiNodeData) == "table" and type(pin.taxiNodeData.name) == "string" and pin.taxiNodeData.name)
							or nil
						if not name and pin.GetDisplayName then
							local okN, dn = pcall(pin.GetDisplayName, pin)
							if okN and type(dn) == "string" and dn ~= "" then name = dn end
						end
						if allowDungeonJournal and name and BLIZZ_POI_PIN_TEMPLATES[i] == "DungeonEntrancePinTemplate" and Core.openDungeonJournal(name) then
							return true
						end
						if px and py and name then
							return Core.setWaypoint(mapID, px, py, name, nil)
						end
					end
				end
			end
		end
	end

	return false
end

local function getNavClickMode(button)
	if not ns.db or ns.db.rightClickQuestNav == false then return nil end
	local ctrl = IsControlKeyDown and IsControlKeyDown()
	local alt = IsAltKeyDown and IsAltKeyDown()
	local shift = IsShiftKeyDown and IsShiftKeyDown()
	if ctrl or alt then return nil end
	if button == "RightButton" then
		if shift then return nil end
		return "right"
	end
	-- Shift+Click with the chat input open is the game's: it links the quest in chat
	if button == "LeftButton" and shift and not Core.isChatInputOpen() then
		return "shift"
	end
	return nil
end

local function hookWorldMapShiftClickNav()
	if not WorldMapFrame then return end

	-- Right-Click (quests, Questie icons, blue quest areas, POIs) & Shift+Click (blue quest areas)
	if WorldMapFrame.AddCanvasClickHandler then
		WorldMapFrame:AddCanvasClickHandler(function(mapCanvas, button, cursorX, cursorY)
			local mode = getNavClickMode(button)
			if not mode then return false end
			local ok, handled = pcall(tryNavClickMapTarget, mapCanvas, cursorX, cursorY, mode == "right", mode == "shift")
			return ok and handled == true
		end, 100)
	end

	-- Right-Click & Shift+Click on the game's own pins, taken before zoom-out or untrack
	if WorldMapFrame.AddGlobalPinMouseActionHandler then
		WorldMapFrame:AddGlobalPinMouseActionHandler(function(mapCanvas, mouseAction, button)
			local mode = getNavClickMode(button)
			if not mode then return false end
			local upAct = (MapCanvasMixin and MapCanvasMixin.MouseAction and MapCanvasMixin.MouseAction.Up) or 1
			local clickAct = (MapCanvasMixin and MapCanvasMixin.MouseAction and MapCanvasMixin.MouseAction.Click) or 3
			if mouseAction ~= upAct and mouseAction ~= clickAct then return false end
			local now = GetTime and GetTime() or 0
			if mouseAction == clickAct and S.lastPinUpTime and now > 0 and (now - S.lastPinUpTime) < 0.02 then
				S.lastPinUpTime = nil
				return true
			end
			local ok, handled = pcall(tryNavClickMapTarget, mapCanvas, nil, nil, mode == "right", mode == "shift")
			if ok and handled then
				if mouseAction == upAct and now > 0 then S.lastPinUpTime = now end
				return true
			end
			return false
		end, 100)
	end

	-- Hint line inside Blizzard's native QuestPin tooltip on WoW Forever
	if EventRegistry and EventRegistry.RegisterCallback then
		pcall(EventRegistry.RegisterCallback, EventRegistry, "MapCanvas.QuestPin.OnEnter", function()
			if not ns.db or ns.db.rightClickQuestNav == false then return end
			if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() then
				GameTooltip:AddLine(" ")
				GameTooltip:AddLine(T(L("Sağ tık / Shift+Tık: Navigator Forever 3D ok", "Right-click / Shift-click: Navigator Forever 3D arrow")), 0.55, 0.85, 1.0)
				GameTooltip:Show()
			end
		end, "NavigatorForeverQuestPinTip")
	end

	-- Hint line in Blizzard's dungeon entrance tooltip
	-- (pins made after this hook copy the hooked method from the mixin)
	if hooksecurefunc and type(DungeonEntrancePinMixin) == "table" and type(DungeonEntrancePinMixin.OnMouseEnter) == "function" then
		pcall(hooksecurefunc, DungeonEntrancePinMixin, "OnMouseEnter", function(pin)
			if not ns.db or ns.db.rightClickQuestNav == false then return end
			if not (GameTooltip and GameTooltip:IsShown() and GameTooltip:GetOwner() == pin) then return end
			if Core.getDungeonJournalKey(pin and pin.name) then
				GameTooltip:AddLine(T(L("Sağ tık: 3D ok | Shift+Tık: Dungeon Journal'da aç", "Right-click: 3D arrow | Shift-click: Open in Dungeon Journal")), 0.55, 0.85, 1.0)
			else
				GameTooltip:AddLine(T(L("Sağ tık / Shift+Tık: Navigator Forever 3D ok", "Right-click / Shift-click: Navigator Forever 3D arrow")), 0.55, 0.85, 1.0)
			end
			GameTooltip:Show()
		end)
	end
end

function UI.updateTimersOnly()
	H.updateQuestTimerFrame()
	UI.updateDungeonTracker()
end

function UI.refreshAll()
	if W.coordsBar and ns.db then
		W.coordsBar:SetShown(ns.isClassicEra and ns.db.showCoords == true)
	end
	if W.miniBtn and ns.db then
		positionMinimapButton()
		W.miniBtn:SetShown(ns.db.showMinimapButton ~= false)
	end
	H.syncMinimapRightClick()
	S.miniDirty = true
	S.miniPinRendered = false
	S.miniWayLegs = nil
	local wmOpen = WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown()
	if wmOpen then
		positionMapButton()
		positionZoneInfoBar()
		refreshCanvasPins()
	end
	pcall(H.updateMinimapPins, true)
	if wmOpen or (W.menu and W.menu:IsShown()) then
		updateMenuContent()
	end
	if W.hud then H.applyHudArrowStyle(W.hud) end
	updateTrackerHUDVisibility()
	H.updateQuestTimerFrame()
	UI.updateDungeonTracker()
end

function UI.scheduleRefresh()
	if S.refreshPending then return end
	S.refreshPending = true
	local run = function()
		S.refreshPending = false
		local ok, err = pcall(UI.refreshAll)
		if not ok then
			Core.print("Error (UI): " .. tostring(err))
		end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0, run)
	else
		run()
	end
end

-- Zooming calls OnCanvasScaleChanged on every frame of the zoom; only the map pins follow the scale, so only they are
-- redrawn (once a frame), not the panel. A full refresh already waiting redraws them anyway.
function H.schedulePinsRefresh()
	if S.refreshPending or S.pinsRefreshPending then return end
	S.pinsRefreshPending = true
	local run = function()
		S.pinsRefreshPending = false
		local ok, err = pcall(refreshCanvasPins)
		if not ok then
			Core.print("Error (UI): " .. tostring(err))
		end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0, run)
	else
		run()
	end
end

local function hookBlizzQuestDetailsBack()
	local function restoreFromQuestDetails()
		local ret = S.returnToMenu
		if not ret then return end
		S.returnToMenu = nil
		local run = function()
			if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
			local qmf = QuestMapFrame or (WorldMapFrame and WorldMapFrame.QuestLog)
			if qmf and qmf.DetailsFrame and qmf.DetailsFrame.IsShown and qmf.DetailsFrame:IsShown() then return end
			if qmf and qmf.QuestsFrame and qmf.QuestsFrame.IsShown and not qmf.QuestsFrame:IsShown() then return end
			local m = buildMenu()
			if not m:IsShown() then
				positionMenu()
				m:Show()
				setActiveTab(ret.tab or "quests")
				if ret.scroll and ret.scroll > 0 and m._scroll and m._scroll.SetVerticalScroll then
					m._scroll:SetVerticalScroll(ret.scroll)
				end
			end
		end
		if C_Timer and C_Timer.After then
			C_Timer.After(0, run)
		else
			run()
		end
	end

	local hookedBack = false
	if hooksecurefunc and type(QuestMapFrame_ReturnFromQuestDetails) == "function" then
		hooksecurefunc("QuestMapFrame_ReturnFromQuestDetails", restoreFromQuestDetails)
		hookedBack = true
	end
	if hooksecurefunc then
		local function hideMenuForBlizzDetails()
			if W.menu and W.menu:IsShown() then
				W.menu:Hide()
			end
		end
		if type(QuestMapFrame_OpenToQuestDetails) == "function" then
			hooksecurefunc("QuestMapFrame_OpenToQuestDetails", hideMenuForBlizzDetails)
		end
		if type(QuestMapFrame_ShowQuestDetails) == "function" then
			hooksecurefunc("QuestMapFrame_ShowQuestDetails", hideMenuForBlizzDetails)
		end
	end

	local qmf = QuestMapFrame or (WorldMapFrame and WorldMapFrame.QuestLog)
	local details = qmf and (type(qmf.DetailsFrame) == "table" or type(qmf.DetailsFrame) == "userdata") and qmf.DetailsFrame or nil
	if details then
		local bf = (type(details.BackFrame) == "table" or type(details.BackFrame) == "userdata") and details.BackFrame or nil
		local backBtn = (bf and (type(bf.BackButton) == "table" or type(bf.BackButton) == "userdata") and bf.BackButton)
			or ((type(details.BackButton) == "table" or type(details.BackButton) == "userdata") and details.BackButton)
			or nil
		if backBtn and backBtn.HookScript then
			backBtn:HookScript("OnClick", restoreFromQuestDetails)
			hookedBack = true
		end
		if not hookedBack and details.HookScript then
			details:HookScript("OnHide", restoreFromQuestDetails)
		end
	end
end

-- Native Navigator Forever navigation button on Blizzard's Quest Details page (zero taint, zero overlap!)
function H.buildQuestPageButtons()
	local qmf = QuestMapFrame or (WorldMapFrame and WorldMapFrame.QuestLog)

	-- 1. Native Camelot "3D Navigasyon" button on Blizzard's Quest Details page (next to < Back, clear of TranslateForever)
	local details = qmf and (type(qmf.DetailsFrame) == "table" or type(qmf.DetailsFrame) == "userdata") and qmf.DetailsFrame or nil
	if details and not W.questDetailsNavBtn then
		local bf = (type(details.BackFrame) == "table" or type(details.BackFrame) == "userdata") and details.BackFrame or nil
		local backBtn = (bf and (type(bf.BackButton) == "table" or type(bf.BackButton) == "userdata") and bf.BackButton)
			or ((type(details.BackButton) == "table" or type(details.BackButton) == "userdata") and details.BackButton)
			or nil
		local host = bf or details

		local navBtn = makeCamelotButton(host, 112, 20, L("3D Navigasyon", "3D Navigate"), function(_, button)
			if button == "RightButton" then
				UI.openMenu("quests")
				return
			end
			local qid = num(details.questID)
			if (not qid or qid <= 0) and C_QuestLog and C_QuestLog.GetSelectedQuest then
				local okQ, sel = pcall(C_QuestLog.GetSelectedQuest)
				if okQ then qid = num(sel) end
			end
			if not qid or qid <= 0 then
				Core.print(L("Seçili görev bulunamadı.", "No selected quest found."))
				return
			end
			local wmID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
			local res = Core.resolveActiveQuestNavTarget(qid, wmID)
			if res then
				Core.setWaypoint(res.mapID, res.nx, res.ny, res.label, nil)
				Core.showMap(res.mapID)
			else
				Core.print(L("Bu görev için harita koordinatı bulunamadı.", "No map coordinates found for this quest."))
			end
		end)
		navBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		navBtn:SetFrameLevel(((host.GetFrameLevel and num(host:GetFrameLevel())) or 20) + 12)
		if navBtn._label then
			navBtn._labelOffX = 7
			navBtn._label:ClearAllPoints()
			navBtn._label:SetPoint("CENTER", navBtn, "CENTER", 7, 0)
		end
		local ico = navBtn:CreateTexture(nil, "OVERLAY")
		ico:SetSize(13, 13)
		ico:SetPoint("LEFT", navBtn, "LEFT", 6, 0)
		ico:SetTexture(ns.LOGO)

		if backBtn then
			navBtn:SetPoint("LEFT", backBtn, "RIGHT", 6, 0)
		elseif bf then
			navBtn:SetPoint("LEFT", bf, "LEFT", 96, 4)
		else
			navBtn:SetPoint("TOPLEFT", details, "TOPLEFT", 96, -8)
		end

		navBtn:HookScript("OnEnter", function(self)
			if not GameTooltip then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:ClearLines()
			GameTooltip:AddLine(T(L("Navigator Forever 3D Navigasyon", "Navigator Forever 3D Navigation")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
			GameTooltip:AddLine(T(L("Sol tık: Bu görevin hedefine veya teslimine 3D ok koy", "Left-click: Point 3D arrow to this quest's objective or turn-in")), 0.92, 0.92, 0.92)
			GameTooltip:AddLine(T(L("Sağ tık: Navigator Forever panelini aç", "Right-click: Open Navigator Forever panel")), 0.78, 0.92, 1.0)
			GameTooltip:Show()
		end)
		navBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
		W.questDetailsNavBtn = navBtn
	end

	-- 3. Classic Era standalone QuestLogFrame ("L" window) navigation button
	if ns.isClassicEra and QuestLogFrame and not W.classicQuestNavBtn then
		local cBtn = makeCamelotButton(QuestLogFrame, 96, 20, L("3D Navigasyon", "3D Navigate"), function(_, button)
			if button == "RightButton" then
				UI.openMenu("quests")
				return
			end
			local qid = nil
			if GetQuestLogSelection and GetQuestLogTitle then
				local okS, idx = pcall(GetQuestLogSelection)
				if okS and type(idx) == "number" and idx > 0 then
					local okT, _, _, _, _, _, _, _, id = pcall(GetQuestLogTitle, idx)
					if okT then qid = num(id) end
				end
			end
			if not qid or qid <= 0 then
				Core.print(L("Seçili görev bulunamadı.", "No selected quest found."))
				return
			end
			local res = Core.resolveActiveQuestNavTarget(qid, select(1, Core.getPlayerMapAndPos()))
			if res then
				Core.setWaypoint(res.mapID, res.nx, res.ny, res.label, nil)
			else
				Core.print(L("Bu görev için harita koordinatı bulunamadı.", "No map coordinates found for this quest."))
			end
		end)
		cBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		cBtn:SetPoint("TOPRIGHT", QuestLogFrame, "TOPRIGHT", -86, -12)
		W.classicQuestNavBtn = cBtn
	end
end

function H.autoOpenPanelWithMap()
	if not ns.db or not ns.db.openPanelWithMap then return end
	if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
	if W.menu and W.menu:IsShown() then return end
	if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
	if not ns.isClassicEra then
		local qmf = QuestMapFrame or WorldMapFrame.QuestLog
		if not qmf or (qmf.IsShown and not qmf:IsShown()) then return end
		if qmf.DetailsFrame and qmf.DetailsFrame.IsShown and qmf.DetailsFrame:IsShown() then return end
	end
	local m = buildMenu()
	positionMenu()
	m:Show()
	local tab = S.forceQuestsTabOnce and "quests" or (S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"))
	S.forceQuestsTabOnce = false
	setActiveTab(tab)
end

-- Append estimated or measured flight duration under Blizzard's cost line in the Flight Map (TaxiFrame) tooltip.
function H.appendTaxiTooltipDuration(slot)
	if not ns.db or ns.db.showFlightTimes == false then return end
	if not (GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown()) then return end
	if not (ns.Travel and ns.Travel.getTaxiSlotDuration and ns.Travel.formatDuration) then return end
	if type(slot) ~= "number" or ns.isSecret(slot) or slot <= 0 then return end
	local sec, exact, stops = ns.Travel.getTaxiSlotDuration(slot)
	if not sec then return end
	local durText = ns.Travel.formatDuration(sec, ns.isTr(), exact)
	if not durText then return end
	local prefix = exact and L("Uçuş süresi: ", "Flight time: ") or L("Tahmini uçuş: ", "Est. flight: ")
	local line = prefix .. durText
	if type(stops) == "number" and stops > 0 then
		line = line .. string.format(L(" (%d aktarma)", stops == 1 and " (%d stop)" or " (%d stops)"), stops)
	end
	GameTooltip:AddLine(T(line), 0.55, 0.88, 1.0)
	GameTooltip:Show()
end

function H.hookTaxiTooltip()
	if not S.taxiHooked and hooksecurefunc and type(TaxiNodeOnButtonEnter) == "function" then
		S.taxiHooked = true
		pcall(hooksecurefunc, "TaxiNodeOnButtonEnter", function(button)
			if not button or not button.GetID then return end
			local ok, slot = pcall(button.GetID, button)
			if ok then pcall(H.appendTaxiTooltipDuration, slot) end
		end)
	end
	if not S.flightMapPinHooked and hooksecurefunc and type(FlightMap_FlightPointPinMixin) == "table"
		and type(FlightMap_FlightPointPinMixin.OnMouseEnter) == "function" then
		S.flightMapPinHooked = true
		pcall(hooksecurefunc, FlightMap_FlightPointPinMixin, "OnMouseEnter", function(pin)
			local slot = pin and pin.taxiNodeData and pin.taxiNodeData.slotIndex
			if slot then pcall(H.appendTaxiTooltipDuration, slot) end
		end)
	end
end

function UI.onTaxiMapOpened()
	H.hookTaxiTooltip()
end

function UI.init()
	if S.worldMapHooked then return end
	S.worldMapHooked = true

	H.hookTaxiTooltip()
	buildTrackerHUD()
	buildQuestTimerFrame()
	H.buildDungeonTracker()
	buildMinimapButton()
	H.buildMinimapPins()
	buildFadeWatcher()

	if not WorldMapFrame then return end

	local canvas = getCanvas()
	W.hoverOverlay = CreateFrame("Frame", "NavigatorForeverHoverOverlay", canvas)
	W.hoverOverlay:SetAllPoints(canvas)
	W.hoverOverlay:SetFrameLevel(getHoverFrameLevel())

	W.overlay = CreateFrame("Frame", "NavigatorForeverCanvasOverlay", canvas)
	W.overlay:SetAllPoints(canvas)
	W.overlay:SetFrameLevel(getOverlayFrameLevel())

	buildMapButton()
	buildZoneInfoBar()
	buildCoordsBar()
	hookWorldMapShiftClickNav()
	hookBlizzQuestDetailsBack()
	H.buildQuestPageButtons()

	WorldMapFrame:HookScript("OnShow", function()
		H.refreshFonts()
		Core.hookFogOfWar()
		if S.questFilter == "dungeons" then
			S.dungeonScroll = true
		elseif not S.pendingScrollQuestId and Core.getFocusedQuestID then
			local fqid = Core.getFocusedQuestID()
			if fqid then S.pendingScrollQuestId = fqid end
		end
		UI.applyMapScale()
		UI.scheduleRefresh()
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function() pcall(H.autoOpenPanelWithMap) end)
		else
			pcall(H.autoOpenPanelWithMap)
		end
	end)
	WorldMapFrame:HookScript("OnHide", function()
		S.contBatchGen = (S.contBatchGen or 0) + 1
		if H.closeQuestContextMenu then H.closeQuestContextMenu() end
		S.returnToMenu = nil
		S.reopenWithQuestLog = nil
		-- The next map opening starts on the active quests again, unless the player is after a dungeon's quests: its list
		-- and the givers on the map stay until they close it or take another filter
		if S.questFilter ~= "dungeons" or not H.getPickedDungeon() then S.questFilter = nil end
		S.trackerSelectedQuestId = nil
		S.pendingScrollQuestId = nil
		S.forceQuestsTabOnce = false
		if W.menu then W.menu:Hide() end
		if S.fadeApplied then
			WorldMapFrame:SetAlpha(1.0)
			S.fadeApplied = false
		end
	end)

	if WorldMapFrame.QuestLog and WorldMapFrame.QuestLog.HookScript then
		-- Stay strictly locked inside Blizzard's right Quest Log pane: hide when [<?] collapses it, re-dock flush when [>?] expands it!
		WorldMapFrame.QuestLog:HookScript("OnHide", function()
			if not ns.isClassicEra and W.menu and W.menu:IsShown() then
				if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
					S.reopenWithQuestLog = true
				end
				W.menu:Hide()
			end
			H.scheduleZoneBarPosition()
		end)
		WorldMapFrame.QuestLog:HookScript("OnShow", function()
			H.scheduleZoneBarPosition()
			local function syncOnQuestLogShow()
				if ns.isClassicEra then return end
				if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
				if not WorldMapFrame.QuestLog or not WorldMapFrame.QuestLog:IsShown() then return end
				if WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized() then return end
				local qmf = QuestMapFrame or WorldMapFrame.QuestLog
				if qmf and qmf.DetailsFrame and qmf.DetailsFrame.IsShown and qmf.DetailsFrame:IsShown() then return end
				if W.menu and W.menu:IsShown() then
					positionMenu()
					UI.scheduleRefresh()
				elseif S.reopenWithQuestLog or (ns.db and ns.db.openPanelWithMap) then
					S.reopenWithQuestLog = nil
					local m = buildMenu()
					positionMenu()
					m:Show()
					local tab = S.forceQuestsTabOnce and "quests" or (S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"))
					S.forceQuestsTabOnce = false
					setActiveTab(tab)
				end
			end
			syncOnQuestLogShow()
			if C_Timer and C_Timer.After then
				C_Timer.After(0, function()
					if not (W.menu and W.menu:IsShown()) then
						pcall(syncOnQuestLogShow)
					else
						pcall(positionMenu)
					end
					pcall(positionZoneInfoBar)
				end)
			end
		end)
	end

	local canvasHost = getCanvasContainer()
	if canvasHost and canvasHost.HookScript then
		canvasHost:HookScript("OnSizeChanged", H.scheduleZoneBarPosition)
	end

	if hooksecurefunc then
		if WorldMapFrame.SynchronizeDisplayState then
			hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", H.scheduleZoneBarPosition)
		end
		if WorldMapFrame.OnMapChanged then
			hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
				S.contBatchGen = (S.contBatchGen or 0) + 1
				if W.menu and W.menu._scroll and W.menu._scroll.SetVerticalScroll then
					W.menu._scroll:SetVerticalScroll(0)
				end
				S.hoverZoneID = nil
				UI.scheduleRefresh()
			end)
		end
		if WorldMapFrame.OnCanvasScaleChanged then
			hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function()
				H.schedulePinsRefresh()
			end)
		end
		if WorldMapFrame.Maximize then
			hooksecurefunc(WorldMapFrame, "Maximize", function()
				UI.applyMapScale()
				H.scheduleZoneBarPosition()
				if not ns.isClassicEra and W.menu and W.menu:IsShown() then
					S.reopenWithQuestLog = true
					W.menu:Hide()
				elseif W.menu and W.menu:IsShown() then
					positionMenu()
				end
				UI.scheduleRefresh()
			end)
		end
		if WorldMapFrame.Minimize then
			hooksecurefunc(WorldMapFrame, "Minimize", function()
				UI.applyMapScale()
				H.scheduleZoneBarPosition()
				local function syncAfterMin()
					if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
					if not ns.isClassicEra and S.reopenWithQuestLog and WorldMapFrame.QuestLog and WorldMapFrame.QuestLog:IsShown() then
						S.reopenWithQuestLog = nil
						local m = buildMenu()
						positionMenu()
						m:Show()
						setActiveTab(S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"))
					elseif W.menu and W.menu:IsShown() then
						positionMenu()
					end
					positionZoneInfoBar()
				end
				if C_Timer and C_Timer.After then
					C_Timer.After(0, function() pcall(syncAfterMin) end)
				else
					syncAfterMin()
				end
				UI.scheduleRefresh()
			end)
		end
	end
end
