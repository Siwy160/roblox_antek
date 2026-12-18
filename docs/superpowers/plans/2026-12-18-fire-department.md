# Fire Department Co-op Game Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A blocky co-op Roblox game for mobile in which 1-5 players drive a fire truck through a small generated town to an endless series of fires and complete randomly picked rescue tasks.

**Architecture:** A Rojo project of Luau scripts. When a server starts, a server script generates the whole town. Game rules that don't need Roblox APIs (task picking, difficulty ramp, scoring, the call state machine) live in dependency-free modules in `src/shared` and are unit-tested with Lune. Everything else is verified by building the place, publishing it through Open Cloud and playtesting on a phone.

**Tech Stack:** Luau, Rojo 7.x (`cargo install rojo --locked`), Lune 0.11.x for tests (`cargo install lune --locked`), Roblox Open Cloud place publishing API via `curl`.

**Spec:** `docs/superpowers/specs/2026-12-18-fire-department-design.md`

## Global Constraints

- Mobile first: every interaction is a ProximityPrompt (big tap button, no aiming). Icons over text.
- Blocky parts only, no third-party models or meshes. Keep the part count low (target < 4,000 parts for the whole town) for low-end Android phones.
- Max 5 players per server, one truck with 5 seats (1 VehicleSeat + 4 Seats).
- Nothing requires two players. The stretcher works solo at 35% walk speed and at normal speed with two carriers.
- One tool per player at a time.
- The truck can depart only when all tools are on it. It never waits for players.
- Unreturned tools return to the truck 20 s after a call ends, and immediately when their holder leaves the game or dies.
- No failure state. Team stars are 1-3 per call, from elapsed time. Personal score = actions done. No saved data.
- The API key lives in the roblox_antek environment's network secret (header `x-api-key`, host apis.roblox.com). Never write it to files, logs or chat.
- Universe ID `10789926303`, Place ID `97844451154512` (not secret).
- Pure modules in `src/shared` must not touch Roblox globals (`game`, `workspace`, `Instance`) and must not `require` each other, so Lune can load them.

## Review Focus

1. A player leaves or dies while holding a tool: the tool must go back to the truck, or the truck is stuck forever. (Task 4 test, Task 7 wiring.)
2. A player joins mid-call: they spawn next to the truck, can take tools and score, and are not counted in "everyone on board". (Task 8 playtest check.)
3. Two players trigger the same target at once (same fire, same person): it is solved once and only one player gets the point. (Task 4 test.)
4. A solo player: every task type can be completed alone, including the stretcher and the hose plus hydrant. (Task 7 playtest check.)
5. A player falls off the map or gets stuck in a building: the teleport-to-truck button still appears and works. (Task 6 playtest check.)

---

### Task 1: Tooling, test harness and publish pipeline

Deliverable: Patryk opens the game on his phone and sees a baseplate, a spawn and a label with the build version.

**Files:**
- Create: `default.project.json`, `src/server/Main.server.luau`, `src/client/Hud.client.luau`, `src/shared/Version.luau`
- Create: `scripts/build.sh`, `scripts/publish.sh`, `tests/run.luau`, `tests/TestLib.luau`, `README.md`

