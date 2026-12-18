# Town in Studio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bake the generated town into the Studio place once, with marker parts carrying the data the game needs, and replace runtime generation with a reader.

**Architecture:** A temporary `Bake` module runs the existing generator in Studio Edit mode and adds marker parts (slots, entrance, safe zone, truck spawn, car routes). A permanent `Reader` module walks `Workspace.Town` at server start and returns the same tables game code uses today. After the bake is saved, the generator, its tools and the Rojo-build publish scripts are deleted.

**Tech Stack:** Luau, Rojo 7.8 (`rojo serve` + Studio plugin), Lune (`lune run tests/run`, `tools/sim`), Roblox Studio MCP (`execute_luau`, `start_stop_play`, `screen_capture`, `get_console_output`).

**Spec:** `docs/superpowers/specs/2026-12-19-town-in-studio-design.md`

## Global Constraints

- Markers: anchored parts, `CanCollide`, `CanTouch`, `CanQuery` = false, `Transparency` 0.6, colored by kind.
- Building models keep their generator names (`houseD1`, `school1`, ...) and get attribute `Tier`.
- Slot marker: Part named `<kind><n>` (the slot id without the `<buildingId>_` prefix), attributes `Kind`, `Room`, and `Sized = true` when the slot has a size. Slot id at runtime = `<model.Name>_<marker.Name>`.
- `smokeRoom` markers have a child Part `Vent` (CFrame = vent, Size = ventSize).
- Per-building folder `Markers` holds `Entrance`, `SafeZone` and the slot markers. Station has `Markers.TruckSpawn` (attribute `Kind = "truckSpawn"`).
- Routes: `Town.Routes.Route<k>` folders, point parts named `1`, `2`, ... in order.
- Game code (CallManager, Tasks, Truck, Traffic, ToolService) must not change.
- Publishing is from Studio only after this work; no script builds a place from Rojo alone.

## Review Focus

- A building copied in Studio without renaming: two models named `houseD1`. Expect unique slot ids (second becomes `houseD1_2`) and a warning, not two calls fighting over one id. Test in Task 1.
- A marker missing its `Kind` attribute (hand-made or damaged): expect it skipped with a warning, the rest of the town still read. Test in Task 1.
- No buildings with a `Tier`, or no truck spawn marker: expect a clear error naming what is missing, not a nil crash later in CallManager. Test in Task 1.
- Connecting the Rojo plugin must not delete `Workspace.Town` (Workspace has no `$path`, so unknown children are kept). Checked in Task 3, step 2.
- Marker parts must not leak into the live game: removed after reading unless `Config.Debug`. Test in Task 1.

---

### Task 1: Reader

**Files:**
- Create: `src/server/Town/Reader.luau`
- Test: `tests/Reader.spec.luau`

**Interfaces:**
- Produces: `Reader.read(root: Instance, opts: { keepMarkers: boolean? }?) -> TownInfo`
  - `TownInfo = { buildings: { Building }, base: { truckSpawn: CFrame }, roads: { routes: { { Vector3 } } }, partCount: number }`
  - `Building = { id: string, tier: string, model: Model, entrance: Vector3, safeZone: Vector3, slots: { Slot } }`
  - `Slot = { id: string, kind: string, cframe: CFrame, room: string, size: Vector3?, buildingId: string, vent: CFrame?, ventSize: Vector3? }`
  - `root` is the container of `Town` (normally `workspace`). Errors if `root.Town` is missing.
- `Reader` must not require `Config` or any Roblox service (so Lune can load it directly).

