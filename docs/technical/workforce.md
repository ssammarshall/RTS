# Workforce

**Status:** Done for Phase 5 scope 3 (job slots, priorities, auto-sort; 2026-10-13); sites and their builders since scope 5, several jobs per building since scope 6, built buildings' haulers since scope 7 (2026-10-26)
**Roadmap phase:** 5

## Summary

Each faction's `Workforce` (`factions/workforce.gd`, `Faction.workforce`) knows its idle workers and its buildings with job slots (sites too, since Phase 5 scope 5), and **auto-sort** puts the first into the second on scheduled thinks, by building priority. Nothing scans units or buildings to find work: both lists are kept up to date by events. The rules are in [Buildings & Construction](../gameplay/buildings-and-construction.md#priorities-and-job-slots-decided-2026-10-13).

## Design

### Slots

- **A building's slots** (`Building.slots`, job script → most workers) are copied from its type when the type is set, so one building can change them (the stress test gives its site mines 100,000). A site takes `BuildingType.site_slots` (builders) and a built building `BuildingType.slots`, copied again when it's built (`Building._make_jobs()`; until scope 5 a site offered none). A `ResourceBuilding` offers no gatherer slots while it has no spawn in range.
- **The jobs a building hands out** are `Building.jobs()`: a site's builders and haulers (one template per job in `site_slots`), or the built building's own `job` and a hauler template for a `Hauler` in its `slots` (a storage's since scope 7). `Building.work_job(unit)` is the one with the most free slots that the unit may take (ties: slot order), so a building's jobs fill evenly; auto-sort, right-clicks and `F` all go through `assign_worker()`.
- **`Building.fixed`** (job script → count) holds the counts the player set, a protected target: it replaces the slot count as the cap, auto-sort never takes from it, and workers over a lowered count lose their job (`set_fixed()`, a count below 0 hands the job back to auto-sort).
- **A job holds one slot** at its `Job.workplace`: `Job.work_at(unit, building)` gives the old slot back and takes the new one (`Building.take_slot` / `release_slot`, which keep `workers` and a count per job). `Unit.set_job()` gives the slot back when a job ends. A Gatherer takes its slot when it connects to its mine (`_connect`), so a gatherer that switches mine moves its slot.
- **Hand-outs check for a slot:** `Interactable.assign_worker()` (`give_job()` until scope 5) only hands out a job with a free slot (RTS right-click, a finished site's builders, auto-sort) and returns whether it did. **`F` takes a place** (`assign_worker(unit, true)`, 2026-10-23): at a full building, `make_room()` ends the job of the newest worker the player isn't driving, which goes back to auto-sort like any slave the game freed; a pile does it at the nearest mine it delivers to that has one. A pile (`ResourceSpawn.has_slot_for`) has a slot if any mine it delivers to has one; the gatherer then takes the nearest mine with a free slot, and only switches (a nearer mine, a full mine, a removed one) to one with a free slot or its own (`Gatherer._can_work_at`).

### Idle workers

- **Idle:** registered, in a faction, no job, a caste with jobs (warriors are never listed), and not `held_by_player`. `Unit._update_idle()` tells its faction's workforce whenever one of those changes: register / unregister, `set_job`, `set_type`, a faction change.
- **`held_by_player`** is set by `Unit.take_control()` (an RTS move or work order, moving or interacting in third person) and cleared when the unit gets a job, so a slave you ordered stays where you sent it. A slave the game freed (building removed, pile used up, retyped, over a lowered count) isn't held: it takes what it carries to storage and goes back to work ([Logistics](logistics.md#loads-that-cant-be-used)).
- The list is an array with an index per unit, so adding and removing are O(1).

### Auto-sort

- **One wake-only think per faction** (`Scheduler.add(_think, INF)`), woken on changes: a unit becomes idle, a building joins (built, or placed under the map with a faction), a slot is given back, a spawn comes in range of an empty mine, a priority or count changes, auto-sort is turned on. With nothing to do it sleeps.
- **Buildings join** when they're under the map, in a faction, with jobs to hand out and slots (a site with its builder slots; it stays in when it's built, its slots switching), and leave when any of that stops or `remove()` is called (at once, not at the end of the frame, so nobody is placed in a building that's being freed). They're kept sorted by priority (1 first; a change re-files the building).
- **Each think**, within a 0.5 ms budget (`BUDGET_USEC`; it wakes itself for the next tick if it runs out):
  1. **Idle workers first:** each goes to the nearest building with a slot its caste may take, at the highest priority that has one (`_best_for`; only a building nearer than the best so far is checked for a slot, a free one in any of its jobs the unit may take; each open building's position and jobs are read once per think). A worker driven by the player is skipped.
  2. **Then taking from lower priorities:** a building (without a fixed count) whose slot has stayed open for `STEAL_DELAY` (5 s) since a think first saw it unfilled takes a worker from the lowest-priority building below it that has one it may give up (not fixed, not driven, a caste allowed there). Equal priorities never take from each other. The think schedules itself for the end of the earliest wait.
- **`Workforce.auto_sort`** (default on) is the faction setting; turning it on wakes the think. The stress test turns it off for its faction, since its tests hand out every job themselves; `--test-autosort` turns it on.

## Open questions

- [ ] Placing a worker costs ~50–100 µs, almost all of it starting the gatherer job (the same as a right-click); 500 idle slaves take ~1 s at 0.5 ms a tick. Fine for auto-sort, but worth a look if a slave master orders thousands at once.

## Performance considerations

- Nothing runs per tick: the think only runs when woken, and slot bookkeeping is a few dictionary updates per job change.
- **`--test-autosort`** (2026-10-13, editor build): 500 idle slaves at once over 30 site mines are placed in 54 thinks (0.9 s), worst think 0.56 ms, 56 µs a slave. Before only checking nearer buildings for a slot, `_best_for` alone cost ~157 µs a slave with 30 equal-priority mines.
- Caste counts and idle tracking add ~1.4–1.8 µs to `set_type()` and a few µs to a faction change ([Castes](../gameplay/castes.md#implementation-notes)).
- **Ending a job** (every RTS order ends one) costs 9–11 µs, ~5 µs more than before slots: giving the slot back (a slot given back and taken again at a mine with 100 workers: 2.4–3.0 µs; `workers` is an array, and its linear `erase` measured too cheap at 100 to be worth a dictionary) and idle tracking. 500 units ordered at once: every order landed in 0.17 s (0.13 s before), no frame over 16.6 ms.
- `crowd500`, 3,000 gatherers (auto-sort off, as in every harness test but `--test-autosort` and one `--test-build` case): 2.43 / 7.00 / 8.80 ms, within Phase 4's range.
- **Scope 5 (2026-10-26):** with `work_job()` called on every check, 500 idle slaves took 100–107 µs a slave against 89–92 µs for the scope 4 code in the same session; reading each open building's job once per think brought it to 91–92 µs. (The same code measured 56 µs on 2026-10-13: a slow day.)
- **Scope 6 (2026-10-26):** several jobs per building: 95–105 µs a slave against 83–105 µs for scope 5 (five runs each, alternating), worst think 0.88–1.29 ms against 0.74–0.90 ms; to recheck in scope 12.
- **Scope 7:** a built mine's 50 hauler slots fill evenly with its gatherers, so since 2026-12-23 `--test-autosort`'s two mines have none (with them, its 20 idle slaves all became haulers and the test stopped on script errors). 500 idle slaves: 71–73 thinks, worst think 0.69–0.75 ms, 77.5–80.6 µs a slave (headless, one run each on 2026-12-23 and 2026-12-26), within scope 6's range.

## Implementation notes

- `factions/workforce.gd`, `factions/faction.gd` (`workforce`)
- `world/buildings/building.gd`: `slots`, `fixed`, `workers`, `jobs`, `work_job`, `has_free_slot`, `has_slot_for`, `make_room`, `free_slots`, `take_slot` / `release_slot`, `set_fixed`, `_update_workforce`, `_make_jobs`; `world/stock_holder.gd`: `priority`, `faction`; `world/interactable.gd`: `assign_worker`, for buildings and resource spawns alike ([Building Classes](building-classes.md))
- `world/buildings/building_type.gd`: `priority` (default 3), `slots`, `site_slots`
- `units/jobs/job.gd` (`workplace`, `work_at`), `units/jobs/gatherer.gd` (`_can_work_at`), `units/jobs/builder.gd`, `units/jobs/hauler.gd` ([Logistics](logistics.md))
- `units/unit.gd`: `held_by_player`, `_update_idle`
- Harness: `benchmarks/autosort_test.gd` (`--test-autosort`)

## Related

- [Buildings & Construction](../gameplay/buildings-and-construction.md)
- [Castes](../gameplay/castes.md)
- [Scheduler](scheduler.md)
