# Navigation

**Status:** Done for Phase 4 (2026-10-13); work spots built in Phase 5 scope 4 (2026-10-23)
**Roadmap phase:** 4

## Summary

Units path on Godot's navmesh with native A*. Each query searches only the tiles around its leg and runs in a batch on worker threads, so even a 500-unit order has its paths within a tick or two. Every building that unit bodies collide with is an obstruction in the navmesh, big orders are handed out over a few ticks, and a re-bake only re-paths what it touched.

## Design

### Pathfinding (decided 2026-10-11)

- **Navmesh and native A\*** (`NavigationServer3D`) on the existing [`NavGrid`](../technical/nav-grid.md) tiles. No grid A* (`AStarGrid2D`) and no flow fields in Phase 4: an RTS move order gives every unit its own formation spot, so a flow field would only help many units heading for one target (attack orders, revisited in [Phase 7](combat.md)).
- **48 m tiles are kept** (decided 2026-10-11). Bigger tiles were only ever about query cost, and scoped queries cut it 20× instead of 3–4×, while re-bakes stay small.
- **Scoped queries:** a query searches only the tiles in the box around its start and end, plus a pad, with no limit on how many polygons it searches. If its path ends away from the target (a detour outside the box), it falls back to the whole map.
- **On worker threads:** path requests made during a tick go out together as one `WorkerThreadPool` group task (4 threads, measured), and the paths are handed back on the main thread the next tick. This replaces the scheduler's deferred budget for path queries. One-off orders and shared routes both go through it.

### Obstructions (decided 2026-10-11)

- **The navmesh is baked from the terrain alone** (the `TERRAIN` layer). Every building on the map that unit bodies collide with (on `WORLD`) is added as an obstruction while it's there, widened by the agent radius: resource spawns from when they enter the map, placed buildings from when they're constructed.
- Footprints go into the bake 0.5 m bigger than the collision shape (decided 2026-10-13, scope 8): the agent radius alone left paths a median 0.19 m from walls.
- An obstruction leaves with its building, and its tiles re-bake. Changes are gathered and applied once per frame, so many piles added at once re-bake each tile once.
- Found by the census: piles collide with unit bodies but were never obstructions (unless placed under the terrain node, where they were parsed as terrain), so paths ran through them and Full units stuck against them.

### Big orders (decided 2026-10-11)

- An order to many units is handed out over a few ticks under a time budget instead of all in one frame; each unit starts as soon as its own order lands. 500 units cost an 11.8 ms order call (23.3 ms frame) before. Built in scope 6 for move orders and building right-clicks: a new order without Shift drops the unit's orders still waiting.

### Re-pathing after a re-bake (decided 2026-10-11)

