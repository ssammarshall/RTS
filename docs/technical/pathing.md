# Pathing

**Status:** Done for Phases 1–2; scoped queries on worker threads, big orders over ticks, local re-paths and stuck re-paths built (Phase 4 scopes 3, 5–8; the rest of the overhaul is [Phase 4](../gameplay/navigation.md))
**Roadmap phase:** 1–2

## Summary

Each unit follows its own path array (`PathFinder`), gets its path from a scheduled query or a route shared with other units (`RouteCache`), and arrives where its reach first touches its target, whether it walks there or jumps there while Dormant.

## Design

### Legs

- A **leg** is one trip to a position: `add_to_path_queue(pos, route, reach)` starts one, or queues the position if the unit is already walking (shift-orders).
- Until its path arrives the unit walks straight at the target, then follows the path. `_needs_path` marks a leg still waiting for its path; legs that end before then count as `straight_legs`.
- `steer()` (act, every tick) moves the unit through the path's points; a point counts as reached within 1 m (`WAYPOINT_REACHED`), and the last point of a leg without a target building within 0.25 m (`SPOT_REACHED`, Phase 4 scope 8). It sets `desired_velocity` and `desired_yaw`; the mover applies them.
- **A point a unit was pushed past counts as passed** (Phase 4 scope 8): within 3 m of it (`PASSED_NEAR`), once the unit is beyond it toward the first point at least 1 m further on, so it doesn't turn back for it. That's measured past duplicate points and the tiny jogs Godot's paths have. **Not within 4 m of a building's area** (`BUILDING_GUARD`): a unit squeezed between its path and a building just before a corner is "beyond" the corner too, and would cut into the building. The cart a unit pulls doesn't count: it's always 2.8 m behind it (2026-12-27). That check is one `interactable_grid` lookup per path point, cached, and only when a unit is pushed past it; the common tick pays one distance check. `PathFinder.passed_points` and `guarded_points` count both.
- `think()` (scheduled) requests a path when one is needed, and again when the map has merged a re-bake of a tile under the path (Phase 4 scope 7, below). Otherwise it checks that a walking unit is getting somewhere (scope 8, below).
- `end_pathing()` clears the leg and the queue and wakes the unit.
- **A move's leg outlives its `MoveCommand`** (its `exit` leaves pathing alone), so shift-orders chain through the queue. An RTS order without Shift ends it itself when it lands on the unit (`RTSOrder._move` and `_work`, before clearing its commands); right-clicking a building didn't until 2026-10-12, so the job's leg was queued behind the move.

### Path queries

- **A query searches only the tiles in the box around the leg** (Phase 4 scope 3), grown by 48 m (`NavGrid.regions_between`), with no limit on how many polygons it searches (`path_search_max_polygons` 0; the default 4,096 cut long paths short).
- **Whole-map fallback:** if the path ends more than 1 m (`SHORT`) further from the target than the target's closest navmesh point (its tile and the 8 around it, `NavGrid.closest_on`), the way around was outside the box, and the whole map is searched instead (`PathQuery.fallbacks` counts them).
- **On worker threads** (Phase 4 scope 5): `PathQuery.request(from, to, on_done)` builds the query on the main thread (the tiles, the 9 around the target, `NavGrid.changes`; 6–10.5 µs). At the end of each scheduler tick `PathQuery.flush()` hands back the last batch if it has finished, without waiting, and sends this tick's requests out as one `WorkerThreadPool` group task, one thread per 128 queries up to 4. A path comes back the tick after it's asked for, in the order test.
- **Stale results:** `PathFinder` keeps the query it's waiting for, so one from an earlier leg is dropped. A path keeps the change number current when it was requested, so a re-bake under it that reached the map meanwhile makes the next think re-path. `RouteCache` doesn't keep such a route; its units query their own.
- An empty result means the map hasn't merged its tiles yet: the unit keeps walking straight and asks again on its next think.

### Shared routes

