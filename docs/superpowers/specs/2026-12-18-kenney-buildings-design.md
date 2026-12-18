# Kenney buildings: design

Status: draft, 2026-12-18. Requested by Patryk: replace the town's blocky
buildings with ones made from the Kenney Building Kit, recoloured for variety,
with interiors from the Kenney Furniture Kit. One building type at a time, each
reviewed by Patryk in the game before the next starts.

## Goals

- Every building in River town looks like a Kenney Building Kit building:
  modular walls, doors, windows, floors, roofs, with colour variety so the 15
  houses and 8 apartment blocks don't look identical.
- Rooms have furniture from the Furniture Kit that fits the building (beds and
  sofas in houses, shelves in the library, desks in the school and so on).
- Gameplay does not change: every task (fire, rescue, smoke, locked door,
  obstacle, fuse box, gas valve, room check) keeps working in every building.

## Non-goals

- No change to the town layout, roads, hills, trucks, tasks or UI (owned by the
  "Build the fire truck game" thread).
- No Blender or Studio step: the whole pipeline runs from this repo.

## Key decision: a visual skin over the existing collision boxes

Buildings.make keeps building the same blocky parts it builds today: floors,
walls with openings, stairs, ceilings. For a building type that has a Kenney
skin, those parts become invisible (Transparency 1) and keep doing their job:
collision, raycasts, task slots. The Kenney meshes are placed on top as
CanCollide/CanQuery/CanTouch = false MeshParts.

Why: gameplay geometry (door and doorway sizes, stairs, slot positions) stays
exactly as tested; MeshPart collision fidelity cannot be changed from a script,
and a default-fidelity wall mesh would close up door openings. The cost is that
the blocky openings must line up with the Kenney door and window pieces, so a
skinned building type places its openings on the kit's module grid.

Furniture is the exception: furniture MeshParts keep their default collision,
and are placed so they never block a doorway, stairs, or a task slot.

## Asset pipeline

1. Patryk downloads the two kits (kenney.nl refuses downloads from the cloud
   workspace) and attaches the zips in the project thread. They are CC0.
2. `tools/kit/` (Python) reads the kits' GLB files, picks the pieces we use and
   packs them into one GLB per kit, plus recoloured colour-map textures.
   It also writes `src/server/Town/KitPieces.luau`: for every piece its
   bounding box in kit units, so the runtime can place and scale a MeshPart
   whatever position and scale the Roblox importer gave it.
3. `scripts/upload-asset.sh` uploads a GLB (or PNG) through the Open Cloud
   Assets API (needs the key's assets read/write permission) and prints the
   asset id. Asset ids live in `src/server/Town/KitAssets.luau`.
4. At server start, `src/server/Town/Kit.luau` loads each kit model once with
   InsertService:LoadAsset (allowed: the assets belong to the experience's
   owner), keeps the MeshParts as templates, and clones them on request. If
   loading fails (Studio offline, Lune simulator) it returns nothing and the
   building stays blocky and visible, so the game always works.
5. `scripts/run-luau.sh` runs a Luau file in a real Roblox server through the
   Open Cloud Luau Execution API (needs the key's luau-execution-sessions
   write permission), to check what the importer produced (names, sizes,
   textures) without opening Studio.
6. A preview page (three.js) renders a building from the placements recorded
   by the Lune simulator with the real Kenney GLBs, so a building can be
   checked (by Claude, with a headless browser, and by Patryk) before it is
   published.

## Recolouring

Kenney's kits colour every piece from one shared colour-map texture. Variety
comes from recoloured copies of that texture (walls, roofs, trims in different
palettes), uploaded once each and assigned per building instance through
MeshPart.TextureID. Which variant a building gets is chosen from its id, so it
is stable between servers. (To be confirmed by the pipeline check: whether
TextureID survives LoadAsset and can be changed at runtime; the fallback is a
transparent wall cell in the texture with MeshPart.Color showing through.)

## Gameplay contract (must stay true for every skinned building)

Agreed with the fire-game thread:

- Buildings.make(id, typeName, frame, parent, overrides) keeps its signature and
  returns { id, tier, model, entrance, hydrant, safeZone, slots }.
- Slot kinds, rooms and counts per building stay as today; lockedDoor matches
  the front door opening, obstacle matches each interior doorway, smokeRoom's
  vent matches a back window.
- Stairs alternate sides per floor (`lune run tools/geometry-check`).
- Hydrant and safe zone stay in front of the building; the building stays
  inside its lot and flat at y = 0.
- Workspace.StreamingEnabled stays off.

## Order of work

Pipeline first (catalogue, packer, upload and run scripts, pipeline check, Kit
runtime, preview), then building types one at a time, starting with houseA (a
small gable-roofed house: two rooms, one floor). Each building is published
and reviewed by Patryk before the next starts. Before each publish, merge the
fire-game branch; tell that thread after publishing.