- Only paths and shared routes whose ground area overlaps a re-baked tile are re-queried, once the map has merged the new tile ([rule 9](../technical/performance.md#the-rules)). Built in scope 7; before it, any re-bake anywhere re-queried every walking unit and dropped every route on the map.

### Work spots (decided 2026-10-11; moved to Phase 5 the same day; built 2026-10-23)

**Built with [Phase 5](buildings-and-construction.md)'s builders,** not in Phase 4 (decided after the census): the funnel costs gatherers 4.2% of throughput, not the ~15% measured in Phase 1, and what's left is units overlapping at the arrival point, which builders crowding a site for its whole build time feel most. The design stands:

- Each building has **work spots** around it: points on its reach outline (its area box grown by a unit's reach), 1.2 m apart (two capsule radii plus the separation gap). They're found once the building is constructed and checked against the navmesh, and spots that are blocked or off the mesh are dropped. A re-bake that touches the building checks them again.
- **Claiming:** a unit pathing to a building claims a spot when its leg starts and releases it when its command ends. A crowded building can have more than one claim on a spot: a unit takes the spot that's cheapest by distance from where it starts plus a penalty for each claim already on it, so units only walk around to the far side when the near side is busy.
- **Routes:** one shared route per (from node, to node, spot). A leg to a spot ends at the spot, not where the unit's reach first touches the building, so units headed for the far side walk around to it.
- **Who uses them:** gatherers, player interact orders (a group right-clicking a building spreads around it), builders (`BuildCommand`, Phase 5 scope 5) and, in scope 6, haulers. A unit already in reach doesn't path, so it claims nothing (third-person `E`).
- Units on coarse trips hold no claim; they claim again when they're promoted.
- With the mine's 11 × 11 m area and a 1.5 m reach that's ~44 spots, and ~19 around a 4 × 3 m stone pile.
- **As built (Phase 5 scope 4, 2026-10-23):**
  - Spots sit **1.2 m outside the area box** (`Interactable.SPOT_REACH`), not at the full 1.5 m reach: a leg to a spot ends within 0.25 m of it, so the unit arrives inside its reach. That's 43 around the mine and 23 around a pile (its area box is 6 × 4.5 m).
  - **The outline is found once** (the area doesn't move), the first time a unit claims a spot there. **Whether each spot is on the navmesh is checked then and again after a re-bake under the spots,** lazily, on the next claim (`NavGrid.changed_since`), so spot indices never change and claims stay valid. A spot is closed if the navmesh is more than 0.5 m from it or snapping moved it out of reach.
  - **The penalty is 2.4 m per claim** (`CLAIM_COST`, two spots' walk): 40 units sent from one side to build a mine take 20 of its 43 spots, at most 3 claims on one, and separation spreads the pairs.
  - **Claims belong to `InteractCommand`:** taken in `enter` when the unit has to walk (not when it's already in reach, so third-person `E` claims nothing), given back in `exit`. A gatherer's two commands claim on every trip; a coarse trip (`TripCommand`, or a hauler's `HaulTripCommand`) holds none.
  - **A unit whose spot leg ends out of reach** (a spot on a navmesh island) drops the spot and walks to the building by reach, as before.
  - **Routes per spot:** `RouteCache.key(from, to, spot)`. With ~40 spots a mine there are ~6,100 shared routes on the stress map instead of ~692, so **a key's routes are now checked against re-bakes when the key is read**, not swept all at once: the old sweep over 6,065 routes cost a 48.5 ms frame when a mine's re-bake merged. A building's routes go when it leaves the map (`RouteCache.forget`).
  - `InteractCommand.work_spots` (static, default on) turns them off for comparison (`--no-spots` in the harness).

### Unit sizes (decided 2026-10-11)

- One navmesh, baked for a 0.5 m radius, until a type bigger than that is designed (none exists in the game; the [chief](chief.md) and livestock may be). Until then a bigger type can clip building corners.

### Not in Phase 4

- Flow fields (Phase 7's attack orders), and formation paths that only the leader queries ([Phase 8](formations.md)).
- Work spots (Phase 5, above; built in Phase 5 scope 4).
- Shift-queued legs still keep only their position, not their route or target building.

## Phase 4

### What shaped the design

**Measured 2026-10-11** (`--test-nav-spike`, `benchmarks/nav_spike_test.gd`; stress map, 48 m tiles, 1,764 tiles, 47,279 polygons; two runs):

| Leg | Whole map (today) | Only the leg's tiles |
|---|---|---|
| 25 m gatherer leg (500) | 1.37 ms | **0.07 ms** (2.5 tiles) |
| 100 m (50) | 1.4–1.9 ms | 0.08–0.11 ms |
| 300 m (50) | 1.6–1.9 ms | 0.16–0.18 ms |
| 800 m (50) | 2.2–2.6 ms | 0.9–1.1 ms |
| Across the map, ~900 m (30) | 2.2–2.5 ms | 0.9–1.1 ms |
| Closest point | 1.0 ms | 1.1 µs (one tile) |

- **Most of a query is snapping its ends onto the mesh, which scans every polygon on the map.** `included_regions` (the tiles in the leg's box) removes that cost. Paths come out the same: 0 of 500 gatherer legs differ, and only 0–2 of 50 longer legs differ in length.
- **A scoped search can miss a detour:** with an 8 m pad, 1 of 50 300 m legs ended short. A 48 m pad cost about the same (0.07 / 0.18 / 1.1 ms) and missed none at 800 m or across the map, but one missed at 300 m too, so the whole-map fallback is needed whatever the pad.
- **The default search limit cuts long orders short:** at 4,096 polygons per search (`map_get_path`'s default), 6 of 50 800 m orders and 2 of 30 cross-map orders gave a worse path than an unlimited search. Searching without a limit costs the same.
- **Worker threads:** 500 scoped gatherer legs take 35 ms on the main thread and 9.6 ms spread over 4 `WorkerThreadPool` tasks, with identical paths. 8 or 16 tasks are no faster.
- `query_path`'s callback runs before it returns, on the main thread, so Godot 4.6.1 has no built-in async path queries.
- Leaving out the path metadata, `query_path` costs the same as `map_get_path`.

**Found reading the code (2026-10-11):**

- **500 units ordered at once get their paths over ~8 s.** Each query (~1.4 ms) uses up the scheduler's 1 ms deferred budget on its own, so one runs per tick, and units walk straight at their spot until theirs comes in.
- **Any re-bake re-queries everything.** A tile re-bake anywhere changes the map's iteration id: every walking unit (and every jumping Dormant one) re-queries within 1 s (`FALLBACK_THINK`), and `RouteCache` drops every shared route on the map. That's hundreds of 1.4 ms queries at one per tick, with route queries waiting behind them, so gatherers at every site walk straight legs for seconds. Phase 5 will construct buildings all the time.
- **Move legs stop up to 1 m short of their spot:** the last path point counts as reached within `WAYPOINT_REACHED` (1 m), like any other point.
- **Every RTS order click costs ~1 ms:** `RTSController` snaps the clicked point with a whole-map `map_get_closest_point` (`rts_controller.gd:290`).
- Already known: shared routes funnel to one point at a building (~15% of throughput on the open sites), Dormant units and coarse trips have to keep matching Full trips, and paths keep a 0.5 m radius whatever the type.

### Decisions (2026-10-11)

- **Navmesh with native A\*, scoped to each leg's tiles,** with a whole-map fallback and no polygon limit. 48 m tiles kept. No flow fields or grid A* in Phase 4.
- **Path queries on worker threads:** one batch per tick, paths back the next tick, replacing the deferred budget. So every unit has its path within 1–2 ticks and nobody walks straight while waiting.
- **Re-bakes re-path only the paths and routes that overlap the re-baked tiles.**
- **One navmesh radius (0.5 m)** until a bigger type is designed.
- Claimed work spots around buildings, one shared route per spot (chosen over spreading arrival points by a fixed slot along the building's outline, which needed no state). **Moved to Phase 5 after the census** (below).

**After the census (2026-10-11):**

- **Every building unit bodies collide with is a navmesh obstruction,** piles included, and leaves the navmesh with its building. Chosen over taking piles off the layer bodies collide with, which would have had units clip through them.
- **Big orders are handed out over ticks** under a time budget. Chosen over making each unit's order cheaper (~17 µs), which wasn't sure to get 500 under 16.6 ms.
- **Work spots move to Phase 5:** the funnel costs Full gatherers 4.2% of throughput, not ~15%.

### Done when

- **Crossing the map:** a mixed group of 50 (two types with different speeds) crosses the map (~900 m), around a row of buildings and through a working site. All arrive, at Full and at Reduced, none goes 2 s without progress, there's no jitter (heading reversals while walking, or units still moving 1 s after arriving with nobody passing them), and each stops within 0.5 m of its spot (or at the nearest reachable point).
- **500 units ordered at once** while 3,000 gather on `crowd500`: no frame over 16.6 ms, every unit has its order and its path within 0.2 s, and none walks straight.
- **A building constructed at a busy site** re-paths only the paths crossing its tiles: no frame over 16.6 ms and no straight legs at other sites.
- **Gatherers don't get worse:** Full gatherers within 5% of Dormant ones on the same routes (4.2% in the census, 4.9% once mines and piles were really carved in scope 2), and Full and Dormant trips still match within 1%.
- **Frame-time margin:** 3,000 gathering units still meet the dev-machine margin on `crowd500` and `third`.

### Build order

Each scope is one commit, measured or checked before the next. The harness is updated alongside each.

1. *(built 2026-10-11)* **Failure census** (harness only). Four tests on today's code, 3,000 gathering units unless stated:
   - **`--test-cross`** (`--cross-level=full|reduced` runs one case): 50 units, every other one a 7 m/s copy of the 10 m/s capsule, cross 996 m between the two farthest sites. On the way they pass a wall of 9 mines (50 m), 180 m from the line's middle so it stays 80 m from every site, and the sites they pass through; their spots are 20 m short of the far site's mine, among its gatherers. Empty camera, the group pinned Full or Reduced.

     | | Full | Reduced |
     |---|---|---|
     | Arrived | **47 of 50** (3 never; one stalled 177 s) | 50 of 50 |
     | Went 2 s without progress | **5–6** | 0 |
     | Arrival, 10 / 7 m/s | mean 95.5 / 136.1 s | 94.6 / 135.0 s |
     | Heading reversals while walking | 0 | 0 |
     | Off their spot | median 0.87–0.89 m (max 111 m: stuck) | median 0.90, max 1.48 m |
     | Moving > 1 s after arriving | 21–25 units, 10.5–11.9 unit-s | 14 units, 6.4 unit-s |
     | Paths in after | ≤ 0.92 s (walked straight ≤ 8.8 m) | ≤ 0.83 s |
     | Frames | 2.08 / 6.79–6.90 / 18.0–20.4 ms | 3.40 / 11.9 / 19.8 ms |

     - **Every stall is a Full unit pressed against a stone pile.** The paths of the first 5 units each run through 2 piles' collision boxes. Piles are on `WORLD` (the scenes' default layer 1), so bodies collide with them, but only placed and constructed buildings are baked into the navmesh. `map_0`'s piles sit under its terrain node, so they're parsed as terrain instead (and would never leave). Reduced units, with no body, walk through them.
     - **Units stop ~0.9 m short of their spot:** the last point counts as reached within 1 m.
     - The units still moving after arriving stand among the far site's gatherers, so they're probably stepping aside for them; not confirmed (scope 8 checks it away from a site).
     - 6–30 frames over 16.6 ms out of 41,000–125,000, not looked into (the results matrix checks frames).
   - **`--test-order500`:** the far ring leaves only 346 units acting on `crowd500`, so the test takes the 500 owned units nearest the view's centre (376 Reduced, 124 Dormant), selects them, and 10 frames later orders them 100 m away (a 40 m drag).
     - **The order call takes 11.8 ms:** the preview 2.1 ms, `clear_pathing` 1.2 ms, and `stop_order` 8.5 ms (~17 µs a unit: ending its job, settling coarse trips, starting the leg).
     - **The order frame is 23.3 ms,** then 2.3 / 1.5 / 1.7 / 8.9 ms (30.1 ms with the selection in the same frame).
     - **Paths come in after** a mean of 4.18 s, p90 7.52 s, **the last after 8.33 s**: one ~1.4 ms query per tick, with a backlog of 500.
     - **Units walk straight** a mean of 41.6 m, max 83.5 m of the 100 m. All arrive after 20.7 s.
   - **`--test-rebake`:** a mine constructed 45 m from site 0's mine, between two piles, with `crowd500`.
     - The map merges it 0.98 s later, and **shared routes go 481 → 0 (the whole map)**.
     - In the 8 s after: 104 path queries (3 in the 5 s before) and 85 legs walked straight. Units waiting for a path peak at 51 within 100 m and **52 elsewhere** (41.6 and 35.4 unit-s). The backlog of 64 drains in 1.5 s.
     - Stone per game s unchanged (10,130 → 10,196, almost all from coarse trips); worst frame 14.9 ms.
   - **`--test-funnel`:** site 0's 100 gatherers alone, 20 game s each.
     - Full 332.8, Reduced 338.8 and Dormant 347.3 stone per game s, so **Full −4.2% and Reduced −2.4%** against Dormant (the same routes with nobody in the way).
     - At once, 0.6 units on average (max 3) stand at the mine and 1.3 (max 4) at a pile. **The nearest other unit standing at the same building is a median 0.52 m away** (Full; 0.68 m Reduced), 95% (90%) of them within 1.2 m: they half overlap.
   - Also: the map logs 4 navmesh edge-merge warnings at load ("2 edge errors" per sync).
   - Decided from it (2026-10-11): piles become navmesh obstructions (scope 2), big orders are handed out over ticks (scope 6), and work spots move to Phase 5.
   - Files: `benchmarks/` only (`cross_test.gd`, `order500_test.gd`, `rebake_test.gd`, `funnel_test.gd`, `nav_watch.gd`).
2. *(built 2026-10-11)* **Every building unit bodies collide with is an obstruction.**
   - **Terrain only:** the navmesh is parsed from the `TERRAIN` layer alone (`geometry_collision_mask` 16 in `nav_tile_template.tres`), so a building is never parsed as terrain. `map_0`'s two piles sat under its terrain node and were.
   - **Per building:** `NavGrid` keeps each building's obstruction (`add_obstruction` / `remove_obstruction`; `carve_building`, the unused `rebuild` and `Map._on_building_constructed` are gone).
     - A `Building` under the map adds itself when it enters the map solid to units (on `WORLD`: resource spawns; placed buildings only turn `WORLD` on when constructed) and when it's constructed. It removes itself when it leaves the map.
     - Footprints are read when the changes are applied, because a building's collision shape isn't in the tree yet when the building enters it.
   - **Once per frame:** changes are applied at the end of the frame. A fresh geometry source is built (the terrain arrays are shared copy-on-write, so a tile still baking on a worker thread keeps the source it started with), and each touched tile re-bakes once. Obstructions added before the first bake go in with it. Rebuilding the source with 180 obstructions: 0.08–0.10 ms.
   - **Found and fixed: obstructions added while a tile was baking were lost.**
     - At startup the stress test's 30 mines and 150 piles go in while all 1,764 tiles are still in their first bake. The old per-tile queue then re-baked the same `NavigationMesh` the map was still merging, and the newer bake never reached the map.
     - So **since the per-tile queue (Phase 1), none of the stress test's mines were carved at startup** (their centres 0.00 m from the navmesh, `--test-carve`). Every gatherer measurement since walked through the mine's footprint until its reach touched. In the game it would hit two buildings constructed in quick succession in one tile.
     - Now each bake writes a mesh of its own, and only a tile's latest bake is applied (`_baking` holds its bake number). `NavGrid.is_baking()` replaces asking the server about each region's mesh.
     - Mine centres are now 3.28 m from the navmesh and pile centres 1.6–2.0 m, at startup and in `map_0` (`benchmarks/map0_carve_check.gd`).
   - Results:
     - **Crossing, Full:** **50 of 50 arrive** (47 before), and no checked path crosses a collision box. 3 units still stall 2–7.5 s at one mine's corner (corner-cutting, scope 8). Frames 1.82–1.83 / 4.18–4.26 / 15.3–15.6 ms, none over 16.6 ms (18–20 ms before).
     - **Gatherers** (`--test-funnel`) now walk around real obstructions. Dormant trips are 191.4 ticks against 180.4 on the old code (back to back), so trips are ~6% longer and stone per game s is 5–6% lower. Full against Dormant: −4.9% (−4.2 to −5.4% before, run to run). `--test-units` passes.
     - **`--test-rebake`:** unchanged in kind (466 → 1 shared routes, scope 7); frames worst 10.3 ms.
     - The navmesh is ready 0.9–1.0 s after start (0.8 s).
   - Files: `nav_grid.gd`, `nav_tile_template.tres`, `building.gd`, `map.gd`.
3. *(built 2026-10-11)* **Scoped path queries.**
   - `NavGrid.regions_between(from, to)` returns the tiles in the leg's box, grown by a 48 m pad.
   - `PathQuery.find` searches them with no polygon limit. If the path ends more than 1 m further from the target than the target's closest point, it searches the whole map instead. The closest point is `NavGrid.closest_point`, over the target's tile and the 8 around it (pulled forward from scope 4, ~6 µs). A target inside an obstruction near a seam can be closest on the next tile.
   - `PathFinder` and `RouteCache` use it instead of `map_get_path`, still on the deferred budget.
   - **The pad** (`--test-paths`, against an unlimited whole-map query):

     | Legs | Whole map | Pad 8 m | **Pad 48 m** |
     |---|---|---|---|
     | Gatherer, ~25 m (1,000) | 1.36–1.40 ms | 0.08 ms, all the same | **0.09–0.10 ms**, all the same |
     | 100 m (50) | 1.40–1.49 ms | 0.09 ms, all the same | 0.10–0.11 ms, all the same |
     | 300 m (50) | 1.57–1.67 ms | 0.21–0.23 ms, 4 up to 37 m shorter | 0.24–0.27 ms, all the same |
     | 800 m (50) | 2.28–2.50 ms | 1.07–1.14 ms, 2 up to 13 m longer | 1.10–1.24 ms, 1 2.3 m longer |
     | Across the map (30) | 2.26–2.34 ms | 0.94–1.04 ms, 3 up to 21 m longer | 1.11–1.18 ms, none longer |

     One 300 m leg falls back to the whole map whatever the pad. Paths differ both ways because Godot's A* isn't exact on path length.
   - **500 units ordered at once** (`--test-order500`): paths in after a mean of 0.75 s, the last after **1.6 s** (4.18 and 8.33 s before). Units walk straight a mean of 4.8 m, max 14.4 m (41.6 and 83.5 m). The order frame is unchanged (21.7 ms, scope 6).
   - **Start-up, 1,000 units, first 15 s** (empty camera): 5% of legs walked straight (33% on the committed code, back to back), 1.33 path queries per step (0.44), scheduler 0.83 ms per step (1.49), frames 1.85 / 4.81 / 6.68 ms (1.98 / 6.07 / 8.72).
   - `--test-units` passes.
   - **Found: the map could settle after start-up with tile seams unjoined** ([fixed 2026-10-12](../technical/nav-grid.md#seams-joined-after-start-up-found-2026-10-11-fixed-2026-10-12)). Half the first `--test-paths` runs gave nonsense: whole-map paths with 400 m detours, and every scoped cross-map search ending short. That's 600–800 missing edge connections between tiles, different every run, that any later rebuild of the map puts back. Every measurement before this one ran on such a map.
   - Files: `nav_grid.gd`, `path_finder.gd`, `route_cache.gd`, new `units/components/path_query.gd`.
4. *(built 2026-10-12)* **The order click snaps on its own tile.** `rts_controller.gd` uses `NavGrid.closest_point(pos)` (built in scope 3) instead of the whole map's: ~6 µs against ~1 ms. On 680 test points (`--test-paths`) it gave the same point but for one, 4.3 m further, whose nearest navmesh was more than a tile away. `--test-orders` passes. Files: `rts_controller.gd`.
5. *(built 2026-10-12)* **Path queries on worker threads.**
   - `PathQuery.request(from, to, on_done)` builds the query on the main thread: the tiles it searches, the 9 tiles around the target (for the fallback check), and the map's iteration. A request costs the main thread 6 µs for a gatherer leg and 10.5 µs across the map (`NavGrid` copies whole rows of tile RIDs instead of looping over tiles).
   - **Once per tick**, at the end of the scheduler's tick, `PathQuery.flush()` hands back the last batch's paths if it has finished (it never waits for it), then sends out the requests made since as one `WorkerThreadPool` group task. The task only calls `NavigationServer3D` and touches the query objects, never a node (the fallback's closest point is `NavGrid.closest_on`, static).
   - **One thread per 128 queries, up to 4.** Every thread running queries slows the main thread in this build: spawning 1,000 units cost 87 µs a spawn alone, 108–119 µs alongside 1 thread, 121–138 µs alongside 2 and 196–227 µs alongside 4, so spawns took twice as long at start-up. Probably shared engine locks; not looked into further.
   - `PathFinder` keeps the query it's waiting for and drops one from an earlier leg. A path queried on an older map keeps that map's iteration, so the next think re-paths. `RouteCache` doesn't keep a route queried on an older map, and its units query their own.
   - The deferred budget no longer runs path queries (`Scheduler.defer` stays, unused by the game). The scheduler waits for the batch in flight when it leaves the tree (quitting).
   - **500 units ordered at once** (`--test-order500`): every path in after **0.03–0.05 s** (1.6 s after scope 3, 8.3 s before Phase 4), walking at most 0.3–0.7 m straight first. 1 thread: 0.10 s; 2: 0.07 s; 4: 0.05 s. The order call grew to 16.9–17.8 ms (stop_order 13.7–14.7 ms, against 8.5–9.0 ms), since each unit's request is built at once (scope 6).
   - **Start-up, 1,000 units, first 15 s:** 0% of legs walked straight (4%), scheduler 0.66 ms per step (0.79–0.85), frames 1.86 / 4.19 / 5.4–5.6 ms (1.83–1.86 / 4.69–4.84 / 5.7–6.7), 2,384–2,397 stone per game s (2,460–2,466: spawns cost ~20 µs more for the request, so the last unit spawns a little later). **Steady state, 3,000 units:** 9,964–9,991 stone per game s (9,915–9,933), scheduler 0.51–0.60 ms.
   - **Re-bake** (`--test-rebake`): in the 8 s after the merge 4–21 legs walked straight (85 in the census), units waiting for a path peak at 2–4 within 100 m and 3–4 elsewhere (51 and 52), the queue drains in 0.1 s.
   - `--test-units`, `--test-orders`, `--test-detail` (Full −4.9% against Dormant), `--test-events` pass; `--test-paths` gives the same paths.
   - Files: `path_query.gd`, `path_finder.gd`, `route_cache.gd`, `scheduler.gd`, `nav_grid.gd`.
6. *(built 2026-10-12)* **Big orders handed out over ticks.**
   - `RTSOrder.stop_order` and `set_target_building` queue each unit's order through `Scheduler.defer` instead of giving it at once. Orders land in the deferred budget, at least one per tick, just before the tick's path batch goes out, so a landed order's path request goes out the same tick. Each unit carries on with what it was doing until its order lands. Nothing else has used the deferred budget since scope 5, so it went from 1 to 2 ms.
   - **A landing does what the order used to do at once.** A move ends the unit's leg (without Shift), its job and its commands, and gives it the `MoveCommand`. A right-click on a building ends the leg and the commands without Shift (and the job, at an unbuilt building), then calls `assign_worker`. The controller no longer ends the selection's legs when the button is released.
   - **Changed from the plan: building right-clicks are queued too.** 500 units right-clicking a mine cost a 15.1 ms call in a 27.6 ms frame, and a Shift right-click given while a move is still queued has to land after it.
   - **Dropping queued orders:** each unit has an `order_serial`. An order without Shift bumps it, so the unit's orders still queued don't land; Shift orders leave it, so they land in turn. `Unit.reset` bumps it too, so an order for a unit released before it lands never lands on the unit the pool hands out next. A freed unit is skipped.
   - **500 units ordered at once** (`--test-order500`, crowd500, 3,000 gathering):

     | | Before | Deferred budget 1 ms | **2 ms** |
     |---|---|---|---|
     | Order call | 16.2 ms (preview 1.9, `clear_pathing` 1.1, `stop_order` 13.2) | 2.8 ms (preview 2.0, `stop_order` 0.8) | **2.7 ms** (preview 2.0, `stop_order` 0.8) |
     | Order frame | 25.6 ms | 5.8 ms | **5.6 ms** |
     | Last order landed | at once | 0.28 s | **0.13 s** |
     | Last path in | 0.05 s | 0.30 s | **0.15 s** |
     | Walked straight from where the order landed | max 0.7 m | max 0.2 m | max 0.2 m |
     | Frames over 16.6 ms (23 s) | 1 | 0 | **0** (worst 10.1 ms) |
     | Right-clicking a mine: call / frame | 15.1 / 27.6 ms | 0.6 / 2.3 ms | **0.6 / 2.1 ms** |
     | All 500 on the mine's job | at once | 0.32 s | **0.17 s** |

     The preview (start_order) is built on the right-click's press, a frame of its own in play; the test builds it in the same call. A landing costs ~30 µs.
   - `--test-orders` checks an order still queued for a released unit doesn't land (it did without the `reset` bump, and Godot errored reading the unit's position out of the tree). Its other checks pass, now waiting a tick for orders to land.
   - Files: `rts_order.gd`, `unit.gd`, `rts_controller.gd`, `scheduler.gd`.
7. *(built 2026-10-13)* **Re-path only what a re-bake touched.**
   - **Change numbers:** when the map changes (`NavigationServer3D.map_changed`), `NavGrid` gives the tiles applied since the next change number and logs their rectangles (`changes`, `changed_since`). A tile counts in the next two map changes, since one applied while the map was building only reaches the build after. More than 16 tiles at once (start-up) count as the box around them, and the start-up seam rebuild as the whole map.
   - **Paths** keep the rectangle of tiles under them (`NavGrid.tiles_under`, found once per path) and the change number they were requested at. A think re-paths only if the log has a newer change inside the rectangle; while nothing has changed the check is one comparison.
   - **Routes** (`RouteCache.Route`: the path and its rectangle) are dropped when a newer change overlaps them; a unit joining one takes its rectangle. The map's iteration id no longer triggers anything.
   - **A mine constructed beside site 0** (`--test-rebake`, crowd500, 3,000 gathering; two runs each):

     | | Any change re-paths everything | **Scope 7** |
     |---|---|---|
     | Units re-pathed | 251 | **61–68** |
     | Shared routes kept (of ~692) | 5–8 | **672–679** |
     | Path queries in the 8 s after | 112–120 | **20–49** |
     | Waiting for a path, peak: within 100 m / elsewhere | 7–10 / 3–5 | **1–2 / 1** (1 before the change too) |

   - **A mine on the middle of a 21 m shared route** (new in `--test-rebake`): 20–23 paths ran through its footprint when the map merged it, and none 0.9–2.0 s later (2.0 s before), after 40–41 re-paths (251). The time is the units' next think: at most 1 s walking, 2 s jumping.
   - `--test-events` re-bakes the 6 tiles around a site: 68 of its 100 gatherers re-path (69 before), as they should. `--test-units`, `--test-orders`, `--test-detail` (Full −4.8% against Dormant), `--test-nav-sync` (8 of 8 joined), `--test-startup` (no straight legs) pass; `--test-order500` is unchanged against the committed code on the same day (all paths in after 0.17–0.18 s; this machine ran slower than the day before, 0.15 s).
   - Harness: `PathFinder.repaths` counts re-paths after a re-bake (`NavWatch` and `--test-events` print it).
   - Files: `nav_grid.gd`, `path_finder.gd`, `route_cache.gd`, `path_query.gd`.
8. **Census fixes.**
   - *(built 2026-10-13)* **Move legs end within 0.25 m of their spot.** The last point of a leg without a target building counts as reached within 0.25 m (`SPOT_REACHED`) instead of 1 m; every other point still within 1 m. Dormant units already jumped onto it. `--test-cross` (off their spot 3 s after arriving, against the committed code the same day): Full median 0.84 → **0.19 m**, max 1.25 → 0.66 m, over 0.5 m 42 → 2 of 50; Reduced 0.92 → **0.22 m**, max 1.05 → 0.56 m, 48 → 3. No heading reversals; still moving more than 1 s after arriving 16 → 20 units (Full, 11.1 → 9.3 unit-s) and 16 → 13 (Reduced). `--test-units`: a 15 m move ends 0.17 m from its target (1.00 m), queued moves pass 0.00 m from the first (0.71 m). `--test-orders` passes. Files: `path_finder.gd`.
     - The cross test read each unit's spot before its order had landed since scope 6, so its first run here reported every unit arrived at 0 s, 29 m off; it now waits for the orders to land.
   - *(built 2026-10-13)* **Paths keep clear of building corners: footprints grow by 0.5 m in the bake** (`NavGrid.footprint_margin`, [NavGrid](../technical/nav-grid.md#buildings-as-obstructions)). **Changed from the plan**, which blamed turning 1 m early (`WAYPOINT_REACHED`):
     - The stalls' diagnostics (the cross test now logs the path points, the footprint and the unit's track): the path ran 0.32 m from the mine's corner, and the unit walked 0.6–1 m beside its path (the column around it), so heading for the next point took it into the corner, where it slid for 2–7 s.
     - **Paths hugged buildings everywhere** (`--test-clearance`, 1,440 paths around every mine and pile): a median 0.19 m from the footprint, 1,346 within a unit's radius (0.5 m), because Recast's 0.5 m cells and outline simplification (up to 0.65 m) eat the agent radius.
     - Turning later at sharp corners (a radius from the turn's angle, and turning once past the point) didn't stop the stalls and caused heading reversals at Godot's tiny back-steps in paths (two points 2 cm apart, at tile seams); reverted. A tighter outline (`edge_max_error` 0.6) gave a median 0.46 m for 24% more polygons. **A 0.5 m margin: median 0.79 m, 77 within 0.5 m, the same polygons** (decided 2026-10-13).
     - **Crossing** (against the committed code): Full stalls 3 (up to 6.3 s) → **0** (one hit 2.0 s), no reversals; the last 10 m/s unit 101.9 → 98.7 s, the mean 96.1 → 97.6 s (wider around buildings). Reduced: no stalls before or after, mean 95.4 → 97.1 s. Off their spot: medians 0.19 / 0.22 m, 3 spots now unreachable (2).
     - **Gatherers:** the funnel test's Dormant output unchanged (329.8 against 329.3 stone per game s, trips 191.7 against 191.9 ticks); Full −7.3% against Dormant (−6.7% without the margin the same day, within the test's spread). The detail test: Dormant trips 3.08 against 3.02 s, Full −3.7% (−4.9%), no unit stuck after promotion. Mine centres 3.50 m from the navmesh (3.28), piles 2.1–2.5 m (1.6–2.0).
     - **The cost:** two buildings need about 2 m between them for a unit to walk through (about 1 m before).
     - `--test-units`, `--test-orders`, `--test-interact`, `--test-rebake` pass. Files: `nav_grid.gd`.
   - *(built 2026-10-13)* **Stuck units re-path, and give up after 3 tries.** A walking unit that hasn't come 0.5 m closer to its next point in 2 s re-paths from where it stands, and its leg ends after 3 re-paths in a row without progress ([pathing](../technical/pathing.md#stuck-units-phase-4-scope-8)). It's checked on think, so a stall is caught 2–3 s in.
     - **A safety net:** nothing in the census triggers it (0 in `--test-cross`, `--test-funnel`, `--test-rebake`, `--test-order500`). The new `--test-stuck` holds a Full unit by freezing its body: it re-paths at 2.5, 5.5 and 8.5 s, and its move ends at 11.5 s. One let go after its first re-path arrives 0.16 m from its target.
     - **Crossing**, Full: one unit still stalls 2.1 s at a pile's corner (a path 0.2 m from it, one of the 5% under 0.5 m) and frees itself before the check. Reduced: none. Arrivals, spots and frames unchanged.
     - **Found:** a gatherer held until its leg ends stood idle with its `InteractCommand`, as a gatherer whose target is unreachable already does. **Decided and built 2026-10-13: it walks there again,** a new leg from where it stands (`PathFinder.gave_up`); an unreachable target still stops it ([open question](#open-questions)). `--test-stuck`: once let go it reaches the pile 0.2 s later and gathers a load. Funnel Full 305.3 stone per game s (304.8), 0 stuck re-paths; `--test-orders`, `--test-interact`, `--test-units` pass. Files: `path_finder.gd`, `interact_command.gd`.
     - Funnel: Full −7.4% against Dormant (−7.3%). `--test-units`, `--test-orders`, `--test-interact`, `--test-rebake`, `--test-detail` pass. Files: `path_finder.gd`.
   - *(checked 2026-10-13)* **Units moving after arriving: all pushed by someone walking, no jitter.** The cross test now splits the units still moving 1 s after arriving by whether a walking unit or a gatherer is within 2 m, and `--cross-spot-away=M` puts the formation at least M m from every mine.
     - Spots 20 m from the site's mine (8 runs): Full 14–19 units, 6.5–8.3 unit-s; Reduced 12–14, 6.2–7.0 unit-s. With nobody walking within 2 m: 4–8 units, 0.5–0.8 unit-s (Full); 2–4, 0.3–0.6 unit-s (Reduced).
     - Spots 170 m short of the site, 62 m from any mine (2 runs): Full 13, 5.3–5.8 unit-s, 2–4 with nobody within 2 m (0.1–0.3 unit-s); Reduced 14, 4.9 unit-s, 3 (0.2–0.3 unit-s). So most of it is the group's own latecomers: the 7 m/s half walks in among the 10 m/s half ~35 s after it arrived.
     - The units moving "alone" all move ~34.6 s after arriving, when the slow half walks in: a walker 2.0–2.9 m away or a neighbour stepping aside, a push just over the dead zone (0.10–0.13), ~0.5 m/s for ~0.1 s. A settled crowd stands still.
   - **Found: heading reversals while walking come back now and then** (none in the census or the three single runs since). Against the committed code, 5 runs at the default spots: Full 0–3 per run (6 in all), Reduced 0–1 (4). Each is a unit pushed 1–2.5 m beside its path that passes a point outside the 1 m it needs (`WAYPOINT_REACHED`) and turns back for it; one place has a unit pushed 2–5 m off its path near a working site walk back to a corner.
     - Tried: a point counts as passed once the unit is beyond it along the next segment, within 3 m. 2 runs: Full 1 each (the near-site case), Reduced 0. But a unit squeezed between its path and a building just before a corner is "beyond" it too, and would turn into the building (the corner clipping fixed above). Not kept.
     - Tried: a point within 2 m the unit is moving away from counts as passed. 6 runs: Full 4, Reduced 7, no better (most overshoots are 2–2.6 m, or the unit is already walking back). Not kept.
     - [Open question](#open-questions): **decided 2026-10-13, fix it away from buildings.**
   - *(built 2026-10-13)* **A point a unit was pushed past counts as passed, away from buildings** ([pathing](../technical/pathing.md#legs)). Within 3 m of the point, once the unit is beyond it toward the first point at least 1 m further on; not within 4 m of a building's area, where the 1 m rule stays.
     - The first version used the next segment's direction. Over 4 runs it gave Full 3 and Reduced 2 reversals, all at two corners where Godot's path has a duplicate point or a 0.5 m jog, so the next segment pointed the wrong way there. Looking past those to the first point 1 m on fixed them.
     - **Crossing** (4 runs, default spots): Full **0** reversals (6 in 5 runs before), Reduced **1** (4): a unit its own group pushed 3 m off its path, walking back. 47–92 points passed beside per run, 0–1 kept near a building. Stalls, arrivals and spots unchanged (longest stall 1.9–2.1 s).
     - **Funnel:** Full 305.3 stone per game s (305.3), −7.2% against Dormant; the guard kept the 1 m rule at 30 (Full) and 38 (Reduced) points around the site, 0–1 passed beside. `--test-units` (moves end 0.17 m from the target), `--test-orders` (5.9 s against 5.8–5.9 s for the committed code the same hour), `--test-stuck`, `--test-interact`, `--test-detail` pass. Files: `path_finder.gd`.
   - Each fix is its own commit. Measured with `--test-cross`.
9. **Results** *(measured 2026-10-13, background apps closed; misses accepted the same day, below)*:

   | Done-when | Result | |
   |---|---|---|
   | Crossing: all 50 arrive, Full and Reduced | 50 of 50 every run | met |
   | None 2 s without progress | 0 over 2 s; the longest 1.6–2.1 s (one Full unit at a pile corner, a path 0.2 m from it) | met, at the edge |
   | No jitter | Heading reversals: Full 0 in 7 runs since scope 8's last fix, Reduced 1 in 7 (a unit its group pushed 3 m off its path). Units moving after arriving: all pushed by someone walking | met |
   | Each within 0.5 m of its spot | Median 0.19–0.21 m, but 2–6 of 50 over 0.5 m (max 0.9–1.0 m, pushed as later units settle in), and 3 spots unreachable | **missed** |
   | 500 ordered on `crowd500`: no frame over 16.6 ms | 2 of 3 runs (worst 13.2–13.3 ms); one had 2 frames at ~19 ms, late in the session | met in 2 of 3 |
   | Orders and paths within 0.2 s | Orders all landed in 0.17–0.18 s, paths all in by 0.18–0.20 s | met |
   | A building at a busy site re-paths only paths crossing its tiles, no frame over 16.6 ms | 52 re-paths, 659 of 676 shared routes kept, no path through it 8 s later; worst 15.7 ms | met |
   | Full gatherers within 5% of Dormant | **−7.4%** (`--test-funnel`; the census −4.2%) | **missed** |
   | Full and Dormant trips within 1% | **−4.2%** (`--test-detail`: 3.20 against 3.06 s) | **missed** |
   | `crowd500`, 3,000 gathering: dev-machine margin | 2.97 / 10.56 / 15.56, 2.73 / 8.89 / 12.72, 2.79 / 9.42 / 16.74 ms (Phase 3: 2.47 / 9.31 / 10.9) | met in 2 of 3 |
   | `third` with a controlled unit: dev-machine margin | 2.41 / 8.87 / 19.50, 2.36 / 8.30 / 12.86, 2.50 / 9.07 / 13.96 ms (Phase 3: 2.19 / 8.98 / 9.82); the 19.5 ms frame is one engine physics step (3.5 ms of it scripts) | met in 2 of 3 |

   - **The gatherer gap grew with the real obstructions, for everyone.** Since the census, Dormant output fell 347.3 → 329.8 stone per game s (−5%, longer paths around piles and mines), Reduced 338.8 → 318.8 (−6%) and Full 332.8 → 305.3 (−8%). Full's extra ~3% is crowding at the arrival points: the funnel work spots are for (Phase 5). The detail test's trip gap has been 4–5% since Phase 2 (2.81–2.95 against 2.84 s then).
   - **`crowd500`**: the step is 4.9–5.6 ms (4.6 at Phase 3's end, 5.4–5.7 in Phase 2's runs); process scripts 0.34–0.39 ms (0.28). Within the day-to-day spread.
   - **Found: the dev laptop's GPU throttles after 2–3 minutes** of uncapped frames (~85 °C, ~2,200 → ~1,850 MHz, 90 → 70 W). The CPU then waits on it, and p99 climbs: with 3,000 gatherers on the empty camera, 5.4 ms after 60 s → 10.0 ms after 240 s, with no growth in objects, nodes or memory (`--test-age`, `nvidia-smi`). So the cross test's second case read worse frames whichever level ran second, and back-to-back matrix runs drift. Frame times are judged from short runs.
   - **Found: the single 46–93 ms frame in every cross run was the test,** checking 5 paths of ~1 km against every building in one frame. It now checks them after the measured stretch: no frame over 16.6 ms in the first case (worst 11.4 ms).
   - **Decided 2026-10-13:** the gatherer gap is accepted and re-measured with Phase 5's work spots; units nudged up to ~1 m off their spot by the crowd settling in after them count as arrived (they reach it within 0.25 m first); `crowd500` and `third` count as meeting the margin. Phase 4 is done.
   - Harness: `--test-age` (frame times and engine counts every 30 s), `NavWatch` lists when its slow frames happened, `--cross-reduced-first`, `--cross-cooldown=S`, `--cross-warmup=S`.

## Open questions

- [x] What exactly is wrong with the current navigation? **Measured by the census (2026-10-11, scope 1):**
  - ~~**Units keep walking into the target while they interact**~~ (found 2026-09-27; **fixed 2026-09-30 in Phase 2 scope 4**: every detail level arrives where its reach first touches the target, as Dormant units already did, and the leg ends there. Full trips 2.81–2.95 s against 2.84 s for Dormant units, from 3.09–3.19 against 2.96). An `InteractCommand` paths to `target.global_position`, and pathing only ends when the command exits. So a unit that has already reached a building's area keeps pushing toward its centre while it gathers or deposits: into the mine's wall (the mine is carved, so its path ends at the edge) or into the pile. Arrival should probably end the leg, or the leg should end at an interaction point outside the building. In Phase 1 (2026-09-30) a Full gatherer's leg away from a stone pile took 0.13–0.19 s longer than a Dormant one's at the same 10 m/s. While it gathers, it keeps walking in from the edge of the pile's area to its collision box (up to ~2 m), so its next leg starts deeper. That's the whole gap between Full and Dormant trip times, since Dormant units stop where their area first touches.
  - ~~**Paths hug building walls**~~ (found 2026-09-27, **fixed 2026-09-30**: buildings are baked as obstructions without `carve`, so the bake widens them by the agent radius; in the real-economy test 4 stuck per run → 0–3 over 6 runs, same throughput). `NavGrid` adds each building as a projected obstruction with `carve = true`, which isn't widened by the agent radius, so the carve is exactly the building's collision footprint and paths run along its walls (a path past the mine runs 0.02 m outside it). A unit's capsule scrapes the wall, and a unit pushed past a corner by the crowd keeps pushing toward a waypoint on the other side. In the real-economy test 1–3 of 100 gatherers end up stuck against the mine this way; they are on the navmesh, not inside the building (the earlier "3–6 m deep" was measured from the mine's origin, 2 m off its collision centre). Baking the obstruction without `carve` (so the bake widens it by the agent radius) gave 0–1 per run with the same throughput. With spawns queued over several ticks (Phase 1 scope 6) the same test gives 4 stuck per run (1 when all 100 spawn in one frame, 0–3 with the carve widened): the stuck units are pushed past the mine's corners by the ~96 units waiting around it, so widening the carve alone doesn't cure it.
  - **Full units get stuck on stone piles that paths run through** (found 2026-10-11 by the census: 3 of 50 never arrived, stalls up to 177 s). Piles collide with unit bodies but aren't navmesh obstructions. **Fixed in scope 2** (2026-10-11): 50 of 50 arrive.
  - **Shared routes all end at one point** (found 2026-09-27). A path to a building ends at the navmesh point nearest its centre, so every gatherer on a route funnels into the same spot. In Phase 1 that cost ~15% of throughput against walking straight (see [performance](../technical/performance.md#route-sharing-built-2026-09-27)). **The census measured 4.2%** (Full against Dormant gatherers on the same routes, 2026-10-11); what's left is units half overlapping at the arrival point. **Work spots, Phase 5.**
  - **Units walk straight at their target until their path arrives** (queries run on the scheduler's deferred budget, one ~1.4 ms query per tick). Since route sharing this only matters for one-off orders and at startup: 1,000 units spawned at once each query their first leg. Measured in Phase 1 (2026-09-30) with spawns queued: at full sim speed the start is over in ~5 s (2% straight legs from 5 to 15 s), but with 850 of them on screen the sim runs at half speed and 57% of legs are straight in the first 15 s. **Phase 4 scopes 3 and 5: scoped queries on worker threads.** Scope 3: 5% of legs straight in the first 15 s with 1,000 units (33% before); **scope 5: 0%**.
  - **500 units ordered at once get their paths over 8.3 s** and walk up to 83 m straight first (census). Scope 3: 1.6 s and 14 m; **scope 5: 0.03–0.05 s and under 1 m.**
  - ~~**Ordering 500 units costs an 11.8 ms order call, a 23.3 ms frame**~~ (census; 16.2 ms and 25.6 ms after scope 5). **Fixed in scope 6:** orders land over ~8 ticks; the call is 0.8 ms (plus the 2 ms preview, built on the press) and the frame 5.6 ms.
  - ~~**Any re-bake drops every shared route on the map**~~ (481 in the census) and re-queries every walking unit; about half the straight walking that follows is at other sites. **Fixed in scope 7:** a mine beside a site re-paths 61–68 units (251) and keeps 672–679 of ~692 routes (5–8).
  - ~~**Long orders can stop short**~~ (found 2026-10-11): the default 4,096-polygon search gave a worse path for 6 of 50 800 m orders and 2 of 30 cross-map orders. **Fixed in scope 3:** no polygon limit.
  - ~~**Tile seams left unjoined at start-up**~~ (found 2026-10-11 in scope 3). The map could settle after start-up missing 100–1,000 of its 27,426 edge connections, different every run, until something re-baked. **Fixed 2026-10-12:** once the map has been quiet for 0.5 s after the start-up bakes, `NavGrid` makes it build once more (14 of 14 start-ups joined, 1.9–3.0 s after load). Re-bakes in play were never affected. See [NavGrid](../technical/nav-grid.md#seams-joined-after-start-up-found-2026-10-11-fixed-2026-10-12).
  - ~~**Move legs stop ~0.9 m short of their spot**~~ (census median). **Fixed in scope 8:** median 0.19 m (Full), 0.22 m (Reduced).
  - ~~**Every RTS order click costs ~1 ms**~~ for a whole-map closest point (found 2026-10-11). **Fixed in scope 4:** ~6 µs.
  - No heading reversals while walking: walking jitter didn't show up in the census.
- [x] **Heading reversals while walking** (found 2026-10-13, scope 8): about 1 per 50-unit crossing, a unit pushed 1–2.5 m past a path point turning back for it. Fix it, or accept it as crowd pushing? **Decided 2026-10-13: fix it, but not near buildings** (a point counts as passed once the unit is beyond it, unless a building is within 4 m). Built the same day: Full 0 reversals in 4 crossings, Reduced 1.
- [x] **What does a unit with a job do when its leg ends stuck?** (found 2026-10-13, scope 8) Its `InteractCommand` waits for the leg to end, finds it isn't at its target, and stands idle until it's re-ordered. A unit whose path never reaches its target does the same today. **Decided 2026-10-13: it walks again,** a new leg from where it stands, only after a stuck ending (an unreachable target still stops, so it can't loop every think). Built the same day.
- [x] Full replacement of `NavigationAgent3D`, or A* for the route? Units have had no `NavigationAgent3D` since Phase 2 scope 6. **Decided 2026-10-11:** Godot's navmesh with native A*, each query scoped to its leg's tiles.
- [x] What should A* run on: the existing `NavGrid` tiles, a separate grid, or the baked navmesh polygons? **The navmesh polygons on the `NavGrid` tiles** (decided 2026-10-11).
- [x] How should building placement (which re-bakes tiles today) invalidate or repath in-flight routes? **Only paths and routes whose ground area overlaps a re-baked tile, once the map has merged it** (decided 2026-10-11, scope 7).
- [x] Flow fields for large groups heading to the same destination, instead of one path per unit? **Not in Phase 4** (decided 2026-10-11): move orders give every unit its own spot, and scoped queries on worker threads give 500 units their paths within a tick or two. Revisit with Phase 7's attack orders.
- [x] Tile size: larger `NavGrid` tiles make every query 3–4× cheaper but make building re-bakes bigger. **48 m kept** (decided 2026-10-11): scoped queries make them 20× cheaper at today's size.
- [x] Route sharing: jobs that repeat the same legs (gatherers, haulers) should reuse one path per route instead of one query per unit. **Decided 2026-09-27, pulled forward into Phase 1:** a `RouteCache` holds one path per (from node, to node) and drops it when the navigation map's iteration id changes (any re-bake). Legs between node targets (gatherers) use it; one-off moves query directly. Phase 4 still decides flow fields, tile size and re-pathing units that are already walking when a tile re-bakes. **Built 2026-09-27** with up to 4 routes per key (units spread around a building, and a unit joins a route only within 3 m of it): path queries at 500 gatherers dropped from one per tick to about one per 100 ticks ([results](../technical/performance.md#route-sharing-built-2026-09-27)).
- [x] Paths for types bigger than the navmesh's 0.5 m radius? **Deferred until such a type is designed** (decided 2026-10-11); a navmesh per size class doubles every bake.

## Performance considerations

- **Native pathfinding, not GDScript A\*.** `NavigationServer3D` queries run in C++. A* written in GDScript would be far slower at 3,000 units.
- **Scoped queries** (Phase 4): a 25 m leg costs 0.07 ms instead of 1.37 ms when it searches only its tiles (measured 2026-10-11, above).
- **Path queries run off the main thread** (built in Phase 4 scope 5): the main thread only builds the request (6–10.5 µs) and takes the path back, one `WorkerThreadPool` batch per tick on 1–4 threads. Before that they ran on the [scheduler's](../technical/scheduler.md) deferred budget (one ~1.4 ms query per tick, then ~10 scoped ones).
- **Reusing paths matters as much as making queries faster:** gatherers share routes ([RouteCache](../technical/pathing.md#shared-routes)), one per work spot since Phase 5 scope 4 (~6,100 on the stress map; 1.48 path queries per step against 0.32 without spots, A/B on `crowd500`, 2026-10-23).
- **Repathing is a *think* task,** not per frame. Only units whose path crosses a re-baked tile repath (scope 7).
- **Work spots** (Phase 5 scope 4) are found once per building and checked when a re-bake touches it; a claim is a counter on the building. Claiming loops over the building's spots (3.9–5.6 µs a claim with ~43 spots); a leg costs 3.7–5.6 µs more with a spot (13–20 against 9–14 µs started and ended, `--test-spots`). Checking a mine's spots against the navmesh costs 0.21–0.36 ms, a pile's 0.08–0.14 ms.
- Local steering is separation from the spatial partition, not per-unit `NavigationAgent3D` avoidance (built in Phase 2 scope 6, see [units](../technical/units.md#separation)).
- Dormant units don't path; they jump along their route on think. A Dormant gatherer on its loop doesn't even jump: it makes whole trips in one think each (coarse trips, Phase 2 scope 12, see [units](../technical/units.md#coarse-trips)).

### Measured path query cost (Phase 0, 2026-09-18)

From the stress test's `--test-paths` (500 real gatherer legs of about 25 m on the 2,000 m map, editor debug build):

| `NavGrid` tile size | Tiles | Polygons | `map_get_closest_point` | 25 m `map_get_path` |
|---|---|---|---|---|
| 48 m (current) | 1,764 | 47,000 | 0.95 ms | 1.30 ms |
| 96 m | 441 | 18,500 | 0.33 ms | 0.40 ms |
| 192 m | 121 | 12,400 | 0.23 ms | 0.30 ms |
| 500 m | 20 | 22,600 | 0.43 ms | 0.54 ms |
| 2,000 m | 2 | 19,500 | 0.35 ms | 0.46 ms |

- **Most of each query is a fixed cost for snapping the start and end points onto the mesh**, and it grows with the polygon count of the whole map (about 20 ns per polygon). A 2 m path costs 1.17 ms and an 800 m path 1.65 ms at the current tile size. The optimize flag and path post-processing make no difference. (Phase 4: searching only the leg's tiles removes it.)
- At the current tile size, one query per unit per gathering trip would cost about 60 ms per physics step at 3,000 units.
- **Larger tiles cut the polygon count** (fewer tile borders), so 96–192 m tiles make queries 3–4× cheaper. The trade-off is that re-baking after placing a building touches a bigger tile; baking the whole map as one 2,000 m tile took 15.6 s.
- ~~`NavGrid` serializes bakes per tile: a tile asked to bake while it is already baking queues one re-bake, so a building finished during another bake is still carved out.~~ That re-bake reused the mesh the map was still merging and was lost (Phase 4 scope 2); now each bake writes its own mesh and a tile's latest bake wins.
- The navigation map merges freshly baked tiles **asynchronously**. Right after a bake, queries return empty paths until the map's iteration updates (about 0.8 s at startup). Code that queries paths right after a re-bake has to handle that.

## Implementation notes

- `units/components/path_finder.gd`: `PathFinder` (RefCounted, Phase 1) follows the unit's own path array and queues legs; units have no `NavigationAgent3D` since Phase 2 scope 6
- `units/components/route_cache.gd`: shared gatherer routes per (from node, to node, work spot) since Phase 5 scope 4; a key's routes are checked against re-bakes when it's read
- `units/components/path_query.gd`: the scoped query and its whole-map fallback (scope 3), requested on the main thread and run in a once-per-tick worker-thread batch (scope 5)
- `world/maps/nav_grid.gd`: the map is split into tiles that are baked individually when buildings are placed; buildings are added as projected obstructions without `carve`, so the bake widens them by the agent radius (fixed 2026-09-30; they used to hug walls). Obstructions for every solid building (scope 2), scoped regions, closest point and change numbers from Phase 4
- `world/interactable.gd`: `in_reach`, `reach_along`; work spots and their claims (`claim_spot`, `release_spot`, `spot_position`, Phase 5 scope 4)
- `commands/unit_commands/interact_command.gd`: claims a work spot when it walks and gives it back in `exit` (Phase 5 scope 4)
- `user/controllers/rts_controller.gd`: the order click snaps with `NavGrid.closest_point` (scope 4)
- ~~`units/components/flock_agent.gd`: boids-style alignment/cohesion/separation, currently inactive.~~ **Deleted in Phase 2 scope 6** (2026-10-02): separation steering is in the act loop on spatial-grid neighbors and replaces avoidance; alignment and cohesion come back with [formations](formations.md) (Phase 8), also on grid neighbors.
- `units/groups/group.gd`: `add_path_pos`, `clear_pathing`
- `user/modules/rts_modules/rts_order.gd`: `stop_order` and `set_target_interactable` queue each unit's order through `Scheduler.defer` (`_queue`, `_land`, `_move`, `_work`; scope 6)
- Harness: `--test-nav-spike` (`benchmarks/nav_spike_test.gd`: scoped, unlimited and threaded query costs); the census `--test-cross`, `--test-order500`, `--test-rebake`, `--test-funnel` (shared helpers in `benchmarks/nav_watch.gd`)

## Related

- [Pathing](../technical/pathing.md), [NavGrid](../technical/nav-grid.md): how path following and the tiles work today
- [Group Formations](formations.md): the main consumer of better pathing
- [Buildings & Construction](buildings-and-construction.md): work spots are built with its builders (Phase 5)
- [Camera & Control Modes](camera-and-control.md): third-person movement bypasses pathfinding