**Interfaces:**
- Produces: Rojo tree: `src/server` → `ServerScriptService.Server`, `src/shared` → `ReplicatedStorage.Shared`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`. `Version.luau` returns a string (git short SHA, written by `build.sh`).
- Produces: `TestLib.describe(name, fn)`, `TestLib.it(name, fn)`, `TestLib.expectEq(actual, expected)`, `TestLib.expectTrue(v)`. `tests/run.luau` loads every `tests/*.spec.luau`, prints failures and exits non-zero on failure.

- [ ] **Step 1:** Install the tools: `cargo install rojo --locked && cargo install lune --locked`. Check with `rojo --version` and `lune --version`.
- [ ] **Step 2:** Write `tests/sanity.spec.luau` with a test that `expectEq(1 + 1, 2)` passes, plus one temporarily failing assert. Run `lune run tests/run`. Expected: exit code 1 with one failure listed. Remove the failing assert and run again. Expected: exit 0.
- [ ] **Step 3:** Write the Rojo project and scripts. `build.sh` writes the version, then runs `rojo build -o build/game.rbxl`. `publish.sh` uses `UNIVERSE_ID=10789926303` and `PLACE_ID=97844451154512` (overridable by env vars). The `x-api-key` header is added automatically by the environment's network secret for apis.roblox.com; if `ROBLOX_API_KEY` is set, it sends the header itself instead. It runs `curl -X POST "https://apis.roblox.com/universes/v1/$UNIVERSE_ID/places/$PLACE_ID/versions?versionType=Published" -H "Content-Type: application/octet-stream" --data-binary @build/game.rbxl` and prints the returned `versionNumber`. Add `build/` to `.gitignore`.
- [ ] **Step 4:** Run `scripts/build.sh`. Expected: `build/game.rbxl` exists.
- [ ] **Step 5:** Write `README.md`: the one-time Studio steps for Patryk (create a Baseplate experience, File → Publish to Roblox, copy the Universe and Place IDs from Creator Hub), creating the API key (permission `universe-places:write` for that experience), and where to add the secret.
- [ ] **Step 6 (needs Patryk's key):** Run `scripts/publish.sh`. Expected: HTTP 200 and a version number. Ask Patryk to confirm on his phone that the version label shows.
- [ ] **Step 7:** Commit.

### Task 2: Game config and task picker (pure, tested)

**Files:**
- Create: `src/shared/Config.luau`, `src/shared/TaskPicker.luau`, `tests/TaskPicker.spec.luau`

**Interfaces:**
- Produces: `Config.TaskTypes = {"fire","lockedDoor","obstacle","smokeRoom","roomCheck","person","animal","stretcher","fuseBox","gasValve"}`
- Produces: `Config.Tiers = { small = {minTasks=2,maxTasks=3}, medium = {minTasks=4,maxTasks=5}, large = {minTasks=6,maxTasks=9} }`
- Produces: `Config.Ramp`: call 1-2 → tier `small`, task types `{fire, lockedDoor}`; calls 3-4 → `medium`, adds `{obstacle, smokeRoom, roomCheck}`; call 5+ → any tier (weights small 1, medium 2, large 3), all task types.
- Produces: `Config.ToolReturnSeconds = 20`, `Config.TeleportButtonDelay = 15`, `Config.HornCooldown = 6`, `Config.StretcherSoloSpeedFactor = 0.35`, `Config.MaxPlayers = 5`.
- Produces: `TaskPicker.pickBuilding(callNumber: number, buildings: {{id: string, tier: string}}, rng: Random) -> string`
- Produces: `TaskPicker.pickTasks(callNumber: number, slots: {{id: string, kind: string}}, tier: string, rng: Random) -> {string}` (the chosen slot ids). Only slots whose `kind` is allowed for this call; the count is within the tier's min/max, capped at the number of allowed slots; at least one `fire` slot whenever the building has one.

Lune has no `Random` class: tests pass a stub `{NextInteger = function(self, a, b) ... end}` built on a fixed seed.

- [ ] **Step 1:** Write the tests: call 1 never returns a `person` slot; call 1 always picks a `small` building; call 3 can return `smokeRoom`; the count stays within the tier bounds; a fire is always included when available; a building with fewer allowed slots than `minTasks` returns all allowed slots without error.
- [ ] **Step 2:** Run `lune run tests/run`. Expected: FAIL (module missing).
- [ ] **Step 3:** Implement `Config.luau` and `TaskPicker.luau` (Config is passed into TaskPicker as the first argument of a `TaskPicker.new(config)` constructor, because shared modules can't require each other).
- [ ] **Step 4:** Run the tests. Expected: PASS.
- [ ] **Step 5:** Commit.

### Task 3: Scoring (pure, tested)

**Files:** Create `src/shared/Scoring.luau`, `tests/Scoring.spec.luau`

**Interfaces:**
- Produces: `Scoring.stars(elapsedSeconds: number, taskCount: number) -> number`, where par = 30 + 20 × taskCount; 3 stars if elapsed ≤ par, 2 if ≤ 1.75 × par, otherwise 1.
- Produces: `Scoring.newTally() -> Tally`; `Tally:add(userId: number, action: string)`; `Tally:results() -> {{userId: number, points: number}}`, sorted by points descending.

- [ ] **Step 1:** Write the tests: 2 tasks in 60 s → 3 stars; 2 tasks in 100 s → 2; 2 tasks in 1,000 s → 1; never below 1 or above 3; the tally counts per user and sorts them.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit.

### Task 4: Call state machine (pure, tested)

**Files:** Create `src/shared/CallFlow.luau`, `tests/CallFlow.spec.luau`

**Interfaces:**
- Produces: `CallFlow.new(toolIds: {string}) -> Flow`. States are `"Responding"` (driving to the fire), `"OnScene"`, `"PackingUp"`, and a new call goes straight back to `"Responding"`.
- Produces: `Flow:startCall(taskIds: {string}, now: number)`, `Flow:arrive()`, `Flow:completeTask(taskId: string, userId: number) -> boolean` (true only the first time a task is completed; the duplicate guard), `Flow:isCallDone() -> boolean`, `Flow:takeTool(toolId, userId) -> boolean` (false if the user already holds a tool or the tool isn't on the truck), `Flow:returnTool(toolId)`, `Flow:playerGone(userId)` (returns their tool), `Flow:toolsToAutoReturn(now) -> {string}` (tools still out ≥ `ToolReturnSeconds` after the call ended), `Flow:canDepart() -> boolean` (all tools on the truck and the state is `PackingUp` or a call just started), `Flow:elapsed(now) -> number`.

- [ ] **Step 1:** Write the tests: one tool per user; the same task completed twice by two users returns true then false; `canDepart` is false while any tool is out; `playerGone` makes `canDepart` true again; `toolsToAutoReturn` is empty at 19 s and lists the tool at 20 s; the call is done only when all tasks are complete.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement (the caller passes `now` and the return timeout, so there is no clock in the module).
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit.

### Task 5: Town generator

**Files:** Create `src/server/Town/Builder.luau` (helpers: `part(props)`, `box room` and `wall with door` builders), `src/server/Town/Buildings.luau` (one function per building type), `src/server/Town/Layout.luau` (grid positions, roads, base, hydrants).

**Interfaces:**
- Produces: `Layout.build(parent: Instance) -> TownInfo` with `TownInfo = { buildings: {{id, tier, model: Model, entrance: Vector3, slots: {{id, kind, cframe: CFrame, room: string}}}}, base: {spawn: CFrame, truckSpawn: CFrame}, roads: {routes: {{Vector3}}} }`.
- At least 11 building types: 4 small house variants (outskirts, 1 floor), 3 medium (2-3 floors: apartment, office, cafe), 2 shops, 1 school (2 floors, 6+ rooms), 1 fire station base. Every building tags its slots with a `kind` from `Config.TaskTypes`. Multi-story buildings have stairs inside, so the ladder stays out of scope as in the spec.

- [ ] **Step 1:** Implement `Builder` and the smallest building; call `Layout.build` from `Main.server.luau`.
- [ ] **Step 2:** `scripts/build.sh && scripts/publish.sh`. Playtest check: the town appears and the frame rate is smooth on the phone.
- [ ] **Step 3:** Add the remaining buildings, roads, hydrants and the base. Print the total part count on server start. Expected: < 4,000.
- [ ] **Step 4:** Publish and playtest: walk into every building, and each slot marker is visible in a debug mode (`Config.Debug = true`).
- [ ] **Step 5:** Commit.

### Task 6: Fire truck, siren, horn and teleport button

**Files:** Create `src/server/Truck.luau`, `src/client/TruckUi.client.luau`; Modify `src/server/Main.server.luau`

**Interfaces:**
- Consumes: `TownInfo.base.truckSpawn`, `Flow:canDepart()`
- Produces: `Truck.spawn(cframe) -> Truck` with `Truck.model`, `Truck.toolRack: {[toolId]: Attachment}`, `Truck:setLocked(locked: boolean)` (throttle off when locked), `Truck:isSirenOn() -> boolean`, `Truck.honked: BindableEvent` (fires with the truck position and facing).
- RemoteEvents in `ReplicatedStorage.Remotes`: `Horn`, `TeleportToTruck`.

- [ ] **Step 1:** Build the truck from parts: a VehicleSeat for the driver, 4 Seats, a light bar, a tool rack. Lock driving while `not canDepart()` and show a "pack the tools" icon to the driver.
- [ ] **Step 2:** Passenger HUD: a horn button with a 6 s cooldown. A teleport button appears for any player who is not seated `TeleportButtonDelay` seconds after the truck starts moving, and puts them into a free seat (or next to the truck if all are full).
- [ ] **Step 3:** Publish and playtest: drive, honk, get left behind and teleport. Also fall off the map edge and check that the button still appears.
- [ ] **Step 4:** Commit.

### Task 7: Tools and interactions

**Files:** Create `src/server/Tools/ToolService.luau`, `src/server/Tasks/` (one module per task type: `Fire`, `LockedDoor`, `Obstacle`, `SmokeRoom`, `RoomCheck`, `Rescue` (person/animal), `Stretcher`, `Utility` (fuseBox/gasValve)), `src/client/Smoke.client.luau`

**Interfaces:**
- Consumes: `Flow:takeTool/returnTool/playerGone/completeTask`, `Truck.toolRack`.
- Produces: each task module has `spawn(slot, callContext) -> TaskHandle` with `TaskHandle.completed: BindableEvent(userId)` and `TaskHandle:destroy()`.
- Tools: `hose`, `crowbar`, `chainsaw`, `flashlight`. A ProximityPrompt on the rack takes or returns a tool. The hose shows a "connect to hydrant" prompt at the nearest hydrant and only sprays once connected; one player can do both. A fire is put out by holding the prompt (HoldDuration 2 s) while holding a connected hose. A locked door needs the crowbar, an obstacle needs the chainsaw. In a smoke room, a client-side fog/darkness effect applies unless the player holds the flashlight. Room check = touch an invisible volume per room. A person or animal: pick it up (no tool), drop it in the safe-zone circle. Stretcher: pick it up; walk speed × 0.35 alone, normal with a second player holding the other end. Fuse box or gas valve: a hold prompt, no tool.
- On `Players.PlayerRemoving` and `Humanoid.Died`: `Flow:playerGone(userId)`.

- [ ] **Step 1:** ToolService and the rack prompts. Publish and playtest: one tool at a time, and the truck unlocks only after everything is returned.
- [ ] **Step 2:** Add task modules one by one (Fire, then LockedDoor, Obstacle, Rescue, Stretcher, SmokeRoom, RoomCheck, Utility), publishing and playtesting after each pair.
- [ ] **Step 3:** Solo playtest: one player completes every task type.
- [ ] **Step 4:** Commit.

### Task 8: Call manager, alarm and end-of-call screen

**Files:** Create `src/server/CallManager.luau`, `src/client/CallUi.client.luau`

**Interfaces:**
- Consumes: `TaskPicker`, `Scoring`, `CallFlow`, the task modules, `TownInfo`.
- Remotes: `CallStarted(buildingId, targetPosition)`, `CallEnded(stars, results)`.

- [ ] **Step 1:** Loop: pick a building and tasks, spawn tasks into the slots, fire the alarm (sound plus a big pulsing arrow or beam above the target), track completions into the Tally, and when everything is done, show stars plus a per-player list (avatar headshot + number) for 6 s. Then start the next call right away and schedule the tool auto-return.
- [ ] **Step 2:** Publish and playtest with 2 phones if possible: a full session of 6+ calls, so the ramp shows people and fuse boxes from call 5. Join a third player mid-call.
- [ ] **Step 3:** Commit.

### Task 9: Traffic

**Files:** Create `src/server/Traffic.luau`

**Interfaces:**
- Consumes: `TownInfo.roads.routes`, `Truck:isSirenOn()`, `Truck.honked`.
- 6 cars from parts, moved kinematically (anchored, CFrame stepped on Heartbeat) along looping routes at 20 studs/s. A car stops if a raycast 12 studs ahead hits something. With the siren on and the truck within 40 studs behind (dot product of facing > 0.5), a car shifts 6 studs to the right and stops until the truck passes. A horn makes the cars within 60 studs ahead do the same at once.

- [ ] **Step 1:** Implement. Publish and playtest: cars loop, stop for players and pull over for the siren and horn.
- [ ] **Step 2:** Commit.

### Task 10: Mobile polish and performance pass

- [ ] **Step 1:** Check on Patryk's phone: the prompt buttons are big enough, icons are used instead of text, and the frame rate is stable. Fix anything found.
- [ ] **Step 2:** `lune run tests/run`. Expected: all pass. Commit, publish, and hand over for the family playtest.
