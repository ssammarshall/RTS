# Heightmap

**Status:** Done (in the game since Phase 2 scope 7; the unit movers use it since scope 8)
**Roadmap phase:** 0 (benchmark), 2 (in the game)

## Summary

A grid of ground heights over the terrain, one per metre, baked from the terrain's collision triangles every time a map loads. `height_at(x, z)` gives the ground height anywhere without the physics engine, so units that have no body (Reduced and Dormant units) can still stand on the ground.

## Design

### Data

- `Heightmap` (RefCounted): `origin` (the grid's corner on the ground plane), `cell_size` (1 m), `width` × `depth` points, and `heights`, a flat `PackedFloat32Array` stored row by row (`row * width + col`).
- `height_at(x, z)` finds the four grid points around the position and blends them by distance (bilinear interpolation): four array reads and three lerps. Outside the grid it uses the nearest edge.
- `bounds()` is the area the grid covers.

### Baking

- **Collecting the triangles** (`Heightmap.terrain_faces`): every `ConcavePolygonShape3D` under the map's `terrain_root` whose body is on the `TERRAIN` layer, in global space. It reads node transforms, so it runs on the main thread.
- **Rasterizing** (`Heightmap.bake`): the grid covers the triangles' bounds. Each triangle is filled row by row: for every grid row it crosses, the columns inside it get the triangle's height, stepped along the row from its plane. A grid point keeps the highest triangle over it, as a ray cast straight down would. Points within 0.0001 cells outside a triangle count as on it (`EDGE`), so shared edges leave no gaps.
- **Gaps:** grid points no triangle covers take the average of their covered neighbours, a ring at a time (`filled` counts them). On `map_0` that's 3,890 points along the far row and column: the terrain's collision stops at 999.97 m, ~3 cm short of the grid's last points. The Phase 0 ray baker missed the same points.
- **When:** `Map._ready` collects the triangles, then bakes on a worker thread (`WorkerThreadPool`). Nothing is saved; every load bakes again (decided 2026-09-30).

### Getting it

- `Map.get_heightmap()` returns the heightmap, and waits for the bake if it's still running, which can only happen in the first ~0.7 s after the map loads. `Map.heightmap_baked` fires when the bake is done.
- Code that samples it in a loop should fetch it once and keep the reference.

### Users

- **Reduced mover:** a Reduced unit takes its height from `height_at` every tick (`Unit._act_reduced`).
- **Full mover's ground check:** a Full unit less than 0.15 m above `height_at` is on the ground (`Unit._act_full`).
- **Promotion and spawning:** a unit leaving Dormant, or entering the tree, snaps to `height_at` instead of casting a ray (`Unit._snap_to_ground`). A unit placed in a map enters the tree before the map has started its bake, so it snaps when `heightmap_baked` fires, moving its body too if it already has one (fixed 2026-10-02; since Phase 2 scope 8 those units had errored and kept the height they were placed at).
- **Benchmark variants:** the harness's `nobody` and `rigid` movers use the map's heightmap.
- Planned: the camera, building placement, slope costs in navigation and the minimap.
- The `Units` act loop fetches it once per tick and hands it to each unit's `act`.

## Open questions

- [ ] Replace the terrain's `ConcavePolygonShape3D` collision with a `HeightMapShape3D` built from the same data? Much cheaper for physics in principle; needs its own benchmark first (open since Phase 0).

## Performance considerations

Measured 2026-10-02 (editor debug build, `map_0`'s terrain: 24,200 triangles about 18 m across, 2001 × 2001 points):

| | |
|---|---|
| Bake | **~300 ms** on one thread (296–304 ms); the Phase 0 ray baker (one ray per point, spread over frames) took 7.3 s |
| Main thread at load | `terrain_faces` 0.5–0.6 ms; the bake itself is on a worker thread |
| Ready | 0.68–0.82 s after the map's `_ready` starts (the nav build runs first) |
| Frames at load | the same with and without the bake: first 2 s, 751–767 against 763–770 frames, worst 138–143 against 138–150 ms (startup) |
| Memory | 16 MB (2001 × 2001 floats) |
| Accuracy against a raycast, 20,000 points | mean 1.5 mm; worst 0.52 m on a steep bank; 9 points over 10 cm (the same as the ray baker) |
| `height_at` | **0.39 µs**, against 1.45 µs for a Jolt raycast |

- Bilinear interpolation is exact inside a triangle. The error is where a crease between two triangles crosses a 1 m cell, worst on steep banks.
- `height_at` never touches the physics engine, so it works for units with no body and could run on a worker thread.

### Known limits

- One height per point: where terrain overlaps itself (bridges, overhangs) it keeps the highest surface.
- Only concave (trimesh) shapes count as terrain; other shape types on the `TERRAIN` layer are ignored.
- 1 m cells cost 16 MB for a 2 km map; a 4 km map would take 64 MB.

## Implementation notes

- `world/terrain/heightmap.gd`: `Heightmap` (`height_at`, `bounds`, `terrain_faces`, `bake`, `_raster`, `_fill`)
- `world/maps/map.gd`: `HEIGHTMAP_CELL`, `get_heightmap`, `heightmap_baked`, the worker task
- `world/terrain/map_0_terrain_collision.res`: `map_0`'s terrain collision, the triangles its heightmap is baked from; its mesh is `map_0_terrain_mesh.res`. Both were moved out of `map_0.tscn` as binary files on 2026-12-21 (3 MB of text in the scene); the heights came out the same
- `units/unit.gd`: `_act_full`, `_act_reduced`, `_snap_to_ground`
- Harness: `--test-heightmap` (`benchmarks/stress_heightmap.gd`): load timing and frames (logged on every run), the bake timed on the main thread, accuracy against raycasts, `height_at` against a raycast, and a preview image (`benchmarks/terrain_heightmap_preview.png`, bright is high)

## Related

- [Units](units.md)
- [NavGrid](nav-grid.md)
- [Performance](performance.md#heightmap)
