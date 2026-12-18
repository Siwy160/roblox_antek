# Fire Department co-op game: design

Date: 2026-12-18 · Status: draft for review

## Intent and why

A small Roblox co-op game about a fire brigade, for Patryk's 6-year-old nephew to play with family on mobile phones. This is the chosen game (the football idea was dropped on 2026-12-18). The goal is a short, cheerful game that is quick to build, runs on low-end Android phones, and gets tuned after family playtests.

## Goals

- Co-op for 2-3 players, fully playable solo (solo players switch roles themselves). Nothing strictly needs two players; a second player only makes things faster.
- Simple loop: alarm → everyone into the truck → drive → work the fire scene → pack up → next alarm.
- Variety: 10+ blocky buildings and randomly picked tasks, with difficulty rising during a session.
- Light competition: team stars plus personal scores.

## Non-goals

- No progression, unlocks, currency or saved data. Scores are for bragging only.
- No realistic traffic (physics, intersections, traffic lights, crashes).
- No hand-built map in Studio, and no third-party models.

## Anti-goals (failure even if it works)

- A 6-year-old gets stuck, fails or is punished. Calls can't be lost.
- Precise aiming or fiddly controls on a phone.
- Reading-heavy screens (use icons).
- Poor frame rate on cheap Android phones.

## Players and platform

- Mobile first, standard Roblox touch controls. Players already know Roblox.
- Balance for 2-3 players. The truck has 5 seats (a driver plus 4 passengers). With 5 players, someone being idle is fine.
- One truck per server, max 5 players per server (builder's call; a full server makes Roblox open a new one).

## Game flow

1. Players spawn at a simple fire station base next to the truck.
2. An alarm starts immediately. A marker or arrow shows the burning building.
3. Players board the truck. Anyone can take the driver's seat. The siren is on during calls.
4. At the scene, players take tools from the truck and complete the tasks.
5. When all tasks are done, the call ends and stars are shown.
6. All tools must be back on the truck before it can drive. The driver does **not** wait for players.
   - Anti-deadlock (builder's call): when a call ends, a tool that hasn't been returned within ~20 s flies back to the truck by itself, and a tool goes back right away if its holder leaves the game. The hose unhooks from the hydrant automatically when packed.
7. The next alarm starts right away. Players never need to return to base.

Left-behind players can walk to the next fire. After a delay, a corner button appears that teleports them into a free truck seat.

## Tools and tasks

Core pattern: take a tool from the truck → go to the target → tap the interaction button → the target is solved. **One tool per player at a time.** Every interaction is a big proximity tap button (no aiming).

| Tool | Task | Notes |
|---|---|---|
| Hose | Put out fires | The hose must first be connected to a hydrant (one player can do both). |
| Crowbar | Open locked doors | |
| Chainsaw | Cut through obstacles: wooden barriers, windows to let out smoke | Chainsaw, not axe. |
| Flashlight / helmet lamp | See in smoke-filled rooms | Needed for "check that every room is empty". |
| Stretcher | Carry an injured person | One player can carry it, but very slowly; with two it's normal speed. |
| (hands) | Carry a person or animal (cat, dog) out | |
| (hands) | Switch off the fuse box / gas valve | Bigger buildings can have several. |
| (hands) | Check rooms are empty | Visit each room. |

Rescued people and animals go to a **safe-zone circle** outside. An ambulance is an optional extra if the budget allows.

## Scoring

- **Team stars (1-3)** per call, based on the time taken. There is no failure: slow still earns 1 star.
- **Personal score** = actions done in that call (fires out, doors opened, people carried, rooms checked, fuse boxes switched off...). Shown at the end of each call.

## Town and buildings

- Blocky, bright, low part count, cheerful. Built entirely by a server script when a server starts.
- Outskirts: small single-story houses (several variants).
- Center: bigger multi-story buildings.
- Public buildings: one school, a few shops, maybe more.
- 10+ building types in total. Hydrants near buildings.
- Each building has **task slots**: places where a fire, a locked door, a person or animal, a fuse box, an obstacle or a smoke room *can* appear. Each call fills a random subset.

## Difficulty ramp (within one session)

- Early calls: small outskirts buildings with only basic tasks (fires, locked doors).
- Later calls: bigger buildings with more tasks. Rescues and switching off utilities (electricity, gas) appear only in later calls.
- Finales: the school and shops, with fires in several rooms, several people and several fuse boxes.

## Driving and traffic

- Standard Roblox vehicle seat driving on touch controls.
- "Easy" traffic only: a handful of AI cars drive looping fixed routes along roads and stop if something is right in front of them.
- When the truck with its siren on comes up behind them, cars pull to the side and wait.
- A passenger can press **horn** (with a cooldown) to make cars ahead pull over right away.
- Traffic is the first feature to cut if the budget runs short.

## Approaches considered

1. **Town generated at runtime by a server script (chosen).** Code only in the repo; easy to change after playtests; small file. Trade-off: Studio shows an empty map until Play, so the map can't be edited by hand. Patryk accepted this.
2. Town generated into the place file ahead of time. Visible in Studio and editable by hand, but hand edits and code rebuilds overwrite each other, and Patryk doesn't use Studio anyway. Rejected.
3. Hand-built map in Studio. Patryk has no Studio experience. Rejected.

## Delivery (confirmed by Patryk)

- Repo `Siwy160/roblox_antek` (empty today) holds Luau source, built into a place file.
- Publishing goes through the Roblox Open Cloud place publishing API with an API key stored as an environment secret (never in chat).
- Patryk creates the empty experience once in Studio (Open Cloud can't create experiences) and adds the Open Cloud key as a secret. After that, Claude publishes and Patryk playtests on his phone; he has limited PC access.
- First build milestone: a working build-and-publish pipeline, so every later step can be playtested on the phone.
- No Studio logs from phones, so bug reports come from Patryk's descriptions and screenshots. Add in-game debug info where cheap.

## Left to the builder

- Exact star time thresholds, the number of buildings per type, the town layout and size, colors.
- How many tasks each building tier gets, and the ramp schedule (for example, which call number unlocks which tasks).
- Fire behavior (static vs slowly growing; it never makes a call fail).
- The truck model and handling, the tool storage spots on the truck, and the hose length or visuals.
- Project tooling (for example, Rojo) and code structure.
