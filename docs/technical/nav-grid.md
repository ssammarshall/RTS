# NavGrid

**Status:** Done (48 m tiles kept, 2026-10-11; every solid building an obstruction and a bake per mesh, Phase 4 scope 2; scoped regions and closest point, scopes 3 and 5; seams joined after start-up, 2026-10-12; change numbers, scope 7)
**Roadmap phase:** 0–1 (fixes), 4 (overhaul)

## Summary

`NavGrid` splits the map's navigation mesh into square tiles that bake separately, and keeps every building that unit bodies collide with out of it, so a building coming or going only re-bakes the tiles under it instead of the whole map.

## Design

### Building the grid

- `Map._ready` calls `nav_grid.build(terrain_root)` once.
- **Only the terrain is parsed:** the template's `geometry_collision_mask` is the `TERRAIN` layer (16), so buildings and piles under the terrain node aren't parsed as terrain (Phase 4 scope 2). The parsed vertices and indices are kept; tiles never re-parse the scene.
- The map's bounds come from the parsed vertices; tiles are `tile_size` (48 m) squares covering them, one `NavigationRegion3D` each, limited to their slice with `filter_baking_aabb`.
- Edge connections join neighbouring tiles (`edge_connection_margin` 1.5 m).
- Every tile uses a copy of `nav_tile_template.tres`: static colliders on `TERRAIN` only, cell size 0.5 m, border 0.5 m, max climb 1 m, Godot's default agent radius (0.5 m). That radius is the same for every unit type until a bigger type is designed (decided 2026-10-11).

### Buildings as obstructions

