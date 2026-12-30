local ADDON, ns = ...
local L, T = ns.L, ns.T

-- The game's Edit Mode (through LibEditMode in libs\LibEditMode, its own license) for what stays on the screen: the
-- navigation arrow and the quest timers. Each has a box there with its name, a place for each Edit Mode layout, the
-- magnets of Snap.lua, "when to show" and a size of its own. The places and sizes are UI.lua's, which works without this
-- file too (a client without Edit Mode, or the library failing): both are then dragged as before.
local EditMode = {}
ns.EditMode = EditMode

local lem             -- the library, once the boxes are in Edit Mode
local arrow, timers   -- the two frames
local waiting = false -- the dialog is to be filled again

-- Where the library's "Reset Position" puts each, in the frame's own units
local arrowReset, timersReset = {}, {}

function EditMode.layoutName()
	if not (lem and lem.GetActiveLayoutName) then return nil end
	local ok, name = pcall(lem.GetActiveLayoutName, lem)
	return ok and type(name) == "string" and name or nil
end

local function text(tr, en) return T(L(tr, en)) end

local function setReset(reset, first, scaleKey)
	local s = math.max(0.5, math.min(1.5, tonumber(ns.db[scaleKey]) or 1))
	reset.point, reset.x, reset.y = first[1], first[2] / s, first[3] / s
end

-- Both in their places and sizes (another layout, a new size)
function EditMode.place()
	if not ns.db then return end
	setReset(arrowReset, ns.UI.FIRST_PLACES.hud, "hudScale")
	setReset(timersReset, ns.UI.FIRST_PLACES.timers, "questTimerScale")
	ns.UI.resetHudPosition(true)
	ns.UI.resetQuestTimerPosition(true)
end

-- The dialog reads the frame again: not while the mouse is down, or the slider is built anew under the player's hand
local function refreshDialog(f)
	if waiting then return end
	waiting = true
	local function try()
		if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return C_Timer.After(0.1, try) end
		waiting = false
		pcall(lem.RefreshFrameSettings, lem, f)
	end
	C_Timer.After(0, try)
end

local function percent(v)
	v = math.floor((tonumber(v) or 0) + 0.5)
	return L("%" .. v, v .. "%")
end

local function sizeSetting(f, scaleKey)
	return {
		kind = lem.SettingType.Slider, name = text("Boyut", "Size"), default = 100, minValue = 50, maxValue = 150, valueStep = 5,
		formatter = percent,
		get = function() return math.floor((tonumber(ns.db[scaleKey]) or 1) * 100 + 0.5) end,
		set = function(_, v)
			ns.db[scaleKey] = (tonumber(v) or 100) / 100
			EditMode.place()
			refreshDialog(f)
		end,
	}
end

local function settingsButton()
	return { text = text("Navigator Forever ayarları", "Navigator Forever settings"), click = function() ns.UI.openSettings() end }
end

local function addArrow()
	arrow.editModeName = "Navigator Forever: " .. text("Yön Oku", "Arrow")
	lem:AddFrame(arrow, function(_, _, point, x, y)
		local s = arrow:GetScale() or 1 -- point, x, y are in the frame's own units
		ns.UI.keepPlace("hudPoint", { point, point, x * s, y * s })
	end, arrowReset)
	ns.Snap.attach(lem, arrow)
	lem:AddFrameSettings(arrow, {
		{
			-- The same setting as "Hide Navigation Arrow in Combat" in the settings
			kind = lem.SettingType.Dropdown, name = text("Ne zaman görünsün", "When to show"), default = "peace",
			desc = text("Gidilecek bir hedef varken. Düzenleme Modu'nda her zaman görünür.", "While there is somewhere to go. In Edit Mode it always shows."),
			values = {
				{ value = "always", text = text("Her zaman", "Always") },
				{ value = "peace", text = text("Savaş dışında", "Out of a fight") },
			},
			get = function() return ns.db.hideHudInCombat ~= false and "peace" or "always" end,
			set = function(_, v) ns.db.hideHudInCombat = v == "peace" end,
		},
		sizeSetting(arrow, "hudScale"),
	})
	lem:AddFrameSettingsButtons(arrow, { settingsButton() })
end