- `RouteCache` keeps up to 4 routes per (from node, to node, work spot) key (`MAX_ROUTES`), each queried from a different place at the from node. A `RouteCache.Route` is the path and the tiles under it; a route is dropped once the map merges a re-bake of one of its tiles (Phase 4 scope 7). **Since Phase 5 scope 4 a key's routes are checked when the key is read** (each key keeps the change number it was last checked at), not swept all at once after every change: with a key per work spot there are ~6,100 routes on the stress map, and the sweep cost a 48.5 ms frame. A building's routes are dropped when it leaves the map (`RouteCache.forget`, an index of keys per building).
- A gatherer's legs between its pile and its building use a route, but only if the unit is standing at the from node (`Unit.is_at(from)`), so a unit coming from elsewhere never seeds a bad route.
- **Joining:** a unit continues from the route segment closest to it, if that's within 3 m (`JOIN_DISTANCE`). Shared paths are the same `PackedVector3Array` (copy on write), so a route costs its memory once.
- The first unit at the from node requests the route; others starting the same leg meanwhile wait for it and walk straight. A unit that doesn't fit the result queries its own path.
- One-off orders (move, player interact orders, queued legs) query their own path.

### Re-pathing after a re-bake (Phase 4 scope 7)

- **Change numbers:** `NavGrid.changes` counts the map's merges of re-baked tiles. When the map changes (`NavigationServer3D.map_changed`), the tiles applied since get the next number in a log (`changed_since(tiles, change)` reads it). A tile counts in the next two map changes: one applied while the map was building only reaches the build after. More than 16 tiles at once count as the box around them; the start-up seam rebuild counts as the whole map.
- **A path keeps the rectangle of tiles under it** (`NavGrid.tiles_under`, its points' box padded by the agent radius) and the change number it was requested at. Its think compares the number with `NavGrid.changes` (free while nothing changed); after a change it re-paths only if the log has a newer change inside its rectangle, and otherwise takes the new number.
- **Routes** keep their rectangle too. `RouteCache` drops the routes a newer change overlaps when it's next read; a unit joining a route takes its rectangle and the current number.
- Units still notice a change on their next think, at most 1 s away while walking (2 s jumping).
- **Constructing a mine beside a site** (`--test-rebake`, crowd500, 3,000 gathering): 61–68 re-paths and 672–679 of ~692 shared routes kept, against 251 re-paths and 5–8 routes kept when any change re-pathed everything. **On the middle of a shared route:** 20–23 paths ran through its footprint at the merge and none 0.9–2.0 s later (2.0 s before), after 40–41 re-paths (251).

### Stuck units (Phase 4 scope 8)

- **A walking unit that hasn't come 0.5 m closer to its next point in 2 s re-paths from where it stands** (`STUCK_TIME`, `PROGRESS`). The next point is the path point it's heading for, or its arrival point; reaching a point counts as progress.
- It's checked on think, so a stall is noticed 2–3 s after it starts (the next think is up to 1 s away). Each path is measured from its first think, after the unit has stepped past the path's first point.
- The re-path is a one-off query from the unit's position, even on a shared route's leg (the unit leaves the route). The unit keeps following its old path until the new one comes in.
- **After 3 re-paths in a row without progress the leg ends** (`STUCK_TRIES`), as if the unit had arrived: a move finishes where the unit stands, and the next queued leg starts. Progress resets the count, and so does a new leg.
- **A unit with an `InteractCommand` walks there again** (decided 2026-10-13): `PathFinder.gave_up` marks a leg that ended stuck, and the command starts a new one-off leg from where the unit stands. A leg whose path never reaches the target still ends for good, so it can't loop every think. A unit wedged for good tries again every ~11.5 s (one leg, 4 queries).
- Dormant units (they jump) and a unit the player drives aren't checked. A unit promoted from Dormant is measured from its first think as a walking unit.
- `PathFinder.stuck_repaths` and `stuck_legs` count them; `NavWatch` prints both.
- **Measured** (`--test-stuck`, a Full unit held in place by freezing its body): re-paths 2.5, 5.5 and 8.5 s after it's held, and its move ends at 11.5 s. One let go after its first re-path arrives 0.16 m from its target. A gatherer held on its way to its pile walks there again once its leg ends; let go, it reaches the pile 0.2 s later and gathers a load. Nothing in the other tests triggers it: 0 in `--test-cross`, `--test-funnel`, `--test-rebake` and `--test-order500`.

### Arrival by reach

- **A leg to a work spot** (Phase 5 scope 4; [Navigation](../gameplay/navigation.md#work-spots-decided-2026-10-11-moved-to-phase-5-the-same-day-built-2026-10-23)) has no target building: it ends within 0.25 m of the spot like a move, and the spot is inside the unit's reach. Arrival by reach, below, is for legs without a spot (no open spot, spots off, or the fallback after a spot leg that ended out of reach).
- For a leg with a target building (`reach`), the **arrival point** is found once per path: where the unit's reach (its type's, 1.5 m for the capsules, minus 0.1 m) first touches the building's area box along the path (`Interactable.reach_along`).
- Walking or jumping, the unit follows the path points before the arrival point's segment, then heads for the arrival point, and the leg ends as soon as its reach touches the target (`Interactable.in_reach`).
- Within 3 m of the arrival point a walking unit checks its reach every tick (`ARRIVAL_NEAR`), because it cuts corners and separation bends it sideways, so it can touch the target before the last segment.
- A path that never touches the target ends within 0.5 m of its end (`ARRIVAL_REACHED`).
- `InteractCommand` waits while the unit walks its leg, then interacts if the unit is within its reach plus 0.5 m (`REACH_SLACK`). A unit pushed further away after arriving walks back, and so does one whose leg ended stuck (scope 8, above).

### Chasing a cart

A pulled cart is the only target that moves (Phase 5, 2026-12-27; [Logistics](logistics.md#the-cart)). A leg to one is by reach, aimed at where the cart stands when it starts (`PathFinder.target`).

- **Once the cart has moved 3 m** (`CHASE_DISTANCE`), the unit's next think aims the leg at it again (`PathFinder.chase`), with a path query of its own. The unit keeps its old path until the new one comes in.
- **At the end of a path to where the cart no longer is,** it aims again at once, walking straight at the cart until the path comes in. Waiting for the next think (up to 1 s) would keep it ~6 m behind.
- **Its reach is checked every tick** while the cart moves, not only near the arrival point, so a unit meeting it head-on doesn't walk past.
- **Where no path comes within reach of the cart** (it's off the navmesh), the unit stands at the end of its path and tries again once a think, so it doesn't query every tick.
- **A Dormant unit** finds its arrival point again on each jump, from where the cart is by then, and aims again if it has left.
- `PathFinder.chases` counts the re-aims.

### Dormant units jump

- On think, a Dormant unit moves as far along its path as it would have walked since its last jump (`jump`), and its next think is when it arrives, at most 2 s away (`time_to_arrival`).
- It arrives at the same arrival point a walking unit would; Full and Dormant trips match within 4% (2.81–2.95 s against 2.84 s in the detail test).
- `jumped` adds up how far a Dormant unit jumps along the leg; a leg it walked any part of is `-INF`. A gatherer uses it to time its loop.
- `start_jumping(ticks_ago)` winds the jump clock back, for a unit put on a leg it has been walking that long: a gatherer or hauler coming off coarse trips ([Units](units.md#coarse-trips)).
- **A Dormant gatherer on its loop doesn't jump at all** once it's on coarse trips: it makes whole trips in one think each ([Units](units.md#coarse-trips), since Phase 2 scope 12). Nor does a hauler on a steady loop, since Phase 5 scope 6 ([Logistics](logistics.md#coarse-trips)).

## Open questions

None left here. Phase 4 is designed ([Navigation](../gameplay/navigation.md#phase-4), 2026-10-11): queries scoped to each leg's tiles, on worker threads; re-pathing only paths that overlap a re-baked tile; every building unit bodies collide with an obstruction; big orders handed out over ticks. Work spots around buildings moved to Phase 5.

## Performance considerations

- Steering costs ~3.5 µs per walking unit per tick (against 15–20 µs for the old `NavigationAgent3D` path following).
- Shared routes took path queries at 500 gatherers from one per tick (the deferred budget's limit) to about one per 100 ticks, and the step from 21.0 to 17.4 ms ([details](performance.md#route-sharing-built-2026-09-27)).
- **Scoped queries** (Phase 4 scope 3, `--test-paths`): a 25 m gatherer leg costs 0.09 ms instead of 1.36 ms, 100 m 0.10 ms, 300 m 0.25 ms, 800 m and across the map ~1.1 ms instead of 2.3 ms. They run on worker threads (scope 5); the main thread pays 6–10.5 µs per request. A 500-unit order lands over ~8 ticks (scope 6), and every path is in 0.15 s after the click.
- The reach check only runs near the end of a leg; `_find_arrival` runs once per path.

### Known limits

- ~~Every route ends at the navmesh point nearest the building's origin, so gatherers on a route funnel to one spot.~~ Work spots (Phase 5 scope 4): Full gatherers −1% against Dormant ones, from −6.4%.
- With a route per work spot, shared routes are ~9× as many (~6,100 on the stress map) and units query more often: 1.48 path queries per step on `crowd500` against 0.32 without spots (A/B, 2026-10-23), and 173 in the 8 s after a re-bake at a site (20–49 in Phase 4). The queries run on worker threads.
- A scoped search can pick a slightly different way than a whole-map one: on 800 m and cross-map legs, within 2.3 m longer or 5.8 m shorter (Godot's A* isn't exact on path length either way).
- A re-bake re-paths every path whose box of tiles it touches, not only those whose points cross it: a long path's box covers many tiles.
- Queued legs (shift-orders) keep only the position, not the route or the target building.
- A unit pushed 3 m or more off its path walks back toward its point and can turn sharply there (1 heading reversal in 4 crossings of 50 Reduced units). Near buildings, a unit pushed past a point still turns back for it.
- A stall shorter than 2–3 s isn't caught: crossing the map, one Full unit still stalls 2.1 s at a pile's corner before it frees itself.
- A unit whose path never reaches its interact target stands idle with its `InteractCommand` once the leg ends, until it's re-ordered.
- ~~Routes keyed by a building that's freed without a re-bake stay in `RouteCache` until a re-bake touches them.~~ A building's routes are dropped when it leaves the map (Phase 5 scope 4). Routes of a key nobody reads again stay until their building leaves.
- Paths keep a median 0.79 m from buildings (the 0.5 m agent radius plus `NavGrid.footprint_margin`, less what the 0.5 m cells lose; 5% of paths around mines and piles come within 0.5 m) and the agent radius from terrain edges, whatever the unit's type, so a type with a bigger radius can clip building corners (kept until a bigger type is designed, decided 2026-10-11).

## Implementation notes

- `units/components/path_finder.gd` (`PathFinder`, RefCounted, one per unit)
- `units/components/route_cache.gd` (`RouteCache`, static)
- `units/components/path_query.gd` (`PathQuery`: `request`, `flush` once per tick from the scheduler, `finish` on quit; the scoped query and its fallback in `_run`, on a worker thread)
- `world/interactable.gd` (`in_reach`, `reach_along`), `world/carts/cart.gd`, `units/unit.gd` (`is_at`), `commands/unit_commands/interact_command.gd`
- Harness: `--test-cart` (chasing), `--test-units`, `--test-detail`, `--test-events` (re-bake), `--test-paths` (`PathQuery` against an unlimited whole-map query per pad, in `benchmarks/path_query_test.gd`), `--no-shared-paths` (benchmark variants), `straight_leg_pct` and path queries per step in recordings.

## Related

- [NavGrid](nav-grid.md)
- [Scheduler](scheduler.md)
- [Units](units.md)
- [Navigation](../gameplay/navigation.md)
- [Performance](performance.md)