- **Every building on the map that unit bodies collide with is an obstruction** (Phase 4 scope 2). An `Interactable` ([Building Classes](building-classes.md)) under the map calls `add_obstruction` when it enters the map on the `WORLD` layer (resource spawns), a `Building` when it's constructed (placed buildings only turn `WORLD` on then), and both call `remove_obstruction` when they leave the map.
- **The footprint:** the building's collision shape turned into a ground-plane outline (the convex hull of its points), as a **projected obstruction** from 2 m below to 2 m above it (`carve_height_margin`). It's read when the change is applied, not when the building enters the tree, because its collision shape isn't in the tree yet then.
- The obstruction is **not** a carve: the bake widens it by the agent radius (changed 2026-09-30; with `carve = true` paths ran 0.02 m from the mine and gatherers got stuck against it).
- **The footprint grows by 0.5 m first** (`footprint_margin`, Phase 4 scope 8, decided 2026-10-13). The agent radius alone didn't keep a unit's width: Recast rasterizes into 0.5 m cells, erodes by one cell and simplifies the outline by up to `edge_max_error` (1.3 cells, 0.65 m), so paths around mines and piles passed a median 0.19 m from the footprint, and Full units walking a little beside their path hit corners and stalled. Measured (`--test-clearance`, 1,440 paths around every mine and pile, each one's distance to the nearest footprint):

  | | Polygons | Median clearance | Under 0.5 m | Under 0.25 m |
  |---|---|---|---|---|
  | No margin | 48,589 | 0.19 m | 1,346 | 902 |
  | `edge_max_error` 0.6 cells | 60,112 | 0.46 m | 757 | 209 |
  | `edge_max_error` 0.3 cells | 65,940 | 0.35 m | 1,254 | 227 |
  | Margin 0.25 m | 48,566 | 0.48 m | 750 | 287 |
  | **Margin 0.5 m** | 48,534 | **0.79 m** | 77 | 28 |

  An agent radius of 0.75 m erodes 2 cells, more than the tile border, and left no edge connections between tiles. **The cost:** two buildings need about 2 m between them for a unit to walk through (about 1 m before).
- **Changes are applied once per frame** (`_flush`, deferred): a fresh `NavigationMeshSourceGeometryData3D` is built from the kept terrain arrays (shared copy-on-write, so it costs no copy) plus every obstruction, and each tile a change touches (padded by the agent radius) re-bakes once. Obstructions added before `build` go into the first bake.

### Baking

- Tiles bake off-thread (`bake_from_source_geometry_data_async`) from the source current when the bake starts; a bake still running keeps the source it started with.
- **Each bake writes a `NavigationMesh` of its own** (a copy of the template with the tile's filter box), and the finished mesh becomes the region's. **Only a tile's latest bake is applied:** `_baking` holds each tile's latest bake number, and an older bake finishing later is dropped. `is_baking()` says whether any tile is baking.
- Before Phase 4 scope 2 a tile asked to bake while it was baking queued one re-bake of the same mesh. That avoided Godot's "already baking" errors (30 mines built at once once gave 42 and none were carved). But re-baking the mesh a region already had, while the map was still merging it, lost the newer bake: the stress test's mines and piles, added during the first bake, were never carved.
- **The bake's callback is a bound method (`_on_tile_baked.bind(...)`), not a lambda** (fixed 2026-10-12). With a lambda, quitting while a tile was baking crashed the engine (signal 11): every `--test-work` and `--test-control` run, which remove a newly built mine just before the harness quits, and 1 of 2 runs quitting with 60 bakes in flight. The crash needed the bake to be in flight at quit: removing the mine 2 ticks before quitting, freeing it without a re-bake, or a single bake started earlier in the frame didn't crash. With the bound method, 0 of 5 crash runs crashed.
- The navigation map merges finished tiles **asynchronously**: right after a bake, path queries can come back empty until the map's iteration id changes (~0.9 s at startup with the stress test's 180 obstructions). Code that queries right after a re-bake must allow for that ([Pathing](pathing.md) does).

### Queries (Phase 4 scope 3)

- `regions_between(from, to)`: the tile RIDs in the box around the two points, grown by `query_pad` (48 m) and the agent radius. A path query searches only those ([Pathing](pathing.md#path-queries)). `regions_around(pos)`: pos's tile and the 8 around it. Both copy a row of RIDs at a time (`_rids.slice`), so a cross-map request costs the main thread 10.5 µs.
- `closest_point(pos)`: the closest navmesh point on pos's tile and the 8 around it (`closest_on`, which only calls `region_get_closest_point`: ~6 µs for all 9 against ~1 ms for the map's). Path queries call the static `closest_on` on a worker thread with the RIDs their request took on the main thread. On 680 test points it matched the map's but for one, 4.3 m further, whose closest navmesh was more than a tile away.
- `nav_map` is the navigation map's RID, read once in `build`.
- **Pad 48 m, measured** (`--test-paths`, 1,000 gatherer legs and 50–30 longer ones against an unlimited whole-map query): every gatherer, 100 m and 300 m path came out the same from 8 m up, but at 8 m long legs came out up to 13 m (800 m) and 21 m (across the map) longer. At 48 m, within 2.3 m. It costs 0.09 against 0.08 ms for a gatherer leg.

### Change numbers (Phase 4 scope 7)

- `changes` counts the map's merges of re-baked tiles. A tile whose new mesh is applied goes into `_merging`; at each `map_changed`, `_count_change` gives the tiles there the next number and logs them (`_log_tiles`, `_log_changes`), so paths and routes re-path only if a change overlaps them ([Pathing](pathing.md#re-pathing-after-a-re-bake-phase-4-scope-7)).
- **A tile counts in the next two map changes** (`MERGES`): one applied while the map was building only reaches the build after, and Godot then builds again by itself. A tile already merged the first time gets one needless re-path of the paths over it.
- More than 16 tiles in one change (`TILES_PER_CHANGE`; the start-up bakes) are logged as the box around them; the start-up seam rebuild (`_join`) as the whole map.
- `changed_since(tiles, change)` reads the log backwards from the newest change. The log keeps up to 512 rectangles (`LOG_SIZE`), then drops the older half; a number older than what's kept counts as changed.
- `tiles_under(path)`: the tiles under a path's box, padded by the agent radius.

### Seams joined after start-up (found 2026-10-11, fixed 2026-10-12)

- Tiles don't share vertices along their seams, so the map joins them only by **edge connections**: every free edge (an edge with one polygon) within 1.5 m of one in another tile. Turning edge connections off leaves no path across any seam.
- **Found in scope 3:** on the stress map, the map could settle after start-up on 26,400–27,320 edge connections (17,060–17,180 free edges), different every run, where any later rebuild of the same tiles gives 27,426 (17,757). Polygons and carving were the same, and the map didn't build again until something re-baked. In those runs scoped searches across the map all ended short, and whole-map paths took detours up to 400 m. Every measurement before 2026-10-11 ran on such a map.
- **Cause not found.** It isn't Godot's async region syncs (stale with them off), the map settings set in `build` (stale with the margin set in project settings), tiles arriving while the map builds (stale when bakes and builds took turns, and when every tile joined the map in one frame), or bakes overlapping builds. Only a map build on the main thread (`map_use_async_iterations` off) avoided it, and that froze each re-bake's frame for 820 ms. `map_0` settles joined every time (27,034), so it may need the stress test's 30 mines going in during the first bakes.
- **Fix:** after the start-up bakes, once the map hasn't changed for 0.5 s (`JOIN_QUIET`), `NavGrid` re-applies one tile's mesh, which makes the map build once more. 14 of 14 start-ups then settled on 27,426, fully joined 1.9–3.0 s after load (stale at ~1 s before). `map_0` too.
- **Re-bakes in play were never affected:** 0 of 16 rounds stale, including re-bakes landing while the map was still building and six in quick succession (Godot builds again by itself when tiles change mid-build), on the code before and after the fix. Worst frame 17.4–21.2 ms; the 230–915 ms "frames" first reported were the test counting its own waits as one frame.
- **A map build takes ~0.8 s:** Godot checks every free edge against every other (~17,800², `_build_step_edge_connection_margin_connections`). It runs on a worker thread, so it doesn't cost frames, but it's why a re-bake reaches the map ~1 s later, or ~2 s when it lands mid-build.

## Open questions

- [x] Tile size: larger tiles make every path query 3–4× cheaper but make building re-bakes bigger (see below). **48 m kept** (decided 2026-10-11): a query that searches only its leg's tiles (`included_regions`) is 20× cheaper at this size, 1.37 → 0.07 ms for a 25 m leg ([navigation](../gameplay/navigation.md#what-shaped-the-design)).
- [x] Re-pathing only the units whose route crosses a re-baked tile (every walking unit re-pathed on its next think after any map change). **Decided 2026-10-11:** each re-baked tile gets a change number once the map has merged it, and only paths and routes overlapping it re-path. **Built in Phase 4 scope 7** (above).
- [x] Whether A* (or flow fields) runs on these tiles, a separate grid, or the navmesh polygons. **The navmesh polygons on these tiles** (decided 2026-10-11); no flow fields in Phase 4.
- [x] How to get a joined map at start-up and after re-bakes close together (above). **Decided 2026-10-11:** after any map build that tiles changed during (always at start-up, and in play when re-bakes land mid-build), `NavGrid` asks for one more build: one extra ~0.8 s background build in those cases, no frame cost. **Built 2026-10-12 for start-up only:** the test of re-bakes landing mid-build showed Godot already builds again in play and every round came out joined, so only start-up needs the extra build.

## Performance considerations

Path query cost by tile size (Phase 0, 500 real gatherer legs of ~25 m, editor debug build):

| Tile size | Tiles | Polygons | Closest point | 25 m path |
|---|---|---|---|---|
| **48 m (current)** | 1,764 | 47,000 | 0.95 ms | 1.30 ms |
| 96 m | 441 | 18,500 | 0.33 ms | 0.40 ms |
| 192 m | 121 | 12,400 | 0.23 ms | 0.30 ms |
| 2,000 m (whole map) | 2 | 19,500 | 0.35 ms | 0.46 ms |

- Most of a query is snapping its ends onto the mesh, which grows with the whole map's polygon count. Sharing routes ([RouteCache](pathing.md#shared-routes)) matters more than faster queries.
- Baking the whole map as one tile took 15.6 s. Constructing 30 mines costs ~0.3–0.4 ms on the main thread; applying the changes at the end of the frame (a fresh source with 180 obstructions) 0.08–0.10 ms; the bakes are async.

## Implementation notes

- `world/maps/nav_grid.gd` (`build`, `add_obstruction`, `remove_obstruction`, `is_baking`, `regions_between`, `regions_around`, `closest_point`, `closest_on`, `tiles_under`, `changed_since`; `_on_map_changed` and `_join` for the extra build after start-up, `_count_change` for change numbers), `world/maps/nav_tile_template.tres`, `world/maps/map.gd` (calls `build`), `world/interactable.gd` (adds and removes its obstruction), `world/buildings/building.gd` (adds it once built).
- Harness: `--nav-tile-size=M`, `--nav-footprint-margin=M`, `--nav-edge-error=X`, `--nav-agent-radius=M`, `--test-clearance` (paths around every mine and pile against their footprints), `--test-paths` (query costs, and `PathQuery` per pad), `--test-carve` (whether site 0's mine and piles are carved after start-up, the source rebuild, and edge counts across rebuilds), `--test-nav-sync` (start-up and re-bakes spaced out, mid-build, in succession and in a batch, against a forced rebuild), `benchmarks/map0_carve_check.gd` (the same for `map_0`'s piles and seams, run with `-s`). The "navigation map ready" line prints when the map last changed and its edge connections (27,426 when the stress map is joined); the harness waits until the map has been quiet for 1.5 s, longer than a build.

## Related

- [Pathing](pathing.md)
- [Navigation](../gameplay/navigation.md)
- [Performance](performance.md)
