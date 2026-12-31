local ADDON, ns = ...

ns.VERSION = "0.7.1"
ns.LOGO = "Interface\\AddOns\\NavigatorForever\\Media\\Logo"
ns.ARROW_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\Arrow"
ns.ARROW_GEM_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\ArrowGem"
ns.COMPASS_RING_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\CompassRing"
ns.DISCOVERY_PIN_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\DiscoveryPin"
ns.DISCOVERY_SPYGLASS_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\DiscoverySpyglass"
ns.DISCOVERY_STAR_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\DiscoveryStar"
ns.INFO_BAR_TEX = "Interface\\AddOns\\NavigatorForever\\Media\\InfoBar"

-- Client detection: WoW Forever (Camelot, interface 16000..20499) vs Classic Era (115xx)
local _, _, _, buildInterface = (GetBuildInfo or function() return "", "", "", 16001 end)()
ns.interfaceVersion = tonumber(buildInterface) or 16001
ns.isForever = (WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT)
	or (ns.interfaceVersion >= 16000 and ns.interfaceVersion <= 20499)
ns.isClassicEra = not ns.isForever

-- Safe secret value check (Retail 12 / Forever 1.60+)
function ns.isSecret(v)
	return type(issecretvalue) == "function" and issecretvalue(v) or false
end

-- Game fonts (Friz Quadrata) lack ş, ğ, ı, Ş, Ğ, İ; map them to s, g, i unless realLetters is on (/nf harf).
local LETTERS = {
	["\196\177"] = "i", ["\196\176"] = "I", -- ı İ
	["\196\159"] = "g", ["\196\158"] = "G", -- ğ Ğ
	["\197\159"] = "s", ["\197\158"] = "S", -- ş Ş
}
ns.realLetters = false
function ns.T(s)
	if type(s) ~= "string" or ns.realLetters then return s end
	return (s:gsub("[\196\197][\128-\191]", LETTERS))
end

-- Interface language: Turkish on a Turkish client, English everywhere else (/nf dil tr switches; the choice is saved)
ns.lang = (GetLocale and GetLocale() == "trTR") and "tr" or "en"
function ns.L(tr, en)
	if ns.lang == "tr" or en == nil then return tr end
	return en
end
function ns.isTr()
	return ns.lang == "tr"
end

-- Color tint presets for revealed unexplored fog-of-war tiles
ns.TINT_PRESETS = {
	blue  = { r = 0.45, g = 0.68, b = 0.98, a = 0.88, tr = "Mavi",  en = "Blue"  },
	sepia = { r = 0.78, g = 0.60, b = 0.42, a = 0.86, tr = "Sepya", en = "Sepia" },
	dark  = { r = 0.42, g = 0.44, b = 0.48, a = 0.88, tr = "Koyu",  en = "Dark"  },
	gold  = { r = 0.96, g = 0.82, b = 0.44, a = 0.88, tr = "Altın", en = "Gold"  },
	none  = { r = 1.00, g = 1.00, b = 1.00, a = 1.00, tr = "Doğal", en = "None"  },
}
ns.TINT_ORDER = { "blue", "sepia", "dark", "gold", "none" }

-- Selectable discovery pin icon styles (all custom .tga assets; switchable live in Settings)
ns.DISCOVERY_ICONS = {
	logo     = { tex = ns.DISCOVERY_PIN_TEX,      r = 1.00, g = 1.00, b = 1.00, ar = 1.00, ag = 0.96, ab = 0.84, tr = "Pusula", en = "Compass"  },
	spyglass = { tex = ns.DISCOVERY_SPYGLASS_TEX, r = 1.00, g = 1.00, b = 1.00, ar = 1.00, ag = 0.96, ab = 0.84, tr = "Dürbün", en = "Spyglass" },
	cyan     = { tex = ns.DISCOVERY_STAR_TEX,     r = 0.22, g = 0.91, b = 1.00, ar = 1.00, ag = 0.89, ab = 0.42, tr = "Mavi",   en = "Cyan"     },
	gold     = { tex = ns.DISCOVERY_STAR_TEX,     r = 1.00, g = 0.84, b = 0.34, ar = 1.00, ag = 0.96, ab = 0.62, tr = "Altın",  en = "Gold"     },
}
ns.DISCOVERY_ICON_ORDER = { "logo", "spyglass", "cyan", "gold" }

-- True 3D perspective sprite-sheet navigation arrow styles (8 cols x 11 rows = 88 angles, 64x46 px/cell in 512x512 TGA)
-- Plus classic 2D rotating bronze Compass Ring ("compass"). Switchable live in Settings or via /nf stil!
ns.ARROW3D_SPEC = { cols = 8, rows = 11, count = 88, cellW = 64, cellH = 46, texW = 512, texH = 512 }
local M3D = "Interface\\AddOns\\NavigatorForever\\Media\\"
ns.ARROW_STYLES = {
	gold3d     = { is3d = true,  body = M3D .. "Arrow3D_Gold",     core = M3D .. "Arrow3D_Gold_Core",     tr = "Altın 3D",   en = "Gold 3D"     },
	spear3d    = { is3d = true,  body = M3D .. "Arrow3D_Spear",    core = M3D .. "Arrow3D_Spear_Core",    tr = "Mızrak 3D",  en = "Spear 3D"    },
	chevron3d  = { is3d = true,  body = M3D .. "Arrow3D_Chevron",  core = M3D .. "Arrow3D_Chevron_Core",  tr = "Kanat 3D",   en = "Chevron 3D"  },
	crystal3d  = { is3d = true,  body = M3D .. "Arrow3D_Crystal",  core = M3D .. "Arrow3D_Crystal_Core",  tr = "Kristal 3D", en = "Crystal 3D"  },
	obsidian3d = { is3d = true,  body = M3D .. "Arrow3D_Obsidian", core = M3D .. "Arrow3D_Obsidian_Core", tr = "Obsidyen",   en = "Obsidian"    },
	crest3d    = { is3d = true,  body = M3D .. "Arrow3D_Crest",    core = M3D .. "Arrow3D_Crest_Core",    tr = "Sancak 3D",  en = "Crest 3D"    },
	frost3d    = { is3d = true,  body = M3D .. "Arrow3D_Frost",    core = M3D .. "Arrow3D_Frost_Core",    tr = "Buzul 3D",   en = "Frost 3D"    },
	drake3d    = { is3d = true,  body = M3D .. "Arrow3D_Drake",    core = M3D .. "Arrow3D_Drake_Core",    tr = "Ejder 3D",   en = "Drake 3D"    },
	compass    = { is3d = false, body = ns.ARROW_TEX,              core = ns.ARROW_GEM_TEX,               tr = "Pusula",     en = "Compass"     },
}
ns.ARROW_STYLE_ORDER = {
	"crest3d", "gold3d", "spear3d", "chevron3d",
	"crystal3d", "obsidian3d", "frost3d", "drake3d",
	"compass",
}

-- SavedVariables defaults (filled recursively at PLAYER_LOGIN without overwriting user settings)
ns.DEFAULTS = {
	lang = ns.lang,
	realLetters = false,

	-- Core exploration / discovery ("Harita Açma Noktaları")
	revealFog = false,
	tintFog = true,
	tintPreset = "blue",
	showDiscovery = true,
	discoveryIcon = "logo",
	showExploredPins = false,
	showRegionHover = true,
	autoNextWaypoint = false,
	announceDiscovery = true,

	-- Zone intelligence bar (Quest Levels + Fishing Skill + Quest Count + Exploration %) & Continent hover
	openPanelWithMap = ns.isForever,
	hideLowLevelQuests = false, -- questFolds (which bars of the Quests tab are open) has no default: they follow the map until clicked
	showZoneInfoBar = true,
	showZoneLevels = true,
	showFishing = true,
	showQuestCounts = true,
	showZoneProgress = true,
	showContinentBadges = true,

	-- Additional map points (Forever natively renders coords, flights & dungeon entrances; enable on Classic Era)
	showDungeons = ns.isClassicEra,
	showDungeonMap = true, -- the drawing of the dungeon the player is in, on the World Map
	showBossPins = true, -- the bosses on the drawing of the dungeon the player is in
	showDungeonRoom = true, -- a ring around the room the player is in, on that drawing
	showHiddenPasses = false, -- the player turns them on with the cave on the plaque under the map
	showZoneEntrances = true,
	showProfessions = true,
	onlyMyProfessions = true,
	showOtherFactionProfessions = false,
	showMinimapPins = true,
	showFlights = ns.isClassicEra,
	showOtherFactionFlights = false,

	-- Coordinates, window & HUD ergonomics
	showCoords = ns.isClassicEra,
	showTrackerHUD = true,
	arrowStyle = "crest3d",
	hideHudInCombat = true,
	autoClearOnArrival = true,
	travelAdvice = true,
	showFlightTimes = true,
	rightClickQuestNav = true,
	minimapRightClickNav = true,
	trackCorpse = true,
	showQuestTimers = true,
	questTimerPoint = nil,
	questTimerScale = 1.0,
	questTimerWhen = "always", -- "always", "peace" (out of a fight), "outside" (outside dungeons and raids): Edit Mode
	questTimerAlign = "RIGHT", -- the side the window hangs by: its button then stays put when it is minimized
	questTimersMinimized = false,
	fadeWhileMoving = ns.isClassicEra, -- Classic Era only: WoW Forever has the CVar mapFade
	mapFadeAlpha = ns.isClassicEra and 0.45 or 0.5,
	mapScale = 1.0,
	moveMap = true,
	mapPoint = nil,
	infoBarScale = 1.0,
	infoBarOffset = nil,
	showMinimapButton = true,
	minimapAngle = 215,
	hudPoint = nil,
	hudScale = 1.0,
	editPlaces = nil, -- the arrow's and the timers' own places per Edit Mode layout: [layout][key]
}

-- Verified zone quest leveling ranges & fishing skill thresholds keyed by uiMapID.
-- Covers all 45 WoW Forever (1.60.1) zones (41 shared with Classic Era 1.15.9 + 4 Forever-new) + 6 capitals.
-- Fields:
--   minLvl, maxLvl   : Recommended questing/leveling range (nil for sanctuaries/cities)
--   aLvl, hLvl       : Optional { min, max } when Alliance vs Horde quest ranges differ noticeably
--   faction          : "A" (Alliance), "H" (Horde), "C" (Contested), "N" (Neutral/Sanctuary), "PvP" (BG)
--   fishMin, fishMax : Effective Fishing skill to cast cleanly (min) / 100% no-getaway (max); nil = no practical water
--   fishSub          : Optional subzone fishing overrides: { { name, fishMin, fishMax }, ... }
--   foreverOnly      : true for WoW Forever 1.60.1 new zones
ns.ZONE_INFO = {
	-- Eastern Kingdoms (23 overlay zones: 22 Classic Era + 1 Forever-new)
	[1429] = { minLvl =  1, maxLvl = 10, faction = "A", fishMin =   1, fishMax =  25 }, -- Elwynn Forest
	[1426] = { minLvl =  1, maxLvl = 10, faction = "A", fishMin =   1, fishMax =  25 }, -- Dun Morogh
	[1420] = { minLvl =  1, maxLvl = 10, faction = "H", fishMin =   1, fishMax =  25 }, -- Tirisfal Glades
	[1436] = { minLvl = 10, maxLvl = 20, faction = "A", fishMin =   1, fishMax =  75 }, -- Westfall
	[1432] = { minLvl = 10, maxLvl = 20, faction = "A", fishMin =   1, fishMax =  75 }, -- Loch Modan
	[1421] = { minLvl = 10, maxLvl = 20, faction = "H", fishMin =   1, fishMax =  75 }, -- Silverpine Forest
	[1433] = { minLvl = 15, maxLvl = 25, faction = "C", aLvl = { 15, 25 }, fishMin =  55, fishMax = 150 }, -- Redridge Mountains
	[1431] = { minLvl = 18, maxLvl = 30, faction = "C", aLvl = { 18, 30 }, fishMin =  55, fishMax = 150 }, -- Duskwood
	[1437] = { minLvl = 20, maxLvl = 30, faction = "C", aLvl = { 20, 30 }, fishMin =  55, fishMax = 150 }, -- Wetlands
	[1424] = { minLvl = 20, maxLvl = 30, faction = "C", aLvl = { 27, 37 }, hLvl = { 20, 32 }, fishMin =  55, fishMax = 150 }, -- Hillsbrad Foothills
	[1416] = { minLvl = 30, maxLvl = 40, faction = "C", fishMin = 130, fishMax = 225 }, -- Alterac Mountains
	[1417] = { minLvl = 30, maxLvl = 40, faction = "C", fishMin = 130, fishMax = 225 }, -- Arathi Highlands
	[1434] = { minLvl = 30, maxLvl = 45, faction = "C", fishMin = 130, fishMax = 225,   -- Stranglethorn Vale
		fishSub = { { "Jaguero Isle", 205, 300 } } },
	[1418] = { minLvl = 35, maxLvl = 45, faction = "C", aLvl = { 35, 45 }, hLvl = { 39, 45 }, fishMin = nil, fishMax = nil }, -- Badlands
	[1435] = { minLvl = 35, maxLvl = 45, faction = "C", aLvl = { 35, 42 }, hLvl = { 35, 45 }, fishMin = 130, fishMax = 225 }, -- Swamp of Sorrows
	[2548] = { minLvl = 35, maxLvl = 45, faction = "C", fishMin = 130, fishMax = 225, foreverOnly = true }, -- Riverglades (Forever)
	[1425] = { minLvl = 40, maxLvl = 50, faction = "C", fishMin = 205, fishMax = 300 }, -- The Hinterlands
	[1427] = { minLvl = 43, maxLvl = 50, faction = "C", fishMin = nil, fishMax = nil }, -- Searing Gorge
	[1419] = { minLvl = 45, maxLvl = 55, faction = "C", fishMin = nil, fishMax = nil }, -- Blasted Lands
	[1428] = { minLvl = 50, maxLvl = 58, faction = "C", fishMin = nil, fishMax = nil }, -- Burning Steppes
	[1422] = { minLvl = 51, maxLvl = 58, faction = "C", fishMin = 205, fishMax = 300 }, -- Western Plaguelands
	[1423] = { minLvl = 53, maxLvl = 60, faction = "C", fishMin = 330, fishMax = 425 }, -- Eastern Plaguelands
	[1430] = { minLvl = 55, maxLvl = 60, faction = "C", fishMin = 330, fishMax = 425 }, -- Deadwind Pass

	-- Kalimdor (20 overlay zones: 18 Classic Era + 2 Forever-new)
	[1411] = { minLvl =  1, maxLvl = 10, faction = "H", fishMin =   1, fishMax =  25 }, -- Durotar
	[1412] = { minLvl =  1, maxLvl = 10, faction = "H", fishMin =   1, fishMax =  25 }, -- Mulgore
	[1438] = { minLvl =  1, maxLvl = 10, faction = "A", fishMin =   1, fishMax =  25 }, -- Teldrassil
	[1439] = { minLvl = 10, maxLvl = 20, faction = "A", fishMin =   1, fishMax =  75 }, -- Darkshore
	[1413] = { minLvl = 10, maxLvl = 25, faction = "H", hLvl = { 10, 25 }, fishMin =   1, fishMax =  75 }, -- The Barrens
	[1442] = { minLvl = 15, maxLvl = 27, faction = "C", aLvl = { 21, 27 }, hLvl = { 15, 27 }, fishMin =  55, fishMax = 150 }, -- Stonetalon Mountains
	[1440] = { minLvl = 18, maxLvl = 30, faction = "C", aLvl = { 18, 30 }, hLvl = { 20, 30 }, fishMin =  55, fishMax = 150 }, -- Ashenvale
	[1441] = { minLvl = 25, maxLvl = 35, faction = "C", aLvl = { 30, 35 }, hLvl = { 25, 35 }, fishMin = 130, fishMax = 225 }, -- Thousand Needles
	[1443] = { minLvl = 30, maxLvl = 40, faction = "C", fishMin = 130, fishMax = 225 }, -- Desolace
	[1445] = { minLvl = 35, maxLvl = 45, faction = "C", fishMin = 130, fishMax = 225 }, -- Dustwallow Marsh
	[2652] = { minLvl = 38, maxLvl = 45, faction = "C", aLvl = { 40, 45 }, hLvl = { 38, 45 }, fishMin = 130, fishMax = 225, foreverOnly = true }, -- Shen'dralas (Forever)
	[1444] = { minLvl = 40, maxLvl = 50, faction = "C", fishMin = 205, fishMax = 300,   -- Feralas
		fishSub = { { "Jademir Lake", 330, 425 } } },
	[1446] = { minLvl = 40, maxLvl = 50, faction = "C", fishMin = 205, fishMax = 300 }, -- Tanaris
	[1447] = { minLvl = 45, maxLvl = 55, faction = "C", fishMin = 205, fishMax = 300,   -- Azshara
		fishSub = { { "Bay of Storms", 330, 425 } } },
	[1448] = { minLvl = 48, maxLvl = 55, faction = "C", fishMin = 205, fishMax = 300 }, -- Felwood
	[1449] = { minLvl = 48, maxLvl = 55, faction = "C", fishMin = 205, fishMax = 300 }, -- Un'Goro Crater
	[1450] = { minLvl = nil, maxLvl = nil, faction = "N", fishMin = 205, fishMax = 300 }, -- Moonglade
	[1452] = { minLvl = 53, maxLvl = 60, faction = "C", fishMin = 330, fishMax = 425 }, -- Winterspring
	[1451] = { minLvl = 55, maxLvl = 60, faction = "C", fishMin = nil, fishMax = nil }, -- Silithus
	[2482] = { minLvl = 55, maxLvl = 60, faction = "C", fishMin = 330, fishMax = 425, foreverOnly = true }, -- Mount Hyjal (Forever)

	-- World / Island (1 Forever-new overlay zone)
	[2521] = { minLvl =  1, maxLvl = 12, faction = "N", fishMin =   1, fishMax =  25, foreverOnly = true }, -- Zephras Isle (Forever)

	-- Battleground (1 overlay zone)
	[1459] = { minLvl = 51, maxLvl = 60, faction = "PvP", fishMin = nil, fishMax = nil }, -- Alterac Valley

	-- Capital Cities (for fishing info pill)
	[1453] = { minLvl = nil, maxLvl = nil, faction = "A", fishMin = 1, fishMax = 75 }, -- Stormwind City
	[1454] = { minLvl = nil, maxLvl = nil, faction = "H", fishMin = 1, fishMax = 75 }, -- Orgrimmar
	[1455] = { minLvl = nil, maxLvl = nil, faction = "A", fishMin = 1, fishMax = 75 }, -- Ironforge
	[1456] = { minLvl = nil, maxLvl = nil, faction = "H", fishMin = 1, fishMax = 75 }, -- Thunder Bluff
	[1457] = { minLvl = nil, maxLvl = nil, faction = "A", fishMin = 1, fishMax = 75 }, -- Darnassus
	[1458] = { minLvl = nil, maxLvl = nil, faction = "H", fishMin = 1, fishMax = 75 }, -- Undercity
}

