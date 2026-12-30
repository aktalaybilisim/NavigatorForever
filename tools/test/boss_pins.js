// Which bosses of the drawn dungeons have no mark on the dungeon map (boss_pins.lua holds the rules and the ones left out).
// The bosses come from the sibling addon Dungeon Book Forever; without its folder next to this repository the check is
// skipped. node boss_pins.js <addon folder> [the Book's DungeonLoot.lua]
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const dir = process.argv[2].replace(/\\/g, "/");
const book = path.resolve(process.argv[3] || path.join(__dirname, "../../../DungeonBookForever/DungeonBookForever/DungeonLoot.lua")).replace(/\\/g, "/");
if (!fs.existsSync(book)) {
	console.log("SKIP boss marks: no Dungeon Book Forever here to compare with (" + book + ")");
	process.exit(0);
}
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const src = fs.readFileSync(path.join(__dirname, "boss_pins.lua"), "utf8").split("%DIR%").join(dir).split("%BOOK%").join(book);
if (lauxlib.luaL_dostring(L, to_luastring(src)) !== 0) {
	console.log("FAIL boss marks: " + lua.lua_tojsstring(L, -1));
	process.exit(1);
}