- [ ] **Step 1: Write the failing tests** in `tests/Reader.spec.luau`, using `@lune/roblox` instances to build a fixture: `Town` with two building Models (`houseA1` tier `small`, `school1` tier `large`), each with `Markers/Entrance`, `Markers/SafeZone`, slot markers (`fire1`, `roomCheck2` with `Sized`, and on `school1` a `smokeRoom3` with a `Vent` child), a `FireStation` Model with `Markers/TruckSpawn`, and `Routes/Route1` with points `2`, `1`, `3` (out of order). Tests:
  - `reads buildings, tiers and slot ids`: 2 buildings; ids `houseA1_fire1`, `houseA1_roomCheck2`; `slot.kind == "fire"`, `slot.room` equals the attribute, `slot.buildingId == "houseA1"`.
  - `sized slots carry size, point slots do not`: `roomCheck2.size == marker.Size`; `fire1.size == nil`.
  - `smoke slot carries vent`: `vent == Vent.CFrame`, `ventSize == Vent.Size`.
  - `entrance, safe zone and truck spawn`: equal to the marker Positions / CFrame.
  - `routes are ordered by point number`: `routes[1]` positions in order of names 1, 2, 3.
  - `duplicate building names get unique ids`: rename `school1` to `houseA1`; ids of the second are prefixed `houseA1_2_`.
  - `marker without Kind is skipped`: remove `Kind` from `fire1`; `houseA1` has one slot fewer, no error.
  - `missing truck spawn errors`: delete it; `pcall(Reader.read, root)` fails with a message containing `TruckSpawn`.
  - `no buildings errors`: remove `Tier` from both; fails with a message containing `buildings`.
  - `markers removed unless keepMarkers`: after `read(root)` no `Markers` folder and no `Routes` folder remain; after `read(root, { keepMarkers = true })` they remain.
  - `partCount counts BaseParts under Town after cleanup`.

- [ ] **Step 2: Run to see them fail**

Run: `lune run tests/run`
Expected: FAIL, Reader module not found.

- [ ] **Step 3: Implement `Reader.read` in `src/server/Town/Reader.luau`**

Buildings = direct children of `Town` that are Models with a `Tier` attribute (the station office is nested inside `FireStation`, so it is not a building). Duplicate names: second and later get `<name>_<k>` as `id` (model is not renamed) and a `warn`. Truck spawn = first descendant of `Town` with attribute `Kind == "truckSpawn"`. Read everything first, then destroy `Markers` folders and `Routes` unless `keepMarkers`.

- [ ] **Step 4: Run the tests**

Run: `lune run tests/run`
Expected: all specs pass, including the existing ones.

- [ ] **Step 5: Commit**

```bash
git add src/server/Town/Reader.luau tests/Reader.spec.luau
git commit -m "Add Town reader for a town stored in the place"
```

### Task 2: Bake module and round-trip check

**Files:**
- Create: `src/server/Town/Bake.luau` (temporary; deleted in Task 4)
- Create: `tools/bake-check.luau` (temporary; deleted in Task 4)

**Interfaces:**
- Consumes: `Layout.build(parent) -> info` (existing), `Reader.read` (Task 1).
- Produces: `Bake.run(root: Instance) -> info` — creates `Baseplate`, four `EdgeWall`s and a `SpawnLocation` exactly as `Main.server.luau` does today (spawn at `info.base.spawn * CFrame.new(0, 0.2, 0)`), calls `Layout.build(root)`, then adds the markers and `Town.Routes` from `info` per Global Constraints. Returns the generator's `info`. Does not call `Hills` (terrain is baked separately in Studio).

- [ ] **Step 1: Write the check** `tools/bake-check.luau` (Lune, via `tools/sim`): `info = Bake.run(Sim.workspace)`; `town = Reader.read(Sim.workspace)`; assert per building, in order: same id, tier, entrance and safe zone (within 0.01), same slot ids, kinds, rooms, sizes; slot CFrame positions within 0.01 and LookVectors dot > 0.999; vents match; `truckSpawn` matches; routes equal point by point. Print `bake-check OK: <buildings> buildings, <slots> slots` or the first mismatch and exit 1.

- [ ] **Step 2: Run it to see it fail**

Run: `lune run tools/bake-check`
Expected: FAIL, Bake module not found.

- [ ] **Step 3: Implement `Bake.run` in `src/server/Town/Bake.luau`**

- [ ] **Step 4: Run the check and the tests**

