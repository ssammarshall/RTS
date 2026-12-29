# Camera & Control Modes

**Status:** Done (Phase 3, designed 2026-10-09, built 2026-10-11)
**Roadmap phase:** 3 (top priority after the foundation)

## Summary

The player can swap between classic RTS control and directly controlling a single unit of their faction in third person, with a follow camera in RTS between the two.

## Design

### Controls (decided 2026-10-09)

| Mode | Input | Does |
|---|---|---|
| RTS | `V` | Take over the selected unit (the first, if several are selected) |
| RTS | `Space`, or double-click a unit card | Follow the selected unit, or that card's unit |
| RTS | WASD, edge pan, `Space` | Stop following |
| Third person | mouse, wheel | Look around the unit; camera distance |
| Third person | WASD, `Shift`, `C` | Walk, run, crouch |
| Third person | `E` | Interact with the building in reach |
| Third person | `F` | Work here: take the building's job |
| Third person | `V` | Back to RTS |

- `Esc` does nothing in either mode, so it stays free for a pause menu (decided 2026-10-09).

### RTS mode (existing)

Standard top-down RTS camera and controls. From Phase 3, selection and orders only take units of the player's faction (`User.faction`).

- **A left-click selects a unit of yours, or anything that's an `Interactable`:** a deposit, a cart, a ground pile, a building or an unbuilt site, shown in the selection panel. Left- and right-clicks hit the same layers (`RTSController.CLICK_MASK`). A placement preview can't be selected.
- **Fixed 2026-12-28:** a left-click only hit the `WORLD` layer, so carts, ground piles and unbuilt sites, which are only on `BUILDING`, couldn't be selected.

### Unit follow (RTS camera)

- The camera follows a unit, keeping the **current distance offset**: it keeps its height above the unit, and the unit stays at one spot on screen.
- It frames the unit off-center: centred left to right, a little below the middle (`FollowCamera.FRAME`, 60% down the screen). Starting to follow flies there in 0.6 s without turning the camera.
- Turning orbits around the unit, and zooming moves the camera toward or away from it.
- WASD, edge panning or `Space` stop following, as does the unit leaving the game.

### Third-person mode

- **`V` on the selected unit takes it over; `V` again goes back to RTS** (decided 2026-10-09). Only units of your faction can be taken over.
- **Transition:** the camera flies from the RTS view to behind the unit's shoulder (eased, 0.6–1 s: a little longer the farther it starts). A **wind rushing past** sound plays during every flight, in and out, stretched to last the flight, its pitch rising slightly as the camera dives toward the unit and falling as it pulls out (changed 2026-10-11: it used to play only on the way in from more than ~40 m).
- Going back flies up to the RTS height and pitch you came from, centred on where the unit is now.
- The camera orbits the unit with the mouse and stays out of terrain and buildings.
- **Third-person controls:**
  - Basic movement: walk, run, crouch at the type's speeds (no jumping, decided 2026-10-02)
  - Interacting with buildings (`E`): the building's one action, exactly what an AI unit does there: take the tool and deposit at a mine, gather a load at a pile, ~~finish an unbuilt building~~ build at a site while there's delivered material to build with (since Phase 5 scope 5; moving stops it)
  - Assigning yourself to a job (`F`, see below)
  - Combat (Phase 7)
- A prompt shows what `E` and `F` do at the building in reach. It only shows actions the unit's type has (decided 2026-10-09).
- **Other units keep working** while you're in third person: their jobs and orders run as before (decided 2026-10-09). Units following the controlled one come with [formations](formations.md) and the [chief](chief.md).

### Assigning yourself to a job

- In third person, `F` at a building gives the unit that building's job (since Phase 5 scope 6 the one with the most free slots, e.g. Builder or Hauler at a site), if its type allows the job and has the Self-assign action (decided 2026-10-09: any job the type allows; caste limits come with [castes](castes.md) in Phase 5). **At a full building, the controlled unit takes another worker's place** (decided 2026-10-23): the newest worker the player isn't driving loses its job and goes back to auto-sort. At a pile, the same happens at the nearest mine it delivers to. RTS right-clicks on a full building are still refused.
- **The unit then does the job automatically, exactly as if it weren't player-controlled.** The camera stays with it.
- **Taking back control: any movement key ends the job** (decided 2026-10-09). `F` at a building puts the unit back to work.
- A unit taken over while it already has a job keeps working until you move it.
- This replaces the earlier "automated resource collection toggle" and covers every job, not just gathering.

### RTS orders and jobs (decided 2026-10-09, built 2026-10-11)