-- Blizzard's own drawings of the old dungeons and raids. The client still holds the pictures, but no map of the world uses
-- them. A drawing is 1002 x 668, cut into 12 files of 256 x 256, four in a row; TILE_ORDER is where each lies from the first.
ns.DUNGEON_TILE_ORDER = { 0, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2, 3 }
-- DUNGEON_MAPS[instance ID] = { { first file, name of the floor, rooms = { what the game calls the places there },
--     odd = { [tile] = file out of the order } }, ... }; the floor behind the entrance comes first
-- BOSS_PINS[first file] = { inst = instance ID, { x, y, { encounter ID or 0, name [, NPC ID] }, ... }, ... }; a place with
--     foreverOnly or eraOnly is for that client only (WoW Forever moved the boss), one with maybe is one of several where he
--     can be
-- DUNGEON_MAPS: written by tools/build_dungeon_maps.py, do not edit by hand
ns.DUNGEON_MAPS = {
	[389] = { -- Ragefire Chasm
		{ 449736, "Ragefire Chasm" },
	},
	[36] = { -- The Deadmines
		{ 449591, "The Deadmines", rooms = { "Goblin Foundry", "Mast Room" } },
		{ 449603, "Ironclad Cove", rooms = { "Goblin Foundry", "Ironclad Cove" } },
	},
	[43] = { -- Wailing Caverns
		{ 448454, "Wailing Caverns" },
	},
	[33] = { -- Shadowfang Keep
		{ 448226, "The Courtyard" },
		{ 448238, "Dining Hall" },
		{ 448250, "The Vacant Den" },
		{ 448262, "Lower Observatory" },
		{ 448274, "Upper Observatory" },
		{ 448286, "Lord Godfrey's Chamber" },
		{ 448298, "The Wall Walk" },
	},
	[48] = { -- Blackfathom Deeps
		{ 447578, "The Pool of Ask'Ar", rooms = { "The Drowned Sacellum", "The Pool of Ask'ar" } },
		{ 447590, "Moonshrine Sanctum", rooms = { "Aku'mai's Lair", "Moonshrine Ruins", "Moonshrine Sanctum", "The Forgotten Pool" } },
		{ 447602, "The Forgotten Pool", rooms = { "The Forgotten Pool" } },
	},
	[34] = { -- The Stockade
		{ 455959, "The Stockade" },
	},
	[90] = { -- Gnomeregan
		{ 449580, "The Hall of Gears", rooms = { "The Clean Zone", "The Clockwerk Run", "The Hall of Gears" }, odd = { [9] = 449627 } },
		{ 449628, "The Dormitory", rooms = { "The Clean Zone", "The Dormitory" } },
		{ 449640, "Launch Bay", rooms = { "Engineering Labs", "Launch Bay" } },
		{ 449652, "Tinkers' Court", rooms = { "Tinkers' Court" } },
	},
	[47] = { -- Razorfen Kraul
		{ 448106, "Razorfen Kraul" },
	},
	[189] = { -- Scarlet Monastery
		{ 449760, "Graveyard", rooms = { "Chamber of Atonement", "Forlorn Cloister", "Honor's Tomb" } },
		{ 449772, "Library", rooms = { "Athenaeum", "Gallery of Treasures", "Huntsman's Cloister" } },
		{ 449784, "Armory", rooms = { "Crusader's Armory", "Footman's Armory", "Hall of Champions", "The Grand Vestibule", "Training Grounds" } },
		{ 449796, "Cathedral", rooms = { "Chapel Gardens", "Crusader's Chapel" } },
	},
	[129] = { -- Razorfen Downs
		{ 448094, "Razorfen Downs" },
	},
	[70] = { -- Uldaman
		{ 448430, "Hall of the Keepers", rooms = { "Dig One", "Dig Three", "Dig Two", "Echomok Cavern", "Hall of the Keepers", "Map Chamber", "Temple Hall", "The Stone Vault" } },
		{ 448442, "Khaz'Goroth's Seat", rooms = { "Khaz'goroth's Seat" } },
	},
	[209] = { -- Zul'Farrak
		{ 449820, "Zul'Farrak" },
	},
	[349] = { -- Maraudon
		{ 449676, "Caverns of Maraudon", rooms = { "Foulspore Cavern", "Poison Falls", "The Noxious Hollow", "The Wicked Grotto", "Vyletongue Seat" } },
		{ 449688, "Zaetar's Grave", rooms = { "Earth Song Falls", "Zaetar's Grave" } },
	},
	[109] = { -- The Temple of Atal'Hakkar
		{ 452514, "The Temple of Atal'Hakkar" },
	},
	[230] = { -- Blackrock Depths
		{ 447638, "Detention Block", rooms = { "Dark Iron Highway", "Detention Block", "Hall of Crafting", "Halls of the Law", "Ring of the Law", "Shadowforge City" } },
		{ 447650, "Shadowforge City", rooms = { "Chamber of Enchantment", "Hall of Crafting", "Mold Foundry", "Shadowforge City", "Shrine of Thaurissan", "Summoners' Tomb", "The Black Vault", "The Domicile", "The Grim Guzzler", "The Imperial Seat", "The Iron Hall", "The Lyceum", "The Manufactory", "The Molten Bridge", "West Garrison" } },
	},
	[229] = { -- Blackrock Spire
		{ 447662, "Tazz'Alor", rooms = { "Tazz'Alor" } },
		{ 447674, "Skitterweb Tunnels", rooms = { "Skitterweb Tunnels" } },
		{ 447686, "Hordemar City", rooms = { "Mok'Doom" } },
		{ 447698, "Hall of Blackhand" },
		{ 447710, "Halycon's Lair", rooms = { "Dragonspire Hall", "Halycon's Lair", "The Storehouse" } },
		{ 447722, "Chamber of Battle", rooms = { "Chamber of Battle", "Hall of Binding", "The Rookery" } },
		{ 447734, "Blackrock Stadium", rooms = { "Hall of Blackhand", "Blackrock Stadium", "The Furnace", "Spire Throne" } },
	},
	[429] = { -- Dire Maul
		{ 449508, "Gordok Commons", rooms = { "Gordok's Seat", "Halls of Destruction" } },
		{ 449520, "Capital Gardens", rooms = { "Capital Gardens", "The Maul" } },
		{ 449532, "Court of the Highborne", rooms = { "Court of the Highborne" } },
		{ 449544, "Prison of Immol'Thar", rooms = { "Prison of Immol'thar", "The Athenaeum" } },
		{ 449556, "Warpwood Quarter", rooms = { "The Hidden Reach", "Warpwood Quarter" } },
		{ 449568, "The Shrine of Eldretharr", rooms = { "The Conservatory", "The Shrine of Eldretharr" } },
	},
	[329] = { -- Stratholme
		{ 448322, "Crusader's Square", rooms = { "Crusaders' Square", "Festival Lane", "King's Square", "Main Gate", "Market Row", "The Crimson Throne", "The Hall of Lights", "The Hoard", "The Scarlet Bastion" } },
		{ 448334, "The Gauntlet", rooms = { "Alonsus Chapel", "Elders' Square", "Service Entrance", "Slaughter Square", "The Gauntlet", "The Slaughter House" } },
	},
	[289] = { foreverOnly = true, -- Scholomance
		{ 5332424, "The Reliquary", rooms = { "The Reliquary" } },
		{ 5332436, "Chamber of Summoning", rooms = { "Chamber of Summoning", "The Great Ossuary", "The Viewing Room" } },
		{ 5332448, "Headmaster's Study", rooms = { "Hall of Secrets", "Hall of the Damned", "Headmaster's Study", "The Coven", "The Great Ossuary" } },
		{ 5332460, "Barov Family Vault", rooms = { "Barov Family Vault", "Headmaster's Study", "The Laboratory", "The Shadow Vault", "Vault of the Ravenian" } },
	},
	[249] = { -- Onyxia's Lair
		{ 448070, "Onyxia's Lair" },
	},
	[409] = { -- Molten Core
		{ 448058, "Molten Core" },
	},
	[469] = { -- Blackwing Lair
		{ 447770, "Dragonmaw Garrison", rooms = { "Dragonmaw Garrison", "Shadow Wing Lair" } },
		{ 447782, "Halls of Strife", rooms = { "Halls of Strife" } },
		{ 447794, "Crimson Laboratories" },
		{ 447806, "Nefarian's Lair", rooms = { "Nefarian's Lair" } },
	},
	[509] = { -- Ruins of Ahn'Qiraj
		{ 449748, "Ruins of Ahn'Qiraj" },
	},
	[531] = { -- Temple of Ahn'Qiraj
		{ 450110, "The Hive Undergrounds" },
		{ 450122, "The Temple Gates" },
		{ 450134, "Vault of C'Thun" },
	},
	[533] = { -- Naxxramas
		{ 252514, "The Lower Necropolis" },
		{ 252466, "The Construct Quarter", rooms = { "The Construct Quarter", "The Halls of Reanimation" } },
		{ 252478, "The Arachnid Quarter", rooms = { "Maexxna's Nest", "The Arachnid Quarter" } },
		{ 252490, "The Military Quarter", rooms = { "The Horsemen's Assembly", "The Military Quarter" } },
		{ 252502, "The Plague Quarter", rooms = { "The Necrotic Vault", "The Plague Quarter" } },
		{ 255178, "The Upper Necropolis", rooms = { "Kel'Thuzad Chamber", "Kel'Thuzad's Chamber", "Sapphiron's Lair" } },
	},
}
ns.BOSS_PINS = {
	-- Ragefire Chasm
	[449736] = { inst = 389,
		{ 0.343, 0.814, { 2734, "Jergosh the Invoker" } },
		{ 0.408, 0.575, { 2733, "Taragaman the Hungerer" } },
		{ 0.417, 0.864, { 2735, "Bazzalan" } },
		{ 0.565, 0.383, { 2732, "Oggleflint" } },
	},
	-- The Deadmines
	[449591] = { inst = 36,
		{ 0.365, 0.612, { 2741, "Rhahk'Zor" } },
		{ 0.502, 0.868, { 0, "Sneed's Shredder" }, { 2742, "Sneed" } },
	},
	[449603] = { inst = 36,
		{ 0.125, 0.759, { 2743, "Gilnid" } },
		{ 0.552, 0.254, { 2745, "Mr. Smite" } },
		{ 0.608, 0.375, { 2744, "Captain Greenskin" } },
		{ 0.608, 0.449, { 2747, "Edwin VanCleef" } },
		{ 0.676, 0.402, { 2746, "Cookie" } },
	},
	-- Wailing Caverns
	[448454] = { inst = 43,
		{ 0.167, 0.568, { 586, "Lord Cobrahn" } },
		{ 0.191, 0.395, { 588, "Lord Pythas" } },
		{ 0.306, 0.430, { 585, "Lady Anacondra" } },
		{ 0.346, 0.137, { 592, "Mutanus the Devourer" } },
		{ 0.385, 0.361, { 587, "Kresh" } },
		{ 0.555, 0.465, { 591, "Verdan the Everliving" } },
		{ 0.616, 0.539, { 590, "Lord Serpentis" } },
		{ 0.623, 0.744, { 589, "Skum" } },
	},
	-- Shadowfang Keep
	[448226] = { inst = 33,
		{ 0.280, 0.597, { 2751, "Commander Springvale" } },
		{ 0.668, 0.720, { 2748, "Rethilgore" } },
	},
	[448238] = { inst = 33,
		{ 0.304, 0.774, { 2750, "Baron Silverlaine" } },
		{ 0.477, 0.269, { 2749, "Razorclaw the Butcher" } },
	},
	[448262] = { inst = 33,
		{ 0.544, 0.534, { 2753, "Fenrus the Devourer" } },
	},
	[448286] = { inst = 33,
		{ 0.561, 0.624, { 2754, "Wolf Master Nandos" } },
		{ 0.683, 0.332, { 2755, "Archmage Arugal" } },
	},
	[448298] = { inst = 33,
		{ 0.598, 0.825, { 2752, "Odo the Blindwatcher" } },
	},
	-- Blackfathom Deeps
	[447578] = { inst = 48,
		{ 0.112, 0.390, { 2915, "Lady Sarevess" } },
		{ 0.333, 0.607, { 2916, "Ghamoo-ra" } },
		{ 0.543, 0.564, { 2704, "Gelihast" } },
	},
	[447590] = { inst = 48,
		{ 0.324, 0.677, { 2913, "Lorgus Jett" }, maybe = true },
		{ 0.439, 0.237, { 2913, "Lorgus Jett" }, maybe = true },
		{ 0.524, 0.808, { 2911, "Twilight Lord Kelris" } },
		{ 0.855, 0.864, { 2910, "Aku'mai" } },
	},
	[447602] = { inst = 48,
		{ 0.587, 0.309, { 2912, "Old Serra'kis" } },
	},
	-- The Stockade
	[455959] = { inst = 34,
		{ 0.142, 0.208, { 2759, "Dextren Ward" }, maybe = true },
		{ 0.178, 0.376, { 2759, "Dextren Ward" }, maybe = true },
		{ 0.256, 0.156, { 2759, "Dextren Ward" }, maybe = true },
		{ 0.312, 0.416, { 2756, "Targorr the Dread" }, maybe = true },
		{ 0.448, 0.451, { 2756, "Targorr the Dread" }, maybe = true },
		{ 0.500, 0.211, { 2756, "Targorr the Dread" }, maybe = true },
		{ 0.553, 0.539, { 2756, "Targorr the Dread" }, maybe = true },
		{ 0.692, 0.307, { 2757, "Kam Deepfury" } },
		{ 0.746, 0.567, { 2760, "Bazil Thredd" }, maybe = true },
		{ 0.783, 0.455, { 2758, "Hamhock" } },
		{ 0.822, 0.347, { 2760, "Bazil Thredd" }, maybe = true },
		{ 0.855, 0.515, { 2760, "Bazil Thredd" }, maybe = true },
	},
	-- Gnomeregan
	[449580] = { inst = 90,
		{ 0.779, 0.670, { 2925, "Grubbis" } },
	},
	[449628] = { inst = 90,
		{ 0.243, 0.684, { 2927, "Electrocutioner 6000" } },
		{ 0.760, 0.465, { 2928, "Viscous Fallout" } },
	},
	[449640] = { inst = 90,
		{ 0.432, 0.883, { 2899, "Crowd Pummeler 9-60" } },
	},
	[449652] = { inst = 90,
		{ 0.311, 0.303, { 2940, "Mekgineer Thermaplugg" } },
	},
	-- Razorfen Kraul
	[448106] = { inst = 47,
		{ 0.081, 0.689, { 2777, "Agathelos the Raging" } },
		{ 0.217, 0.314, { 2778, "Charlga Razorflank" } },
		{ 0.439, 0.563, { 2773, "Roogug" }, foreverOnly = true },
		{ 0.571, 0.305, { 2776, "Overlord Ramtusk" } },
		{ 0.647, 0.431, { 2773, "Roogug" }, eraOnly = true },
		{ 0.802, 0.516, { 2774, "Aggem Thorncurse" } },
		{ 0.873, 0.422, { 2775, "Death Speaker Jargba" } },
	},
	-- Scarlet Monastery
	[449760] = { inst = 189,
		{ 0.244, 0.560, { 2779, "Bloodmage Thalnos" } },
		{ 0.722, 0.594, { 444, "Interrogator Vishas" } },
	},
	[449772] = { inst = 189,
		{ 0.294, 0.841, { 446, "Houndmaster Loksey" } },
		{ 0.834, 0.743, { 447, "Arcanist Doan" } },
	},
	[449784] = { inst = 189,
		{ 0.786, 0.106, { 448, "Herod" } },
	},
	[449796] = { inst = 189,
		{ 0.490, 0.275, { 0, "Scarlet Commander Mograine" } },
		{ 0.492, 0.165, { 450, "High Inquisitor Whitemane" } },
		{ 0.555, 0.249, { 449, "High Inquisitor Fairbanks" } },
	},
	-- Razorfen Downs
	[448094] = { inst = 129,
		{ 0.343, 0.668, { 2784, "Glutton" } },
		{ 0.365, 0.569, { 2783, "Ragglesnout" }, maybe = true },
		{ 0.445, 0.605, { 2785, "Amnennar the Coldbringer" } },
		{ 0.461, 0.497, { 2783, "Ragglesnout" }, maybe = true },
		{ 0.465, 0.229, { 2781, "Plaguemaw the Rotting" } },
		{ 0.521, 0.681, { 2783, "Ragglesnout" }, maybe = true },
		{ 0.594, 0.340, { 2780, "Tuten'kash" } },
		{ 0.861, 0.467, { 2782, "Mordresh Fire Eye" } },
	},
	-- Uldaman
	[448430] = { inst = 70,
		{ 0.220, 0.256, { 553, "Grimlok" } },
		{ 0.268, 0.328, { 552, "Galgann Firehammer" } },
		{ 0.289, 0.597, { 1887, "Obsidian Sentinel" } },
		{ 0.373, 0.740, { 549, "Ironaya" } },
		{ 0.475, 0.441, { 551, "Ancient Stone Keeper" } },
		{ 0.534, 0.725, { 547, "Revelosh" } },
		{ 0.585, 0.920, { 0, "Baelog" }, { 0, "Eric \"The Swift\"" }, { 0, "Olaf" } },
	},
	[448442] = { inst = 70,
		{ 0.553, 0.504, { 554, "Archaedas" } },
	},
	-- Zul'Farrak
	[449820] = { inst = 209,
		{ 0.281, 0.383, { 594, "Gahz'rilla" } },
		{ 0.296, 0.174, { 598, "Nekrum Gutchewer" }, { 599, "Shadowpriest Sezz'ziz" } },
		{ 0.329, 0.381, { 593, "Hydromancer Velratha" } },
		{ 0.422, 0.330, { 600, "Chief Ukorz Sandscalp" } },
		{ 0.443, 0.176, { 597, "Witch Doctor Zum'rah" } },
		{ 0.531, 0.262, { 596, "Theka the Martyr" } },
		{ 0.646, 0.277, { 595, "Antu'sul" } },
	},
	-- Maraudon
	[449676] = { inst = 349,
		{ 0.167, 0.344, { 423, "Razorlash" } },
		{ 0.362, 0.098, { 422, "Noxxion" } },
		{ 0.378, 0.705, { 424, "Lord Vyletongue" } },
		{ 0.510, 0.531, { 427, "Tinkerer Gizlock" } },
	},
	[449688] = { inst = 349,
		{ 0.246, 0.143, { 425, "Celebras the Cursed" } },
		{ 0.258, 0.789, { 429, "Princess Theradras" } },
		{ 0.408, 0.488, { 426, "Landslide" } },
		{ 0.414, 0.818, { 428, "Rotgrip" } },
	},
	-- The Temple of Atal'Hakkar
	[452514] = { inst = 109,
		{ 0.243, 0.459, { 3583, "Avatar of Hakkar" } },
		{ 0.499, 0.867, { 0, "Wardens of the Dream" } },
		{ 0.671, 0.877, { 3584, "Shade of Eranikus", 5709 } },
		{ 0.761, 0.459, { 3589, "Jammal'an the Prophet" }, { 0, "Ogom the Wretched" } },
	},
	-- Blackrock Depths
	[447638] = { inst = 230,
		{ 0.251, 0.535, { 235, "Bael'Gar" } },
		{ 0.474, 0.922, { 227, "High Interrogator Gerstahn" } },
		{ 0.498, 0.646, { 230, "Ring of Law" } },
		{ 0.535, 0.573, { 229, "Houndmaster Grebmar" } },
		{ 0.556, 0.670, { 228, "Lord Roccor" } },
		{ 0.564, 0.311, { 232, "Lord Incendius" } },
		{ 0.635, 0.211, { 234, "Fineous Darkvire" } },
	},
	[447650] = { inst = 230,
		{ 0.363, 0.824, { 236, "General Angerforge" } },
		{ 0.365, 0.652, { 237, "Golem Lord Argelmach" } },
		{ 0.458, 0.565, { 239, "Phalanx" } },
		{ 0.477, 0.657, { 241, "Plugger Spazzring" } },
		{ 0.506, 0.705, { 238, "Hurley Blackbreath" } },
		{ 0.525, 0.625, { 240, "Ribbly Screwspigot" } },
		{ 0.538, 0.248, { 243, "The Seven" } },
		{ 0.538, 0.486, { 242, "Ambassador Flamelash" } },
		{ 0.549, 0.949, { 231, "Pyromancer Loregrain" } },
		{ 0.602, 0.660, { 233, "Warder Stilgiss" } },
		{ 0.796, 0.119, { 244, "Magmus" } },
		{ 0.910, 0.119, { 2789, "Princess Moira Bronzebeard" }, { 2790, "Emperor Dagran Thaurissan" } },
	},
	-- Blackrock Spire
	[447662] = { inst = 229,
		{ 0.525, 0.545, { 269, "War Master Voone" } },
	},
	[447674] = { inst = 229,
		{ 0.553, 0.693, { 268, "Shadow Hunter Vosh'gajin" } },
		{ 0.621, 0.741, { 270, "Mother Smolderweb" } },
	},
	[447686] = { inst = 229,
		{ 0.387, 0.590, { 267, "Highlord Omokk" } },
	},
	[447698] = { inst = 229,
		{ 0.455, 0.557, { 271, "Urok Doomhowl" } },
	},
	[447710] = { inst = 229,
		{ 0.380, 0.840, { 274, "Halycon" } },
		{ 0.395, 0.793, { 273, "Gizrul the Slavener" } },
		{ 0.540, 0.844, { 272, "Quartermaster Zigris" } },
	},
	[447722] = { inst = 229,
		{ 0.303, 0.266, { 3062, "Pyroguard Emberseer" } },
		{ 0.366, 0.382, { 0, "Solakar Flamewreath" } },
		{ 0.575, 0.600, { 275, "Overlord Wyrmthalak" } },
	},
	[447734] = { inst = 229,
		{ 0.349, 0.497, { 3069, "General Drakkisath" } },
		{ 0.487, 0.253, { 0, "Gyth" }, { 3063, "Warchief Rend Blackhand" } },
		{ 0.644, 0.311, { 3068, "The Beast" } },
	},
	-- Dire Maul
	[449508] = { inst = 429,
		{ 0.266, 0.572, { 365, "Guard Slip'kik" } },
		{ 0.318, 0.506, { 366, "Captain Kromcrush" } },
		{ 0.320, 0.304, { 367, "Cho'Rush the Observer" } },
		{ 0.320, 0.229, { 368, "King Gordok" } },
		{ 0.495, 0.781, { 364, "Guard Fengus" } },
		{ 0.612, 0.693, { 363, "Stomper Kreeg" } },
		{ 0.695, 0.760, { 362, "Guard Mol'dar" } },
	},
	[449520] = { inst = 429,
		{ 0.204, 0.777, { 347, "Illyanna Ravenoak" } },
		{ 0.336, 0.537, { 350, "Tendris Warpwood" } },
	},
	[449532] = { inst = 429,
		{ 0.339, 0.451, { 348, "Magister Kalendris" } },
	},
	[449544] = { inst = 429,
		{ 0.350, 0.576, { 349, "Immol'thar" } },
		{ 0.623, 0.232, { 361, "Prince Tortheldrin" } },
	},
	[449556] = { inst = 429,
		{ 0.439, 0.482, { 345, "Lethtendris" } },
	},
	[449568] = { inst = 429,
		{ 0.537, 0.715, { 344, "Hydrospawn" } },
		{ 0.567, 0.289, { 346, "Alzzin the Wildshaper" } },
		{ 0.575, 0.744, { 343, "Zevrim Thornhoof" } },
	},
	-- Stratholme
	[448322] = { inst = 329,
		{ 0.043, 0.510, { 475, "Cannon Master Willey" } },
		{ 0.205, 0.818, { 478, "Balnazzar" } },
		{ 0.272, 0.750, { 477, "Archivist Galford" } },
		{ 0.299, 0.408, { 476, "Malor the Zealous" } },
		{ 0.495, 0.180, { 474, "Timmy the Cruel" } },
		{ 0.558, 0.684, { 2798, "Postmaster Malown" } },
		{ 0.605, 0.327, { 473, "Hearthsinger Forresten" } },
		{ 0.735, 0.204, { 472, "The Unforgiven" } },
	},
	[448334] = { inst = 329,
		{ 0.387, 0.201, { 484, "Baron Rivendare" } },
		{ 0.456, 0.199, { 483, "Ramstein the Gorger" } },
		{ 0.567, 0.162, { 482, "Magistrate Barthilas" } },
		{ 0.572, 0.461, { 480, "Nerub'enkan" } },
		{ 0.675, 0.227, { 481, "Maleki the Pallid" } },
		{ 0.746, 0.469, { 479, "Baroness Anastari" } },
	},
	-- Scholomance
	[5332436] = { inst = 289,
		{ 0.496, 0.102, { 2805, "Kirtonos the Herald" } },
		{ 0.504, 0.756, { 2809, "Marduk Blackpool" }, { 2813, "Vectus" } },
	},
	[5332448] = { inst = 289,
		{ 0.316, 0.644, { 2811, "Rattlegore" } },
		{ 0.542, 0.144, { 2804, "Jandice Barov" } },
		{ 0.724, 0.220, { 2808, "Lorekeeper Polkelt" } },
		{ 0.724, 0.461, { 2801, "Darkmaster Gandling" } },
		{ 0.727, 0.702, { 2803, "Instructor Malicia" } },
		{ 0.888, 0.457, { 2802, "Doctor Theolen Krastinov" } },
	},
	[5332460] = { inst = 289,
		{ 0.404, 0.808, { 2810, "Ras Frostwhisper" } },
		{ 0.673, 0.150, { 2806, "Lady Illucia Barov" } },
		{ 0.675, 0.482, { 2812, "The Ravenian" } },
		{ 0.792, 0.296, { 2807, "Lord Alexei Barov" } },
	},
	-- Onyxia's Lair
	[448070] = { inst = 249,
		{ 0.672, 0.310, { 1084, "Onyxia" } },
	},
	-- Molten Core
	[448058] = { inst = 409,
		{ 0.315, 0.690, { 666, "Garr" } },
		{ 0.331, 0.485, { 665, "Gehennas" } },
		{ 0.524, 0.776, { 668, "Baron Geddon" } },
		{ 0.558, 0.853, { 667, "Shazzrah" } },
		{ 0.562, 0.534, { 672, "Ragnaros" } },
		{ 0.659, 0.375, { 663, "Lucifron" } },
		{ 0.689, 0.576, { 670, "Golemagg the Incinerator" } },
		{ 0.694, 0.237, { 664, "Magmadar" } },
		{ 0.828, 0.825, { 669, "Sulfuron Harbinger" } },
		{ 0.842, 0.653, { 671, "Majordomo Executus" } },
	},
	-- Blackwing Lair
	[447770] = { inst = 469,
		{ 0.333, 0.275, { 611, "Vaelastrasz the Corrupt" } },
		{ 0.419, 0.602, { 610, "Razorgore the Untamed" } },
	},
	[447794] = { inst = 469,
		{ 0.349, 0.210, { 614, "Ebonroc" } },
		{ 0.464, 0.430, { 613, "Firemaw" } },
		{ 0.506, 0.617, { 612, "Broodlord Lashlayer" } },
	},
	[447806] = { inst = 469,
		{ 0.355, 0.371, { 615, "Flamegor" } },
		{ 0.394, 0.726, { 616, "Chromaggus" } },
		{ 0.704, 0.725, { 617, "Nefarian" } },
	},
	-- Ruins of Ahn'Qiraj
	[449748] = { inst = 509,
		{ 0.329, 0.361, { 720, "Moam" } },
		{ 0.429, 0.696, { 723, "Ossirian the Unscarred" } },
		{ 0.564, 0.357, { 718, "Kurinnaxx" } },
		{ 0.584, 0.491, { 719, "General Rajaxx" } },
		{ 0.617, 0.905, { 722, "Ayamiss the Hunter" } },
		{ 0.698, 0.621, { 721, "Buru the Gorger" } },
	},
	-- Temple of Ahn'Qiraj
	[450110] = { inst = 531,
		{ 0.285, 0.497, { 710, "Silithid Royalty" } },
		{ 0.302, 0.819, { 716, "Ouro" } },
		{ 0.435, 0.504, { 714, "Princess Huhuran" } },
		{ 0.446, 0.336, { 711, "Battleguard Sartura" } },
		{ 0.607, 0.697, { 0, "Emperor Vek'lor" }, { 0, "Emperor Vek'nilash" } },
		{ 0.623, 0.219, { 712, "Fankriss the Unyielding" } },
		{ 0.721, 0.179, { 713, "Viscidus" } },
	},
	[450122] = { inst = 531,
		{ 0.458, 0.522, { 709, "The Prophet Skeram" } },
	},
	[450134] = { inst = 531,
		{ 0.571, 0.625, { 717, "C'Thun" } },
	},
	-- Naxxramas
	[252466] = { inst = 533,
		{ 0.266, 0.146, { 1120, "Thaddius" } },
		{ 0.463, 0.438, { 1108, "Gluth" } },
		{ 0.541, 0.417, { 1118, "Patchwerk" } },
		{ 0.616, 0.532, { 1111, "Grobbulus" } },
	},
	[252478] = { inst = 533,
		{ 0.307, 0.470, { 1107, "Anub'Rekhan" } },
		{ 0.442, 0.361, { 1110, "Grand Widow Faerlina" } },
		{ 0.686, 0.153, { 1116, "Maexxna" } },
	},
	[252490] = { inst = 533,
		{ 0.301, 0.768, { 1121, "The Four Horsemen" } },
		{ 0.427, 0.460, { 1113, "Instructor Razuvious" } },
		{ 0.675, 0.596, { 1109, "Gothik the Harvester" } },
	},
	[252502] = { inst = 533,
		{ 0.346, 0.565, { 1117, "Noth the Plaguebringer" } },
		{ 0.498, 0.457, { 1112, "Heigan the Unclean" } },
		{ 0.760, 0.284, { 1115, "Loatheb" } },
	},
	[255178] = { inst = 533,
		{ 0.365, 0.223, { 1114, "Kel'Thuzad" } },
		{ 0.565, 0.675, { 1119, "Sapphiron" } },
	},
}
-- DUNGEON_MAPS end

