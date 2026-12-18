# Kenney Buildings Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Skin River town's buildings with Kenney Building Kit meshes (recoloured) and furnish their rooms with the Kenney Furniture Kit, one building type at a time, without changing gameplay.

**Architecture:** Buildings.make keeps generating its blocky parts; for skinned types they turn invisible and keep collision, raycasts and slots, while Kenney MeshParts (no collision) are placed on top. Kenney pieces are packed into one GLB per kit, uploaded once through Open Cloud, loaded at server start with InsertService:LoadAsset and cloned per placement, positioned from bounding boxes generated offline.

**Tech Stack:** Luau (Rojo 7, Lune for tests and the simulator), Python 3 (pygltflib, Pillow, numpy, requests, pytest) for the offline kit tools and Open Cloud calls, three.js + Playwright for the preview.

**Spec:** `docs/superpowers/specs/2026-12-18-kenney-buildings-design.md`

## Global Constraints

- Experience: universe `10789926303`, place `97844451154512`, owner (asset creator) user id `9906119751`.
- Open Cloud requests go to `https://apis.roblox.com`. The proxy adds the `x-api-key` header; send it yourself only when `ROBLOX_API_KEY` is set. Never print, log or commit a key.
- Do not edit `src/server/Town/Layout.luau`, `Builder.luau`, `Hills.luau`, `src/server/Tasks/`, `src/client/`, `CallManager.luau`, `Truck.luau`, `Traffic.luau` or `default.project.json` (owned by the fire-game thread).
- `Buildings.make(id, typeName, frame, parent, overrides)` keeps its signature and returns `{ id, tier, model, entrance, hydrant, safeZone, slots }`; slot kinds, rooms and counts per building stay as today.
- lockedDoor matches the front door opening, each obstacle matches an interior doorway, each smokeRoom vent matches a back window; stairs alternate sides per floor.
- Kenney MeshParts in walls, floors and roofs: `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Anchored = true`. Furniture: `CanCollide = true`, `CanQuery = false`, `CanTouch = false`, `Anchored = true`.
- If a kit is not loaded, the building is built exactly as today (blocky and visible).
- Must pass before every commit that touches Luau: `lune run tests/run`, `lune run tools/geometry-check`, `lune run tools/town-check`, `rojo build -o build/game.rbxl`.
- Python tools run with `python3 -I`; their tests with `python3 -m pytest tools/`.
- Raw Kenney zips stay out of git (they live in `/mnt/project-files/kenney/`); only packed outputs under `assets/kit/` are committed.

## Review Focus

