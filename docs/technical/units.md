# Units autoload

**Status:** Done for Phases 1–2 (detail levels, spawning, the act loop, separation, the movers, unit types and coarse trips)
**Roadmap phase:** 1–2

## Summary

`Units` keeps every unit in one registry and decides how much each one costs: it sets each unit's simulation detail level from the camera, runs the act step for the units that need it (with separation instead of unit-vs-unit collision), lends each Full unit a physics body from a pool, keeps every unit in the [spatial grid](spatial-grid.md), and spawns and pools units under a per-tick time budget. Each unit's [type](../gameplay/unit-types.md) sets its stats, its size and the lowest level it drops to.

## Design

### Registry

- A unit registers in `_enter_tree` and unregisters in `_exit_tree`. Each unit stores its index in `units` (`registry_index`), so removal is a swap with the last entry.
- Entering the tree, a unit snaps to the ground with the map's [heightmap](heightmap.md). A unit placed in a map enters before the map has baked it, and snaps, body and all, once it's baked.
- `acting` lists the units that aren't Dormant (`acting_index`, same swap-removal), and `grid` holds every unit at its last position (`grid_handle`).

### Types

- Every unit has a `type` ([`UnitType`](../gameplay/unit-types.md#implementation-notes)) and a `faction`. `Unit.set_type()` applies the type's mesh and material, and copies the stats the act loop and pathing read every tick onto the unit (`current_speed`, `turn_speed`, `radius`, `height`, `reach`, `lowest_detail`), so nothing in the loop reads through the type. `current_speed` is the type's speed times `speed_factor` (`set_speed_factor`; a pulled cart's since Phase 5 scope 7), which third-person running and crouching use too.
- **Changing type in the game:** a unit whose size changes stands at its new height and swaps its body for one of its new size; `Units.retyped()` then updates its radius in the grid and raises it to the type's lowest level. A job its caste doesn't allow is dropped.
- A unit placed in a scene has `type` and `faction` set in the inspector and applies its type when it first enters the tree.
- **One mesh per unit:** the unit scene has a single `MeshInstance3D` (`model`) that shows the type's mesh. The capsule types share `units/meshes/capsule.tres`: body and nose in one surface (492 triangles, with LODs down to 4 that Godot picks by screen size), so the nose takes the body's colour (Phase 2 scope 11).

### Detail levels

| Level | When | What the unit does |
|---|---|---|
| **Full** | in view, within 80 m (`FULL_DISTANCE`) | acts every tick, moving a RigidBody3D from the body pool |
| **Reduced** | in view within 200 m (`far_distance`), or off screen within 120 m (`NEAR_DISTANCE`) | acts every tick with no body: moves itself and stands on the heightmap |
| **Dormant** | everything else, including units in view beyond 200 m | no body and no act: jumps along its path on think; a gatherer on its loop makes whole trips instead ([coarse trips](#coarse-trips)) |

- **Far ring** (Phase 3 scope 7): from the ground, or the RTS camera tilted up, most of the map is in view, so units in view only stay awake out to `far_distance` (200 m). Unit meshes fade out between 180 and 200 m (`Units.fit_far_ring`: visibility range end 190 m, margin 10 m, self fade, set once per unit in `_ready`; the selection ring gets a decal distance fade, and equipped items get the range in `Inventory.equip`), so a unit is gone by the time it goes Dormant. `pick` ignores units beyond it. The detail check tests the distance before the frustum.
- **Round robin:** each tick checks 200 units (`CHECKS_PER_TICK`) against the camera (frustum and distance), so a sweep of 3,000 takes 15 ticks (0.25 s).
- **Promotions happen at once, demotions after 1 s** (`DEMOTE_DELAY`) of wanting the lower level, so a unit at the edge doesn't flicker between levels.
- **Transitions are budgeted** with spawns: they stop for the tick once `budget_usec` (1,000 µs) is used.
- **New units start at their level.** A unit has no body until `register` sets its level, so a unit spawned off screen never touches the physics space.
- **Parking** (`Unit._park`, on becoming Dormant): the push is cleared and the jump clock starts. Dormant units jump along their path when they think ([Pathing](pathing.md#dormant-units-jump)); gatherers on their loop soon go on [coarse trips](#coarse-trips).
- **Un-parking:** a unit on coarse trips first goes back on its loop (`UnitCommand.unpark`). Then the unit jumps to where it would be by now, snaps to the ground with the map's [heightmap](heightmap.md), and is reset for physics interpolation (`reset_physics_interpolation`), so with interpolation on it wouldn't be drawn sliding from where it was; a unit promoted straight to Full then takes a body.
- **A type's lowest level:** a unit never drops below its type's `lowest_detail`; `register` and the detail check clamp the level they want. A type with a lowest level pays that level's cost everywhere (a Reduced one ~6 µs per unit per step off screen), so it's for a few units, like the chief.
- **Pins** (Phase 3 scope 5): `Units.pin(unit, level)` keeps a unit at `level` or higher whatever the camera, for the unit the player follows (Reduced) or controls (Full). Its `lowest_detail` becomes the higher of its type's and the pin (`Unit.pinned_detail`), and a unit below it is raised at once, as when its type changes. `unpin` hands it back to its type's level, and the round robin demotes it as usual; `set_type` keeps a pin and `reset` clears it.

### Coarse trips

A Dormant gatherer on its loop makes whole trips, one think each, instead of jumping each leg (Phase 2 scope 12). Haulers follow the same pattern since Phase 5 scope 6, with their own command (`HaulTripCommand`, [Logistics](logistics.md#coarse-trips)): a hauler's next load is planned each trip, so its trips go on only while the next load is from the same source, and end if either end of them was a cart that has moved. Both commands extend `CoarseTripCommand`, which holds the code they share.

- **Recording:** while Dormant, the unit adds up how far it jumps on each leg (`PathFinder.jumped`). Once it has jumped both legs of its loop whole, leaving the pile with a full load and the building empty, it leaves the building on a `TripCommand` (`commands/unit_commands/trip_command.gd`) instead of the leg to the pile (`Gatherer.next_command`). The leg to the pile only counts from where the unit arrives at the building from the pile: its first visit (fetching a tool) can end on the far side.
- **A trip's length** is the two legs' walking time, each rounded up to whole ticks the way a jumping unit arrives, plus the gathering (a load × `InteractCommand.INTERACT_INTERVAL`). It comes from distances, not ticks, so late thinks don't stretch it: timed in ticks during the start-up, when thinks ran late, trips came out 25% too long.
- **The think** (`CoarseTripCommand.think`, `TripCommand._trip`): at the moment the unit would deposit, it gathers a load (`ResourceSpawn.gather`) and delivers it (`unit_interaction`, which also hands out a new tool when the old one has worn out), then thinks again a trip later. The building gets its stone on time, and the pile gives it up a leg late. Between thinks the unit stands where it left the building.
- **Settling:** anything that changes the unit's plans first puts it at the start of the leg its trip has got to, with the load it would carry by then (`CoarseTripCommand.settle`): a job event (`Gatherer.think`, `reevaluate`), a new order or job (the command's `exit`), a new type. A trip that doesn't go in full (the pile runs out, the building is full, no tool) hands the unit back to its job, which re-plans from where it stands.
- **Promotion** (`UnitCommand.unpark`, which `Unit._unpark` calls before the jump): the unit settles and takes its loop's command for that leg, and its jump clock is wound back by the time it has walked the leg (`PathFinder.start_jumping(ticks_ago)`), so it un-parks where it would be by now.
- `Job.next_command(previous)` gets the command that just ended, so the gatherer knows its loop wasn't interrupted by an order.
- `Gatherer.coarse_trips` off makes Dormant gatherers jump every leg (the harness's `--no-trips`, which turns off `Hauler.coarse_trips` too).

### Act loop

- Each physics tick, after transitions and spawns, `Units` takes each unit in `acting` in turn: its separation push (every `separation_ticks`), `unit.act(delta, heightmap)` (its mover, below), then re-files it in `grid`. The map's heightmap is fetched once per tick.
- There's no per-unit `_physics_process`.

### Movers

Both movers take the same steered velocity (`Unit._steer`): along the path ([Pathing](pathing.md)), bent by the separation push, or stepping aside while standing ([Separation](#separation)).

- **Full: a pooled RigidBody3D in direct mode.** The act loop sets the body's velocity; no script runs per body. `UnitController` (`user/controllers/unit_controller.gd`) moves the horizontal velocity toward the steered one at 400 m/s² (`Unit.ACCELERATION`, braking too: about a tick and a half to full speed, so Full units keep pace with units that have no body) and turns the body toward the path's heading. The unit copies its body's transform at the start of its turn, and its meshes follow.
- **Ground check from the heightmap:** a Full unit less than 0.15 m (`GROUND_MARGIN`) above the heightmap is on the ground. In the air it gets no control and falls.
- **Standing Full units sleep:** a grounded unit with nowhere to go and under 0.1 m/s (`STOPPED_SPEED`) puts its body to sleep, and the unit leaves the body alone until it has to move again.
- **Reduced: no body.** The unit moves itself by the steered velocity, takes its height from the heightmap, and turns toward the path's heading at `turn_speed`.
- **Driven by the player** (Phase 3 scope 8): the unit the player walks in third person (`driven`, pinned Full) takes its own branch, `_act_driven`, instead of steering: its body moves toward `drive` (the controller's walk, run or crouch velocity) at `UnitController`'s softer 80 / 120 m/s² and turns to face where it walks. It ignores its separation push, but stays in `grid`, so the others step around it. **Ground check by ray** (`WORLD`, down to 0.3 m below its feet, `DRIVEN_GROUND_MARGIN`), so it can stand on buildings, where the heightmap would leave it in the air; the hit's normal stops it walking up slopes steeper than 45° (`MAX_SLOPE`: the uphill part of `drive` is dropped). It sleeps like other Full units when it stands still. Every other acting unit pays one check for the branch (measured: no change, ≤ 0.03 µs per unit).
- **Transitions:** leaving Full, the unit keeps the transform it last copied from its body (a tick behind the body, so it doesn't hop ahead), takes the body's horizontal velocity and gives the body back. Becoming Full, it takes a body placed at the unit with the unit's velocity, so a promoted unit keeps walking.

### Body pool

- `take_body(radius, height)` / `return_body(body)`: RigidBody3Ds under `Units`' `Bodies` node, with a frictionless material, X and Z rotation locked, on the `UNIT` layer masking `WORLD`. Each size has one `CapsuleShape3D`, shared by its bodies, and its own free list, so a body never changes shape. A returned body is `PROCESS_MODE_DISABLED`, which takes it out of the physics space.
- A unit leaving the tree (freed or released) gives its body back.
- The pool grows to the most Full units of each size at once and keeps its bodies until the game quits.

### Separation

- **Units don't collide with each other.** Unit bodies are on the `UNIT` layer and only mask `WORLD` (terrain and buildings), so Jolt has no unit-vs-unit contacts and the buildings' areas (which watch `WORLD`) don't track units. Order raycasts skip the `UNIT` layer.
- **The push:** `grid.separation(handle, SEPARATION_GAP)` sums, over the units closer than their two radii plus 0.2 m (`SEPARATION_GAP`; 1.2 m for two 0.5 m capsules), the direction away from each, weighted from 1 on top of it to 0 at that distance. It reads the grid's stored positions and radii, not the nodes. A unit exactly on top of another pushes in a direction picked from its handle (units arriving at the same arrival point, or spawned at the same spot).
- **Staggered:** each unit's push is recomputed every 2 ticks (`separation_ticks`, by `acting_index`), and kept on the unit (`Unit.push`) in between.
- **Full and Reduced units both separate** (decided 2026-10-02), so a crowd seen from further away doesn't visibly clip through itself or change paths.
- **A walking unit keeps its speed and bends** toward heading + push, with the push limited to 0.75 of the heading (`MAX_BEND`, up to ~37°). It never turns back: a push against its heading becomes one to the side the push leans to, or to the right when it's straight back, so two units meeting head on pass each other.
- **A standing unit steps aside** at up to 4 m/s (`STEP_ASIDE_SPEED`) along its push, and ignores a push under 0.1 (`PUSH_DEAD_ZONE`), so a settled crowd stands still and its bodies sleep.
- `InteractCommand`'s 0.5 m slack (`REACH_SLACK`) keeps a gatherer that's pushed a little at its target; one pushed further walks back, and so does one whose leg ended stuck ([pathing](pathing.md#stuck-units-phase-4-scope-8)).

### Spawning and pooling

- `Units.spawn(type, faction, parent, position, on_spawned)` queues a spawn. Each tick, spawns use what's left of `budget_usec` after transitions (at least one per tick), and `on_spawned` gets the unit once it's in the tree. Every unit is the one unit scene (`Units.SCENE`, `units/unit.tscn`); a spawned unit, new or reused, takes the type and faction it's spawned as, and is reset for physics interpolation (`reset_physics_interpolation`), for when interpolation is on.
- `Units.release(unit)` resets the unit (`Unit.reset()`: job, commands, path, inventory, velocity, push and heading, identity, selection), takes it out of the tree and keeps it for a later spawn of any type. A load it carries is dropped on the ground first, onto a ground pile ([Logistics](logistics.md#ground-piles)). A released unit has no body; one released while Dormant stays Dormant, so reusing it off screen does nothing extra. Take a unit out of its groups before releasing it.
- The pool frees its units when the game quits.

### Picking

- `Units.pick(camera, screen_pos)` returns the unit under a screen position for click and hover selection: it finds where the mouse ray meets the terrain, queries `grid` along the part of the ray less than 2.5 m above the ground (`PICK_HEIGHT`), and returns the unit within the far ring whose capsule (its type's `height` and `radius`) the ray passes through nearest the camera. It doesn't need bodies; buildings in front of a unit don't hide it.
- **Box select** (`RTSSelect.cast_unit_selection`, Phase 3 scope 1) tests `acting`, not `grid`: a unit on screen is never Dormant (apart from the round robin's lag after a camera jump), so the acting list already holds every unit the box can cover. Each is projected with the camera's matrix and tested against the box in clip space, ~0.2 µs per unit.

### Flags

- `detail_enabled`: off keeps every unit at its current level (the harness's `--no-detail`).
- `separation_enabled`: off stops recomputing pushes (the harness's `--no-separation`); `separation_ticks` is the harness's `--separation-ticks=N`.
- `act_enabled`: off while the harness's split timing runs and times the act step itself.

## Open questions

- [x] **Do Reduced units need separation?** Yes (decided 2026-10-02): without it a crowd seen from further away would visibly clip through itself and change paths. It costs ~1.4 µs per unit per step (1.5 ms for the crowd camera's ~1,050 Reduced units at 3,000).
- [x] `CHECKS_PER_TICK` at 30 ticks: moot, physics stays at 60 ticks (decided 2026-10-02 in Phase 2 scope 9), so a sweep of 3,000 still takes 0.25 s.
- [x] Separate rings for the third-person camera, which sees much further along the ground? **A far ring in both camera modes at 200 m** (decided 2026-10-11, built in Phase 3 scope 7): in view beyond it → Dormant, and meshes fade out before it. On the ground-level `third` camera at 3,000 units it cuts the Reduced units from ~1,600 to ~400 (step 12.9 → 4.8 ms) and meets the margin; 250 m misses p99 by ~1 ms ([results](../gameplay/camera-and-control.md#build-order-1)).

## Performance considerations

Measured in Phases 1–2 (editor debug build, 60 ticks, [details](performance.md#step-cap-and-tick-rate-built-2026-10-02); per step, unless it says otherwise):

| | |
|---|---|
| Detail check | ~0.2 ms per tick for 200 units |
| Transitions | Full → Reduced ~2.5 µs, Reduced → Dormant ~2 µs, Dormant → Full 7–13 µs per unit; ~43–46 µs off coarse trips (settling, starting the leg, the jump) |
| Off-screen units (~2,500 of 3,000, on top of the on-screen ones) | ~0.7 ms per step on coarse trips, ~2.0 ms jumping every leg |
| A coarse trip | ~20 µs, one think (gathering, the deposit, scheduling); ~117 µs in ~4 thinks jumping each leg. A hauler's ~85–95 µs in the run (Phase 5 scope 6: picking up, delivering, reserving the next load), about 26 µs less since a delivery stopped calling every worker |
| Full mover | ~5.8 µs per unit (500 Full units on the near camera: 2.9 ms), plus Jolt |
| Reduced mover | ~4.3 µs per unit (521 with the `crowd500` camera: 2.2 ms) |
| Separation (every 2 ticks) | ~1.4 µs per acting unit (0.74 ms for 521 with `crowd500`); ~2.2 µs in the near camera's crowd of 500 at one site. Each pair's radii cost 6–7% more than one distance for all |
| Keeping the grid up to date | ~0.8 µs per acting unit, position read included |
| 3,000 gathering units, ~500 on screen (`crowd500`) | 2.5–2.8 ms average frame, step 5.1–5.7 ms ([Phase 2 results](performance.md#results-2026-10-09)) |
| 3,000 gathering units, crowd camera (~1,040 on screen) | 4.4–5.0 ms average frame, step 9.5–10.2 ms (186 ms and 22.8 ms with the CharacterBody3D) |
| 3,000 gathering units, empty camera | 2.0 ms average frame, step 1.7 ms (3.0 ms jumping every leg) |
| Spawning 500 at once | all in after 0.73–0.85 s; worst frame 9.8–12.8 ms on the crowd camera (251 ms in Phase 1) |
| Spawn cost in the queue | ~71 µs new, ~45 µs reused, including the gatherer job and `set_type` (1.5–4 µs) |
| `set_type` | 2–5 µs to a type of the same size; 25–38 µs when it changes a Full unit's size (a new body). 500 units in one frame: 1.7–3.1 ms to the same size, 7.7–8.4 ms to a bigger type that promotes its Dormant units |
| Drawing the units (render only, merged capsule) | over the scene without units: ~0.2–0.3 ms GPU and ~0.35–0.7 ms render CPU, from ~500 to all 3,000 on screen |
| `pick` | ~7–9 µs |

- The act loop itself saved nothing measurable over per-unit `_physics_process` (Phase 2 scope 1); it's where the movers plug in.

### Known limits

- After a big camera jump, units can look frozen until the round robin reaches them (up to 15 ticks, 0.25 s, for 3,000).
- A Dormant unit's position is up to 2 s of walking old, so the check sees it late; the 120 m ring covers that.
- A unit on coarse trips stands where it left the building between thinks (up to ~25 m from where it would be), so after a camera jump a site's gatherers can show bunched at the building until the round robin promotes them onto their legs (up to 0.25 s).
- Coming off coarse trips costs ~45 µs per unit against ~11 µs jumping every leg, so the 1 ms transitions budget promotes ~20 per tick.
- Spawning runs at about 12 new or 20 reused units per tick within the 1 ms budget. A loading screen can raise `budget_usec`.
- Changing the type of many units runs in one frame (500: 3–8 ms). Conquest will have to spread it over frames.
- The unit pool keeps every released unit, and the body pool every body, until the game quits.
- Paths are planned for the navmesh's 0.5 m agent radius, so a type with a bigger radius can clip building corners (kept until a bigger type is designed, decided 2026-10-11 in the [Phase 4](../gameplay/navigation.md#unit-sizes-decided-2026-10-11) design).
- Separation searches as far as the largest radius ever inserted in the grid needs (`SpatialGrid` never lowers it), so one big unit widens every unit's search a little.
- Reduced units have no body, so nothing but their path keeps them out of buildings and piles: a crowd's push can move one into a wall's footprint, where it walks on through. With the CharacterBody3D, 1–3 of 100 gatherers at a full mine got stuck against its wall this way ([performance](performance.md#known-limits)); since the movers, none have in three runs.

## Implementation notes

- `autoload/units.gd`; unit side in `units/unit.gd` (`set_type`, `act`, `_act_full`, `_act_reduced`, `_steer`, `_bend`, `set_detail`, `_attach_body`, `_detach_body`, `_park`, `_unpark`, `reset`); types in `units/unit_type.gd` (`UnitType`), `factions/faction.gd` (`Faction`) and `units/unit_identity.gd` (`UnitIdentity`); the push in `world/spatial_grid.gd` (`separation`); the Full mover's velocity and turning in `user/controllers/unit_controller.gd` (`UnitController`).
- Stats for the harness: `busy_usec`, `transitions`, `transition_usec`, `spawn_usec`, `spawned`, `reused`, `counts()`.
- Harness: `--test-detail`, `--test-spawn`, `--test-select`, `--test-types`, `--spike=N`, `--no-detail`, `--no-separation`, `--separation-ticks=N`, `--camera=near` with `--dense-site=N`.

## Related

- [Scheduler](scheduler.md)
- [Spatial grid](spatial-grid.md)
- [Pathing](pathing.md)
- [Heightmap](heightmap.md)
- [Performance](performance.md)
- [Unit types](../gameplay/unit-types.md)
