// The road engine is shared: a sibling addon (GoldLoop Forever) compares Roads.version with the number of its own copy,
// and the newer engine serves both. So the number must go up with every release that changes a road file. This fails when
// one of them differs from the newest release tag while the number is not higher than in that tag (none there = 1).
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const FILES = ["Roads.lua", "RoadsForever.lua", "RoadsEra.lua", "CityRoads.lua"];
const VERSION = /^Roads\.version = (\d+)/m;

const dir = process.argv[2];
const addon = path.basename(path.resolve(dir));
const git = (...args) => execFileSync("git", args, { cwd: __dirname, encoding: "utf8", maxBuffer: 64 << 20, stdio: ["ignore", "pipe", "pipe"] });

function fail(text) {
	console.log("FAIL road version: " + text);
	process.exit(1);
}

// What counts in a file: not its line ends, and not the line of the number itself
const content = (src) => src.replace(/\r\n/g, "\n").replace(/^Roads\.version = .*\n/m, "");

const now = {};
for (const f of FILES) now[f] = fs.readFileSync(path.join(dir, f), "utf8");
const found = VERSION.exec(now["Roads.lua"]);
if (!found) fail("Roads.lua has no line `Roads.version = <whole number>`");
const version = Number(found[1]);

let tags;
try {
	tags = git("tag", "--list", "v*", "--sort=-v:refname").split(/\s+/).filter((t) => /^v\d+\.\d+\.\d+$/.test(t));
} catch (e) {
	tags = [];
}
if (!tags.length) { // a downloaded copy of the source has no tags to compare with
	console.log("SKIP road version " + version + ": no release tag here to compare with");
	process.exit(0);
}

const tag = tags[0];
const changed = [];
let released = 1;
for (const f of FILES) {
	let old = "";
	try {
		old = git("show", tag + ":" + addon + "/" + f);
	} catch (e) {
		if (!/does not exist|exists on disk, but not in/.test(String(e.stderr))) throw e; // a new file differs, a broken git is an error
	}
	if (f === "Roads.lua" && VERSION.test(old)) released = Number(VERSION.exec(old)[1]);
	if (content(old) !== content(now[f])) changed.push(f);
}
if (version < released) fail(version + " is lower than the " + released + " of " + tag);
if (changed.length && version <= released) {
	fail(changed.join(", ") + " changed since " + tag + ": set Roads.version in Roads.lua to " + (released + 1));
}
console.log("OK   road version " + version + " (" + tag + ": " + released + (changed.length ? ", changed: " + changed.join(", ") : ", same road files") + ")");
