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
	activeTab = nil,         -- "quests" | "explore" | "professions" | "settings"
	dungeonCard = false,     -- the Quests tab shows the card about Dungeon Book Forever instead of the list
	profFilter = "mine",     -- "mine" | "tier150" | "tier225" | "all"
	searchQuery = "",
	hoverZoneID = nil,
	catExpanded = {},        -- [header key] = true/false: the player opened or folded it (Quests tab)
	pendingScrollQuestId = nil,   -- one-shot scroll target when focused/selected externally
	trackerSelectedQuestId = nil, -- transient quest selected from Questie Tracker (cleared on map hide)
	forceQuestsTabOnce = false,   -- ensure Quests tab opens when jumping from Questie Tracker
	suppressSearchUpdate = false,
	contBatchGen = 0,             -- cancels in-flight progressive continent quest-count batches
	panelJob = nil,               -- the filling of the panel at work (see updateMenuContent)
	panelSlice = nil,             -- how long its slices are, in milliseconds
	panelRetried = false,         -- the game stopped it once already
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
	headerRows = {},
	questRows = {},
	listNotes = {},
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

-- The theme of PWui Forever (our addon that puts the game's interface in one theme), when it is there. Without it
-- nothing here changes anything. area: "windows", "bars" or "hud", as PWui names them.

-- The game's art that we never colour (frames, corners, dividers, rings): it follows the theme from now on
function H.themeArt(tex, area)
	if PWui and PWui.Dark then PWui.Dark(tex, area) end
end

-- Paints a piece now, and again whenever the theme changes
function H.themed(paint)
	paint()
	if PWui and PWui.OnChange then PWui.OnChange(paint) end
end

-- A plain colour of ours (a backdrop's border, a 1 px line) as the theme has it. method: obj's colouring method
function H.themeColor(obj, method, area, r, g, b, a)
	H.themed(function()
		local tr, tg, tb = r, g, b
		if PWui and PWui.Color then tr, tg, tb = PWui.Color(area, r, g, b) end
		obj[method](obj, tr, tg, tb, a)
	end)
end

-- Art we give a colour ourselves: r, g, b where no theme applies. In a theme it gets the theme's colour instead (times
-- hr, hg, hb, for a hover shade), grey first where the theme takes the art's own colour out, as PWui does with windows
function H.tintArt(tex, area, r, g, b, a, hr, hg, hb)
	if PWui and PWui.Tint then
		local on, grey, tr, tg, tb = PWui.Tint(area)
		if on then r, g, b = tr * (hr or 1), tg * (hg or 1), tb * (hb or 1) end
		if tex.SetDesaturated then tex:SetDesaturated(on and grey) end
	end
	tex:SetVertexColor(r, g, b, a)
end

-- Authentic WoW Forever + FlareUI unified Camelot panel chrome (rock + dark wash + heavybronze border overlay)
local function styleCamelotWindow(frame, area)
	area = area or "windows"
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
		H.themed(function() H.tintArt(rock, area, 0.55, 0.50, 0.45, 0.96) end)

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
		H.themeArt(border, area)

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
				H.themeArt(rv, area)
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
			H.themeColor(inner[i], "SetVertexColor", area, 0.20, 0.13, 0.07, 1)
			if i <= 2 then
				H.themeColor(mid[i], "SetVertexColor", area, 0.82, 0.64, 0.38, 1)
			else
				H.themeColor(mid[i], "SetVertexColor", area, 0.46, 0.33, 0.18, 1)
			end
		end
	end
end

local function styleTranslucentPill(frame)
	if frame.SetBackdrop then
		frame:SetBackdrop(PANEL_BACKDROP)
		frame:SetBackdropColor(C_GROUND[1], C_GROUND[2], C_GROUND[3], 0.84)
		H.themeColor(frame, "SetBackdropBorderColor", "windows", C_BRONZE3[1], C_BRONZE3[2], C_BRONZE3[3], 0.78)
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

-- The selected quest's giver pin on the map shown; a continent and the world map place it at its world coords
function H.placeQuestGiverPins(mapID, cw, ch, pScale, baseLvl)
	local pickLoc, pickQuest, pickFor = H.getDetailGiver()
	if not pickLoc then return end
	local spots = {
		{ loc = pickLoc, quests = { { quest = pickQuest, forName = pickFor } }, picked = pickQuest },
	}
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
			pin._spot, pin._dungeon, pin._mapID = spot, nil, mapID
			pin._badge:SetShown(false)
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
		for i = 1, 3 do H.tintArt(bar._slices[i], "windows", r, g, b, 1, r, g, b) end
	end
	H.themed(function() tintBar(1, 1, 1) end)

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
	bar:SetScript("OnLeave", function()
		tintBar(1, 1, 1)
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
		-- Over a dungeon's drawing the cursor does not point at the world under it
		if S.dungeonDrawing then
			if S.hoverZoneID ~= nil then
				S.hoverZoneID = nil
				updateZoneInfoBar(mapID, false)
			end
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
		H.themeArt(line, "windows")
	else
		line:SetHeight(1)
		line:SetTexture(WHITE)
		H.themeColor(line, "SetVertexColor", "windows", C_BRONZE2[1], C_BRONZE2[2], C_BRONZE2[3], 0.58)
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
function H.fitTextTabs(host, tabs, maxSize)
	local room = num(host:GetWidth()) or 0
	if room < 200 or room > 400 then room = 301 end
	room = room - 2 * (#tabs - 1)
	local widths, pad
	for size = maxSize or 10, 9, -1 do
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

local updateMenuContent
local openInPanelQuestDetail
local closeInPanelQuestDetail

-- Counts the timed quests' tags down while the panel is open; a timer that ran out refreshes the list once
function H.tickQuestTimers(_, elapsed)
	H.timerAcc = (H.timerAcc or 0) + (elapsed or 0)
	if H.timerAcc < 0.5 then return end
	H.timerAcc = 0
	local expired = false
	for i = 1, #Pools.questRows do
		local row = Pools.questRows[i]
		local it = row:IsShown() and row._item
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

-- The tooltip of a quest's row in the panel's quest lists
function H.showQuestTip(self, it)
	local q = it.quest
	local inLog = q.status == "active" or Core.isQuestInLog(q.id)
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
	if q.keyTag == "key" then
		add(T(L("Zindan Anahtarı Görevi", "Dungeon Key Quest")), 1.00, 0.84, 0.20)
	elseif q.keyTag == "attune" then
		add(T(L("Baskın Giriş (Attunement) Görevi", "Raid Attunement Quest")), 1.00, 0.68, 0.28)
	end
	if q.dungeon then
		local whereTag = q.inDungeon == true and L(" (Zindan İçi)", " (Inside Dungeon)")
			or (q.inDungeon == false and L(" (Dış Hazırlık)", " (Outdoor Prep)") or "")
		add(T(L("Zindan: ", "Dungeon: ") .. q.dungeon .. whereTag), 1, 1, 1)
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
		local stepLbl = string.format(L("Ön görev %d/%d: ", "Pre-quest %d/%d for: "), it.stepNo, it.stepCount) .. it.stepFor
		if it.chainStep and it.chainTotal and it.chainTotal > 1 then
			stepLbl = stepLbl .. string.format(L(" (Zincir %d/%d)", " (Chain %d/%d)"), it.chainStep, it.chainTotal)
		end
		add(T(stepLbl), 1.0, 0.85, 0.40)
	elseif q.chainTotal and q.chainTotal > 1 then
		add(T(string.format(L("Zincir ilerlemesi: %d/%d adım tamamlandı", "Chain progress: %d/%d steps completed"), q.chainDone or 0, q.chainTotal)), 0.86, 0.82, 0.68)
	end
	if q.status == "done" then
		add(T(L("Tamamlandı", "Completed")), GREEN[1], GREEN[2], GREEN[3])
	elseif q.status == "locked" and not (q.steps and #q.steps == 0 and (q.needLevel or q.needReputation)) then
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
		-- From the Dungeons list: completed earlier steps + everything still to be done, in order
		if q.completedSteps and #q.completedSteps > 0 then
			add(T(string.format(L("Tamamlanan ön görevler (%d):", "Completed pre-quests (%d):"), #q.completedSteps)), 0.45, 0.90, 0.52)
			for ci = 1, math.min(#q.completedSteps, 4) do
				local cs = q.completedSteps[ci]
				local cl = (cs.level and cs.level > 0) and ("[" .. tostring(cs.level) .. "] ") or ""
				add("  |cff47e66b[OK]|r " .. T(cl .. cs.name), 0.72, 0.78, 0.72)
			end
			if #q.completedSteps > 4 then
				add(T(string.format(L("  ... +%d tamamlanan adım daha", "  ... +%d more completed"), #q.completedSteps - 4)), GREY[1], GREY[2], GREY[3])
			end
		end
		add(T(string.format(L("Önce yapılacaklar (%d):", "To be done first (%d):"), #q.steps)), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		for i = 1, math.min(#q.steps, 10) do
			local st = q.steps[i]
			local mark = st.status == "active" and ("|cff5cc8ff" .. T(L("[Aktif]", "[Active]")) .. "|r ")
				or st.status == "available" and "|cffffd140[!]|r " or ""
			local pl = (st.level and st.level > 0) and ("[" .. tostring(st.level) .. "] ") or ""
			local stLoc = st.giver or nil
			local stZone = stLoc and stLoc.mapID and (" |cff66c8ff(" .. T(Core.getMapName(stLoc.mapID)) .. ")|r") or ""
			add("  " .. i .. ". " .. mark .. T(pl .. st.name) .. stZone, 1, 1, 1)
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
				add("  " .. H.rewardItemText(rew) .. (rew.isChoice and (" " .. T(L("(Seçim)", "(Choice)"))) or ""), 1, 1, 1)
			end
		end
		gap()
	end

	-- Who gives the quest and where (the chain's first quest for a locked one, or active target/turn-in)
	local hints
	local showLoc = (inLog and navLoc) or loc
	local portraitNpcId
	if q.status == "locked" and det and det.chainRoot and det.chainRoot.loc then
		local rl = det.chainRoot.loc
		if rl.giverKind == "NPC" and type(rl.giverId) == "number" then portraitNpcId = rl.giverId end
		add(T(L("Zincir Başlangıcı: ", "Chain Starter: ") .. det.chainRoot.name), C_TITLE[1], C_TITLE[2], C_TITLE[3])
		if rl.starterItem then
			add(T(L("Başlangıç Eşyası: ", "Starter Item: ") .. rl.starterItem), 0.95, 0.84, 0.52)
		end
		if rl.giverName then
			add(T(L("Görev Veren: ", "Quest Giver: ") .. H.giverName(rl)), 1, 1, 1)
		end
		add(T(L("Konum: ", "Location: ") .. Core.getMapName(rl.mapID) .. " (" .. Explore.formatCoords(rl.nx, rl.ny) .. ")"), 0.80, 0.80, 0.80)
		hints = {
			L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>"),
			L("<Sağ tık: Görev menüsü>", "<Right-click: Quest menu>"),
		}
	elseif showLoc then
		if not inLog and loc and loc.starterItem then
			add(T(L("Başlangıç Eşyası: ", "Starter Item: ") .. loc.starterItem), 0.95, 0.84, 0.52)
		end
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
			local leftHint = ns.isClassicEra and L("<Sol tık: Görev Günlüğünde aç>", "<Left-click: Open in Quest Log>")
				or L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>")
			hints = { leftHint, L("<Sağ tık: Görev menüsü>", "<Right-click: Quest menu>") }
		else
			hints = {
				L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>"),
				L("<Sağ tık: Görev menüsü>", "<Right-click: Quest menu>"),
			}
		end
	else
		add(T(starterItem and (L("Bir eşyadan başlıyor: ", "Starts from an item: ") .. starterItem)
			or L("Haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "No static map starter (may start from an item/drop).")), GREY[1], GREY[2], GREY[3], true)
		if inLog then
			hints = {
				(ns.isClassicEra and L("<Sol tık: Görev Günlüğünde aç>", "<Left-click: Open in Quest Log>")
					or L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>")),
				L("<Sağ tık: Görev menüsü>", "<Right-click: Quest menu>"),
			}
		else
			hints = {
				L("<Sol tık: Görev detayını aç>", "<Left-click: Open quest details>"),
				L("<Sağ tık: Görev menüsü>", "<Right-click: Quest menu>"),
			}
		end
	end
	if not portraitNpcId then
		if inLog and Core.isQuestComplete(q.id) and det and det.finishLoc and det.finishLoc.giverKind == "NPC" and type(det.finishLoc.giverId) == "number" then
			portraitNpcId = det.finishLoc.giverId
		elseif loc and loc.giverKind == "NPC" and type(loc.giverId) == "number" then
			portraitNpcId = loc.giverId
		elseif det and det.startLoc and det.startLoc.giverKind == "NPC" and type(det.startLoc.giverId) == "number" then
			portraitNpcId = det.startLoc.giverId
		elseif det and det.finishLoc and det.finishLoc.giverKind == "NPC" and type(det.finishLoc.giverId) == "number" then
			portraitNpcId = det.finishLoc.giverId
		end
	end
	gap()
	if Core.isChatInputOpen() then
		hints[#hints + 1] = L("<Shift+Sol tık: Sohbete bağla>", "<Shift+Left-click: Link to chat>")
	elseif inLog then
		hints[#hints + 1] = isFocusedRow
			and L("<Shift+Sol tık veya simge: Odaktan çık>", "<Shift+Left-click or icon: Unfocus>")
			or L("<Shift+Sol tık veya simge: Göreve odaklan>", "<Shift+Left-click or icon: Focus quest>")
	end
	-- Click hints in green, like the game's "<Click to view Quest Details>"
	for _, h in ipairs(hints) do add(T(h), GREEN[1], GREEN[2], GREEN[3]) end
	GameTooltip:Show()
	H.placeRowTip(self)
	if H.showTipPortrait then
		H.showTipPortrait(self, portraitNpcId, "LEFT")
	end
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
			label = it.quest.name .. " (" .. H.giverName(loc) .. ")"
		end
	end
	if loc then
		Core.setWaypoint(loc.mapID, loc.nx, loc.ny, label, nil)
		Core.showMap(loc.mapID)
		return true
	else
		Core.print(L("Bu görevin haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "This quest has no static map start location (may start from an item/drop)."))
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- The rows of the Quests tab, with the measures and the art of the game's own Quest Log: a bar to fold for each header,
-- and each quest with what is left to do under its name

function H.textHeight(fs, size)
	local h = fs.GetStringHeight and num(fs:GetStringHeight())
	return h and h > 0 and h or size + 2
end

-- The glow under the mouse and under the focused quest
function H.makeRowGlow(row)
	local glow = row:CreateTexture(nil, "BACKGROUND")
	if not (atlasExists("questlog-quest-glow-yellow") and setAtlas(glow, "questlog-quest-glow-yellow", false)) then
		glow:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
	end
	glow:SetBlendMode("ADD")
	glow:Hide()
	return glow
end

-- A row's tooltip starts empty beside the panel
function H.beginRowTip(row)
	GameTooltip:SetOwner(row, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("TOPRIGHT", row, "TOPLEFT", -4, 0)
	GameTooltip:ClearLines()
end

-- What a bar cannot show itself: a dungeon's levels and entrance, how much of the zone is done, and where a right-click leads
function H.showHeaderTip(row, it)
	if not GameTooltip then return end
	local lines = {}
	local place = it.quests and Core.getLogHeaderPlace(it.title, it.quests)
	if place and place.dungeon then
		if place.minLvl and place.maxLvl then
			local lv = place.minLvl == place.maxLvl and tostring(place.minLvl) or (place.minLvl .. "-" .. place.maxLvl)
			lines[#lines + 1] = { string.format(place.isRaid and L("Baskın, seviye %s", "Raid, level %s")
				or L("Zindan, seviye %s", "Dungeon, level %s"), lv), 1, 1, 1 }
		end
		if place.zoneName then
			lines[#lines + 1] = { L("Giriş: ", "Entrance: ") .. place.zoneName, 0.80, 0.80, 0.80 }
		end
	end
	if it.progress then
		lines[#lines + 1] = { it.progress, 1, 1, 1 }
	end
	if it.hiddenLow and it.hiddenLow > 0 then
		lines[#lines + 1] = { string.format(L("%d düşük seviyeli görev gizli (Ayarlar)", "%d low-level quests are hidden (Settings)"),
			it.hiddenLow), 0.80, 0.80, 0.80 }
	end
	if place and place.mapID and place.zoneName then
		lines[#lines + 1] = { string.format(L("<Sağ tık: %s haritasını aç>", "<Right-click: Open %s map>"), place.zoneName), 0.10, 1.00, 0.10 }
	end
	if #lines == 0 then return end
	H.beginRowTip(row)
	GameTooltip:AddLine(T(it.title), C_TITLE[1], C_TITLE[2], C_TITLE[3])
	for _, l in ipairs(lines) do GameTooltip:AddLine(T(l[1]), l[2], l[3], l[4], true) end
	GameTooltip:Show()
	H.placeRowTip(row)
end

-- The sections the game's log does not have keep how the player left them; the log's own headers only until the next login
H.OWN_SECTIONS = { available = true, later = true, zones = true }

function H.acquireHeaderRow(idx, parent)
	local row = Pools.headerRows[idx]
	if row then return row end
	row = CreateFrame("Button", nil, parent)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	if atlasExists("common-button-list-collapseExpand") then
		local bar = row:CreateTexture(nil, "BACKGROUND")
		bar:SetAllPoints(row)
		setAtlas(bar, "common-button-list-collapseExpand", false)
		local lit = row:CreateTexture(nil, "HIGHLIGHT")
		lit:SetAllPoints(row)
		setAtlas(lit, "common-button-list-collapseExpand", false)
		lit:SetBlendMode("ADD")
		lit:SetAlpha(0.4)
	elseif atlasExists("Options_ListExpand_Left") then
		-- Classic Era: the bars of its Settings window, the plus and minus are part of the right end
		local left = row:CreateTexture(nil, "BACKGROUND")
		left:SetPoint("TOPLEFT", 0, 0)
		left:SetPoint("BOTTOMLEFT", 0, 0)
		left:SetWidth(12)
		setAtlas(left, "Options_ListExpand_Left", false)
		local right = row:CreateTexture(nil, "BACKGROUND")
		right:SetPoint("TOPRIGHT", 0, 0)
		right:SetPoint("BOTTOMRIGHT", 0, 0)
		right:SetWidth(28)
		row._endPiece = right
		local mid = row:CreateTexture(nil, "BACKGROUND")
		mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
		mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
		setAtlas(mid, "_Options_ListExpand_Middle", false)
	end
	if not row._endPiece then
		local sign = row:CreateTexture(nil, "ARTWORK")
		sign:SetPoint("CENTER", row, "RIGHT", -16, 0)
		row._sign = sign
	end

	local name = makeText(row, 15, FONT, 0.5, 0.5, 0.5)
	name:SetPoint("LEFT", row, "LEFT", 8, 0)
	name:SetJustifyH("LEFT")
	row._name = name

	row:SetScript("OnEnter", function(self)
		self._name:SetTextColor(1, 1, 1)
		if self._item then H.showHeaderTip(self, self._item) end
	end)
	row:SetScript("OnLeave", function(self)
		H.colorHeaderRow(self)
		if GameTooltip then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function(self, btn)
		local it = self._item
		if not it then return end
		if btn == "RightButton" then
			local place = it.quests and Core.getLogHeaderPlace(it.title, it.quests)
			if place and place.mapID then Core.showMap(place.mapID) end
		elseif not it.searching then
			S.catExpanded[it.key] = not it.expanded
			if H.OWN_SECTIONS[it.key] and ns.db then
				ns.db.questFolds = ns.db.questFolds or {}
				ns.db.questFolds[it.key] = not it.expanded
			end
			updateMenuContent()
		end
	end)

	Pools.headerRows[idx] = row
	return row
end

-- Grey like the game's own; bright when there is something to do on the map shown
function H.colorHeaderRow(row)
	if row._item and row._item.lit then
		row._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
	else
		row._name:SetTextColor(0.5, 0.5, 0.5)
	end
end

function H.fillHeaderRow(row, it, width)
	row._item = it
	row._name:SetWidth(width - 8 - 32)
	row._name:SetText(T(it.title))
	if row:IsMouseOver() then row._name:SetTextColor(1, 1, 1) else H.colorHeaderRow(row) end
	if row._endPiece then
		setAtlas(row._endPiece, it.expanded and "Options_ListExpand_Right_Expanded" or "Options_ListExpand_Right", false)
	elseif not (atlasExists("common-button-list-plus")
		and setAtlas(row._sign, it.expanded and "common-button-list-minus" or "common-button-list-plus", true)) then
		row._sign:SetSize(16, 16)
		row._sign:SetTexture(it.expanded and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
	end
	local h = math.max(22, H.textHeight(row._name, 15) + 5)
	row:SetHeight(h)
	return h
end

-- The round mark in front of a quest of the log: a click sets the focus on it, or takes it away. Goes both ways with
-- Questie's tracker and the game's own tracking. Classic Era has no art for it: there the question mark stands alone
function H.makeQuestMark(row)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(20, 20)
	b:SetPoint("TOPLEFT", 6, -4)
	b:SetFrameLevel(((row.GetFrameLevel and num(row:GetFrameLevel())) or 10) + 5)
	b:RegisterForClicks("LeftButtonUp")
	b._round = atlasExists("UI-QuestPoi-QuestNumber") and atlasExists("Quest-In-Progress-Icon-yellow")
	if b._round then
		local glow = b:CreateTexture(nil, "BACKGROUND")
		glow:SetPoint("CENTER", 0, 0)
		glow:SetSize(64, 64)
		setAtlas(glow, "UI-QuestPoi-OuterGlow", false)
		glow:SetBlendMode("ADD")
		b._glow = glow
		local base = b:CreateTexture(nil, "ARTWORK")
		base:SetPoint("CENTER", 0, 0)
		base:SetSize(32, 32)
		b._base = base
		local lit = b:CreateTexture(nil, "HIGHLIGHT")
		lit:SetPoint("CENTER", 0, 0)
		lit:SetSize(32, 32)
		setAtlas(lit, "UI-QuestPoi-InnerGlow", false)
		lit:SetBlendMode("ADD")
	end
	local sign = b:CreateTexture(nil, "OVERLAY")
	sign:SetPoint("CENTER", 0, 0)
	sign:SetSize(b._round and 32 or 16, b._round and 32 or 16)
	b._sign = sign

	b:SetScript("OnClick", function(self)
		if not self._questId or Core.tryLinkQuestToChat(self._questId) then return end
		Core.toggleQuestFocus(self._questId)
	end)
	b:SetScript("OnEnter", function(self)
		row._hl:Show()
		if not GameTooltip then return end
		H.beginRowTip(row)
		if self._focused then
			GameTooltip:AddLine(T(L("Odaktaki Görev", "Focused Quest")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
			GameTooltip:AddLine(T(L("<Sol tık: Odaktan çık>", "<Left-click: Unfocus quest>")), 0.10, 1.00, 0.10)
		else
			GameTooltip:AddLine(T(L("Göreve Odaklan", "Focus Quest")), C_TITLE[1], C_TITLE[2], C_TITLE[3])
			GameTooltip:AddLine(T(L("Haritada ve görev takipçisinde bu görevi öne çıkarır.", "Brings this quest to the front on the map and in the quest tracker.")), 0.90, 0.90, 0.90, true)
			GameTooltip:AddLine(T(L("<Sol tık: Göreve odaklan>", "<Left-click: Focus quest>")), 0.10, 1.00, 0.10)
		end
		GameTooltip:Show()
		H.placeRowTip(row)
	end)
	b:SetScript("OnLeave", function()
		if not row._pinned then row._hl:Hide() end
		if GameTooltip then GameTooltip:Hide() end
	end)
	return b
end

-- away: the quest has nothing to do on the zone's map that is open
function H.styleQuestMark(b, focused, complete, away)
	b._focused = focused
	b:SetAlpha(away and not focused and 0.5 or 1)
	if b._round then
		b._glow:SetShown(focused)
		setAtlas(b._base, focused and "UI-QuestPoi-QuestNumber-SuperTracked" or "UI-QuestPoi-QuestNumber", false)
		setAtlas(b._sign, complete and "UI-QuestIcon-TurnIn-Normal"
			or focused and "Quest-In-Progress-Icon-Brown" or "Quest-In-Progress-Icon-yellow", false)
	else
		b._sign:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
		if b._sign.SetDesaturated then b._sign:SetDesaturated(not complete and not focused) end
	end
end

function H.acquireQuestRow(idx, parent)
	local row = Pools.questRows[idx]
	if row then return row end
	row = CreateFrame("Button", nil, parent)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	row._hl = H.makeRowGlow(row)
	row._hl:SetPoint("TOPLEFT", 0, -4)
	row._hl:SetPoint("BOTTOMRIGHT", 0, 2)

	-- A quest not taken yet has the game's exclamation mark, one of the log its round mark
	local ico = row:CreateTexture(nil, "ARTWORK")
	ico:SetSize(16, 16)
	ico:SetPoint("CENTER", row, "TOPLEFT", 16, -14)
	ico:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
	row._icon = ico
	row._mark = H.makeQuestMark(row)

	local right = makeText(row, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	right:SetPoint("TOPRIGHT", -8, -8)
	right:SetJustifyH("RIGHT")
	if right.SetWordWrap then right:SetWordWrap(false) end
	row._right = right

	local name = makeText(row, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	name:SetPoint("TOPLEFT", 31, -8)
	name:SetJustifyH("LEFT")
	row._name = name
	row._lines = {}

	row:SetScript("OnEnter", function(self)
		self._hl:Show()
		if self._item and GameTooltip then H.showQuestTip(self, self._item) end
	end)
	row:SetScript("OnLeave", function(self)
		if self._mark.IsMouseOver and self._mark:IsShown() and self._mark:IsMouseOver() then return end
		-- The row stays lit while its menu is open beside the panel
		local menuOpen = W.questCtxMenu and W.questCtxMenu:IsShown() and W.questCtxMenu._anchorRow == self
		if not self._pinned and not menuOpen then self._hl:Hide() end
		if H.hideTipPortrait then H.hideTipPortrait() end
		if GameTooltip then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function(self, btn)
		local it = self._item
		if not it or Core.tryLinkQuestToChat(it.quest.id) then return end
		if btn == "RightButton" then
			H.openQuestContextMenu(self, it)
		elseif Core.isQuestInLog(it.quest.id) then
			if IsShiftKeyDown and IsShiftKeyDown() then
				Core.toggleQuestFocus(it.quest.id)
			else
				H.openLogQuest(it.quest.id, it.mapID)
			end
		else
			openInPanelQuestDetail(it.quest.id, it.mapID, it.quest.status, false, H.getListScroll())
		end
	end)

	Pools.questRows[idx] = row
	return row
end

-- Fills a quest's row and returns its height. The names' widths are set here and not by anchors, so that their height is
-- known at once
function H.fillQuestRow(row, it, width)
	local q = it.quest
	local focused = it.inLog and Core.getFocusedQuestID() == q.id
	row._item = it
	row._pinned = focused or (it.inLog and S.trackerSelectedQuestId == q.id) or false
	row._hl:SetShown(row._pinned)

	row._icon:SetShown(not it.inLog)
	row._mark:SetShown(it.inLog)
	if it.inLog then
		row._mark._questId = q.id
		H.styleQuestMark(row._mark, focused, it.complete, it.away)
	else
		local locked = q.status == "locked"
		if row._icon.SetDesaturated then row._icon:SetDesaturated(locked or it.isGray == true) end
		row._icon:SetAlpha(locked and 0.6 or 1)
	end

	local r, g, b = it.diffR, it.diffG, it.diffB
	if q.status == "locked" then r, g, b = 0.5, 0.5, 0.5 end
	row._name:SetTextColor(r, g, b)
	local secs = it.timerQid and Core.getQuestTimeLeft(it.timerQid)
	local tagW = 0
	if secs then
		H.setQuestTimerTag(row, it, secs)
		tagW = num(row._right:GetWidth()) or 72
	else
		row._right:SetText(T(it.right))
		row._right:SetTextColor(r, g, b)
		if it.right ~= "" then
			local w = H.textWidth(row._right)
			tagW = w > 0 and math.ceil(w) + 2 or 60
			row._right:SetWidth(tagW)
		end
	end
	row._right:SetShown(tagW > 0)

	row._name:SetWidth(width - 31 - 8 - (tagW > 0 and tagW + 4 or 0))
	row._name:SetText(it.display)
	local h = 8 + H.textHeight(row._name, 12)
	for i, text in ipairs(it.lines) do
		local ln = row._lines[i]
		if not ln then
			ln = { dash = makeText(row, 12, FONT, 0.8, 0.8, 0.8), text = makeText(row, 12, FONT, 0.8, 0.8, 0.8) }
			ln.dash:SetText("- ")
			ln.text:SetJustifyH("LEFT")
			row._lines[i] = ln
		end
		h = h + (i == 1 and 3 or 2)
		ln.dash:ClearAllPoints()
		ln.dash:SetPoint("TOPLEFT", row, "TOPLEFT", 31, -h)
		ln.dash:Show()
		ln.text:ClearAllPoints()
		ln.text:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -h)
		ln.text:SetWidth(width - 40 - 8)
		ln.text:SetText(T(text))
		ln.text:Show()
		h = h + H.textHeight(ln.text, 12)
	end
	for i = #it.lines + 1, #row._lines do
		row._lines[i].dash:Hide()
		row._lines[i].text:Hide()
	end
	h = h + 6
	row:SetHeight(h)
	return h
end

-- Hides the rows a list no longer needs: used = how many of each kind it has, nil = none. With above only those that
-- stand higher than that in the list: a new list is drawn over the old one, whose rows below it stay until their turn
function H.hideListRows(used, above)
	for kind, pool in pairs({ zone = Pools.listRows, header = Pools.headerRows, quest = Pools.questRows, note = Pools.listNotes }) do
		for i = (used and used[kind] or 0) + 1, #pool do
			if not above or (pool[i]._top or 0) < above then pool[i]:Hide() end
		end
	end
	if not (used and used.divider) and not above and W.menu and W.menu._listDivider then W.menu._listDivider:Hide() end
end

-- The rows of another map or another tab go before the new list is worked out
function H.dropOldRows()
	local m = W.menu
	if not m then return end
	local wm = WorldMapFrame
	local list = tostring(wm and wm.GetMapID and wm:GetMapID()) .. "|" .. tostring(S.activeTab)
	if m._rowsOf == list then return end
	m._rowsOf, m._rowsDrawn = list, false
	H.hideListRows()
	m._emptyText:Hide()
end

-- A row of the Explore and Profs tabs, and a zone's row on a continent's map
local function acquireListRow(idx, parent)
	local row = Pools.listRows[idx]
	if row then
		row._icon:Show() -- a zone without a quest hides it
		return row
	end

	row = CreateFrame("Button", nil, parent)
	row:SetHeight(26)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	row._hl = H.makeRowGlow(row)
	row._hl:SetPoint("TOPLEFT", -2, 1)
	row._hl:SetPoint("BOTTOMRIGHT", 2, -1)
	row._hl:SetAlpha(0.55)

	local ico = row:CreateTexture(nil, "ARTWORK")
	ico:SetSize(15, 15)
	ico:SetPoint("TOPLEFT", 4, -5)
	row._icon = ico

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
		if not it then return end
		self._hl:Show()
		if it.kind == "point" then
			showHoverRegion(it.point)
		elseif it.kind == "profession" and GameTooltip then
			H.populateProfessionTooltip(self, "ANCHOR_NONE", it.prof, it.mapID, it.myProfs)
			H.placeRowTip(self)
		elseif it.kind == "zone" and GameTooltip then
			H.beginRowTip(self)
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
		if not self._pinned then self._hl:Hide() end
		hideHoverRegion()
		if GameTooltip then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function(self)
		local it = self._item
		if not it then return end
		if it.kind == "point" then
			Core.setWaypoint(it.mapID, it.point.nx, it.point.ny, it.point.areaName, it.point.key)
		elseif it.kind == "profession" and it.prof then
			Core.setWaypoint(it.mapID, it.prof[1], it.prof[2], it.prof[3], nil)
			Core.showMap(it.mapID)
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

-- The Quests tab is the list alone, right under the tabs, like the game's own; the other tabs and a quest's page have the
-- zone's name and a row of buttons above
function H.layoutSubArea(listOnly)
	local m = W.menu
	if not m or not m._well then return end
	m._hdr:SetShown(not listOnly)
	m._subHost:SetShown(not listOnly)
	m._subDivider:SetShown(not listOnly)
	m._scroll:ClearAllPoints()
	m._scroll:SetPoint("TOPLEFT", m._well, "TOPLEFT", 6, listOnly and -34 or -99)
	m._scroll:SetPoint("BOTTOMRIGHT", m._well, "BOTTOMRIGHT", -6, 6)
end

-- Lights the open tab. The Dungeons tab is lit while Dungeon Book Forever's window is open, or the card about it
function H.styleTabs(bookOpen)
	local tabs = W.menu and W.menu._tabs
	if not tabs then return end
	if bookOpen == nil then
		local dbf = Core.getDungeonBookAPI()
		bookOpen = dbf ~= nil and type(dbf.isShown) == "function" and dbf.isShown() == true
	end
	for key, b in pairs(tabs) do
		local on = key == (S.activeTab or "quests") and not S.dungeonCard
		if key == "dungeons" then on = bookOpen or S.dungeonCard end
		styleNativeTextTab(b, on, C_TITLE)
	end
end

-- later: the next refresh fills the tab, not this call. The map is being opened then, and the game allows an addon only so
-- much time in one go
local function setActiveTab(tabKey, dungeonCard, later)
	S.contBatchGen = (S.contBatchGen or 0) + 1
	if H.closeQuestContextMenu then H.closeQuestContextMenu() end
	if tabKey ~= "quests" and tabKey ~= "explore" and tabKey ~= "professions" and tabKey ~= "settings" then
		tabKey = Core.hasQuestTracker() and "quests" or "explore"
	end
	S.activeTab = tabKey
	S.dungeonCard = dungeonCard == true
	S.detailQuest = nil
	S.detailHistory = nil
	if not W.menu then return end
	H.styleTabs()
	if W.menu._subBars then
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
	if tabKey ~= "quests" and W.menu._dungeonCompanionCard then
		W.menu._dungeonCompanionCard:Hide()
	end
	if W.menu._scroll and W.menu._scroll.SetVerticalScroll then
		W.menu._scroll:SetVerticalScroll(0)
	end
	setSearchPlaceholder(tabKey)
	hideHoverRegion()
	if later then
		H.dropOldRows()
		UI.scheduleRefresh()
	else
		updateMenuContent()
	end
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

-- What the game writes behind a quest's name
function H.questTag(kind)
	if kind == "elite" then return L("(Elit)", "(Elite)") end
	if kind == "dungeon" then return L("(Zindan)", "(Dungeon)") end
	if kind == "raid" then return L("(Baskın)", "(Raid)") end
	return kind == "pvp" and "(PvP)" or ""
end

-- A quest for the list: its name with the level, the game's tag and the lines under it. Those are what is left to do for a
-- quest of the log, and for one not taken yet the dungeon it is about or the quest that comes first.
-- opts: name and level as the game's log has them, away = nothing to do on the map shown, ownDungeon = the list is of one
-- dungeon, whose name says nothing then
function H.buildQuestListItem(q, mapID, opts)
	local inLog = q.status == "active"
	local name = opts.name or q.name
	local level = (opts.level and opts.level > 0) and opts.level or q.level or 0
	local isDone = inLog and Core.isQuestComplete(q.id)
	local kind = (inLog and Core.getQuestKind(q.id)) or (q.raid and "raid") or (q.dungeon and "dungeon") or (q.elite and "elite")
	local lines = {}
	if isDone then
		lines[1] = Core.getQuestCompletionText(q.id) or L("Teslim edilmeye hazır", "Ready for turn-in")
	elseif inLog then
		for _, o in ipairs(Core.getQuestObjectives(q.id) or {}) do
			if not o.done then lines[#lines + 1] = o.text end
		end
	elseif q.status == "locked" then
		lines[1] = q.preHintName and (L("Ön görev: ", "Requires: ")
				.. ((q.preHintLvl or 0) > 0 and ("[" .. q.preHintLvl .. "] ") or "") .. q.preHintName)
			or L("Önce başka bir görev gerekiyor", "Another quest comes first")
	elseif q.dungeon and not opts.ownDungeon then
		lines[1] = q.dungeon
	end
	local plain = (level > 0 and ("[" .. level .. ((q.elite or kind == "elite") and "+" or "") .. "] ") or "") .. name
	local r, g, b, isGray = H.getQuestDifficultyColor(level)
	return {
		kind = "quest",
		mapID = mapID,
		quest = q,
		inLog = inLog,
		away = opts.away == true,
		display = T(plain),
		plainName = plain,
		lines = lines,
		right = q.specialCatName and not inLog and ("(" .. q.specialCatName .. ")") or H.questTag(kind),
		complete = isDone,
		timerQid = inLog and Core.getQuestTimeLeft(q.id) and q.id or nil,
		diffR = r, diffG = g, diffB = b,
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

-- ---------------------------------------------------------------------------------------------
-- Quest giver helpers & Dungeon Book Forever companion recommendation card

-- The name of a giver; handles inside-dungeon NPCs and item drop mobs/objects/vendors cleanly
function H.giverName(loc)
	if not loc or not loc.giverName then return "" end
	local inside = loc.inside and L(" (zindanın içinde)", " (inside the dungeon)") or ""
	if loc.starterItem then
		local prefix = loc.giverKind == "ItemVendor" and L("Satıcı: ", "Vendor: ")
			or loc.giverKind == "ItemObject" and L("Nesne: ", "Object: ")
			or L("Düşüren: ", "Drop: ")
		return prefix .. loc.giverName .. inside
	end
	return loc.giverName .. inside
end

-- The continent of the map shown; nil on the world map
function H.getShownContinent()
	return Core.getContinentOf(WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID())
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

-- Native Blizzard-styled companion recommendation card shown under the Dungeons tab
-- when the standalone Dungeon Book Forever addon is not installed.
function H.ensureDungeonCompanionCard(m)
	if m._dungeonCompanionCard then return m._dungeonCompanionCard end
	local card = CreateFrame("Frame", nil, m._listHolder, BD)
	card:SetPoint("TOPLEFT", m._listHolder, "TOPLEFT", 2, -6)
	card:SetPoint("TOPRIGHT", m._listHolder, "TOPRIGHT", -2, -6)
	if card.SetBackdrop then
		card:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		card:SetBackdropColor(0.08, 0.06, 0.05, 0.94)
		H.themeColor(card, "SetBackdropBorderColor", "windows", 0.62, 0.48, 0.26, 0.95)
	end

	local ico = card:CreateTexture(nil, "ARTWORK")
	ico:SetSize(32, 32)
	ico:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
	ico:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
	if ico.SetTexCoord then ico:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	card._icon = ico

	local title = makeText(card, 13, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	title:SetPoint("TOPLEFT", ico, "TOPRIGHT", 10, -1)
	title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -13)
	title:SetJustifyH("LEFT")
	card._title = title

	local sub = makeText(card, 10, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	sub:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -29)
	sub:SetJustifyH("LEFT")
	card._sub = sub

	makeQuestLogDivider(card, -52)

	local body = makeText(card, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	body:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -60)
	body:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -60)
	body:SetJustifyH("LEFT")
	if body.SetWordWrap then body:SetWordWrap(true) end
	card._body = body

	local hint = makeText(card, 10, FONT, 0.72, 0.84, 0.96)
	hint:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
	hint:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
	hint:SetJustifyH("LEFT")
	if hint.SetWordWrap then hint:SetWordWrap(true) end
	card._hint = hint

	local backBtn = makeCamelotButton(card, 152, 22, L("Görevlere Dön", "Back to Quests"), function()
		S.dungeonCard = false
		if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
		updateMenuContent()
	end)
	backBtn:SetPoint("TOP", hint, "BOTTOM", 0, -14)
	card._backBtn = backBtn

	card:Hide()
	m._dungeonCompanionCard = card
	return card
end

function H.showDungeonCompanionCard(m)
	local card = H.ensureDungeonCompanionCard(m)
	card._title:SetText(T(L("Dungeon Book Forever", "Dungeon Book Forever")))
	card._sub:SetText(T(L("Bağımsız Zindan Rehberi Eklentisi", "Standalone Dungeon Guide Addon")))
	card._body:SetText(T(L(
		"Zindan Kitabı artık bağımsız bir eklenti olarak sunuluyor:\n\n- 37 zindan ve baskın için görsel kart galerisi\n- Boss ganimetleri, önemli trash eşyaları ve eşya ipuçları\n- Görev zincirleri, giriş anahtarları ve rota turu\n- Ekrana sabitlenen kompakt takip penceresi",
		"The Dungeon Book is now a standalone companion addon:\n\n- Visual card gallery for 37 dungeons & raids\n- Boss loot, notable trash drops & item tooltips\n- Full quest chains, keys, attunements & pickup tour\n- Floating compact tracker synced with our 3D arrow"
	)))
	card._hint:SetText(T(L(
		"CurseForge veya GitHub üzerinden 'Dungeon Book Forever' eklentisini kurduğunda buradaki Zindan sekmesi ve /dbf komutu onu doğrudan açar.",
		"Install 'Dungeon Book Forever' from CurseForge or GitHub; this Dungeons tab and /dbf will then open it directly."
	)))
	setCamelotButtonText(card._backBtn, L("Görevlere Dön", "Back to Quests"))

	local bodyH = (card._body.GetStringHeight and num(card._body:GetStringHeight())) or 116
	local hintH = (card._hint.GetStringHeight and num(card._hint:GetStringHeight())) or 34
	local cardH = math.max(210, math.ceil(60 + bodyH + 10 + hintH + 14 + 22 + 16))
	card:SetHeight(cardH)
	card:Show()
	m._listHolder:SetHeight(cardH + 12)
	m._scrollChild:SetHeight(math.max(10, cardH + 16))
	m._syncScrollBar()
end

-- ---------------------------------------------------------------------------------------------
-- The Quests tab: the game's own Quest Log list, with only the bars added that the game does not have: the quests to pick
-- up on the map shown, the ones that need another quest first, and on a continent's map its zones

function H.questMatches(q, name, query)
	if query == "" then return true end
	for _, text in ipairs({
		name or q.name or "", q.preHintName or "", q.dungeon or "", q.fromZone or "",
		q.specialCatName or "", q.specialCatEn or "", q.level and tostring(q.level) or "",
	}) do
		if text:lower():find(query, 1, true) then return true end
	end
	return false
end

-- The quests of a map, sorted out: here = those of the log with something to do on it, avail and later = those to pick up
-- (later: another quest comes first), low = how many low-level ones the setting hides. records holds what is known about
-- the log's quests, by their number
function H.sortMapQuests(mapID, qSum)
	local out = { here = {}, hereList = {}, records = {}, avail = {}, later = {}, low = 0 }
	local hideLow = ns.db and ns.db.hideLowLevelQuests == true
	local pLvl, greenRange = Core.getPlayerLevel(), H.getQuestGreenRange()
	local seen = {}
	local function add(q, onMap)
		if seen[q.id] then return end
		seen[q.id] = true
		if q.status == "active" then
			if not Core.isQuestInLog(q.id) then return end
			out.records[q.id] = q
			if onMap then
				out.here[q.id] = true
				out.hereList[#out.hereList + 1] = q
			end
		elseif hideLow and Explore.isLowLevelQuest(q.level, pLvl, greenRange) then
			out.low = out.low + 1
		else
			local list = q.status == "available" and out.avail or out.later
			list[#list + 1] = q
		end
	end
	for _, q in ipairs(qSum and qSum.missing or {}) do add(q, true) end
	for _, g in ipairs(Core.getSpecialQuestGroups(mapID)) do
		for _, q in ipairs(g.quests) do add(q, q.onMap) end
	end
	-- The zone's own quests by level, then each dungeon's
	local function byLevel(a, b)
		local da, db = a.dungeon or "", b.dungeon or ""
		if da ~= db then return da < db end
		if a.level ~= b.level then return a.level < b.level end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end
	table.sort(out.avail, byLevel)
	table.sort(out.later, byLevel)
	return out
end

-- A search opens every bar. Else as the player left it, else open when there is something to do (auto)
function H.isSectionOpen(key, auto, query)
	if query ~= "" then return true end
	if S.catExpanded[key] ~= nil then return S.catExpanded[key] end
	local saved = ns.db and ns.db.questFolds and ns.db.questFolds[key]
	if saved ~= nil then return saved end
	return auto == true
end

-- The zones of a continent with how many of their quests are done, by name; the ones with a quest of the log get its "?".
-- Counting them all at once would stop the game for a moment: the rest follows frame by frame
function H.buildZoneItems(mapID, query)
	local cz = Explore.getContinentZones(mapID, ns.isForever)
	if not cz then return {} end
	local activeByZone = Core.getActiveQuestsByZone()
	local zones, inList = {}, {}
	for i = 1, #cz do
		zones[i] = cz[i][1]
		inList[zones[i]] = true
	end
	for zid, az in pairs(activeByZone) do
		if not inList[zid] and (az.outdoorCount or 0) > 0 and Core.getContinentOf(zid) == mapID then
			zones[#zones + 1] = zid
		end
	end
	-- Those with a quest of the log are counted first
	local function active(zid) return activeByZone[zid] and activeByZone[zid].outdoorCount or 0 end
	table.sort(zones, function(a, b)
		local aAct, bAct = active(a) > 0, active(b) > 0
		if aAct ~= bAct then return aAct end
		return a < b
	end)

	local profFn = _G.debugprofilestop
	local t0 = type(profFn) == "function" and profFn() or nil
	local computed, pending = 0, false
	local items = {}
	for _, zid in ipairs(zones) do
		local name = Core.getMapName(zid)
		if query == "" or name:lower():find(query, 1, true) then
			local zq, hit = Core.peekZoneQuestCounts(zid)
			if not hit then
				-- At least one each time, so that the list always gets there
				if computed == 0 or computed < 6 and (not t0 or profFn() - t0 < 3.5) then
					zq, hit = Core.getZoneQuestCounts(zid), true
					computed = computed + 1
				else
					pending = true
				end
			end
			local az = activeByZone[zid]
			items[#items + 1] = {
				kind = "zone",
				zoneID = zid,
				plainName = name,
				right = not hit and "..." or (zq and zq.total > 0) and string.format("%d/%d", zq.completed, zq.total) or "",
				questCounts = hit and zq or nil,
				allDone = hit and zq and zq.total > 0 and zq.remaining == 0 or false,
				activeCount = math.max(active(zid), hit and zq and zq.zoneLogActive or 0),
				completeCount = az and az.outdoorComplete or (hit and zq and zq.zoneLogComplete) or 0,
				activeQuests = az and az.outdoorQuests or nil,
			}
		end
	end
	table.sort(items, function(a, b)
		if a.plainName ~= b.plainName then return a.plainName < b.plainName end
		return a.zoneID < b.zoneID
	end)
	if pending and C_Timer and C_Timer.After then
		local gen = (S.contBatchGen or 0) + 1
		S.contBatchGen = gen
		C_Timer.After(0.01, function()
			if S.contBatchGen ~= gen then return end
			if not W.menu or not W.menu:IsShown() or S.activeTab ~= "quests" then return end
			if WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() ~= mapID then return end
			H.refreshPanel()
		end)
	end
	return items
end

-- The list for the map shown: { kind = "header" | "quest" | "zone" | "note" | "divider" }, top to bottom. The second value is
-- true when the search leaves out the quest the list should scroll to
function H.buildQuestItems(mapID, qSum, query)
	local items = {}
	local isCont = not qSum and mapID and ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[mapID] and true or false
	local map = H.sortMapQuests(mapID, qSum)
	local inst = qSum and qSum.isInstance and qSum.instanceName or nil
	local mapName = inst or (mapID and Core.getMapName(mapID)) or ""
	local itemMap = qSum and qSum.entranceMapID or mapID
	local focusedId = Core.getFocusedQuestID()
	local targetId, targetFound, targetShown = S.pendingScrollQuestId, false, false

	-- The log's quests under their headers. One this map knows but the log does not list goes under the map's name (Classic
	-- Era keeps back the quests of a header folded in the game's own log)
	local log, byTitle, placed = {}, {}, {}
	local function logSection(title)
		local sec = byTitle[title]
		if not sec then
			sec = { key = "log:" .. title, title = title, quests = {} }
			byTitle[title] = sec
			log[#log + 1] = sec
		end
		return sec
	end
	for _, h in ipairs(Core.getQuestLogHeaders()) do
		local sec = logSection(h.title or L("Diğer Görevler", "Other Quests"))
		sec.folded = h.folded
		for _, e in ipairs(h.quests) do
			placed[e.id] = true
			sec.quests[#sec.quests + 1] = e
		end
	end
	for _, q in ipairs(map.hereList) do
		if not placed[q.id] then
			local sec = logSection(mapName)
			sec.folded = false
			sec.quests[#sec.quests + 1] = q
		end
	end

	local function addHeader(sec)
		local open = H.isSectionOpen(sec.key, sec.auto, query)
		items[#items + 1] = {
			kind = "header", key = sec.key, title = sec.title, expanded = open, lit = sec.lit, searching = query ~= "",
			quests = sec.quests, progress = sec.progress, hiddenLow = sec.hiddenLow,
		}
		return open
	end

	local anyHere, targetSec = false, nil
	for _, sec in ipairs(log) do
		sec.shown = {}
		local titleHit = query ~= "" and sec.title:lower():find(query, 1, true) ~= nil
		for _, e in ipairs(sec.quests) do
			if map.here[e.id] then sec.lit, sec.auto, anyHere = true, true, true end
			if e.id == focusedId or e.id == S.trackerSelectedQuestId then sec.auto = true end
			local match = titleHit or H.questMatches(map.records[e.id] or e, e.name, query)
			if match then sec.shown[#sec.shown + 1] = e end
			if e.id == targetId then
				targetFound, targetShown, targetSec = true, match, sec
			end
		end
		sec.note = sec.folded and (query == "" or titleHit)
	end
	-- The header of the quest to scroll to opens, also when the player folded it
	if targetSec then S.catExpanded[targetSec.key] = not targetSec.auto or nil end
	local function addLogSection(sec)
		if #sec.shown == 0 and not sec.note then return end
		if not addHeader(sec) then return end
		if sec.note then
			items[#items + 1] = { kind = "note", text = L("Bu başlık oyunun kendi günlüğünde kapalı: görevlerini görmek için orada aç.",
				"This header is folded in the game's own log: unfold it there to see its quests.") }
		end
		for _, e in ipairs(sec.shown) do
			Core.breathe()
			local rec = map.records[e.id] or Core.getLogQuestRecord(e.id, e.name, e.level)
			items[#items + 1] = H.buildQuestListItem(rec, itemMap, {
				name = e.name, level = e.level, away = sec.lit and not map.here[e.id],
			})
		end
	end

	for _, sec in ipairs(log) do
		if sec.lit then addLogSection(sec) end
	end

	local function addPickups(key, title, instTitle, list, auto)
		local shown = {}
		for _, q in ipairs(list) do
			local match = H.questMatches(q, nil, query)
			if match then shown[#shown + 1] = q end
			if q.id == targetId then
				targetFound, targetShown = true, match
				S.catExpanded[key] = true
			end
		end
		if #shown == 0 then return end
		local open = addHeader({
			key = key,
			title = inst and string.format(instTitle, inst, #shown) or string.format(title, #shown),
			lit = key == "available",
			auto = auto,
			progress = qSum and qSum.total and qSum.total > 0 and not qSum.fromLogOnly and string.format(
				L("%s: %d/%d görev tamam (%%%d)", "%s: %d/%d quests done (%d%%)"), mapName, qSum.completed, qSum.total, qSum.percent) or nil,
			hiddenLow = map.low,
		})
		if not open then return end
		for _, q in ipairs(shown) do
			Core.breathe()
			items[#items + 1] = H.buildQuestListItem(q, itemMap, { ownDungeon = inst ~= nil })
		end
	end
	addPickups("available", L("Alınabilir Görevler (%d)", "Available Quests (%d)"), L("Alınabilir: %s (%d)", "Available: %s (%d)"),
		map.avail, not anyHere)
	addPickups("later", L("Henüz Alınamayanlar (%d)", "Not Yet Available (%d)"), L("Henüz Alınamayan: %s (%d)", "Not Yet: %s (%d)"),
		map.later, false)

	local top = #items
	for _, sec in ipairs(log) do
		if not sec.lit then addLogSection(sec) end
	end
	if top > 0 and #items > top then table.insert(items, top + 1, { kind = "divider" }) end

	if isCont and Explore.getContinentZones(mapID, ns.isForever) then
		local sec = { key = "zones", title = string.format(L("%s Bölgeleri", "Zones of %s"), mapName), auto = #log == 0 }
		local zones = H.isSectionOpen(sec.key, sec.auto, query) and H.buildZoneItems(mapID, query) or nil
		if not zones or #zones > 0 then
			if #items > 0 then items[#items + 1] = { kind = "divider" } end
			addHeader(sec)
			for _, z in ipairs(zones or {}) do items[#items + 1] = z end
		end
	end
	return items, targetFound and not targetShown, map.low
end

-- The space above a row, by the row before it: the game's own
H.LIST_GAPS = {
	header = { header = 6, quest = 2, zone = 2, note = 4, divider = 5 },
	quest = { header = 4, quest = -3, divider = 3 },
	zone = { header = 6, zone = 0, divider = 5 },
	note = { header = 6, quest = 2, divider = 5 },
	divider = { header = 5 },
}

function H.fillZoneRow(row, it)
	row._item = it
	row._pinned = false
	row._hl:Hide()
	row._sub:Hide()
	local hasQuest = it.activeCount > 0
	row._icon:SetShown(hasQuest)
	if hasQuest then
		row._icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
		if row._icon.SetTexCoord then row._icon:SetTexCoord(0, 1, 0, 1) end
		if row._icon.SetDesaturated then row._icon:SetDesaturated(it.completeCount == 0) end
		row._icon:SetVertexColor(1, 1, 1, 1)
	end
	row._name:SetText(T(it.plainName))
	row._right:SetText(it.right)
	H.fitRightTag(row)
	local c = it.allDone and { 0.5, 0.5, 0.5 } or C_PARCH
	row._name:SetTextColor(c[1], c[2], c[3])
	row._right:SetTextColor(c[1], c[2], c[3])
	row:SetHeight(23)
	return 23
end

function H.drawQuestItems(items)
	local m = W.menu
	local holder = m._listHolder
	local width = num(m._scrollChild:GetWidth()) or 0
	if width < 200 or width > 600 then width = 288 end
	local used = { header = 0, quest = 0, zone = 0, note = 0 }
	local y, prev = 4, nil
	local targetTop, targetH = nil, nil
	-- Most lists are drawn at a stroke when a whole slice is there for it
	Core.breathe(H.PANEL_SLICE / 2)
	m._emptyText:Hide()
	m._rowsDrawn = true
	for _, it in ipairs(items) do
		if Core.isSliceOver() then
			H.hideListRows(used, y)
			Core.breathe()
		end
		if prev then y = y + (H.LIST_GAPS[prev][it.kind] or 4) end
		prev = it.kind
		if it.kind == "divider" then
			if not m._listDivider then m._listDivider = makeQuestLogDivider(holder, 0) end
			m._listDivider:ClearAllPoints()
			m._listDivider:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, -y)
			m._listDivider:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -4, -y)
			m._listDivider:Show()
			used.divider = true
			y = y + 4
		elseif it.kind == "note" then
			used.note = used.note + 1
			local fs = Pools.listNotes[used.note]
			if not fs then
				fs = makeText(holder, 12, FONT, 0.5, 0.5, 0.5)
				fs:SetJustifyH("LEFT")
				Pools.listNotes[used.note] = fs
			end
			fs:ClearAllPoints()
			fs:SetPoint("TOPLEFT", holder, "TOPLEFT", 12, -y)
			fs:SetWidth(width - 24)
			fs:SetText(T(it.text))
			fs:Show()
			fs._top = y
			y = y + H.textHeight(fs, 12)
		else
			used[it.kind] = used[it.kind] + 1
			local row, h
			if it.kind == "header" then
				row = H.acquireHeaderRow(used.header, holder)
				h = H.fillHeaderRow(row, it, width)
			elseif it.kind == "quest" then
				row = H.acquireQuestRow(used.quest, holder)
				h = H.fillQuestRow(row, it, width)
				if it.quest.id == S.pendingScrollQuestId then targetTop, targetH = y, h end
			else
				row = acquireListRow(used.zone, holder)
				h = H.fillZoneRow(row, it)
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -y)
			row:Show()
			row._top = y
			y = y + h
		end
	end
	H.hideListRows(used)

	local contentH = math.max(10, y + 8)
	m._scrollChild:SetHeight(contentH)
	m._syncScrollBar()

	-- The quest focused or picked in Questie's tracker comes into view, once: the player's own scrolling stays
	if targetTop and m._scroll and m._scroll.SetVerticalScroll then
		local viewH = (m._scroll.GetHeight and num(m._scroll:GetHeight())) or 300
		if viewH <= 20 then viewH = 300 end
		local want = targetTop - math.floor(math.max(0, (viewH - targetH) * 0.35))
		m._scroll:SetVerticalScroll(math.max(0, math.min(math.max(0, contentH - viewH), want)))
		m._syncScrollBar()
		S.pendingScrollQuestId = nil
	end
end

local function refreshQuestsList(mapID, qSum)
	local m = W.menu
	if not m then return end
	if S.dungeonCard and Core.getDungeonBookAPI() then S.dungeonCard = false end
	H.styleTabs()
	if S.dungeonCard then
		H.hideListRows()
		m._rowsDrawn = true
		m._emptyText:Hide()
		H.showDungeonCompanionCard(m)
		return
	end
	if m._dungeonCompanionCard then m._dungeonCompanionCard:Hide() end

	local query = (S.searchQuery or ""):lower():match("^%s*(.-)%s*$")
	local items, targetLost, hiddenLow = H.buildQuestItems(mapID, qSum, query)
	if targetLost then
		H.clearSearchBoxSilently()
		query = ""
		items, targetLost, hiddenLow = H.buildQuestItems(mapID, qSum, query)
	end
	H.drawQuestItems(items)

	m._emptyText:SetShown(#items == 0)
	if #items > 0 then return end
	local msg
	if query ~= "" then
		msg = L("Aramaya uygun görev bulunamadı.", "No quests match your search.")
	elseif not Core.hasQuestTracker() then
		msg = L("Görev günlüğün boş. Bölgelerde alınabilecek görevleri görmek için Questie gerekli.",
			"Your Quest Log is empty. To see the quests to pick up in a zone, install Questie.")
	elseif hiddenLow > 0 then
		msg = L("Buradaki görevlerin tümü düşük seviyeli (gizli).", "All quests here are low-level (hidden).")
	elseif qSum and qSum.remaining == 0 then
		msg = qSum.isInstance and L("Bu zindandaki tüm görevler tamamlandı!", "All doable quests in this dungeon completed!")
			or L("Bu bölgedeki tüm görevler tamamlandı!", "All doable quests in this zone completed!")
	else
		msg = L("Görev günlüğün boş, burada alınacak görev de yok.", "Your Quest Log is empty, and there is nothing to pick up here.")
	end
	m._emptyText:SetText(T(msg))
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
				Core.breathe()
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

	local holder = m._listHolder
	local y = -2
	m._emptyText:Hide()
	m._rowsDrawn = true
	for i = 1, #items do
		Core.breathe()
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
	H.hideListRows({ zone = #items })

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
				Core.breathe()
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

	local holder = m._listHolder
	local y = -2
	local totalH = 4
	m._emptyText:Hide()
	m._rowsDrawn = true
	for i = 1, #items do
		Core.breathe()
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
	H.hideListRows({ zone = #items })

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
	-- A quest the player has leads to what it asks for, or to who takes it back
	local inLog = Core.isQuestInLog(dq.id)
	local goLoc, goLabel = navLoc, navLabel
	if inLog then
		goLoc = Core.resolveActiveQuestNavTarget(dq.id, dq.mapID)
		goLabel = goLoc and goLoc.label or qName
	end
	d._navLoc = goLoc
	d._navLabel = goLabel
	-- The mark on the map (H.getDetailGiver): not for a quest in the log, whose place is its target
	d._navQuest, d._navFor = nil, nil
	if inLog then
		d._navQuest = nil
	elseif navLoc and navLoc == (det.chainRoot and det.chainRoot.loc) then
		if not Core.isQuestInLog(det.chainRoot.id) then d._navQuest, d._navFor = det.chainRoot, qName end
	elseif navLoc then
		d._navQuest = { id = dq.id, name = qName, level = qLvl }
	end

	local navBtn = m._subBars and m._subBars.detail and m._subBars.detail._navBtn
	if navBtn then
		if goLoc then
			setCamelotButtonText(navBtn, isLocked and L("Zincir Başına Git", "Guide to Starter") or L("Navigasyon Başlat", "Start Navigation"))
			navBtn:SetAlpha(1.0)
		else
			setCamelotButtonText(navBtn, L("Sabit Konum Yok", "No Static Coord"))
			navBtn:SetAlpha(0.55)
		end
	end

	-- The quest's own words; for one the player has, what it asks for is said as in the game's Quest Log
	local goal, story = nil, nil
	if inLog then goal, story = Core.getQuestLogText(dq.id) end
	if not goal and det and det.objectivesText and #det.objectivesText > 0 then
		goal = table.concat(det.objectivesText, "\n")
	end
	local translated = H.translateDetail(d, dq.id, {
		title = qName ~= ("Quest #" .. tostring(dq.id)) and qName or nil, objective = goal, description = story,
	})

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
	elseif inLog then
		d._icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(isGray == true) end
		d._icon:SetVertexColor(isGray and 0.72 or 1, isGray and 0.72 or 1, isGray and 0.72 or 1, 1)
	else
		d._icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		if d._icon.SetDesaturated then d._icon:SetDesaturated(isGray == true) end
		d._icon:SetVertexColor(isGray and 0.68 or 1, isGray and 0.68 or 1, isGray and 0.68 or 1, 1)
	end
	H.fitTranslationFont(d._title, 13, translated.title)
	d._title:SetText(T(translated.title or qName))
	d._title:SetTextColor(qr, qg, qb)

	-- Under the title: how the quest stands for this character
	local statusStr = (det and det.done) and ("|cff47e66b" .. T(L("Bu görevi tamamladın", "You have done this quest")) .. "|r")
		or inLog and ("|cff6ec6ff" .. T(L("Bu görev sende", "You are on this quest")) .. "|r")
		or isLocked and ("|cffff9d47" .. T(L("Önce başka görevler gerekiyor", "Other quests come first")) .. "|r")
		or ("|cff47e66b" .. T(L("Bu görevi alabilirsin", "You can take this quest")) .. "|r")
	d._meta:SetText(statusStr)

	-- A title of two lines moves what is under it down
	local titleH = num(d._title:GetStringHeight()) or 0
	local top = titleH > 18 and math.ceil(titleH) - 13 or 0
	local langBtn = d._langBtn and d._langBtn:IsShown() and d._langBtn or nil
	d._meta:ClearAllPoints()
	d._meta:SetPoint("TOPLEFT", 4, -26 - top)
	d._meta:SetPoint("TOPRIGHT", langBtn and -6 - (num(langBtn:GetWidth()) or 40) or -4, -26 - top)
	if langBtn then
		langBtn:ClearAllPoints()
		langBtn:SetPoint("TOPRIGHT", d, "TOPRIGHT", -2, -22 - top)
	end
	d._topLine:ClearAllPoints()
	d._topLine:SetPoint("TOPLEFT", d, "TOPLEFT", 4, -42 - top)
	d._topLine:SetPoint("TOPRIGHT", d, "TOPRIGHT", -4, -42 - top)

	local y = -48 - top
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
	-- A section's title in gold, with the game's divider after it
	local function placeHeader(fs, text)
		placeBlock(fs, text, C_TITLE[1], C_TITLE[2], C_TITLE[3], 5)
		if fs._line then
			fs._line:ClearAllPoints()
			fs._line:SetPoint("LEFT", fs, "LEFT", (num(fs.GetStringWidth and fs:GetStringWidth()) or 0) + 8, 0)
			fs._line:SetPoint("RIGHT", d, "RIGHT", -4, 0)
			fs._line:Show()
		end
	end
	local function hideHeader(fs)
		fs:Hide()
		if fs._line then fs._line:Hide() end
	end
	local function placeText(loc)
		local dNote = ""
		local px, py = Core.getPlayerPosOnMap(loc.mapID)
		if px and py then
			local ww, wh = Core.getMapWorldSize(loc.mapID)
			local yd = Explore.estimateYards(px, py, loc.nx, loc.ny, ww, wh)
			if yd then
				dNote = "  |cff9de89d(~" .. (Explore.formatDistance(yd, ns.isTr()) or (tostring(yd) .. " yd")) .. ")|r"
			end
		end
		return T(Core.getMapName(loc.mapID) .. "  " .. Explore.formatCoords(loc.nx, loc.ny)
			.. (loc.inside and L(" (zindanın içinde)", " (inside the dungeon)") or "")) .. dNote
	end

	-- What the quest asks; for one the player has, with how far it is
	local asks = goal and { translated.objective or goal } or {}
	for _, o in ipairs(inLog and Core.getQuestObjectives(dq.id) or {}) do
		asks[#asks + 1] = (o.done and rgbHex(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3]) or "|cffffffff") .. "- " .. o.text .. "|r"
	end
	if #asks > 0 then
		H.fitTranslationFont(d._descText, 11, translated.objective)
		placeBlock(d._descText, table.concat(asks, "\n"), C_PARCH[1], C_PARCH[2], C_PARCH[3], 10)
	else
		d._descText:Hide()
	end

	-- Where: who gives the quest and who takes it back, each on a card with their face
	for _, c in ipairs(d._cards) do c:Hide() end
	local cards = {}
	local sameAsStart = false
	if det and det.startLoc and det.finishLoc then
		local sl, fl = det.startLoc, det.finishLoc
		sameAsStart = sl.giverName == fl.giverName and sl.mapID == fl.mapID
			and math.abs((sl.nx or 0) - fl.nx) < 0.01 and math.abs((sl.ny or 0) - fl.ny) < 0.01
	end
	if isLocked and det and det.chainRoot and det.chainRoot.loc then
		local rl = det.chainRoot.loc
		local stepInfo = (det.chainRoot.stepNo and det.chainRoot.stepTotal and det.chainRoot.stepTotal > 1)
			and string.format(L(" (Adım %d/%d)", " (Step %d/%d)"), det.chainRoot.stepNo, det.chainRoot.stepTotal) or ""
		cards[#cards + 1] = {
			loc = rl, label = navLabel, starter = true,
			role = rl.starterItem and string.format(L("%s düşürür, zincir onunla başlar", "Drops %s, which starts the chain"), rl.starterItem)
				or (L("Zincirin başını verir: ", "Gives the chain's first quest: ") .. (det.chainRoot.name or "") .. stepInfo),
		}
	elseif det and det.startLoc then
		local sl = det.startLoc
		cards[#cards + 1] = {
			loc = sl, label = navLabel, starter = true,
			role = sl.starterItem and string.format(L("%s düşürür, görev onunla başlar", "Drops %s, which starts this quest"), sl.starterItem)
				or sameAsStart and L("Görevi verir ve teslim alır", "Starts and ends this quest")
				or L("Görevi verir", "Starts this quest"),
		}
	elseif det and det.starterItem then
		cards[#cards + 1] = {
			name = det.starterItem, item = true, starter = true,
			role = L("Görev bu eşyayla başlar", "This quest starts from this item"),
			place = "|cff92887b" .. T(L("Haritada sabit drop koordinatı kayıtlı değil.", "No static drop coordinates recorded on map.")) .. "|r",
		}
	end
	d._finishLoc = nil
	if det and det.finishLoc and not sameAsStart then
		local fl = det.finishLoc
		d._finishLoc = fl
		d._finishLabel = L("Teslim: ", "Turn in: ") .. qName .. (fl.giverName and (" (" .. H.giverName(fl) .. ")") or "")
		cards[#cards + 1] = { loc = fl, label = d._finishLabel, role = L("Görevi teslim alır", "Ends this quest") }
	end
	placeHeader(d._locHeader, L("Nerede", "Where"))
	if #cards == 0 then
		placeBlock(d._locText, "|cff92887b" .. L("Haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "No static map starter (may start from an item/drop).") .. "|r", nil, nil, nil, 10)
	else
		d._locText:Hide()
		for i, info in ipairs(cards) do
			local c = H.getDetailCard(d, i)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", d, "TOPLEFT", 2, y)
			c:SetPoint("TOPRIGHT", d, "TOPRIGHT", -2, y)
			c:Show()
			y = y - H.fillDetailCard(c, info, placeText) - 4
		end
		y = y - 6
	end

	-- Clickable quest rows (what comes before, the chain): a click opens that quest here
	hidePool(d._chainRows)
	local rowN = 0
	local function placeRow(ci)
		rowN = rowN + 1
		local i = rowN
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
				hl:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
				hl:SetBlendMode("ADD")
				hl:SetVertexColor(1, 0.85, 0.42, 0.5)
			end
			hl:Hide()
			r._hl = hl
			local lbl = makeText(r, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
			lbl:SetPoint("LEFT", 4, 0)
			lbl:SetPoint("RIGHT", -56, 0)
			lbl:SetJustifyH("LEFT")
			if lbl.SetWordWrap then lbl:SetWordWrap(false) end
			r._lbl = lbl
			local tg = makeText(r, 10, FONT, C_MUTED[1], C_MUTED[2], C_MUTED[3])
			tg:SetPoint("RIGHT", -4, 0)
			tg:SetWidth(54)
			tg:SetJustifyH("RIGHT")
			r._tg = tg
			r:SetScript("OnEnter", function(self) if self._hl then self._hl:Show() end end)
			r:SetScript("OnLeave", function(self) if self._hl and not self._isCurrent then self._hl:Hide() end end)
			r:SetScript("OnClick", function(self)
				if not self._qid or self._isCurrent or Core.tryLinkQuestToChat(self._qid) then return end
				if Core.isQuestInLog(self._qid) then
					H.openLogQuest(self._qid, S.detailQuest and S.detailQuest.mapID, true)
				else
					openInPanelQuestDetail(self._qid, S.detailQuest and S.detailQuest.mapID, nil, true)
				end
			end)
			d._chainRows[i] = r
		end
		r._qid = ci.id
		r._isCurrent = ci.isCurrent == true
		if r._hl then r._hl:SetShown(ci.isCurrent == true) end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", d, "TOPLEFT", 2, y)
		r:SetPoint("TOPRIGHT", d, "TOPRIGHT", -2, y)
		local lp = (ci.level and ci.level > 0) and ("[" .. tostring(ci.level) .. "] ") or ""
		local cr, cg, cb = H.getQuestDifficultyColor(ci.level)
		r._lbl:SetText((ci.mark or "") .. T(ci.prefix or "") .. rgbHex(cr, cg, cb) .. T(lp .. (ci.name or ("#" .. tostring(ci.id)))) .. "|r" .. (ci.suffix or ""))
		r._lbl:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
		r._tg:SetText(T(ci.tag or ""))
		local tc = ci.tagColor or C_MUTED
		r._tg:SetTextColor(tc[1], tc[2], tc[3])
		r:Show()
		y = y - 23
	end

	-- Requirements: the quests before it and the level, each with the game's ready-check mark
	local MARK = {
		done = "|TInterface\\RaidFrame\\ReadyCheck-Ready:13:13|t ",
		active = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:13:13|t ",
		missing = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:13:13|t ",
	}
	local hasFull = det and det.fullChain and #det.fullChain > 1
	local reqItems = {}
	if not hasFull and det and det.preQuests then
		for _, pq in ipairs(det.preQuests) do
			local st = pq.done and "done" or (pq.active and "active" or "missing")
			reqItems[#reqItems + 1] = { id = pq.id, name = pq.name, level = pq.level, mark = MARK[st] }
		end
	end
	local lvlLine
	if reqLvl and reqLvl > 1 then
		local lvlOk = type(pLvl) == "number" and pLvl >= reqLvl
		lvlLine = (lvlOk and MARK.done or MARK.missing) .. string.format(L("Seviye %d", "Level %d"), reqLvl)
	end
	if #reqItems > 0 or lvlLine then
		placeHeader(d._reqHeader, (det.preMode == "any" and #reqItems > 1)
			and L("Gereksinimler (biri yeter)", "Requirements (any one)") or L("Gereksinimler", "Requirements"))
		for _, ci in ipairs(reqItems) do placeRow(ci) end
		if lvlLine then
			placeBlock(d._reqText, lvlLine, C_PARCH[1], C_PARCH[2], C_PARCH[3], 10)
		else
			d._reqText:Hide()
			y = y - 6
		end
	else
		hideHeader(d._reqHeader)
		d._reqText:Hide()
	end

	-- The chain it belongs to, in order; or the quests it leads to
	local chainItems, chainHdr = {}, nil
	if hasFull then
		for i = 1, #det.fullChain do
			local fc = det.fullChain[i]
			local tag, tc
			if fc.isCurrent then
				tag, tc = L("Bu Görev", "Current"), C_TITLE
			elseif fc.state == "done" then
				tag, tc = L("Tamam", "Done"), GREEN_RGB
			elseif fc.state == "active" then
				tag, tc = L("Aktif", "Active"), ACTIVE_RGB
			elseif fc.isStarter then
				tag, tc = L("> BAŞLA", "> START"), { 1.0, 0.85, 0.25 }
			elseif fc.state == "available" then
				tag, tc = L("Alınabilir", "Avail"), { 0.54, 0.88, 0.54 }
			elseif fc.state == "next" then
				tag, tc = L("Sonraki", "Next"), C_MUTED
			else
				tag, tc = L("Kilitli", "Locked"), { 0.78, 0.58, 0.44 }
			end
			chainItems[#chainItems + 1] = {
				id = fc.id, name = fc.name, level = fc.level,
				mark = fc.state == "done" and MARK.done or (fc.state == "active" and MARK.active or nil),
				suffix = (fc.loc and fc.loc.mapID) and (" |cff66c8ff(" .. T(Core.getMapName(fc.loc.mapID)) .. ")|r") or "",
				prefix = (fc.isCurrent and "> " or "") .. tostring(fc.stepNo) .. ". ",
				tag = tag, tagColor = tc, isCurrent = fc.isCurrent,
			}
		end
		chainHdr = string.format(L("Görev Zinciri (%d/%d tamam)", "Quest Chain (%d/%d done)"),
			det.chainDone or 0, det.chainTotal or #det.fullChain)
	elseif det and det.nextChain and #det.nextChain > 0 then
		for i = 1, math.min(#det.nextChain, 5) do
			local nq = det.nextChain[i]
			chainItems[#chainItems + 1] = { id = nq.id, name = nq.name, level = nq.level }
		end
		chainHdr = L("Ardından", "Leads to")
	end
	if #chainItems > 0 then
		placeHeader(d._chainHeader, chainHdr)
		for _, ci in ipairs(chainItems) do placeRow(ci) end
		y = y - 6
	else
		hideHeader(d._chainHeader)
	end

	-- Rewards, one to a line
	local rew = {}
	local function rewLine(label, value) rew[#rew + 1] = "|cffcbb998" .. T(label) .. "|r" .. value end
	if det and det.xp and det.xp > 0 then
		rewLine(L("Tecrübe: ", "Experience: "), "|cffffffff" .. H.bigNumber(det.xp) .. "|r")
	end
	if det and det.money and det.money > 0 then
		local mStr = Core.formatMoney(det.money, true)
		if mStr then rewLine(L("Para: ", "Money: "), mStr) end
	end
	if det and det.repText and det.repText ~= "" then
		rewLine(L("İtibar: ", "Reputation: "), "|cff7cb4ff" .. T(det.repText) .. "|r")
	end
	for _, item in ipairs(det and det.items or {}) do
		rewLine(item.isChoice and L("Seçmeli eşya: ", "Choice of: ") or L("Eşya: ", "Item: "), H.rewardItemText(item))
	end
	if #rew > 0 then
		placeHeader(d._rewHeader, L("Ödüller", "Rewards"))
		placeBlock(d._rewText, table.concat(rew, "\n"), 1, 1, 1, 10)
	else
		hideHeader(d._rewHeader)
		d._rewText:Hide()
	end

	-- Its story, from the game's Quest Log
	if story then
		placeHeader(d._storyHeader, L("Görev Metni", "Description"))
		H.fitTranslationFont(d._storyText, 11, translated.description)
		placeBlock(d._storyText, translated.description or story, C_PARCH[1], C_PARCH[2], C_PARCH[3], 10)
	else
		hideHeader(d._storyHeader)
		d._storyText:Hide()
	end

	-- About the quest
	local info = {}
	if qLvl and qLvl > 0 then
		info[#info + 1] = "|cffcbb998" .. T(L("Seviye: ", "Level: ")) .. "|r" .. rgbHex(qr, qg, qb) .. tostring(qLvl) .. "|r"
	end
	info[#info + 1] = "|cffcbb998" .. T(L("Görev No: ", "Quest ID: ")) .. "|r|cffffffff" .. tostring(dq.id) .. "|r"
	placeHeader(d._infoHeader, L("Görev Bilgisi", "Quest Information"))
	placeBlock(d._infoText, table.concat(info, "\n"), 1, 1, 1, 10)

	local totalH = math.max(120, math.abs(y) + 16)
	d:SetHeight(totalH)
	m._scrollChild:SetHeight(totalH)
	m._syncScrollBar()
	-- Faces follow the scrolling (see H.clipDetailPortraits); once more next frame, when the cards have their places
	if m._scroll and m._scroll.HookScript and not m._scroll._facesHooked then
		m._scroll._facesHooked = true
		m._scroll:HookScript("OnVerticalScroll", function() H.clipDetailPortraits() end)
	end
	H.clipDetailPortraits()
	if C_Timer and C_Timer.After then C_Timer.After(0, H.clipDetailPortraits) end
end

-- The page's own words (title, what it asks, story) in the player's language, from the addon TranslateForever. Its table
-- is looked up at each use, for it may load after this addon; an error over there leaves the page in the original.
function H.callTranslate(name, ...)
	local api = _G.TranslateForeverAPI
	local fn = type(api) == "table" and api[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end

-- texts: the original title, objective and description, those there are. Gives back the translations there are, by the
-- same names, and puts the language button on the page (none without TranslateForever or without a text).
function H.translateDetail(d, questId, texts)
	local api = _G.TranslateForeverAPI
	if type(api) == "table" and S.translateApi ~= api then
		S.translateApi = api
		H.callTranslate("OnQuestChange", H.onTranslationChange)
	end
	local found, state
	if next(texts) then found, state = H.callTranslate("Quest", questId, texts) end
	local out, shown = {}, false
	for role in pairs(texts) do
		local text = type(found) == "table" and found[role]
		if type(text) == "string" and text ~= "" then out[role], shown = text, true end
	end
	local b = d._langBtn
	if not state then
		if b then b:Hide() end
		return out
	end
	b = b or H.buildLanguageButton(d)
	b._quest, b._texts = questId, texts
	local tag = H.callTranslate("QuestTag")
	b._label:SetText(state == "waiting" and "[...]" or "[" .. (type(tag) == "string" and tag or "TR") .. "]")
	b._rgb = shown and { 1, 0.82, 0 } or { 0.37, 0.71, 0.84 }
	b._label:SetTextColor(b._rgb[1], b._rgb[2], b._rgb[3])
	b:SetWidth(math.max(40, (num(b._label:GetStringWidth()) or 0) + 10))
	b:Show()
	if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(b) then H.showLanguageTip(b) end
	return out
end

-- TranslateForever's language button, in its own look: a click translates the page or goes back to the original
function H.buildLanguageButton(d)
	local b = CreateFrame("Button", nil, d)
	b:SetSize(40, 18)
	b:SetFrameLevel((num(d:GetFrameLevel()) or 1) + 10)
	b._label = makeText(b, 13, FONT, 0.37, 0.71, 0.84)
	b._label:SetPoint("CENTER", 0, 0)
	b:SetScript("OnEnter", function(self)
		H.showLanguageTip(self)
		self._label:SetTextColor(1, 1, 1)
	end)
	b:SetScript("OnLeave", function(self)
		self._label:SetTextColor(self._rgb[1], self._rgb[2], self._rgb[3])
		if GameTooltip then GameTooltip:Hide() end
	end)
	b:SetScript("OnClick", function(self)
		H.callTranslate("ClickQuest", self._quest, self._texts, d)
		H.onTranslationChange()
	end)
	d._langBtn = b
	return b
end

function H.showLanguageTip(b)
	local lines = H.callTranslate("QuestTip", b._quest, b._texts)
	if not GameTooltip or type(lines) ~= "table" or type(lines[1]) ~= "string" then return end
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	GameTooltip:AddLine(T(lines[1]), 1, 0.82, 0)
	for i = 2, #lines do
		if type(lines[i]) == "string" then GameTooltip:AddLine(T(lines[i]), 0.92, 0.92, 0.92, true) end
	end
	GameTooltip:Show()
end

-- A translation came, or the player switched it on or off: the open page is drawn again, once for several calls
function H.onTranslationChange()
	if S.translateRedraw then return end
	S.translateRedraw = true
	local function run()
		S.translateRedraw = false
		local m = W.menu
		if S.detailQuest and m and m:IsShown() and m._detailHolder and m._detailHolder:IsShown() then
			refreshQuestDetailContent()
		end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

-- The font of a translated text: TranslateForever names one when the game's has no letters for the language. Any other
-- text is back in the page's own font.
function H.fitTranslationFont(fs, size, translated)
	local font, grow
	if translated then font, grow = H.callTranslate("QuestFont") end
	if type(font) == "string" then
		local ok, done = pcall(fs.SetFont, fs, font, size + (num(grow) or 0), "")
		fs._otherFont = true
		if ok and done ~= false then return end
	end
	if fs._otherFont then
		fs._otherFont = nil
		fs:SetFont(H.getUiFont(), size, "")
	end
end

-- A reward item's icon, name and count
function H.rewardItemText(item)
	local icon = item.icon and ("|T" .. tostring(item.icon) .. ":13:13:0:0|t ") or ""
	return icon .. T(item.name) .. ((item.count and item.count > 1) and (" x" .. tostring(item.count)) or "")
end

openInPanelQuestDetail = function(questId, mapID, status, pushHistory, savedScroll, jumpToGiver)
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
		m._subBars.explore:Hide()
		if m._subBars.professions then m._subBars.professions:Hide() end
		m._subBars.settings:Hide()
		if m._subBars.detail then m._subBars.detail:Show() end
	end
	H.layoutSubArea(false)
	if m._listHolder then m._listHolder:Hide() end
	if m._dungeonCompanionCard then m._dungeonCompanionCard:Hide() end
	if m._settingsHolder then m._settingsHolder:Hide() end
	if m._detailHolder then m._detailHolder:Show() end
	if m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(0) end
	hideHoverRegion()
	refreshQuestDetailContent()
	H.syncGiverMark()
	if jumpToGiver then
		local loc = H.getDetailGiver()
		if loc and not (InCombatLockdown and InCombatLockdown()) then Core.showMap(loc.mapID) end
	end
	return true
end

function H.getListScroll()
	local sc = W.menu and W.menu._scroll
	return sc and sc.GetVerticalScroll and num(sc:GetVerticalScroll()) or 0
end

-- Opens a quest the player has. WoW Forever: on our own page, never on the game's (see Core.openQuestDetails). Classic Era:
-- in the game's Quest Log.
function H.openLogQuest(questId, mapID, pushHistory)
	if not ns.isClassicEra then
		return openInPanelQuestDetail(questId, mapID, "active", pushHistory == true, H.getListScroll())
	end
	if W.menu then W.menu:Hide() end
	return Core.openQuestDetails(questId)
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
	S.detailQuest = nil
	S.detailHistory = nil
	if not m then return end
	if m._detailHolder then m._detailHolder:Hide() end
	if m._subBars then
		if m._subBars.detail then m._subBars.detail:Hide() end
		m._subBars.explore:SetShown(S.activeTab == "explore")
		if m._subBars.professions then m._subBars.professions:SetShown(S.activeTab == "professions") end
		m._subBars.settings:SetShown(S.activeTab == "settings")
	end
	H.layoutSubArea((S.activeTab or "quests") == "quests")
	if m._listHolder then m._listHolder:SetShown(S.activeTab ~= "settings") end
	if m._settingsHolder then m._settingsHolder:SetShown(S.activeTab == "settings") end
	local back = S.detailReturnScroll
	updateMenuContent(function()
		if back and back > 0 and m._scroll and m._scroll.SetVerticalScroll then m._scroll:SetVerticalScroll(back) end
	end)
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

	d._topLine = makeQuestLogDivider(d, -42)

	local function makeDetailFS(size, r, g, b)
		local fs = makeText(d, size, FONT, r, g, b)
		fs:SetJustifyH("LEFT")
		if fs.SetWordWrap then fs:SetWordWrap(true) end
		fs:Hide()
		return fs
	end

	d._descText    = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._locHeader   = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._locText     = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._reqHeader   = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._reqText     = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._chainHeader = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._rewHeader   = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._rewText     = makeDetailFS(11, 1, 1, 1)
	d._storyHeader = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._storyText   = makeDetailFS(11, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	d._infoHeader  = makeDetailFS(12, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	d._infoText    = makeDetailFS(11, 1, 1, 1)
	-- The game's divider runs on after each section's title
	for _, fs in ipairs({ d._locHeader, d._reqHeader, d._chainHeader, d._rewHeader, d._storyHeader, d._infoHeader }) do
		if atlasExists("QuestLog-frame-devider") then
			local line = d:CreateTexture(nil, "ARTWORK")
			if setAtlas(line, "QuestLog-frame-devider", false) then
				line:SetHeight(4)
				line:SetAlpha(0.7)
				line:Hide()
				H.themeArt(line, "windows")
				fs._line = line
			end
		end
	end
	d._cards = {}

	return d
end

-- A card under Where: the face of who gives or takes the quest (or the item it starts from), their name, what they do
-- for it and where they stand. A click sets the arrow there.
function H.getDetailCard(d, i)
	local c = d._cards[i]
	if c then return c end
	c = CreateFrame("Button", nil, d)
	c:SetHeight(46)
	local hl = c:CreateTexture(nil, "BACKGROUND")
	hl:SetAllPoints(c)
	if not hl:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight") then
		setAtlas(hl, "questlog-quest-glow-yellow", false)
	end
	hl:SetBlendMode("ADD")
	hl:SetVertexColor(1.0, 0.82, 0.30, 0.35)
	hl:Hide()
	c._hl = hl

	local pic = CreateFrame("Frame", nil, c, BD)
	pic:SetSize(40, 40)
	pic:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -3)
	if pic.SetBackdrop then
		pic:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 10,
			insets = { left = 2, right = 2, top = 2, bottom = 2 },
		})
		H.themeColor(pic, "SetBackdropBorderColor", "windows", C_BRONZE2[1] * 1.6, C_BRONZE2[2] * 1.6, C_BRONZE2[3] * 1.6, 0.95)
	end
	c._pic = pic
	local ico = pic:CreateTexture(nil, "ARTWORK")
	ico:SetPoint("CENTER")
	c._ico = ico

	local name = makeText(c, 12, FONT, GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
	name:SetPoint("TOPLEFT", c, "TOPLEFT", 52, -4)
	name:SetPoint("TOPRIGHT", c, "TOPRIGHT", -4, -4)
	name:SetJustifyH("LEFT")
	if name.SetWordWrap then name:SetWordWrap(false) end
	c._name = name
	local role = makeText(c, 10, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	role:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
	role:SetPoint("TOPRIGHT", name, "BOTTOMRIGHT", 0, -2)
	role:SetJustifyH("LEFT")
	if role.SetWordWrap then role:SetWordWrap(true) end
	c._role = role
	local place = makeText(c, 10, FONT, 0.73, 0.83, 0.95)
	place:SetPoint("TOPLEFT", role, "BOTTOMLEFT", 0, -2)
	place:SetPoint("TOPRIGHT", role, "BOTTOMRIGHT", 0, -2)
	place:SetJustifyH("LEFT")
	if place.SetWordWrap then place:SetWordWrap(false) end
	c._place = place

	c:SetScript("OnEnter", function(self)
		self._hl:Show()
		if not self._loc then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self._name:GetText() or "", 1, 0.82, 0)
		GameTooltip:AddLine(T(L("<Sol tık: Oku buraya koy>", "<Left-click: Set the arrow here>")), 0.6, 0.85, 1)
		GameTooltip:Show()
	end)
	c:SetScript("OnLeave", function(self)
		self._hl:Hide()
		GameTooltip:Hide()
	end)
	c:SetScript("OnClick", function(self)
		local loc = self._loc
		if not loc then return end
		Core.setWaypoint(loc.mapID, loc.nx, loc.ny, self._label, nil)
		Core.showMap(loc.mapID)
	end)
	d._cards[i] = c
	return c
end

-- Fills a card; gives back its height
function H.fillDetailCard(c, info, placeText)
	local loc = info.loc
	local npcId = loc and loc.giverKind == "NPC" and type(loc.giverId) == "number" and loc.giverId or nil
	c._loc, c._label = loc, info.label or (loc and loc.giverName)
	local name = info.name or (loc and loc.giverName and H.giverName(loc))
		or (info.starter and L("Görev Veren", "Quest Giver") or L("Teslim NPC", "Turn-in NPC"))
	c._name:SetText(T(name))
	if info.item then
		c._name:SetTextColor(1.0, 0.85, 0.40)
	elseif npcId then
		c._name:SetTextColor(GREEN_RGB[1], GREEN_RGB[2], GREEN_RGB[3])
	else
		c._name:SetTextColor(C_PARCH[1], C_PARCH[2], C_PARCH[3])
	end
	c._role:SetText(T(info.role or ""))
	c._place:SetText(info.place or (loc and placeText(loc)) or "")

	-- Its picture: the NPC's face (H.showDetailPortrait), else the item's icon, else the game's quest mark
	local itemIcon
	local itemId = loc and loc.starterItemId
	if itemId and not npcId then
		local getIcon = (C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon
		local ok, tex = false, nil
		if type(getIcon) == "function" then ok, tex = pcall(getIcon, itemId) end
		if ok and tex and not ns.isSecret(tex) then itemIcon = tex end
	end
	if itemIcon or info.item then
		c._ico:SetTexture(itemIcon or "Interface\\Icons\\INV_Misc_Note_01")
		c._ico:SetSize(34, 34)
		if c._ico.SetTexCoord then c._ico:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	else
		c._ico:SetTexture(info.starter and "Interface\\GossipFrame\\AvailableQuestIcon" or "Interface\\GossipFrame\\ActiveQuestIcon")
		c._ico:SetSize(20, 20)
		if c._ico.SetTexCoord then c._ico:SetTexCoord(0, 1, 0, 1) end
	end
	c._ico:Show()
	H.showDetailPortrait(c, npcId)

	local h = 10 + (num(c._name:GetStringHeight()) or 0) + (num(c._role:GetStringHeight()) or 0)
		+ (num(c._place:GetStringHeight()) or 0)
	return math.max(46, math.ceil(h))
end

-- The face of an NPC on a card, drawn by the game's own model frame. The game asks the server about an NPC it has not
-- met yet and does not draw it when the answer comes, so a face that is not there yet is asked for again a few times.
function H.showDetailPortrait(c, npcId, gen, tries)
	if not gen then
		c._faceGen = (c._faceGen or 0) + 1
		gen, tries = c._faceGen, 6
		c._npcId, c._hasFace = npcId, false
	elseif gen ~= c._faceGen then
		return
	end
	if not npcId then
		if c._model then c._model:Hide() end
		return
	end
	local mdl = c._model
	if not mdl then
		local ok, f = pcall(CreateFrame, "PlayerModel", nil, c._pic)
		if not ok or not f then return end
		f:SetPoint("TOPLEFT", c._pic, "TOPLEFT", 3, -3)
		f:SetPoint("BOTTOMRIGHT", c._pic, "BOTTOMRIGHT", -3, 3)
		f:SetScript("OnModelLoaded", function(self)
			pcall(self.SetPortraitZoom, self, 1)
			c._hasFace = H.modelHasFace(self)
			if not S.clippingPortraits then H.clipDetailPortraits() end
		end)
		c._model = f
		mdl = f
	end
	pcall(mdl.ClearModel, mdl)
	pcall(mdl.SetCreature, mdl, npcId)
	c._hasFace = H.modelHasFace(mdl)
	if c._hasFace then pcall(mdl.SetPortraitZoom, mdl, 1) end
	H.clipDetailPortraits()
	if not c._hasFace and tries > 1 and C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			if c:IsVisible() then H.showDetailPortrait(c, npcId, gen, tries - 1) end
		end)
	end
end

function H.modelHasFace(mdl)
	if not mdl.GetModelFileID then return true end
	local ok, id = pcall(mdl.GetModelFileID, mdl)
	return ok and type(id) == "number" and id > 0
end

-- A face is a 3D model, and the scrolling panel does not cut models off at its edges: a face shows only while its whole
-- card is in view, and the quest mark stands in for it meanwhile
function H.clipDetailPortraits()
	if S.clippingPortraits then return end
	local m = W.menu
	local d = m and m._detailHolder
	if not d then return end
	S.clippingPortraits = true
	local sc = m._scroll
	local st = sc and sc.GetTop and num(sc:GetTop())
	local sb = sc and sc.GetBottom and num(sc:GetBottom())
	for _, c in ipairs(d._cards or {}) do
		local mdl = c._model
		if mdl then
			local inView = true
			local ct, cb = num(c:GetTop()), num(c:GetBottom())
			if st and sb and ct and cb then inView = ct <= st + 1 and cb >= sb - 1 end
			local face = (c:IsShown() and c._npcId ~= nil and c._hasFace == true and inView) and true or false
			if not mdl.IsShown or mdl:IsShown() ~= face then
				pcall(mdl.SetShown, mdl, face)
			end
			if c._ico and (not c._ico.IsShown or c._ico:IsShown() ~= (not face)) then
				c._ico:SetShown(not face)
			end
		end
	end
	S.clippingPortraits = false
end

-- Single pooled, zero-taint 3D NPC/Boss portrait docked beside GameTooltip on quest or boss hover
function H.hideTipPortrait()
	local pf = W.tipPortrait
	if not pf then return end
	pf._gen = (pf._gen or 0) + 1
	pf._owner = nil
	pf._loaded = false
	pf:SetAlpha(0)
	pf:Hide()
end

function H.ensureTipPortrait()
	if W.tipPortrait then return W.tipPortrait end
	local pf = CreateFrame("Frame", "NavigatorForeverTipPortrait", UIParent, BD)
	pf:SetSize(64, 64)
	pf:SetFrameStrata("TOOLTIP")
	pf:SetClampedToScreen(true)
	pf:EnableMouse(false)
	if pf.SetBackdrop then
		pf:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		pf:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
		H.themeColor(pf, "SetBackdropBorderColor", "windows", C_BRONZE2[1] * 1.6, C_BRONZE2[2] * 1.6, C_BRONZE2[3] * 1.6, 0.95)
	end
	local ok, mdl = pcall(CreateFrame, "PlayerModel", nil, pf)
	if ok and mdl then
		mdl:SetPoint("TOPLEFT", pf, "TOPLEFT", 4, -4)
		mdl:SetPoint("BOTTOMRIGHT", pf, "BOTTOMRIGHT", -4, 4)
		mdl:SetScript("OnModelLoaded", function(self)
			pcall(self.SetPortraitZoom, self, 1)
			if H.modelHasFace(self) and pf._owner and GameTooltip and GameTooltip:IsShown() then
				pf._loaded = true
				pf:SetAlpha(1)
				pf:Show()
			end
		end)
		pf._model = mdl
	end
	if GameTooltip and GameTooltip.HookScript and not W._tipPortraitHooked then
		W._tipPortraitHooked = true
		GameTooltip:HookScript("OnHide", H.hideTipPortrait)
	end
	pf:SetAlpha(0)
	pf:Hide()
	W.tipPortrait = pf
	return pf
end

function H.showTipPortrait(owner, npcId, side, gen, tries)
	if not npcId or type(npcId) ~= "number" or npcId <= 0 then
		H.hideTipPortrait()
		return
	end
	local pf = H.ensureTipPortrait()
	local mdl = pf._model
	if not mdl then return end
	if not gen then
		pf._gen = (pf._gen or 0) + 1
		gen, tries = pf._gen, 6
		pf._owner = owner
		pf._loaded = false
		pf._side = side or "LEFT"
		pf:ClearAllPoints()
		if GameTooltip then
			local placeRight = (pf._side == "RIGHT")
			local tRight = num(GameTooltip.GetRight and GameTooltip:GetRight())
			local sW = num(UIParent and UIParent.GetWidth and UIParent:GetWidth())
			if placeRight and tRight and sW and (tRight + 68) > sW then
				placeRight = false
			end
			if placeRight then
				pf:SetPoint("TOPLEFT", GameTooltip, "TOPRIGHT", 3, 0)
			else
				pf:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", -3, 0)
			end
		end
	elseif gen ~= pf._gen or pf._owner ~= owner or not (GameTooltip and GameTooltip:IsShown()) then
		return
	end
	-- Keep frame shown (alpha 0 until model loads) so WoW's C++ model loader processes SetCreature & fires OnModelLoaded
	pf:Show()
	if pf._npcId ~= npcId or not H.modelHasFace(mdl) then
		pf._npcId = npcId
		pcall(mdl.ClearModel, mdl)
		pcall(mdl.SetCreature, mdl, npcId)
	end
	if H.modelHasFace(mdl) then
		pcall(mdl.SetPortraitZoom, mdl, 1)
		pf._loaded = true
		pf:SetAlpha(1)
	else
		pf._loaded = false
		pf:SetAlpha(0)
		if tries > 1 and C_Timer and C_Timer.After then
			C_Timer.After(0.4, function()
				H.showTipPortrait(owner, npcId, side, gen, tries - 1)
			end)
		else
			pf:Hide()
		end
	end
end

-- 7050 -> "7,050" (the game's own separator where it has one)
function H.bigNumber(n)
	if type(BreakUpLargeNumbers) == "function" then
		local ok, txt = pcall(BreakUpLargeNumbers, n)
		if ok and type(txt) == "string" then return txt end
	end
	local txt, k = tostring(n), 1
	while k > 0 do txt, k = txt:gsub("^(%d+)(%d%d%d)", "%1,%2") end
	return txt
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
	if s._fadeText then
		s._fadeCheck:SetChecked(H.isMapFadeOn())
		s._fadeText:SetText(string.format("%d%%", math.floor(ns.db.mapFadeAlpha * 100 + 0.5)))
	end
	if s._lettersBtn then
		setCamelotButtonText(s._lettersBtn, ns.realLetters
			and L("Harf: Gerçek", "Letters: TR")
			or L("Harf: s g i", "Letters: ASCII"))
	end
	m._scrollChild:SetHeight(s._contentH or 380)
	m._syncScrollBar()
end

-- Works out and shows what stands on the panel and on the bar under the map. Runs in slices (see updateMenuContent)
function H.fillPanel()
	local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
	local m = W.menu
	local open = m and m:IsShown() or false
	if W.mapBtn and W.mapBtn._activeGlow then W.mapBtn._activeGlow:SetShown(open) end
	if open then H.dropOldRows() end

	-- The zone's summary comes first: the bar takes its count from it instead of asking about every quest once more
	local isContMap = mapID and ns.CONTINENT_MAPS and ns.CONTINENT_MAPS[mapID] or false
	local qSum = (open and mapID and not isContMap) and Core.getZoneQuestSummary(mapID) or nil
	if mapID and ns.db and ns.db.showZoneInfoBar then
		if isContMap then Core.getWorldSummary() elseif ns.db.showQuestCounts then Core.getZoneQuestCounts(mapID) end
	end
	if not S.hoverZoneID then
		updateZoneInfoBar(mapID, false)
	end
	if not open then return end

	local analysis = mapID and Core.getZoneAnalysis(mapID) or nil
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
		setCamelotButtonText(m._tabs.explore, analysis
			and string.format(L("Keşif (%d)", "Explore (%d)"), analysis.remaining)
			or L("Keşif", "Explore"))
		H.fitTextTabs(m._nav, { m._tabs.quests, m._tabs.explore, m._tabs.professions, m._tabs.dungeons, m._tabs.settings }, 11)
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

-- Filling the panel takes too long for one go on a map with many quests: the game would stop it in the middle of the list
-- ("script ran too long"). It is a job, S.panelJob: the first slice at once, which is all it takes when the results are
-- still there, and one more in each following frame until the list is complete.
H.PANEL_SLICE = 8 -- milliseconds

-- What the panel shows. A job for another map, tab or page is out of date
function H.getPanelView()
	local wm = WorldMapFrame
	return table.concat({
		tostring(wm and wm.GetMapID and wm:GetMapID()),
		tostring(W.menu and W.menu:IsShown() or false),
		tostring(S.activeTab),
		tostring(S.dungeonCard),
		tostring(S.detailQuest and S.detailQuest.id),
	}, "|")
end

function H.isPanelJobCurrent(job)
	return job.view == H.getPanelView() and job.data == Core.getDataVersion()
end

function H.runPanelJob(job)
	local done, err = Core.runSlice(job.co, S.panelSlice or H.PANEL_SLICE)
	if S.panelJob ~= job then return end -- its own work started another one
	if done == nil then
		job.slices = job.slices + 1
		local m = W.menu
		-- The word only for a wait one can see
		if job.slices > 5 and m and m:IsShown() and not m._rowsDrawn and m._listHolder:IsShown() and not S.dungeonCard then
			m._emptyText:SetText(T(L("Yükleniyor...", "Loading...")))
			m._emptyText:Show()
		end
		C_Timer.After(0, function() H.resumePanelJob(job) end)
		return
	end
	S.panelJob, S.panelSlice = nil, nil
	if done then
		S.panelRetried = false
		if job.after then job.after() end
		if job.again then C_Timer.After(0, H.refreshPanel) end
	elseif not S.panelRetried and C_Timer and C_Timer.After and tostring(err):find("script ran too long", 1, true) then
		-- Something else had used up the time before this slice came: once more, in a frame of its own
		S.panelRetried = true
		C_Timer.After(0, H.refreshPanel)
	else
		S.panelRetried = false
		error(err, 0)
	end
end

function H.resumePanelJob(job)
	if S.panelJob ~= job then return end
	if not H.isPanelJobCurrent(job) then
		-- The map, the tab or the quests changed meanwhile: it starts over, here or in the refresh already asked for
		job.data = nil
		if not S.refreshPending then H.refreshPanel() end
		return
	end
	local ok, err = pcall(H.runPanelJob, job)
	if not ok then Core.print("Error (UI): " .. tostring(err)) end
end

-- Fills the panel from the start. after: called when it is full
updateMenuContent = function(after)
	local job = {
		co = coroutine.create(H.fillPanel),
		view = H.getPanelView(),
		data = Core.getDataVersion(),
		slices = 0,
		after = after,
	}
	S.panelJob = job
	H.runPanelJob(job)
end

-- The refresh after a change in the game. A job at work ends first and then runs once more: with a refresh on every
-- progress of a fight it would never get to the end of the list otherwise. One that is out of date starts over, with
-- longer slices, so that it also ends when the quests keep changing.
function H.refreshPanel()
	local wm = WorldMapFrame
	if not (W.menu and W.menu:IsShown()) and not (wm and wm.IsShown and wm:IsShown()) then return end
	local job = S.panelJob
	if not job then return updateMenuContent() end
	if H.isPanelJobCurrent(job) then
		job.again = true
		return
	end
	S.panelSlice = math.min(64, (S.panelSlice or H.PANEL_SLICE) * 2)
	updateMenuContent(job.view == H.getPanelView() and job.after or nil)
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
			H.themeColor(lines[i], "SetVertexColor", "windows", C_BRONZE3[1], C_BRONZE3[2], C_BRONZE3[3], 0.85)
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
			if key == "moveMap" then UI.applyMapPlace() end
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
	addCheck("showDungeonMap",              L("Zindanda Zindanın Haritasını Göster", "Show the Dungeon's Map Inside It"))
	addCheck("showBossPins",                L("Zindan Haritasında Bosslar", "Bosses on the Dungeon's Map"))
	addCheck("showDungeonRoom",             L("Zindan Haritasında Bulunduğunuz Oda", "Your Room on the Dungeon's Map"))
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
	if EditModeManagerFrame and ns.EditMode then
		local hint = makeText(s, 10, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
		hint:SetPoint("TOPLEFT", 2, y - 3)
		hint:SetText(T(L("Ok ve sürelerin yeri, boyutu: Esc > Edit Mode", "Move and size arrow and timers: Esc > Edit Mode")))
		y = y - 18
	end
	if ns.isClassicEra then
		addCheck("showFlights",             L("Uçuş Noktaları (Flight Master)", "Flight Masters"))
		addCheck("showOtherFactionFlights", L("Karşı Taraf Uçuşlarını da Göster", "Opposite Faction Flights"))
		addCheck("showCoords",              L("Koordinat Çubuğu", "Coordinates Bar"))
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
		UI.forgetPlaces()
		ns.db.mapPoint = nil
		UI.applyMapScale()
		UI.applyMapPlace()
		UI.resetHudPosition()
		UI.resetQuestTimerPosition()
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
	y = y - 26

	addCheck("moveMap", L("Haritayı Başlığından Tutup Taşı", "Move the Map by Its Title Bar"))
	local fadeCheck = makeCamelotCheck(s, L("Hareket Ederken Şeffaflaş", "Fade Map While Moving"), function(self)
		H.setMapFade(self:GetChecked() and true or false)
	end)
	fadeCheck:SetPoint("TOPLEFT", 2, y)
	s._fadeCheck = fadeCheck
	y = y - 23

	local fdLabel = makeText(s, 11, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])
	fdLabel:SetPoint("TOPLEFT", 26, y - 4)
	fdLabel:SetText(T(L("Hareket Ederken Opaklık:", "Opacity While Moving:")))

	-- The map shows the new opacity for a moment: the player stands still with the mouse on it
	local function stepOpacity(by)
		if not ns.db then return end
		ns.db.mapFadeAlpha = math.max(0.10, math.min(0.95, math.floor((ns.db.mapFadeAlpha + by) * 100 + 0.5) / 100))
		S.fadeShownUntil = GetTime() + 1.5
		updateMenuContent()
	end
	local fdMinus = makeCamelotButton(s, 22, 20, "-", function() stepOpacity(-0.05) end)
	fdMinus:SetPoint("LEFT", fdLabel, "RIGHT", 6, 0)
	s._fadeMinus = fdMinus

	local fdText = makeText(s, 11, NUM_FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	fdText:SetPoint("LEFT", fdMinus, "RIGHT", 4, 0)
	fdText:SetWidth(36)
	fdText:SetJustifyH("CENTER")
	s._fadeText = fdText

	local fdPlus = makeCamelotButton(s, 22, 20, "+", function() stepOpacity(0.05) end)
	fdPlus:SetPoint("LEFT", fdText, "RIGHT", 4, 0)
	s._fadePlus = fdPlus
	y = y - 30

	local langBtn = makeCamelotButton(s, 88, 22, ns.lang == "tr" and "Dil: TR / EN" or "Lang: EN / TR", function()
		Core.setLanguage(ns.lang == "tr" and "en" or "tr")
	end)
	langBtn:SetPoint("TOPLEFT", 2, y)

	local lettersBtn = makeCamelotButton(s, 92, 22, L("Harf: s g i", "Letters: ASCII"), function()
		if not ns.db then return end
		ns.db.realLetters = not ns.db.realLetters
		ns.realLetters = ns.db.realLetters
		local dbf = Core.getDungeonBookAPI()
		if dbf and type(dbf.setRealLetters) == "function" then pcall(dbf.setRealLetters, ns.realLetters) end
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
	H.themed(function() H.tintArt(maskBg, "windows", 0.32, 0.28, 0.25, 1.0) end)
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
		H.themeArt(qf, "windows")
		if atlasExists("questlog-frame-filigree") then
			local fil = wellBorder:CreateTexture(nil, "ARTWORK")
			fil:SetPoint("TOP", well, "TOP", 0, 2)
			setAtlas(fil, "questlog-frame-filigree", true)
			H.themeArt(fil, "windows")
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
	m._nav = nav

	local tQuests = makeNativeTextTab(nav, L("Görevler", "Quests"), 11, function() setActiveTab("quests") end)
	tQuests:SetPoint("TOPLEFT", 0, 0)
	tQuests:SetWidth(86)

	local tExplore = makeNativeTextTab(nav, L("Keşif", "Explore"), 11, function() setActiveTab("explore") end)
	tExplore:SetPoint("LEFT", tQuests, "RIGHT", 2, 0)
	tExplore:SetWidth(76)

	local tProf = makeNativeTextTab(nav, L("Meslek", "Profs"), 11, function() setActiveTab("professions") end)
	tProf:SetPoint("LEFT", tExplore, "RIGHT", 2, 0)
	tProf:SetWidth(64)

	local tDungeons = makeNativeTextTab(nav, L("Zindan", "Dungeons"), 11, function() UI.onDungeonsTabClick() end)
	tDungeons:SetPoint("LEFT", tProf, "RIGHT", 2, 0)
	tDungeons:HookScript("OnEnter", function(self)
		if not GameTooltip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:ClearLines()
		GameTooltip:AddLine("Dungeon Book Forever", C_TITLE[1], C_TITLE[2], C_TITLE[3])
		GameTooltip:AddLine(T(Core.getDungeonBookAPI()
			and L("Zindan Kitabını açar ve kapatır.", "Opens and closes the Dungeon Book.")
			or L("Zindan Kitabı eklentisini tanıtır.", "About the Dungeon Book addon.")), 0.90, 0.88, 0.82, true)
		GameTooltip:Show()
	end)
	tDungeons:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	local tSettings = makeNativeTextTab(nav, L("Ayarlar", "Settings"), 11, function() setActiveTab("settings") end)
	tSettings:SetPoint("LEFT", tDungeons, "RIGHT", 2, 0)
	tSettings:SetPoint("RIGHT", nav, "RIGHT", 0, 0)
	m._tabs = { quests = tQuests, explore = tExplore, professions = tProf, dungeons = tDungeons, settings = tSettings }

	makeQuestLogDivider(well, -29)

	-- 4. Sculpted Zone Header Band (mirrors Blizzard's "Stranglethorn Vale" header!)
	local hdr = CreateFrame("Frame", nil, well)
	hdr:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -34)
	hdr:SetPoint("TOPRIGHT", well, "TOPRIGHT", -6, -34)
	hdr:SetHeight(34)
	m._hdr = hdr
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

	-- 5. Contextual Sub-Bar (Explore action buttons / Profs filters / Settings banner / a quest's page)
	local subHost = CreateFrame("Frame", nil, well)
	subHost:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -70)
	subHost:SetPoint("TOPRIGHT", well, "TOPRIGHT", -6, -70)
	subHost:SetHeight(24)
	m._subHost = subHost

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
		elseif S.detailQuest and Core.isQuestInLog(S.detailQuest.id) then
			Core.print(L("Bu görev için harita koordinatı bulunamadı.", "No map coordinates found for this quest."))
		else
			Core.print(L("Bu görevin haritada sabit başlangıç noktası yok (eşya/drop görevi olabilir).", "This quest has no static map start location (may start from an item/drop)."))
		end
	end)
	navBtn:SetPoint("RIGHT", -2, 0)
	dSub._backBtn = backBtn
	dSub._navBtn = navBtn

	m._subBars = { explore = eSub, professions = pSub, settings = sSub, detail = dSub }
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
	S.reopenWithQuestLog = nil
	Core.openMap() -- with the game's Quest Log folded away the panel stands on the map (positionMenu): only the player unfolds it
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

-- Companion integration with standalone Dungeon Book Forever
function UI.onDungeonsTabClick()
	local dbf = Core.getDungeonBookAPI()
	if dbf and type(dbf.toggle) == "function" then
		pcall(dbf.toggle)
		if S.dungeonCard then setActiveTab("quests") else H.styleTabs() end
	else
		setActiveTab("quests", not S.dungeonCard)
	end
end

function UI.onDungeonBookToggle(isShown)
	H.styleTabs(isShown == true)
	H.schedulePinsRefresh()
end

local function ensurePanelOpenForExternal()
	if WorldMapFrame and WorldMapFrame.IsShown and not WorldMapFrame:IsShown() and Core.mapLocked(true) then
		return nil
	end
	S.reopenWithQuestLog = nil
	Core.openMap() -- with the game's Quest Log folded away the panel stands on the map (positionMenu): only the player unfolds it
	local m = buildMenu()
	positionMenu()
	m:Show()
	return m
end

-- The button in Edit Mode's window of the arrow and the timers. On WoW Forever the map cannot open there: once it is closed
function UI.openSettings()
	S.settingsAfterEdit = Core.editModeOpen() or nil
	if S.settingsAfterEdit then
		Core.print(L("Ayarlar, Düzenleme Modu'nu kapatınca açılır.", "The settings open once you close Edit Mode."))
	elseif ensurePanelOpenForExternal() then
		setActiveTab("settings")
	end
end

function UI.openWaitingSettings()
	if S.settingsAfterEdit and not Core.editModeOpen() then UI.openSettings() end
end

function UI.openDungeonCompanion()
	local m = ensurePanelOpenForExternal()
	if not m then return false end
	setActiveTab("quests", true)
	return true
end

function UI.showMapAtQuestExternal(mapID, questId)
	local m = ensurePanelOpenForExternal()
	if not m then return false end
	setActiveTab("quests")
	H.showMapAtQuest(mapID, questId)
	return true
end

function UI.openQuestDetailsExternal(questId, mapID, status, jumpToGiver)
	if not questId then return false end
	if ns.isClassicEra and Core.isQuestInLog(questId) then
		return Core.openQuestDetails(questId)
	end
	local m = ensurePanelOpenForExternal()
	if not m then return false end
	S.activeTab = "quests"
	return openInPanelQuestDetail(questId, mapID, status, false, 0, jumpToGiver == true)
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
	if prevRow and prevRow._hl and not prevRow._pinned and not (prevRow.IsMouseOver and prevRow:IsMouseOver()) then
		prevRow._hl:Hide()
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
	local inLog = (q.status == "active") or Core.isQuestInLog(qid)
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
		if destMap and WorldMapFrame and WorldMapFrame.SetMapID and destMap ~= curMapID then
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
			text = ns.isClassicEra and L("Görev Günlüğünde Aç", "Open in Quest Log") or L("Görev Detayını Aç", "Open Quest Details"),
			r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
			func = function() H.openLogQuest(qid, item.mapID) end,
		}
		-- The game's own list lies under our panel: the player opens the quest's page there with a click of their own
		if not ns.isClassicEra and W.menu and W.menu._isDocked then
			entries[#entries + 1] = {
				key = "gameLog",
				text = L("Oyunun Görev Günlüğünü Göster", "Show the Game's Quest Log"),
				r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
				func = function() W.menu:Hide() end,
			}
		end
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
		if q.status ~= "done" then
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
		end
		entries[#entries + 1] = {
			key = "details",
			text = L("Görev Detayını Aç", "Open Quest Details"),
			r = C_PARCH[1], g = C_PARCH[2], b = C_PARCH[3],
			func = function()
				openInPanelQuestDetail(qid, item.mapID, q.status, false, H.getListScroll())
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
			H.themeColor(sep, "SetVertexColor", "windows", 0.55, 0.44, 0.26, 0.45)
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
	if H.hideTipPortrait then H.hideTipPortrait() end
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

-- What the arrow shows in Edit Mode while there is nowhere to go
function H.writeSample(hud)
	hud._sample = true
	local isTr = ns.isTr()
	H.pointArrow(hud, 0, false)
	hud._title:SetTextColor(C_TITLE[1], C_TITLE[2], C_TITLE[3])
	hud._title:SetText(T(L("Örnek hedef", "Sample destination")))
	hud._sub:SetTextColor(0.96, 0.97, 1.0)
	hud._sub:SetText(T(Explore.formatDistance(240, isTr) .. "  (" .. Explore.formatETA(240, 7, isTr) .. ")"))
	hud._detail:Hide()
	H.showDetailPicture(hud, nil)
	H.showSteps(hud, nil)
end

-- ---------------------------------------------------------------------------------------------
-- Places of what stays on the screen (the arrow, the quest timers): { point, relativePoint, x, y } in the screen's units,
-- whatever the frame's size. Each of the game's Edit Mode layouts can keep its own, ns.db.editPlaces[layout][key];
-- ns.db[key] is the place in a layout that has none, and without Edit Mode. EditMode.lua puts the two in Edit Mode.

-- Where they stand until the player moves them: { point, x, y }
UI.FIRST_PLACES = { hud = { "TOP", 0, -90 }, timers = { "TOP", 0, -232 } }

function H.screenScale(key)
	return math.max(0.5, math.min(1.5, tonumber(ns.db and ns.db[key]) or 1))
end

function H.savedPlace(key)
	if not ns.db then return nil end
	local layout = ns.EditMode and ns.EditMode.layoutName()
	local own = layout and ns.db.editPlaces and ns.db.editPlaces[layout]
	return own and own[key] or ns.db[key]
end

function UI.keepPlace(key, place)
	if not ns.db then return end
	local layout = ns.EditMode and ns.EditMode.layoutName()
	if layout then
		ns.db.editPlaces = ns.db.editPlaces or {}
		ns.db.editPlaces[layout] = ns.db.editPlaces[layout] or {}
		ns.db.editPlaces[layout][key] = place
	end
	if not layout or not ns.db[key] then ns.db[key] = place end
end

-- Puts a frame, in its size, at the kept place of key; no key, or nothing kept: at its first place
function H.placeOnScreen(f, key, scaleKey, first)
	local s = H.screenScale(scaleKey)
	f:SetScale(s)
	f:ClearAllPoints()
	local at = key and H.savedPlace(key)
	if at and at[1] then
		f:SetPoint(at[1], UIParent, at[2] or at[1], (at[3] or 0) / s, (at[4] or 0) / s)
	else
		f:SetPoint(first[1], UIParent, first[1], first[2] / s, first[3] / s)
	end
end

-- The side the timer window hangs by: "LEFT", "" (its middle) or "RIGHT"
function H.timerSide()
	local side = ns.db and ns.db.questTimerAlign
	if side == "LEFT" then return "LEFT" end
	if side == "CENTER" then return "" end
	return "RIGHT"
end

-- Hangs the timer window by its top and that side, where it is now, and keeps the place: it gets taller downwards and,
-- minimized, narrower towards that side
function UI.keepTimerPlace()
	local f = W.questTimers
	if not f then return end
	local side = H.timerSide()
	local x
	if side == "LEFT" then x = f:GetLeft() elseif side == "RIGHT" then x = f:GetRight() else x = f:GetCenter() end
	local y = f:GetTop()
	if not (x and y) then return end
	f:ClearAllPoints()
	f:SetPoint("TOP" .. side, UIParent, "BOTTOMLEFT", x, y)
	local s = f:GetScale() or 1
	UI.keepPlace("questTimerPoint", { "TOP" .. side, "BOTTOMLEFT", x * s, y * s })
end

-- The reset: the first places and sizes again, in every layout
function UI.forgetPlaces()
	if not ns.db then return end
	ns.db.hudPoint, ns.db.questTimerPoint, ns.db.editPlaces = nil, nil, nil
	ns.db.hudScale, ns.db.questTimerScale = 1, 1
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
			self._dragging = true
			self:SetMovable(true) -- (Edit Mode leaves it fixed when it closes)
			self:StartMoving()
			if ns.Snap then ns.Snap.start(self) end
		end
	end)
	hud:SetScript("OnDragStop", function(self)
		if not self._dragging then return end -- (without Alt it may be fixed: SetUserPlaced is an error then)
		self._dragging = nil
		self:StopMovingOrSizing()
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		if ns.Snap then ns.Snap.finish(self) end
		local p, _, rp, x, y = self:GetPoint()
		local s = self:GetScale() or 1
		if p then UI.keepPlace("hudPoint", { p, rp, (x or 0) * s, (y or 0) * s }) end
	end)
	hud:SetScript("OnClick", function(_, btn)
		if InCombatLockdown and InCombatLockdown() then return end
		if btn == "RightButton" then
			Core.clearWaypoint()
		elseif IsShiftKeyDown and IsShiftKeyDown() then
			Core.guideNearest()
		elseif ns.activeTarget and WorldMapFrame then
			if Core.openMap(ns.activeTarget.mapID) then Core.showMap(ns.activeTarget.mapID) end
		end
	end)

	local tick, textAge = 0, 1
	local textFor, textAdvice, textKind, textPasses = nil, nil, nil, nil -- what the texts were written for
	local lastSpeed = 7.0
	local lastFacing = 0
	local function updateCompassTick(self)
		local target = ns.activeTarget
		local hideForCombat = isPlayerInCombat() and ns.db and ns.db.hideHudInCombat ~= false
		if not ns.db or not ns.db.showTrackerHUD or Core.usingTomTom() or (not S.editing and (not target or hideForCombat)) then
			self:Hide()
			return
		end
		if not target then -- Edit Mode with nowhere to go: an example stands in the box
			if not self._sample then H.writeSample(self) end
			return
		end
		if self._sample then self._sample, textAge = nil, 1 end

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
			if not ns.activeTarget and not S.editing then self:Hide() end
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

-- A window that stays on the screen, moved by dragging it; keep(f) saves where it is let go
function H.makeScreenWindow(name, w, h, keep)
	local f = CreateFrame("Frame", name, UIParent, BD)
	f:SetSize(w, h)
	-- In the minimap cluster's own layer (LOW) at its lowest level, so the minimap and anything opened from it (button
	-- bins, menus, layer lines) draws over the window whole; the game's own quest timer frame sits low as well
	f:SetFrameStrata("LOW")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	styleCamelotWindow(f, "bars")
	-- Keep the whole window within a few frame levels (border just above the bars, button above the border), so another
	-- addon's menu opened over it, such as a minimap button bin, covers it whole instead of slipping between its layers
	if f._borderFrame then f._borderFrame:SetFrameLevel((f:GetFrameLevel() or 1) + 3) end
	if f.SetDontSavePosition then f:SetDontSavePosition(true) end
	f:SetScript("OnDragStart", function(self)
		self:SetMovable(true) -- (Edit Mode leaves it fixed when it closes)
		self:StartMoving()
		if ns.Snap then ns.Snap.start(self) end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if ns.Snap then ns.Snap.finish(self) end
		if self.SetUserPlaced then self:SetUserPlaced(false) end
		keep(self)
	end)
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("TOPLEFT", f, "TOPLEFT", TIMER.pad, -9)
	f._icon = icon
	return f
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
	local f = H.makeScreenWindow("NavigatorForeverQuestTimers", TIMER.w, TIMER.head + TIMER.row + 6, UI.keepTimerPlace)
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
		H.themeArt(textBox, "bars")
		H.themeArt(bg, "bars")
		H.themeArt(border, "bars")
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
	-- Pinned by its top and its side (the right one unless chosen otherwise: the window then shrinks and grows around its
	-- button, which stays under the mouse), and the title row stays at its height
	if f and f:GetPoint() ~= "TOP" .. H.timerSide() then UI.keepTimerPlace() end
	H.updateQuestTimerFrame()
end

-- "When to show" of the quest timers, set in Edit Mode
function H.timersWanted()
	local when = ns.db and ns.db.questTimerWhen
	if when == "peace" then return not isPlayerInCombat() end
	if when == "outside" then
		local ok, inside, kind = pcall(IsInInstance)
		return not (ok and inside == true and (kind == "party" or kind == "raid"))
	end
	return true
end

-- Shows a row per running quest timer; hidden when none runs or the setting is off.
-- Minimized, the title row only, with the time left of the timer that runs out first.
function H.updateQuestTimerFrame()
	local f = W.questTimers
	if not f then return end
	if not ns.db or ns.db.showQuestTimers == false or not (S.editing or H.timersWanted()) then
		f:Hide()
		return
	end
	local timers = Core.getQuestTimers(true)
	-- Edit Mode with no timed quest: an example stands in the box
	local sample = #timers == 0 and S.editing
	if sample then timers = { { id = 0, name = L("Örnek görev", "Sample quest"), secs = 270 } } end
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
		local total = sample and 600 or Core.getQuestTimeAllowed(t.id) or math.max(totals[t.id] or 0, t.secs)
		if not sample then totals[t.id] = total end
		if not first or t.secs < first.secs then first = t end
		if not mini then
			local r = H.getQuestTimerRow(f, i)
			r._name:SetText(T(t.name or ("#" .. tostring(t.id))))
			r._time:SetText(T(H.formatQuestTimerTag(t.secs)))
			r._sb:SetValue(math.max(0, math.min(1, t.secs / total)))
			H.paintQuestTimerBar(r, t.secs, not sample and Core.isQuestComplete(t.id))
			r:Show()
		end
	end
	for i = (mini and 1 or #timers + 1), #f._rows do f._rows[i]:Hide() end
	if f._mini._minimized ~= mini then H.paintMiniButton(f._mini, mini) end
	-- The corner rivets are left out on the small title row, as on a minimized dock
	for _, rv in ipairs(f._rivets or {}) do rv:SetShown(not mini) end
	if mini then
		f._left:SetText(T(H.formatQuestTimer(first.secs)))
		f._left:SetTextColor(H.questTimerColor(first.secs, not sample and Core.isQuestComplete(first.id)))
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

-- Each puts its frame in its size at its kept place (useSaved), else at its first place
function UI.resetQuestTimerPosition(useSaved)
	local f = W.questTimers
	if not f then return end
	H.placeOnScreen(f, useSaved and "questTimerPoint", "questTimerScale", UI.FIRST_PLACES.timers)
end

function UI.resetHudPosition(useSaved)
	if not W.hud then return end
	H.placeOnScreen(W.hud, useSaved and "hudPoint", "hudScale", UI.FIRST_PLACES.hud)
end

local function updateTrackerHUDVisibility()
	if not W.hud then return end
	local hideForCombat = isPlayerInCombat() and ns.db and ns.db.hideHudInCombat ~= false
	-- TomTom's arrow replaces our compass when the player chose it (Core.usingTomTom)
	-- In Edit Mode it shows also with nowhere to go and in a fight
	local show = ns.db and ns.db.showTrackerHUD == true and not Core.usingTomTom()
		and (S.editing or (ns.activeTarget ~= nil and not hideForCombat))
	W.hud:SetShown(show and true or false)
end

-- The game's Edit Mode opened or closed (EditMode.lua): an example stands where there is nothing to show
function UI.setEditing(on)
	S.editing = on == true
	updateTrackerHUDVisibility()
	if S.editing and W.hud and W.hud:IsShown() and not ns.activeTarget then H.writeSample(W.hud) end
	H.updateQuestTimerFrame()
end

function UI.setCombatState(inCombat)
	S.inCombat = inCombat == true
	if not S.inCombat and S.miniClickPending then
		H.syncMinimapRightClick()
	end
	if not S.inCombat and S.mapPlacePending then
		S.mapPlacePending = nil
		UI.applyMapPlace()
	end
	if not S.inCombat and S.bossClicksPending then
		S.bossClicksPending = nil
		if W.bossLayer then W.bossLayer._state = nil end
	end
	updateTrackerHUDVisibility()
	H.updateQuestTimerFrame() -- "out of a fight" of Edit Mode
end

-- ---------------------------------------------------------------------------------------------
-- The World Map's window: its size, its place, and how far one sees through it while the player moves

function UI.applyMapScale()
	if not WorldMapFrame or not ns.db then return end
	if InCombatLockdown and InCombatLockdown() then return end
	local isMax = WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
	if isMax then
		WorldMapFrame:SetScale(1.0)
	else
		WorldMapFrame:SetScale(ns.db.mapScale or 1.0)
	end
	H.placeMap()
	H.scheduleZoneBarPosition()
end

-- One unit of the map's window in units of the screen
function H.getMapUnit()
	local map = WorldMapFrame.GetEffectiveScale and num(WorldMapFrame:GetEffectiveScale()) or 1
	local screen = UIParent.GetEffectiveScale and num(UIParent:GetEffectiveScale()) or 1
	return (map > 0 and screen > 0) and map / screen or 1
end

-- In combat the game does not let an addon move a protected frame
function H.isMapHeld()
	return InCombatLockdown and InCombatLockdown() and WorldMapFrame.IsProtected and WorldMapFrame:IsProtected() and true or false
end

-- The large map has no other place. Another addon that moves the map has made it movable before us: then its place is not
-- ours to change.
function H.canMoveMap()
	if not ns.db or not ns.db.moveMap or (WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()) then return false end
	if S.mapMover == nil then
		if H.isMapHeld() then return false end
		S.mapMover = not WorldMapFrame:IsMovable()
		if S.mapMover then WorldMapFrame:SetMovable(true) end
	end
	return S.mapMover
end

function H.setMapPoint(...)
	S.mapPlacing = true
	WorldMapFrame:ClearAllPoints()
	WorldMapFrame:SetPoint(...)
	S.mapPlacing = false
end

-- Puts the map where the player left it: db.mapPoint = its upper left corner, from the one of the screen. The game puts it
-- back to its own place each time it opens or changes its size; a smaller screen, or a wider map, keeps it in sight.
-- In a fight the window's size can be secret: then it goes where it was let go.
function H.placeMap()
	local at = ns.db and ns.db.mapPoint
	if not at or S.mapDragging then return end
	if H.isMapHeld() then
		S.mapPlacePending = true
		return
	end
	if not H.canMoveMap() then return end
	local unit, x, y = H.getMapUnit(), at[1], at[2]
	local w, h = num(WorldMapFrame:GetWidth()), num(WorldMapFrame:GetHeight())
	if w and h then
		x = math.max(0, math.min(x, UIParent:GetWidth() - w * unit))
		y = math.min(0, math.max(y, h * unit - UIParent:GetHeight()))
	end
	H.setMapPoint("TOPLEFT", UIParent, "TOPLEFT", x / unit, y / unit)
end

-- After a change of the setting, or a reset: the player's place, or the one the game gave the map last
function UI.applyMapPlace()
	if not WorldMapFrame then return end
	H.syncMapDrag()
	if ns.db.moveMap and ns.db.mapPoint then
		H.placeMap()
	elseif S.mapMover and S.mapGamePoint and not (WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()) then
		if H.isMapHeld() then
			S.mapPlacePending = true
			return
		end
		local p, scale = S.mapGamePoint, num(WorldMapFrame:GetScale()) or 1
		H.setMapPoint(p[1], p[2], p[3], p[4] / scale, p[5] / scale)
	end
	H.scheduleZoneBarPosition()
end

function H.startMapDrag()
	if H.isMapHeld() or not H.canMoveMap() then return end
	S.mapDragging = true
	WorldMapFrame:SetClampedToScreen(true)
	WorldMapFrame:StartMoving()
end

function H.stopMapDrag()
	if not S.mapDragging then return end
	WorldMapFrame:StopMovingOrSizing()
	WorldMapFrame:SetClampedToScreen(false)
	WorldMapFrame:SetUserPlaced(false) -- the game keeps no place of its own for it
	S.mapDragging = nil
	local unit = H.getMapUnit()
	local left, top = num(WorldMapFrame:GetLeft()), num(WorldMapFrame:GetTop())
	if left and top then
		ns.db.mapPoint = { left * unit, top * unit - UIParent:GetHeight() }
	end
	H.placeMap()
	H.scheduleZoneBarPosition()
end

-- WoW Forever's title bar has nothing to take hold of: an area without a picture, below the bar's own buttons
function H.syncMapDrag()
	local border = WorldMapFrame.BorderFrame
	if ns.isClassicEra or not border then return end
	local can = H.canMoveMap()
	if can and not W.mapDrag then
		local area = CreateFrame("Frame", nil, border)
		area:SetFrameLevel(border:GetFrameLevel())
		area:SetPoint("TOPLEFT", 60, 0)
		area:SetPoint("TOPRIGHT", -64, 0)
		area:SetHeight(22)
		area:EnableMouse(true)
		area:RegisterForDrag("LeftButton")
		area:SetScript("OnDragStart", H.startMapDrag)
		area:SetScript("OnDragStop", H.stopMapDrag)
		W.mapDrag = area
	end
	if W.mapDrag then W.mapDrag:SetShown(can) end
end

function H.hookMapPlace()
	if hooksecurefunc then
		hooksecurefunc(WorldMapFrame, "SetPoint", function(_, point, to, toPoint, x, y)
			if S.mapPlacing or (WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()) then return end
			x, y = num(x), num(y)
			if x and y then
				local scale = num(WorldMapFrame:GetScale()) or 1
				S.mapGamePoint = { point, to, toPoint, x * scale, y * scale }
			end
			H.placeMap()
		end)
	end
	-- With the Quest Log folded or open the map has another width
	WorldMapFrame:HookScript("OnSizeChanged", H.placeMap)
	-- Classic Era has a button on the title bar, with a lock and a reset of its own in its menu
	if ns.isClassicEra and WorldMapTitleButton then
		WorldMapTitleButton:HookScript("OnDragStart", H.startMapDrag)
		WorldMapTitleButton:HookScript("OnDragStop", H.stopMapDrag)
		if hooksecurefunc and WorldMapTitleDropdown_Reset then
			hooksecurefunc("WorldMapTitleDropdown_Reset", function()
				ns.db.mapPoint = nil
				UI.applyMapPlace()
			end)
		end
	end
end

-- WoW Forever has a setting of its own for this (the CVar mapFade), and we switch that one. Classic Era has none.
function H.isMapFadeOn()
	if ns.isClassicEra then return ns.db.fadeWhileMoving == true end
	local ok, on = pcall(GetCVarBool, "mapFade")
	return ok and on == true
end

function H.setMapFade(on)
	if ns.isClassicEra then
		ns.db.fadeWhileMoving = on
	else
		pcall(C_CVar and C_CVar.SetCVar or SetCVar, "mapFade", on and "1" or "0")
	end
end

function H.setMapAlpha(alpha)
	S.mapAlphaBusy = true
	WorldMapFrame:SetAlpha(alpha)
	S.mapAlphaBusy = false
end

-- S.mapAlpha = what we hold the map at; nil while it is not ours. S.mapAlphaFull = what it goes back to.
function H.stepMapFade(elapsed)
	local faded = S.fadeShownUntil and GetTime() < S.fadeShownUntil
	if not faded then
		S.fadeShownUntil = nil
		local over = WorldMapFrame:IsMouseOver()
		faded = IsPlayerMoving and IsPlayerMoving() and (ns.isSecret(over) or not over) and H.isMapFadeOn()
	end
	if not S.mapAlpha then
		if not faded then return end
		-- Classic Era's map has an opacity of its own
		S.mapAlphaFull = ns.isClassicEra and num(WorldMapFrame:GetAlpha()) or 1
		S.mapAlpha = S.mapAlphaFull
	end
	local to = faded and math.min(ns.db.mapFadeAlpha, S.mapAlphaFull) or S.mapAlphaFull
	local rest = to - S.mapAlpha
	S.mapAlpha = math.abs(rest) < 0.02 and to or S.mapAlpha + rest * math.min(1, elapsed * 10)
	H.setMapAlpha(S.mapAlpha)
	if not faded and S.mapAlpha == to then S.mapAlpha = nil end
end

function H.endMapFade()
	if not S.mapAlpha then return end
	H.setMapAlpha(S.mapAlphaFull)
	S.mapAlpha, S.fadeShownUntil = nil, nil
end

function H.buildFadeWatcher()
	local f = CreateFrame("Frame", nil, WorldMapFrame)
	f:SetScript("OnUpdate", function(_, elapsed) H.stepMapFade(elapsed) end)
	W.fadeWatcher = f
	-- WoW Forever sets the map's opacity itself on every frame, for its own fade to one half
	if hooksecurefunc then
		hooksecurefunc(WorldMapFrame, "SetAlpha", function(_, alpha)
			if S.mapAlphaBusy or not S.mapAlpha then return end
			if ns.isClassicEra then S.mapAlphaFull = num(alpha) or 1 end
			H.setMapAlpha(S.mapAlpha)
		end)
	end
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
	H.themeArt(border, "hud")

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
end

function UI.refreshAll()
	H.showCoordsBar()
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
	H.refreshPanel()
	if W.hud then H.applyHudArrowStyle(W.hud) end
	updateTrackerHUDVisibility()
	H.updateQuestTimerFrame()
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

-- The game's own page of a quest lies under our panel: when the game opens it, the panel makes way
local function hookBlizzQuestDetails()
	if not hooksecurefunc then return end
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

-- ---------------------------------------------------------------------------------------------
-- The map of the dungeon the player is in, with its bosses. The game has no map for the old dungeons, only Blizzard's
-- drawings of them (ns.DUNGEON_MAPS): we lay the drawing over the World Map. Another addon that does so (FlareUI) goes
-- first: then we stay away and only put our marks on its drawing, which we know by its first file. Who is dead, and the
-- bosses' faces, come from Dungeon Book Forever's run.

local DUNGEON_MAP = { width = 1002, height = 668, file = 256, strip = 28, corner = 36, level = 9000, every = 0.25, pin = 28, maybe = 0.55 }

-- The number of the file a texture shows, nil for anything else
function H.getTextureFile(region)
	local get = region.GetTextureFileID or region.GetTexture
	if not get then return nil end
	local ok, file = pcall(get, region)
	if not ok or ns.isSecret(file) then return nil end
	if type(file) == "string" and GetFileIDFromPath then file = GetFileIDFromPath(file) end
	return type(file) == "number" and file or nil
end

-- The first texture of another addon's drawing on the map, and its file
function H.findDungeonDrawing()
	local container = getCanvasContainer()
	if not container then return nil end
	if not S.drawingFiles then
		S.drawingFiles = {}
		for _, floors in pairs(ns.DUNGEON_MAPS) do
			for _, floor in ipairs(floors) do S.drawingFiles[floor[1]] = true end
		end
	end
	local canvas = getCanvas()
	local function look(frame, depth)
		for _, region in ipairs({ frame:GetRegions() }) do
			local file = H.getTextureFile(region)
			if file and S.drawingFiles[file] and region:IsShown() then return region, file end
		end
		if depth == 0 then return nil end
		for _, child in ipairs({ frame:GetChildren() }) do
			if child ~= canvas and child ~= W.dungeonCover and not (child.IsForbidden and child:IsForbidden()) and child:IsShown() then
				local region, file = look(child, depth - 1)
				if region then return region, file end
			end
		end
	end
	return look(container, 2)
end

-- Addons whose dungeon map does not lie where we look for a drawing
function H.hasOtherDungeonMap()
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not loaded then return false end
	if loaded("Leatrix_Maps") and type(LeaMapsDB) == "table" and LeaMapsDB.ShowDungeonMaps == "On" then return true end
	return loaded("ForeverDungeonJournal") and type(ForeverDungeonJournalDB) == "table"
		and ForeverDungeonJournalDB.worldMapOverlay ~= false or false
end

-- The instance the player is in, nil outside. While the game keeps it secret, the last one known.
function H.getInstanceID()
	if not IsInInstance or not GetInstanceInfo then return nil end
	local inside = IsInInstance()
	if ns.isSecret(inside) then return S.instanceID end
	local id = inside and select(8, GetInstanceInfo()) or nil
	if ns.isSecret(id) then return S.instanceID end
	S.instanceID = type(id) == "number" and id or nil
	return S.instanceID
end

-- The map the game opens for the player: inside an old dungeon it has none and shows the whole world
function H.isPlayersMap(mapID)
	local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or ns.isSecret(id) or not id then
		id = C_Map.GetFallbackWorldMapID and C_Map.GetFallbackWorldMapID() or 947
	end
	return mapID == id
end

-- What the game calls the place the player stands in; nil while it keeps that secret
function H.getRoomNames()
	local names = {}
	for _, get in ipairs({ GetMinimapZoneText or false, GetSubZoneText or false }) do
		local name = get and get()
		if ns.isSecret(name) then return nil end
		if type(name) == "string" then
			name = name:gsub("^%s+", ""):gsub("%s+$", "")
			if name ~= "" then names[#names + 1] = name end
		end
	end
	return names
end

-- The game gives no position inside a dungeon, only the name of the room. Many passages have none: there the last room
-- counts, until the next one. S.roomPlaces = where it lies on the drawings, S.roomNow = the player is still in it.
function H.noteRoom()
	local inst = H.getInstanceID()
	if S.roomInst ~= inst then
		-- Another dungeon, or the same one anew: neither the room nor the floor of the last visit counts
		S.roomInst, S.roomName, S.roomPlaces, S.roomNow, S.dungeonFloorInst = inst, nil, nil, nil, nil
	end
	local rooms = inst and ns.DUNGEON_ROOMS[inst]
	local names = rooms and H.getRoomNames()
	if not names then return end
	S.roomNow = false
	for _, name in ipairs(names) do
		local places = rooms[name:lower()]
		if places then
			S.roomName, S.roomPlaces, S.roomNow = name, places, true
			return
		end
	end
end
UI.noteRoom = H.noteRoom

-- Opens the floor the player stands on; a room that several floors have, or none, changes nothing
function H.followRoom(floors)
	if S.dungeonFloorPicked then return end
	local names = H.getRoomNames() or {}
	names[#names + 1] = S.roomName
	for _, name in ipairs(names) do
		local room, found = name:lower(), nil
		for i, floor in ipairs(floors) do
			for _, here in ipairs(floor.rooms or {}) do
				if here:lower() == room then
					if i == S.dungeonFloor then return end
					if not found or floor[2]:lower() == room then found = i end
				end
			end
		end
		if found then
			S.dungeonFloor = found
			return
		end
	end
end

function H.pickDungeonFloor(step)
	local floors = W.dungeonCover and W.dungeonCover._floors
	local to = (S.dungeonFloor or 1) + step
	if not floors or not floors[to] then return end
	S.dungeonFloor, S.dungeonFloorPicked = to, true
	H.updateDungeonDrawing()
end

-- The world, or the dungeon, until the map shows another zone
function H.toggleDungeonMap()
	S.dungeonMapOn = not S.dungeonMapOn and WorldMapFrame:GetMapID() or false
	H.updateDungeonDrawing()
end

function H.buildDungeonCover()
	local container = getCanvasContainer()
	local cover = CreateFrame("Frame", nil, container)
	cover:SetAllPoints(container)
	cover:SetFrameLevel(DUNGEON_MAP.level + 1)
	cover:SetScript("OnSizeChanged", function() W.dungeonWatch._wait = 0 end)
	cover:Hide()

	-- What lies over the world's map. On WoW Forever the game's button that folds the Quest Log stands in the lower right
	-- corner, below our level: that corner stays free, so the rock is a large part and a strip that ends short of it.
	local corner = ns.isClassicEra and 0 or DUNGEON_MAP.corner
	cover._corner, cover._parts = corner, {}
	for i = 1, corner > 0 and 2 or 1 do
		local part = CreateFrame("Frame", nil, cover)
		if i == 1 then
			part:SetPoint("TOPLEFT")
			part:SetPoint("BOTTOMRIGHT", 0, corner)
		else
			part:SetPoint("TOPLEFT", cover, "BOTTOMLEFT", 0, corner)
			part:SetPoint("BOTTOMRIGHT", -corner, 0)
		end
		part:SetFrameLevel(DUNGEON_MAP.level)
		part:EnableMouse(true)
		part:EnableMouseWheel(true)
		part:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then H.toggleDungeonMap() end end)
		part:SetScript("OnMouseWheel", function(_, delta) H.pickDungeonFloor(-delta) end)
		local rock = part:CreateTexture(nil, "BACKGROUND")
		rock:SetAllPoints()
		rock:SetTexture(ROCK_BG, "REPEAT", "REPEAT")
		if rock.SetHorizTile then rock:SetHorizTile(true) end
		if rock.SetVertTile then rock:SetVertTile(true) end
		rock:SetVertexColor(0.45, 0.42, 0.38)
		cover._parts[i] = part
	end

	-- 12 files, four in a row; the last ones of a row and of a column are larger than the drawing
	local page = CreateFrame("Frame", nil, cover)
	page:SetSize(DUNGEON_MAP.width, DUNGEON_MAP.height)
	cover._page, cover._tiles = page, {}
	for i = 1, 12 do
		local x, y = (i - 1) % 4 * DUNGEON_MAP.file, math.floor((i - 1) / 4) * DUNGEON_MAP.file
		local w, h = math.min(DUNGEON_MAP.file, DUNGEON_MAP.width - x), math.min(DUNGEON_MAP.file, DUNGEON_MAP.height - y)
		local tile = page:CreateTexture(nil, "ARTWORK")
		tile:SetSize(w, h)
		tile:SetPoint("TOPLEFT", x, -y)
		tile:SetTexCoord(0, w / DUNGEON_MAP.file, 0, h / DUNGEON_MAP.file)
		cover._tiles[i] = tile
	end

	-- In the strip above the drawing: world or dungeon, and the floors
	local toggle = makeCamelotButton(container, 110, 22, " ", H.toggleDungeonMap)
	toggle:SetPoint("TOPLEFT", ns.isClassicEra and 8 or 40, -3)
	toggle:SetFrameLevel(DUNGEON_MAP.level + 50)
	W.dungeonToggle = toggle

	local function arrow(art, step, x)
		local b = CreateFrame("Button", nil, cover)
		b:SetSize(24, 24)
		b:SetPoint("LEFT", toggle, "RIGHT", x, 0)
		b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "-Up")
		b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "-Down")
		b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "-Disabled")
		b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		b:SetScript("OnClick", function() H.pickDungeonFloor(step) end)
		return b
	end
	cover._prev, cover._next = arrow("PrevPage", -1, 10), arrow("NextPage", 1, 36)
	cover._floorText = makeText(cover, 12, FONT, C_TITLE[1], C_TITLE[2], C_TITLE[3])
	cover._floorText:SetPoint("LEFT", cover._next, "RIGHT", 6, 0)
	cover._roomText = makeText(cover, 12, FONT, C_PARCH[1], C_PARCH[2], C_PARCH[3])

	if W.mapBtn then W.mapBtn:SetFrameLevel(DUNGEON_MAP.level + 60) end
	W.dungeonCover = cover
	return cover
end

-- A drawing is on the map: what belongs to the world under it is quiet
function H.setDungeonDrawing(on)
	if S.dungeonDrawing == on then return end
	S.dungeonDrawing = on
	H.showCoordsBar()
end

function H.showCoordsBar()
	if W.coordsBar and ns.db then
		W.coordsBar:SetShown(ns.isClassicEra and ns.db.showCoords == true and not S.dungeonDrawing)
	end
end

function H.hideDungeonMap()
	if not W.dungeonCover then return end
	W.dungeonCover:Hide()
	W.dungeonToggle:Hide()
end

function H.layDungeonMap(floors)
	local cover = W.dungeonCover or H.buildDungeonCover()
	local on = S.dungeonMapOn and true or false
	local label = W.dungeonToggle._label or W.dungeonToggle
	label:SetText(T(on and L("Dünya Haritası", "World Map") or L("Zindan Haritası", "Dungeon Map")))
	W.dungeonToggle:Show()
	cover:SetShown(on)
	if not on then return end

	-- In a fight the window's size can be secret: the last one known does then
	local w, h = cover:GetSize()
	if not ns.isSecret(w) and not ns.isSecret(h) and w and h and w > 0 and h > DUNGEON_MAP.strip then
		cover._scale = math.min((w - cover._corner) / DUNGEON_MAP.width, (h - DUNGEON_MAP.strip) / DUNGEON_MAP.height)
	end
	local scale = cover._scale or 0.5
	cover._page:SetScale(scale)
	cover._page:ClearAllPoints()
	cover._page:SetPoint("TOP", cover, "TOP", -cover._corner / 2 / scale, -DUNGEON_MAP.strip / scale)

	local floor = floors[S.dungeonFloor]
	cover._floors = floors
	if cover._floor ~= floor then
		cover._floor = floor
		for i, tile in ipairs(cover._tiles) do
			tile:SetTexture(floor.odd and floor.odd[i] or floor[1] + ns.DUNGEON_TILE_ORDER[i])
		end
	end
	local many = #floors > 1
	cover._prev:SetShown(many)
	cover._next:SetShown(many)
	cover._prev:SetEnabled(S.dungeonFloor > 1)
	cover._next:SetEnabled(S.dungeonFloor < #floors)
	cover._floorText:SetText(many and T(string.format("%s  (%d/%d)", floor[2], S.dungeonFloor, #floors)) or "")

	local room = ns.db.showDungeonRoom and S.roomName
	cover._roomText:SetText(room and T((S.roomNow and L("Yeriniz: ", "You are in: ") or L("Son oda: ", "Last room: ")) .. room) or "")
	cover._roomText:ClearAllPoints()
	cover._roomText:SetPoint("LEFT", many and cover._floorText or W.dungeonToggle, "RIGHT", 16, 0)
end

-- Shows, changes or hides our drawing. Returns the first texture of the drawing on the map, ours or another's, and its file.
function H.updateDungeonMap()
	local inst = ns.db and H.getInstanceID()
	local tile, file = nil, nil
	if inst then
		tile, file = H.findDungeonDrawing()
		if tile then S.otherDungeonMap = true end
	end
	local floors = inst and ns.db.showDungeonMap and not S.otherDungeonMap and ns.DUNGEON_MAPS[inst]
	if not floors or (floors.foreverOnly and ns.isClassicEra) or H.hasOtherDungeonMap() then
		H.hideDungeonMap()
		return tile, file
	end
	if S.dungeonFloorInst ~= inst then
		S.dungeonFloorInst, S.dungeonFloor, S.dungeonFloorPicked, S.dungeonMapOn = inst, 1, nil, nil
	end
	-- The map opens on the dungeon. Once it shows another zone, the player wants to see that zone.
	local mapID = WorldMapFrame:GetMapID()
	if S.dungeonMapOn == nil then
		S.dungeonMapOn = H.isPlayersMap(mapID) and mapID or false
	elseif S.dungeonMapOn ~= mapID then
		S.dungeonMapOn = false
	end
	H.followRoom(floors)
	H.layDungeonMap(floors)
	if not S.dungeonMapOn then return nil end
	return W.dungeonCover._tiles[1], floors[S.dungeonFloor][1]
end

-- The bosses of the Dungeon Book's run in this instance; nil without the Book, or when its run is of another dungeon
function H.getRunBosses(inst)
	local api = Core.getDungeonBookAPI()
	if not api or type(api.getActiveRun) ~= "function" then return nil end
	local ok, run = pcall(api.getActiveRun)
	if not ok or type(run) ~= "table" or tonumber(run.instanceID) ~= inst then return nil end
	return type(run.bosses) == "table" and run.bosses or nil
end

-- who = { encounter ID or 0, name [, NPC ID] }
function H.findRunBoss(bosses, who)
	local function plain(name) return (tostring(name or ""):lower():gsub("[^%a]", "")) end
	for _, b in ipairs(bosses or {}) do
		if (who[1] > 0 and b.encounterId == who[1]) or (who[3] and b.npcId == who[3]) or plain(b.name) == plain(who[2]) then
			return b
		end
	end
	return nil
end

function H.showBossPinTip(pin)
	if not GameTooltip then return end
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	for _, e in ipairs(pin._bosses) do
		local b = e.run
		if b and b.killed then
			GameTooltip:AddDoubleLine(T(e.name), T(L("Öldü", "Dead")), 0.62, 0.62, 0.62, 1, 0.25, 0.2)
		else
			local lvl = b and tonumber(b.level)
			GameTooltip:AddDoubleLine(T(e.name), lvl and T(string.format(L("Seviye %d", "Level %d"), lvl)) or " ",
				C_TITLE[1], C_TITLE[2], C_TITLE[3], 1, 1, 1)
		end
	end
	if pin._maybe and not pin._cross:IsShown() then
		GameTooltip:AddLine(T(L("Burada olabilir", "May be here")), 1, 0.82, 0)
	end
	if pin._takes then GameTooltip:AddLine(T(L("Tıkla: düşen eşyalar", "Click: loot")), 0.62, 0.62, 0.62) end
	GameTooltip:Show()
end

-- What the bosses of a mark drop, in Dungeon Book Forever's window beside the mark. A Book without that window, or without
-- the loot of these bosses, opens on the dungeon the player is in.
function H.openBossLoot(pin)
	local api = Core.getDungeonBookAPI()
	if not api then return end
	if GameTooltip then GameTooltip:Hide() end
	local bosses = {}
	for i, e in ipairs(pin._bosses) do
		local b = e.run or {}
		bosses[i] = { encounterId = e.who[1] > 0 and e.who[1] or b.encounterId, npcId = e.who[3] or b.npcId, name = e.name }
	end
	if type(api.showBossLoot) == "function" then
		local ok, shown = pcall(api.showBossLoot, W.bossLayer._inst, bosses, pin)
		if ok and shown then
			S.bossLootShown = true
			return
		end
	end
	if type(api.open) == "function" then pcall(api.open) end
end

function H.hideBossLoot()
	if not S.bossLootShown then return end
	S.bossLootShown = nil
	local api = Core.getDungeonBookAPI()
	if api and type(api.hideBossLoot) == "function" then pcall(api.hideBossLoot) end
end

-- A left-click on a boss is ours, when there is a Book to open; the other buttons go on to the map under the mark (there a
-- right-click goes back to the world). The game lets an addon say so out of combat only: until then a mark on another
-- addon's drawing takes no clicks, and one on ours answers both itself.
function H.setBossClicks(pin, own)
	local book = Core.getDungeonBookAPI() ~= nil
	if book and not pin._passes and pin.SetPassThroughButtons then
		if InCombatLockdown and InCombatLockdown() then
			S.bossClicksPending = true
		else
			pin._passes = pcall(pin.SetPassThroughButtons, pin, "RightButton", "MiddleButton", "Button4", "Button5")
		end
	end
	pin._takes = book and (pin._passes or own) or false
	pin:SetMouseClickEnabled(pin._takes)
	pin._light:SetShown(pin._takes)
end

function H.getBossPin(idx)
	local pin = W.bossLayer._pins[idx]
	if pin then return pin end
	pin = CreateFrame("Button", nil, W.bossLayer)
	pin:SetSize(DUNGEON_MAP.pin, DUNGEON_MAP.pin)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin:SetScript("OnClick", function(self, button)
		if button == "LeftButton" then H.openBossLoot(self) else H.toggleDungeonMap() end
	end)

	local bg = pin:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(25, 25)
	bg:SetPoint("CENTER")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

	local face = pin:CreateTexture(nil, "ARTWORK")
	face:SetSize(22, 22)
	face:SetPoint("CENTER")
	pin._face = face

	local ring = pin:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetSize(50, 50)
	ring:SetPoint("TOPLEFT", -1.5, 1.5)
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	pin._ring = ring

	local cross = pin:CreateTexture(nil, "OVERLAY", nil, 2)
	cross:SetSize(26, 26)
	cross:SetPoint("CENTER")
	cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
	cross:Hide()
	pin._cross = cross

	local light = pin:CreateTexture(nil, "HIGHLIGHT")
	light:SetSize(34, 34)
	light:SetPoint("CENTER")
	light:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	light:SetBlendMode("ADD")
	pin._light = light

	pin:SetScript("OnEnter", H.showBossPinTip)
	pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
	W.bossLayer._pins[idx] = pin
	return pin
end

-- The boss's face, or the game's skull without the Book
function H.setBossFace(tex, displayId)
	if type(displayId) == "number" and displayId > 0 and SetPortraitTextureFromCreatureDisplayID
		and pcall(SetPortraitTextureFromCreatureDisplayID, tex, displayId) then return end
	tex:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
end

-- Lays a frame of ours over a drawing, ours or another addon's, as a child of the drawing's own frame: it goes, moves and
-- scales with it. Returns the size of the drawing and of one of its pixels.
function H.layOnDrawing(layer, tile, above)
	local page = tile:GetParent()
	layer:SetParent(page)
	layer:SetFrameLevel(math.min(DUNGEON_MAP.level + 35, page:GetFrameLevel()) + above)
	layer:ClearAllPoints()
	layer:SetPoint("TOPLEFT", tile, "TOPLEFT")
	local tw = tile:GetWidth()
	local k = (not ns.isSecret(tw) and type(tw) == "number" and tw > 0) and tw / DUNGEON_MAP.file or 1
	local w, h = DUNGEON_MAP.width * k, DUNGEON_MAP.height * k
	layer:SetSize(w, h)
	return w, h, k
end

-- The ring of the game's own minimap ping around the room the player is in: it beats while the player is there, and is
-- faint when that was the last room with a name
function H.buildRoomLayer(tile)
	local layer = CreateFrame("Frame", nil, tile:GetParent())
	local ring = layer:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\Ping\\ping4")
	ring:SetBlendMode("ADD")
	layer._ring = ring
	local beat = ring.CreateAnimationGroup and ring:CreateAnimationGroup()
	if beat and beat.SetLooping and beat.CreateAnimation then
		beat:SetLooping("BOUNCE")
		local fade = beat:CreateAnimation("Alpha")
		if fade and fade.SetFromAlpha then
			fade:SetFromAlpha(1)
			fade:SetToAlpha(0.45)
			fade:SetDuration(0.9)
			layer._beat = beat
		end
	end
	-- A hidden animation can stop: the map opened again starts it anew
	layer:SetScript("OnShow", function() if S.roomNow and layer._beat then layer._beat:Play() end end)
	W.roomLayer = layer
	return layer
end

function H.updateRoomMark(tile, file)
	local layer = W.roomLayer
	local place = tile and ns.db.showDungeonRoom and S.roomPlaces and S.roomPlaces[file]
	if not place then
		if layer then
			layer._place = nil
			layer:Hide()
		end
		return
	end
	if layer and layer._tile == tile and layer._place == place and layer._now == S.roomNow then return end
	layer = layer or H.buildRoomLayer(tile)
	layer._tile, layer._place, layer._now = tile, place, S.roomNow
	local w, h, k = H.layOnDrawing(layer, tile, 4)
	local ring = layer._ring
	-- The ring is smaller than its texture; around a small room it still has to be seen
	ring:SetSize(math.max(place[3] * w * 1.25, 56 * k), math.max(place[4] * h * 1.25, 56 * k))
	ring:ClearAllPoints()
	ring:SetPoint("CENTER", layer, "TOPLEFT", place[1] * w, -place[2] * h)
	ring:SetAlpha(S.roomNow and 1 or 0.4)
	layer:Show()
	if layer._beat then
		if S.roomNow then layer._beat:Play() else layer._beat:Stop() end
	end
end

function H.paintBossPins(tile, file, bosses)
	local layer = W.bossLayer
	if not layer then
		layer = CreateFrame("Frame", nil, tile:GetParent())
		layer._pins = {}
		W.bossLayer = layer
	end
	local w, h = H.layOnDrawing(layer, tile, 5)

	local places = {}
	for _, place in ipairs(ns.BOSS_PINS[file]) do
		if not (place.foreverOnly and not ns.isForever or place.eraOnly and ns.isForever) then places[#places + 1] = place end
	end
	local own = W.dungeonCover ~= nil and tile == W.dungeonCover._tiles[1]
	layer._inst = ns.BOSS_PINS[file].inst
	for i, place in ipairs(places) do
		local pin = H.getBossPin(i)
		local display, known, dead = nil, 0, 0
		pin._bosses = {}
		for j = 3, #place do
			local b = H.findRunBoss(bosses, place[j])
			pin._bosses[#pin._bosses + 1] = { name = place[j][2], who = place[j], run = b }
			if b then
				known = known + 1
				if b.killed then dead = dead + 1 end
				display = display or b.displayId
			end
		end
		-- Several bosses in one place: the X comes when none of them is left
		local over = known > 0 and dead == known
		H.setBossFace(pin._face, display)
		if pin._face.SetDesaturated then pin._face:SetDesaturated(over) end
		pin._cross:SetShown(over)
		pin._maybe = place.maybe -- one of several places where he can be: a fainter mark
		pin:SetAlpha(place.maybe and DUNGEON_MAP.maybe or 1)
		H.setBossClicks(pin, own)
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", layer, "TOPLEFT", place[1] * w, -place[2] * h)
		pin:Show()
	end
	for i = #places + 1, #layer._pins do layer._pins[i]:Hide() end
	layer:Show()
end

function H.updateBossPins(tile, file)
	local layer = W.bossLayer
	local places = tile and ns.db.showBossPins and ns.BOSS_PINS[file]
	if not places or (layer and layer._file ~= file) then H.hideBossLoot() end
	if not places then
		if layer then
			layer._state = nil
			layer:Hide()
		end
		return
	end
	local bosses = H.getRunBosses(places.inst)
	local state = file .. ":" .. (bosses and "" or "-")
	for _, b in ipairs(bosses or {}) do state = state .. (b.killed and "x" or "o") end
	if layer and layer._tile == tile and layer._state == state then return end
	H.paintBossPins(tile, file, bosses)
	W.bossLayer._tile, W.bossLayer._file, W.bossLayer._state = tile, file, state
end

function H.updateDungeonDrawing()
	H.noteRoom()
	local tile, file = H.updateDungeonMap()
	H.setDungeonDrawing(tile ~= nil)
	H.updateRoomMark(tile, file)
	H.updateBossPins(tile, file)
end

-- Another addon's drawing comes, goes and changes its floor without telling anyone, and so does the room the player is in:
-- we look while the map is open
function H.watchDungeonDrawing()
	local watch = CreateFrame("Frame", nil, WorldMapFrame)
	watch._wait = 0
	watch:SetScript("OnShow", function(self)
		self._wait = 0
		S.dungeonMapOn, S.dungeonFloorPicked = nil, nil
	end)
	watch:SetScript("OnUpdate", function(self, elapsed)
		self._wait = self._wait - elapsed
		if self._wait > 0 then return end
		self._wait = DUNGEON_MAP.every
		H.updateDungeonDrawing()
	end)
	watch:Show()
	W.dungeonWatch = watch
end

function UI.init()
	if S.worldMapHooked then return end
	S.worldMapHooked = true

	H.hookTaxiTooltip()
	buildTrackerHUD()
	buildQuestTimerFrame()
	if ns.Snap then ns.Snap.add(W.hud); ns.Snap.add(W.questTimers) end
	if ns.EditMode then ns.EditMode.init(W.hud, W.questTimers) end
	buildMinimapButton()
	H.buildMinimapPins()

	if not WorldMapFrame then return end
	H.hookMapPlace()
	H.buildFadeWatcher()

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
	hookBlizzQuestDetails()
	H.buildQuestPageButtons()
	H.watchDungeonDrawing()

	WorldMapFrame:HookScript("OnShow", function()
		H.refreshFonts()
		Core.hookFogOfWar()
		if not S.pendingScrollQuestId and Core.getFocusedQuestID then
			local fqid = Core.getFocusedQuestID()
			if fqid then S.pendingScrollQuestId = fqid end
		end
		UI.applyMapScale()
		H.syncMapDrag()
		UI.scheduleRefresh()
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function() pcall(H.autoOpenPanelWithMap) end)
		else
			pcall(H.autoOpenPanelWithMap)
		end
	end)
	WorldMapFrame:HookScript("OnHide", function()
		S.contBatchGen = (S.contBatchGen or 0) + 1
		S.panelJob, S.panelSlice = nil, nil
		if H.closeQuestContextMenu then H.closeQuestContextMenu() end
		S.reopenWithQuestLog = nil
		S.dungeonCard = false
		S.trackerSelectedQuestId = nil
		S.pendingScrollQuestId = nil
		S.forceQuestsTabOnce = false
		if W.menu then W.menu:Hide() end
		H.stopMapDrag()
		H.endMapFade()
		H.hideBossLoot()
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
			local canWait = C_Timer and C_Timer.After and true or false
			-- opening: called while the game opens the map. The panel only takes its place then; making its window for the
			-- first time and filling it wait for the next frame
			local function syncOnQuestLogShow(opening)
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
					if opening and not W.menu then return end
					S.reopenWithQuestLog = nil
					local m = buildMenu()
					positionMenu()
					m:Show()
					local tab = S.forceQuestsTabOnce and "quests" or (S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"))
					S.forceQuestsTabOnce = false
					setActiveTab(tab, nil, opening)
				end
			end
			syncOnQuestLogShow(canWait)
			if canWait then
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
				if W.dungeonWatch then W.dungeonWatch._wait = 0 end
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
				H.syncMapDrag()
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
				H.syncMapDrag()
				H.scheduleZoneBarPosition()
				local function syncAfterMin()
					if not WorldMapFrame or not WorldMapFrame.IsShown or not WorldMapFrame:IsShown() then return end
					if not ns.isClassicEra and S.reopenWithQuestLog and WorldMapFrame.QuestLog and WorldMapFrame.QuestLog:IsShown() then
						S.reopenWithQuestLog = nil
						local m = buildMenu()
						positionMenu()
						m:Show()
						-- The refresh asked for below fills it
						setActiveTab(S.activeTab or (Core.hasQuestTracker() and "quests" or "explore"), nil, true)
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
