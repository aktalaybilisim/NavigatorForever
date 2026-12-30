-- Every boss Dungeon Book Forever lists in a dungeon with a drawing has a mark in ns.BOSS_PINS, or stands in LEFT_OUT
-- below with the reason. It sees missing marks only: a mark in the wrong place looks the same to it.

-- Bosses under the mark of another one: instance -> name in the Book -> encounter ID of that mark
local SHARED = {
	[209] = { ["Nekrum & Sezzi'ziz"] = 599, ["Ruuzlu"] = 600 }, -- Zul'Farrak: Ruuzlu stands with Chief Ukorz Sandscalp
	[531] = { ["Lord Kri"] = 710, ["Princess Yauj"] = 710, ["Vem"] = 710 }, -- Ahn'Qiraj: "Silithid Royalty"
}

-- Bosses without a mark: { reason, instance -> names in the Book }. A mark needs a sure source for the place (see
-- tools/build_dungeon_maps.py); a boss who gets one goes out of this list.
local LEFT_OUT = {
	{ "in several places at once", { [109] = { "Atalai Defenders" } } },
	{ "comes only when called or set off, or runs about", {
		[229] = { "Lord Valthalak", "Mor Grayhoof" },
		[289] = { "Kormok" },
		[329] = { "Atiesh", "Black Guard Swordsmith", "Crimson Hammersmith", "Sothos" },
		[429] = { "Isalien", "Lord Hel'nurath", "Pusillin" },
	} },
	{ "the game's table has no encounter of that name", {
		[34] = { "Bruegal Ironknuckle" },
		[47] = { "Razorfen Spearhide" },
		[70] = { "Remains of a Paladin" },
		[90] = { "Techbot" },
		[109] = { "Spawn of Hakkar" },
		[129] = { "Ambassador Bloodrage" },
		[209] = { "Sergeant Bly" },
		[229] = { "Goraluk Anvilcrack", "Scarshield Warlock" },
		[230] = { "Verek", "Watchman Doomgrip" },
		[289] = { "Blood Steward of Kirtonos", "Death Knight Darkreaver" },
		[329] = { "Fras Siabi", "Stratholme Courier" },
		[429] = { "Pimgib" },
	} },
}
-- What the Book marks as one of these is no boss with a place: a chest is none, a rare can stand in several
local NO_PLACE = { chest = true, rare = true }

local function read(path)
	local ns = {}
	assert(loadfile(path))("X", ns)
	return ns
end

local function letters(s)
	return (tostring(s or ""):lower():gsub("%A", ""))
end

local nav, book = read("%DIR%/Data.lua"), read("%BOOK%")

-- client -> instance -> the bosses under its marks, as { encounter ID, name, NPC ID }
local marks = { forever = {}, era = {} }
for client, ofClient in pairs(marks) do
	for _, places in pairs(nav.BOSS_PINS) do
		local here = ofClient[places.inst] or {}
		ofClient[places.inst] = here
		for _, place in ipairs(places) do
			if not (client == "era" and place.foreverOnly or client == "forever" and place.eraOnly) then
				for j = 3, #place do here[#here + 1] = place[j] end
			end
		end
	end
end

local function hasMark(client, inst, boss)
	local shared = SHARED[inst] and SHARED[inst][boss.n]
	for _, who in ipairs(marks[client][inst] or {}) do
		if (boss.e or 0) > 0 and who[1] == boss.e or boss.id and who[3] == boss.id
			or letters(who[2]) == letters(boss.n) or shared and who[1] == shared then
			return true
		end
	end
	return false
end