-- Where the rooms lie on those drawings: instance -> the room as the game names it, in small letters -> first file of the
-- drawing -> { middle x, middle y, width, height }, 0 to 1
-- DUNGEON_ROOMS: written by tools/build_dungeon_rooms.py, do not edit by hand
ns.DUNGEON_ROOMS = {
	[36] = { -- The Deadmines
		["goblin foundry"] = { [449591] = { 0.611, 0.645, 0.137, 0.209 }, [449603] = { 0.124, 0.812, 0.153, 0.234 } },
		["ironclad cove"] = { [449603] = { 0.504, 0.394, 0.505, 0.440 } },
		["mast room"] = { [449591] = { 0.481, 0.873, 0.118, 0.146 } },
	},
	[43] = { -- Wailing Caverns
		["crag of the everliving"] = { [448454] = { 0.593, 0.658, 0.203, 0.548 } },
		["dreamer's rock"] = { [448454] = { 0.357, 0.144, 0.169, 0.202 } },
		["pit of fangs"] = { [448454] = { 0.141, 0.414, 0.270, 0.401 } },
		["screaming gully"] = { [448454] = { 0.337, 0.348, 0.184, 0.238 } },
		["winding chasm"] = { [448454] = { 0.643, 0.821, 0.288, 0.358 } },
	},
	[48] = { -- Blackfathom Deeps
		["aku'mai's lair"] = { [447590] = { 0.737, 0.841, 0.348, 0.185 } },
		["moonshrine ruins"] = { [447590] = { 0.404, 0.741, 0.173, 0.341 } },
		["moonshrine sanctum"] = { [447590] = { 0.497, 0.815, 0.132, 0.183 } },
		["the drowned sacellum"] = { [447578] = { 0.505, 0.399, 0.213, 0.208 } },
		["the forgotten pool"] = { [447602] = { 0.566, 0.362, 0.261, 0.665 } },
		["the pool of ask'ar"] = { [447578] = { 0.322, 0.620, 0.315, 0.513 } },
	},
	[90] = { -- Gnomeregan
		["engineering labs"] = { [449640] = { 0.442, 0.766, 0.188, 0.283 }, [449652] = { 0.673, 0.819, 0.142, 0.213 } },
		["launch bay"] = { [449628] = { 0.252, 0.685, 0.307, 0.438 }, [449640] = { 0.273, 0.319, 0.182, 0.352 } },
		["the clean zone"] = { [449580] = { 0.385, 0.675, 0.118, 0.184 }, [449628] = { 0.645, 0.636, 0.118, 0.184 } },
		["the clockwerk run"] = { [449580] = { 0.608, 0.348, 0.100, 0.141 } },
		["the dormitory"] = { [449580] = { 0.439, 0.775, 0.233, 0.344 }, [449628] = { 0.785, 0.769, 0.207, 0.277 } },
		["the hall of gears"] = { [449580] = { 0.497, 0.500, 0.210, 0.314 }, [449628] = { 0.754, 0.464, 0.221, 0.332 } },
		["tinkers' court"] = { [449652] = { 0.314, 0.304, 0.198, 0.314 } },
	},
	[189] = { -- Scarlet Monastery
		["athenaeum"] = { [449772] = { 0.833, 0.490, 0.146, 0.725 } },
		["chamber of atonement"] = { [449760] = { 0.702, 0.627, 0.077, 0.129 } },
		["chapel gardens"] = { [449796] = { 0.493, 0.657, 0.178, 0.386 } },
		["crusader's armory"] = { [449784] = { 0.728, 0.352, 0.132, 0.243 } },
		["crusader's chapel"] = { [449796] = { 0.490, 0.285, 0.190, 0.325 } },
		["footman's armory"] = { [449784] = { 0.728, 0.567, 0.132, 0.188 } },
		["forlorn cloister"] = { [449760] = { 0.402, 0.563, 0.339, 0.320 } },
		["gallery of treasures"] = { [449772] = { 0.501, 0.300, 0.137, 0.345 } },
		["hall of champions"] = { [449784] = { 0.786, 0.107, 0.089, 0.131 } },
		["honor's tomb"] = { [449760] = { 0.244, 0.563, 0.086, 0.139 } },
		["huntsman's cloister"] = { [449772] = { 0.320, 0.608, 0.179, 0.269 } },
		["training grounds"] = { [449784] = { 0.669, 0.815, 0.090, 0.198 } },
	},
	[129] = { -- Razorfen Downs
		["spiral of thorns"] = { [448094] = { 0.462, 0.579, 0.528, 0.621 } },
		["the bone pile"] = { [448094] = { 0.857, 0.468, 0.229, 0.348 } },
		["the caller's chamber"] = { [448094] = { 0.590, 0.349, 0.216, 0.262 } },
		["the murder pens"] = { [448094] = { 0.753, 0.323, 0.220, 0.423 } },
	},
	[70] = { -- Uldaman
		["dig three"] = { [448430] = { 0.270, 0.331, 0.053, 0.078 } },
		["dig two"] = { [448430] = { 0.595, 0.903, 0.093, 0.128 } },
		["echomok cavern"] = { [448430] = { 0.294, 0.603, 0.062, 0.100 } },
		["hall of the crafters"] = { [448430] = { 0.429, 0.193, 0.130, 0.318 }, [448442] = { 0.587, 0.491, 0.261, 0.407 } },
		["hall of the keepers"] = { [448430] = { 0.594, 0.730, 0.162, 0.267 } },
		["khaz'goroth's seat"] = { [448442] = { 0.553, 0.506, 0.152, 0.227 } },
		["map chamber"] = { [448430] = { 0.450, 0.733, 0.125, 0.150 } },
		["temple hall"] = { [448430] = { 0.450, 0.465, 0.124, 0.163 } },
		["the stone vault"] = { [448430] = { 0.272, 0.254, 0.143, 0.162 } },
	},
	[349] = { -- Maraudon
		["earth song falls"] = { [449688] = { 0.292, 0.477, 0.151, 0.305 } },
		["foulspore cavern"] = { [449676] = { 0.393, 0.341, 0.502, 0.362 } },
		["poison falls"] = { [449676] = { 0.299, 0.584, 0.293, 0.364 } },
		["the noxious hollow"] = { [449676] = { 0.406, 0.197, 0.163, 0.297 } },
		["the wicked grotto"] = { [449676] = { 0.511, 0.708, 0.568, 0.514 } },
		["vyletongue seat"] = { [449676] = { 0.374, 0.809, 0.170, 0.246 } },
		["zaetar's grave"] = { [449688] = { 0.356, 0.778, 0.323, 0.214 } },
	},
	[109] = { -- The Temple of Atal'Hakkar
		["chamber of the dreamer"] = { [452514] = { 0.663, 0.875, 0.157, 0.207 } },
		["hall of serpents"] = { [452514] = { 0.499, 0.457, 0.309, 0.557 } },
		["hall of the cursed"] = { [452514] = { 0.500, 0.456, 0.310, 0.479 } },
		["lair of the chosen"] = { [452514] = { 0.760, 0.467, 0.138, 0.235 } },
		["sanctum of the fallen god"] = { [452514] = { 0.240, 0.457, 0.138, 0.255 } },
		["the pit of refuse"] = { [452514] = { 0.497, 0.459, 0.203, 0.294 } },
		["the pit of sacrifice"] = { [452514] = { 0.500, 0.449, 0.247, 0.364 } },
	},
	[230] = { -- Blackrock Depths
		["chamber of enchantment"] = { [447650] = { 0.564, 0.437, 0.146, 0.268 } },
		["dark iron highway"] = { [447638] = { 0.308, 0.552, 0.250, 0.197 } },
		["detention block"] = { [447638] = { 0.440, 0.815, 0.193, 0.349 } },
		["east garrison"] = { [447638] = { 0.435, 0.629, 0.081, 0.091 }, [447650] = { 0.442, 0.872, 0.080, 0.139 } },
		["hall of crafting"] = { [447638] = { 0.643, 0.250, 0.095, 0.145 }, [447650] = { 0.633, 0.546, 0.089, 0.136 } },
		["halls of the law"] = { [447638] = { 0.516, 0.639, 0.134, 0.187 } },
		["mold foundry"] = { [447650] = { 0.497, 0.345, 0.087, 0.159 } },
		["ring of the law"] = { [447638] = { 0.519, 0.616, 0.144, 0.174 }, [447650] = { 0.501, 0.887, 0.100, 0.162 } },
		["shadowforge city"] = { [447638] = { 0.553, 0.375, 0.384, 0.541 }, [447650] = { 0.549, 0.662, 0.359, 0.505 } },
		["shrine of thaurissan"] = { [447650] = { 0.556, 0.915, 0.045, 0.130 } },
		["summoners' tomb"] = { [447650] = { 0.537, 0.247, 0.114, 0.150 } },
		["the black vault"] = { [447650] = { 0.601, 0.669, 0.044, 0.067 } },
		["the domicile"] = { [447650] = { 0.556, 0.700, 0.079, 0.104 } },
		["the grim guzzler"] = { [447650] = { 0.495, 0.626, 0.082, 0.127 } },
		["the imperial seat"] = { [447650] = { 0.896, 0.119, 0.093, 0.098 } },
		["the iron hall"] = { [447650] = { 0.800, 0.119, 0.100, 0.068 } },
		["the lyceum"] = { [447650] = { 0.661, 0.126, 0.177, 0.225 } },
		["the manufactory"] = { [447650] = { 0.378, 0.700, 0.082, 0.145 } },
		["the molten bridge"] = { [447650] = { 0.657, 0.290, 0.187, 0.248 } },
		["west garrison"] = { [447638] = { 0.356, 0.523, 0.061, 0.097 }, [447650] = { 0.384, 0.786, 0.092, 0.120 } },
	},
	[229] = { -- Blackrock Spire
		["blackrock stadium"] = { [447734] = { 0.496, 0.274, 0.176, 0.280 } },
		["chamber of battle"] = { [447722] = { 0.564, 0.590, 0.115, 0.167 } },
		["dragonspire hall"] = { [447710] = { 0.357, 0.221, 0.130, 0.220 }, [447722] = { 0.304, 0.184, 0.017, 0.066 } },
		["hall of binding"] = { [447722] = { 0.304, 0.271, 0.069, 0.108 } },
		["hall of blackhand"] = { [447734] = { 0.350, 0.274, 0.136, 0.102 } },
		["halycon's lair"] = { [447710] = { 0.378, 0.856, 0.072, 0.085 } },
		["hordemar city"] = { [447662] = { 0.523, 0.539, 0.312, 0.448 }, [447674] = { 0.523, 0.539, 0.312, 0.448 }, [447686] = { 0.523, 0.539, 0.312, 0.448 }, [447698] = { 0.468, 0.549, 0.202, 0.468 }, [447710] = { 0.434, 0.703, 0.206, 0.234 }, [447722] = { 0.468, 0.539, 0.202, 0.448 } },
		["mok'doom"] = { [447686] = { 0.402, 0.597, 0.118, 0.133 } },
		["skitterweb tunnels"] = { [447662] = { 0.607, 0.737, 0.115, 0.113 }, [447674] = { 0.584, 0.737, 0.160, 0.113 } },
		["spire throne"] = { [447734] = { 0.363, 0.496, 0.144, 0.113 } },
		["tazz'alaor"] = { [447662] = { 0.592, 0.579, 0.162, 0.151 }, [447674] = { 0.581, 0.618, 0.137, 0.230 } },
		["tazz'alor"] = { [447662] = { 0.592, 0.579, 0.162, 0.151 }, [447674] = { 0.581, 0.618, 0.137, 0.230 } },
		["the furnace"] = { [447734] = { 0.588, 0.389, 0.161, 0.253 } },
		["the rookery"] = { [447722] = { 0.335, 0.420, 0.123, 0.191 } },
		["the storehouse"] = { [447710] = { 0.540, 0.849, 0.053, 0.058 } },
	},
	[429] = { -- Dire Maul
		["capital gardens"] = { [449520] = { 0.738, 0.532, 0.425, 0.775 } },
		["court of the highborne"] = { [449520] = { 0.334, 0.532, 0.400, 0.754 }, [449532] = { 0.447, 0.496, 0.357, 0.814 } },
		["gordok's seat"] = { [449508] = { 0.319, 0.324, 0.158, 0.359 } },
		["halls of destruction"] = { [449508] = { 0.307, 0.654, 0.188, 0.302 } },
		["prison of immol'thar"] = { [449544] = { 0.386, 0.575, 0.528, 0.683 } },
		["the athenaeum"] = { [449544] = { 0.717, 0.193, 0.278, 0.193 } },
		["the conservatory"] = { [449568] = { 0.401, 0.713, 0.196, 0.453 } },
		["the hidden reach"] = { [449556] = { 0.639, 0.362, 0.577, 0.233 } },
		["the maul"] = { [449520] = { 0.934, 0.616, 0.041, 0.251 } },
		["the shrine of eldretharr"] = { [449568] = { 0.598, 0.293, 0.298, 0.396 } },
		["warpwood quarter"] = { [449556] = { 0.208, 0.500, 0.308, 0.648 } },
	},
	[329] = { -- Stratholme
		["alonsus chapel"] = { [448334] = { 0.674, 0.732, 0.030, 0.039 } },
		["crusaders' square"] = { [448322] = { 0.341, 0.316, 0.250, 0.359 } },
		["elders' square"] = { [448334] = { 0.648, 0.743, 0.137, 0.252 } },
		["festival lane"] = { [448322] = { 0.828, 0.321, 0.212, 0.490 } },
		["king's square"] = { [448322] = { 0.655, 0.628, 0.324, 0.428 } },
		["main gate"] = { [448322] = { 0.662, 0.885, 0.060, 0.041 } },
		["market row"] = { [448322] = { 0.595, 0.254, 0.334, 0.344 } },
		["service entrance"] = { [448334] = { 0.677, 0.846, 0.035, 0.079 } },
		["slaughter square"] = { [448334] = { 0.422, 0.191, 0.222, 0.323 } },
		["the crimson throne"] = { [448322] = { 0.203, 0.821, 0.092, 0.138 } },
		["the gauntlet"] = { [448334] = { 0.644, 0.356, 0.381, 0.548 } },
		["the hall of lights"] = { [448322] = { 0.256, 0.395, 0.094, 0.165 } },
		["the hoard"] = { [448322] = { 0.097, 0.535, 0.147, 0.157 } },
		["the scarlet bastion"] = { [448322] = { 0.252, 0.560, 0.173, 0.515 } },
		["the slaughter house"] = { [448334] = { 0.392, 0.204, 0.064, 0.080 } },
	},
	[289] = { -- Scholomance
		["barov family vault"] = { [5332460] = { 0.780, 0.299, 0.140, 0.091 } },
		["chamber of summoning"] = { [5332436] = { 0.517, 0.256, 0.251, 0.191 } },
		["hall of secrets"] = { [5332448] = { 0.722, 0.230, 0.107, 0.270 } },
		["hall of the damned"] = { [5332448] = { 0.881, 0.461, 0.180, 0.161 } },
		["headmaster's study"] = { [5332448] = { 0.724, 0.465, 0.154, 0.232 }, [5332460] = { 0.673, 0.303, 0.119, 0.179 } },
		["the coven"] = { [5332448] = { 0.726, 0.700, 0.071, 0.269 } },
		["the great ossuary"] = { [5332436] = { 0.329, 0.778, 0.175, 0.387 }, [5332448] = { 0.317, 0.725, 0.188, 0.415 } },
		["the laboratory"] = { [5332460] = { 0.405, 0.814, 0.098, 0.333 } },
		["the reliquary"] = { [5332424] = { 0.725, 0.538, 0.283, 0.435 } },
		["the shadow vault"] = { [5332460] = { 0.671, 0.143, 0.060, 0.207 } },
		["the viewing room"] = { [5332436] = { 0.501, 0.705, 0.153, 0.294 } },
		["vault of the ravenian"] = { [5332460] = { 0.675, 0.460, 0.098, 0.206 } },
	},
	[409] = { -- Molten Core
		["magmadar cavern"] = { [448058] = { 0.670, 0.317, 0.120, 0.306 } },
		["ragnaros' lair"] = { [448058] = { 0.535, 0.568, 0.214, 0.290 } },
	},
	[469] = { -- Blackwing Lair
		["dragonmaw garrison"] = { [447770] = { 0.418, 0.606, 0.324, 0.491 } },
		["halls of strife"] = { [447782] = { 0.421, 0.637, 0.453, 0.673 }, [447794] = { 0.481, 0.734, 0.363, 0.532 } },
		["nefarian's lair"] = { [447806] = { 0.703, 0.729, 0.333, 0.541 } },
		["shadow wing lair"] = { [447770] = { 0.347, 0.270, 0.287, 0.420 }, [447782] = { 0.444, 0.320, 0.221, 0.315 } },
	},
	[509] = { -- Ruins of Ahn'Qiraj
		["general's terrace"] = { [449748] = { 0.585, 0.507, 0.106, 0.179 } },
		["scarab terrace"] = { [449748] = { 0.624, 0.239, 0.159, 0.199 } },
		["the comb"] = { [449748] = { 0.604, 0.886, 0.172, 0.219 } },
		["the hatchery"] = { [449748] = { 0.684, 0.677, 0.199, 0.358 } },
		["the reservoir"] = { [449748] = { 0.419, 0.438, 0.305, 0.279 } },
		["watchers' terrace"] = { [449748] = { 0.452, 0.677, 0.186, 0.318 } },
	},
	[533] = { -- Naxxramas
		["kel'thuzad chamber"] = { [255178] = { 0.366, 0.232, 0.362, 0.459 } },
		["kel'thuzad's chamber"] = { [255178] = { 0.366, 0.232, 0.362, 0.459 } },
		["maexxna's nest"] = { [252478] = { 0.688, 0.165, 0.111, 0.184 } },
		["sapphiron's lair"] = { [255178] = { 0.603, 0.687, 0.463, 0.626 } },
		["the arachnid quarter"] = { [252478] = { 0.433, 0.546, 0.372, 0.499 } },
		["the construct quarter"] = { [252466] = { 0.539, 0.623, 0.326, 0.529 } },
		["the halls of reanimation"] = { [252466] = { 0.307, 0.209, 0.184, 0.276 } },
		["the horsemen's assembly"] = { [252490] = { 0.312, 0.754, 0.157, 0.235 } },
		["the military quarter"] = { [252490] = { 0.548, 0.423, 0.317, 0.446 } },
		["the necrotic vault"] = { [252502] = { 0.767, 0.284, 0.099, 0.175 } },
		["the outer ring"] = { [252466] = { 0.492, 0.487, 0.468, 0.702 }, [252478] = { 0.503, 0.487, 0.468, 0.702 }, [252490] = { 0.493, 0.484, 0.427, 0.640 }, [252502] = { 0.503, 0.485, 0.428, 0.640 } },
		["the plague quarter"] = { [252502] = { 0.453, 0.427, 0.312, 0.435 } },
	},
}
-- DUNGEON_ROOMS end