- **A move order ends the unit's job,** the same rule as moving it yourself in third person. Right-clicking a building puts it back to work.
- **The cart** (Phase 5 scope 7, decided 2026-10-26): right-clicking it with slaves selected sends only the nearest one to take it up; move orders then pull it. Right-clicking it with its puller selected, or giving the puller a job, lets go. In third person `E` at the cart shows "E: Pull" and takes it up, and while pulling shows "E: Let go — Cart" ([Settlements & Territory](settlements-and-territory.md#the-cart-decided-2026-10-26)).
- **Right-clicking a building drops what the unit was doing, unless Shift is held:** the walk to a move order's spot ends, and an unbuilt building also ends the unit's job (decided 2026-10-12; a built building replaces the job with its own). With Shift the unit finishes its move first. **Since Phase 5 scope 5** a site replaces the job with its Builder job too, so it no longer ends the job first; a full site, or a caste that may not build, refuses the unit, which keeps its job.
- Until now the job stayed (found 2026-09-27): when the move finished, the unit took the job's *next* command, so a gatherer that was walking to the pile went to the mine next with whatever it was carrying.

### Build order

This is the top feature priority after the performance foundation (Phases 0–2), so it comes **before** navigation, construction, formations and the chief. Parts that depend on later systems are added later:

| Part | Arrives in |
|---|---|
| Follow camera, swap/zoom, wind sound, movement, self-assigning to existing jobs (gathering), interacting with existing buildings | Phase 3 |
| Self-assigning to hauling, construction, production | Phases 5–6 ([Buildings](buildings-and-construction.md)) |
| Third-person combat | Phase 7 ([Combat](combat.md)) |
| Leaders giving orders while controlled | Phase 9 ([Chief](chief.md)) |

## Phase 3

### What shaped the design

Found reading the code (2026-10-09):

- **The third-person camera fits the existing rig.** The RTS camera is a free camera, not an orbit: `User` holds the position (zoom is its absolute height, 0–55 m) and yaw, `CameraRig` the pitch, and its `SpringArm3D` sits at length 0. Third person puts the pivot at the unit and lengthens the spring arm. The arm collides with `WORLD` (the terrain is on layers 1 and 5, built buildings on 1), so the camera stays out of hills and walls for one shape cast per tick.
- **The camera moves in `_physics_process`, after `Units`** (priority −999), so a camera following the unit node moves in the same tick as the unit. Both update 60 times a second with interpolation off, which may judder on a high-refresh screen.
- **The controlled unit can stay in the act loop.** `Unit.lowest_detail` is copied from the type onto the unit, so pinning it to Full keeps the round robin from demoting the unit, with no change to the detail check. `Unit.act` gets one branch: driven by the player or by its path.
- **The callback body doesn't change the feel.** `UnitController.integrate()` (the callback) and the act loop's direct mode compute the same velocity and turn from the same inputs, once per tick; Phase 0 only measured a cost difference. Direct mode reuses the unit's pooled body.
- **Interacting is already a command.** `InteractCommand` at a mine takes the tool and deposits, at a pile gathers a load, at an unbuilt building finishes it (since Phase 5 scope 5 a `BuildCommand` builds at a site over time); a unit already in reach doesn't path. Piles and buildings are both `Interactable`s ([Building Classes](../technical/building-classes.md)), so one `Map.interactable_grid` query finds whatever is in reach. Self-assigning is `Interactable.assign_worker()`, the call an RTS right-click makes, which checks the type's `allowed_jobs`.
- **The player and the AI would fight over the unit.** An `InteractCommand` whose unit is moved out of reach paths back to the target. Moving the unit yourself has to end its command and its job: the roadmap's "RTS orders vs jobs" problem.
- **Views from the ground put the whole map on screen.** Every unit in the frustum is at least Reduced, at any distance. From the ground (and already from the RTS camera tilted up to its −0.1 rad pitch limit; the far plane is the default 4,000 m) most of 3,000 units can be in view: at ~6.6 µs per Reduced unit per step, up to ~20 ms. The RTS camera's usual pitch keeps it to ~1,040.
- **There's no player faction.** Nothing reads `Unit.faction`; RTS selects anything in `User.available_units`, and `map_0` lists the red capsules too.
- **Box select is worse than first noted.** Besides `.has()` on the selection for every unit every frame (`rts_select.gd:38`), it selects at most one unit per frame (`break`), so a box over 500 units takes 500 frames to fill. Ctrl+A and `Group.add_unit` search the group for every unit added too.
- `run_speed` (8 m/s) is below `speed` (10) in both capsule types. The project has no audio yet, so the wind needs a sound file.

### Decisions (2026-10-09)

- **Controls:** `V` takes over the selected unit and goes back; `Esc` stays free. `Space` or double-clicking a unit card follows a unit in RTS.
- **Third person reuses the camera rig:** pivot at the unit's shoulder, spring arm for distance and collision. New camera modules `FollowCamera` and `ThirdPersonCamera` beside `RTSCamera`; a new `ThirdPersonController` beside `RTSController` for input, with its modules in `user/modules/unit_control_modules/`.
- **The controlled unit drives its pooled RigidBody3D in direct mode from the act loop,** like Full AI units but with the player's input, softer acceleration and a ground ray. This reverses the Phase 0 choice of a callback body (`_integrate_forces`) for the player-controlled unit: same velocity math, no new body type. The callback stays the fallback if it feels off.
- **Moving a unit yourself ends its job:** WASD in third person, or a move order in RTS. `F` at a building, or a right-click in RTS, puts it back to work. Pulled in from the roadmap's Unplanned list.
- **No control tiers** (decided 2026-10-09): every unit is a generic unit, and each type has its own actions. What slaves, livestock and every other type can do is worked out when those types are designed ([Unit Types](unit-types.md)). `UnitType.control_tier` goes.
- **Other units keep working** while you're in third person. **Self-assigning** is open to any job the type allows, if the type has the Self-assign action; caste limits wait for Phase 5. **Prompts only show actions the type has.**
- **Ground-level views get a far ring:** units in view beyond a distance go Dormant and aren't drawn, in both camera modes. The distance is picked from measurements (scope 7): **200 m** (decided 2026-10-11).

### Done when

- From RTS, the player can take over any unit of their faction, walk it, gather and deposit by hand, finish a building, put it to work and take it back, and return to RTS. A unit's job survives being taken over and released. *(Met 2026-10-11, `--test-control`.)*
- 3,000 gathering units: the `crowd500` camera still meets the dev-machine margin, and so does a new ground-level `third` camera with the controlled unit at a site. *(Met 2026-10-11: `crowd500` 2.47 / 9.31 / 10.9 ms; `third` with a controlled unit 2.16 / 6.62 / 8.81 ms.)*
- The swap flight across the map: no frame over 16.6 ms. *(Met 2026-10-11: worst 11.2 ms; 1,519 m across the map 5.1 ms in, 9.3 ms back out.)*
- Box-selecting 500 units fills in one frame; dragging a box costs ≤ 1 ms a frame with the crowd camera's ~1,040 units on screen (changed 2026-10-09 from "over 3,000": all 3,000 on screen is the overview camera, which the game's camera can't reach, and scope 7's far ring caps what a tilted camera shows). *(Met 2026-10-09 in scope 1: in one frame; 0.57–0.64 ms; 1.9 ms with all 3,000 on screen.)*

### Build order

Each scope is one commit, measured or checked before the next. The harness is updated alongside each.

*RTS groundwork*

1. *(built 2026-10-09)* **Box selection.** The selection is the user's units in the box now (shrinking it deselects) and the unit under the mouse, plus what was selected before the drag (Shift or Ctrl held). The box only counts once it's dragged past the dragbox's threshold, so a click selects the unit under the mouse. Recomputed every frame, so units walking in or out of a still box update too. Changed from the plan:
   - **Candidates are `Units.acting`, not a ground footprint from `Units.grid`:** units on screen are never Dormant, so the acting list already holds them, and a footprint needs rays through the box's corners, which miss the ground when the camera is tilted up. Each candidate is projected with the camera's matrix once per frame (no `unproject_position` call) and tested against the box in clip space.
   - **Membership is the group's own index** (`Group._index`, unit → its index in `units`), not flags on the unit: the selected flag and `group_num` don't always match group membership (control group 10 holds units with `group_num` −1). Removal swaps in the last unit, so a group's order isn't kept (nothing reads it).
   - The drag's units carry the last frame they were in the box (`RTSSelect._boxed`), so finding the ones that left is one pass over them, and only when fewer were seen than the drag holds.
   - Until the box is dragged out it's a click: units the mouse was over stay selected, so a click whose mouse slips off the unit still selects it.
   Results (`--test-box`, 3,000 gathering units, a box over the whole screen, 120 frames; before → after):

   | | ~500 on screen (`crowd500`) | ~1,040 (`crowd`) | all 3,000 (`overview`) |
   |---|---|---|---|
   | Box fills | never: 1 unit per frame (120 after 120 frames) → **in the first frame** (± a unit or two at the box's edge) | same | same |
   | Per frame while dragging | 0.10 ms while it still added a unit each frame, 6.8 ms once nothing new was in the box → **0.27–0.34 ms** | 0.11 / 6.8 → **0.57–0.64 ms** | 0.14 / 7.0 → **1.9 ms** |
   | The frame selecting them all | — | — | 1.9–2.7 / 3.6–5.5 / 10.3–10.6 ms |
   | Shrinking to the left half / to an empty box | 1.0 / 0.6 ms | 2.2 / 0.7 ms | 6.2 / 4.2 ms |

   - The old code looked cheap per frame only while it was still adding a unit each frame, because it stopped at the first unselected unit in the box; once nothing new was in it, it searched the selection for every available unit (6.8 ms at 3,000).
   - **Ctrl+A over 3,000: 131 → 6.6 ms;** clearing that selection 4.0 → 3.0 ms. Selecting or deselecting a unit costs ~3 µs (its ring and `selected` signal), which is the worst frames above.
   - Per unit in the box per frame: ~0.2 µs to read its position and test it, ~0.3 µs for the bookkeeping (GDScript dictionary reads and writes).
   - Checked on `map_0`: a box over the screen takes the three green capsules, not the red ones; shrinking it deselects them; a unit selected before a Shift-drag stays when the box shrinks.

   Files: `rts_select.gd`, `group.gd`.
2. *(built 2026-10-09, before scope 1, whose grid query needs a quick ownership check instead of searching `available_units`)* **Player faction.** `User.faction`, and `User.owns(unit)`: the unit is in that faction, or the user has none (any unit, for test scenes). `RTSSelect.select_unit` checks it, so click, hover-while-dragging, box and unit-card select only take your units, and so does Ctrl+A; orders and control groups come from the selection. Picking no longer searches `available_units`. Taking over (scope 6) will check it too. `map_0`'s player is green, and the red capsules left `available_units`; the stress test sets its user to the faction it spawns. Checked: on `map_0` the three green capsules select and the three red ones don't, Ctrl+A takes 3; `--test-select` unchanged (9.1 µs per pick). Files: `user.gd`, `rts_select.gd`, `map_0.tscn`.
3. *(built 2026-10-11)* **Control tiers removed.** `UnitType.ControlTier` and `control_tier` are gone; the action flags stay, per type. The capsule types never stored a tier (Full was the default); the local `big_capsule.tres` lost its `control_tier` line. Checked: `--test-types` all OK. Files: `unit_type.gd`.
4. *(built 2026-10-11)* **Move orders end jobs.** `Unit.take_control()` ends the job, then clears the commands (the other way round, clearing would start the job's next command); `RTSOrder.stop_order` calls it before each unit's `MoveCommand`, Shift or not, and third-person movement (scope 8) will reuse it. A unit on coarse trips settles when its `TripCommand` exits, with the load it would carry by then; the job's pile and building are still known after the job is dropped. Shift-queued moves still chain through the path queue. Right-clicking a building already replaced the job. Checked (`--test-orders`, 5 of a site's gatherers ordered 35 m away, then the mine right-clicked): before, all 5 kept their job and went back to work; after, Full units arrive in 6.0 s and Dormant units on coarse trips in 2.4 s, all 5 without a job and still there 2 s later, and all 5 back on a Gatherer job after the right-click. `--test-units` unchanged. Files: `unit.gd`, `rts_order.gd`.
   - **Fixed 2026-10-12 (found playing):** right-clicking a building during a move order, without Shift, made the unit finish the move before going to work (gather, fetch a tool, build). `Group.cancel_commands` cleared the commands, but a `MoveCommand` leaves its leg running when it exits (that's how Shift-queued moves chain), so the job's first leg was queued behind the move. It now ends each unit's leg before clearing its commands. Checked (`--test-orders`, now also ordering the 5 to a spot 50 m away and right-clicking the mine a tick later): before, all 5 walked the whole move (5.2 s); after, Full and Dormant units turn for the mine in the same tick, none within 48 m of the spot; with Shift all 5 still reach the spot first (within 1 m) and then go to work. Files: `group.gd`.
   - **Decided and built 2026-10-12:** right-clicking an unbuilt building without Shift ends the unit's job, as a move order does, so the job's events (its pile running out, its mine freeing space) can't pull it off the site, and it doesn't return to the old job after building. A built building already replaced the job with its own. Files: `rts_order.gd`.
   - **Fixed 2026-10-12 (found with the above):** right-clicking an unbuilt building a unit had already been sent to (again, or after a move order) left it standing: `Building.assign_worker` skipped units already in `pending_workers`, after the right-click had cleared their commands. It now always hands the unit its `InteractCommand`. Checked (`--test-orders`, an unbuilt mine 60 m from the site right-clicked, again a tick later, then again a tick into a move order): before, the 5 kept their jobs and none was heading there after the second right-click, and the mine wasn't built after 10 s; after, all 5 without a job and heading there each time, built after 3.7 s (Full) and 3.9 s (Dormant). Files: `building.gd`.

*Cameras*

5. *(built 2026-10-11)* **Follow camera.** `Space` follows the first selected unit (or stops following); double-clicking a unit card follows that unit, through the existing `SignalBus.unit_focus`. `CameraRig.follow(unit)` / `stop_following()` and the `UNIT_FOLLOW` mode run a new `FollowCamera` module. How it works:
   - Each tick it applies the RTS camera's turning (`RTSCamera.camera_rotate`: Q/E and the middle mouse button) and zoom (which scales its `distance` between 8 and 90 m), then puts the camera `distance` back along the ray through `FRAME` (the screen point 50% across, 60% down) from the unit. Turning therefore orbits the unit, and the unit stays exactly at that spot.
   - Starting to follow measures `distance` along that ray at the camera's current height above the unit, and flies there over 0.6 s (eased, toward where the unit is now) without turning. Changed from the plan: the old double-click fly-to also turned the camera to face the unit and didn't follow; it's replaced, and `RTSCamera`'s focus code (`set_camera_focus_pos`, `camera_focus`) and the `follow_unit` stub are gone.
   - WASD or the mouse at the edge-pan margin stop it (the RTS camera then moves as usual), and so does the unit leaving the tree. Stopping hands the RTS zoom its new height.
   - **`Units.pin(unit, level)` / `unpin(unit)`:** the unit's `lowest_detail` becomes the higher of its type's and the pin (`Unit.pinned_detail`), and a lower unit is raised at once (`_raise`, shared with `retyped`). `set_type` keeps a pin, and `Unit.reset` clears it. The followed unit is pinned at Reduced: a Dormant one on coarse trips un-parks before the flight, so the camera flies to where it really is instead of seeing it hop up to ~25 m when the round robin reaches it.
   Checked (`--test-follow`): a Dormant unit on coarse trips is Reduced at once (115 µs with the un-park); over 3 s of working, 1 s of zooming in (60 → 28 m) and 1 s of turning (87°), the unit is drawn 0.0 px from `FRAME`; WASD stops it and unpins the unit; `Space` follows and stops; the card's double-click signal follows; the unit being freed stops it. Check by feel: the framing point, the flight time, the zoom rate (~12% per wheel notch). Files: `camera_rig.gd`, `camera/modules/follow_camera.gd` (new), `rts_camera.gd`, `rts_controller.gd`, `units.gd`, `unit.gd`.
   - **Fixed 2026-10-11 (found playing):** while following, move orders went to wherever the mouse was when following began. `CameraRig.mouse_current_position` was only refreshed by `RTSCamera`, which doesn't run while following, so orders, the order preview, box select, placement and the hover pick all read a stale position. The rig now refreshes it every tick in every mode; `--test-follow` checks it.
6. *(built 2026-10-11)* **Swap into third person and back, camera only.** `V` on the selected unit of your faction (the first, if several) calls `User.take_over`; `V` in third person calls `User.leave_unit`. How it works:
   - **The rig:** `ThirdPersonCamera` puts the `User` node (the pivot) 0.3 m above the unit's head each tick, the rig's pitch tilts the `SpringArm3D`, whose length is the distance (5 m, 2–12 with the wheel, eased) and which pulls the camera in front of terrain and built buildings, and the camera's `h_offset` (0.6 m) puts the unit a little left of centre. The camera follows the unit node in the same tick as the unit moves.
   - **Mouse look** turns the `User` (yaw) and the rig (pitch, −1.3 to 0.4 rad) on each mouse event, not once per tick, with a captured mouse.
   - **Flying in** (eased) blends the pivot from the RTS camera's position to the unit's, the pitch to −0.3, the arm from 0 and the shoulder offset from 0; the yaw stays, so the camera dives in the way it was looking. **Flying out** blends back to the RTS height and pitch it came from, centred on where the unit is now (at least 10 m above it), then the rig is back in RTS mode (`CameraRig.land`, `landed`). Each flight takes 0.6 s plus 0.4 s per 100 m of the pivot's path, up to 1 s at 100 m (`fly_time`, changed 2026-10-11 from a fixed 0.8 s).
   - **Wind:** an `AudioStreamPlayer` on the rig plays `CameraRig.wind_sound` on every flight, in and out, whatever the distance, at −8 dB, with its pitch scaled so it lasts exactly the flight (sound length ÷ `fly_time`). Over the flight the pitch sweeps linearly up flying in and down flying out (added 2026-10-11): from −10% to +40% flying in and mirrored flying out (`WIND_SWEEP_FROM` / `WIND_SWEEP_TO`, tuned by ear), divided by the sweep's average so the sound still ends with the flight (decided 2026-10-11, after the stronger sweep ran out early flying in and was cut off flying out). `--test-swap`: ×0.78 → ×1.21 of the fitting pitch on a flight in, ×1.29 → ×0.72 out, 0.79–0.80 s of the 0.80 s sound played both ways. Changed 2026-10-11 from "only flying in from more than 40 m, louder with the camera's speed": short flights were silent. It holds a generated placeholder, `camera/wind_placeholder.wav` (decided 2026-10-11): 0.8 s of white noise through two low-passes whose cutoff sweeps up and back down, with slow gusts and a fade in and out. At 0.8 s it plays at its own pitch on a typical flight and at 0.8–1.33× pitch across the range; a real sound should also be about 0.8 s long.
   - **Input:** `User.MODE.UNIT_CONTROL` hands input to a new `ThirdPersonController`. `RTSController.release_inputs()` resets its mode and the held keys (camera movement, rotation, zoom, Shift, Ctrl), whose releases it won't see; the RTS GUI hides while in third person.
   - **The unit** is pinned Full (`Units.pin`), keeps doing what it was doing, and is unpinned when the camera lands back in RTS. A followed unit stops being followed. If it leaves the game, the camera flies out from where it was.
   Results (`--test-swap`, 3,000 gathering units, from the `crowd500` camera, 119 m from the unit): every check OK; frames average / p99 / worst: RTS 2.85 / 10.2 / 10.7 ms, **flying in 2.53 / 8.29 / 8.79 ms**, third person 2.33 / 8.54 / 10.8 ms (40 Full, 560 Reduced: this view isn't the far ring's worst case, scope 7), **flying out 3.21 / 10.7 / 11.3 ms**: no frame over 16.6 ms (done-when met for this flight). The camera ends 5.0 m from the pivot; flying out lands at the height and pitch it left (97.6 m, −1.10) with the unit at the screen's centre. Check by feel: judder from the 60 Hz camera on a high-refresh screen (if so, interpolate only the camera and the controlled unit), field of view (75°), distance, shoulder offset, pitch range, look speed. Files: `camera_rig.gd`, `camera/modules/third_person_camera.gd` (new), `user.gd`, `user/controllers/third_person_controller.gd` (new), `rts_controller.gd`; the `V` action went into `project.godot` before it.
7. *(built 2026-10-11)* **Far ring.** Units in view stay awake and drawn out to 200 m (decided 2026-10-11), in whichever camera mode. How it works:
   - **Detail:** `Units.far_distance` (200 m). A unit in view beyond it wants Dormant; off screen, units within `NEAR_DISTANCE` (120 m) stay Reduced as before. The check tests the distance before the frustum, so far units skip the frustum test.
   - **Drawing:** `Units.fit_far_ring()`, called once per unit in `Unit._ready`, ends the mesh's visibility range at 190 m with a 10 m margin and a self fade, so it fades out between 180 and 200 m (Godot fades over end ± margin) and is gone where the unit goes Dormant. The selection ring gets a decal distance fade over the same band, and an equipped item's meshes get the range when it's equipped (`Inventory.equip`); the pickaxe hangs 1 m off the unit's side and would otherwise float on its own.
   - **Picking** (`Units.pick`) skips units beyond the ring, so a click can't take a unit that isn't drawn. Box select already only tests acting units.
   - **Harness:** a `third` camera at the third-person pose (5 m behind a unit's head, pitch −0.3) at the site with the most other sites within 300 m ahead, facing them: 1,421 units in view, 229 within 200 m. `--far-ring=M` (0: off) and `--test-far` (units in view by distance, per camera, and a fade-in check). The detail, select and box tests turn the ring off: their crowd and overview cameras sit 100–900 m up, beyond the ring and out of the game camera's reach (55 m).
   Results (3,000 gathering units, `third` camera; frames average / p99 / worst):

   | Ring | Frames | Step | Reduced |
   |---|---|---|---|
   | off | 11.97 / 32.7 / 35.5 ms | 12.9 ms (0.7 steps a frame) | 1,601 |
   | 300 m | 2.71 / 11.4 / 15.4 ms | 7.3 ms | 743 |
   | 250 m | 2.65 / 11.0 / 12.5 ms; again 2.78 / 11.3 / 13.9 | 6.9–7.1 ms | 668 |
   | **200 m** | **2.17 / 9.03 / 10.3 ms; again 2.24 / 9.27 / 10.5** | 4.8–5.1 ms | 397 |
   | 150 m | 2.12 / 8.77 / 17.2 ms (one spike) | 4.4 ms | 330 |

   - **200 m meets the dev-machine margin** on the ground-level camera (done-when met for this camera); 250 and 300 m miss p99 by ~1 ms.
   - **GPU at ground level** (render only, `--freeze`; terrain to the horizon, 100 m shadows): 1.33 ms with the ring, 1.50 ms without, against the 4 ms margin. Objects drawn 5,470 → 1,980; render CPU 0.97 → 0.39 ms.
   - **Fading units cost draw calls, not GPU time:** a unit in the fade band is drawn in the transparent pass, on its own, so draw calls go from ~112 to 146–390 depending on how many units are in the band. No hitch when the first unit starts fading (worst frame 2.5 ms, as with none in the band).
   - **The ring shows in RTS too:** at the RTS camera's starting pitch (−0.52 rad) the top of the screen is above the horizon, so units fade out in the top of the view, ~190 m out at full zoom.
   - `crowd500` has ~330 of its 519 units within 200 m now (383 Reduced with the off-screen ones). Scope 11 runs it with the ring and without (for comparison with Phase 2). The swap test, on `crowd500` with the ring: third person 2.06 / 6.53 / 7.32 ms.
   - Checked: `--test-detail`, `--test-select`, `--test-box` (dragging 0.56 ms a frame on `crowd`), `--test-swap`, `--test-follow`, `--test-orders`, `--test-units` all OK.
   Files: `units.gd`, `unit.gd`, `inventory.gd`.

*Control*

8. *(built 2026-10-11)* **Movement.** WASD walks the controlled unit relative to the camera; `Shift` (held) runs, `C` (held) crouches, at the type's `speed`, `run_speed` and `crouch_speed`. How it works:
   - **Input:** `ThirdPersonController` keeps the held keys and, on each key or mouse-look event, sets `Unit.drive`: the keys' direction turned by the camera's yaw, times the speed (crouch beats run). The first movement calls `take_control()` (scope 4), ending the job and commands, and sets `Unit.driven`. Letting go sets `drive` to zero; the unit stays driven, standing, until `V`, which releases the keys and hands it back to the AI (idle, no job). Keys are ignored while the camera flies out.
   - **The unit:** `Unit.act`'s new branch, `_act_driven`, moves its pooled body toward `drive` at `UnitController`'s 80 / 120 m/s² (AI units: 400) and turns it toward where it walks at `turn_speed`. A ray down to 0.3 m below its feet (`WORLD`) is its ground check, so it stands and walks on buildings; on ground steeper than 45° (`Unit.MAX_SLOPE`) the uphill part of `drive` is dropped. It ignores its separation push; others still get pushed by it and step aside. It sleeps when it stands still, like other Full units.
   - **`run_speed`'s default is now 14 m/s** (was 8, below `speed`); the capsule types use the defaults (`unit_type.gd`, not the `.tres` files).
   Checked (`--test-drive`, 3,000 gathering units, a gatherer at site 0 taken over): before moving, it keeps its job; `W` ends the job and commands and walks it at 9.98 m/s along the camera's forward (0.0° off), facing its heading; `Shift` 13.98 m/s, `C` 2.99 m/s; turning the camera 90° turns its walk with it; letting go stops it in 5 ticks and its body sleeps a tick later; from standing to full speed in 8 ticks (80 m/s²: 7.5); on a mine's roof (4 m up) it stays on the roof and walks at 10 m/s; up a 28° slope it rises 4.6 m in 1 s, up a 49° slope 0.03 m; `V` hands it back. Walking through a site's gatherers, the closest came within 0.14 m centre to centre: they step aside, but slower than it walks.
   Measured (split timing, `crowd` camera with the ring off, ~1,050 Reduced units, two runs each): act Reduced 4.19 / 4.26 ms per step with the branch, 4.16 / 4.24 without: unchanged. Check by feel: walking through a crowd, the acceleration, the run and crouch speeds, `C` held rather than toggled. Files: `unit.gd`, `unit_type.gd`, `third_person_controller.gd`.
9. *(built 2026-10-11)* **Interact.** `E` uses the nearest building in reach, shown by a prompt ("E: Gather — Stone Deposit"). How it works:
   - **Finding it:** a new `UnitInteract` module (`user/modules/unit_control_modules/`), run by `ThirdPersonController.physics_update` (`User._physics_process` now calls it in third person), queries `Map.building_grid` each tick around the controlled unit (`Building.AREA_BOUND`, 16 m, plus its reach) and picks the building whose area is nearest within the unit's reach (`Building.area_distance`) and that has something to do. Not while the camera flies.
   - **What it does there:** `Building.interaction_name(unit)` names what the unit's interaction would do, or nothing: an unbuilt building "Build"; a pile "Gather" if it has stone, the unit has the tool it needs and room in its load; a mine "Deposit" if the unit carries its resource and it has room, else "Take Pickaxe" if the unit lacks the tool. A building with nothing to do shows no prompt and isn't picked.
   - **`E`** ends the unit's job and commands (`take_control()`), makes it driven, and hands it the AI's own `InteractCommand`, so the result is exactly an AI unit's. Walking cancels it: each tick, a driven unit with a command and keys held is taken back.
   - **The prompt** is a `Label` on a new `ThirdPersonHUD` (`ui/third_person/`, a `CanvasLayer` on the `User`), shown while in third person (the RTS GUI is hidden) and hidden as soon as `V` is pressed. Only actions every unit has so far (interacting is open to every type); `F` joins it in scope 10.
   Checked (`--test-interact`, 3,000 gathering units, a gatherer at site 0 taken over, its tool and load taken away): at a pile without a pickaxe, no prompt; at the mine "E: Take Pickaxe — Stone Mine", `E` gives it the pickaxe; at the pile "E: Gather — Stone Deposit", a full load (10) in 11 ticks, then no prompt; back at the mine "E: Deposit — Stone Mine", load 0, then no prompt; walking 2 ticks into a gather cancels it (load 1 of 10); at an unbuilt mine "E: Build — Stone Mine" builds it; `V` hides the HUD. Finding the building costs 4.4–7.2 µs a tick with 181 buildings on the map. Found while testing: a mine's collision reaches past its area's sides, so a unit pressed against those sides can't reach the area; its front (the area's offset side) works, which is where the AI's units go. Check by feel: the prompt's place and size, and whether a pile should say why it can't be gathered (no pickaxe, full load) instead of showing nothing. Files: `third_person_controller.gd`, `unit_interact.gd` (new), `third_person_hud.gd` / `.tscn` (new), `user.gd`, `user.tscn`, `building.gd`, `resource_building.gd`, `resource_spawn.gd`.
10. *(built 2026-10-11)* **Work here.** `F` at a building with a job the unit's type allows, if the type has the Self-assign action, gives the unit that job; the AI drives it and the camera stays. How it works:
   - **Offered:** `UnitInteract` picks the nearest building in reach with something for `E` or `F`. `F` needs the building's `job`, `allows_job` and `UnitType.Action.SELF_ASSIGN`. One prompt line names both: "E: Gather · F: Work here (Gatherer) — Stone Deposit", or either alone; a pile the unit can't gather from (no pickaxe) still offers `F`, and the job fetches the pickaxe itself.
   - **`F`** clears the unit's commands, hands driving back to the AI (`driven` off, `drive` zero) and calls `Building.assign_worker()`, the call an RTS right-click makes: a built building gives its job, an unbuilt one is built first (the unit is already in reach) and then gives it.
   - **While the AI works the job** (a job and not driven, also right after taking over a working unit), the HUD's top line shows "Working: Gatherer — move to take control" and building prompts are hidden, so they don't flicker as the AI walks past buildings (decided while building it; `E`/`F` come back once you move). Any movement key ends the job (scope 8).
   - **`V` while it works** leaves it working: back in RTS it's a gatherer like any other.
   Checked (`--test-work`, 3,000 gathering units, a gatherer at site 0 taken over): while working, the job line and no prompt; a step ends the job and the line; at a pile without a pickaxe "F: Work here (Gatherer) — Stone Deposit", `F` gives a Gatherer job, and the AI fetches the pickaxe (1.9 s), gathers (1.5 s later) and deposits (1.7 s later) with the camera on it; `W` ends the job; with a pickaxe "E: Gather · F: Work here (Gatherer) — Stone Deposit"; a type without Self-assign, or without the Gatherer job, gets only "E: Gather" and `F` does nothing; at an unbuilt mine "E: Build · F: Work here (Gatherer) — Stone Mine" builds it and takes its job; `V` while working: still a gatherer in RTS. `--test-interact` updated for the combined prompt. Check by feel: hiding prompts while the AI works, the job line's wording. Files: `unit_interact.gd`, `third_person_controller.gd`, `third_person_hud.gd` / `.tscn`.
11. *(built 2026-10-11)* **Results.** No game code: the end-to-end test and the matrix.
   - **`--test-control`** (3,000 gathering units, through the controllers' input from RTS, walking with held `W` and the camera turned toward each point): `V` on a working gatherer and `V` again without moving: same job throughout, still working, unpinned. Then: walk to the mine (1.2 s; the first step ends the job; `E: Deposit` for its load), walk to a pile and gather a load of 10 by hand (4.1 s), walk back and deposit (3.6 s, load 0), walk to an unbuilt mine and finish it (3.3 s), `F` there (a Gatherer job; its first load in the new mine 2.3 s later, camera on it), a movement key takes it back, `F` again and `V`: back in RTS with the same Gatherer job, working. All 3,000 units on a job before and after. Every step OK.
   - **The matrix** (3,000 gathering units, 30 s each, `--record`; editor build, with the editor open):

   | Camera | avg / p99 / worst | Step | Full / Reduced | Margin |
   |---|---|---|---|---|
   | `crowd500` (ring on, as the game is) | 2.47 / 9.31 / 10.9 ms | 4.6 ms | 0 / 381 | met |
   | `crowd500`, ring off (Phase 2's view) | 2.67 / 10.1 / 12.8 ms | 5.5 ms | 0 / 528 | p99 0.1 ms over (Phase 2: 2.54 / 7.57 / 9.86, and 10.1–10.2 on noisier days) |
   | `third` (static, ground level) | 2.18 / 8.98 / 9.82 ms | 4.7 ms | 15 / 393 | met |
   | `third` with a controlled unit at the site (`--control`) | 2.16 / 6.62 / 8.81 ms | 4.4 ms | 35 / 400 | met |

   - The controlled run starts recording ~3 s later (the take-over and its flight), when more Dormant gatherers are on coarse trips (scheduler 0.58 against 1.24 ms per step), so its p99 reads lower than the static view's; both meet the margin. The controlled unit's own cost (direct-mode body, ground ray, building query, spring arm) doesn't show.
   - **Swap flights** (`--test-swap`): 118 m from `crowd500`, in 2.46 / 6.95 / 11.2 ms and out 2.52 / 6.97 / 7.48 ms; **across the map** (1,519 m from the `empty` camera's corner, in 1 s) in 1.98 / 4.66 / 5.11 ms and back out 2.42 / 7.53 / 9.33 ms; a 10 m hop 9.0 ms worst. No frame over 16.6 ms.
   - **Box select** (`--test-box`, ring off): 500 units fill in the first frame; dragging 0.26 ms a frame with ~500 on screen, 0.55 ms with ~1,040, 1.8 ms with all 3,000; Ctrl+A over 3,000 6.2 ms.

## Open questions

- [x] What input switches modes? **`V` on the selected unit, `V` again to go back; `Esc` stays free for a pause menu** (decided 2026-10-09).
- [x] ~~How does the UI show which actions a Limited-tier unit (slave, livestock) has?~~ **No control tiers** (decided 2026-10-09): every unit is generic and each type has its own actions, worked out when types are designed. Prompts only show actions the unit's type has.
- [x] What do other units do while you're in third person? **Keep working: jobs and orders run as before** (decided 2026-10-09). Following the controlled unit comes with formations and the chief.
- [x] Which jobs can the player self-assign to? **Any job the unit's type allows, if the type has the Self-assign action** (decided 2026-10-09).
- [x] How does the player stop an automated job and take back control? **Any movement key ends the job; `F` at a building puts the unit back to work** (decided 2026-10-09).
- [x] Does the controlled unit's caste limit which jobs it can self-assign? **Waits for castes (Phase 5);** the type's allowed jobs decide until then (decided 2026-10-09).
- [x] **RTS orders vs jobs:** **a move order ends the job,** the same rule as taking back control in third person; right-clicking a building puts the unit back to work (decided 2026-10-09, built in Phase 3).
- [x] Far ring: how far units stay drawn and Reduced from the ground? **200 m** (decided 2026-10-11): the ground-level camera meets the margin at 200 m and misses p99 by ~1 ms at 250 m (scope 7).
- [x] Wind sound: **a generated placeholder** (`camera/wind_placeholder.wav`, decided 2026-10-11) until there's a real sound; drop the real one on the `CameraRig`'s Wind Sound.

## Performance considerations

- **The controlled unit is always Full** (pinned) and drives the unit's pooled RigidBody3D in direct mode from the act loop (decided 2026-10-09, instead of the Phase 0 callback body; see the [movement decision](../technical/performance.md#movement-decision-decided-2026-09-18)). Only one unit is controlled at a time, so this cost doesn't grow with unit count; every other acting unit pays one branch in `Unit.act`.
- **Ground-level views see much further** than the RTS camera's usual pitch. The far ring (scope 7) caps them: units in view beyond 200 m are Dormant and fade out, in both camera modes, so a ground-level view of a full base costs ~400 Reduced units instead of ~1,600 (step 12.9 → 4.8 ms). GPU time at ground level is 1.3 ms. See [Units](../technical/units.md#detail-levels).
- Units near the third-person camera are promoted to Full within the usual 80 m, measured from the camera, which sits a few metres behind the unit.
- Per tick, for one unit: the spring arm's shape cast, the ground ray, and one `Map.interactable_grid` query for the building in reach (4–7 µs with 181 buildings, scope 9).
- No `Timer`s: the flight and the wind run from the camera module's update.
- Box select only tests acting units (on or near the screen), not every unit ([rule 5](../technical/performance.md#the-rules)): ~0.5 µs per unit in the box per frame while dragging (scope 1).

## Implementation notes

- **Controlled unit:** pinned Full with `Units.pin`, in the act loop like any Full unit. Once the player moves it, it's `driven`: `Unit._act_driven` takes `Unit.drive` from `ThirdPersonController` instead of its path, and a second `UnitController` (`Unit._driver`) does the velocity math at the softer default acceleration (80 / 120 m/s²) instead of AI units' 400 (`Unit.ACCELERATION`). Phase 2 made the body a pooled component (scope 8), so taking over a unit only pins it.
- Click/hover selection goes through the spatial grid from Phase 2 (Reduced units have no body to raycast).
- The RTS camera rig moves in `_physics_process` (`RTSCamera.physics_update`), 60 times a second. Physics interpolation is off (measured and left off in Phase 2 scope 9); if it's turned on, the rig is drawn interpolated, and whatever follows the mouse every frame already has it off (the building and order previews).
- `camera/camera_rig.gd`: `enum MODE { RTS, UNIT_FOLLOW, UNIT_CONTROL }`, all built (scopes 5–6): `follow` / `stop_following`, `take_over` / `leave` / `land` and the `landed` signal. `CameraRig.unit` is the unit the camera is on. The rig refreshes `mouse_current_position` every tick in every mode. The mode setter sets the spring arm length to 0 for RTS and follow; in third person `ThirdPersonCamera` drives it.
- `camera/modules/`: `CameraModule` / `RTSCamera` / `FollowCamera` (scope 5) / `ThirdPersonCamera` (scope 6). The modules are `RefCounted` (they were `Node`s that never entered the tree and leaked at exit, fixed 2026-10-11).
- `user/user.gd`: `User.MODE { RTS, UNIT_CONTROL }` picks the controller in `_unhandled_input` / `_process`; `take_over(unit)` and `leave_unit()` switch it (scope 6). `user/controllers/third_person_controller.gd`: `ThirdPersonController`. `project.godot` already has a folder colour for `user/modules/unit_control_modules/`.
- Double-clicking a unit card follows the unit: `AvailableUnitsContainer` → `SignalBus.unit_focus` → `CameraRig.follow` (scope 5; it used to fly there with `RTSCamera.set_camera_focus_pos`).
- Self-assigned jobs reuse the normal job system (`units/jobs/`): `Interactable.assign_worker()` gives the job, and `Unit.take_control()` (scope 4) takes the unit back. `F` sets `Unit.driven` off so the act loop steers the unit along its job's paths again (scope 10).
- Building interactions reuse `InteractCommand` (`commands/unit_commands/interact_command.gd`); a unit already in reach doesn't path. `E` only offers a building already in reach, so the driven unit (which ignores paths) never has to walk there. Each building type names its interaction for the prompt with `Interactable.interaction_name(unit)` (scope 9).

## Related

- [Unit Types](unit-types.md)
- [Chief Unit](chief.md)
- [Combat](combat.md)
- [Performance](../technical/performance.md)
- [Navigation](navigation.md)
- [Units autoload](../technical/units.md)