local function addTimers()
	timers.editModeName = "Navigator Forever: " .. text("Görev Süreleri", "Quest Timers")
	-- The library has put the window somewhere: keep it, hung by its top and its side
	lem:AddFrame(timers, function() ns.UI.keepTimerPlace() end, timersReset)
	ns.Snap.attach(lem, timers)
	lem:AddFrameSettings(timers, {
		{
			kind = lem.SettingType.Dropdown, name = text("Ne zaman görünsün", "When to show"), default = "always",
			desc = text("Süreli bir görev varken. Düzenleme Modu'nda her zaman görünür.", "While a quest is timed. In Edit Mode it always shows."),
			values = {
				{ value = "always", text = text("Her zaman", "Always") },
				{ value = "peace", text = text("Savaş dışında", "Out of a fight") },
				{ value = "outside", text = text("Zindan ve baskın dışında", "Outside dungeons and raids") },
			},
			get = function() return ns.db.questTimerWhen or "always" end,
			set = function(_, v)
				ns.db.questTimerWhen = v
				ns.UI.updateTimersOnly()
			end,
		},
		{
			-- Before the size: Reset To Default sets them in this order
			kind = lem.SettingType.Dropdown, name = text("Hizalama", "Alignment"), default = "RIGHT",
			desc = text("Küçültülünce pencerenin yerinde kalan kenarı.", "The edge that stays put when the window is minimized."),
			values = {
				{ value = "LEFT", text = text("Sol", "Left") },
				{ value = "CENTER", text = text("Orta", "Center") },
				{ value = "RIGHT", text = text("Sağ", "Right") },
			},
			get = function() return ns.db.questTimerAlign or "RIGHT" end,
			set = function(_, v)
				ns.db.questTimerAlign = v
				ns.UI.keepTimerPlace()
			end,
		},
		sizeSetting(timers, "questTimerScale"),
	})
	lem:AddFrameSettingsButtons(timers, { settingsButton() })
end

local function copyPlaces(name, source)
	local all = ns.db.editPlaces
	local from = all and all[source or EditMode.layoutName() or ""]
	if type(name) ~= "string" or not from or all[name] then return end -- (another character's layout can have this name)
	all[name] = {}
	for key, p in pairs(from) do all[name][key] = { p[1], p[2], p[3], p[4] } end
end

-- What the library says of a new layout is not enough. It names the last one of the list, but the game puts an account's
-- layout before the characters' own; and it has English names for the game's own layouts, which the game names in the
-- client's language. While its callbacks run it still holds the list from before (layoutCache).
local function onNewLayout(name, _, source)
	local was, fresh, count = {}, nil, 0
	for _, l in ipairs(lem.layoutCache or {}) do was[l.layoutName] = true end
	for _, l in ipairs(C_EditMode.GetLayouts().layouts) do
		if not was[l.layoutName] then fresh, count = l.layoutName, count + 1 end
	end
	if source and not was[source] then
		source = source == LAYOUT_STYLE_MODERN and "Modern" or source == LAYOUT_STYLE_CLASSIC and "Classic"
			or source == LAYOUT_STYLE_GAMEPAD and "Gamepad" or source
	end
	copyPlaces(count == 1 and fresh or name, source)
end

local function tenths(v) return math.floor((tonumber(v) or 0) * 10 + 0.5) / 10 end

local function hook()
	local lib = ns.LibEditMode
	if not (lib and lib.AddFrame and lib.SettingType and EditModeManagerFrame and ns.Snap) then return end
	lem = lib
	setReset(arrowReset, ns.UI.FIRST_PLACES.hud, "hudScale")
	setReset(timersReset, ns.UI.FIRST_PLACES.timers, "questTimerScale")
	addArrow()
	addTimers()
	lem:RegisterCallback("enter", function() ns.UI.setEditing(true) end)
	lem:RegisterCallback("exit", function()
		ns.UI.setEditing(false)
		C_Timer.After(0, ns.UI.openWaitingSettings) -- not inside the game's closing of its window
	end)
	lem:RegisterCallback("layout", EditMode.place)
	lem:RegisterCallback("create", onNewLayout)
	lem:RegisterCallback("rename", function(old, new)
		local all = ns.db.editPlaces
		if all then all[new], all[old] = all[old], nil end
	end)
	lem:RegisterCallback("delete", function(name)
		if ns.db.editPlaces then ns.db.editPlaces[name] = nil end
	end)
	-- The library looks at the number of the layout in use only: a new one may take the number of the last one
	EventRegistry:RegisterFrameEventAndCallback("EDIT_MODE_LAYOUTS_UPDATED", function() C_Timer.After(0, EditMode.place) end, EditMode)
	-- A number typed in its X or Y box in a fight moves the frame but is not saved: back to its place
	hooksecurefunc(lem.internal, "MoveParentToPoint", function(_, box)
		if InCombatLockdown() and (box.parent == arrow or box.parent == timers) then EditMode.place() end
	end)
	-- Its X and Y boxes show raw numbers (-3.0517578125e-05)
	if lem.internal.dialog and lem.internal.dialog.Coords then
		hooksecurefunc(lem.internal.dialog.Coords, "Update", function(coords)
			for _, box in ipairs({ coords.XEditBox, coords.YEditBox }) do
				box.value = tenths(box.value)
				box:SetText(box.value)
			end
		end)
	end
end

-- At login, with the arrow and the timer window built
function EditMode.init(hud, window)
	if not (hud and window and ns.db) then return end
	arrow, timers = hud, window
	local ok, err = pcall(hook)
	if not ok then
		lem = nil
		ns.Core.print("Error (Edit Mode): " .. tostring(err))
	end
	EditMode.place()
end