Run: `lune run tools/bake-check` → `bake-check OK: 29 buildings, ...`
Run: `lune run tests/run` → all pass.

- [ ] **Step 5: Commit**

```bash
git add src/server/Town/Bake.luau tools/bake-check.luau
git commit -m "Add one-off town bake with markers, checked against the reader"
```

### Task 3: Server reads the town; bake it in Studio

**Files:**
- Modify: `src/server/Main.server.luau` (replace ground, walls, `Layout.build`, `Hills.build` and spawn pad with `Reader.read(workspace, { keepMarkers = Config.Debug })`; everything after uses `town` as before)
- Modify: `src/client/Hud.client.luau` (label `"build v" .. game.PlaceVersion` when `game.PlaceVersion > 0`, else `"build " .. Version`)
- Modify: `src/server/Main.server.luau` print line: same `Town: %d buildings, %d parts` format.

- [ ] **Step 1: Make the code changes above; run** `lune run tools/server-check` → `all files compile`, and `lune run tests/run` → pass.

- [ ] **Step 2: Connect Rojo.** Run `rojo serve` in the background from the repo root. Ask the user to install the Rojo plugin if missing and click Connect in Studio. Verify with `execute_luau` (Edit): `ServerScriptService.Server.Town.Reader` exists, and `workspace:GetChildren()` still lists `Terrain` and `Camera` (nothing deleted).

- [ ] **Step 3: Bake in Edit mode** with `execute_luau`, one call each:
  1. Remove any existing `Town`, `Baseplate`, `EdgeWall`, `SpawnLocation` from `workspace`; `require(ServerScriptService.Server.Town.Bake).run(workspace)`; return building and part counts.
  2. `require(ServerScriptService.Server.Town.Hills).build(workspace.Town)`.
  3. Verify: `Reader.read` on a `workspace.Town:Clone()` parented to a detached Folder, with `keepMarkers = true`; return building count and slot count. Expected: 29 buildings; slot count equals `bake-check`'s.

- [ ] **Step 4: Screenshot Edit mode** (`screen_capture`, Edit) looking at the town: buildings, roads and see-through markers are visible.

- [ ] **Step 5: Playtest.** `start_stop_play` start; wait for the character; `get_console_output` shows `Town: 29 buildings, ...` and `Call 1: ...` with no errors; `screen_capture` Client; markers not visible. Stop.

- [ ] **Step 6: Save the place** with File → Save to Roblox (ask the user, or `save_place` if it saves to the cloud place). Do not publish.

- [ ] **Step 7: Commit**

```bash
git add src/server/Main.server.luau src/client/Hud.client.luau
git commit -m "Read the town from the place instead of generating it"
```

### Task 4: Remove the generator and the Rojo-build publish flow

**Files:**
- Delete: `src/server/Town/Layout.luau`, `Buildings.luau`, `Builder.luau`, `Hills.luau`, `Bake.luau`
- Delete: `tools/bake-check.luau`, `tools/town-check.luau`, `tools/geometry-check.luau`, `tools/dump-parts.luau`
- Delete: `scripts/build.sh`, `scripts/publish.sh`
- Modify: `tools/server-check.luau` (fix the header comment: it only compiles files), `README.md` (new workflow: `rojo serve` + plugin, edit world in Studio, save, publish from Studio; remove Open Cloud publish steps; say not to publish a `rojo build` output since it has no town)

- [ ] **Step 1: Delete and edit as listed.** `grep -rn "Layout\|Buildings\|Builder\|Hills\|Bake" src tools tests` → no hits.

- [ ] **Step 2: Run checks:** `lune run tests/run` → pass; `lune run tools/server-check` → `all files compile`.

- [ ] **Step 3: Playtest again in Studio** (Rojo synced the deletions): console shows `Town: 29 buildings` and `Call 1`, no errors. Stop. Save the place.

- [ ] **Step 4: Commit**

```bash
git add -A src tools scripts README.md
git commit -m "Remove the town generator and Rojo-build publishing"
```
