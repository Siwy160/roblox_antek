// Usage: node tools/preview/shoot.js <parts.json> <buildingId> <out.png> [--interior]
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const [partsFile, building, out, ...flags] = process.argv.slice(2);
if (!partsFile || !building || !out) {
	console.error("usage: node tools/preview/shoot.js <parts.json> <buildingId> <out.png> [--interior]");
	process.exit(2);
}
const interior = flags.includes("--interior");
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const types = { ".html": "text/html", ".js": "text/javascript", ".json": "application/json", ".glb": "model/gltf-binary" };

const server = http.createServer((req, res) => {
	const url = new URL(req.url, "http://x");
	const file = url.pathname === "/parts.json" ? path.resolve(partsFile) : path.join(root, path.normalize(url.pathname));
	if (url.pathname !== "/parts.json" && !file.startsWith(root + path.sep)) {
		res.writeHead(403).end();
		return;
	}
	fs.readFile(file, (err, data) => {
		if (err) return res.writeHead(404).end();
		res.writeHead(200, { "content-type": types[path.extname(file)] ?? "application/octet-stream" }).end(data);
	});
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const port = server.address().port;

const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
try {
	const page = await browser.newPage({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
	page.on("pageerror", (e) => console.error("page error:", e.message));
	page.on("console", (m) => m.type() === "error" && !/404/.test(m.text()) && console.error("console:", m.text()));
	const qs = new URLSearchParams({ parts: "/parts.json", b: building, interior: interior ? "1" : "0" });
	await page.goto(`http://127.0.0.1:${port}/tools/preview/index.html?${qs}`);
	await page.waitForFunction(() => window.__ready !== undefined, null, { timeout: 60000 });
	const n = await page.evaluate(() => window.__ready);
	if (n === 0) throw new Error(`no records for building ${building}`);
	await page.screenshot({ path: out });
} finally {
	await browser.close();
	server.close();
}
