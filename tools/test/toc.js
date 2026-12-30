// The addon's Lua files in load order, from <dir>/<folder>.toc (lines that are not "##" metadata). An .xml line stands for
// the Lua files it loads (<Script file="..."/> and <Include file="..."/>, paths from its folder).
const fs = require("fs");
const path = require("path");

function fromXml(dir, file, out) {
	const xml = fs.readFileSync(path.join(dir, file), "utf8");
	for (const m of xml.matchAll(/<(Script|Include)\s+file\s*=\s*["']([^"']+)["']/gi)) {
		const f = path.posix.join(path.posix.dirname(file), m[2].replace(/\\/g, "/"));
		if (/\.lua$/i.test(f)) out.push(f);
		else if (/\.xml$/i.test(f)) fromXml(dir, f, out);
	}
}

module.exports = function luaFiles(dir) {
	const name = path.basename(path.resolve(dir));
	const toc = fs.readFileSync(path.join(dir, name + ".toc"), "utf8");
	const out = [];
	for (const line of toc.split(/\r?\n/).map((l) => l.trim())) {
		if (!line || line.startsWith("#") || !/\.(lua|xml)$/i.test(line)) continue;
		const file = line.replace(/\\/g, "/");
		if (/\.xml$/i.test(file)) fromXml(dir, file, out);
		else out.push(file);
	}
	return out;
};
