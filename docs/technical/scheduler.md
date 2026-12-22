# Scheduler

**Status:** Done (Phase 1, 2026-09-27)
**Roadmap phase:** 1

## Summary

One autoload runs every scheduled *think* in the game, spread over physics ticks under a time budget, so thousands of units never decide things on the same frame and no unit owns a `Timer` ([rules 2 and 3](performance.md#the-rules)).

## Design

### Think and act

- **Act** runs every tick and stays cheap: follow the path, steer, move. Since Phase 2 it runs from one loop in [`Units`](units.md#act-loop).
- **Think** runs only when it's due: decisions, path requests, job and command logic. Each unit has one `ThinkTask` whose callback is `Unit.think`.

### Tasks

- `Scheduler.add(callback, interval)` returns a `ThinkTask`. The first run is at a random tick within `interval`, so tasks added together don't run together. `interval = INF` means the task only runs when woken or rescheduled (every unit uses this).
- The callback gets the **seconds since it last ran** (game time, from ticks), so it can catch up on work like gathering.
- After a run, a task that didn't reschedule itself during the run runs again after `interval`.
- `wake(task)`: run on the next tick (unless it's already due by then).
- `schedule_in(task, seconds)`: run after `seconds`; `INF` unschedules it.
- `remove(task)`: stop it for good (a unit leaving the tree).
- `defer(callable)`: run a one-off callable later, from a separate FIFO with its own budget, at least one per tick. RTS orders land through it, one unit at a time ([Navigation](../gameplay/navigation.md#build-order), Phase 4 scope 6). Path queries went through it until Phase 4 scope 5.

### Timing wheel

- 64 slots, one per tick. A task due at tick `t` sits in slot `t % 64` with `t` stored next to it; each tick only visits its own slot, never every task.
- Rescheduling doesn't search for the old entry. The old entry stays where it is and is skipped when its stored due tick no longer matches the task's. Entries due more than 64 ticks out are put back in their slot when passed.
- The wheel is built in `_init()`, not `_ready()` (fixed 2026-10-13, Phase 5 scope 3): units placed in the main scene enter the tree before the autoloads' `_ready()`, and since auto-sort a unit registering idle wakes a task at once ([Workforce](workforce.md)).

### Budget

- Each tick: last tick's **late** tasks first, then this tick's slot, until `budget_usec` (2,000 µs) is used. The clock is read before every run, so one expensive think can overshoot by at most its own cost.
- What doesn't fit moves to the late queue (one `append_array`) and runs next tick, still before new work. The late queue is a FIFO with a head index, so a backlog isn't copied every tick.
- Then deferred callables run until `deferred_budget_usec` (2,000 µs since Phase 4 scope 6; 1,000 µs before) is used, and `PathQuery.flush()` hands back the last batch of path queries and sends out this tick's ([Pathing](pathing.md#path-queries); outside the budget, it never waits for the worker threads).
- Consumed queue entries are set to null as they're passed, so thousands of removed tasks are freed gradually, not all at once.

### Order in a physics tick

1. `Scheduler` (`process_physics_priority` −1000): thinks, then deferred work (orders), then the path query batch, so an order's path request goes out the tick it lands.
2. `Units` (−999): detail checks, spawns, then every non-Dormant unit's act step.
3. Everything else.

### How units use it

- `Unit.think` runs `PathFinder.think`, `Job.think` and `UnitCommand.think`, then asks the command when it next needs to think (`next_think`). While walking, the next think is at most 1 s away (`FALLBACK_THINK`), so a navigation change is noticed; a Dormant unit's next think is when it arrives, at most 2 s away (`DORMANT_JUMP`).
- A Dormant gatherer on coarse trips thinks once per trip (`TripCommand`, [Units](units.md#coarse-trips)): ~1 think per trip instead of ~4. So does a Dormant hauler (`HaulTripCommand`, Phase 5 scope 6): 6 thinks a second for 40 haulers instead of 32.
- Events wake a unit instead of it polling: a leg ending, a command finishing, building signals (`depleted`, `capacity_available`, …) through the job's re-plan flags.
- A wake during the unit's own think runs another pass at once (at most 3), instead of a separate think next tick.

## Open questions

- [x] Re-base the per-tick budgets for 30 ticks: not needed, physics stays at 60 ticks (decided 2026-10-02 in Phase 2 scope 9). Measured at 30 ticks with 3,000 gatherers: they'd need 4 ms per tick (deferred 2 ms), the same work per game second; 2 ms made every think late and halved the stone delivered, 3 ms lost 11–19% ([details](performance.md#step-cap-and-tick-rate-built-2026-10-02)).
- [ ] Per-job think rates scaled by detail level (planned in [performance.md](performance.md#update-scheduler-think--act); today the rate comes from each command's `next_think` and events).

## Performance considerations

Measured 2026-09-27, editor debug build, 60 ticks ([details](performance.md#scheduler)):

| | |
|---|---|
| Overhead per run (empty callback) | 1.5–1.7 µs; add ~2.3 µs, remove ~0.4 µs per task |
| Wake storm: 3,000 tasks × 20 µs woken on one tick | drained in 32 ticks at ~2.05 ms per tick, worst 2.6 ms |
| Deferred flood: 1,000 × 50 µs | drained in 25 ticks, worst tick 2.05 ms (~50 ticks and 1.05 ms at the old 1 ms budget) |
| 500 units ordered at once (Phase 4 scope 6) | landed in 8 ticks (0.13 s), ~30 µs each |
| 3,000 gathering units, empty camera (all Dormant) | ~0.5 ms per step on coarse trips (Phase 2 scope 12), 17 thinks per step, none late; ~1.9–2.0 ms jumping every leg, the whole budget in most steps and up to 50% of thinks 1–4 ticks late |

The off-screen cost was [Phase 2 scope 12](performance.md#off-screen-cost-coarse-trips-built-2026-10-03): with coarse trips, ~2,500 off-screen gatherers add ~0.7 ms per step on top of the on-screen units, against ~2.0 ms jumping every leg.

## Implementation notes

- `autoload/scheduler.gd`, `autoload/think_task.gd`. The scheduler waits for the path query batch in flight when it leaves the tree (`PathQuery.finish`).
- Stats for the harness: `runs`, `late_runs`, `max_lateness`, `overrun_ticks`, `deferred_runs`, `busy_usec`; the recorder writes them as `sched_*` columns.
- Harness: `--test-scheduler` (`benchmarks/scheduler_test.gd`).

## Related

- [Units](units.md)
- [Pathing](pathing.md)
- [Performance](performance.md)
