local ADDON, ns = ...

ns.VERSION = "0.5.2"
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
	hideLowLevelQuests = false,
	showZoneInfoBar = true,
	showZoneLevels = true,
	showFishing = true,
	showQuestCounts = true,
	showZoneProgress = true,
	showContinentBadges = true,

	-- Additional map points (Forever natively renders coords, flights, dungeon entrances & mapFade; enable on Classic Era)
	showDungeons = ns.isClassicEra,
	showHiddenPasses = true,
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
	rightClickQuestNav = true,
	trackCorpse = true,
	showQuestTimers = true,
	questTimerPoint = nil,
	questTimersMinimized = false,
	fadeWhileMoving = ns.isClassicEra,
	fadeAlpha = 0.45,
	mapScale = 1.0,
	infoBarScale = 1.0,
	infoBarOffset = nil,
	showMinimapButton = true,
	minimapAngle = 215,
	hudPoint = nil,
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

-- Verified walkable hidden mountain passes & unmarked tunnels across Eastern Kingdoms (c=0) and Kalimdor (c=1).
-- Zero exploits or cliff jumps: every pass below is an authentic in-game trail or tunnel unmarked on the World Map.
-- Passes with `patch` also repair single-cell terrain pinches in Roads.lua at load time (both Forever & Classic Era).
ns.HIDDEN_PASS_ICON = "Interface\\Icons\\Ability_Tracking"
ns.HIDDEN_PASSES = {
	-- Eastern Kingdoms (c = 0)
	{
		id = "plaguemist_ravine", c = 0, kind = "pass",
		name = "Plaguemist Ravine",
		linkTr = "The Hinterlands <-> Western Plaguelands",
		linkEn = "The Hinterlands <-> Western Plaguelands",
		descTr = "Quel'Danil kuzeyinden Darrowmere Gölü'ne direkt vadi geçidi (~3.3 km kısaltır).",
		descEn = "Direct ravine trail from north of Quel'Danil straight to Darrowmere Lake (saves ~3.3 km).",
		mx = 755, my = -2455, radius = 150,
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
		mx = 2885, my = -2617, radius = 240,
		entries = {
			{ mapID = 1423, nx = 0.045, ny = 0.334, sideTr = "Güney girişi (Plaguewood'a gider)",    sideEn = "South entrance (to Plaguewood)" },
			{ mapID = 1423, nx = 0.123, ny = 0.229, sideTr = "Kuzey çıkışı (Thondroril'e gider)",    sideEn = "North exit (to Thondroril River)" },
		},
	},
	{
		id = "ravenholdt_tunnel", c = 0, kind = "tunnel",
		name = "Ravenholdt Manor Tunnel",
		linkTr = "Hillsbrad / Alterac -> Ravenholdt Manor",
		linkEn = "Hillsbrad / Alterac -> Ravenholdt Manor",
		descTr = "Hillsbrad kuzeyindeki tepelerden Ravenholdt Malikanesi'ne çıkan gizli dağ tüneli.",
		descEn = "Hidden mountain tunnel climbing from northern Hillsbrad up to Ravenholdt Manor.",
		mx = 21, my = -1467, radius = 120,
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
		mx = 15, my = -1770, radius = 220,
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
		mx = -1996, my = -1650, radius = 110,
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
		mx = -6192, my = -2285, radius = 220,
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
		mx = -7627, my = -1106, radius = 280,
		entries = {
			{ mapID = 1427, nx = 0.349, ny = 0.836, sideTr = "Burning Steppes'e dağ içi geçidi",     sideEn = "Mountain passage to Burning Steppes" },
			{ mapID = 1428, nx = 0.288, ny = 0.450, sideTr = "Searing Gorge'a dağ içi geçidi",       sideEn = "Mountain passage to Searing Gorge" },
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
		mx = 1721, my = -646, radius = 240,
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
		mx = 925, my = 1008, radius = 120,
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
		mx = 2559, my = -3750, radius = 220,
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
		mx = 7096, my = -2195, radius = 260,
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
		mx = -7810, my = -5000, radius = 110,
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
		mx = 4573, my = -3935, radius = 160,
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
		mx = -2036, my = 1456, radius = 220,
		entries = {
			{ mapID = 1443, nx = 0.635, ny = 0.775, sideTr = "Shen'dralas'a güney geçidi",           sideEn = "South pass to Shen'dralas" },
			{ mapID = 2652, nx = 0.240, ny = 0.220, sideTr = "Desolace'e kuzey geçidi",              sideEn = "North pass to Desolace" },
		},
	},
}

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
			local ml = ns.HIDDEN_PASSES_BY_MAP[ent.mapID]
			if not ml then
				ml = {}
				ns.HIDDEN_PASSES_BY_MAP[ent.mapID] = ml
			end
			ml[#ml + 1] = { nx = ent.nx, ny = ent.ny, sideTr = ent.sideTr, sideEn = ent.sideEn, pass = p }
		end
	end
end