-- Dungeon & Raid entrances: [uiMapID] = { { x, y, name, minLvl, maxLvl, isRaid [, foreverOnly] }, ... }
ns.DUNGEONS = {
	[1413] = { -- The Barrens
		{ 0.462, 0.362, "Wailing Caverns", 17, 24, false },
		{ 0.429, 0.902, "Razorfen Kraul", 29, 38, false },
		{ 0.491, 0.941, "Razorfen Downs", 37, 46, false },
	},
	[1416] = { -- Alterac Mountains
		{ 0.085, 0.593, "City of Dalaran", 28, 35, false, true },
	},
	[1418] = { -- Badlands
		{ 0.428, 0.134, "Uldaman", 41, 51, false },
	},
	[1420] = { -- Tirisfal Glades
		{ 0.854, 0.322, "Scarlet Monastery", 26, 45, false },
	},
	[1421] = { -- Silverpine Forest
		{ 0.448, 0.678, "Shadowfang Keep", 22, 30, false },
	},
	[1422] = { -- Western Plaguelands
		{ 0.697, 0.732, "Scholomance", 58, 60, false },
	},
	[1423] = { -- Eastern Plaguelands
		{ 0.308, 0.144, "Stratholme (Main Gate)", 58, 60, false },
		{ 0.479, 0.239, "Stratholme (Service Gate)", 58, 60, false },
		{ 0.398, 0.258, "Naxxramas", 60, 60, true },
	},
	[1426] = { -- Dun Morogh
		{ 0.243, 0.398, "Gnomeregan", 29, 38, false },
	},
	[1427] = { -- Searing Gorge
		{ 0.348, 0.853, "Blackrock Mountain (BRD / BRS / MC / BWL)", 52, 60, false },
	},
	[1428] = { -- Burning Steppes
		{ 0.294, 0.383, "Blackrock Mountain (BRD / BRS / MC / BWL)", 52, 60, false },
	},
	[1434] = { -- Stranglethorn Vale
		{ 0.213, 0.278, "The Drowned City", 35, 42, false, true },
		{ 0.539, 0.176, "Zul'Gurub", 60, 60, true },
	},
	[1435] = { -- Swamp of Sorrows
		{ 0.699, 0.536, "Temple of Atal'Hakkar (Sunken Temple)", 50, 56, false },
	},
	[1436] = { -- Westfall
		{ 0.425, 0.717, "The Deadmines", 17, 26, false },
	},
	[1437] = { -- Wetlands
		{ 0.478, 0.562, "Excavation Site: Wetlands", 26, 33, false, true },
	},
	[1440] = { -- Ashenvale
		{ 0.145, 0.142, "Blackfathom Deeps", 24, 32, false },
	},
	[1443] = { -- Desolace
		{ 0.291, 0.625, "Maraudon", 46, 55, false },
	},
	[1444] = { -- Feralas
		{ 0.589, 0.415, "Dire Maul", 55, 60, false },
	},
	[1445] = { -- Dustwallow Marsh
		{ 0.753, 0.141, "Alcaz Prison", 48, 55, false, true },
		{ 0.526, 0.768, "Onyxia's Lair", 60, 60, true },
	},
	[1446] = { -- Tanaris
		{ 0.387, 0.200, "Zul'Farrak", 44, 54, false },
	},
	[1447] = { -- Azshara
		{ 0.386, 0.332, "Blackmaw Hold", 55, 60, false, true },
	},
	[1449] = { -- Un'Goro Crater
		{ 0.481, 0.061, "The Shaper's Terrace", 58, 60, false, true },
	},
	[1451] = { -- Silithus
		{ 0.286, 0.924, "Ruins & Temple of Ahn'Qiraj", 60, 60, true },
	},
	[1453] = { -- Stormwind City
		{ 0.423, 0.590, "The Stockade", 24, 32, false },
	},
	[1454] = { -- Orgrimmar
		{ 0.526, 0.490, "Ragefire Chasm", 13, 18, false },
	},
	[1455] = { -- Ironforge
		{ 0.277, 0.479, "The Hall of Thanes", 13, 20, false, true },
	},
	[1458] = { -- Undercity
		{ 0.725, 0.114, "Ruins of Lordaeron", 15, 22, false, true },
	},
	[2548] = { -- Riverglades (WoW Forever)
		{ 0.375, 0.373, "Krol'dok Stronghold", 40, 47, false, true },
	},
}

-- Dungeon Journal (a WoW Forever addon by another author) opens a dungeon's page with "/dj <key>".
-- [entrance name: lower case, letters and digits only, no leading "the"] = that key. Raids have no key there.
-- An entrance shared by several dungeons or wings opens the first one; the journal switches between them.
ns.DUNGEON_JOURNAL_KEYS = {
	ragefirechasm = "rfc",
	hallofthanes = "hall",
	deadmines = "deadmines",
	ruinsoflordaeron = "ruins",
	wailingcaverns = "wc",
	shadowfangkeep = "sfk",
	blackfathomdeeps = "bfd",
	stockade = "stockade",
	stormwindstockade = "stockade",
	gnomeregan = "gnomeregan",
	razorfenkraul = "rfk",
	razorfendowns = "rfd",
	cityofdalaran = "dalaran",
	dalaran = "dalaran",
	excavationsitewetlands = "exca",
	scarletmonastery = "smgy",
	uldaman = "uldaman",
	zulfarrak = "zf",
	templeofatalhakkar = "st",
	sunkentemple = "st",
	maraudon = "mara",
	blackrockmountain = "brd",
	blackrockdepths = "brd",
	blackrockspire = "lbrs",
	lowerblackrockspire = "lbrs",
	upperblackrockspire = "ubrs",
	diremaul = "dme",
	scholomance = "scholo",
	stratholme = "strat",
	stratholmemaingate = "strat",
	stratholmeservicegate = "stratud",
	alcazprison = "alcaz",
	blackmawhold = "blackmaw",
	kroldokstronghold = "kroldok",
	shapersterrace = "shapers",
	drownedcity = "drowned",
}

-- Continent IDs that host hovered zone info
ns.CONTINENT_MAPS = {
	[947]  = true, -- Azeroth (shows Zephras Isle on Forever)
	[1414] = true, -- Kalimdor
	[1415] = true, -- Eastern Kingdoms
}

-- Profession icons for 225+ Artisan Trainers, Specialization Quests, and Expert (150-225) Book Vendors
ns.PROF_ICONS = {
	alchemy        = "Interface\\Icons\\Trade_Alchemy",
	blacksmithing  = "Interface\\Icons\\Trade_BlackSmithing",
	enchanting     = "Interface\\Icons\\Trade_Engraving",
	engineering    = "Interface\\Icons\\Trade_Engineering",
	leatherworking = "Interface\\Icons\\Trade_LeatherWorking",
	tailoring      = "Interface\\Icons\\Trade_Tailoring",
	cooking        = "Interface\\Icons\\INV_Misc_Food_15",
	fishing        = "Interface\\Icons\\Trade_Fishing",
	firstaid       = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
}