- A kit asset that fails to load (moderation pending, wrong id, LoadAsset error) must leave the town fully playable and blocky, with one warning, not an error per building. (Task 2 test: unavailable kit → `Kit.place` returns nil and Buildings.make output equals today's.)
- The importer may rename pieces (case, separators, suffixes). A missing template must warn once per piece and skip it, never error. (Task 2 test: unknown piece name.)
- Rotated buildings (frames facing E, W, N, S): a piece must land in the same building-local spot for every facing. (Task 2 test: transform under a 90° frame.)
- Furniture must never sit in a doorway, on stairs, on a task slot, or block the path from the front door to every room. (Task 7 test: clearance check against slots and doorways.)
- Recolour variants must be stable per building id across servers (no `math.random`). (Task 6 test: variant for `houseA1` is the same on two calls.)

---

### Task 1: Open Cloud command-line tool

**Files:**
- Create: `tools/opencloud.py`
- Test: `tools/test_opencloud.py`
- Modify: `README.md` (a short "Assets and server scripts" section)

**Interfaces:**
- Produces: `python3 -I tools/opencloud.py upload <file> --name <displayName> [--type Model|Decal]` prints the new asset id as the last stdout line. `python3 -I tools/opencloud.py luau <file.luau>` runs the file in a server of the live place version and prints its log lines, then `RESULT: <json of output.results>`; exit code 1 when the task fails (error message printed).
- Python API used by tests: `upload_asset(session, path, display_name, asset_type) -> str`, `run_luau(session, source) -> tuple[list[str], list]` (logs, results). `session` is a `requests.Session`-like object; poll interval is a module constant `POLL_SECONDS = 2` that tests patch to 0.

- [ ] **Step 1: Write failing tests** with a fake session object that records requests and returns canned JSON:
  - `test_upload_sends_multipart_and_polls`: `upload_asset(fake, "x.glb", "Kit", "Model")` POSTs `https://apis.roblox.com/assets/v1/assets` with form field `request` whose JSON equals `{"assetType": "Model", "displayName": "Kit", "description": "Kenney kit (CC0) for the fire game", "creationContext": {"creator": {"userId": "9906119751"}}}` and file field `fileContent` with content type `model/gltf-binary`; first response `{"path": "operations/op1", "done": false}`, then GET `https://apis.roblox.com/assets/v1/operations/op1` returns `{"done": true, "response": {"assetId": "555"}}`; returns `"555"`.
  - `test_upload_content_types`: `.fbx` → `model/fbx`, `.png` → `image/png`, `.glb` → `model/gltf-binary`; other extensions raise `ValueError`.
  - `test_upload_http_error_raises`: a 403 response raises `OpenCloudError` whose message contains the status and the response body.
  - `test_luau_posts_polls_and_reads_logs`: POST `https://apis.roblox.com/cloud/v2/universes/10789926303/places/97844451154512/luau-execution-session-tasks` with JSON `{"script": "<source>"}`; response `{"path": "universes/1/places/2/versions/3/luau-execution-sessions/s/tasks/t", "state": "QUEUED"}`; GET `https://apis.roblox.com/cloud/v2/<path>` returns `PROCESSING` then `{"state": "COMPLETE", "output": {"results": [1, "a"]}}`; GET `<path>/logs` returns `{"luauExecutionSessionTaskLogs": [{"messages": ["hi", "there"]}]}`; returns `(["hi", "there"], [1, "a"])`.
  - `test_luau_failed_raises_with_logs`: state `FAILED` with `{"error": {"code": "SCRIPT_ERROR", "message": "boom"}}` raises `OpenCloudError` containing `boom`, and its `.logs` holds the log lines.
  - `test_api_key_header_only_when_env_set`: building the session with `ROBLOX_API_KEY` unset adds no `x-api-key` header; set to `k` adds it.
- [ ] **Step 2:** Run `python3 -m pytest tools/test_opencloud.py -q`. Expected: fails (module missing).
- [ ] **Step 3:** Implement `tools/opencloud.py` (argparse subcommands, `requests`, timeout 30 s per request, give up polling after 5 minutes with `OpenCloudError("timed out")`).
- [ ] **Step 4:** Run the tests again. Expected: all pass.
- [ ] **Step 5:** Run `python3 -I tools/opencloud.py luau /dev/stdin <<< 'return 1'` once against the real API. Expected today: a clean `OpenCloudError` naming HTTP 401/403 (the key lacks the permission until Patryk adds it), not a traceback. Note the output in the report.
- [ ] **Step 6:** Commit: `git add tools/opencloud.py tools/test_opencloud.py README.md && git commit -m "Add Open Cloud tool: upload assets and run Luau in a server"`

### Task 2: Kit runtime module

**Files:**
- Create: `src/server/Town/Kit.luau`, `src/server/Town/KitAssets.luau`, `src/server/Town/KitPieces.luau` (placeholder until Task 3 generates it)
- Test: `tests/Kit.spec.luau`
- Modify: `tools/dump-parts.luau` (add `kit` and `piece` from attributes `Kit` and `KitPiece` to each JSON record when present)

**Interfaces:**
- `KitAssets.luau` returns `{ building = 0, furniture = 0, textures = {} }` (0 = not uploaded; Task 4 fills ids; `textures` maps a variant name to an `rbxassetid://` string).
- `KitPieces.luau` returns `{ [kitName]: { [pieceName]: { min = { number, number, number }, max = { number, number, number } } } }` in kit units. Placeholder content: `{ building = { ["test-cube"] = { min = { -0.5, 0, -0.5 }, max = { 0.5, 1, 0.5 } } }, furniture = {} }`.
- `Kit.load(): boolean` loads every kit whose id is non-zero with `InsertService:LoadAsset` inside `pcall`, indexes descendant MeshParts by Name into templates, warns once per failed kit, idempotent. Returns true if any kit loaded.
- `Kit.simulate: boolean` (default false). When true, every kit counts as available and `place` makes a plain `Part` placeholder instead of cloning.
- `Kit.available(kitName: string): boolean`
- `Kit.transform(box, frame: CFrame, scale: Vector3): (CFrame, Vector3)`: `box` is a KitPieces entry; returns the world CFrame of the box centre (`frame * CFrame.new(((min + max) / 2) * scale)`) and the size `(max - min) * scale`.
- `Kit.place(parent: Instance, kitName: string, piece: string, frame: CFrame, opts: { scale: Vector3, texture: string?, color: Color3?, collide: boolean? }): BasePart?` places the piece so that its kit-space origin sits at `frame`, sets Size and CFrame from `Kit.transform`, sets attributes `Kit` and `KitPiece`, applies `texture` (TextureID) and `color`, and sets collision flags per the Global Constraints (`collide = true` means furniture flags). Returns nil (after one warning per missing piece) when the kit is unavailable or the piece is unknown.

- [ ] **Step 1: Write failing tests** in `tests/Kit.spec.luau` (load the module through `tools/sim.luau`'s `Sim.require`, like the town tools do):
  - transform of the test cube with identity frame and scale `(4, 12, 4)` → centre `(0, 6, 0)`, size `(4, 12, 4)`.
  - transform with `CFrame.new(10, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)` and a box `min (0,0,0) max (2,1,1)` scale 1 → centre position `(10.5, 0.5, -1)` (within 1e-6).
  - with `Kit.simulate = false` and ids 0: `Kit.load()` is false, `Kit.available("building")` false, `Kit.place(...)` returns nil and creates nothing.
  - with `Kit.simulate = true`: `place` returns a Part with attributes `Kit = "building"`, `KitPiece = "test-cube"`, `CanCollide == false`, `CanQuery == false`, `CanTouch == false`; with `collide = true` → `CanCollide == true`.
  - unknown piece with `simulate = true` returns nil and does not error.
- [ ] **Step 2:** `lune run tests/run`. Expected: the new tests fail.
- [ ] **Step 3:** Implement the three modules (no change to Buildings.luau yet).
- [ ] **Step 4:** `lune run tests/run`, `lune run tools/geometry-check`, `lune run tools/town-check`, `rojo build -o build/game.rbxl`. Expected: all pass, town-check part count unchanged.
- [ ] **Step 5:** Commit: `git commit -m "Add Kit module: load Kenney kits and place pieces"`

### Task 3: Kit catalogue and packer (needs the kit zips)

Refined once the zips are unpacked: exact piece list, module size and texture layout go in here before dispatch.

**Files:**
- Create: `tools/kit/catalog.py`, `tools/kit/pack.py`, `tools/kit/test_pack.py`, `tools/kit/pieces.json` (the pieces we use per kit), `assets/kit/catalog-building.json`, `assets/kit/catalog-furniture.json`
- Generates (committed): `assets/kit/building.glb`, `assets/kit/furniture.glb`, `assets/kit/textures/*.png`, `src/server/Town/KitPieces.luau`

**Interfaces:**
- `python3 -I tools/kit/catalog.py <unzipped kit dir> <out.json>`: one entry per GLB: name, bbox min/max, mesh/material/texture names, triangle count.
- `python3 -I tools/kit/pack.py <building dir> <furniture dir>`: merges the pieces listed in `pieces.json` into one GLB per kit (one node per piece, at the origin, named exactly as the piece), copies the shared colour map, writes the recolour variants and `KitPieces.luau` (format from Task 2).

Tests: pack two synthetic one-triangle GLBs → merged GLB has two nodes with those names, and KitPieces.luau text contains both boxes.

### Task 4: Pipeline check (controller; needs the key permissions)

Upload `assets/kit/building.glb` and the colour maps with Task 1's tool, put the ids in `KitAssets.luau`, and run a probe with `tools/opencloud.py luau` that LoadAssets the kit and prints each MeshPart's Name, Size, TextureID and whether TextureID is writable. Record findings in the spec (naming, scale, axes, textures) and fix Kit.luau if they differ from its assumptions.

### Task 5: Building preview

**Files:**
- Create: `tools/preview/index.html`, `tools/preview/main.js`, `tools/preview/shoot.js`, `tools/preview/package.json` (dependency `three`; `node_modules/` git-ignored)
- Modify: `tools/dump-parts.luau` (the `--kit` flag), `.gitignore`

**Interfaces:**
- `lune run tools/dump-parts -- --kit` sets `Kit.simulate = true` (Kit loaded through `Sim.require("src/server/Town/Kit.luau")` before `Layout.build`) and writes `/tmp/parts.json` as today; without the flag, behaviour is unchanged.
- `node tools/preview/shoot.js <parts.json> <buildingId> <out.png> [--interior]` starts a local static server (repo root), opens the page in Playwright Chromium (`require('playwright')`, viewport 1280×800, deviceScaleFactor 1) and saves one PNG with a 2×2 grid of views of that building from the four diagonals (NE, NW, SE, SW, 30° down), so the front is always visible.
  - Records whose `b` equals buildingId are drawn; records with Transparency 1 are skipped (add `t` = Transparency to the dump records); ordinary parts are boxes (Part), wedges (WedgePart as in Roblox: the back face, local +Z, is full height and the slope falls to height 0 at the front edge, local -Z; the bottom face is full) in their colour, with simple sun + ambient light and a grey ground plane.
  - Kit records (`kit`, `piece`) are drawn as the node named `piece` from `assets/kit/<kit>.glb` when that file exists, scaled so its bounding box equals the record size and centred at the record CFrame; otherwise as a magenta box.
  - `--interior` hides records whose lowest point is above y = 11 and uses views 60° down.
  - Roblox CFrame components `x y z r00..r22` map to a three.js Matrix4 directly (same right-handed, Y-up axes).

- [ ] **Step 1:** Write `tools/preview/test_shoot.sh`: runs dump-parts, then shoot for `houseA1` (normal and `--interior`), and checks each PNG exists, is 1280×800 (python Pillow), and has more than 50 distinct colours.
- [ ] **Step 2:** Run it; expected: fails (no shoot.js).
- [ ] **Step 3:** Implement. `npm install` inside `tools/preview` (registry access works).
- [ ] **Step 4:** Run the test; expected: passes. Look at both PNGs yourself (Read tool) and check the house looks like the blocky house: walls with a door and windows, gable roof, two rooms inside. Copy them to `/tmp/preview-houseA1.png` and `/tmp/preview-houseA1-interior.png`.
- [ ] **Step 5:** `lune run tests/run`, `lune run tools/geometry-check`, `lune run tools/town-check` still pass. Commit: `git commit -m "Add building preview renderer"`

### Task 6: houseA exterior from the kit

Refined after Tasks 3–4 (module size, piece names). Skin `houseA` only: invisible collision parts, Kenney floor, walls, door, windows and gable roof placed on the module grid, openings on the grid, recolour variant chosen from the building id. Tests: geometry-check and town-check pass; slot positions for houseA1 match the openings; variant stable per id.

### Task 7: houseA interior

Refined after Task 6. Living room and kitchen/bedroom furniture from the Furniture Kit, kept clear of doorways, stairs and slots. Test: clearance check against every slot and doorway of every houseA.

### Task 8: Publish and review (controller)

Merge the fire-game branch, build, publish, tell the fire-game thread, send Patryk the preview screenshots and ask him to look at houseA in the game.
