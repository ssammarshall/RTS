# Performance

**Status:** In progress (Phases 0–2 done, 2026-10-09)
**Roadmap phase:** 0–2 (foundation), then a rule for every phase after

## Summary

The game needs big maps with thousands of entities, each running its own schedule, logic and physics, on **lower-end PCs**. That can't be patched in later, so the first phases build the foundation and every later phase follows the rules below.

**Phase 0 (measured 2026-09-27).** The stress test lives in `benchmarks/`. Today's code costs ~277 ms per physics step at 3,000 units, about 40× the budget, with movement the biggest share. Decided: RigidBody3D (direct) for Full AI units, no body + heightmap for Reduced/Dormant, the callback controller for the player's unit; 30 physics ticks with interpolation and a step cap of 2, applied with the Phase 2 movement switch (Phase 2 kept 60 ticks with the step cap instead: by then 30 ticks measured worse). With that mover at 3,000 units the average frame is already 4.8 ms; the remaining gap is the step itself (10.9 ms, needs ~6), which Phase 1 addresses.

**Phase 1 (done 2026-09-30).** Central scheduler with due times and a per-tick time budget, units split into act and think with their own path follower, route sharing, detail levels, and unit pooling. 3,000 gathering units off screen now run at 2.2 ms average, 6.5 ms worst frame (the step went from 262 to 3.8 ms), and spawning 500 at once no longer spikes. The off-screen cost is ~2.4 ms per step against 1 ms, accepted for Phase 1. The on-screen target moved to Phase 2, because it needs the new mover. See [Phase 1 results](#results-2026-09-30).

**Phase 3 (checked 2026-10-11).** The swap modes added a far ring (units in view beyond 200 m are Dormant and fade out), which took a ground-level view of a full base from 11.97 / 32.7 / 35.5 ms to 2.18 / 8.98 / 9.82 ms. 3,000 gathering units meet the dev-machine margin on `crowd500` (2.47 / 9.31 / 10.9 ms) and on the ground-level camera with a controlled unit (2.16 / 6.62 / 8.81 ms); swap flights, even across the map, stay under 11.2 ms. See [camera and control](../gameplay/camera-and-control.md#build-order-1).

**Phase 4 (done 2026-10-13).** Navigation: path queries search only the tiles around each leg and run on worker threads, big orders are handed out over ticks, and a re-bake re-paths only what it touches. 500 units ordered at once get their orders and paths within 0.2 s with no frame over 16.6 ms (the census: paths over 8.3 s and a 23.3 ms frame). 3,000 gathering units still meet the dev-machine margin on `crowd500` (2.73–2.97 / 8.89–10.56 / 12.7–16.7 ms) and `third` (2.36–2.50 / 8.30–9.07 / 12.9–19.5 ms), counted as met. Full gatherers trail Dormant ones by 7.4% (accepted for Phase 5's work spots). Found: the laptop GPU throttles after 2–3 minutes of uncapped frames, so frame times are judged from short runs ([How to measure](#how-to-measure)). See [Navigation](../gameplay/navigation.md#phase-4).

**Phase 2 (done 2026-10-09).** One act loop, a spatial grid, no per-unit `Area3D` or avoidance, then the movers: the unit is a `Node3D` with a pooled RigidBody3D only while Full, no body while Reduced or Dormant, at 60 ticks with a step cap of 2 (30 ticks with interpolation was measured and dropped). Unit types and factions are data, units draw one 492-triangle mesh, and Dormant gatherers make whole trips in one think each. 3,000 gathering units with ~500 on screen run at 2.5–2.8 ms average frame (Phase 1: 149 ms at 500 on screen), and the off-screen units add 0.7 ms per step. The near camera (500 Full units at one site) misses the margin's p99, accepted for Phase 2. See [Results](#results-2026-10-09).

## Targets

| | Target |
|---|---|
| Units on screen | **500** |
| Units on the map | **3,000** |
| Frame rate | 60 fps: average frame ≤ 16.6 ms, p99 ≤ 20 ms, no single frame > 33 ms (including spawning 500 units at once) |
| Hardware | Lower-end PCs, within reason (low-end target: see open questions) |
| Dev machine | ASUS ROG Zephyrus M16: i9-13900H (14 cores / 20 threads), RTX 4070 Laptop, 16 GB RAM, 4K 60 Hz display |
| Dev machine margin | There's no low-end machine to test on, so the dev machine must pass with **half the frame budget**: at 3,000 units, average ≤ 8.3 ms, p99 ≤ 10 ms, no frame > 16.6 ms. A low-end CPU is roughly 2–3× slower. **GPU:** the dev machine's GPU time stays ≤ 4 ms per frame at 1080p, so a GTX 1650-class GPU (about 4× slower) holds 60 fps (decided 2026-10-02). |
| Polygons | Kept low for now; this will be raised later, so GPU techniques still matter (the unit capsule: 492 triangles with LODs, Phase 2 scope 11) |

These are starting numbers. Update them here when they change.

## The rules

Every feature must follow these. If one has to be broken, write down why in that feature's doc.

1. **Measure first.** No optimization without a profiler capture or stress-test result showing it matters, and none shipped without a before/after number.
2. **Nothing thinks every frame by default.** Split unit work into **act**, which runs every frame and is cheap (steer, move), and **think**, which is slow and scheduled (decisions, searches, retargeting, repathing). Only *act* is allowed in `_physics_process`.
3. **No per-entity `Timer` nodes.** Scheduled work goes through the central scheduler so it's spread across frames. Timers started together fire together and cause spikes.
4. **Cost follows the unit's situation, not its type.** Every unit has a simulation detail level (Full / Reduced / Dormant). Unit type can only set a minimum.
5. **No searching every entity.** Neighbor, nearest-resource and "what's here" queries go through the spatial partition, not loops over everything and not one `Area3D` per unit.
6. **Keep unit data separate from how it's displayed.** A unit's state and logic must not depend on its node or physics body existing, so a unit can go Dormant with no body and crowds can later move to direct `RenderingServer` / `PhysicsServer3D` handling.
7. **Types are data.** Factions, subfactions and unit types are `Resource`s (Type Object / Flyweight), not subclasses.
8. **Delay what can wait.** Non-urgent events (UI refresh, stats, re-baking) are queued and spread out instead of being handled immediately.
9. **Only recompute what changed.** Formation offsets, paths and navigation tiles are only recalculated when something they depend on has changed (dirty flag).
10. **Pool anything created and destroyed often.** Projectiles, effects, corpses, spawned units.

## CPU

### Update scheduler (think / act)

- One central scheduler owns all *think* updates. Every unit is registered with it; none use their own timer.
- **Time slicing (decided 2026-09-27):** tasks run on the tick they're due, and each tick stops once a time budget is used; the rest run next tick, late. Design in [Phase 1](#scheduler).
- **Per-job think rates:** e.g. a gatherer walking a known route thinks rarely, while a unit in combat thinks often. The rate is part of the job/command, and the detail level scales it. In Phase 1 each command says when it next needs to think, and events (arrival, finished interaction) wake the unit.
- New units get a random starting offset so they don't all think on the same frame.
- Pattern: *Update Method*, with the "everything updates every frame" problem from Nystrom's chapter in mind.

### Simulation detail levels

| Level | When | Think rate | Movement | Physics | Animation |
|---|---|---|---|---|---|
| **Full** | On screen and near the camera, in combat, player-controlled | Fast | Every frame | Full body | Full |
| **Reduced** | On screen but far, or just off screen | Slow | Simplified / terrain snapped | Cheap or none | Reduced / low rate |
| **Dormant** | Far off screen, idle or on a known loop | Very slow | Jumps along its route on a timer; a gatherer on its loop makes whole trips, one think each (Phase 2 scope 12) | **None** (body removed from the physics space) | None |

- **Planned: Simulated, a fourth level** (decided 2026-12-28, Phase 11). It applies to a whole region the player isn't in or near, not to a unit: no unit nodes, only group totals and notable units, with output worked out from rates and time away. See [Regions](../gameplay/regions.md#loaded-and-simulated-decided-2026-12-28).
- Detail levels are re-evaluated on the scheduler, not every frame.
- The player-controlled unit is always Full. Unit types can set a minimum level (see [Unit Types](../gameplay/unit-types.md)).
- A Dormant gatherer still has to produce the right resources over time. The result should be the same, just calculated coarsely.

### Unit movement: CharacterBody3D vs RigidBody3D vs no body

**Decided 2026-09-18 from the Phase 0 benchmark. See [Movement decision](#movement-decision-decided-2026-09-18).**

Current: `Unit extends CharacterBody3D`, calling `move_and_slide()` every physics frame, plus gravity and an `Area3D` for interaction.

Proposed: replace it with a `RigidBody3D` and a hand-coded controller (a strong prototype already exists).

| | CharacterBody3D (`move_and_slide`) | RigidBody3D (forces) | No body (terrain snap + steering) |
|---|---|---|---|
| How it works | Several shape casts per call, run one unit at a time from script on the main thread | The solver handles all bodies together in native code; script only applies forces | Sample terrain height; separation from the spatial grid |
| Cost per unit | Script → engine call plus up to `max_slides` casts, every frame | Low script overhead; **cost grows with contacts** | Cheapest |
| Idle units | Still cost if `move_and_slide` is called | Sleep for free | Free |
| Crowds touching each other | Fine, since it's all kinematic | **Expensive and jittery**: every touching pair is a contact to solve, and units shove each other | Handled by steering |
| Control precision (paths, formations) | Exact | Needs tuning (overshoot, drift) | Exact |
| Best for | Middle ground | Player-controlled unit, combat knockback, physical interactions | Reduced / Dormant crowds |

**Recommendation:** don't pick one body type for all 3,000 units. What's expensive is having 3,000 *active* bodies, whatever kind they are.

- **Turn off unit-vs-unit physical collision in every case** (the `UNIT` layer doesn't collide with `UNIT`). Keep units apart with separation steering from the spatial partition instead. This removes the biggest RigidBody cost (crowd contacts).
- **Use the RigidBody3D controller for Full-detail units** (and always for the player-controlled unit), where physical feel matters.
- **Reduced / Dormant units have no active body.** They're terrain-snapped or removed from the physics space entirely, and get their body back when promoted to Full.
- The project uses **Jolt** (switched 2026-09-18): it handles large numbers of bodies better and runs work on multiple threads.

**Benchmark it (Phase 0):** the same stress scene with 3,000 units on a gatherer loop, run three ways (CharacterBody3D / RigidBody3D / no body), with unit-unit collision on and off, on Jolt.

### Spatial partition

- A uniform grid over the map, one per map, reusing or aligned with `NavGrid` tiles where it makes sense.
- Entities register their cell and update it only when they cross a cell boundary.
- It replaces:
  - The per-unit `Area3D` interaction areas (3,000 extra physics objects with overlap monitoring)
  - `FlockAgent` neighbor lists
  - The gatherer's nearest spawn/building searches
  - Selection box queries
  - Later, detail-level distance checks and combat targeting
- Pattern: *Spatial Partition*.

### Using PhysicsServer3D / RenderingServer directly

- The long-term path for crowds: a unit becomes a data record plus a server RID (render instance, optional physics body), with no node in the scene tree.
- **Costs of doing it:** no signals, `Area3D`s or node-based raycast selection, and more code to write and debug. Selection and interaction have to go through the spatial partition (which rule 5 already requires).
- **What to do now:** follow rule 6 so switching later is a change to how units are displayed, not a rewrite. Don't go server-direct until the Phase 0 profile shows node overhead is the bottleneck.

### Navigation at scale

See [Navigation](../gameplay/navigation.md). In short:
- Use native pathfinding (`NavigationServer3D` queries, `AStarGrid2D`) over GDScript A*. **Phase 4 scope 3 (built 2026-10-11):** navmesh queries search only the tiles around their leg, grown by 48 m (`PathQuery`): a 25 m gatherer leg 1.36 → 0.09 ms, long legs 2.3 → 1.1 ms, and 500 units ordered at once have their paths in 1.6 s instead of 8.3 s.
- **A navigation map build takes ~0.8 s on a worker thread** (Godot checks each of ~17,800 free tile-border edges against every other), so a re-bake reaches the map ~1 s later. Never put it on the main thread (`map_use_async_iterations` off froze each re-bake's frame for 820 ms). After start-up it can settle with seams unjoined, so `NavGrid` makes it build once more ([NavGrid](nav-grid.md#seams-joined-after-start-up-found-2026-10-11-fixed-2026-10-12)).
- Consider flow fields when many units share a destination. Not in Phase 4: move orders give each unit its own spot; revisit with Phase 7's attack orders.
- ~~Time-slice path requests through the scheduler.~~ **Path queries run in a once-per-tick batch on worker threads** (Phase 4 scope 5, 2026-10-12): 500 units ordered at once have every path 0.03–0.05 s later. **Each worker thread running GDScript slows the main thread** in this build (spawns cost 87 µs alone, 196–227 µs alongside 4 query threads; probably shared engine locks), so a batch gets one thread per 128 queries, up to 4. Measure the main thread whenever work moves to threads.

## GPU

- **Draw calls and shadows matter more than polygon count.** Low poly alone won't carry 500 on-screen units.
- **Unit meshes: one mesh and one surface per unit, low poly with LODs** (Phase 2 scope 11). Every unit is drawn in the depth prepass, the colour pass and each shadow cascade it's in, so its triangles count several times over. Godot already draws identical meshes with one material together.
- **Keep unit materials on one shader variant.** A material that needs a new variant (vertex colours, say) is built the first time an object gets it: ~12 ms once, mid-game if it first appears then.
- **`MultiMeshInstance3D`** for trees, rocks and props now, and for crowds of identical units later (through `RenderingServer`).
- **Visibility ranges (HLOD) and mesh LOD** for everything placed on the map.
- **Units fade out at the far ring** (200 m, Phase 3 scope 7; [Units](units.md#detail-levels)): a visibility range with a self fade. A unit in the fade band is drawn in the transparent pass, one draw call each (draw calls ~112 → 146–390 on the ground-level camera), with no GPU cost measured and no hitch when the first one fades. Ground level with terrain to the horizon: 1.3 ms GPU.
- **Shadows:** limit shadow distance; small props don't cast shadows.
- **Animation:** skeletal animation for hundreds of units is CPU-heavy. The later fix is vertex animation textures for Reduced-level units.
- **Occlusion culling** only if the terrain actually blocks the view. Measure first.

## Game Programming Patterns (Nystrom) map

| Pattern | Used for |
|---|---|
| Update Method | Think/act split, central scheduler, time slicing |
| Component | Third-person controller (attached only while controlled), movement types, jobs |
| Type Object | Factions, subfactions, unit types as data |
| Flyweight | Shared stats and meshes per unit type (`ItemData` already works this way) |
| Spatial Partition | Neighbors, nearest searches, selection, targeting |
| Object Pool | Projectiles, effects, corpses, spawned units |
| Event Queue | `SignalBus`, with non-urgent events delayed |
| Dirty Flag | Formation offsets, paths, navigation tiles |
| State | Jobs and commands (already in use) |
| Data Locality | **Mostly not available in GDScript**, which doesn't control memory layout. The GDScript version is fewer nodes and plain arrays; beyond that, move hot loops to C++ (GDExtension). |

## Stress test (Phase 0)

Everything lives in `benchmarks/`, which is not committed. The scene is `benchmarks/map_stress_test.tscn`.

### Scene

- **Gathering sites:** one pre-built mine and several stone piles each, with **100 units per site**. Sites are far enough apart that crowds don't get stuck on each other. 3,000 units = 30 sites.
- **Resources and capacity are unlimited by default**, so units keep moving for the whole run. A toggle switches back to the real economy (depletion, full mines, waiting).
- Units are spawned at runtime, added to `User.available_units`, and given their job through `Building.assign_worker`. Placement uses a fixed random seed so every run is the same.

### Control panel

One click takes the scene from empty to units gathering.

- **Spawn buttons:** 100 / 500 / 1,000 / 3,000. Each spawns the units, assigns jobs and starts gathering. There's also **Clear all**.
- **Spike test:** spawn 500 units in one frame and report the worst frame. Since Phase 1 the spawns go through `Units.spawn()`'s queue.
- **Variant options:** unit movement (current / CharacterBody3D / RigidBody3D / no body), unit-vs-unit collision on/off (benchmark variants), separation on/off.
- **Camera presets:** about 500 units on screen, empty ground (simulation cost only), and an overview.
- **Record:** warm up for 5 s, record for 30 s, save the results to a CSV in `user://benchmarks/`.
- Command-line options for the same settings (`-- --units=3000 --variant=rigid --record`), so runs can be repeated without clicking.

### Readout

FPS, frame time, process and physics time, draw calls, objects, primitives, active physics objects and collision pairs, navigation agents, node count, and total and on-screen unit counts.

Godot's `TIME_PROCESS` and `TIME_PHYSICS_PROCESS` monitors are **the longest process pass and the longest single physics step of the previous second**, updated once a second. They aren't per-frame times, so the readout and CSV label them "max".

### Results

- `user://benchmarks/results.csv` (on Windows: `%APPDATA%\Godot\app_userdata\RTS\benchmarks\`): one summary row per run with average / p50 / p95 / p99 / worst frame, averages of the monitors, on-screen units, camera, build type, window size, and `pass_target` / `pass_margin` against the targets above.
- One `<timestamp>_<label>.csv` per run with every frame, for graphs.
- The camera is locked during a run. If it was moved after picking a preset, the run is labelled `manual`.

### Command line

```
godot --path . res://benchmarks/map_stress_test.tscn -- --units=500 --camera=crowd --record
godot --path . res://benchmarks/map_stress_test.tscn -- --spike=500 --camera=empty
```

Render options (Phase 2 scope 11): `--no-shadows`, `--shadow-distance=M`, `--shadow-splits=1|2|4`, `--no-ssao`, `--no-glow`, `--no-fog`, `--no-unit-shadows`, `--unit-mesh=RADIALxRINGS|res://MESH`, `--freeze` (render only after the warmup), `--screenshot=PATH`, `--camera=close`.

Options: `--units=N`, `--camera=crowd|empty|overview`, `--record`, `--spike=N`, `--warmup=S`, `--duration=S`, `--ticks=N`, `--real-economy`, `--no-separation`, `--separation-ticks=N`, `--no-unit-collision` (benchmark variants), `--split-timing`, `--label=TEXT`, `--stay` (don't quit when done). Add `--headless` for CPU-only runs.

`bash benchmarks/run_baseline.sh` runs the whole baseline matrix.

### Frame breakdown

Every run also records where the frame went:

- **Markers:** two nodes run first and last in every physics step and every process pass (priority ±1,000,000). They split the frame into:
  - **Physics block:** all physics steps in the frame.
  - **Physics scripts:** every node's `_physics_process`, including `move_and_slide` and `NavigationAgent3D` internals.
  - **Physics other:** everything else in the block: the Jolt step, area overlap signals, the navigation server, and the message queue.
  - **Process scripts.**
- **Render time:** CPU and GPU render time come from `RenderingServer.viewport_set_measure_render_time`.
- **Per-step columns:** `step_ms` and `step_scripts_ms` average over physics steps rather than frames, since the number of steps per frame changes.
- **Throughput:** `stone_per_game_sec` counts stone deposited per second of **game** time, so a variant that's faster but stops units working shows up.
- **Unit options** (panel checkboxes or command-line flags, applied at spawn):
  - ~~**Avoidance off.**~~ Avoidance is gone since Phase 2 scope 6.
  - ~~**Unit areas off.**~~ The unit `Area3D` is gone since Phase 2 scope 5.
  - **Unit collision off** (benchmark variants only): the variant's bodies are put on the `UNIT` layer and only mask `WORLD`. `Unit` has been there since Phase 2 scope 6.
  - **Separation off** (since Phase 2 scope 6): pushes stay zero, so units walk through each other.
- **Split timing:** each unit's own `_physics_process` is turned off, and the harness runs the same six lines itself, timing gravity, path following, `Job._update`, `command.execute` and `move_and_slide` separately. The step cost matched the normal run (27.4 vs 26.9 ms at 500 units).

### How to measure

- Report **average, p95, p99 and worst** frame time, not just FPS.
- Use a 1920×1080 window with vsync off and no FPS cap for recorded runs. The display is 4K, and rendering at 4K would mostly measure pixel count instead of unit cost.
- Run on AC power in the same laptop power mode every time, with other apps closed (only about 4 GB of RAM is free).
- Don't use the profiler during recorded runs because it adds overhead. Take profiler captures in separate runs.
- The laptop GPU clocks down when it's mostly idle, so GPU time measured at low frame rates reads 2–4× too high. Use `--freeze` for render-only GPU numbers.
- **The laptop GPU throttles after 2–3 minutes of uncapped frames** (~85 °C, ~2,200 → ~1,850 MHz; found 2026-10-13). The CPU then waits on it and p99 drifts up (3,000 gatherers on the empty camera: 5.4 ms after 60 s, 10.0 ms after 240 s) though nothing in the game grows. Judge frame times from short runs (the recorder's 5 s warmup and 30 s) or a test's first minutes; `--test-age` prints frame times and engine counts every 30 s, and `nvidia-smi` shows the clocks.
- Write down whether each run is from the editor or an exported build. During development all runs use the editor build.

### Runs

1. **Baseline:** current code as-is, 100 / 500 / 1,000 / 3,000 units, with both the on-screen and empty-ground cameras, plus the spike test.
2. **Tick rate:** 60 / 30 / 20 ticks, with and without physics interpolation, on the current `Unit` at 500 and the chosen mover at 3,000; plus `max_physics_steps_per_frame` at 8 / 4 / 2 / 1. Harness flags: `--ticks=N`, `--interpolation`, `--max-steps=N` (`benchmarks/run_ticks.sh`). The timing bugs are fixed first, because both depended on the tick rate.
3. **Movement benchmark:** the three movement variants below, each with unit-vs-unit collision on and off where it applies, and avoidance on/off as a separate test.
4. **Decision:** record the chosen movement approach in [Unit movement](#unit-movement-characterbody3d-vs-rigidbody3d-vs-no-body) and in the roadmap.

### Movement variants

These are test-only units in `benchmarks/`. The real `Unit` stays unchanged until Phase 2.

What all variants share, so only the body type differs:
- Paths come from `NavigationServer3D.map_get_path`, queried once per leg, with no avoidance.
- Units have no per-unit `Area3D`. Arrival is a distance check.

| Variant | Movement |
|---|---|
| CharacterBody3D | `move_and_slide()` along the path |
| RigidBody3D | A **new controller written from scratch**, using `Actor` / `MovementHandler` from [SinglePlayerHorror](https://github.com/ssammarshall/SinglePlayerHorror) as a guide: `apply_central_force` plus a speed clamp and friction in `_integrate_forces`. It leaves out the six `RayCast3D`s per actor (ground, crouch, step, step height, wall, vault; that's 18,000 raycasts per tick at 3,000 units) and the per-actor `Input` polling. The ground check is decided while building the prototype. |
| No body | Position is moved directly, and the height comes from the heightmap |

**What happens after the benchmark:** once the RigidBody3D prototype works in `benchmarks/`, the controller moves to `user/controllers/`. If the new unit ends up extending `RigidBody3D`, the rest of the prototype's movement code is reused for it too.

### Movement results, part 1: CharacterBody3D vs no body (2026-09-18)

**How the variants work** (`benchmarks/movement/`): same scene, sites and gathering loop as the baseline, but with a simplified gatherer. It skips the pickaxe breaking every 10 trips; units start by walking to the mine as before.
- `BenchAgent`: plain data per unit (state, path, target, carried stone). No logic lives on the node, following rule 6.
- `BenchSwarm`: one loop over all agents per physics tick, in three passes:
  - **Steer** (act, every tick): follow the path and flag arrivals.
  - **Think** (only agents that arrived or finished gathering): gather or deposit, pick the next target, get a path.
  - **Move** (act): the mover applies the velocity.
- **Shared routes:** gatherers at one pile share the pile→mine and mine→pile paths, queried once each (rule 9; see [path query cost](../gameplay/navigation.md#measured-path-query-cost-phase-0-2026-09-18)). The first walk from the spawn point is a straight line.
- **Movers:**
  - `CharacterMover`: `CharacterBody3D` + `move_and_slide`, called from the swarm loop instead of a per-unit `_physics_process`.
  - `NoBodyMover`: a plain `Node3D` whose transform is set directly, with height from the heightmap.
  - Both use the same capsule and nose meshes as the current unit, with one shared material.
- Select with `--variant=current|character|nobody` or the panel's Movement picker. `--no-shared-paths` turns route sharing off.

**Per physics step** (split timing on, crowd camera; "move" is the mover alone):

| Variant | Units | Step | Steer | Move | Frame avg / p99 / worst | Stone per game s |
|---|---|---|---|---|---|---|
| Current `Unit` (baseline) | 500 | 26.9 ms | — | — | 221 / 299 / 304 ms | ~700 |
| Current `Unit` (baseline) | 3,000 | 277 ms | — | — | 2,621 / 5,261 / 5,261 ms | — |
| CharacterBody3D, collision on | 500 | 19.5 ms | 0.5 ms | 17.8 ms (36 µs/unit) | 157 / 198 / 201 ms | 51 (jammed) |
| CharacterBody3D, collision on | 3,000 | 139 ms | 3.3 ms | 136 ms (45 µs/unit) | 1,114 ms | 147 (jammed) |
| CharacterBody3D, collision off | 500 | 10.2 ms | 0.5 ms | 8.2 ms (16 µs/unit) | 4.5 / 13.5 / 16.6 ms | 790 |
| CharacterBody3D, collision off | 1,000 | 17.6 ms | 1.0 ms | 15.1 ms (15 µs/unit) | 143 ms (catch-up spiral) | 1,684 |
| CharacterBody3D, collision off | 3,000 | 52.5 ms | 3.1 ms | 45.8 ms (15 µs/unit) | 423 ms | 4,031 |
| **No body** | 500 | 2.4 ms | 0.55 ms | 0.54 ms (1.1 µs/unit) | 2.5 / 5.1 / 6.6 ms | 1,466 |
| **No body** | 1,000 | 3.1 ms | 0.9 ms | 1.0 ms (1.0 µs/unit) | 3.0 / 6.2 / 7.7 ms | 2,981 |
| **No body** | **3,000** | **8.1 ms** | 2.9 ms | 3.0 ms (1.0 µs/unit) | **4.8 / 11.4 / 13.1 ms** | 9,025 |
| No body, no shared paths | 3,000 | 46.6 ms | 3.3 ms | 3.1 ms | 376 ms | 8,030 |

**Spawning 500 units in one frame:**

| Variant | Spawn call | Worst frame after |
|---|---|---|
| Current `Unit` | 41.6 ms | 333 ms (catch-up spiral) |
| CharacterBody3D, collision off | 11.0 ms | 19.9 ms |
| No body | 7.9 ms | 14.6 ms |

- **No-body movement at 3,000 units passes the 60 fps target** (average 4.8 ms, p99 11.4 ms, worst 13.1 ms) and almost passes the dev-machine margin (it misses p99 ≤ 10 ms by 1.4 ms). The step is about 34× cheaper than today's units. Frames that contain a physics step are the slow ones; at about 200 fps most frames have none.
- **`move_and_slide` costs about 15 µs per unit even with nothing to collide with** except terrain and buildings, and 36–45 µs with unit collision on. At 1,000 units and up, CharacterBody3D alone falls into the catch-up spiral.
- **Unit-vs-unit collision without avoidance jams gatherers** (51 stone per game second instead of 790), as in the baseline. Collision between crowd units should stay off (Phase 2: separation steering instead).
- **GDScript is now the limit for no-body units.** Steering and moving cost about 1 µs per unit each, so about 6 ms per step for 3,000 units, and the rest of the step is Jolt and other overhead with nothing moving. Ways to cut it: steer on a schedule instead of every tick (Phase 1), move only units on screen every tick (Reduced / Dormant detail levels), or move the loop to C++ (GDExtension) or a `MultiMesh`.
- **Path queries have to be shared or scheduled.** Without shared routes, 3,000 no-body units spend 38 ms per step on about 29 queries.
- **No-body units walk through each other and through small obstacles.** The piles aren't cut out of the navigation mesh, so units walk into them until they arrive. Fine for Reduced / Dormant units; Full-detail units near the camera need separation steering or a body.

### Movement results, part 2: RigidBody3D (2026-09-18)

**The controller** (`benchmarks/movement/`, written from scratch with SinglePlayerHorror's `Actor` / `MovementHandler` as a guide):
- `RigidMoveController` (RefCounted, no scene code): moves the horizontal velocity toward `desired_velocity` at a capped `acceleration` (80 m/s²) and `braking` (120 m/s²). That's a capped force, so it doesn't overshoot the way push-then-clamp can. It clamps to `max_speed`, has no control in the air (`air_control`), and turns by setting angular velocity from `desired_yaw`. **Moves to `user/controllers/` and is renamed `unit_controller` during the RigidBody3D unit refactor (Phase 2) or the movement work, whichever comes first.** *(Moved in Phase 2 scope 8: `UnitController`.)*
- `RigidUnitBody`: a `RigidBody3D` that runs the controller in `_integrate_forces`, like `Actor`. It locks X/Z rotation, uses a frictionless physics material, and checks the ground with the heightmap or one raycast. This is the form the player-controlled unit would use.
- `RigidMover`: **callback** mode uses `RigidUnitBody`. **Direct** mode computes the same velocity in the swarm loop and sets `linear_velocity`, so no script callback runs per body, and it skips idle units so they can sleep.
- Variants: `--variant=rigid` (callback) and `--variant=rigid-direct`. `--rigid-ground=ray` switches to the raycast ground check.

| Variant | Units | Step | Swarm move | Rest of physics | Frame avg / p99 / worst | Stone per game s |
|---|---|---|---|---|---|---|
| RigidBody3D callback, collision off | 500 | 2.0 ms | 0.2 ms | ~1 ms | 2.7 / 6.5 / 9.1 ms | 930 |
| RigidBody3D callback, collision off | 1,000 | 2.9 ms | 0.5 ms | ~1.5 ms | 3.7 / 9.4 / 11.2 ms | 1,814 |
| RigidBody3D callback, collision off | 3,000 | 15.2 ms | 1.7 ms | 10.4 ms | 131 ms (catch-up spiral) | 5,192 |
| RigidBody3D direct, collision off | 1,000 | 4.2 ms | 1.8 ms | ~1.5 ms | 3.4 / 8.3 / 10.6 ms | 1,849 |
| RigidBody3D direct, collision off | 3,000 | 11.3 ms | 5.5 ms | 2.6 ms | 18.9 / 33.6 / 36.7 ms | 5,189 |
| RigidBody3D callback, collision on | 500 | 2.0 ms | 0.2 ms | ~1 ms | 2.8 / 6.4 / 11.2 ms | 456 |
| RigidBody3D callback, collision on | 3,000 | 15.8 ms | 1.7 ms | 10.9 ms | 140 ms (catch-up spiral) | 3,104 |
| RigidBody3D callback, raycast ground | 3,000 | 19.8 ms | 1.7 ms | 14.8 ms | 177 ms (catch-up spiral) | 5,052 |

Spawning 500 RigidBody3D units in one frame: 15.3 ms spawn call, 18.4 ms worst frame (passes). The empty camera gives the same step cost as the crowd camera, for both RigidBody3D and no body.

- **Jolt itself is cheap:** about 2.6 ms per step for 3,000 moving bodies (direct mode, collision off).
- **The per-body `_integrate_forces` callback costs about 2.5 µs per body** (about 7.5 ms per step at 3,000). That's fine for a handful of controlled units, too much for a crowd. Direct mode avoids it.
- **Unit-vs-unit collision barely changes the step cost in Jolt, but halves throughput** (456 vs 930 stone per game second at 500) because bodies shove each other at piles and the mine.
- **The raycast ground check adds about 1.5 µs per unit** over the heightmap (+4.6 ms per step at 3,000).
- **RigidBody3D units are slower gatherers than no-body units** (5,190 vs 9,025 stone per game second at 3,000). They go around piles and buildings and slow down on slopes instead of passing through.

### Movement decision (decided 2026-09-18)

Per unit per physics step at 3,000 units, collision off, GDScript:

| | Current `Unit` | CharacterBody3D | RigidBody3D callback | RigidBody3D direct | No body |
|---|---|---|---|---|---|
| Cost | ~90 µs | ~17.5 µs | ~5 µs | ~3.8 µs | **~2.7 µs** |
| 3,000 units at 60 fps | no | no | no (just over) | no (close) | **yes** |

**Decision:** the three-tier setup from [Unit movement](#unit-movement-characterbody3d-vs-rigidbody3d-vs-no-body), now backed by numbers:
1. **Reduced / Dormant units: no body**, with the heightmap for height. It's the only variant that hits 60 fps at 3,000 units in GDScript.
2. **Full-detail AI units** (near the camera, in combat): **RigidBody3D in direct mode**, driven from the central loop. About 1.9 ms per step for 500 units.
3. **The player-controlled unit: RigidBody3D with `RigidUnitBody` / `_integrate_forces`**, which gives the best physical feel. The callback cost only matters in bulk. *(Reversed in the Phase 3 design, 2026-10-09: the controlled unit drives its pooled body in direct mode from the act loop. Both compute the same velocity from the same inputs once per tick, so the callback adds a body type without changing the feel; it stays the fallback. See [camera and control](../gameplay/camera-and-control.md#decisions-2026-10-09).)*
4. **Drop CharacterBody3D.** It's 4–5× the cost of RigidBody3D direct and spirals at 1,000 units.
5. **Unit-vs-unit collision off for every AI unit**, with separation steering from the spatial partition (Phase 2). Collision barely costs step time in Jolt, but it halves gathering throughput.
6. **Ground check from the heightmap** for AI units; a raycast is fine for the player-controlled unit.

**Rough budget with this setup:** 500 Full-detail RigidBody3D units (~1.9 ms) + 2,500 no-body units (~6.8 ms) ≈ 8.7 ms per step. That meets the 60 fps target with one step per frame, but not the half-budget margin. Getting there is Phase 1's job: steer on a schedule instead of every tick, lower tick rates for Reduced / Dormant units, and possibly moving the crowd loop to C++.

### Heightmap

A height grid baked from the terrain once. It helps both the test and the game:
- **Terrain snap** for the no-body variant and later for Reduced / Dormant units, with no physics queries.
- Cheap height lookups for the camera, building placement, and later slope costs in navigation and the minimap.
- The terrain collision could later become a `HeightMapShape3D`, which is much cheaper for physics than the current `ConcavePolygonShape3D`.

**How it works:** the heightmap is a grid of heights, one per metre (2001×2001 points for the 2,000 m map). To get the height anywhere, `height_at(x, z)` finds the four grid points around the position and blends them by distance (bilinear interpolation). That's four array reads and three lerps, with no physics involved.

**Built (chunk 4):**
- `benchmarks/heightmap.gd`: `Heightmap` resource with `origin`, `cell_size`, `width`, `depth`, a flat `PackedFloat32Array` of heights, and `height_at(x, z)`. *(Moved to `world/terrain/heightmap.gd` in Phase 2 scope 7: [Heightmap](heightmap.md).)*
- `benchmarks/stress_heightmap.gd`: the baker. It finds the terrain's size from its collision shape, casts one ray straight down per grid point (spread across frames), fills any missed points from their neighbours, and saves `benchmarks/terrain_heightmap.res` (about 16 MB) plus `terrain_heightmap_preview.png` (bright is high, dark is low). Run it with the panel's Heightmap → Bake / Test buttons, or `--bake-heightmap --test-heightmap`. *(Replaced in Phase 2 scope 7: the map rasterizes its collision triangles on a worker thread in 0.3 s; the harness only tests it.)*

**Results (2026-09-18):**

| | |
|---|---|
| Bake time | 7.4 s (2001×2001 rays) |
| Missed rays | 3,889 of 4 million, filled from neighbours; none visible in the preview |
| Mean error vs a raycast | **1 mm** (20,000 random points) |
| Worst error | 0.52 m; 9 of 20,000 points over 10 cm, on steep banks |
| `height_at` (GDScript) | 0.37 µs per call |
| Jolt downward raycast | 1.47 µs per call (terrain only, no units in the scene) |

- **The heightmap is only about 4× faster than a raycast, not the 10–100× I expected.** Jolt raycasts are cheap. For 3,000 units that's about 1.1 ms per step against 4.4 ms. Both are tiny next to `move_and_slide` at 23–27 µs per unit.
- **The heightmap still matters for Reduced / Dormant units:** it needs no physics body or physics space, so it works for units that have been removed from physics, and it could run on a worker thread.
- **1 m is accurate enough to keep.** Units standing on the heightmap would be off by millimetres, except on steep banks.
- Later: the same data could build a `HeightMapShape3D` to replace the terrain's `ConcavePolygonShape3D` collision. That needs its own physics benchmark first.

### Build order

Each chunk is reviewed before the next one starts. Everything stays in `docs/` and `benchmarks/`; no game code changes during Phase 0 except the timing-bug commit.

1. **Harness:** sites, spawn buttons, clear, unlimited-resources toggle, reload, readout. *(built)*
2. **Measurement:** CSV recording, spike test, camera presets, command-line options. *(built)*
3. **Baseline run** and write-up. *(done, see [Baseline](#baseline-2026-09-18))*
4. **Heightmap** baker and sampler. *(done)*
5. **Movement variants:** shared path follower, then CharacterBody3D, RigidBody3D controller, no body. *(done: CharacterBody3D, no body, RigidBody3D callback and direct)*
6. **Tick-rate test** (after the timing-bug commit). *(done, see [results](#tick-rate-interpolation-and-step-cap-2026-09-27))*

### Baseline (2026-09-18)

Current code as-is, editor debug build, 1920×1080 window, 60 physics ticks, Jolt, unlimited resources, 30 s recordings after a 5 s warm-up.

**From 500 units up, every frame hits Godot's limit of 8 physics steps per frame** (`physics/common/max_physics_steps_per_frame`). Each step takes longer than the 16.7 ms it simulates, so the engine never catches up: frame time becomes 8 × the step cost, and game time runs slower than real time. The useful number is therefore **cost per physics step**.

| Units | Avg frame | Worst | Step | Unit scripts / step | Rest of physics / step | Render CPU |
|---|---|---|---|---|---|---|
| 100 | 2.8 ms | 37 ms | 6.5 ms | 4.5 ms | 2.0 ms | 0.2 ms |
| 500 | 221 ms | 304 ms | 26.9 ms | 19.9 ms | 7.0 ms | 0.9 ms |
| 1,000 | 471 ms | 641 ms | 57.5 ms | 41.5 ms | 16.0 ms | 1.2 ms |
| 3,000 | 2,621 ms | 5,261 ms | 277 ms | 222 ms | 55 ms | 3.0 ms |

- **Rendering doesn't matter yet.** The empty camera (no units on screen) gives the same step cost as the crowd camera: 26.8 vs 26.9 ms at 500 units, 262 vs 277 ms at 3,000. Render CPU time is 1–3 ms. Godot reported about 70 draw calls with 480 capsules on screen; check how it counts them when GPU work starts. *(Phase 2 scope 11: Godot draws identical meshes with one material together, so draw calls stay around 50–120 whatever the unit count. `objects` counts each instance once per pass it's drawn in: the depth prepass, the colour pass and each shadow cascade it falls in.)*
- **Unit scripts are about 75% of every step.**
- **To meet the margin target** (8.3 ms average frame at 3,000 units) a step has to cost about 6 ms, which is roughly **2 µs per unit**. Today it's about 55–90 µs per unit, so 30–45× less.

**Where the step goes** (split timing, per physics step):

| | 500 units | 3,000 units | Per unit |
|---|---|---|---|
| `move_and_slide` | 11.6 ms | 81.4 ms | ~23–27 µs |
| Path following (`PathFinder.physics_update`: `get_next_path_position`, rotation, `set_velocity`) | 7.5 ms | 58.6 ms | ~15–20 µs |
| `command.execute` + `Job._update` + gravity | 1.0 ms | 3.5 ms | ~1–2 µs |
| Rest of physics (Jolt, area overlaps, avoidance, signals) | 7.2 ms | 46 ms | ~14–15 µs |

**Turning things off** (500 units, crowd camera). Stone per game second is noisy, because a recording covers only about 18 s of game time, which is one or two trips per unit.

| Options | Step | Scripts | Rest of physics | Stone per game s |
|---|---|---|---|---|
| As-is | 26.9 ms | 19.9 ms | 7.0 ms | ~700 |
| Unit areas off | 23.6 ms | 20.2 ms | 3.5 ms | ~740 |
| Unit collision off | 24.5 ms | 18.7 ms | 5.9 ms | ~760 |
| Areas and collision off | 21.5 ms | 18.3 ms | 3.1 ms | ~815 |
| Avoidance off (collision on) | 43.7 ms | 24.1 ms | 19.6 ms | **~90: units jam** |
| All three off | 22.1 ms | 19.7 ms | 2.4 ms | ~1,400 |

- **Unit Area3Ds and unit-vs-unit collision cost about 20% of the step together**, and both lower throughput because units get in each other's way.
- **Avoidance is only needed because units collide.** With collision on, turning avoidance off jams units: 8× less stone and a slower step from all the contacts. With collision off too, units deliver about twice as much stone as today.
- **Spawning 500 units at once:** the spawn call alone takes 37 ms (about 74 µs per unit), which already breaks the 33 ms worst-frame target. The rest of that spike test is dominated by the slow steps above, so it needs rerunning once steps are fast. Pooling (rule 10) and spreading spawns over several frames are the fixes.
- **Navigation server** (avoidance): the longest per-second pass was about 1 ms at 500 units and 6–7 ms at 3,000.

**What this means for the next phases:**

1. **Movement is the biggest cost.** `move_and_slide` plus path following is about 70% of the step, and chunk 5's movement benchmark decides the replacement. A no-body, terrain-snapped mover removes the collision queries entirely.
2. **Path following belongs in *think*, not *act*.** `get_next_path_position()` every tick for every unit costs about as much as all the non-movement logic combined (Phase 1 scheduler).
3. **Unit areas, unit collision and avoidance go together.** Replacing them with the spatial partition and separation steering (Phase 2) removes about 20% of the step and improves throughput.
4. **Watch the catch-up spiral.** Once a step costs more than its tick, the game falls behind and stays there. The tick-rate test (chunk 6) should also try a lower `max_physics_steps_per_frame`, so a slow moment costs slow motion instead of a multi-second frame.
5. **These numbers are from a debug editor build.** GDScript runs faster in a release export, so passing in the editor means passing in an export. Benchmarks stay on the editor build during development (decided 2026-09-18); an export rerun can come before release.

### Tick rate, interpolation and step cap (2026-09-27)

Editor debug build, 1920×1080, crowd camera, 20 s recordings. "Sim speed" is game time per real second: below 1.00 the game is running in slow motion because steps cost more than they simulate.

**Current `Unit`, 500 units** (step ~27–37 ms whatever the tick rate):

| Ticks | Interp | Avg | p99 | Worst | Steps/frame | Sim speed |
|---|---|---|---|---|---|---|
| 60 | off | 228 ms | 346 ms | 346 ms | 8.0 (capped) | 0.59× |
| 60 | on | 227 ms | 326 ms | 326 ms | 8.0 (capped) | 0.59× |
| 30 | off | 280 ms | 357 ms | 357 ms | 7.8 | 0.92× |
| 30 | on | 291 ms | 362 ms | 362 ms | 7.9 | 0.91× |
| 20 | off | 30 ms | 252 ms | 394 ms | 0.6 | 1.02× |
| 20 | on | 30 ms | 180 ms | 393 ms | 0.6 | 1.02× |

**RigidBody3D direct, unit collision off, 3,000 units** (step ~11–14 ms):

| Ticks | Interp | Avg | p99 | Worst | Sim speed |
|---|---|---|---|---|---|
| 60 | off | 22.5 ms | 44.8 ms | 49.2 ms | 1.00× |
| 60 | on | 27.8 ms | 37.9 ms | 47.4 ms | 1.00× |
| **30** | **off** | **4.8 ms** | **18.7 ms** | **23.3 ms** | **1.00×** |
| 30 | on | 8.9 ms | 23.4 ms | 26.1 ms | 1.00× |
| 20 | off | 4.0 ms | 18.4 ms | 22.4 ms | 0.99× |
| 20 | on | 7.0 ms | 21.3 ms | 24.6 ms | 1.00× |

**`max_physics_steps_per_frame`** (current `Unit`, 500 units, 60 ticks):

| Cap | Avg | p99 | Worst | Sim speed |
|---|---|---|---|---|
| 8 (default) | 226 ms | 327 ms | 327 ms | 0.59× |
| 4 | 113 ms | 158 ms | 158 ms | 0.59× |
| 2 | 60 ms | 85 ms | 86 ms | 0.56× |
| 1 | 31 ms | 44 ms | 47 ms | 0.54× |

**What this says:**

1. **A lower tick rate is worth roughly a halving of frame cost, but only once steps are cheap.** With the chosen mover at 3,000 units, 60 → 30 ticks takes the average from 22.5 to 4.8 ms, because physics then runs 30 times a second instead of 60 while rendering runs free. 20 ticks adds almost nothing (4.0 ms), so **30 is the pick**.
2. **The tick rate cannot rescue slow steps.** With the current `Unit`, 30 ticks is *worse* than 60 (280 vs 228 ms average): each frame still runs 8 steps, and each step costs more than before. At 20 ticks the game finally keeps up, but only because a 37 ms step fits in a 50 ms tick, and frames still average 30 ms. **Don't lower the project's tick rate until the movement switch lands** (Phase 2), or gathering and frames both get worse.
3. **Interpolation costs about 4 ms per frame at 3,000 units** (30 ticks: 4.8 → 8.9 ms average) because every unit's transform is interpolated. It's still well inside budget and it's what makes 30 ticks look like 60. Confirmed by eye at 3,000 units: smooth. Turn it on with the tick-rate switch.
4. **The step cap converts the catch-up spiral into slow motion, as hoped.** At the default 8 a stalled sim gives 226 ms frames; at 1 it gives 31 ms frames at the same 0.54× sim speed. A cap of **2** keeps the game responsive when something goes wrong without pausing the simulation on a single slow frame.
5. **What's left is the step itself.** At 30 ticks, 3,000 units, the frames that run a step still cost 18–23 ms (p99 / worst), against a half-budget target of 10 / 16.6 ms. The step is 10.9 ms and needs to be about 6 ms: that's the Phase 1 scheduler and detail levels, exactly as the baseline predicted.

### Bugs to fix before Phase 0 is done

Found while building the stress test. Each is fixed in its own commit to the game code; details are in the implementation notes.

- [x] Gravity is applied without `delta` (`units/unit.gd:50`). Fixed: `velocity.y -= gravity * delta`, with gravity read once into `Unit.gravity`.
- [x] Gathering takes 1 resource per physics frame, so gather speed depends on the tick rate (`interact_command.gd:36`). Fixed: one interaction every `InteractCommand.INTERACT_INTERVAL` (1/60 s, today's speed). At 500 units, stone per game second: 719 → 716 at 60 ticks (unchanged), 747 → 793 at 30 ticks. The gap is small because walking dominates a trip. The equipped tool sets this interval in Phase 6.
- [x] Carving a building fails silently while nearby navigation tiles are baking (`nav_grid.gd:94`). Fixed: `NavGrid` tracks which tiles are baking and queues one re-bake per tile. Before: 42 "already baking" errors and 30 of 30 mines left uncarved. After: no errors, all 30 carved. The harness no longer waits for baking before it builds.
- [x] The mine's `NearbyResourcesArea` misses piles more than about 1 m below it (`mine.tscn`). Fixed as a stopgap: the cylinder is 40 m tall and centred on the mine (±20 m). With the harness rule relaxed, 11 piles 1.1–2.9 m below their mine were all linked. Phase 2 replaces the area with a spatial-partition lookup.
- [x] `StrategicResource` is shared by every copy of the mine and stone pile scenes (`mine.tscn`, `stone_pile_demo.tscn`). Fixed: both are `resource_local_to_scene`; the harness no longer duplicates them.
- [x] `print` on every gathering trip and when a pickaxe breaks (`interact_command.gd`). Removed in commit `6e99593`.
- [x] Jolt reports `ref_count <= 0` in `jolt_area_3d.cpp` when many units are freed at once. **Engine-side, not our code, and harmless for now** (see notes). It was expected to go with the per-unit `Area3D`; it didn't (Phase 2 scope 5): the buildings' areas still watched unit bodies on layer 1. **Gone since Phase 2 scope 6** (units on the `UNIT` layer): churn, 5 rounds of 500, 0 errors.
- [x] When the scene closes or reloads, the mine's area-exit signals make gatherers re-path units that are already out of the tree (`!is_inside_tree()` errors from `path_finder.gd:67` through `gatherer.gd:143`). Fixed: the `Gatherer` handlers check `_unit_active()` (valid and in the tree) instead of just `_unit`. A 500-unit run now closes with no errors.
- [ ] **Low priority, not a Phase 0 blocker:** 17 objects (11 `Node3D`, 6 `Node`) and 11 resources leak at exit. The count doesn't change with 0 or 100 units, and `map_0.tscn` on its own leaks the same set, so it's something created once and never freed.

**Jolt `ref_count <= 0` (investigated 2026-09-27).** Reproduced with the harness's `--churn` option (spawn 500, wait, clear, repeat): a handful of errors per run, varying run to run. Findings:

- Only the current `Unit` triggers it. The RigidBody3D and no-body variants, which have no per-unit `Area3D`, gave zero errors in the same test.
- It still happens when the unit's area only watches buildings, so it's the unit area against the building areas, not units against each other. The count grows with unit count (about 1 per 100 units cleared).
- Tried and didn't help: turning off `monitoring`/`monitorable` before freeing, removing the unit from the tree first, and spreading the frees over several frames (that made it slightly worse).
- The check is `ERR_CONTINUE(ref_count <= 0)` in Jolt's overlap bookkeeping: an area-exit event arrives for a shape pair whose enter was never counted, so the module skips that one event and continues. Others report it as intermittent in 4.5 ([forum thread](https://forum.godotengine.org/t/untraceable-errors/128567)).
- **Consequence:** a dropped `area_exited` can leave a stale entry in a unit's `nearby_bodies`. It doesn't matter while the units are being freed anyway. Watch for it if a unit ever survives the event.

## Phase 1: scheduler and detail levels

**Designed 2026-09-27, done 2026-09-30.** Built on the current `Unit` (CharacterBody3D); the movers from the Phase 0 decision come in Phase 2. See [Results](#results-2026-09-30).

### Decisions (2026-09-27)

- **Own path follower now.** Units follow their own path array, like the benchmark swarm's steer pass (~1 µs per unit, against 15–20 µs for `PathFinder.physics_update`). The unit's `NavigationAgent3D` stays only as the avoidance agent until Phase 2 turns unit collision off. Phase 2's movers use the same follower. Rejected: steering through `NavigationAgent3D` at think rate (it can't skip waypoints, so Dormant jumps and promotion would need workarounds that Phase 2 deletes), and merging Phases 1 and 2 (one very large phase).
- **Scheduler budget: due times plus a time budget.** A task runs on the tick it's due; each tick stops once the budget is used (2 ms to start) and the rest run next tick, late, with the real time since they last ran. Chosen over a fixed count per tick because think costs are uneven.
- **Route sharing comes in Phase 1** (see [Navigation](../gameplay/navigation.md#open-questions)).
- **The 3,000-unit on-screen target moves to Phase 2.** About 500 on-screen units still run `move_and_slide` at ~20 ms per step (baseline at 500: 26.9 ms, minus ~7.5 ms of path following), over the 16.6 ms budget. Only the Phase 2 mover fixes that.

### Done when

- 3,000 gathering units, empty camera: meets the dev-machine margin (average ≤ 8.3 ms, p99 ≤ 10 ms, worst ≤ 16.6 ms).
- 3,000 units, crowd camera: the ~2,500 off-screen units add ≤ 1 ms per step on top of the on-screen ones.
- Dormant gatherers match Full gatherers' trip time within 5% when nothing is in the Full unit's way (collision and avoidance off). *(Changed 2026-09-30 from "stone per game second within 5%": Full throughput also loses time to avoidance and stuck units, which Dormant units don't model and which the Phase 2 mover and navigation work change.)*
- Spawning 500 units at once: no frame over 33 ms.
- No per-unit `Timer`, no per-frame polling in jobs or commands.

### Scheduler

- `Scheduler` autoload (`autoload/scheduler.gd`), runs in `_physics_process` before units (physics priority −1000). It counts physics ticks, so it works at 60 ticks now and 30 after Phase 2.
- `ThinkTask` (`autoload/think_task.gd`): callback, interval, due tick, last-run tick.
- **Timing wheel:** 64 slots, one per tick. A task sits in slot `due % 64` with its due tick stored beside it, and each tick only looks at its own slot, never at every task. Entries for tasks that were rescheduled or removed are skipped by comparing the stored due tick with the task's current one; entries due more than 64 ticks out go back into their slot.
- **API:** `add(callback, interval)` (first run at a random offset within the interval) · `wake(task)` (next tick) · `schedule_in(task, seconds)` · `remove(task)` · `defer(callable)`. The callback gets the seconds since it last ran. If it doesn't reschedule itself it runs again after `interval`; `INF` means only when woken.
- **Budget:** last tick's late tasks run first, then this tick's slot. The clock is read before every run, so one expensive task (a 1.3 ms path query) can overshoot the budget by at most its own cost; stale entries only read it every 64. Once `budget_usec` (2,000) is used, the rest of the slot moves to the late queue (one native `append_array`), which is a FIFO with a head index so a backlog isn't copied every tick.
- **Deferred work:** `defer()` is a FIFO for non-urgent work, drained after the tasks with its own budget (`deferred_budget_usec`, 1,000).
- **Stale entries** hold the last reference to a removed task, so late-queue entries are nulled as they're consumed. Otherwise thousands of removed tasks get freed together when the queue is cleared (~1 µs each, a 2–3 ms tick).
- **Stats** for the harness: runs, late runs, worst lateness, ticks over budget, deferred runs, time spent. Recorded runs add `sched_*` columns; the panel shows a scheduler line and has a **Scheduler test** button (`--test-scheduler`, `benchmarks/scheduler_test.gd`).

**Scheduler test (2026-09-27, editor debug build, 60 ticks, no units):**

| Test | Result |
|---|---|
| Overhead: 3,000 empty tasks at 10 Hz (500 runs per tick) | 1.5–1.7 µs per run, 0.75–0.84 ms per tick; add ~2.3 µs, remove ~0.4 µs per task |
| Wake storm: 3,000 tasks × 20 µs (60 ms of work) woken on one tick | drained in 32 ticks at 2.05 ms average per tick, worst 2.26–2.60 ms (budget 2.0) |
| Deferred flood: 1,000 calls × 50 µs | drained in 50–51 ticks, worst tick 1.05 ms (budget 1.0) |
| No tasks registered (500 units, current `Unit`) | 0.009 ms per step |

- The first storm version copied the whole backlog into a new late list every tick (worst tick 3.8 ms); the head-index queue fixed that. Freeing removed tasks in bulk was the other outlier (3–6 ms ticks) until entries were nulled as they're consumed.
- 1.6 µs per run is the scheduler's own cost around an empty callback. Unit thinks are event-driven (arrival, finished interaction), so a normal load is tens of runs per tick, not hundreds.

### Think / act split (built 2026-09-27)

- **Act** (`Unit._physics_process`): `PathFinder.steer()` follows the unit's own path, the desired velocity goes to avoidance (or straight into `velocity` when avoidance is off), the unit turns toward `desired_yaw`, gravity, then `move_and_slide` (skipped while on the floor with no horizontal velocity).
- **Think** (`Unit.think`, a `ThinkTask` with interval `INF`): `PathFinder.think()`, `Job.think`, `UnitCommand.think`, then `schedule_in(command.next_think())`, capped at 1 s while pathing. Wakes: `set_command`, the end of a leg, and the command's target entering the unit's area (`UnitCommand.on_nearby_entered`).
- **Commands:** `MoveCommand` finishes on the think after its path ends. `InteractCommand` interacts once on its first think at the target, then once per `INTERACT_INTERVAL` of elapsed time; while gathering it asks to think again exactly when the load will be full. `WaitForCapacityCommand` sleeps until woken.
- **`PathFinder`** (RefCounted): own path array and index, the queue of positions for shift-orders, `add_to_path_queue` / `end_pathing` as before. **Path queries run through `Scheduler.defer`**, not inside thinks: at ~1.3–2.6 ms each they would stall every think behind them (61% of ticks over budget at only 100 units). Until its query runs, a unit walks straight at the target. A navigation map change (re-bake) makes walking units query again on their next think.
- **Avoidance:** the scene's `NavigationAgent3D` (renamed `AvoidanceAgent`, no script) is only an avoidance agent. `NavigationAgent3D.set_velocity()` is only forwarded to the server once a target position is set (4.6 source), and the agent never gets one, so the unit calls `NavigationServer3D.agent_set_velocity` itself. The agent still syncs its position every tick and emits `velocity_computed`.
- **Idle units give way.** Moving units use the safe velocity's direction at full speed, as before. Idle units take the safe velocity as it is, so they step aside for units passing through. The old code did this by accident (a stopped unit's avoidance nudge was normalized to full speed). Pinning idle units to zero instead jammed 23 of 100 gatherers behind units waiting for capacity (old code: 1 of 100); with the step-aside, 0 of 100.
- **Per-unit `Timer` removed.** Unit velocity no longer depends on avoidance, so the harness no longer forwards velocity when avoidance is off.

**Results** (editor debug build, 60 ticks, crowd camera, unlimited resources; "before" rerun on the old code the same day):

| Units | Step before → after | Stone per game s before → after |
|---|---|---|
| 100 | 6.5 → 6.0 ms | ~120 → 220 |
| 500 | 28.0 → 19.6 ms | 594 → 1,175 |
| 1,000 | 62.3 → 37.0 ms | 181 → 1,735 |
| 3,000 | 231 → 128 ms | (too few game seconds to count) |

- At 500 units (split timing): steer 1.75 ms (3.5 µs per unit, against 15 µs for the old `PathFinder.physics_update`), `move_and_slide` 7.55 ms, scheduler 2.3 ms (almost all of it the one path query per tick), rest of physics ~7 ms (Jolt, areas, avoidance).
- **Path queries are capped at about one per tick** (each one uses up the 1 ms deferred budget). From ~500 units, gatherers start legs faster than that, so most legs are walked in a straight line. That's fine on the stress-test sites and part of why throughput doubled (with no timer lag at each path end); Scope 4's route sharing brings real paths back.
- 3,000 units are still in the catch-up spiral: `move_and_slide` and the rest of physics are the Phase 2 mover's job, and off-screen units stop costing anything in Scope 5.
- The harness has `--test-units` (move, queued moves, clear pathing, interact; with and without avoidance) and `--dump-units` (command mix, and where pathing units are and how far they moved).

### Events instead of polling (built 2026-09-27)

- `Gatherer` connects to its pile's `depleted` signal; the amount check on every think is gone.
- Building signals that reach every gatherer of a building (`depleted`, `capacity_available`, `nearby_buildings_changed`, `deposit_blocked`) set a `Replan` flag on the job and wake the unit. The re-plan runs on its next think, so the scheduler's budget spreads it. Exceptions:
  - `removed` stays immediate, because its target is being freed.
  - A blocked deposit is handled at once for units delivering to that building right now; their command is about to finish.
  - A depleted pile noticed while the unit waits for capacity is re-planned once it's working again, as before.
- `InteractCommand` finishes if its target has been freed.
- `PathFinder` now starts at the path's first point instead of skipping it (a Scope 2 bug). That point is the unit's position snapped onto the navmesh, so a unit pressed into a building walks back onto the mesh first instead of straight at the next waypoint through the wall.

**Measured first** (`--test-events`, `benchmarks/event_test.gd`: 100 units assigned through the mine, so they share its pile):

| Event | Before | After |
|---|---|---|
| Shared pile runs out | `extract()` 0.03 ms; units noticed on their next think | `extract()` 0.3–0.6 ms (100 flags and wakes); all 100 move to another pile |
| Full mine frees space (73–87 waiting) | `consume_resource()` **1.6 ms** (every re-plan inline, ~20 µs per unit) | **0.17 ms**; all resume |
| Worst scheduler tick in the 2 s after | ~3.6–4 ms | ~3.8–4 ms (the budget: 2 ms of thinks plus one deferred path query) |
| Constructing 30 mines, including the nav carve | 0.4 ms | not deferred |

- Scope 2 had already taken the expensive part out of these bursts (the path queries). What was left inline was ~20 µs per re-planning unit, a 10 ms frame at 500 waiting units, and that is now spread.
- **The nav carve isn't deferred:** 30 carves cost 0.4 ms (the bake itself is async). Nothing in `SignalBus` is expensive today, so `Scheduler.defer` stays available for it without anything using it yet (rule 1).
- The real-economy run (100 units, mine fills) settles with 98–100 waiting and 0–2 stuck against the mine; the old code had 1 stuck (6 more runs during Scope 4: 1–2 per run, cause found there). See [navigation](../gameplay/navigation.md#open-questions).
- 500 units, unlimited resources: step 20–21 ms, 1,176 stone per game second (no change from Scope 2 beyond run-to-run noise).

### Route sharing (built 2026-09-27)

- `RouteCache` (`units/components/route_cache.gd`, static) keeps paths per (from node, to node) key. The gatherer builds its two `InteractCommand`s with a `from` node (the other end of the loop); a leg uses the key only if the unit is standing at `from` (it's in `nearby_bodies`), so a unit coming from elsewhere never seeds a route with a bad start. One-off orders (`MoveCommand`, player interact orders, shift-queued legs) query their own path as before.
- **Joining:** a unit continues from the route segment closest to it, if that segment is within 3 m (`PathFinder.JOIN_DISTANCE`); it walks to the segment's start first when it's behind it. Shared paths are the same `PackedVector3Array` (copy on write), so a route costs its memory once.
- **Up to 4 routes per key** (`RouteCache.MAX_ROUTES`), each queried from a different spot. Units spread along a mine's face (~6 m wide), so with one route per key a third of joins missed and fell back to their own query; with four, 0–5% of legs do at steady state.
- **Queries:** the first unit to start the leg at the from node requests the route (through `Scheduler.defer`, from its own position); units starting the same leg meanwhile wait for it and walk straight until it arrives. A unit that doesn't fit the result, or needs a path mid-leg with no route known, queries its own. A stale own query from the unit's previous leg is skipped instead of run (it cost 1.3 ms each and backed up the deferred queue for 4–8 s at startup).
- **Invalidation:** every route is dropped when the navigation map's iteration id changes. Walking units re-path on their next think, as before. `--test-events` re-bakes the 6 tiles around a site with 100 gatherers on it: 36–49 path queries in the next 4 s (0–1 in the 4 s before), 3–5 legs walked straight, deliveries continue.
- The harness records `straight_leg_pct` (legs that ended before their path arrived) from two new `PathFinder` counters.

**Results** (editor debug build, 60 ticks, crowd camera, unlimited resources, **30 s warmup** so the startup is over; "before" is the Scope 3 code the same day):

| Units | Step | Scheduler per step | Path queries per step | Stone per game s |
|---|---|---|---|---|
| 500 | 21.0 → **17.4 ms** | 2.31 → **0.30 ms** | 1.01 (the cap) → **0.01** | 1,344 → 1,157 |
| 1,000 | 38.2 → **34.4 ms** | 2.54 → **0.59 ms** | 1.02 (the cap) → **0.05** | 2,687 → 2,229 |

- Before, 75% (500) to 86% (1,000) of legs were walked in a straight line because queries were capped at one per tick. Now 0% at steady state.
- **Less stone than straight lines:** on these open sites a straight line is the shortest way, and real paths all end at the same snapped point (the navmesh point nearest the building's centre), so gatherers funnel into one spot. A/B at 500 units (5 s warmup): straight lines 1,239, shared routes 1,025–1,104, every unit querying its own path with no cap 892–904 (and 5.9 ms of scheduler per step). Shared routes are better than per-unit paths; the gap to straight lines is arrival (Phase 4).
- **Startup at 1,000+ units:** each unit's first leg from the spawn point has no from node, so it's a one-off query. 1,000 at once fill the deferred queue at one per tick; with a 5 s warmup the 1,000-unit run still shows 37% straight legs and 1.02 queries per step. Spawning (Scope 6) should give the first leg a shared route or a straight line.
- **Stuck units (real economy, 100 units, 6 runs each):** Scope 3 1–2 per run, Scope 4 1–3. They are on the navmesh, pressed against the mine's wall: the building carve isn't widened by the agent radius, so paths run along the wall (see [navigation](../gameplay/navigation.md#open-questions)). Widening it (bake the obstruction without `carve`) gave 0–1 per run and the same throughput; fixed separately on 2026-09-30.
- Checked: behavior test (with and without avoidance), event test, churn (3 × 500 units: only the known Jolt `ref_count` errors).

### Detail levels (built 2026-09-30)

- **`Units` autoload** (`autoload/units.gd`): the unit registry (units register in `_enter_tree`) and the detail check, 200 units per tick round robin, as designed: Full in view within 80 m, Reduced in view further out or off screen within 120 m, Dormant otherwise. Promotions at once, demotions after 1 s. Transitions stop for the tick once they've used 1 ms, not a count: parking costs ~52 µs (every overlapping area gets an exit signal), un-parking ~4 µs.
- **New units start at their level.** Registering happens before the body and area enter the physics space, so a unit spawned off screen parks at no cost instead of being Full for its first second.
- **Parking** (`Unit._park`): `process_mode = DISABLED` (body and area leave the physics space), `nearby_bodies` kept, and the avoidance agent paused on the server. The agent pauses itself when a unit in the tree is disabled, but not when the unit enters the tree already disabled; those 3,000 unpaused agents cost ~4 ms per step. (Turning avoidance off on the server instead made the step 4× slower.)
- **Jumping** (`PathFinder.jump`): on think, a Dormant unit moves as far along its path as it would have walked since the last jump. It arrives where its interaction area would first touch the target's area (`Building.reach_along`: its area box widened by the unit's area radius, on the ground plane), or at the end of the path; arrival adds the target to `nearby_bodies`, so commands work unchanged. The arrival point is found once per path. The next think is at arrival, at most 2 s away (`Unit.DORMANT_JUMP`).
- **Promotion** jumps the unit to where it would be by now, snaps it to the terrain with one raycast and un-parks it; its area refills `nearby_bodies` on the next physics step.
- Reduced behaves like Full until Phase 2.
- Along the way, for all units:
  - **A wake during a unit's own think runs another pass of the think at once** (at most 3) instead of a separate think next tick. Ending a leg or finishing a command used to cost an extra think each; 30% fewer thinks at 500 units.
  - **Gathering is batched.** An `InteractCommand` makes all the interactions due in one call (`ResourceSpawn.gather`, `Inventory.use_item` and `Item.use` take a count) with the same rules as one at a time, and its next think includes the interaction that finishes the load. Same timing, one think instead of three.
- Harness: `--test-detail` (`benchmarks/detail_test.gd`), `--no-detail`, recorder columns `units_full/reduced/dormant`, `detail_ms_per_step`, `transitions_per_step`, and a detail line on the panel. The dump shows whether each site's piles are linked to their mine.

**Results** (editor debug build, 60 ticks, unlimited resources, 30 s warmup):

| Run | Before | After |
|---|---|---|
| 3,000 units, empty camera: frame avg / p99 / worst | 977 / 1,053 / 1,053 ms | **2.08 / 5.93 / 7.18 ms** (target 8.3 / 10 / 16.6) |
| 3,000 units, empty camera: step | 120.8 ms | **3.7 ms** (0.9 ms with no units) |
| 3,000 units, crowd camera: step | 122.5 ms (and 0 stone, see below) | **42.5 ms** (1,050 Reduced, 1,950 Dormant), 9,524 stone per game s |
| 500 units, crowd camera: step | 16.9 ms | 16.6 ms |

- **Dormant against Full** (`--test-detail`, 100 gatherers over one site's 5 piles, collision and avoidance off): pile leg 1.39–1.41 s walking against 1.34–1.42 s, and a whole trip 2.95 s against 3.06 s, so within 4%. In stone per game second Dormant units deliver 14–25% more (55% more with avoidance on): Full units lose time to avoidance (walking is ~55% slower on shared routes) and a few get stuck on walls. Dormant units come back on the ground (0 of 100 more than 0.3 m off) and walking.
- **Off-screen cost: not met.** 3,000 Dormant units add 2.8 ms per step (scheduler 1.85 ms, detail check 0.24 ms, the rest engine), so ~2.3 ms for 2,500 against the 1 ms target. It's gameplay code: ~100 µs per gather trip (interactions and finishing the command ~40, jumps ~25, next think ~11, route join ~8 per leg), down from ~140 µs before batching. A position write on a parked unit is only 0.25 µs, so moving parked nodes isn't the cost. Measured in the editor debug build; no release build to compare yet.
- **Found: Jolt overflows at 3,000 physics units.** Before this scope, 3,000 units in the physics space exceeded Jolt's body pair cache (65,536) and contact constraints (20,480): contacts were dropped, the piles' areas spuriously exited their mines' areas, the piles were unlinked, and every gatherer dropped its job for a `MoveCommand` (0 stone in every earlier 3,000-unit run). Starting units at their level avoids it here. The pairs come from the unit areas overlapping each other and from unit collision, which Phase 2 removes. A pile re-entering a constructed mine's area was also never linked back to it. **Fixed 2026-09-30** (`ResourceBuilding._on_nearby_resources_area_entered`): with every unit in the physics space (`--no-detail`, 3,000 units) the piles end up linked again (4–5 of 5 per site against 0) and gathering continues (996 stone per game s against 0). 2,624 of the 3,000 gatherers still drop their job, because they re-plan in the moment their pile is out of range. (Fixed in Phase 2 scope 3: links come from a grid query, not overlap events; all 3,000 keep their job.)
- Checked: behavior test (with and without avoidance), event test on screen and all Dormant (depletion, full mine, freed space, re-bake), real economy on screen (98 waiting, 2 stuck) and all Dormant (100 waiting), churn (only the known Jolt `ref_count` errors).
- **Fixed in Scope 6: units promoted at their arrival point waited forever.** A Dormant unit arrived exactly where its area would touch the target's, and Jolt doesn't count touching as overlapping. So a unit promoted while standing there (gathering at a pile) never got the pile back in `nearby_bodies` and never moved again: 8–18 of 100 in `--test-detail`. Dormant units now arrive 0.1 m inside their reach (`PathFinder.ARRIVAL_DEPTH`), and `Building.reach_along` tests the area's box grown by the radius with rounded corners (growing it square overestimated the reach at corners by up to 0.6 m). 0 of 100 in 7 runs.

### Spawning (built 2026-09-30)

**Measured first** (`--test-spawn`, `benchmarks/spawn_test.gd`, 500 units, per unit):

| Part | Empty camera (Dormant) | Crowd camera |
|---|---|---|
| `instantiate` | 33.4 µs | 33.6 µs |
| `add_child` | 19.9 µs | 22.2 µs |
| Gatherer job (`assign_worker`) | 16.0 µs | 18.5 µs |
| `add_child` of a unit that was removed | 12.6 µs | 15.0 µs |
| `remove_child` | 9.4 µs | 37.2 µs (leaves the physics space) |
| `free` | 41.5 µs | 51.6 µs |

A reused unit skips `instantiate` and the first `add_child`, about half of a spawn, and releasing one is cheaper than freeing it. 500 units in one frame took 43 ms (empty camera) and 52 ms (crowd camera).

- **`Units.spawn(scene, parent, position, on_spawned)`** queues a spawn. Each tick, `Units` spends what's left of its 1 ms budget after detail transitions on spawns (at least one per tick), then calls `on_spawned` with the unit in the tree. A new unit still starts at its detail level. *(Since Phase 2 scope 10: `Units.spawn(type, faction, parent, position, on_spawned)`, and one pool for every type.)*
- **`Units.release(unit)`** resets the unit (`Unit.reset()`: job, commands, path, nearby bodies, inventory, velocity, selection), takes it out of the tree and keeps it for the next spawn of the same scene. A unit released while Dormant stays parked, so reusing it off screen never touches the physics space. The pool frees its units when the game quits.
- In the queue a spawn costs ~105 µs for a new unit and ~38 µs for a reused one, including the gatherer job; that's more than the parts timed in bulk above add up to.
- Harness: spawns go through the queue and `clear()` releases units. `--spawn-direct` spawns everything in one frame as before, and `--spike-rounds=N` repeats the spike test (later rounds reuse units). **The spike test now records the frame the spawn happens in.** Before, it started recording one frame late, so the Phase 0 "worst frame after" numbers leave out the spawn call itself.

**Results** (editor debug build, 60 ticks, empty camera):

| Spike | Before (one frame) | Queued, new units | Queued, reused units |
|---|---|---|---|
| 500 units | 47.5 ms spawn call, worst frame 69 ms | worst frame **6.9 ms**, all spawned after 62 ticks (1.0 s) | worst 7.0 ms, 19 ticks |
| 3,000 units | 254 ms spawn call, worst frame 320 ms | worst frame **9.1 ms**, 366 ticks (6.1 s) | worst 9.1 ms, 119 ticks (2.0 s) |

- **With the crowd camera the worst frame stays ~250 ms,** new or reused: 500 units on screen take the step to ~21 ms and the game falls into the catch-up spiral for a few seconds. That's the Phase 2 mover's job; the spawn call itself is now 0.6 ms.
- **First legs were measured, not changed.** A new gatherer isn't standing at its job's from node, so its first leg is a one-off path query, and those queue at one per tick. With the empty camera the start is over in ~5 s of game time: after spawning 1,000 units, 0.13 queries per step and 2% straight legs from 5 to 15 s, none after that. With 850 on screen the sim runs at about half speed and 57% of legs are straight in the first 15 s. Frames stay flat either way, because queries run inside the deferred budget. Left for Phase 4 (rule 1), see [navigation](../gameplay/navigation.md#open-questions).
- Checked: reused units gather like new ones (500 units: 1,751 against 1,736 stone per game s with the empty camera, 1,207 against 1,129 with the crowd camera), and no reused unit leaks at exit (only the 17 known objects). Behavior test (with and without avoidance), event test (on screen and all Dormant), churn (only the known Jolt `ref_count` errors), real economy all Dormant (100 waiting) and on screen (96 waiting, 4 stuck against the mine; 1 stuck when all 100 spawn in one frame, see [known limits](#known-limits)).

### Results (2026-09-30)

Editor debug build, 60 ticks, Jolt, unlimited resources, 1920×1080, 30 s warmup then 30 s recorded. The Phase 0 baseline is in square brackets (5 s warmup; it only recorded frames for the crowd camera, and the empty camera gave the same step).

| Units | Camera | Frame avg / p99 / worst | Step | Scheduler per step | Stone per game s |
|---|---|---|---|---|---|
| 0 | empty | 1.88 / 2.97 / 3.73 ms | 0.9 ms | — | — |
| 100 | empty | 1.81 / 3.34 / 5.12 ms | 1.2 ms | 0.14 ms | 355 |
| 500 | empty | 1.88 / 4.17 / 6.25 ms | 2.1 ms [26.8] | 0.47 ms | 1,706 |
| 1,000 | empty | 1.94 / 4.53 / 6.21 ms | 2.3 ms | 0.79 ms | 3,415 |
| 3,000 | empty | **2.17 / 6.04 / 6.54 ms** | **3.8 ms** [262] | 1.98 ms | 10,307 |
| 100 | crowd | 2.58 / 7.83 / 11.99 ms [2.8 / – / 37] | 4.9 ms [6.5] | 0.09 ms | 215 |
| 500 | crowd | 149 / 171 / 171 ms [221 / – / 304] | 18.2 ms [26.9] | 0.25 ms | 1,152 [~700] |
| 1,000 | crowd | 233 / 250 / 251 ms [471 / – / 641] | 28.5 ms [57.5] | 0.42 ms | 2,424 |
| 3,000 | crowd | 307 / 339 / 339 ms [2,621 / – / 5,261] | 37.5 ms [277] | 1.76 ms | 9,187 |

**Done when:**

| | Target | Result |
|---|---|---|
| 3,000 units, empty camera | average ≤ 8.3 ms, p99 ≤ 10 ms, worst ≤ 16.6 ms | **Met:** 2.17 / 6.04 / 6.54 ms |
| Off-screen units with the crowd camera | ~2,500 add ≤ 1 ms per step | ~2.4 ms (3,000 Dormant units: 3.8 ms per step against 0.9 ms with none). **Not met; accepted for Phase 1** and moved to Phase 2 |
| Dormant trip time | within 5% of an unobstructed Full unit | **Met, apart from one Full-unit bug:** pile legs take 1.40–1.41 s walking for both, at the same 10 m/s. Mine legs take 1.38 s against 1.51–1.57 s, because a Full unit walks into the pile while it gathers and so starts its mine leg deeper ([navigation](../gameplay/navigation.md#open-questions)). Whole trips: 2.96 s against 3.06–3.18 s (3–7% shorter). Fixed in Phase 2 scope 4: 2.84 s against 2.81–2.95 s |
| Spawning 500 at once | no frame over 33 ms | **Met:** worst frame 6.9 ms (empty camera) |
| No per-unit `Timer`, no per-frame polling in jobs or commands | | **Met:** the only `Timer` left is the UI's double-click timer, and jobs and commands have no per-frame code; per unit, only the act step runs every tick |

- **Off screen, a unit costs little more than its thinks.** With the empty camera, 3,000 units add 2.9 ms per step to an empty map, 2.0 ms of it in the scheduler. That is the scheduler's whole budget: it's used up in 81% of steps and 35% of thinks run late (by at most 3 ticks), so more Dormant work per unit would start to back up. This is the off-screen cost accepted above.
- **On screen is Phase 2's job.** From 500 units on screen the step (16–18 ms across the day's runs) no longer fits in a 16.7 ms tick, so frames hit the 8-step cap. With the crowd camera at 3,000, about 1,050 units are Reduced (they behave like Full until Phase 2) and the step is 37.5 ms: 7.4× less than Phase 0, still about 2× over. The Phase 0 movement benchmark put the Phase 2 mover (RigidBody3D direct or no body, unit collision off, no per-unit `Area3D`) at ~8–11 ms per step for 3,000 units.
- **Step against Phase 0:** 13× lower at 500 units off screen, 69× at 3,000 off screen, and 1.5× (500), 2× (1,000) and 7.4× (3,000) with the crowd camera.
- **Gathering works at every size.** 3,000 units deliver 9,200–10,300 stone per game second. Before Scope 5, every 3,000-unit run delivered nothing, because Jolt's body pair overflow unlinked the piles from their mines.

### Build order

Each scope is one commit, reviewed and measured before the next.

1. **Scheduler** (autoload, no users yet), plus harness readout and tests. *(built 2026-09-27, see the scheduler test above)*
2. *(built 2026-09-27, see above)* **Think / act split.** Act (every tick): follow own path, turn, avoidance or direct velocity, gravity, `move_and_slide` (skipped when idle on the floor). Think (scheduled, event-driven): path requests, path queue, job and command decisions. Each command says when it next needs to think; arrivals and finished interactions wake the unit; a 1 s fallback think catches missed events. `PathFinder` becomes plain data, the per-unit `Timer` goes, `UnitCommand.execute` becomes `think` + `next_think`, `Job._update` becomes `think`.
3. *(built 2026-09-27, see above; the carve was measured and not deferred)* **Events instead of polling.** `Gatherer` listens to `depleted`; building signals that reach many units wake them instead of re-planning inline (`removed` stays immediate); `InteractCommand` ends if its target was freed; the nav carve on `building_constructed` goes through `defer`.
4. *(built 2026-09-27, see above; up to 4 routes per key instead of one)* **Route sharing.** `RouteCache`: one path per (from node, to node), dropped when the navigation map's iteration id changes.
5. *(built 2026-09-30, see above; transitions capped by time, new units start at their level, the off-screen cost target not met yet)* **Detail levels.** `Units` autoload with the unit registry and a detail check (200 units per tick, round robin). Full = in view within 80 m; Reduced = in view further out, or within 120 m; Dormant = the rest. Promote at once, demote after 1 s, transitions capped per tick. Reduced behaves like Full until Phase 2. Dormant parks the unit (`process_mode = DISABLED`: body and area leave the physics space, avoidance pauses) and it jumps along its own path on think; reaching the path end counts as reaching the target. Promotion un-parks it, snaps it to the ground with one raycast and continues the same path.
6. *(built 2026-09-30, see above; spawns share `Units`' budget with detail transitions instead of the deferred budget, so path queries can't hold them up; first legs measured and left for Phase 4)* **Spawning.** Measure the 74 µs per unit first; `Units.spawn()` queues and spreads spawns over the deferred budget; `Units.release()` parks and resets a unit for reuse.
7. *(done 2026-09-30, see [Results](#results-2026-09-30))* **Measure and write up.**

### Known limits

- After a big camera jump, units can appear standing still until the detail check reaches them (a full sweep of 3,000 units takes 15 ticks).
- A Dormant unit's position is up to 2 s of walking old (it jumps at arrival or every 2 s), so the detail check sees it late; the 120 m ring around the camera covers that.
- ~~Dormant units skip avoidance and collision, so they gather faster than crowded Full units (see above): looking away from a busy site raises its output until Phase 2 changes Full movement.~~ Since Phase 2 scope 6 (separation instead of collision and avoidance), Dormant gatherers deliver ~5% more than on-screen ones, against +55%.
- Ordering 500 units at once costs ~500 × 1.3 ms of path queries. The budget stops that from landing in one frame, but the last units start moving seconds later. The query cost itself is Phase 4 (tile size, flow fields).
- Routes keyed by a pile or building that's freed without a re-bake stay in `RouteCache` until the next navigation map change (a few small arrays).
- Benchmarks at 1,000+ units need a long warmup (30 s): the sim runs at about half speed, so a 5 s warmup is only ~2 game seconds of startup.
- ~~`rts_build.gd` blocks placement on units through their `Area3D`.~~ Since Phase 2 scope 5 it queries `Units.grid` (`Building.units_in_reach`).
- Spawning runs at about 9 new or 26 reused units per tick (1 ms budget, 60 ticks). A loading screen can raise `Units.budget_usec`. *(Since the Phase 2 movers: ~14 new or ~23 reused.)*
- The pool keeps every released unit until the game quits.
- Units pushed past a building's corner by a crowd can get stuck against its wall (known since Scope 4, see [navigation](../gameplay/navigation.md#open-questions)). How many depends on timing: in the real-economy test, 4 of 100 when spawns are queued and 1 when all spawn in one frame. Since the building obstructions are widened by the agent radius (2026-09-30), 0–3 over 6 runs; with separation instead of collision (Phase 2 scope 6), 3 and 1 in two runs; with the scope 8 movers, 0 in three runs.

## Phase 2: unit architecture and spatial partition

**Designed 2026-09-30, done 2026-10-09.** See [Results](#results-2026-10-09).

### What shaped the design

- **The crowd camera has no Full units.** At 3,000 units it gives 1,050 Reduced and 1,950 Dormant (the preset is beyond the 80 m Full ring). The done-when rests mostly on the **Reduced mover** (no body); the RigidBody3D mover needs a new **near camera** preset (~500 units within 80 m) to be tested at all.
- **The unit's area and body have more users than arrival.** `rts_build.gd` uses unit areas for "can't build on units", and click/hover select raycasts unit bodies (`rts_select.gd:44`). Reduced units lose their body in this phase, so click-select moves to the grid here, not in Phase 3. The O(n²) box-select fix stays in Phase 3.
- **Budgets are per tick.** The scheduler (2 ms), deferred (1 ms) and `Units` (1 ms) budgets and the off-screen target (≤ 1 ms per step) were set at 60 ticks. At 30 ticks the same budgets allow half the work per game second.
- **The heightmap lives in `benchmarks/`**, which game code can't depend on.
- **`map_0` has no props**, so "MultiMesh for props" has nothing to convert yet.
- **Rough budget, crowd camera, 3,000 units, 30 ticks:** ~1,050 Reduced at ~2.4 µs ≈ 2.5 ms, Dormant thinks ~2–4 ms, engine ~1 ms: a 6–8 ms step. p99 ≤ 10 ms is reachable but tight, so the off-screen cost (scope 12) probably isn't optional.

### Decisions (2026-09-30)

- **The unit is a `Node3D`; its RigidBody3D is a pooled component.** The unit node holds the logic and visuals. A body is attached only while the unit is Full (direct mode, driven from the act loop) or player-controlled (the callback body, Phase 3); Reduced and Dormant units have none. The unit copies its body's transform each tick (~0.3 µs per Full unit). Rejected: the unit *is* the RigidBody3D, like parking today (least code, but a callback body for the controlled unit would make every Full unit pay the ~2.5 µs `_integrate_forces` call); and a full data/view split with no node for Dormant units (every command, job, group, UI card and harness path changes; stays in the roadmap's Unplanned until profiling shows node overhead matters).
- **Heightmap: baked from the terrain on every load** (~7 s with the Phase 0 ray baker, spread over frames). Nothing is committed. *(Built 2026-10-02 as a 0.3 s rasterization of the collision triangles on a worker thread instead; see [scope 7](#heightmap-in-the-game-built-2026-10-02).)*
- **Pass bar: the dev-machine margin** (average ≤ 8.3 ms, p99 ≤ 10 ms, worst ≤ 16.6 ms) for the crowd camera and the new near camera, as Phase 1 used for the empty camera.
- **`FlockAgent` is deleted.** Separation steering lives in the act loop on grid neighbors; alignment and cohesion come back with formations (Phase 8), also on grid neighbors.
- **Arrival by reach at every detail level.** Full and Reduced units arrive where their reach first touches the target, like Dormant units already do, so they stop walking into the pile (one of Phase 4's failures, fixed early).
- **The third-person controller moves to Phase 3.** Phase 2 only stores the control tier and allowed actions on `UnitType`, and provides the body component the controller uses.
- **`UnitType` has no faction.** The faction is on the unit (swappable, for conquest); a `Faction` holds its roster of types.
- **Per-tick budgets and the off-screen target are re-based at 30 ticks** to the same work per game second: the off-screen target becomes ≤ 2 ms per step. *(Reversed in scope 9: physics stays at 60 ticks, so the budgets and the ≤ 1 ms off-screen target stay.)*
- **MultiMesh for props becomes a rule** for when props are added.

### Done when

- 3,000 gathering units with ~500 on screen (the `crowd500` camera, decided 2026-10-02): meets the dev-machine margin. The `crowd` camera (~1,040 on screen) is a harder reading. *(Met 2026-10-02 in scope 11: 2.87 / 8.85 / 11.5 ms; 2.54 / 7.57 / 9.86 ms after scope 12. On a noisier day p99 read 10.1–10.2 ms; counted as met, decided 2026-10-09.)*
- 3,000 units, near camera (~500 Full units): meets the dev-machine margin. *(Not met: p99 over by ~1 ms, the Full units themselves; accepted for Phase 2 and revisited with Phase 7's battle stress test, decided 2026-10-09.)*
- The ~2,500 off-screen units add ≤ 1 ms per step at 60 ticks (the same work as ≤ 2 ms at 30; scope 9 kept 60). *(Met 2026-10-03 in scope 12: 0.7 ms, with coarse trips.)*
- Units change detail level both ways without breaking their jobs (behavior, event and detail tests); Full and Dormant trip times within 5%.
- No unit `Area3D`, no avoidance agent, no unit-vs-unit contacts; churn and 3,000 units with `--no-detail` give no Jolt errors.
- A new unit type is added with data only, and a unit's type and faction can be swapped at runtime. *(Met 2026-10-02, scope 10.)*
- Spawning 500 at once: no frame over 16.6 ms.

### Build order

Each scope is one commit, measured before the next. The harness is updated alongside each.

1. *(built 2026-09-30, see [Act from one loop](#act-from-one-loop-built-2026-09-30))* **Act from one loop.** `Units` runs the act step for every non-Dormant unit in one loop instead of each unit's `_physics_process`. Same CharacterBody3D mover. Every later scope plugs into this loop. Measure: step at 500 and 3,000 units, crowd camera.
2. *(built 2026-09-30, see [Spatial grid](#spatial-grid-built-2026-09-30); 8 m cells)* **Spatial grid.** `SpatialGrid`: uniform cells, a unit is re-filed only when it crosses a cell (from the act loop, and on Dormant jumps), `query_circle` / `query_rect`. No users yet; a harness test measures update and query cost for 2 / 4 / 8 m cells, which settles the cell size.
3. *(built 2026-09-30, see [Resource buildings find piles by query](#resource-buildings-find-piles-by-query-built-2026-09-30))* **Resource buildings find piles by query.** `NearbyResourcesArea` is replaced by a query on a static building grid owned by `Map`: on placement preview (the yellow/green colour), placement and construction. Piles don't move, so there are no enter/exit events left to lose.
4. *(built 2026-09-30, see [Arrival by reach](#arrival-by-reach-built-2026-09-30))* **Arrival by reach.** "At the target" becomes a test (`Building.in_reach(pos, radius)`, the rounded box `reach_along` uses) instead of `nearby_bodies`. On a leg's last segment the act loop checks reach, ends the leg and wakes the unit. A little slack once arrived, so separation can't un-arrive a gatherer. `nearby_bodies`, `on_nearby_entered` and the park/unpark bookkeeping go. Measure: Full vs Dormant trip time, real-economy stuck count.
5. *(built 2026-10-02, see [Unit Area3D removed](#unit-area3d-removed-built-2026-10-02))* **Unit `Area3D` removed.** "Can't build on units" queries the unit grid in the footprint; click/hover select picks the unit nearest the mouse ray around its ground point. Expected: the Jolt `ref_count` errors and the body pair overflow are gone. Measure: step at 500 (areas cost ~3.3 ms at 500 in Phase 0), churn, 3,000 with `--no-detail`.
6. *(built 2026-10-02, see [Unit collision off, separation](#unit-collision-off-separation-built-2026-10-02); separation every 2 ticks)* **Unit collision off, separation instead of avoidance.** Units on the `UNIT` layer masking `WORLD` (order raycasts stop hitting units too); `AvoidanceAgent` and `FlockAgent` go; separation steering from the grid for Full units, which also makes idle units step aside. Still CharacterBody3D, so throughput changes are separation's alone. Measure: throughput and stuck count against Phase 1, separation every tick vs staggered, whether Reduced units need it.
7. *(built 2026-10-02, see [Heightmap in the game](#heightmap-in-the-game-built-2026-10-02); rasterized on a worker thread instead of rays over frames)* **Heightmap in the game.** `Heightmap` and its baker move to `world/terrain/`; `Map` bakes on load and exposes it. Promotion snaps to it instead of a raycast.
8. *(built 2026-10-02, see [New movers](#new-movers-built-2026-10-02); Reduced units keep separation)* **New movers.** `rigid_move_controller.gd` → `user/controllers/unit_controller.gd`. `Unit` becomes a `Node3D`. Full: a pooled RigidBody3D in direct mode, heightmap ground check, idle units skipped so they sleep. Reduced: no body, moved along its path with height from the heightmap. Promotion keeps the walking velocity. CharacterBody3D dropped. Lever if needed: off-screen Reduced units move every few ticks. Decide whether Reduced units keep separation (1.4 ms per step for the crowd camera's ~1,050 in scope 6). Measure: crowd camera at 3,000, near camera at 500 / 1,000, transitions, throughput, trip times.
9. *(built 2026-10-02 as **60 ticks with the step cap, no interpolation**: 30 ticks with interpolation was built and measured worse at today's costs, see [Step cap and tick rate](#step-cap-and-tick-rate-built-2026-10-02))* **30 ticks, interpolation, step cap 2.** `reset_physics_interpolation()` on spawn, pool reuse and promotion jumps. Per-tick budgets re-based (measured by lateness), and `Units.separation_ticks` (every 2 ticks at 60 is every tick at 30). `Units.CHECKS_PER_TICK` raised if promotions visibly lag (a full sweep of 3,000 takes 0.5 s at 30 ticks). The camera rig moves in `_physics_process`, so it updates 30× a second: check by feel. Measure: the Phase 1 results matrix at 30 ticks.
10. *(built 2026-10-02, see [Unit types, factions, identity](#unit-types-factions-identity-built-2026-10-02))* **Unit types, factions, identity.** `UnitType` (mesh and material, portrait, stats, allowed jobs, control tier and allowed actions, minimum detail level), `Faction` (name, parent, colour, roster; data only), and on the unit `type`, `faction` and an `identity` slot. `set_type()` re-applies mesh and stats (separation then needs each pair's radii instead of one `Units.SEPARATION`), drops a job the type doesn't allow and clamps the detail level. One unit scene; the green/red capsules become `.tres` types sharing a material each. `Units.spawn(type, faction, …)`. Test: a third type added as a `.tres` only.
11. *(built 2026-10-02, see [GPU basics](#gpu-basics-built-2026-10-02))* **GPU basics.** Measure render CPU/GPU and draw calls first (crowd, near, overview). Then one mesh per unit (body and nose merged), unit shadows limited, the sun's shadow distance. Revisit the low-end GPU margin.
12. *(built 2026-10-03, see [Off-screen cost: coarse trips](#off-screen-cost-coarse-trips-built-2026-10-03); no release build, the 4.6.1 export templates aren't installed)* **Off-screen cost and write-up.** Re-measure the Dormant cost (at 60 ticks since scope 9; and in a release export if templates are installed). If still over: coarse gatherer simulation or more optimization, decided then.

`benchmarks/run_phase2.sh LABEL [options]` runs the standard matrix (500 / 1,000 / 3,000 crowd, 3,000 empty; 30 s warmup, 30 s recorded).

### Act from one loop (built 2026-09-30)

- `Units.acting` holds the units that aren't Dormant (swap-remove by `Unit.acting_index`), kept up to date on register, unregister and every detail transition. `Units._physics_process` runs transitions, spawns, then `unit.act(delta)` for each; `Unit._physics_process` is gone. One list for Full and Reduced for now; scope 8 gives them different movers.
- `Units.detail_enabled` replaces turning off `Units`' physics processing for `--no-detail` (that would now stop units acting). `Units.act_enabled` is off while the harness's split timing runs the act step itself.

**Results** (editor debug build, 60 ticks, unlimited resources, 30 s warmup; before is the Phase 1 code the same day):

| Run | Step before → after | Frame avg / p99 / worst after | Stone per game s |
|---|---|---|---|
| 500, crowd | 16.7 → 16.9 ms | 138 / 159 / 165 ms (catch-up spiral, as before) | 1,157 → 1,161 |
| 1,000, crowd | 29.2 → 29.6 ms | 242 / 256 / 256 ms | 2,424 → 2,407 |
| 3,000, crowd | 38.1 → 37.8 ms | 310 / 331 / 331 ms | 9,061 → 9,063 |
| 3,000, empty | 3.5 → 3.4 ms | 2.19 / 5.72 / 8.21 ms (before 2.19 / 5.80 / 6.58) | 10,206 → 10,197 |

- **No measurable gain.** The engine's per-node `_physics_process` call was a fraction of a microsecond next to `move_and_slide` (~15–25 µs); all differences are run-to-run noise. The scope is structural: the grid update, separation and the movers plug into this loop.
- Checked: behavior test with and without avoidance, detail test (Dormant +58% stone against on screen with avoidance on, as in Phase 1), event test (74 waiting all resume).

### Spatial grid (built 2026-09-30)

- `SpatialGrid` (`world/spatial_grid.gd`, RefCounted): a uniform grid on the ground plane. `insert(item, pos)` returns a handle (reused after `remove`); `move(handle, pos)` stores the position and re-files the item only when its cell changes; `query_circle` / `query_rect` fill a caller's array with the items inside, tested against the stored positions. Cells are a Dictionary of handle arrays keyed by `(x << 32) + z`, so the grid needs no map bounds; empty cells are erased. A Dictionary lookup measured the same as a flat array (0.12 against 0.11 µs).
- `Units.grid` (8 m cells) holds every registered unit: inserted on register, removed on unregister, moved in the act loop after `act()`, and after each Dormant jump (`Units.moved`). No users yet.
- Harness: `--test-grid` (`benchmarks/grid_test.gd`).

**Grid test** (editor debug build; moves are synthetic, 3,000 items at 10 m/s; queries use the stress test's 3,000 gatherers):

| Cells | Move, 60 / 30 ticks | Re-filed per move, 60 / 30 ticks | Query r 1.5 m | r 5 m | r 20 m | r 50 m |
|---|---|---|---|---|---|---|
| 2 m | 0.49 / 0.55 µs | 10% / 20% | 2.24 µs | 9.00 µs | 83 µs | 439 µs |
| 4 m | 0.42 / 0.48 µs | 5% / 10% | 1.62 µs | 4.39 µs | 29 µs | 120 µs |
| **8 m** | **0.40 / 0.42 µs** | 3% / 5% | **1.49 µs** | **2.96 µs** | **13 µs** | **41 µs** |

- Queries are around the ~1,040 units on screen with the crowd camera (they collide and avoid): on average 2.7 units within 1.5 m, 11 within 5 m, 52 within 20 m, 100 within 50 m. Insert ~1 µs, remove ~0.5 µs.
- With the empty camera every unit is Dormant and they stack at their arrival points (12 within 1.5 m, 11 per occupied cell), but the ranking of cell sizes is the same.
- **8 m is cheapest or tied everywhere**, so it's the cell size. In a much denser crowd (a battle) a small query at 8 m scans more units, so recheck then; it's one constant.
- The grid stays in sync: all 3,000 units are found at their own position, with both cameras.

**In the act loop** (3,000 units, crowd camera, ~1,050 acting):

- Split timing (the harness now times the position read and the grid move separately): **position read 0.17 ms, grid move 0.80 ms per step**, so ~0.9 µs per acting unit, about twice the synthetic move (timer calls included, and `global_position` is read right after `move_and_slide`).
- A/B with the grid updates removed, two rounds each, back to back: step 38.8 / 40.6 ms without, 42.5 / 42.0 ms with. Run-to-run spread is ±1 ms, so the split timing (~1 ms) is the number to trust.
- Empty camera: no measurable change (Dormant units only re-file when they jump).
- The plain matrix after this scope was 0.3–2 ms slower per step than scope 1's, but Jolt's own time, which this scope doesn't touch, rose 3–6% in the same runs: the machine was slower (the Godot editor was open from then on).
- **Lever for scope 8:** the movers will know each unit's new position without reading the node, and Reduced units far from the camera could re-file less often.
- Checked: behavior test, detail test, event test, churn (only the known Jolt `ref_count` errors).

### Resource buildings find piles by query (built 2026-09-30)

- **`Map.building_grid`** (a `SpatialGrid` with 32 m cells) holds every `Building` under the map: placed buildings and resource spawns. A building registers itself on `_enter_tree` if `Map.current` is one of its ancestors, and unregisters on `_exit_tree`. Placement previews hang off the scene root, so they're never in it; a placed building is re-parented under the map and registers then. `Building.buildings_near(radius)` queries it.
- **Linking both ways, no area events:** a `ResourceBuilding` links the spawns of its resource within `RESOURCE_RANGE` (50 m, centre to centre) when it registers, and a `ResourceSpawn` links itself to the resource buildings in range when it registers. Links still break on depletion, and on removal (either side unlinks when it leaves the tree). The building's `Gatherer` job is now created in `_init`, because the first link can happen before `_ready`.
- **The preview colour** (`rts_build.gd`) calls `spawns_in_range()` every frame instead of reading links the preview made through its area: 8.5 µs per call.
- `NearbyResourcesArea` (the 50 m radius, 40 m tall stopgap cylinder) is gone from `mine.tscn`. The range now ignores height and is measured to the pile's centre instead of to its area, a few metres shorter than before.
- Harness: `--test-links` (`benchmarks/links_test.gd`): all 150 site piles linked both ways; a preview near site 0 finds its 5 piles and none 5 km away and is never in the grid; a mine placed through `building_placed` and constructed links both ways; a pile added after the mine links, and unlinks when freed; a removed mine is dropped by all its piles and leaves the grid. All OK.

**Results** (editor debug build, 60 ticks, 30 s warmup; the editor was open):

| Run | Before | After |
|---|---|---|
| 3,000, `--no-detail` (every unit in the physics space) | 2,621 of 3,000 gatherers dropped their job; site 5 had 3 of 5 piles linked; 803 stone per game s | **all 3,000 keep their job, every pile linked; 5,538 stone per game s** |
| 1,000, crowd: step | 32.2 ms | 32.4 ms |
| 3,000, crowd: step | 41.9 ms | 43.0 ms |
| 3,000, empty: step | 3.7 ms | 3.2 ms |

- **The Jolt overflow can't unlink piles any more.** In Phase 1, every unit in the physics space overflowed Jolt's body pairs, the piles' areas spuriously left their mines' areas, and the gatherers dropped their jobs in the moment the pile looked out of range. Links no longer depend on overlap events. (The overflow itself goes with scopes 5 and 6.)
- Step costs are unchanged within run-to-run noise: the 30 areas were static and only watched other buildings.
- Checked: behavior test, detail test, event test (88 waiting all resume), churn (only the known Jolt `ref_count` errors), real economy with 100 units (the mine fills and all 100 wait for capacity, 0 stuck).

### Arrival by reach (built 2026-09-30)

- **"At the target" is a test, not a list.** `Building.in_reach(pos, radius)`: the unit is within `radius` of the building's area box on the ground plane (the rounded box `reach_along` uses). `Unit.is_at(node, slack)` uses it, or the distance to the node's position for anything that isn't a building. `nearby_bodies`, the unit area's signal handlers, `UnitCommand.on_nearby_entered` and the park/unpark bookkeeping are gone. The unit's `Area3D` stays until scope 5, only for "can't build on units".
- **Walking units arrive like jumping ones.** A leg with a target follows the path points before `_arrival_index`, then heads for `_arrival_point` (0.1 m inside the reach), and ends as soon as the unit's reach touches the target. Within 3 m of the arrival point the reach is checked every tick, because units cut corners (they turn 1 m before each waypoint) and avoidance pushes them sideways, so they can touch the target before the arrival segment. A path that never touches the target ends within 0.5 m of its end.
- **`InteractCommand`** waits while the unit walks its leg, then interacts if the unit is within its reach plus 0.5 m (`REACH_SLACK`); a unit pushed further away after arriving walks back. A promoted unit no longer depends on an overlap event to see that it's at its target.
- **Found while building it:**
  - Ending a leg by the 1 m waypoint rule stopped units ~1.9 m from the mine: the mine's path ends ~1 m outside its area, so the unit stopped before its 1.5 m reach touched it. Walking units now head for the arrival point instead.
  - The slack also counted for units still walking in, so a fallback think made them interact from up to 2 m away. The command now waits while the unit is pathing.
  - Checking the reach only from the arrival segment on made on-screen gatherers ~4% slower with avoidance on (they touched the target ~5 ticks earlier and walked on): hence the 3 m check.

**Results** (editor debug build, 60 ticks; detail test with unit collision off):

| | Before | After |
|---|---|---|
| Trip time, collision and avoidance off (the Phase 1 target): Full / Dormant | 3.09–3.19 / 2.96 s (Dormant 4–7% shorter) | **2.81–2.95 / 2.84 s** |
| Mine leg, Full, walking | 1.53–1.58 s | **1.29–1.36 s** (Dormant 1.33 s) |
| Detail test, avoidance on: on-screen stone per game s / whole trip | 223–225 / 4.43 s | 226–227 / 4.28 s |
| Real economy, 100 units: stuck against the mine | 3, 3 | 1, 1, 1 |
| 500 / 1,000 / 3,000 units, crowd: step | 18.8 / 29.6 / 39.0 ms | 18.5 / 29.7 / 38.9 ms |
| 500 / 1,000 / 3,000 units, crowd: stone per game s | 1,138 / 2,354 / 9,077 | 1,174 / 2,407 / 8,966 |

- **The Full/Dormant gap is gone:** both stop where their reach first touches the target, so a Full unit no longer walks into the pile while it gathers and starts its next leg deeper.
- Step costs are unchanged; the reach check runs only near the end of a leg.
- Checked: behavior test with and without avoidance (the unit ends 1.36–1.47 m from the mine's area, inside its 1.5 m reach), detail test, event test (74 waiting all resume), churn (only the known Jolt `ref_count` errors).

### Unit Area3D removed (built 2026-10-02)

- The unit scenes lose their `Area3D` (and its 1.5 m cylinder); `reach` (1.5 m) and the capsule's `radius` (0.5 m) are plain values on `Unit` until unit types hold them (they do since scope 10).
- **"Can't build on units"** (`rts_build.gd`): `Building.units_in_reach()` queries `Units.grid` around the building's area and checks each unit's reach against the area box where the building is now (nothing cached, since a preview moves). Other buildings still block through the building areas.
- **Click and hover select** (`rts_select.gd`): `Units.pick(camera, screen_pos)` finds where the mouse ray meets the terrain, queries `Units.grid` along the part of the ray less than 2.5 m above the ground, and returns the unit whose capsule the ray passes through nearest the camera. It no longer raycasts unit bodies, which Reduced units lose in scope 8. Buildings in front of a unit don't hide it from the pick.
- Harness: `--test-select` (`benchmarks/select_test.gd`); the `--no-unit-areas` option is gone.

**Select test** (1,000 units, crowd camera): picks at 421 units' screen positions returned that unit 406 times and a unit standing in front of it 15 times, never nothing; 7.1 µs per pick. The placement check agreed with checking every unit at all 90 spots (10 blocked) and was clear far away; 7.0 µs per check.

**Results** (editor debug build, 60 ticks, 30 s warmup):

| Run | Step before → after | Rest of physics per step | Frame avg / p99 / worst after |
|---|---|---|---|
| 500, crowd | 16.5 → **12.0 ms** | 6.8 → 2.0 ms | **6.75 / 15.6 / 20.5 ms** (before: 134 ms, the catch-up spiral) |
| 1,000, crowd | 30.5 → 21.5 ms | 12.4 → 3.8 ms | 175 ms (still in the spiral) |
| 3,000, crowd | 39.7 → 27.2 ms | 15.2 → 4.7 ms | 221 ms |
| 3,000, empty | 3.1 → 3.1 ms | — | 2.12 / 5.22 / 6.77 ms |
| 3,000, `--no-detail` | 132 → 78 ms | 50 → 10.5 ms | stone per game s 225 → 2,814 |

- **500 units on screen now meet the 60 fps target** (average ≤ 16.6, p99 ≤ 20, worst ≤ 33 ms), not yet the dev-machine margin. The unit areas were most of Jolt's work: every area overlapped its neighbours' areas and the buildings' areas.
- **The Jolt `ref_count` errors are still there** (churn, 5 rounds of 500: 5 before, 9 after). Unit bodies are still on layer 1, which the buildings' `BuildingArea`s watch, so the areas track unit bodies and the same bookkeeping goes wrong when units are freed. Scope 6 moves units to the `UNIT` layer.
- Throughput is unchanged (1,162 / 2,380 / 8,963 stone per game s against 1,152 / 2,391 / 8,966).
- Checked: behavior test with and without avoidance, detail test, event test (71 waiting all resume), links test, real economy (98 waiting, 2 stuck).

### Unit collision off, separation (built 2026-10-02)

- **Units don't collide with each other.** The unit scenes put the body on the `UNIT` layer; it still masks `WORLD` (terrain and buildings). The buildings' areas watch `WORLD`, so they no longer track unit bodies. The click raycasts skip the `UNIT` layer (`RTSController.CLICK_MASK`; until 2026-12-28 the left-click one masked only `WORLD`), so neither hits units any more.
- **Avoidance and `FlockAgent` are gone:** the scenes' `AvoidanceAgent` and `FlockAgent` nodes, `flock_agent.gd`, and the agent calls in parking and `reset`.
- **Separation** ([details](units.md#separation)): `SpatialGrid.separation(handle, 1.2)` sums pushes away from the units whose centres are within 1.2 m, read from the grid's stored positions. `Units` recomputes each acting unit's push every 2 ticks (`separation_ticks`, staggered by `acting_index`) before it acts.
  - A walking unit keeps its speed and bends toward heading + push, with the push limited to 0.75 (at most ~37°). A push against its heading becomes one to the side (the right when it's straight back), so units meeting head on pass each other.
  - A standing unit steps aside at up to 4 m/s and ignores a push under 0.1, so a settled crowd stands still.
  - Every acting unit separates, Full and Reduced (they share the CharacterBody3D mover until scope 8).
- Harness: `--no-separation`, `--separation-ticks=N`, a separation column in split timing. `--no-avoidance` is gone; `--no-unit-collision` only affects the benchmark variants.

**Results** (editor debug build, 60 ticks, 30 s warmup; before is scope 5, measured the same day):

| Run | Step before → after | Rest of physics per step | Frame avg / p99 / worst after | Stone per game s |
|---|---|---|---|---|
| 500, crowd | 12.0 → **9.8 ms** | 2.0 → 1.2 ms | **4.48 / 12.7 / 14.5 ms** (before 6.75 / 15.6 / 20.5) | 1,162 → 1,617 |
| 1,000, crowd | 21.5 → 16.4 ms | 3.8 → 1.9 ms | 111 ms (still in the spiral) | 2,380 → 3,252 |
| 3,000, crowd | 27.2 → 23.1 ms | 4.7 → 3.2 ms | 188 ms | 8,963 → 10,036 |
| 3,000, empty | 3.1 → 2.9 ms | — | 2.11 / 5.08 / 6.15 ms | 10,129 |
| 3,000, `--no-detail` | 78 → 62 ms | 10.5 → 5.3 ms | — | 2,814 → 7,560 |

**How often to recompute the push** (1,000 units, crowd camera, ~850 acting):

| | Step | Stone per game s |
|---|---|---|
| Every tick | 17.2 ms | 3,226 |
| **Every 2 ticks** | **16.4 ms** | **3,252** |
| Every 4 ticks | 16.2 ms | 3,245 |
| Separation off | 15.8 ms | 2,932 |

**Split timing** (per step): at 500 on the crowd camera, separation 0.62, steer 1.67, `move_and_slide` 5.48 ms; at 3,000 (1,053 acting), separation 1.40, steer 3.52, `move_and_slide` 12.24 ms. Separation costs ~1.3 µs per acting unit per step (~2.6 µs per push, each unit every other tick).

- **500 units on screen meet the margin's average and worst frame** (≤ 8.3 / 16.6 ms), not its p99 (12.7 against 10 ms): every frame with a physics step costs ~10–12 ms. That's the step itself, which the scope 8 movers cut.
- **The Jolt errors are gone.** Churn (5 rounds of 500): 0 `ref_count` errors (9 in scope 5). With every unit in the physics space (`--no-detail`, 3,000 units): no Jolt warnings at all, so no body pair or contact overflow, and all 3,000 keep their gatherer job. Jolt's own time per step halved there (10.5 → 5.3 ms).
- **Throughput is up 9–39%** against avoidance with collision, since units no longer queue behind each other. Separation itself costs none: at 1,000 units, 3,252 stone per game s with it against 2,932 without.
- **Every 2 ticks** (decided 2026-10-02): every tick costs 0.8 ms more per step at ~850 acting units for the same throughput; every 4 ticks saves only 0.2 ms more, and a unit walks 0.67 m between pushes. At 30 ticks (scope 9) the same rate is every tick. *(Scope 9 kept 60 ticks.)*
- **Detail test** (100 gatherers; on screen they're Reduced on the crowd camera): with separation, 332–337 stone per game s on screen against 349 Dormant (+5%; +55% with avoidance in Phase 1), whole trip 2.98 s against 2.86 s. Without separation (the unobstructed trip-time target): 2.82–2.95 s against 2.85 s. With avoidance (scope 4) it was 226–227 stone per game s and a 4.28 s trip. Without separation the first on-screen measurement had 11% fewer legs at the same trip times (some units stopped cycling for a while); not investigated, since separation is always on.
- **Real economy** (100 units, the mine fills): 97 and 99 waiting, 3 and 1 stuck against the mine's wall (scope 5: 98 and 2), walking toward a waypoint past its corner ([known limit](#known-limits)).
- **Reduced units keep separation for now.** It costs 1.4 ms per step for the crowd camera's ~1,050 Reduced units, a lot next to the no-body Reduced mover's ~2.4 µs budget; open question in [units](units.md#open-questions), decided in scope 8.
- Checked: behavior test with and without separation, event test (98 waiting all resume), detail test, real economy, churn, select test (0 misses; 76 of 427 picks return a unit standing in front of the target, against 15 in scope 5, because units can now overlap a little; 8.8 µs per pick).

### Heightmap in the game (built 2026-10-02)

- `Heightmap` moved to `world/terrain/heightmap.gd` (a RefCounted; nothing is saved). `Map` bakes it when it loads and hands it out with `get_heightmap()`; promotion snaps to it instead of casting a ray. How it works: [Heightmap](heightmap.md).
- **Baked from the collision triangles, not rays.** `map_0`'s terrain is 24,200 triangles about 18 m across, so one ray per metre (4 million) was mostly re-sampling the same planes. Each triangle is now rasterized into the 1 m grid row by row, with the height stepped along each row from the triangle's plane. That's plain data work, so it runs on a worker thread; the main thread only collects the triangles (0.5 ms).
- **Changed from the design:** the design planned the Phase 0 ray baker spread over frames (~7 s). The rasterizer gives the same heights in 0.3 s without touching the frames, so nothing has to cope with a missing heightmap for 7 s. `get_heightmap()` waits for the bake in the rare case something asks within the first ~0.7 s.
- Harness: `--test-heightmap` now tests the map's heightmap (`--bake-heightmap` and the saved `terrain_heightmap.res` are gone), and every run logs when the heightmap was ready and the first 2 s of frames. The benchmark variants use the map's heightmap.

**Results** (editor debug build):

| | Phase 0 ray baker | Rasterizer |
|---|---|---|
| Bake | 7.3 s, spread over frames | **0.30 s** on a worker thread (main thread: 0.5 ms) |
| Ready after the map loads | ~7 s | **0.68–0.82 s** (after the nav build) |
| Uncovered points, filled from neighbours | 3,889 | 3,890: the far row and column, where the terrain's collision stops ~3 cm short |
| Against a raycast (20,000 points) | mean 1 mm, worst 0.52 m, 9 over 10 cm | mean 1.5 mm, worst 0.52 m at the same point, 9 over 10 cm |
| `height_at` / raycast | 0.38 / 1.42 µs | 0.39 / 1.41 µs |

- **Load frames don't change:** the first 2 s after the map's `_ready` gave 751–767 frames with a worst of 138–143 ms with the bake, and 763–770 frames with a worst of 138–150 ms with it switched off. The ~140 ms frame is startup either way.
- A promotion's ground snap costs ~1 µs less (`height_at` instead of a raycast). Step costs are unchanged: 500 / 3,000 units on the crowd camera 10.3 / 22.8 ms (9.8 / 23.1 in scope 6), 3,000 with the empty camera 2.9 ms.
- Checked: heightmap test, behavior test, event test (98 waiting all resume), detail test (after promotion 0 of 100 units more than 0.3 m off the ground, none stuck; Dormant +7% stone per game s against on screen), the `nobody` benchmark variant on the map's heightmap (500 units, 1,447 stone per game s).

### New movers (built 2026-10-02)

- **`Unit` is a `Node3D`.** It keeps the logic and the meshes; the unit scenes lose the CharacterBody3D root and its collision shape. `rigid_move_controller.gd` moved to `user/controllers/unit_controller.gd` (`UnitController`), and the benchmark variants use it from there.
- **Full: a pooled RigidBody3D in direct mode** ([how it works](units.md#movers)). `Units` lends each Full unit a body and takes it back on demotion; a body in the pool is disabled, which takes it out of the physics space. Each tick the unit copies its body's transform, steers, and sets the body's velocity through `UnitController`. The ground check is the heightmap (within 0.15 m), and a standing unit's body sleeps.
- **Reduced: no body.** The unit moves itself by the steered velocity, with its height from the heightmap.
- **Dormant units have no body either,** so parking only clears the push and starts the jump clock.
- **Promotion keeps the walking velocity;** demotion hands the body's transform and velocity to the unit.
- **Changed while building it:** with the controller's acceleration and braking (80 and 120 m/s²), Full units took 16% longer per trip than Dormant ones. They lost speed at every start and corner: on the ground the whole time, they averaged 9.3 of 10 m/s. AI units now use 400 m/s² for both (`Unit.ACCELERATION`, about a tick and a half to full speed); the player-controlled unit (Phase 3) can keep softer values.
- **Reduced units keep separation** (decided 2026-10-02): a crowd seen from further away would otherwise visibly clip through itself and change paths.
- **Not used: moving off-screen Reduced units every few ticks** (the scope's lever). Almost all of the crowd camera's Reduced units are on screen (1,041 of 1,048), and the near camera has ~90, so it would save little in either.
- **Near camera:** the `near` preset frames site 0 within 80 m, and `--dense-site=N` puts N of the units there (the rest fill the other sites as usual), so 500 or 1,000 of them are Full.
- Harness: split timing times each mover (act Full, act Reduced) instead of steer and `move_and_slide`; `--test-detail` goes near (Full) → crowd (Reduced) → empty (Dormant) → near again and times each transition; the behavior test runs on both cameras.

**Results** (editor debug build, 60 ticks, 30 s warmup; before is scope 7, or scope 6 where scope 7 didn't measure it):

| Run | Step before → after | Frame avg / p99 / worst after | Stone per game s |
|---|---|---|---|
| 500, crowd | 10.3 → **4.2 ms** | **2.93 / 7.23 / 9.07 ms** (before 4.82 / 13.2 / 15.2) | 1,615 → 1,640 |
| 1,000, crowd | 16.4 → **7.6 ms** | **4.20 / 11.4 / 17.5 ms** (before 111 ms, the catch-up spiral) | 3,252 → 3,274 |
| 3,000, crowd | 22.8 → **11.1 ms** | **7.30 / 17.4 / 82.8 ms** (before 186 ms) | 10,034 → 9,888 |
| 3,000, empty | 2.9 → 3.0 ms | 2.08 / 4.99 / 5.28 ms | 10,142 → 10,038 |
| 3,000, near, 500 Full | — | 6.18 / 15.3 / 20.5 ms, step 9.5 ms | 9,914 |
| 3,000, near, 1,000 Full | — | 44.0 / 69.7 / 79.6 ms: 2.6 steps of 14.7 ms per frame | 9,898 |
| 3,000, `--no-detail` (all Full) | 62 → 30 ms | 251 ms (catch-up spiral) | 7,560 → 9,540 |
| Spawning 500 at once, crowd | — | 3.28 / 9.62 / **10.7 ms** (Phase 1: 251 ms worst) | — |

**Split timing** (per step, 3,000 units):

| | Crowd: 1,048 Reduced | Near: 500 Full, 96 Reduced |
|---|---|---|
| Separation | 1.49 ms | 1.26 ms |
| Act, Full | — | 2.88 ms (5.8 µs per unit) |
| Act, Reduced | 4.61 ms (4.4 µs per unit) | 0.42 ms |
| Position read and grid move | 0.84 ms | 0.45 ms |
| Scheduler | 1.87 ms | 2.01 ms |
| Detail check | 0.22 ms | 0.21 ms |
| Rest of physics | 2.4 ms | 1.9 ms |
| Step | 11.7 ms | 9.2 ms |

- **The catch-up spiral is gone up to 3,000 units on the crowd camera** (step 22.8 → 11.1 ms), and **500 units on screen meet the dev-machine margin** (2.93 / 7.23 / 9.07 ms).
- **3,000 on the crowd camera is on the edge at 60 ticks.** An 11 ms step leaves little of a 16.7 ms tick: one slow frame makes the next ones run 2–5 steps, which takes ~0.5 s to work off (once in the plain run, twice in the split run). Without that burst the plain run gives 6.97 / 16.1 / 19.4 ms. The step cap and 30 ticks (scope 9) are what turn that into a short slow-down.
- **The movers cost about twice what the design budgeted.** A Reduced unit is 4.4 µs, plus 1.4 µs of separation and 0.8 µs for the grid: ~6.6 µs per step against ~2.4 µs (the Phase 0 no-body variant, which had a simpler path follower and no separation, bend, arrival by reach or turning). A Full unit is 5.8 µs plus Jolt, against ~3.8 µs.
- **At 30 ticks (estimate):** the scheduler and separation do the same work per game second in half as many steps, so their part of each step doubles; the rest stays per step. From the split above that's a ~15 ms step on the crowd camera and ~12 ms on the near camera, before interpolation's per-frame cost: inside the 60 fps target, not the margin, whose p99 ≤ 10 ms needs a step of about 8 ms. The off-screen target (≤ 2 ms per step, scope 12) and one mesh per unit (scope 11) cover part of the gap; the rest is the movers and separation.
- **The crowd camera shows ~1,040 units, not ~500.** It frames 5 sites, but the next sites are in view too, as they have been since Phase 0: twice the 500-on-screen target ([open question](#open-questions)).
- **1,000 Full units at one site** is a crowd ten times a normal site's: each separation query scans many more neighbours, and Jolt has 1,000 bodies on the terrain (rest of physics 3.2 ms). The step stays close to the tick, so frames run 2.6 steps each.
- **Full and Dormant trips match.** Detail test, 100 gatherers, no separation (the unobstructed target): 2.85 s per trip Full, 2.81 s Reduced, 2.82 s Dormant, so Full is within 1% of Dormant (the done-when allows 5%). With separation: 3.01 s Full, 2.98 s Reduced; stone per game s 336 / 336 / 350 (Dormant +4%).
- **Transitions:** Full → Reduced 3.9–4.1 µs, Reduced → Dormant 2.0–2.2 µs, Dormant → Full 10.8–11.6 µs (Phase 1's parking was ~52 µs, because it ended every area overlap). After promotion, 0 of 100 units more than 0.3 m off the ground and none stuck.
- **No gatherer got stuck against the mine** in the real-economy test: 100 of 100 waiting in all three runs (Full twice, Reduced once), with every Full unit's body asleep. With the CharacterBody3D, 1–3 of 100 were.
- **Jolt stays quiet:** churn (5 rounds of 500) and 3,000 Full bodies (`--no-detail`) give no Jolt errors or warnings, and all 3,000 keep their job. Rest of physics with 3,000 bodies: 6.4 ms per step (5.3 ms with the CharacterBody3D, whose collision queries ran inside the scripts).
- Checked: behavior test on both cameras (Full and Reduced), event test (100 waiting all resume), select test (0 misses; 95 of 422 picks return a unit standing in front of the target, 8.8 µs per pick; placement 7.9 µs per check).

### Step cap and tick rate (built 2026-10-02)

- **Decided (2026-10-02): 60 ticks with at most 2 physics steps per frame (`max_physics_steps_per_frame`, was 8), physics interpolation off.** The scope was first built as planned, at 30 ticks with interpolation and doubled budgets, and measured: at today's costs that was worse on every frame-time number except under heavy load (below). The Phase 0 choice of 30 ticks is reversed until steps are cheap.
- **The step cap:** when steps cost more than their ticks, the game slows down instead of running up to 8 steps in one frame. With all 3,000 units Full, frames go from 251 to 66 ms at half speed, and the crowd camera's catch-up bursts (scope 8: a worst frame of 82.8 ms) are gone.
- **The budgets stay at their 60-tick values:** scheduler 2 ms and deferred 1 ms, `Units` 1 ms per tick, separation every 2 ticks, `CHECKS_PER_TICK` 200 (a sweep of 3,000 in 0.25 s).
- **Kept from the 30-tick build, so interpolation can come back:** units are reset for interpolation when they're spawned (which covers a reused unit) and un-parked (where they jump to where they'd be by now), and the building and order previews, which follow the mouse every frame, have interpolation off. With interpolation off, none of it costs anything measurable.
- **Fixed while measuring it:** a unit demoted from Full took its body's transform, which is a tick ahead of the unit's, then moved again in the same tick: a hop of one tick of walking (0.17 m at 60 ticks, 0.33 m at 30). It now keeps the transform it last copied from its body.
- **Phase 2's crowd done-when is judged on ~500 units on screen** (decided 2026-10-02): the new `crowd500` camera preset frames 2 sites, which shows ~505 of 3,000. The `crowd` preset (~1,040) stays as a harder reading.
- Harness: `--camera=crowd500`; for the 30-tick comparison `--interpolation[=off]`, `--sched-budget=USEC`, `--units-budget=USEC`, `--crowd-sites=N`, `--bodies-interpolation=off`, and `--vsync` to look at it. The event and detail tests count seconds instead of ticks, and with interpolation on the detail and spawn tests check how far from its position each unit is drawn after promotion, spawning and reuse.

**Results** (60 ticks with the step cap; before is scope 8, up to 8 steps per frame):

| Run | Before | After | Step | Frames over 16.7 ms |
|---|---|---|---|---|
| 500, crowd | 2.93 / 7.23 / 9.07 ms | 2.95 / 7.43 / 9.63 ms | 4.4 ms | 0% |
| 1,000, crowd | 4.20 / 11.4 / 17.5 ms | 4.26 / 11.6 / 14.5 ms | 7.7 ms | 0% |
| **3,000, `crowd500` (~500 on screen)** | — | **3.70 / 10.4 / 13.8 ms** | 7.1 ms | 0% |
| 3,000, crowd (~1,040 on screen) | 7.30 / 17.4 / 82.8 ms | 7.11 / 15.3 / 18.1 ms | 11.0 ms | 0.2% |
| 3,000, empty | 2.08 / 4.99 / 5.28 ms | 2.08 / 4.99 / 5.83 ms | 3.0 ms | 0% |
| 3,000, near, 500 Full | 6.18 / 15.3 / 20.5 ms | 5.73 / 14.3 / 16.1 ms | 9.1 ms | 0% |
| 3,000, near, 1,000 Full | 44.0 / 69.7 / 79.6 ms | 32.5 / 38.5 / 42.5 ms at 0.97× speed | 14.7 ms | 100% |
| 3,000, `--no-detail` (all Full) | 251 ms (catch-up spiral) | 65.7 ms at 0.51× speed | 29.5 ms | 100% |
| Spawning 500 at once, crowd | 3.28 / 9.62 / 10.7 ms | 3.20 / 9.33 / 9.79 ms | — | — |

Stone per game s: 10,040 at 3,000 with `crowd500`, 9,999 with `crowd`, 10,024 with the empty camera.

**Split timing** (per step, 3,000 units):

| | `crowd500`: 521 Reduced | Near: 500 Full, 95 Reduced |
|---|---|---|
| Separation | 0.71 ms | 1.26 ms |
| Act, Full | — | 2.89 ms (5.8 µs per unit) |
| Act, Reduced | 2.22 ms (4.3 µs per unit) | 0.42 ms |
| Position read and grid move | 0.42 ms | 0.46 ms |
| Scheduler | 1.93 ms | 1.99 ms |
| Detail check | 0.21 ms | 0.21 ms |
| Rest of physics | 1.5 ms | 1.9 ms |
| Step | 7.1 ms | 9.2 ms |

- **The done-when so far** (dev-machine margin: average ≤ 8.3, p99 ≤ 10, worst ≤ 16.6 ms): `crowd500` passes the average and the worst frame and misses p99 by 0.4 ms; the near camera passes the average and the worst frame (16.1 ms) and misses p99 by 4.3 ms. Neither has a frame over 16.7 ms.
- **The scheduler is the biggest single part of the `crowd500` step** (1.9 of 7.1 ms, nearly all Dormant thinks), then the Reduced movers (2.2 ms). The off-screen cost is scope 12's: with the empty camera the scheduler uses its whole 2 ms in 95% of steps (71% of thinks late, by at most 4 ticks).
- Spawning 500 at once takes 51 ticks (0.85 s), worst frame 9.8 ms; queued spawns run ~14 new or ~23 reused units per tick (70 / 43 µs each with the gatherer job).
- Trips (detail test): unobstructed, Full 2.85 s, Reduced 2.81 s, Dormant 2.82 s (Full within 1.1% of Dormant); with separation 3.01 / 2.96 / 2.83 s.
- Checked: behavior test on both cameras, event test (100 waiting all resume), detail test, select test (0 misses), spawn test, scheduler test, real economy (100 waiting, 0 stuck, three runs), churn and `--no-detail` (no Jolt errors or warnings).

**30 ticks with interpolation, as planned** (measured first, with the budgets doubled to the same work per game second):

| 3,000 units | 30 ticks + interpolation | 60 ticks + step cap | Frames over 16.7 ms, 30 → 60 |
|---|---|---|---|
| Crowd (~1,040 on screen) | 8.17 / 18.8 / 24.0 ms | 6.70 / 15.0 / 17.3 ms | 18.7% → 0.1% |
| ~500 on screen | 4.27 / 13.1 / 17.9 ms | 3.68 / 10.2 / 13.0 ms | 0% → 0% |
| Near, 500 Full | 6.40 / 17.7 / 20.9 ms | 5.82 / 14.4 / 16.0 ms | 2.9% → 0% |
| Near, 1,000 Full | 16.7 / 29.1 / 33.3 ms | 32.7 / 38.8 / 40.5 ms | 50% → 99.8% |
| Empty | 2.18 / 7.12 / 8.74 ms | 2.02 / 5.11 / 6.86 ms | 0% → 0% |

The 60-tick column was set with harness flags in the same session; the run with the committed settings (above) matches it.

- **Why 30 ticks lost:** about 40% of the step is now work per game second (at 30 ticks with the crowd camera, thinks 3.35 and separation 2.24 of 14.6 ms), so halving the steps doubled that share of each step, and the step grew from 11.1 to 14.4 ms instead of shrinking. In Phase 0 nearly all of the step was work per tick (moving every unit every tick), which halves at 30 ticks.
- **Interpolation** costs ~1.9 ms per frame (frame setup 1.4 against 0.1 ms, plus time outside the measured passes) and ~0.8 ms per step for ~1,050 moving units. Off at 30 ticks, the crowd camera's average goes from 8.17 to 4.65 ms, but p99 hardly moves (18.8 → 18.1 ms), since the frames that run a step set it. Turning it off for just the pooled bodies (never drawn) made no measurable difference.
- **With vsync at 60 Hz** a frame over 16.7 ms is a dropped frame: at 30 ticks that's 22 a second with the crowd camera.
- **30 ticks wins under heavy load:** 1,000 Full units at one site (a stand-in for a slower CPU or a battle) keep 60 fps at 30 ticks and fall to 30 fps at 60, because a step has twice the time before the game falls behind. Revisit 30 ticks once steps are cheap.
- **The budgets at 30 ticks**, by lateness (3,000 units): the scheduler needs 4 ms per tick. 3 ms made nearly every think late and lost 11–19% of the stone; 2 ms (unchanged) made every think late, by up to 33 ticks, and halved it. Separation every 2 ticks instead of every tick saved 0.7 ms per step with no p99 gain.
- **The interpolation resets work:** a frame after a promotion jump, units were drawn exactly where they are (0.00 m), and after spawning, new or reused, within one tick of walking (0.33 m).
- Two frames spent most of their time outside physics, scripts and rendering (1.3 s at the end of one 30-tick near-camera run, 97 ms in an idle 100-unit run); reruns were clean, so they're treated as machine stalls.

### Unit types, factions, identity (built 2026-10-02)

- **`UnitType`** (`units/unit_type.gd`; the types are `.tres` files in `units/types/`): look (title, portrait, mesh, material), stats (speed, turn speed, radius, height, reach, carry limit, run and crouch speed), allowed jobs, control tier and action flags, lowest detail level. **`Faction`** (`factions/faction.gd`): title, parent, colour, roster, as data only. On the unit: `type`, `faction` and `identity` (a `UnitIdentity`, empty until unit identity). Details in [unit types](../gameplay/unit-types.md#implementation-notes).
- **One unit scene and one pool:** `units/unit.tscn`, spawned with `Units.spawn(type, faction, …)`. The green and red capsule scenes became `units/types/green_capsule.tres` and `red_capsule.tres`, in the placeholder factions `factions/green.tres` and `red.tres`. The unit materials are no longer `resource_local_to_scene`, so the units of a type share one material and one mesh.
- **`Unit.set_type()`** copies the stats read every tick onto the unit, so the act loop never reads through the type; applies the look; drops a job the type doesn't allow; and for a unit in the game re-snaps it, swaps its body if its size changed and calls `Units.retyped()` (its radius in the grid, its lowest level).
- **Separation uses each pair's radii:** units push apart within their two radii plus 0.2 m (`Units.SEPARATION_GAP`; 1.2 m for two capsules, as before). The grid keeps a radius per item, and each neighbour is first rejected against the widest distance any pair could have, so most cost the same distance check as before.
- **Bodies are pooled per capsule size**, one shared `CapsuleShape3D` per size, so a body never changes shape.
- **Lowest detail:** registration and the detail check clamp to the type's `lowest_detail`.
- **Decided along the way (2026-10-02):** moving and interacting are basic and open to every unit, so the action flags only cover self-assigning to jobs, fighting, giving orders and abilities; no unit jumps (`jump_height` is gone, and `base_speed`, which nothing read); both capsule types are Full tier; green and red are two placeholder factions; units placed in a map show a plain capsule in the editor.
- Harness: `--test-types` (`benchmarks/types_test.gd`) with a third type that is only a `.tres` (`benchmarks/types/big_capsule.tres`: 0.8 × 2.6 m, 7 m/s, purple, no jobs, lowest level Reduced; it was Limited tier until tiers were removed in Phase 3 scope 3). The stress test spawns the green capsule type in the green faction, and `StressTest.new_unit()` serves the tests that add units directly. The spawn test times `set_type`.

**Types test** (editor debug build, 60 ticks, three runs):

| Check | Result |
|---|---|
| A type as data only | the big type is a `.tres` on `UnitType`'s script |
| Spawned as their type (50 big units and 50 capsules, near camera) | all have their type's mesh, shared material and stats; the big units get no job (none allowed), the capsules gather; every Full unit has a body of its size |
| Separation, pairs spawned 0.05 m apart | they settle 1.65 m (big and big), 1.37 m (big and capsule) and 1.11 m (capsules) apart; pushes stop at 1.62 / 1.35 / 1.08 m |
| Pick, big units (radius 0.8 m) | picked from 0.7 m beside their centre, never from 0.95 m (a capsule walking within 1 m of one sometimes covers the same screen point; `pick` takes the one the ray reaches first) |
| Lowest level Reduced, empty camera | the big units stay Reduced while the capsules go Dormant; a Dormant capsule switched to the big type is Reduced at once |
| Type and faction changed on a Full gatherer | look, stats, body, grid radius and card portrait follow, the job is dropped, the identity is kept; release clears it; the unit is reused as another type |
| `set_type` | 3.7–5.2 µs for the same type again (as on every spawn), 4.5–6.8 µs to another type of the same size, 25–38 µs to another size on a Full unit (a new body) |
| Switching 500 units in one frame (crowd camera: 477 Reduced, 23 Dormant) | 2.6–3.1 ms to a type of the same size, 7.7–8.4 ms to the bigger type, which also promotes the Dormant ones |

**Results** (3,000 units unless noted; before is the scope 9 code, measured the same day):

| Run | Before | After | Step |
|---|---|---|---|
| 500, crowd | 2.98 / 7.42 / 10.9 ms | 2.99 / 7.73 / 11.7 ms | 4.39 → 4.45 ms |
| 1,000, crowd | 4.35 / 11.9 / 20.5 ms | 4.23 / 11.4 / 14.7 ms | 7.86 → 7.71 ms |
| **`crowd500` (~500 on screen)** | 3.73 / 10.5 / 16.2 ms | **3.70 / 10.3 / 14.6 ms** | 7.17 → 7.15 ms |
| Crowd (~1,040 on screen) | 6.67 / 15.1 / 18.1 ms | 7.21 / 15.4 / 17.4 ms | 10.7 → 11.1 ms |
| Empty | 2.09 / 5.01 / 5.91 ms | 2.08 / 5.00 / 5.64 ms | 2.98 → 2.98 ms |
| Near, 500 Full | 5.72 / 14.4 / 15.3 ms | 5.79 / 14.4 / 15.4 ms | 9.05 → 9.20 ms |
| Near, 1,000 Full | 34.8 / 39.1 / 43.8 ms | 34.4 / 39.4 / 40.3 ms | 15.0 → 15.0 ms |
| `--no-detail` (all Full) | 66.7 ms | 65.5 ms | 29.9 → 29.4 ms |
| Spawning 500 at once, crowd | 3.24 / 9.36 / 11.4 ms | 3.19 / 9.32 / 10.1 ms | — |

Split timing, per step: separation 0.69 → 0.74 ms with `crowd500` (521 Reduced) and 1.26 → 1.33 ms on the near camera (500 Full, 97 Reduced). The movers (2.22 ms Reduced with `crowd500`; 2.87 → 2.88 ms Full on the near camera), the grid update and the scheduler are unchanged.

- **No measurable change in frame times.** Separation costs 6–7% more (the radius read and the pair distance for the neighbours inside the widest distance); the rest of the step is the same.
- **Spawning:** `set_type` adds ~4.4 µs to each spawn. Queued spawns measured 85 µs new and 50 µs reused, against 73 and 41 µs before, but parts this scope doesn't touch ran 5–15% slower in the same test, so the scope's share is about the `set_type` cost. That's ~12 new or ~20 reused spawns per tick.
- The first crowd run before the change measured 8.73 / 33.4 / 53.2 ms; a repeat gave 6.67 / 15.1 / 18.1 ms, so the first is treated as disturbed.
- **Done-when:** a new unit type is added with data only, and a unit's type and faction change at runtime: met. `crowd500` still misses p99 by 0.3 ms and the near camera by 4.4 ms (scopes 11–12).
- **Changing many units' types isn't spread over frames:** 500 at once cost 3–8 ms in one frame. Conquest will have to spread it when it's built.
- Checked: behavior test on both cameras, event test (100 waiting, all resume), detail test (unobstructed trips: Full 2.85, Reduced 2.81, Dormant 2.82 s), select test (0 misses), spawn test, scheduler test, real economy (100 waiting, 0 stuck, three runs), churn and `--no-detail` (no errors or warnings).
- **Found and fixed separately (2026-10-02):** units placed in a map (`map_0`'s six) enter the tree before the map has baked its heightmap, so since scope 8 their snap to the ground hit a null heightmap: a script error each at every start, and they kept the height they were placed at (two of the six 0.17 m in the ground and 0.14 m above it; a Full unit's body that close above the ground is put to sleep in the air, within the 0.15 m ground margin). They now snap once the heightmap is baked (`Map.heightmap_baked`), moving their body too if they already have one.

### GPU basics (built 2026-10-02)

- **Measured first** (3,000 units, 1080p, editor build; render CPU and GPU time per frame from `viewport_set_measure_render_time`):
  - **Draw calls were never the problem:** ~50–120 on every camera, since Godot draws identical meshes with one material together. `objects` counts each instance once per pass it's drawn in: the depth prepass, the colour pass and each shadow cascade it falls in.
  - **The unit mesh was:** the default `CapsuleMesh` is 3,456 triangles, which made 3.4 M triangles a frame with ~500 on screen, 8 M on the near camera and 10.8 M on the overview.
  - **The scene without units** takes 1.4–1.7 ms of GPU: terrain, sky, and ~0.6 ms of SSAO, glow and fog.
  - **The laptop GPU clocks down when it's mostly idle:** at 20–30 fps the same frame measures 2–4× longer (16.5 ms on the overview, 15.8 ms with every unit Full). `--freeze` pauses everything but rendering after the warmup, so render-only runs measure the GPU at full clock.
- **One part switched off at a time** (live runs with the old mesh; GPU ms with ~500 on screen / on the near camera): as it was 2.19 / 2.50; a 16 × 2 capsule (288 triangles) 1.67 / 1.62; no unit shadows 2.09 / 1.90; no sun shadows 1.84 / 1.68; 2 cascades instead of 4 2.12 / 2.16; shadows to 50 m 1.98 / 2.19 and to 200 m 2.44 / 2.99; no nose 2.12 / 2.50; SSAO, glow and fog off 1.68 with ~500 on screen.
- **One mesh per unit:** `units/meshes/capsule.tres`, body and nose in one surface, 492 triangles (16 segments, 4 rings) with LODs down to 4 triangles that Godot picks by screen size, generated by `benchmarks/make_unit_mesh.gd` (local). The unit scene's Nose node is gone. Up close it looks like the old capsule; 16 × 2 (300 triangles) costs the same with the LODs but looks faceted on top.
- **No vertex colours:** a darker nose through vertex colours made the unit material another shader variant, which Godot builds the first time a unit gets it: ~12 ms once, which put the spike test's worst frame at 18.7 ms. The nose takes the body's colour.
- **Shadows stay as they are** (decided 2026-10-02): 4 cascades to 100 m, and units cast shadows. With the merged mesh, unit shadows cost no measurable GPU time. 2 cascades would save ~0.3 ms of render CPU on the near camera, but make shadow edges near the camera visibly jagged; no unit shadows would save ~0.26 ms there and nothing with ~500 on screen.
- **GPU margin** (decided 2026-10-02): the dev machine's GPU time stays ≤ 4 ms per frame at 1080p, so a GTX 1650-class GPU (about 4× slower) holds 60 fps. Today it's ≤ 2.0 ms on every camera.
- Harness: `--no-shadows`, `--shadow-distance=M`, `--shadow-splits=1|2|4`, `--no-ssao`, `--no-glow`, `--no-fog`, `--no-unit-shadows`, `--unit-mesh=RADIALxRINGS|res://MESH` (`benchmarks/stress_render.gd`), `--freeze`, `--screenshot=PATH`, and the `close` camera (a few metres from site 0's mine).

**Render only** (`--freeze`, 3,000 units; GPU / render CPU per frame; the scene without units takes 1.4–1.7 / 0.3–0.4 ms):

| Camera | Before | After | Triangles |
|---|---|---|---|
| ~500 on screen | 2.44 / 0.80 ms | **1.89 / 0.74 ms** | 3.37 M → 0.26 M |
| Crowd (~1,040 on screen) | — | 2.01 / 0.78 ms | 0.26 M |
| Near, 500 Full | 2.87 / 1.30 ms | **1.96 / 0.94 ms** | 7.82 M → 0.73 M |
| Overview, all 3,000 on screen | 4.42 / 1.72 ms | **2.03 / 1.08 ms** | 10.8 M → 0.39 M |

**Live** (3,000 units; before is scope 10, the same day):

| Run | Before | After | Step |
|---|---|---|---|
| **`crowd500` (~500 on screen)** | 3.70 / 10.3 / 14.6 ms | **2.87 / 8.85 / 11.5 ms** | 7.15 → 6.36 ms |
| Crowd (~1,040 on screen) | 7.21 / 15.4 / 17.4 ms | 4.39 / 13.0 / 16.4 ms | 11.1 → 9.9 ms |
| Near, 500 Full | 5.79 / 14.4 / 15.4 ms | 3.93 / 12.6 / 14.5 ms | 9.20 → 8.61 ms |
| Spawning 500 at once, crowd | 3.19 / 9.32 / 10.1 ms | 2.78 / 9.19 / 10.2 ms | — |

- **Frame times dropped more than the render times did** (averages by 0.8–2.8 ms): the GPU was holding frames back, and the step is cheaper too, since a moving unit has one node fewer whose transform follows it. Near, 1,000 Full: 34.4 → 23.2 ms average.
- **Done-when:** ~500 on screen now meets the dev-machine margin (average ≤ 8.3, p99 ≤ 10, worst ≤ 16.6 ms). The near camera misses p99 by 2.6 ms (4.4 before); spawning 500 at once stays at ~10 ms.
- Checked: types test, behavior test, event test, detail test, select test (0 misses), spawn test (`set_type` 1.5 µs; queued spawns 71 µs new, 45 µs reused), scheduler test, real economy, churn and `--no-detail`; no errors or warnings.

### Off-screen cost: coarse trips (built 2026-10-03)

- **Measured first** (60 ticks, editor build; the empty camera makes every unit Dormant): 2,500 gathering units took the step from 0.5 ms with no units to 2.5 ms, so they cost 2.0 ms per step against the 1 ms target (scheduler 1.65 ms, detail check 0.21 ms); 3,000 cost 2.3 ms. With ~500 on screen the scheduler took 2.0 of the 7.0 ms step. There's no release build to compare: only Godot 4.4's export templates are installed, not 4.6.1's.
- **Where it went:** ~117 µs per gather trip, in ~4 thinks, with no single hot spot (profiled in an instrumented copy): finishing a command and starting the next leg, route join included, ~25%; scheduling the next think (finding the arrival point) ~23%; jumping and moving in the grid ~20%; the three interactions ~17%; the rest of the command and job thinks ~9%; the scheduler itself ~9%. About one think per trip is wasted: the next think is rounded to the nearest tick, so half the legs arrive a tick short.
- **Decided (2026-10-02): coarse trips,** rather than optimizing the per-leg thinks (estimated 1.1–1.3 ms, probably still over) or accepting ~2 ms. A Dormant gatherer on its loop makes whole trips in one think each; how it works is in [Units](units.md#coarse-trips).
- **Changed while building it:** the trip's length was first timed in ticks from one trip the unit walked. Recorded during the start-up, when the scheduler was over budget and thinks ran late, trips came out 25% too long (8,200 against 10,100 stone per game s at 3,000 units). It now comes from the legs' lengths. The first recorded leg to the pile also started wherever the unit's first visit to the mine ended (to fetch its pickaxe), so recording starts from its second visit.
- Harness: `--no-trips` (every leg jumped), `--drop-dormant` (the Dormant units are released after the warmup, so a run measures the rest alone). The detail test waits for the Dormant units to go on trips, reports their trip time, checks each promoted unit's load and counts the stone in the piles, the mine and the loads; the event test reports how many units are on trips when each event comes (run it with `--camera=empty`).

**What the off-screen units add** (3,000 units; frame average / p99 / worst; the last column is all units against the Dormant units released):

| Camera | All units, coarse trips | All units, every leg jumped | Dormant units released | Off-screen units add |
|---|---|---|---|---|
| ~500 on screen (`crowd500`) | step 5.1 ms; 2.54 / 7.57 / 9.86 ms | step 6.4 ms; 2.90 / 8.95 / 17.9 ms | step 4.4 ms | **0.7 ms** (2.0 jumping every leg) |
| Near, 500 Full | step 7.5 ms; 3.44 / 10.9 / 13.2 ms | step 8.9 ms; 4.06 / 13.0 / 14.2 ms | step 6.8 ms | **0.7 ms** (2.1 jumping every leg) |

- **The target is met:** ~2,500 off-screen units add 0.7 ms per step (≤ 1 ms). A trip is one think of ~20 µs instead of ~117 µs in ~4, and no think runs late any more (34–50% did, by up to 4 ticks).
- **With the empty camera** 2,500 units still read 1.2 ms (a 1.7 ms step against 0.5 ms with no units; 2.2 ms jumping every leg). So little work is left that the CPU doesn't clock up within the step: busy-waiting 1.3 ms before the scheduler made the same thinks 37% cheaper (0.48 → 0.30 ms) and the detail check 0.33 → 0.22 ms, the same as with every leg jumped. Pinned to the performance cores it read the same, so it's the clock, not the kind of core. The target is judged on top of the on-screen units, as the done-when words it, where the CPU is busy anyway.
- **Stone per game s is unchanged:** 10,225 on trips against 9,810–10,174 jumping every leg (3,000 units, empty camera; the lower figure is with the 2 ms budget, which ran thinks late).
- **Trip times** (detail test, 100 gatherers): without separation (the unobstructed target) 2.83 s on trips against 2.85 s Full; with separation 2.84 s against 3.00 s, since separation slows Full units, and Dormant units deliver 4% more stone, as before this scope.
- **Promotion off trips:** units come back on the leg their trip had got to, with the load they should carry, none off the ground or stuck, and the stone in the piles, the mine and the loads doesn't change through the test. A promotion costs ~45–70 µs against ~11 µs for a unit jumping its legs (settling, starting the leg, the jump).
- **Events while on trips** (event test, empty camera): the pile runs out with 68–69 of 100 on trips and all 100 move to another pile; the mine fills with all 100 on trips and all 100 end up waiting; when space frees, all resume. The worst scheduler tick after the pile runs out was 4.4 and 7.4 ms in two runs (4.3–4.4 ms on screen); the worst tick gap 19.7–21.5 ms, as on screen.
- **Left as it is:** the extra think per leg from the rounding stays for units jumping every leg (a gatherer's first trips after going Dormant, and other jobs).
- Checked: behavior test (both cameras), event test (on screen and with every unit Dormant), detail test (with and without separation), select test (0 misses), types test, spawn test (queued spawns 73 µs new, 48 µs reused), scheduler test, real economy (100 waiting, on screen and with every unit Dormant), churn (5 rounds of 500) and `--no-detail` (all 3,000 Full: no Jolt errors or warnings); no errors.

### Results (2026-10-09)

Editor debug build, 60 ticks with at most 2 steps per frame, Jolt, unlimited resources, 1920×1080, 30 s warmup then 30 s recorded; two runs each, given as ranges, with Steam, Discord and Docker closed. Phase 1's results are in square brackets.

| Units | Camera | Frame avg / p99 / worst | Step | Scheduler per step | Stone per game s |
|---|---|---|---|---|---|
| 500 | crowd | 2.53–2.64 / 8.1–8.6 / 12.0–12.6 ms [149 / 171 / 171] | 4.3–4.6 ms [18.2] | 0.31 ms | 1,636 [1,152] |
| 1,000 | crowd | 3.33–3.50 / 12.2–12.8 / 16.5–17.0 ms [233 / 250 / 251] | 7.1–7.7 ms [28.5] | 0.50–0.53 ms | 3,273 [2,424] |
| 3,000 | **~500 on screen (`crowd500`)** | **2.83 / 10.1–10.2 / 13.3–13.4 ms** | 5.4–5.7 ms | 0.60–0.64 ms | 10,147 |
| 3,000 | crowd (~1,040 on screen) | 4.41–4.97 / 15.3–16.6 / 19.3–29.0 ms [307 / 339 / 339] | 9.5–10.2 ms [37.5] | 0.81–0.84 ms | 10,068 [9,187] |
| 3,000 | empty | 1.99–2.01 / 5.5–5.7 / 9.4–9.5 ms [2.17 / 6.04 / 6.54] | 1.7 ms [3.8] | 0.49 ms | 10,208 [10,307] |
| 3,000 | near, 500 Full | 3.90–3.96 / 13.7–13.9 / 18.2–18.4 ms | 8.0–8.1 ms | 0.77–0.79 ms | 10,095 |
| 3,000 | near, 1,000 Full | 19.7 / 38.9 / 45.2 ms | 13.8 ms | 0.89 ms | 9,867 |
| 3,000 | every unit Full (`--no-detail`) | 65.3 / 80.5 / 86.1 ms, at half speed | 29.6 ms | 2.50 ms | 9,708 |

Spawning 500 at once (crowd camera): all in after 44 ticks, worst frame 12.8 ms (Phase 1: 251 ms).

**Done when:**

| | Target | Result |
|---|---|---|
| 3,000 units, ~500 on screen | dev-machine margin: average ≤ 8.3, p99 ≤ 10, worst ≤ 16.6 ms | **Met, counted on the code's cost** (decided 2026-10-09): 2.54 / 7.57 / 9.86 ms on 2026-10-03; 2.83 / 10.1–10.2 / 13.3–13.4 ms on 2026-10-09, a noisier day (see below) |
| 3,000 units, near camera (500 Full) | dev-machine margin | **Not met, accepted for Phase 2** (decided 2026-10-09): 3.44 / 10.9 / 13.2 ms on 2026-10-03, 3.90 / 13.7–13.9 / 18.2–18.4 ms on 2026-10-09. With the Dormant units released it's still 10.0 ms p99, so it's the Full units themselves; revisited with Phase 7's battle stress test |
| Off-screen units | ~2,500 add ≤ 1 ms per step at 60 ticks | **Met:** 0.7 ms, with coarse trips (scope 12) |
| Detail levels | units change level both ways without breaking their jobs; Full and Dormant trip times within 5% | **Met:** behavior, event and detail tests; Dormant trips 2.83 s against 2.85 s Full, unobstructed |
| No unit `Area3D`, avoidance or unit-vs-unit contacts | churn and every unit Full give no Jolt errors | **Met** (scopes 5–6; checked again: no errors or warnings) |
| Types as data | a new unit type with data only; type and faction swappable at runtime | **Met** (scope 10) |
| Spawning 500 at once | no frame over 16.6 ms | **Met:** worst frame 12.8 ms |

- **The step against Phase 1:** 4× lower at 500 and 1,000 units on the crowd camera, and 3.7–3.9× at 3,000 (37.5 → 9.5–10.2 ms), with every unit gathering: the catch-up spiral is gone up to 3,000 units on screen. With the empty camera the step halved (3.8 → 1.7 ms).
- **The machine was noisier on 2026-10-09** than on 2026-10-03, with the same code, and with Steam, Discord and Docker closed for the matrix (with them running it read ~10% slower again). Frames with a physics step averaged 7.5–7.7 ms against 7.0 with ~500 on screen, but their tail widened: the step's p99 was 8.5–8.9 ms against 6.2, and the GPU's p99 6 ms against 2 on the same scene. That tail, not the code, puts ~500 on screen 0.1–0.2 ms over the margin's p99 there.
- **Where a step with ~500 on screen goes** (split timing): Reduced movers 2.3 ms, separation 0.77 ms, the scheduler ~0.6 ms (0.3 ms of it the off-screen units' trips), grid upkeep 0.4 ms, detail check 0.2 ms, the rest physics and engine.
- **What Phase 2 leaves open:** the near camera's Full units (above); the third-person controller's body (Phase 3); 30 ticks with interpolation, worth measuring again once steps are cheap ([scope 9](#step-cap-and-tick-rate-built-2026-10-02)); a release build to measure once the 4.6.1 export templates are installed.

## Open questions

- [x] Low-end target: no low-end machine available; the dev machine must pass with half the frame budget (see Targets). Decided 2026-09-18.
- [x] Heightmap resolution: **1 m** to start. Decided 2026-09-18.
- [x] Physics engine: **Jolt** (decided 2026-09-18).
- [x] Renderer: **Forward+** (decided 2026-09-18). Only benchmark Mobile if we're really squeezing for performance.
- [x] Physics tick rate: **30 ticks with physics interpolation on, `max_physics_steps_per_frame` 2**, applied together with the Phase 2 movement switch, not before ([measurements](#tick-rate-interpolation-and-step-cap-2026-09-27)). Decided 2026-09-27: 30 ticks with interpolation looks smooth by eye at 3,000 units. **Reversed in Phase 2 scope 9 (2026-10-02), see below.**
- [x] Movement backend: no body for Reduced / Dormant, RigidBody3D direct for Full AI units, RigidBody3D callback for the player-controlled unit, CharacterBody3D dropped ([decision](#movement-decision-decided-2026-09-18), 2026-09-18). **The player-controlled unit changed in the Phase 3 design (2026-10-09):** its pooled body in direct mode, like Full AI units.
- [ ] Add stress-test scenarios as their systems arrive: **hauling economy** (thousands of slaves on the logistics board, Phase 5) and **battle** (e.g. 250 vs 250 at Full detail, Phase 7).
- [x] Spatial grid cell size: **8 m** for units, the cheapest or tied at every query radius measured and for moves (decided 2026-09-30 from the [grid test](#spatial-grid-built-2026-09-30)). Recheck with the battle stress test (Phase 7): denser crowds make small queries scan more units per cell.
- [x] Heightmap source in the game: **baked from the terrain on every load**, nothing committed (decided 2026-09-30).
- [x] Unit shape for Phase 2: **`Node3D` unit with a pooled RigidBody3D component** attached only while Full or controlled (decided 2026-09-30, see [Phase 2](#decisions-2026-09-30)).
- [x] Scheduler budget: **due times plus a time budget** (2 ms per tick to start), not a fixed count, because think costs are uneven (a path query ~1.3 ms, a normal think a few µs). Decided 2026-09-27.
- [x] Dormant throughput target: **trip time within 5% of an unobstructed Full unit**, not stone per game second (decided 2026-09-30; see Done when).
- [x] Off-screen cost: 2,500 Dormant gatherers cost ~2.3 ms per step against the 1 ms target, after optimizing the hot paths. **Accepted for Phase 1 (decided 2026-09-30);** revisit with a release build and Phase 2's data layout. The other options were a coarse gatherer simulation for Dormant units (whole trips calculated, one think per trip) and more optimization. **Phase 2: coarse trips** (decided 2026-10-02): still 2.0 ms at 60 ticks, and optimizing the per-leg thinks was estimated at 1.1–1.3 ms. Built in [scope 12](#off-screen-cost-coarse-trips-built-2026-10-03): 0.7 ms.
- [x] **Which camera judges Phase 2's crowd done-when?** It said "crowd camera (~500 on screen)", but the crowd preset shows ~1,040 units at 3,000 (it frames 5 sites and the next ones are in view too, as since Phase 0). **~500 on screen** (decided 2026-10-02): the `crowd500` preset frames 2 sites, ~505 units on screen; the `crowd` preset stays as a harder reading.
- [x] **Keep 30 ticks, or 60 ticks with the step cap?** **60 ticks with `max_physics_steps_per_frame` 2, no interpolation** (decided 2026-10-02). At today's costs it beats 30 ticks with interpolation wherever a step fits in its tick (3,000 units on the crowd camera: 6.70 / 15.0 / 17.3 against 8.17 / 18.8 / 24.0 ms; no frames over 16.7 ms against 22 a second), because much of the step is now work per game second and interpolation costs ~1.9 ms a frame. 30 ticks holds up better when steps get heavy (1,000 Full units at one site: 60 against 30 fps); revisit it once steps are cheap. Details in [scope 9](#step-cap-and-tick-rate-built-2026-10-02).
- [x] **GPU margin:** **a GTX 1650-class GPU: the dev machine's GPU time stays ≤ 4 ms per frame at 1080p** (decided 2026-10-02). Today ≤ 2.0 ms on every camera. A GTX 1050 Ti / Iris Xe class (≤ 2.5 ms) would leave ~0.5 ms over the scene without units; integrated graphics would need graphics settings.
- [x] **Shadows:** **4 cascades to 100 m, and units cast shadows** (decided 2026-10-02). With the merged mesh unit shadows cost no measurable GPU time; 2 cascades would save ~0.3 ms of render CPU on the near camera but make shadow edges near the camera jagged.
- [x] **~500 on screen read 0.1–0.2 ms over the margin's p99 on a noisier day** (10.1–10.2 ms on 2026-10-09 against 7.57 on 2026-10-03, same code; the tail came from GPU and physics spikes the scene doesn't explain). **Counted as met** on the code's cost (decided 2026-10-09).
- [x] **The near camera misses the margin's p99** (500 Full units at one site; ~1 ms over, and the same with the Dormant units released, so it's the Full units: separation in a dense crowd, the Full mover and Jolt). **Accepted for Phase 2** (decided 2026-10-09); revisit with Phase 7's battle stress test, which loads Full units hardest.

## Implementation notes

- ~~`units/unit.gd:48-59`: everything runs every physics frame (gravity, pathing, `Job._update`, `command.execute`, `move_and_slide`).~~ Split into act and think in Phase 1 (2026-09-27).
- ~~`units/components/path_finder.gd:14-18`: a Timer per unit (breaks rule 3).~~ Removed in Phase 1.
- ~~`units/unit.gd:4`: an `Area3D` per unit (breaks rule 5 at scale).~~ Removed in Phase 2 scope 5.
- ~~`units/components/flock_agent.gd`: neighbors come from Area3D callbacks.~~ Deleted in Phase 2 scope 6 (2026-10-02); separation is in the act loop on grid neighbors.
- `autoload/signal_bus.gd`: candidate for the event queue.
- ~~`units/unit_scenes/*_capsule.tscn`: the unit `Area3D` uses the default layer/mask 1, so every unit's area detects every other unit's area. In a crowd, overlap pairs and signal calls grow with the square of the crowd size.~~ Removed in Phase 2 scope 5 (500 units on screen: Jolt's own time 6.8 → 2.0 ms per step).
- ~~`commands/unit_commands/interact_command.gd:16`: arrival is checked every frame with `nearby_bodies.has(target)`, a search through an array.~~ Phase 1: the target entering the unit's area wakes the unit; the check only runs on think.
- ~~`units/components/path_finder.gd`: `NavigationAgent3D` avoidance is on for every unit. `get_next_path_position()` runs every frame~~ (Phase 1: own path follower; Phase 2 scope 6: avoidance replaced by separation from the grid).
- `units/jobs/gatherer.gd:17`: checks for an empty spawn every frame, even though the `depleted` signal already exists.
- ~~`user/modules/rts_modules/rts_select.gd:36`: while dragging a selection box, every frame loops over all units and runs `.has()` on the selected group, so the cost grows with the square of the unit count. It also selects at most one unit per frame (`break`), so a box over 500 units takes 500 frames to fill; Ctrl+A and `Group.add_unit` search the group for every unit added.~~ Fixed in Phase 3 scope 1 (2026-10-09): the box tests the acting units and fills in one frame; groups check membership without searching ([results](../gameplay/camera-and-control.md#build-order-1)).
- ~~Unit scenes: two mesh draw calls per unit (body and nose), with directional shadows on.~~ One merged mesh per unit since Phase 2 scope 11. An equipped pickaxe still adds another node per unit.
- `commands/unit_commands/interact_command.gd:32`: `print("Max capacity reached")` runs once per gathering trip, which is about 25 prints per second at 500 units. Printing is slow, especially to the editor's output panel.
- `world/maps/nav_grid.gd`: ~~a tile already baking queues one re-bake instead of dropping the request~~ (that re-bake reused the mesh the map was still merging and was lost; since Phase 4 scope 2 each bake writes its own mesh and a tile's latest bake wins). The navigation map still merges finished tiles asynchronously, so a path query right after a carve can come back empty; anything that re-paths after a re-bake has to allow for that (Phase 4). The map can settle after start-up with tile seams unjoined, so `NavGrid` makes it build once more once it has been quiet (found in Phase 4 scope 3, fixed 2026-10-12).
- ~~`world/buildings/resource/buildings/mine.tscn`: `NearbyResourcesArea` (a 50 m radius, 40 m tall cylinder) is an Area3D per resource building. Phase 2 replaces it with a spatial-partition lookup (rule 5).~~ Replaced by `Map.building_grid` in Phase 2 scope 3.
- First runs of the harness: 240 fps with no units, then 2–3 fps at 500 units in the editor. See [Baseline](#baseline-2026-09-18) for the measured breakdown.
- ~~`units/materials/*.tres`: the unit materials are `resource_local_to_scene`, so every unit gets its own copy. That will stop identical units being batched or instanced when GPU work starts.~~ Shared since Phase 2 scope 10.
- ~~`units/components/path_finder.gd:21`: unit velocity is only set in the `velocity_computed` callback, so turning off avoidance stops units moving.~~ Fixed in Phase 1.
- `--churn=ROUNDS` in the harness spawns and clears repeatedly; use it to shake out teardown errors.
- Even at 100 units, frames take 135–150 ms for about 2 seconds after spawning, so the 5 s warm-up matters.

## Related

- [ROADMAP](../ROADMAP.md): Phases 0–2
- How the systems built here work: [Scheduler](scheduler.md), [Units autoload](units.md), [Pathing](pathing.md), [NavGrid](nav-grid.md), [Spatial grid](spatial-grid.md), [Heightmap](heightmap.md)
- [Unit Types](../gameplay/unit-types.md)
- [Navigation](../gameplay/navigation.md)
- [Factions](../lore/factions.md)