-- Verified WoW SkillLine IDs, Apprentice Spell IDs (for localized Classic Era name lookup), and display names
ns.PROF_META = {
	alchemy        = { skillID = 171, spellID = 2259, tr = "Simya",       en = "Alchemy" },
	blacksmithing  = { skillID = 164, spellID = 2018, tr = "Demircilik",  en = "Blacksmithing" },
	enchanting     = { skillID = 333, spellID = 7411, tr = "Büyüleme",    en = "Enchanting" },
	engineering    = { skillID = 202, spellID = 4036, tr = "Mühendislik", en = "Engineering" },
	leatherworking = { skillID = 165, spellID = 2108, tr = "Dericilik",   en = "Leatherworking" },
	tailoring      = { skillID = 197, spellID = 3908, tr = "Terzilik",    en = "Tailoring" },
	cooking        = { skillID = 185, spellID = 2550, tr = "Aşçılık",     en = "Cooking" },
	fishing        = { skillID = 356, spellID = 7620, tr = "Balıkçılık",  en = "Fishing" },
	firstaid       = { skillID = 129, spellID = 3273, tr = "İlk Yardım",  en = "First Aid" },
}

-- Verified Expert (125-225) Book/Trainers, Artisan (225-300) Trainers & Quests, and Spec NPCs for BOTH factions
-- Format: [uiMapID] = { { nx, ny, npcName, profKey, kind, factionBit (1=A, 2=H, 3=Neutral), noteTr, noteEn }, ... }
ns.PROFESSION_NPCS = {
	[1417] = { -- Arathi Highlands
		{ 0.270, 0.588, "Deneb Walker",          "firstaid",       "book",  1, "Uzman İlk Yardım Kitabı (125-225) + Bandaj Kılavuzları", "Expert First Aid Book (125-225) + Bandage Manuals" },
		{ 0.734, 0.368, "Doctor Gregory Victor", "firstaid",       "quest", 2, "Artisan İlk Yardım Görevi (225-300, Lv 35+): Triage",   "Artisan First Aid Quest (225-300, Lv 35+): Triage" },
		{ 0.456, 0.332, "Brumn Winterhoof",      "leatherworking", "spec",  2, "Elemental Dericilik Uzmanlık Görevi & Eğitmeni (225+)", "Elemental Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1418] = { -- Badlands
		{ 0.428, 0.134, "Annora (Uldaman)",      "enchanting",     "artisan", 3, "Artisan Büyüleme Eğitmeni (225-300, Uldaman zindanı içi)", "Artisan Enchanting Trainer (225-300, inside Uldaman)" },
		{ 0.627, 0.574, "Thorkaf Dragoneye",     "leatherworking", "spec",    2, "Dragonscale Dericilik Uzmanlık Görevi & Eğitmeni (225+)",  "Dragonscale Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1424] = { -- Hillsbrad Foothills
		{ 0.636, 0.208, "Daryl Stack",           "tailoring",      "artisan", 2, "Artisan Terzilik Eğitmeni (225-300)", "Artisan Tailoring Trainer (225-300)" },
	},
	[1425] = { -- The Hinterlands
		{ 0.134, 0.434, "Drakk Stonehand",       "leatherworking", "artisan", 1, "Artisan Dericilik Eğitmeni (225-300)", "Artisan Leatherworking Trainer (225-300)" },
	},
	[1427] = { -- Searing Gorge
		{ 0.636, 0.760, "Sarah Tanner",          "leatherworking", "spec",    1, "Elemental Dericilik Uzmanlık Görevi & Eğitmeni (225+)", "Elemental Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1429] = { -- Elwynn Forest
		{ 0.649, 0.706, "Kitta Firewind",        "enchanting",     "expert",  1, "Uzman Büyüleme Eğitmeni (125-225, Tower of Azora)", "Expert Enchanting Trainer (125-225, Tower of Azora)" },
	},
	[1434] = { -- Stranglethorn Vale
		{ 0.274, 0.770, "Old Man Heming",        "fishing",        "book",    3, "Uzman Balıkçılık Kitabı (125-225): The Bass and You",      "Expert Fishing Book (125-225): The Bass and You" },
		{ 0.290, 0.756, "Brikk Keencraft",       "blacksmithing",  "artisan", 3, "Artisan Demircilik Eğitmeni (225-300)",                    "Artisan Blacksmithing Trainer (225-300)" },
		{ 0.284, 0.764, "Oglethorpe Obnoticus",  "engineering",    "spec",    3, "Gnomish Mühendislik Uzmanlık Görevi & Eğitmeni (200+)",    "Gnomish Engineering Spec Quest & Trainer (200+)" },
		{ 0.506, 0.205, "Galvan the Ancient",    "blacksmithing",  "quest",   3, "Demircilik Mithril Order / Armorsmith Görev Zinciri (225+)", "Blacksmithing Mithril Order / Armorsmith Quest Chain (225+)" },
		{ 0.365, 0.341, "Se'Jib",                "leatherworking", "spec",    2, "Tribal Dericilik Uzmanlık Görevi & Eğitmeni (225+)",       "Tribal Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1435] = { -- Swamp of Sorrows
		{ 0.484, 0.555, "Rogvar",                "alchemy",        "artisan", 2, "Artisan Simya Eğitmeni (225-300)", "Artisan Alchemy Trainer (225-300)" },
	},
	[1440] = { -- Ashenvale
		{ 0.495, 0.670, "Shandrina",             "cooking",        "book",    1, "Uzman Aşçılık Kitabı (125-225): Expert Cookbook", "Expert Cooking Book (125-225): Expert Cookbook" },
	},
	[1442] = { -- Stonetalon Mountains
		{ 0.492, 0.572, "Hgarth",                "enchanting",     "expert",  2, "Uzman Büyüleme Eğitmeni (125-225, Sun Rock Retreat)", "Expert Enchanting Trainer (125-225, Sun Rock Retreat)" },
	},
	[1443] = { -- Desolace
		{ 0.261, 0.697, "Wulan",                 "cooking",        "book",    2, "Uzman Aşçılık Kitabı (125-225): Expert Cookbook", "Expert Cooking Book (125-225): Expert Cookbook" },
	},
	[1444] = { -- Feralas
		{ 0.326, 0.438, "Kylanna Windwhisper",   "alchemy",        "artisan", 1, "Artisan Simya Eğitmeni (225-300)",                      "Artisan Alchemy Trainer (225-300)" },
		{ 0.744, 0.431, "Hahrana Ironhide",      "leatherworking", "artisan", 2, "Artisan Dericilik Eğitmeni (225-300)",                  "Artisan Leatherworking Trainer (225-300)" },
		{ 0.894, 0.466, "Caryssia Moonhunter",   "leatherworking", "spec",    1, "Tribal Dericilik Uzmanlık Görevi & Eğitmeni (225+)",    "Tribal Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1445] = { -- Dustwallow Marsh
		{ 0.364, 0.304, "Balai Lok'Wein",           "firstaid",    "book",    2, "Uzman İlk Yardım Kitabı (125-225) + Bandaj Kılavuzları", "Expert First Aid Book (125-225) + Bandage Manuals" },
		{ 0.676, 0.488, "Doctor Gustaf VanHowzen",  "firstaid",    "quest",   1, "Artisan İlk Yardım Görevi (225-300, Lv 35+): Triage",    "Artisan First Aid Quest (225-300, Lv 35+): Triage" },
		{ 0.662, 0.516, "Timothy Worthington",      "tailoring",   "artisan", 1, "Artisan Terzilik Eğitmeni (225-300)",                    "Artisan Tailoring Trainer (225-300)" },
		{ 0.586, 0.601, "Nat Pagle",                "fishing",     "quest",   3, "Artisan Balıkçılık Görevi (225-300, Lv 35+): Angler Extreme", "Artisan Fishing Quest (225-300, Lv 35+): Angler Extreme" },
	},
	[1446] = { -- Tanaris
		{ 0.526, 0.280, "Dirge Quikcleave",      "cooking",        "quest",   3, "Artisan Aşçılık Görevi (225-300, Lv 35+): Clamlette Surprise", "Artisan Cooking Quest (225-300, Lv 35+): Clamlette Surprise" },
		{ 0.522, 0.276, "Buzzek Bracketswing",   "engineering",    "artisan", 3, "Artisan Mühendislik Eğitmeni (225-300)",                       "Artisan Engineering Trainer (225-300)" },
		{ 0.525, 0.273, "Nixx Sprocketspring",   "engineering",    "spec",    3, "Goblin Mühendislik Uzmanlık Görevi & Eğitmeni (200+)",         "Goblin Engineering Spec Quest & Trainer (200+)" },
		{ 0.515, 0.289, "Trenton Lighthammer",   "blacksmithing",  "quest",   3, "Demircilik Mithril Order / Armorsmith Görevi (225+)",          "Blacksmithing Mithril Order / Armorsmith Quest (225+)" },
	},
	[1447] = { -- Azshara
		{ 0.376, 0.654, "Peter Galen",           "leatherworking", "spec",    1, "Dragonscale Dericilik Uzmanlık Görevi & Eğitmeni (225+)", "Dragonscale Leatherworking Spec Quest & Trainer (225+)" },
	},
	[1454] = { -- Orgrimmar
		{ 0.798, 0.241, "Okothos Ironrager",     "blacksmithing",  "spec",    2, "Armorsmith Uzmanlık Görevi & Eğitmeni (225+)",  "Armorsmith Spec Quest & Trainer (225+)" },
		{ 0.794, 0.237, "Borgosh Corebender",    "blacksmithing",  "spec",    2, "Weaponsmith Uzmanlık Görevi & Eğitmeni (225+)", "Weaponsmith Spec Quest & Trainer (225+)" },
	},
	[1455] = { -- Ironforge
		{ 0.500, 0.428, "Grumnus Steelshaper",   "blacksmithing",  "spec",    1, "Armorsmith Uzmanlık Görevi & Eğitmeni (225+)",      "Armorsmith Spec Quest & Trainer (225+)" },
		{ 0.503, 0.432, "Ironus Coldsteel",      "blacksmithing",  "spec",    1, "Weaponsmith Uzmanlık Görevi & Eğitmeni (225+)",     "Weaponsmith Spec Quest & Trainer (225+)" },
		{ 0.695, 0.503, "Tinkmaster Overspark",  "engineering",    "spec",    1, "Gnomish Mühendislik Uzmanlık Görevi & Eğitmeni (200+)", "Gnomish Engineering Spec Quest & Trainer (200+)" },
	},
}

-- Verified walkable hidden mountain passes & unmarked tunnels across Eastern Kingdoms (c=0), Kalimdor (c=1) and Zephras Isle.
-- Zero exploits or cliff jumps: every pass below is an authentic in-game trail or tunnel unmarked on the World Map.
-- Passes with `patch` also repair single-cell terrain pinches in Roads.lua at load time (both Forever & Classic Era).
-- `road`: a tunnel on a road of the map, not a hidden one. Without mx, my and radius the chat does not name it on the way.
-- `era`: the same place on Classic Era, where the zone's map has another frame. contPos of close neighbours is a little apart.
-- The pins: two boot prints on a round piece of parchment for a pass, a cave mouth for a tunnel. All of it is the game's own
-- art, and the numbers are its file ids: the first atlas the client has is drawn (Classic Era has no cave, only the door).
ns.PASS_ART = {
	size = 14,
	paper = 939383,   -- Interface/Store/receipt-parchment-middle
	print = 180055,   -- Textures/Footsteps/BaseFootprint
	warn = 666946,    -- Interface/DialogFrame/DialogIcon-AlertNew-16
	tunnel = { { "FlightMaster_Cave-Taxi_Frame_Gray", 20, 20 }, { "poi-door", 19, 18 } },
}
ns.HIDDEN_PASSES = {
	-- Eastern Kingdoms (c = 0)
	{
		id = "plaguemist_ravine", c = 0, kind = "pass",
		name = "Plaguemist Ravine",
		linkTr = "The Hinterlands <-> Western Plaguelands",
		linkEn = "The Hinterlands <-> Western Plaguelands",
		descTr = "Quel'Danil kuzeyinden Darrowmere Gölü'ne direkt vadi geçidi (~3.3 km kısaltır).",
		descEn = "Direct ravine trail from north of Quel'Danil straight to Darrowmere Lake (saves ~3.3 km).",
		mx = 755, my = -2455, radius = 150, contPos = { 0.524, 0.286 },
		patch = {
			a = { 718.8, -2489.6 },
			b = { 797.9, -2422.9 },
			yards = 109, cost = 260,
			way = { { 739.6, -2468.7 }, { 764.6, -2443.7 } },
		},
		entries = {
			{ mapID = 1425, nx = 0.243, ny = 0.369, sideTr = "Western Plaguelands'e kuzey çıkışı", sideEn = "North trail to Western Plaguelands" },
			{ mapID = 1422, nx = 0.678, ny = 0.845, sideTr = "The Hinterlands'e güney çıkışı",     sideEn = "South trail to The Hinterlands" },
		},
	},
	{
		id = "terrorweb_tunnel", c = 0, kind = "tunnel",
		name = "Terrorweb Tunnel",
		linkTr = "Thondroril River <-> Plaguewood / Stratholme",
		linkEn = "Thondroril River <-> Plaguewood / Stratholme",
		descTr = "Doğu Plaguelands batısındaki nehir kıyısını kuzeydeki Plaguewood'a bağlayan yeraltı tüneli.",
		descEn = "Underground tunnel linking western Thondroril River straight to northern Plaguewood.",
		mx = 2885, my = -2617, radius = 240, contPos = { 0.529, 0.195 },
		entries = {
			{ mapID = 1423, nx = 0.045, ny = 0.334, era = { 0.068, 0.413 }, sideTr = "Güney girişi (Plaguewood'a gider)",    sideEn = "South entrance (to Plaguewood)" },
			{ mapID = 1423, nx = 0.123, ny = 0.229, era = { 0.155, 0.296 }, sideTr = "Kuzey çıkışı (Thondroril'e gider)",    sideEn = "North exit (to Thondroril River)" },
		},
	},
	{
		id = "ravenholdt_tunnel", c = 0, kind = "tunnel",
		name = "Ravenholdt Manor Tunnel",
		linkTr = "Hillsbrad / Alterac -> Ravenholdt Manor",
		linkEn = "Hillsbrad / Alterac -> Ravenholdt Manor",
		descTr = "Hillsbrad kuzeyindeki tepelerden Ravenholdt Malikanesi'ne çıkan gizli dağ tüneli.",
		descEn = "Hidden mountain tunnel climbing from northern Hillsbrad up to Ravenholdt Manor.",
		mx = 21, my = -1467, radius = 120, contPos = { 0.493, 0.317 },
		entries = {
			{ mapID = 1424, nx = 0.781, ny = 0.192, sideTr = "Ravenholdt Malikanesi'ne tünel girişi", sideEn = "Tunnel entrance to Ravenholdt Manor" },
			{ mapID = 1416, nx = 0.791, ny = 0.809, sideTr = "Ravenholdt Malikanesi'ne tünel girişi", sideEn = "Tunnel entrance to Ravenholdt Manor" },
		},
	},
	{
		id = "hillsbrad_hinterlands", c = 0, kind = "pass",
		name = "Hillsbrad - Hinterlands Pass",
		linkTr = "Hillsbrad Foothills <-> The Hinterlands",
		linkEn = "Hillsbrad Foothills <-> The Hinterlands",
		descTr = "Haritada yolu çizili olmayan kuzeydoğu dağ patikası; iki bölgeyi doğrudan bağlar.",
		descEn = "Unmarked mountain footpath directly connecting Hillsbrad Foothills and The Hinterlands.",
		mx = 15, my = -1770, radius = 220, contPos = { 0.508, 0.318 },
		entries = {
			{ mapID = 1424, nx = 0.840, ny = 0.325, sideTr = "The Hinterlands'e dağ patikası",       sideEn = "Mountain trail to The Hinterlands" },
			{ mapID = 1425, nx = 0.090, ny = 0.445, sideTr = "Hillsbrad Foothills'e dağ patikası",   sideEn = "Mountain trail to Hillsbrad Foothills" },
		},
	},
	{
		id = "faldirs_cove", c = 0, kind = "tunnel",
		name = "Faldir's Cove Tunnel",
		linkTr = "Arathi Highlands -> Faldir's Cove",
		linkEn = "Arathi Highlands -> Faldir's Cove",
		descTr = "Güneybatıdaki korsan koyuna ve görev zincirine inen gizli mağara geçidi.",
		descEn = "Hidden cave passage leading down to the secluded southwestern cove and quest hub.",
		mx = -1996, my = -1650, radius = 110, contPos = { 0.501, 0.403 },
		entries = {
			{ mapID = 1417, nx = 0.216, ny = 0.756, sideTr = "Faldir's Cove mağara girişi",          sideEn = "Cave passage to Faldir's Cove" },
		},
	},
	{
		id = "stonewrought_pass", c = 0, kind = "tunnel",
		name = "Stonewrought Pass",
		linkTr = "Loch Modan <-> Searing Gorge",
		linkEn = "Loch Modan <-> Searing Gorge",
		descTr = "Loch Modan güneybatısını doğrudan Searing Gorge'a bağlayan dağ geçidi.",
		descEn = "Mountain pass directly linking southwestern Loch Modan and Searing Gorge.",
		warnTr = "Kapı 'Key to Searing Gorge' anahtarı gerektirir.",
		warnEn = "Gate requires 'Key to Searing Gorge'.",
		mx = -6192, my = -2285, radius = 220, contPos = { 0.519, 0.582 },
		entries = {
			{ mapID = 1432, nx = 0.180, ny = 0.839, sideTr = "Searing Gorge'a geçit kapısı",         sideEn = "Gate passage to Searing Gorge" },
			{ mapID = 1427, nx = 0.788, ny = 0.170, sideTr = "Loch Modan'a geçit kapısı",            sideEn = "Gate passage to Loch Modan" },
		},
	},
	{
		id = "blackrock_mountain", c = 0, kind = "tunnel",
		name = "Blackrock Mountain Passage",
		linkTr = "Searing Gorge <-> Burning Steppes",
		linkEn = "Searing Gorge <-> Burning Steppes",
		descTr = "Blackrock Dağı'nın içinden geçerek Searing Gorge ile Burning Steppes'i bağlar.",
		descEn = "Interior passage through Blackrock Mountain linking Searing Gorge and Burning Steppes.",
		mx = -7627, my = -1106, radius = 280, contPos = { 0.486, 0.643 },
		entries = {
			{ mapID = 1427, nx = 0.349, ny = 0.836, sideTr = "Burning Steppes'e dağ içi geçidi",     sideEn = "Mountain passage to Burning Steppes" },
			{ mapID = 1428, nx = 0.288, ny = 0.450, sideTr = "Searing Gorge'a dağ içi geçidi",       sideEn = "Mountain passage to Searing Gorge" },
		},
	},

	{
		id = "undercity_sewers", c = 0, kind = "tunnel",
		name = "Undercity Sewers",
		linkTr = "Tirisfal Glades <-> Undercity", linkEn = "Tirisfal Glades <-> Undercity",
		descTr = "Şehrin arka girişi: surların batısındaki tünel Undercity'ye iner.",
		descEn = "The back way into the city: a tunnel west of the walls leads down into Undercity.",
		contPos = { 0.437, 0.247 },
		entries = {
			{ mapID = 1420, nx = 0.510, ny = 0.719, sideTr = "Undercity'ye inen tünel ağzı", sideEn = "Tunnel mouth down to Undercity" },
			{ mapID = 1458, nx = 0.384, ny = 0.333, sideTr = "Tirisfal'a çıkan tünel", sideEn = "Tunnel up to Tirisfal Glades" },
		},
	},
	{
		id = "plaguewood_tunnel", c = 0, kind = "tunnel",
		name = "Plaguewood Tunnel",
		linkTr = "Plaguewood <-> Plaguewood'un kuzey yamacı",
		linkEn = "Plaguewood <-> northern slope of Plaguewood",
		descTr = "Stratholme'ün batısındaki kayaların içinden geçen kısa mağara.",
		descEn = "Short cave through the rocks west of Stratholme.",
		mx = 3356, my = -3110, radius = 45, contPos = { 0.544, 0.176 },
		entries = {
			{ mapID = 1423, nx = 0.207, ny = 0.121, era = { 0.248, 0.177 }, sideTr = "Güney ağzı", sideEn = "South mouth" },
		},
	},
	{
		id = "coldridge_pass", c = 0, kind = "tunnel", road = true,
		name = "Coldridge Pass",
		linkTr = "Coldridge Valley <-> Dun Morogh", linkEn = "Coldridge Valley <-> Dun Morogh",
		descTr = "Cüce ve gnome başlangıç vadisinin tek çıkışı.",
		descEn = "The only way out of the dwarf and gnome starting valley.",
		contPos = { 0.452, 0.580 },
		entries = {
			{ mapID = 1426, nx = 0.342, ny = 0.717, sideTr = "Coldridge Valley tarafı", sideEn = "Coldridge Valley side" },
			{ mapID = 1426, nx = 0.355, ny = 0.658, sideTr = "Dun Morogh tarafı", sideEn = "Dun Morogh side" },
		},
	},
	{
		id = "north_gate_pass", c = 0, kind = "tunnel", road = true,
		name = "North Gate Pass",
		linkTr = "Dun Morogh <-> North Gate Outpost <-> Loch Modan", linkEn = "Dun Morogh <-> North Gate Outpost <-> Loch Modan",
		descTr = "Loch Modan'a giden kuzey yolundaki ilk tünel; ikincisi sınırda, yeşil okun yerinde.",
		descEn = "First tunnel of the northern road to Loch Modan; the second is at the border, where the green arrow stands.",
		contPos = { 0.518, 0.537 },
		entries = {
			{ mapID = 1426, nx = 0.821, ny = 0.415, sideTr = "North Gate Outpost'a açılır", sideEn = "Opens to North Gate Outpost" },
		},
	},
	{
		id = "south_gate_pass", c = 0, kind = "tunnel", road = true,
		name = "South Gate Pass",
		linkTr = "Dun Morogh <-> South Gate Outpost <-> Loch Modan", linkEn = "Dun Morogh <-> South Gate Outpost <-> Loch Modan",
		descTr = "Loch Modan'a giden güney yolundaki ilk tünel; ikincisi sınırda, yeşil okun yerinde.",
		descEn = "First tunnel of the southern road to Loch Modan; the second is at the border, where the green arrow stands.",
		contPos = { 0.520, 0.560 },
		entries = {
			{ mapID = 1426, nx = 0.833, ny = 0.524, sideTr = "South Gate Outpost'a açılır", sideEn = "Opens to South Gate Outpost" },
		},
	},
	{
		id = "dun_algaz", c = 0, kind = "tunnel", road = true,
		name = "Dun Algaz",
		linkTr = "Loch Modan <-> Wetlands", linkEn = "Loch Modan <-> Wetlands",
		descTr = "Yol dört tünelden geçer: biri sınırda, yeşil okun yerinde, üçü Wetlands'te.",
		descEn = "The road goes through four tunnels: one at the border, where the green arrow stands, and three in Wetlands.",
		contPos = { 0.526, 0.502 },
		entries = {
			{ mapID = 1437, nx = 0.529, ny = 0.831, sideTr = "Loch Modan'dan gelirken ikinci tünel", sideEn = "Second tunnel from Loch Modan" },
			{ mapID = 1437, nx = 0.502, ny = 0.750, sideTr = "Loch Modan'dan gelirken üçüncü tünel", sideEn = "Third tunnel from Loch Modan" },
			{ mapID = 1437, nx = 0.516, ny = 0.705, sideTr = "Wetlands'e açılan son tünel", sideEn = "Last tunnel, opens to Wetlands" },
		},
	},
	{
		id = "stonesplinter_tunnel", c = 0, kind = "tunnel",
		name = "Stonesplinter Valley Tunnel",
		linkTr = "Stonesplinter Valley'nin kuzeyi <-> güneyi",
		linkEn = "Northern <-> southern part of Stonesplinter Valley",
		descTr = "Trogg vadisinin iki yarısını kayaların içinden bağlar.",
		descEn = "Joins the two halves of the trogg valley through the rocks.",
		mx = -6074, my = -2866, radius = 40, contPos = { 0.536, 0.577 },
		entries = {
			{ mapID = 1432, nx = 0.305, ny = 0.845, sideTr = "Kuzey ağzı", sideEn = "North mouth" },
			{ mapID = 1432, nx = 0.328, ny = 0.880, sideTr = "Güney ağzı", sideEn = "South mouth" },
		},
	},
	{
		id = "strahnbrad_uplands", c = 0, kind = "pass",
		name = "Uplands Path",
		linkTr = "Strahnbrad <-> The Uplands", linkEn = "Strahnbrad <-> The Uplands",
		descTr = "Strahnbrad'ın hemen kuzeyinde, kayaların arasındaki dar aralık.",
		descEn = "Narrow gap between the rocks, right north of Strahnbrad.",
		mx = 790, my = -979, radius = 45, contPos = { 0.482, 0.285 },
		entries = {
			{ mapID = 1416, nx = 0.629, ny = 0.380, sideTr = "Strahnbrad ile Uplands arasındaki aralık", sideEn = "Gap between Strahnbrad and The Uplands" },
		},
	},
	{
		id = "dalaran_lakeside", c = 0, kind = "pass", foreverOnly = true,
		name = "Dalaran Lakeside Path",
		linkTr = "Silverpine Forest <-> Dalaran", linkEn = "Silverpine Forest <-> Dalaran",
		descTr = "Dalaran'ın surlarıyla tepeler arasında, şehrin batısından dolaşan patika.",
		descEn = "Path around the west of the city, between the walls of Dalaran and the hills.",
		mx = 0, my = 560, radius = 130, contPos = { 0.439, 0.315 },
		entries = {
			{ mapID = 1421, nx = 0.659, ny = 0.527, sideTr = "Dalaran'a güney patikası", sideEn = "South path to Dalaran" },
			{ mapID = 1416, nx = 0.128, ny = 0.838, sideTr = "Silverpine Forest'a kuzey patikası", sideEn = "North path to Silverpine Forest" },
		},
	},
	{
		id = "jinthaalor_tunnel", c = 0, kind = "tunnel",
		name = "Jintha'Alor Tunnel",
		linkTr = "Jintha'Alor <-> batısındaki kapalı çukur",
		linkEn = "Jintha'Alor <-> the closed hollow west of it",
		descTr = "Teraslardan batıdaki küçük çukura açılır; çukurun başka girişi yok.",
		descEn = "Leads from the terraces to a small hollow in the west that has no other way in.",
		mx = -279, my = -3719, radius = 45, contPos = { 0.561, 0.331 },
		entries = {
			{ mapID = 1425, nx = 0.568, ny = 0.686, sideTr = "Teraslardaki ağzı", sideEn = "Mouth on the terraces" },
		},
	},
	{
		id = "overlook_cliffs", c = 0, kind = "pass",
		name = "Overlook Cliffs Path",
		linkTr = "The Hinterlands <-> The Overlook Cliffs / Revantusk Village", linkEn = "The Hinterlands <-> The Overlook Cliffs / Revantusk Village",
		descTr = "Yukarıdan sahile ve Revantusk Village'a inen, kayalar arasındaki yol.",
		descEn = "The way down between the rocks to the beach and Revantusk Village.",
		mx = -185, my = -4425, radius = 60, contPos = { 0.580, 0.326 },
		entries = {
			{ mapID = 1425, nx = 0.736, ny = 0.647, sideTr = "Sahile iniş", sideEn = "Way down to the beach" },
		},
	},
	{
		id = "excavation_gorge", c = 0, kind = "pass", foreverOnly = true,
		name = "Thelgen Gorge",
		linkTr = "Dun Algaz <-> Excavation Site: Wetlands", linkEn = "Dun Algaz <-> Excavation Site: Wetlands",
		descTr = "Dun Algaz yolunun altından kazı alanına çıkan dar boğaz.",
		descEn = "Narrow gorge from below the Dun Algaz road up to the excavation site.",
		mx = -3830, my = -2488, radius = 60, contPos = { 0.525, 0.479 },
		entries = {
			{ mapID = 1437, nx = 0.541, ny = 0.667, sideTr = "Kazı alanına çıkan boğazın ağzı", sideEn = "Mouth of the gorge to the excavation site" },
			{ mapID = 1437, nx = 0.469, ny = 0.566, sideTr = "Dun Algaz'a inen boğaz", sideEn = "Gorge down to Dun Algaz" },
		},
	},
	{
		id = "twilight_grove", c = 0, kind = "pass",
		name = "Twilight Grove Path",
		linkTr = "Duskwood <-> Twilight Grove", linkEn = "Duskwood <-> Twilight Grove",
		descTr = "Koruya girilen tek yer: güneydeki kayaların arasından kıvrılan patika.",
		descEn = "The only way into the grove: a path winding through the rocks in the south.",
		mx = -10700, my = -415, radius = 45, contPos = { 0.466, 0.776 },
		entries = {
			{ mapID = 1431, nx = 0.464, ny = 0.577, sideTr = "Twilight Grove girişi", sideEn = "Way into Twilight Grove" },
		},
	},
	{
		id = "dawning_wood_catacombs", c = 0, kind = "tunnel",
		name = "Dawning Wood Catacombs",
		linkTr = "Raven Hill Cemetery'nin doğu mahzeni <-> batı mahzeni",
		linkEn = "East crypt <-> west crypt of Raven Hill Cemetery",
		descTr = "Raven Hill Cemetery'deki iki mahzeni yerin altından bağlar.",
		descEn = "Joins two crypts of Raven Hill Cemetery under the ground.",
		contPos = { 0.446, 0.761 },
		entries = {
			{ mapID = 1431, nx = 0.236, ny = 0.353, sideTr = "Doğu girişi", sideEn = "East entrance" },
			{ mapID = 1431, nx = 0.160, ny = 0.389, sideTr = "Batı girişi", sideEn = "West entrance" },
		},
	},
	{
		id = "crystal_shore", c = 0, kind = "pass",
		name = "Crystal Shore Paths",
		linkTr = "Mistvale Valley <-> The Crystal Shore", linkEn = "Mistvale Valley <-> The Crystal Shore",
		descTr = "Ana yoldan doğu sahiline inen iki patika.",
		descEn = "Two trails from the main road down to the eastern beach.",
		mx = -13560, my = -185, radius = 50, contPos = { 0.458, 0.903 },
		entries = {
			{ mapID = 1434, nx = 0.377, ny = 0.562, sideTr = "Kuzey patikası, Ruins of Aboraz'ın yanından", sideEn = "North trail, past the Ruins of Aboraz" },
			{ mapID = 1434, nx = 0.356, ny = 0.638, sideTr = "Güney patikası, Mistvale Valley'den", sideEn = "South trail, from Mistvale Valley" },
		},
	},
	{
		id = "booty_bay_tunnel", c = 0, kind = "tunnel", road = true,
		name = "Booty Bay Tunnel",
		linkTr = "Stranglethorn Vale <-> Booty Bay", linkEn = "Stranglethorn Vale <-> Booty Bay",
		descTr = "Booty Bay'in karadan girişi.",
		descEn = "The way into Booty Bay by land.",
		contPos = { 0.445, 0.925 },
		entries = {
			{ mapID = 1434, nx = 0.298, ny = 0.722, sideTr = "Booty Bay'e inen tünel", sideEn = "Tunnel down to Booty Bay" },
		},
	},
	{
		id = "garrison_armory_mine", c = 0, kind = "tunnel",
		name = "Garrison Armory Mine",
		linkTr = "Blasted Lands yolu <-> Garrison Armory",
		linkEn = "Blasted Lands road <-> Garrison Armory",
		descTr = "Nethergarde'ın madeni dağın iki yanına açılır.",
		descEn = "Nethergarde's mine opens on both sides of the mountain.",
		contPos = { 0.543, 0.781 },
		entries = {
			{ mapID = 1419, nx = 0.538, ny = 0.118, sideTr = "Yol tarafındaki ağzı", sideEn = "Mouth on the side of the road" },
			{ mapID = 1419, nx = 0.578, ny = 0.146, sideTr = "Garrison Armory tarafındaki ağzı", sideEn = "Mouth at the Garrison Armory" },
		},
	},
	{
		id = "slag_pit", c = 0, kind = "tunnel",
		name = "The Slag Pit",
		linkTr = "The Cauldron <-> The Cauldron'ın doğu yamacı",
		linkEn = "The Cauldron <-> eastern slope of The Cauldron",
		descTr = "Dark Iron madeni çukurun ortasından yukarıdaki yamaca çıkar.",
		descEn = "The Dark Iron mine leads from the middle of the pit up to the slope above.",
		contPos = { 0.492, 0.610 },
		entries = {
			{ mapID = 1427, nx = 0.417, ny = 0.543, sideTr = "Alt girişi, taş köprünün ucunda", sideEn = "Lower entrance, at the end of the stone bridge" },
			{ mapID = 1427, nx = 0.476, ny = 0.473, sideTr = "Üst girişi, yamaçta", sideEn = "Upper entrance, on the slope" },
		},
	},
	{
		id = "kroldok_tunnel", c = 0, kind = "tunnel", foreverOnly = true,
		name = "Krol'dok Tunnel",
		linkTr = "Riverglades <-> Krol'dok Stronghold", linkEn = "Riverglades <-> Krol'dok Stronghold",
		descTr = "Kalenin ana kapısından uzakta, batıdaki ikinci giriş.",
		descEn = "Second way into the stronghold, in the west, away from the main gate.",
		mx = -7641, my = -3712, radius = 45, contPos = { 0.560, 0.646 },
		entries = {
			{ mapID = 2548, nx = 0.374, ny = 0.376, sideTr = "Kaleye açılan tünel", sideEn = "Tunnel into the stronghold" },
		},
	},
	{
		id = "bristle_hills", c = 0, kind = "pass", foreverOnly = true,
		name = "Bristle Hills Pass",
		linkTr = "Bristle Hills <-> Southern Watch", linkEn = "Bristle Hills <-> Southern Watch",
		descTr = "Yola çıkmadan, dağların arasından nehir tarafına iner.",
		descEn = "Leads down to the river between the mountains, away from the road.",
		mx = -8597, my = -3466, radius = 60, contPos = { 0.553, 0.685 },
		entries = {
			{ mapID = 2548, nx = 0.325, ny = 0.659, sideTr = "Bristle Hills ile nehir arası", sideEn = "Between Bristle Hills and the river" },
		},
	},
	{
		id = "windstead_shore", c = 0, kind = "pass", foreverOnly = true,
		name = "Eastwind Shore Gap",
		linkTr = "Windstead <-> Eastwind Shore", linkEn = "Windstead <-> Eastwind Shore",
		descTr = "Tepelerin arasından sahile çıkan aralık.",
		descEn = "Gap through the hills to the shore.",
		mx = -7337, my = -5798, radius = 60, contPos = { 0.619, 0.631 },
		entries = {
			{ mapID = 2548, nx = 0.805, ny = 0.269, sideTr = "Sahile çıkan aralık", sideEn = "Gap to the shore" },
		},
	},
	-- Kalimdor (c = 1)
	{
		id = "talondeep_path", c = 1, kind = "tunnel",
		name = "The Talondeep Path",
		linkTr = "Ashenvale <-> Stonetalon Mountains",
		linkEn = "Ashenvale <-> Stonetalon Mountains",
		descTr = "Barrens'tan dolaşmadan Ashenvale ile Stonetalon'u bağlayan güvenli yeraltı geçidi.",
		descEn = "Safe hidden mountain tunnel linking Ashenvale and Stonetalon without crossing The Barrens.",
		mx = 1721, my = -646, radius = 240, contPos = { 0.481, 0.452 },
		entries = {
			{ mapID = 1440, nx = 0.422, ny = 0.717, sideTr = "Stonetalon Mountains'e tünel girişi",  sideEn = "Tunnel entrance to Stonetalon Mountains" },
			{ mapID = 1442, nx = 0.779, ny = 0.428, sideTr = "Ashenvale'e tünel çıkışı",             sideEn = "Tunnel exit to Ashenvale" },
		},
	},
	{
		id = "sun_rock_path", c = 1, kind = "pass",
		name = "Sun Rock Retreat Back Path",
		linkTr = "Sun Rock Retreat <-> Charred Vale",
		linkEn = "Sun Rock Retreat <-> Charred Vale",
		descTr = "Sun Rock Retreat arkasındaki meşaleli gizli dağ köprüsü; Charred Vale ve Desolace'e kestirme.",
		descEn = "Unmarked torch-lit ridge bridge behind Sun Rock Retreat straight toward Charred Vale & Desolace.",
		mx = 925, my = 1008, radius = 120, contPos = { 0.436, 0.484 },
		entries = {
			{ mapID = 1442, nx = 0.458, ny = 0.612, sideTr = "Charred Vale arka köprü patikası",     sideEn = "Hidden ridge bridge to Charred Vale" },
		},
	},
	{
		id = "orgrimmar_back_gate", c = 1, kind = "pass",
		name = "Orgrimmar Back Gate",
		linkTr = "Orgrimmar <-> Ashenvale / Azshara",
		linkEn = "Orgrimmar <-> Ashenvale / Azshara",
		descTr = "Orgrimmar batı arka kapısından Southfury Nehri üzerinden Ashenvale ve Azshara'ya hızlı çıkış.",
		descEn = "Western back exit of Orgrimmar across the Southfury River into Ashenvale and Azshara.",
		mx = 2559, my = -3750, radius = 220, contPos = { 0.566, 0.417 },
		entries = {
			{ mapID = 1454, nx = 0.155, ny = 0.580, sideTr = "Ashenvale / Azshara arka kapısı",      sideEn = "Back gate to Ashenvale / Azshara" },
			{ mapID = 1440, nx = 0.945, ny = 0.550, sideTr = "Orgrimmar arka kapısına geçiş",        sideEn = "Crossing to Orgrimmar back gate" },
			{ mapID = 1447, nx = 0.105, ny = 0.775, sideTr = "Orgrimmar / Ashenvale nehir geçidi",   sideEn = "River crossing to Orgrimmar / Ashenvale" },
		},
	},
	{
		id = "timbermaw_hold", c = 1, kind = "tunnel",
		name = "Timbermaw Hold",
		linkTr = "Felwood <-> Winterspring <-> Moonglade",
		linkEn = "Felwood <-> Winterspring <-> Moonglade",
		descTr = "Üç kuzey bölgesini dağ içinden birbirine bağlayan Timbermaw tünel ağı.",
		descEn = "Three-way Furbolg mountain tunnel connecting Felwood, Winterspring, and Moonglade.",
		warnTr = "Timbermaw Hold itibarı Unfriendly veya üzeri olursa düşmanlar saldırmaz.",
		warnEn = "Timbermaw Hold reputation Unfriendly+ avoids hostile furbolgs.",
		mx = 7096, my = -2195, radius = 260, contPos = { 0.523, 0.232 },
		entries = {
			{ mapID = 1448, nx = 0.652, ny = 0.079, sideTr = "Winterspring & Moonglade tüneli",      sideEn = "Tunnel to Winterspring & Moonglade" },
			{ mapID = 1452, nx = 0.277, ny = 0.340, sideTr = "Felwood & Moonglade tüneli",           sideEn = "Tunnel to Felwood & Moonglade" },
			{ mapID = 1450, nx = 0.356, ny = 0.735, sideTr = "Felwood & Winterspring tüneli",        sideEn = "Tunnel to Felwood & Winterspring" },
		},
	},
	{
		id = "lost_rigger_cove", c = 1, kind = "tunnel",
		name = "Lost Rigger Cove Tunnel",
		linkTr = "Tanaris -> Lost Rigger Cove",
		linkEn = "Tanaris -> Lost Rigger Cove",
		descTr = "Tanaris doğu kıyısındaki gizli korsan koyuna açılan tek kara mağara tüneli.",
		descEn = "Only overland cave tunnel into the hidden pirate bay of Lost Rigger Cove.",
		mx = -7810, my = -5000, radius = 110, contPos = { 0.600, 0.840 },
		entries = {
			{ mapID = 1446, nx = 0.688, ny = 0.417, sideTr = "Lost Rigger Cove mağara girişi",       sideEn = "Cave entrance to Lost Rigger Cove" },
		},
	},
	{
		id = "darkwhisper_hyjal", c = 1, kind = "tunnel", foreverOnly = true,
		name = "Darkwhisper Gorge Tunnel",
		linkTr = "Winterspring <-> Mount Hyjal",
		linkEn = "Winterspring <-> Mount Hyjal",
		descTr = "Darkwhisper Gorge güneyinden Mount Hyjal'a çıkan dağ tüneli (WoW Forever).",
		descEn = "Mountain tunnel climbing from Darkwhisper Gorge into Mount Hyjal (WoW Forever).",
		mx = 4573, my = -3935, radius = 160, contPos = { 0.571, 0.335 },
		entries = {
			{ mapID = 1452, nx = 0.515, ny = 0.841, sideTr = "Mount Hyjal'a tünel girişi",           sideEn = "Tunnel entrance to Mount Hyjal" },
			{ mapID = 2482, nx = 0.857, ny = 0.739, sideTr = "Winterspring'e tünel çıkışı",          sideEn = "Tunnel exit to Winterspring" },
		},
	},
	{
		id = "valley_of_bones", c = 1, kind = "pass", foreverOnly = true,
		name = "Valley of Bones Pass",
		linkTr = "Desolace <-> Shen'dralas",
		linkEn = "Desolace <-> Shen'dralas",
		descTr = "Desolace güneyinden Shen'dralas'a açılan kanyon geçidi (WoW Forever).",
		descEn = "Canyon pass linking southern Desolace directly to Shen'dralas (WoW Forever).",
		mx = -2036, my = 1456, radius = 220, contPos = { 0.424, 0.605 },
		entries = {
			{ mapID = 1443, nx = 0.635, ny = 0.775, sideTr = "Shen'dralas'a güney geçidi",           sideEn = "South pass to Shen'dralas" },
			{ mapID = 2652, nx = 0.240, ny = 0.220, sideTr = "Desolace'e kuzey geçidi",              sideEn = "North pass to Desolace" },
		},
	},
	{
		id = "hidden_grove", c = 1, kind = "tunnel",
		name = "The Hidden Grove",
		linkTr = "Winterspring <-> The Hidden Grove", linkEn = "Winterspring <-> The Hidden Grove",
		descTr = "Dağların arasındaki koruya girilen tek yer.",
		descEn = "The only way into the grove between the mountains.",
		mx = 7681, my = -4900, radius = 45, contPos = { 0.598, 0.210 },
		entries = {
			{ mapID = 1452, nx = 0.649, ny = 0.190, sideTr = "The Hidden Grove'a açılan tünel", sideEn = "Tunnel into The Hidden Grove" },
		},
	},
	{
		id = "kel_theril_stream", c = 1, kind = "pass",
		name = "Kel'Theril Frozen Stream",
		linkTr = "The Ruins of Kel'Theril <-> Mazthoril", linkEn = "The Ruins of Kel'Theril <-> Mazthoril",
		descTr = "Donmuş dere yatağı, gölden Mazthoril'in yaylasına çıkar.",
		descEn = "The bed of the frozen stream leads from the lake up to the plateau of Mazthoril.",
		mx = 6276, my = -4099, radius = 50, contPos = { 0.575, 0.266 },
		entries = {
			{ mapID = 1452, nx = 0.533, ny = 0.477, sideTr = "Göl ile Mazthoril arası", sideEn = "Between the lake and Mazthoril" },
		},
	},
	{
		id = "darkwhisper_tunnels", c = 1, kind = "tunnel",
		name = "Darkwhisper Gorge Tunnels",
		linkTr = "Darkwhisper Gorge'un çukurları arası",
		linkEn = "Between the hollows of Darkwhisper Gorge",
		descTr = "Boğazın çukurlarını birbirine bağlayan yedi tünelden biri.",
		descEn = "One of seven tunnels that join the hollows of the gorge.",
		contPos = { 0.586, 0.333 },
		entries = {
			{ mapID = 1452, nx = 0.620, ny = 0.787, sideTr = "1. tünel (en güneydoğudaki)", sideEn = "Tunnel 1 (the one farthest southeast)" },
			{ mapID = 1452, nx = 0.612, ny = 0.810, sideTr = "2. tünel", sideEn = "Tunnel 2" },
			{ mapID = 1452, nx = 0.590, ny = 0.847, sideTr = "3. tünel", sideEn = "Tunnel 3" },
			{ mapID = 1452, nx = 0.582, ny = 0.816, sideTr = "4. tünel", sideEn = "Tunnel 4" },
			{ mapID = 1452, nx = 0.558, ny = 0.820, sideTr = "5. tünel", sideEn = "Tunnel 5" },
			{ mapID = 1452, nx = 0.546, ny = 0.844, sideTr = "6. tünel", sideEn = "Tunnel 6" },
			{ mapID = 1452, nx = 0.529, ny = 0.873, sideTr = "7. tünel (en batıdaki)", sideEn = "Tunnel 7 (the one farthest west)" },
		},
	},
	{
		id = "howling_vale", c = 1, kind = "tunnel",
		name = "Howling Vale Tunnel",
		linkTr = "Nightsong Woods <-> The Howling Vale", linkEn = "Nightsong Woods <-> The Howling Vale",
		descTr = "Vadiye girilen tek yer.",
		descEn = "The only way into the vale.",
		mx = 3215, my = -1306, radius = 45, contPos = { 0.500, 0.390 },
		entries = {
			{ mapID = 1440, nx = 0.528, ny = 0.378, sideTr = "The Howling Vale'e açılan tünel", sideEn = "Tunnel into The Howling Vale" },
		},
	},
	{
		id = "nightsong_riverbank", c = 1, kind = "pass",
		name = "Nightsong Riverbank",
		linkTr = "Ashenvale <-> Southfury River / Orgrimmar'ın batı kapısı",
		linkEn = "Ashenvale <-> Southfury River / west gate of Orgrimmar",
		descTr = "Ormandan nehir kıyısına iner; kıyı boyunca Orgrimmar'a ve The Barrens'a gidilir.",
		descEn = "Leads from the woods down to the river; along the bank it goes on to Orgrimmar and The Barrens.",
		mx = 2082, my = -3524, radius = 60, contPos = { 0.559, 0.437 },
		entries = {
			{ mapID = 1440, nx = 0.906, ny = 0.674, sideTr = "Nehir kıyısına iniş", sideEn = "Way down to the riverbank" },
		},
	},
	{
		id = "shattered_strand_descent", c = 1, kind = "pass",
		name = "Shattered Strand Descent",
		linkTr = "Ruins of Eldarath <-> The Shattered Strand", linkEn = "Ruins of Eldarath <-> The Shattered Strand",
		descTr = "Temple of Zin-Malor'un kuzeyinden sahile inen yarık.",
		descEn = "Ravine down to the beach, north of the Temple of Zin-Malor.",
		mx = 3700, my = -5415, radius = 60, contPos = { 0.611, 0.371 },
		entries = {
			{ mapID = 1447, nx = 0.420, ny = 0.484, sideTr = "Sahile iniş", sideEn = "Way down to the beach" },
		},
	},
	{
		id = "eldarath_ravine", c = 1, kind = "pass",
		name = "Eldarath Ravine",
		linkTr = "Ruins of Eldarath <-> Lake Mennar", linkEn = "Ruins of Eldarath <-> Lake Mennar",
		descTr = "Harabelerin güneyinden göl tarafına geçen yarık.",
		descEn = "Ravine from the south of the ruins to the side of the lake.",
		mx = 3065, my = -5515, radius = 60, contPos = { 0.612, 0.395 },
		entries = {
			{ mapID = 1447, nx = 0.443, ny = 0.673, sideTr = "Harabelerle göl arası", sideEn = "Between the ruins and the lake" },
		},
	},
	{
		id = "southridge_ravine", c = 1, kind = "pass",
		name = "Southridge Ravine",
		linkTr = "Azshara'nın yüksek düzlüğü <-> Southridge Beach",
		linkEn = "Highland of Azshara <-> Southridge Beach",
		descTr = "Yüksek düzlükten sahile inen yarık.",
		descEn = "Ravine from the highland down to the beach.",
		mx = 2920, my = -5870, radius = 60, contPos = { 0.625, 0.405 },
		entries = {
			{ mapID = 1447, nx = 0.511, ny = 0.716, sideTr = "Southridge Beach'e iniş", sideEn = "Way down to Southridge Beach" },
		},
	},
	{
		id = "bay_of_storms_tunnel", c = 1, kind = "tunnel",
		name = "Bay of Storms Tunnel",
		linkTr = "Bay of Storms'taki adanın iki kıyısı",
		linkEn = "Both shores of the island in the Bay of Storms",
		descTr = "Adanın içinden geçen kısa mağara.",
		descEn = "Short cave through the island.",
		mx = 3148, my = -6394, radius = 45, contPos = { 0.638, 0.393 },
		entries = {
			{ mapID = 1447, nx = 0.615, ny = 0.649, sideTr = "Adanın içinden geçer", sideEn = "Goes through the island" },
		},
	},
	{
		id = "ruined_reaches_canyon", c = 1, kind = "pass",
		name = "Ruined Reaches Canyon",
		linkTr = "Southridge Beach <-> The Ruined Reaches", linkEn = "Southridge Beach <-> The Ruined Reaches",
		descTr = "Burnun iki sahilini bağlayan kanyon; köprülerin altından geçer.",
		descEn = "Canyon between the two beaches of the headland; it runs under the bridges.",
		mx = 2449, my = -6605, radius = 60, contPos = { 0.642, 0.421 },
		entries = {
			{ mapID = 1447, nx = 0.679, ny = 0.775, sideTr = "Kuzey ağzı (Southridge Beach)", sideEn = "North mouth (Southridge Beach)" },
			{ mapID = 1447, nx = 0.618, ny = 0.921, sideTr = "Güney ağzı (The Ruined Reaches)", sideEn = "South mouth (The Ruined Reaches)" },
		},
	},
	{
		id = "drygulch_tunnel", c = 1, kind = "tunnel",
		name = "Drygulch Ravine Tunnel",
		linkTr = "Razorwind Canyon <-> Drygulch Ravine", linkEn = "Razorwind Canyon <-> Drygulch Ravine",
		descTr = "İki vadiyi kayaların içinden bağlayan kısa mağara.",
		descEn = "Short cave through the rocks between the two ravines.",
		mx = 835, my = -4755, radius = 45, contPos = { 0.593, 0.488 },
		entries = {
			{ mapID = 1411, nx = 0.528, ny = 0.276, sideTr = "İki vadinin arasında", sideEn = "Between the two ravines" },
		},
	},
	{
		id = "merchant_coast_gap", c = 1, kind = "pass",
		name = "Merchant Coast Gap",
		linkTr = "The Barrens <-> The Merchant Coast", linkEn = "The Barrens <-> The Merchant Coast",
		descTr = "Ratchet'in güneyinde, kıyı tepelerinin arasından sahile inen aralık.",
		descEn = "Gap through the coastal hills down to the beach, south of Ratchet.",
		mx = -1367, my = -3765, radius = 60, contPos = { 0.566, 0.577 },
		entries = {
			{ mapID = 1413, nx = 0.630, ny = 0.441, sideTr = "Sahile inen aralık", sideEn = "Gap down to the beach" },
		},
	},
	{
		id = "northwatch_coast", c = 1, kind = "pass",
		name = "Dreadmurk Coast Path",
		linkTr = "The Barrens <-> Dustwallow Marsh", linkEn = "The Barrens <-> Dustwallow Marsh",
		descTr = "Northwatch Hold'un altından, sahil boyunca Dustwallow Marsh'a giden yol.",
		descEn = "Along the beach from below Northwatch Hold to Dustwallow Marsh.",
		mx = -2423, my = -3790, radius = 80, contPos = { 0.568, 0.617 },
		entries = {
			{ mapID = 1413, nx = 0.632, ny = 0.545, sideTr = "Dustwallow Marsh'a giden sahil", sideEn = "Beach to Dustwallow Marsh" },
			{ mapID = 1445, nx = 0.561, ny = 0.166, sideTr = "The Barrens'a giden sahil", sideEn = "Beach to The Barrens" },
		},
	},
	{
		id = "charred_vale_canyon", c = 1, kind = "pass",
		name = "Charred Vale Canyon",
		linkTr = "Mirkfallon Lake <-> The Charred Vale", linkEn = "Mirkfallon Lake <-> The Charred Vale",
		descTr = "Gölün batısından Charred Vale'in kuzeyine inen kanyon.",
		descEn = "Canyon from the west of the lake down to the north of the Charred Vale.",
		mx = 1320, my = 1450, radius = 80, contPos = { 0.425, 0.468 },
		entries = {
			{ mapID = 1442, nx = 0.398, ny = 0.426, sideTr = "Mirkfallon Lake tarafı", sideEn = "Mirkfallon Lake side" },
			{ mapID = 1442, nx = 0.349, ny = 0.562, sideTr = "Charred Vale tarafı", sideEn = "Charred Vale side" },
		},
	},
	{
		id = "windshear_mine", c = 1, kind = "tunnel", foreverOnly = true,
		name = "Windshear Mine",
		linkTr = "Windshear Crag <-> madenin üstündeki kapalı düzlük",
		linkEn = "Windshear Crag <-> the closed terrace above the mine",
		descTr = "Madenin ikinci ağzı, yalnızca içeriden çıkılan bir düzlüğe açılır.",
		descEn = "The second mouth of the mine opens on a terrace one reaches only from inside.",
		contPos = { 0.452, 0.447 },
		entries = {
			{ mapID = 1442, nx = 0.615, ny = 0.338, sideTr = "Madenin girişi", sideEn = "Entrance of the mine" },
			{ mapID = 1442, nx = 0.535, ny = 0.334, sideTr = "Üst çıkış", sideEn = "Upper exit" },
		},
	},
	{
		id = "sishir_canyon", c = 1, kind = "pass",
		name = "Sishir Canyon",
		linkTr = "Webwinder Path <-> Sishir Canyon", linkEn = "Webwinder Path <-> Sishir Canyon",
		descTr = "Yolun batısındaki yarık, örümceklerin kanyonuna çıkar.",
		descEn = "Cleft west of the road, up into the spiders' canyon.",
		mx = 431, my = 490, radius = 50, contPos = { 0.451, 0.504 },
		entries = {
			{ mapID = 1442, nx = 0.568, ny = 0.763, sideTr = "Kanyonun girişi", sideEn = "Way into the canyon" },
		},
	},
	{
		id = "greatwood_path", c = 1, kind = "pass",
		name = "Greatwood Vale Path",
		linkTr = "Malaka'jin <-> Greatwood Vale", linkEn = "Malaka'jin <-> Greatwood Vale",
		descTr = "Malaka'jin'den vadinin güneyine geçen dar aralık.",
		descEn = "Narrow gap from Malaka'jin to the south of the vale.",
		mx = -95, my = -285, radius = 50, contPos = { 0.472, 0.526 },
		entries = {
			{ mapID = 1442, nx = 0.723, ny = 0.926, sideTr = "Malaka'jin ile vadi arası", sideEn = "Between Malaka'jin and the vale" },
		},
	},
	{
		id = "valley_of_spears", c = 1, kind = "pass",
		name = "Valley of Spears Pass",
		linkTr = "Valley of Spears <-> Desolace'in kuzeyi",
		linkEn = "Valley of Spears <-> northern Desolace",
		descTr = "Vadinin içinden kuzeydeki düzlüğe çıkan kıvrımlı geçit.",
		descEn = "Winding pass from inside the valley to the plain in the north.",
		mx = -1490, my = 2730, radius = 60, contPos = { 0.389, 0.583 },
		entries = {
			{ mapID = 1443, nx = 0.338, ny = 0.645, sideTr = "Vadinin içindeki dar yer", sideEn = "Narrow spot inside the valley" },
		},
	},
	{
		id = "brambleblade_tunnel", c = 1, kind = "tunnel",
		name = "Brambleblade Ravine Tunnel",
		linkTr = "Red Cloud Mesa <-> Brambleblade Ravine", linkEn = "Red Cloud Mesa <-> Brambleblade Ravine",
		descTr = "Tauren başlangıç yerinden domuz adamların vadisine açılır.",
		descEn = "Leads from the tauren starting area into the ravine of the quilboars.",
		mx = -3157, my = -977, radius = 45, contPos = { 0.489, 0.651 },
		entries = {
			{ mapID = 1412, nx = 0.556, ny = 0.840, era = { 0.582, 0.849 }, sideTr = "Brambleblade Ravine'e açılan tünel", sideEn = "Tunnel into Brambleblade Ravine" },
		},
	},
	{
		id = "venture_co_mine", c = 1, kind = "tunnel",
		name = "The Venture Co. Mine",
		linkTr = "Mulgore <-> madenin üstündeki kapalı düzlük",
		linkEn = "Mulgore <-> the closed terrace above the mine",
		descTr = "Madenin ikinci ağzı, yalnızca içeriden çıkılan bir düzlüğe açılır.",
		descEn = "The second mouth of the mine opens on a terrace one reaches only from inside.",
		contPos = { 0.493, 0.591 },
		entries = {
			{ mapID = 1412, nx = 0.584, ny = 0.525, era = { 0.616, 0.472 }, sideTr = "Madenin girişi", sideEn = "Entrance of the mine" },
			{ mapID = 1412, nx = 0.571, ny = 0.432, era = { 0.600, 0.360 }, sideTr = "Üst çıkış", sideEn = "Upper exit" },
		},
	},
	{
		id = "feral_scar_tunnel", c = 1, kind = "tunnel",
		name = "Feral Scar Vale Tunnel",
		linkTr = "Feralas <-> Feral Scar Vale", linkEn = "Feralas <-> Feral Scar Vale",
		descTr = "Yeti vadisinin arkasındaki kapalı çukura girilen tek yer.",
		descEn = "The only way into the closed hollow behind the yeti vale.",
		mx = -4960, my = 1653, radius = 45, contPos = { 0.420, 0.725 },
		entries = {
			{ mapID = 1444, nx = 0.551, ny = 0.564, sideTr = "Çukura açılan tünel", sideEn = "Tunnel into the hollow" },
		},
	},
	{
		id = "scalding_ridge", c = 1, kind = "pass", foreverOnly = true,
		name = "Scalding Ridge",
		linkTr = "Dustwallow Marsh sahili <-> Shimmering Flats'in üstündeki sırt",
		linkEn = "Coast of Dustwallow Marsh <-> the shelf above the Shimmering Flats",
		descTr = "Sahilden Scalding Ridge'in içinden güneye çıkan dar kanyon.",
		descEn = "Narrow canyon from the coast south through Scalding Ridge.",
		warnTr = "Shimmering Flats'e inen yamaç dik, düşme hasarına dikkat et.",
		warnEn = "The slope down to the Shimmering Flats is steep: mind the fall.",
		mx = -4600, my = -4545, radius = 60, contPos = { 0.584, 0.717 },
		entries = {
			{ mapID = 1445, nx = 0.667, ny = 0.676, sideTr = "Kanyonun sahildeki ağzı", sideEn = "Mouth of the canyon at the coast" },
			{ mapID = 1441, nx = 0.901, ny = 0.413, sideTr = "Kanyonun güney ağzı", sideEn = "South mouth of the canyon" },
		},
	},
	-- Zephras Isle (world map 2991, WoW Forever)
	{
		id = "shadowgale_gap", c = 2991, kind = "pass", foreverOnly = true,
		name = "Shadowgale Gap",
		linkTr = "Shadowgale Forest <-> nehir kıyısı (Shrine of Akir)",
		linkEn = "Shadowgale Forest <-> the riverbank (Shrine of Akir)",
		descTr = "Ormanın güneyindeki kayaların arasından nehre iner.",
		descEn = "Leads down to the river between the rocks in the south of the forest.",
		mx = 3456, my = 677, radius = 50,
		entries = {
			{ mapID = 2521, nx = 0.639, ny = 0.405, sideTr = "Nehir kıyısına iniş", sideEn = "Way down to the riverbank" },
		},
	},
}

-- Eastern Plaguelands and Stormwind City have another map frame on WoW Forever: the same entrances, in its numbers
if ns.isForever then
	local FOREVER_PLACES = {
		[1423] = { ["Stratholme (Main Gate)"] = { 0.261, 0.092 }, ["Stratholme (Service Gate)"] = { 0.415, 0.177 }, ["Naxxramas"] = { 0.342, 0.195 } },
		[1453] = { ["The Stockade"] = { 0.524, 0.701 } },
	}
	for mapID, places in pairs(FOREVER_PLACES) do
		for _, d in ipairs(ns.DUNGEONS[mapID]) do
			local at = places[d[3]]
			if at then d[1], d[2] = at[1], at[2] end
		end
	end
end

-- Pre-indexed lookups built once at load time (zero allocations during map/minimap refresh)
ns.HIDDEN_PASSES_BY_MAP = {}
ns.HIDDEN_PASSES_BY_CONT = {}
for i = 1, #ns.HIDDEN_PASSES do
	local p = ns.HIDDEN_PASSES[i]
	local cl = ns.HIDDEN_PASSES_BY_CONT[p.c]
	if not cl then
		cl = {}
		ns.HIDDEN_PASSES_BY_CONT[p.c] = cl
	end
	cl[#cl + 1] = p
	if p.entries then
		for j = 1, #p.entries do
			local ent = p.entries[j]
			if ns.isClassicEra and ent.era then ent.nx, ent.ny = ent.era[1], ent.era[2] end -- this zone's map has another frame there
			local ml = ns.HIDDEN_PASSES_BY_MAP[ent.mapID]
			if not ml then
				ml = {}
				ns.HIDDEN_PASSES_BY_MAP[ent.mapID] = ml
			end
			ml[#ml + 1] = { nx = ent.nx, ny = ent.ny, sideTr = ent.sideTr, sideEn = ent.sideEn, pass = p }
		end
		if p.contPos and p.entries[1] then
			local cm = (p.c == 0) and 1415 or 1414
			local cml = ns.HIDDEN_PASSES_BY_MAP[cm]
			if not cml then
				cml = {}
				ns.HIDDEN_PASSES_BY_MAP[cm] = cml
			end
			local first = p.entries[1]
			cml[#cml + 1] = {
				nx = p.contPos[1], ny = p.contPos[2],
				isContinent = true,
				openMapID = first.mapID, openNx = first.nx, openNy = first.ny,
				pass = p,
			}
		end
	end
end

-- Verified overland Zone Entrances / Border Crossings (roads, bridges, gates, lifts, mountain ramps) extracted from
-- CASC road graphs & UiMapAssignment for both WoW Forever (1.60.1) and Classic Era (1.15.9).
-- Direction codes map to ARROW_TEX rotation radians (0 = N, -pi/2 = E, pi = S, +pi/2 = W).
-- Two more numbers are the same place on Classic Era: its maps of Mulgore, Redridge Mountains, Eastern Plaguelands and
-- Stormwind City have another frame.
local DIR_ANGLE = {
	N = 0, NE = -0.785, E = -1.571, SE = -2.356,
	S = 3.142, SW = 2.356, W = 1.571, NW = 0.785,
}
ns.ZONE_ENTRANCES = {
	-- Kalimdor (23 overland zone borders & capital gates/lifts)
	{ a = { 1411, 0.457, 0.122, "N"  }, b = { 1454, 0.497, 0.956, "S"  }, tr = "Orgrimmar Ana Kapısı",      en = "Orgrimmar Main Gate" },
	{ a = { 1411, 0.346, 0.470, "W"  }, b = { 1413, 0.633, 0.216, "E"  }, tr = "Southfury Nehri Köprüsü",   en = "Southfury River Bridge" },
	{ a = { 1411, 0.350, 0.241, "W"  }, b = { 1413, 0.635, 0.097, "E"  }, tr = "Kuzey Durotar Geçidi",      en = "North Durotar Crossing" },
	{ a = { 1413, 0.412, 0.586, "W"  }, b = { 1412, 0.655, 0.637, "E", 0.701, 0.605 }, tr = "Büyük Kapı (The Great Gate)", en = "The Great Gate" },
	{ a = { 1412, 0.380, 0.414, "NW", 0.371, 0.338 }, b = { 1456, 0.359, 0.834, "S"  }, tr = "Thunder Bluff Batı Asansörü", en = "Thunder Bluff West Lift" },
	{ a = { 1412, 0.446, 0.329, "N", 0.450, 0.236 }, b = { 1456, 0.748, 0.333, "E"  }, tr = "Thunder Bluff Doğu Asansörü", en = "Thunder Bluff East Lift" },
	{ a = { 1413, 0.477, 0.036, "N"  }, b = { 1440, 0.679, 0.859, "S"  }, tr = "Mor'shan Sınır Kapısı",     en = "Mor'shan Rampart" },
	{ a = { 1413, 0.347, 0.275, "NW" }, b = { 1442, 0.847, 0.960, "SE" }, tr = "Honor's Stand Geçidi",      en = "Honor's Stand Pass" },
	{ a = { 1413, 0.503, 0.775, "E"  }, b = { 1445, 0.286, 0.454, "W"  }, tr = "Dustwallow Yolu",           en = "Dustwallow Road" },
	{ a = { 1413, 0.441, 0.921, "S"  }, b = { 1441, 0.322, 0.219, "N"  }, tr = "Büyük Asansör (The Great Lift)", en = "The Great Lift" },
	{ a = { 1438, 0.357, 0.544, "W"  }, b = { 1457, 0.889, 0.358, "E"  }, tr = "Darnassus Ana Kapısı",      en = "Darnassus Main Gate" },
	{ a = { 1439, 0.423, 0.950, "S"  }, b = { 1440, 0.265, 0.127, "N"  }, tr = "Ashenvale Kuzey Yolu",      en = "Ashenvale North Road" },
	{ a = { 1440, 0.565, 0.295, "N"  }, b = { 1448, 0.556, 0.938, "S"  }, tr = "Felwood Yolu",              en = "Felwood Road" },
	{ a = { 1440, 0.952, 0.483, "E"  }, b = { 1447, 0.101, 0.746, "W"  }, tr = "Azshara Sınır Köprüsü",     en = "Azshara Border Bridge" },
	{ a = { 1442, 0.298, 0.776, "S"  }, b = { 1443, 0.543, 0.032, "N"  }, tr = "Charred Vale Geçidi",       en = "Charred Vale Pass" },
	{ a = { 1443, 0.422, 0.961, "S"  }, b = { 1444, 0.447, 0.032, "N"  }, tr = "Feralas Kuzey Yolu",        en = "Feralas North Road" },
	-- Skywatcher Plateau, new on Forever: the high ground of Mulgore with a way to Stonetalon Mountains and one to Desolace
	{ a = { 1412, 0.414, 0.131, "E"  }, b = { 1442, 0.679, 0.977, "W"  }, tr = "Malaka'jin Geçidi",         en = "Malaka'jin Pass",        foreverOnly = true },
	{ a = { 1412, 0.311, 0.230, "W"  }, b = { 1443, 0.815, 0.377, "E"  }, tr = "Sargeron Geçidi",           en = "Sargeron Pass",          foreverOnly = true },
	{ a = { 1443, 0.737, 0.937, "SE" }, b = { 2652, 0.540, 0.335, "NW" }, tr = "Shen'dralas Güney Yolu",    en = "Shen'dralas South Road", foreverOnly = true },
	{ a = { 1444, 0.900, 0.424, "E"  }, b = { 1441, 0.087, 0.124, "W"  }, tr = "Thalanaar Yolu",            en = "Thalanaar Road" },
	{ a = { 1441, 0.756, 0.965, "SE" }, b = { 1446, 0.513, 0.214, "N"  }, tr = "Shimmering Flats Rampası",  en = "Shimmering Flats Ramp" },
	{ a = { 1446, 0.255, 0.547, "W"  }, b = { 1449, 0.678, 0.965, "SE" }, tr = "Un'Goro Doğu Rampası",      en = "Un'Goro East Ramp" },
	{ a = { 1449, 0.258, 0.117, "NW" }, b = { 1451, 0.850, 0.128, "E"  }, tr = "Silithus Dağ Geçidi",       en = "Silithus Mountain Pass" },

	-- Eastern Kingdoms (31 overland zone borders & capital gates)
	{ a = { 1429, 0.317, 0.486, "NW" }, b = { 1453, 0.741, 0.923, "SE", 0.703, 0.877 }, tr = "Stormwind Ana Kapısı",      en = "Stormwind Gates" },
	{ a = { 1429, 0.201, 0.806, "W"  }, b = { 1436, 0.623, 0.173, "E"  }, tr = "Westfall Köprüsü",          en = "Westfall River Bridge" },
	{ a = { 1429, 0.616, 0.797, "S"  }, b = { 1431, 0.532, 0.040, "N"  }, tr = "Duskwood Kuzey Köprüsü",    en = "Duskwood North Bridge" },
	{ a = { 1429, 0.927, 0.769, "E"  }, b = { 1433, 0.032, 0.790, "W", 0.083, 0.790 }, tr = "Redridge Batı Yolu",        en = "Redridge West Road" },
	{ a = { 1436, 0.721, 0.688, "E"  }, b = { 1431, 0.126, 0.716, "W"  }, tr = "Duskwood Kapalı Köprü",     en = "Duskwood Covered Bridge" },
	{ a = { 1431, 0.960, 0.102, "NE" }, b = { 1433, 0.036, 0.916, "SW", 0.087, 0.916 }, tr = "Three Corners Köprüsü",     en = "Three Corners Bridge" },
	{ a = { 1431, 0.431, 0.869, "S"  }, b = { 1434, 0.400, 0.032, "N"  }, tr = "Stranglethorn Kuzey Yolu",  en = "Stranglethorn North Road" },
	{ a = { 1431, 0.900, 0.421, "E"  }, b = { 1430, 0.305, 0.365, "W"  }, tr = "Deadwind Batı Yolu",        en = "Deadwind West Road" },
	{ a = { 1430, 0.606, 0.396, "E"  }, b = { 1435, 0.055, 0.593, "W"  }, tr = "Swamp of Sorrows Yolu",     en = "Swamp of Sorrows Road" },
	{ a = { 1435, 0.338, 0.685, "S"  }, b = { 1419, 0.524, 0.046, "N"  }, tr = "Blasted Lands Yolu",        en = "Blasted Lands Road" },
	{ a = { 1433, 0.402, 0.089, "N", 0.453, 0.089 }, b = { 1428, 0.781, 0.857, "S"  }, tr = "Redridge Kuzey Geçidi",     en = "Redridge North Pass" },
	{ a = { 1418, 0.032, 0.474, "W"  }, b = { 1427, 0.819, 0.386, "E"  }, tr = "Searing Gorge Doğu Geçidi", en = "Searing Gorge East Pass" },
	{ a = { 1418, 0.508, 0.032, "N"  }, b = { 1432, 0.489, 0.774, "S"  }, tr = "Loch Modan Güney Geçidi",   en = "Loch Modan South Pass" },
	{ a = { 1426, 0.533, 0.351, "N"  }, b = { 1455, 0.141, 0.873, "SW" }, tr = "Ironforge Ana Kapısı",      en = "Ironforge Main Gate" },
	{ a = { 1426, 0.861, 0.298, "E"  }, b = { 1432, 0.161, 0.199, "W"  }, tr = "Kuzey Kapısı Tüneli",       en = "North Gate Pass Tunnel" },
	{ a = { 1426, 0.873, 0.526, "E"  }, b = { 1432, 0.182, 0.607, "W"  }, tr = "Güney Kapısı Tüneli",       en = "South Gate Pass Tunnel" },
	{ a = { 1432, 0.255, 0.052, "N"  }, b = { 1437, 0.558, 0.884, "S"  }, tr = "Dun Algaz Tünelleri",       en = "Dun Algaz Tunnels" },
	{ a = { 1437, 0.502, 0.080, "N"  }, b = { 1417, 0.444, 0.931, "S"  }, tr = "Thandol Köprüsü",           en = "Thandol Span" },
	{ a = { 1417, 0.215, 0.241, "W"  }, b = { 1424, 0.846, 0.521, "E"  }, tr = "Thoradin Suru",             en = "Thoradin's Wall" },
	{ a = { 1424, 0.140, 0.476, "W"  }, b = { 1421, 0.674, 0.815, "E"  }, tr = "Silverpine Güney Yolu",     en = "Silverpine South Road" },
	{ a = { 1424, 0.540, 0.112, "N"  }, b = { 1416, 0.516, 0.718, "S"  }, tr = "Alterac Yolu",              en = "Alterac Road" },
	{ a = { 1424, 0.303, 0.272, "N"  }, b = { 1416, 0.245, 0.900, "S"  }, tr = "Dalaran Yolu",              en = "Dalaran Road" },
	{ a = { 1421, 0.680, 0.042, "N"  }, b = { 1420, 0.539, 0.760, "S"  }, tr = "Silverpine Kuzey Yolu",     en = "Silverpine North Road" },
	{ a = { 1420, 0.618, 0.652, "S"  }, b = { 1458, 0.660, 0.040, "N"  }, tr = "Undercity Ana Kapısı",      en = "Undercity Main Gate" },
	{ a = { 1420, 0.860, 0.706, "E"  }, b = { 1422, 0.296, 0.578, "W"  }, tr = "Bulwark Geçidi",            en = "The Bulwark" },
	{ a = { 1416, 0.804, 0.368, "NE" }, b = { 1422, 0.438, 0.891, "SW" }, tr = "Chillwind Geçidi",          en = "Chillwind Pass" },
	{ a = { 1422, 0.704, 0.503, "E"  }, b = { 1423, 0.082, 0.616, "W", 0.109, 0.726 }, tr = "Thondroril Köprüsü",        en = "Thondroril River Bridge" },
	{ a = { 1418, 0.537, 0.912, "S"  }, b = { 2548, 0.314, 0.289, "N"  }, tr = "Riverglades Kuzey Yolu",    en = "Riverglades North Road", foreverOnly = true },
	{ a = { 1433, 0.664, 0.149, "NE" }, b = { 2548, 0.254, 0.719, "SW" }, tr = "Riverglades Batı Yolu",     en = "Riverglades West Road",  foreverOnly = true },
	{ a = { 1428, 0.817, 0.817, "E"  }, b = { 2548, 0.158, 0.668, "W"  }, tr = "Riverglades Geçidi",        en = "Riverglades Ridge Road", foreverOnly = true },
	{ a = { 1435, 0.730, 0.036, "N"  }, b = { 2548, 0.427, 0.953, "S"  }, tr = "Riverglades Güney Yolu",    en = "Riverglades South Road", foreverOnly = true },
}

-- Pre-indexed zone border lookup built once at load time (zero allocations during map refresh)
ns.ZONE_ENTRANCES_BY_MAP = {}
for i = 1, #ns.ZONE_ENTRANCES do
	local z = ns.ZONE_ENTRANCES[i]
	local a, b = z.a, z.b
	local function addSide(fromSide, toSide)
		local list = ns.ZONE_ENTRANCES_BY_MAP[fromSide[1]]
		if not list then
			list = {}
			ns.ZONE_ENTRANCES_BY_MAP[fromSide[1]] = list
		end
		local era = ns.isClassicEra and fromSide[5]
		list[#list + 1] = {
			nx = era and fromSide[5] or fromSide[2], ny = era and fromSide[6] or fromSide[3],
			rot = DIR_ANGLE[fromSide[4]] or 0,
			toMapID = toSide[1],
			tr = z.tr, en = z.en,
			foreverOnly = z.foreverOnly and true or false,
		}
	end
	addSide(a, b)
	addSide(b, a)
end