-- All of a dungeon's bosses: its own list, and those of its wings
local function bossesOf(dungeon)
	local all = {}
	for _, part in ipairs({ dungeon, table.unpack(dungeon.wings or {}) }) do
		for _, boss in ipairs(part.bosses or {}) do all[#all + 1] = boss end
	end
	return all
end

-- How many entries (a name with its loot) there are at any depth: more than bossesOf finds = the Book's form changed
local function countEntries(t)
	local n = t.n and t.s and 1 or 0
	for _, v in pairs(t) do
		if type(v) == "table" then n = n + countEntries(v) end
	end
	return n
end

local reasonOf = {}
for i, group in ipairs(LEFT_OUT) do
	for inst, names in pairs(group[2]) do
		for _, name in ipairs(names) do reasonOf[inst .. letters(name)] = i end
	end
end

local missing, marked, left, seen, titles, rares = {}, {}, {}, {}, {}, {}
local compared, drawn, empty = 0, 0, {}

local function add(list, inst, name, client)
	local key = inst .. letters(name)
	if not list[key] then
		list[key] = { inst = inst, name = name }
		list[#list + 1] = list[key]
	end
	list[key][client] = true
end

for _, client in ipairs({ "forever", "era" }) do
	local count = 0
	for _, dungeon in pairs(book.DUNGEON_LOOT_SOURCES[client]()) do
		local bosses = bossesOf(dungeon)
		local inst = dungeon.instID
		local floors = nav.DUNGEON_MAPS[inst]
		if floors and not (client == "era" and floors.foreverOnly) then
			titles[inst] = titles[inst] or dungeon.name
			assert(countEntries(dungeon) == #bosses, "bosses of " .. dungeon.name .. " stand where this check does not look: did the Book's form change?")
			if #bosses == 0 then add(empty, inst, dungeon.name, client) end
			for _, boss in ipairs(bosses) do
				local key = inst .. letters(boss.n)
				seen[key] = true
				count = count + 1
				if hasMark(client, inst, boss) then
					if reasonOf[key] then add(marked, inst, boss.n, client) end
				elseif boss.k == "rare" then
					add(rares, inst, boss.n, client)
				elseif not NO_PLACE[boss.k] then
					add(reasonOf[key] and left or missing, inst, boss.n, client)
				end
			end
		end
	end
	assert(count > 200, "the Book's list for " .. client .. " has only " .. count .. " entries in the drawn dungeons: did its form change?")
	compared = compared + count
end

-- "Razorfen Downs: Plaguemaw the Rotting, Ragglesnout; The Stockade: ...", with the client when only its list has the boss
local function say(list, wanted)
	local byDungeon, order, n = {}, {}, 0
	for _, b in ipairs(list) do
		if not wanted or wanted(b) then
			local title = titles[b.inst]
			if not byDungeon[title] then
				byDungeon[title] = {}
				order[#order + 1] = title
			end
			n = n + 1
			table.insert(byDungeon[title], b.name .. (b.forever and b.era and "" or b.era and " (Classic Era only)" or " (WoW Forever only)"))
		end
	end
	table.sort(order)
	for i, title in ipairs(order) do
		table.sort(byDungeon[title])
		order[i] = title .. ": " .. table.concat(byDungeon[title], ", ")
	end
	return table.concat(order, "; "), n
end

local function line(what, text, n)
	if n > 0 then print("     " .. what .. " (" .. n .. "): " .. text) end
end

for _ in pairs(titles) do drawn = drawn + 1 end
print("     boss marks: " .. compared .. " entries of the Dungeon Book in " .. drawn .. " drawn dungeons compared")
for i, group in ipairs(LEFT_OUT) do
	line("no mark, " .. group[1], say(left, function(b) return reasonOf[b.inst .. letters(b.name)] == i end))
end
line("no mark, rare", say(rares))

-- What the Book cannot tell
local unlisted, gone = {}, {}
for inst in pairs(nav.DUNGEON_MAPS) do
	if not titles[inst] then unlisted[#unlisted + 1] = tostring(inst) end
end
table.sort(unlisted)
line("not checked, not in the Book: instance", table.concat(unlisted, ", "), #unlisted)
for i, d in ipairs(empty) do empty[i] = d.name .. (d.forever and d.era and "" or d.era and " (Classic Era)" or " (WoW Forever)") end
line("not checked, no boss in the Book's list", table.concat(empty, ", "), #empty)
for _, group in ipairs(LEFT_OUT) do
	for inst, names in pairs(group[2]) do
		for _, name in ipairs(names) do
			if not seen[inst .. letters(name)] then gone[#gone + 1] = name end
		end
	end
end
table.sort(gone)
line("in LEFT_OUT, but no longer in the Book", table.concat(gone, ", "), #gone)

local faults = {}
if #missing > 0 then
	faults[#faults + 1] = "no mark and no reason: " .. say(missing) .. ". Place them in tools/build_dungeon_maps.py, or put them in LEFT_OUT of boss_pins.lua with the reason"
end
if #marked > 0 then
	faults[#faults + 1] = "these have a mark now: " .. say(marked) .. ". Take them out of LEFT_OUT in boss_pins.lua"
end
if #faults > 0 then error(table.concat(faults, "\n     "), 0) end
print("OK   boss marks: every other boss has one")
