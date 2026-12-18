# Fire Department (Roblox)

A blocky co-op fire brigade game for phones. The town lives in the Studio place
(`Workspace.Town`); the server reads it at start. Code lives in files and is synced
into Studio with Rojo.

Universe `10789926303`, Place `97844451154512`.

## Setup

```
cargo install rojo --locked   # once
rojo plugin install           # once: installs the Rojo plugin into Studio
cargo install lune --locked   # once
```

## Working

1. Run `rojo serve`, then connect with the Rojo plugin in Studio.
2. Edit code in the files. Edit the world (the town) in Studio, then save the place.
3. Tests: `lune run tests/run`. Compile check: `lune run tools/server-check`.
4. Publish from Studio: File -> Publish to Roblox.

Save only stores a version in the place's history; it does not make it live.
Publish does. Publishing ships whatever scripts are in the place right now, i.e.
whatever Rojo last synced. Before publishing, check that Rojo is connected and
synced from the branch you mean to ship (normally main).

Never publish a `rojo build` output: it has no town and would wipe the world.

## Markers

Each building has a `Markers` folder with see-through marker parts (fire spots,
doors, entrance, safe zone). They move with the building. `Config.Debug = true`
keeps them visible during play.

## Version label

The label at the bottom centre of the screen shows `build v<place version>` on live servers
and `build dev` in Studio.
