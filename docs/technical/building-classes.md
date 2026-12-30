# Building Classes

**Status:** Done (built 2026-12-27, in two steps: `Interactable` with `ResourceSpawn` on it, then `StockHolder` with `Cart` and `GroundPile` on it; step 1's names and type checks revised 2026-12-28; step 2's revision, which renamed `Depot` to `StockHolder`, built 2026-12-29)
**Roadmap phase:** 5 (after the pulled cart, before scope 8)

## Summary

`Building` was split into three classes in one chain, so carts, ground piles and resource spawns don't carry construction, job slots and placement they never use. Nothing the player sees changed.

## Why

- `world/buildings/building.gd` (680 lines before step 1) held four things: reach and work spots, stock and hauling, job slots, and construction. `Cart`, `GroundPile` and `ResourceSpawn` extended it and set `construction_complete = true` to skip the parts that don't apply.
- Scopes 8–11 add to buildings (the lumber camp, mine placement, the building menu, self-assigning). The split gets bigger the longer it waits.
- **Trees aren't the reason:** a node for each of thousands of them is expected to cost too much, whatever they extend ([Buildings & Construction](../gameplay/buildings-and-construction.md#performance-considerations)). Scope 8's measurements decide how they're stored.

## Design

```
Interactable (StaticBody3D)      something units walk up to and use
├── ResourceSpawn                what it holds, and its Gatherer job
└── StockHolder                  holds stock and is on its faction's board
    ├── Cart
    ├── GroundPile
    └── Building                 built, staffed and placed
        └── ResourceBuilding
```

| Class | Holds |
|---|---|
| **`Interactable`** (`world/interactable.gd`) | `type`, the mesh, collision shape, `interaction_area` and selection; its place in `Map.interactable_grid`; the navmesh obstruction, if units collide with it; reach (`in_reach`, `area_distance`, `reach_along`) and its cache; work spots; `moving` (from the pulled cart) and `moved()`; `interactables_near`; `remove()` and `removed`; `set_interactable_collision_layer`; what it answers callers (below): `unit_interaction`, `interactions_left`, `interaction_name`, `info`, `units_for_order`, `assign_worker` |
| **`StockHolder`** (`world/stock_holder.gd`) | `stock`, `faction`, `priority`, `gives`, `storage`; stock reserved and on its way; everything posted on the board (`_post`, `_check_room`, `_update_board`); `spare_of`, `need_of`, `room`, `reserve`, `expect`, `pick_up`, `deliver`, `take`, `takes_back`; haulers waiting for its outputs; `removed_when_empty` |
| **`Building`** (`world/buildings/building.gd`) | the site (cost, `deliver` and `need_of` while it's one, builders, progress, `cancel`, `complete_construction`); job slots, workers, waking the waiting ones, and the workforce; the placement preview and `units_in_reach` |

- **Subclasses fill in, the base doesn't ask what it is.** `Interactable.is_built()` is true and `Building` answers with `construction_complete`; this replaces the flag `Cart`, `GroundPile` and `ResourceSpawn` set on themselves.
- **Callers ask, they don't check types** (decided 2026-12-28). `Interactable` has a default answer and the subclasses override it:

| Method | Asked by | Default | Overridden by |
|---|---|---|---|
| `unit_interaction(unit, times)`, true to go on | `InteractCommand.interact` | does nothing, done | `ResourceSpawn` gathers, `ResourceBuilding` takes the load and hands out its tool, `Cart` is taken up |
| `interactions_left(unit)` | `InteractCommand.next_think` | 1 | `ResourceSpawn`: until the load is full |
| `info()` | `SelectInfoContainer.display_info` | the type's title | `ResourceSpawn` adds what it holds, `StockHolder` its stock, `GroundPile` leaves out the capacity, `Building` adds progress, priority and jobs |
| `units_for_order(units)` | `RTSOrder.set_target_interactable` | all of them | `Cart`: its puller, or the nearest that may pull it |

- **Names say what they cover** (decided 2026-12-28). Members that cover every `Interactable` don't say "building". Names only for real buildings keep it: `Map.buildings`, `building_placed`, `building_constructed`, `building_remove_last`, `start_building_placement`. So does the `BUILDING` collision layer (`CollisionLayer`, `world/collision_layer.gd`: a number and a mask per layer).
- **`StockHolder`, not `Depot`** (decided 2026-12-28). "Depot" sounds like a storage building, but the class also covers mines, sites, carts and piles.
- **`Logistics` says `holder`, not `building`** (decided 2026-12-28), for its parameters and variables, typed `StockHolder`. The loop variables in `nearest_source` and `nearest_room` stay untyped ([Risks](#risks)). `Hauler.building` and `Job.workplace` keep their names, since workers belong to real buildings.
- **Tools aren't on `Interactable`** (decided 2026-12-28): `item_data` and `get_item_type` are on `ResourceSpawn` (the tool it needs) and `ResourceBuilding` (the tool it hands out), the only two that use them.
- **`assign_worker` stays in one place,** on `Interactable`, using `work_job`, `has_slot_for` and `make_room`, which offer nothing by default. `Building` and `ResourceSpawn` override those three; `Cart` overrides `assign_worker` itself, as now.
- **Hooks keep the order.** The `type` setter calls `_type_changed()`, where `StockHolder` takes the type's priority and applies the type (`_apply_type`: a `Building` makes its jobs first, and a site takes its cost instead of the type's storage). `remove()` and `_exit_tree` call `_leave()`, where a `StockHolder` leaves its faction's lists: before `removed` is emitted, so no worker freed by it takes its load back there.
- **`_update_lists()`** puts a `StockHolder` on its faction's board or takes it off, on entering the map, leaving it, or a new `faction`; `Building` extends it with the workforce, first. The `priority` setter calls `_priority_changed()`, where `Building` re-sorts the workforce before the board is updated. `StockHolder` calls `_wake_workers()`, which only does something on a `Building`.
- **`ResourceSpawn` isn't a `StockHolder`:** it has its own `resource`, no faction and nothing on the board.
- **A cancelled site stays a `Building`** that gives everything it holds, as now.
- **`BuildingType` isn't split.** It's shared per type, so fields a pile or cart leaves at their defaults cost nothing.

### Who takes what

| Takes | Where |
|---|---|
| `Interactable` | `Map.interactable_grid` and every loop over it, `NavGrid` obstructions, `PathFinder._reach`, `InteractCommand`, `Unit.is_at`, RTS click-select and right-click orders, third-person `E` / `F`, `SignalBus.interactable_selected`, the selection panel |
| `StockHolder` | `Logistics`, `Hauler`'s source and destination, `HaulCommand`, `DropOffCommand`, where a `WaitAtCommand` comes from (it may be a cart) |
| `Building` | `Workforce`, `Job.workplace` and `home()`, `Hauler.building`, where a `WaitAtCommand` waits, `BuildCommand`, `RTSBuild`, `Map.buildings`, the other building signals |

### Build order

Two refactors, each keeping behavior the same and on its own:

1. *(built 2026-12-27, revised 2026-12-28)* **`Interactable`,** with `ResourceSpawn` moved onto it. The revision: tools off it, its members renamed, and methods to override in place of type checks.
2. *(built 2026-12-27 as `Depot`, revised 2026-12-29)* **`StockHolder`,** with `Cart` and `GroundPile` moved onto it. The revision: `Depot` (`world/depot.gd`) renamed, in `benchmarks/` too, and `building` renamed `holder` in `Logistics`.

**Done when:** both are in, with their revisions; `building.gd` has no code only a cart, pile or spawn uses; the tests below pass with only their types changed; and the measured costs are unchanged.

## Risks

- **Typed loops and variables.** `for building: Building in _found` fails at runtime, not when the script loads, once the grid returns something that isn't a `Building`. Every loop over `Map.interactable_grid` and `NavGrid._obstructions` was retyped in step 1, in `benchmarks/` too, and so were the handlers connected to `removed`, which take an `Interactable`. A typed array's `has()` is the same: `Map.buildings.has()` prints an engine error for anything that isn't a `Building`, so check the class first.
- **A typed loop checks every item's class,** walking up its parents, so each class added to the chain makes it slower: with `StockHolder` in it, finding the nearest of 30 stone sources went from 5.66 to 6.29 µs. `Logistics.nearest_source` and `nearest_room` loop untyped since step 2.
- **Order inside `remove()`, `_enter_tree` and `_exit_tree`.** A building leaves the board before its workers are freed, so none takes its load back there. Splitting these across `super` calls must keep that order.
- **Calls on the hot path.** Two extra function calls on a stock change cost ~0.5 µs in scope 7 ([Logistics](logistics.md#performance-considerations)). So `_post` stays one function on `StockHolder`, and `Building.need_of` replaces the base's instead of calling it.
- **Property setters can't be overridden.** `type`, `faction` and `priority` do work in their setters that belongs to different classes. Each setter calls a method the subclasses extend.
- **The stone deposit's highlight** was also its `preview_mesh`, so `Building._ready` gave it the preview's overlay and transparency. A spawn has no preview, so `stone_pile_demo.tscn` sets both on the highlight itself; a selected deposit looks the same (step 1).
- **Scenes:** `stone_pile_demo.tscn` lost `preview_mesh` in step 1; `cart.tscn` and `ground_pile.tscn` lost it in step 2, with their preview node. A scene that still sets an export's old name loads with it empty, so the 2026-12-28 renames (`interaction_area`, `interaction_area_shape`) changed all five scenes that set them.

## Open questions

- [ ] Is `building.gd` still too big after step 2's revision (310 lines on 2026-12-28)? An idea, not decided: job slots and construction could each move into a `RefCounted` helper, as stock did with `Stockpile`. A site shouldn't be a subclass, since it becomes a building in place.

## Performance considerations

- Nothing new runs per tick or per unit, and nothing gets a new node.
- **Measured before and after each step,** alternating: `--haul-costs`, `--test-funnel` and `crowd500`.
- **Tests:** `--test-haul`, `--test-storage`, `--test-outputs`, `--test-loads`, `--test-build`, `--test-build-menu`, `--test-autosort`, `--test-castes`, `--test-work`, `--test-control`, `--test-interact`, `--test-select`, `--test-links`, `--test-spots`, `--test-clearance`, `--test-cross`, `--test-carve` and `--test-cart`. `--test-haul` with `--verbose` checks for leaks.
- By eye in `map_0`: select a deposit, the cart, a pile and a mine; place, cancel and finish a mine.
- **Step 1 (2026-12-27): costs unchanged,** before → after:

| Measured | Before | After |
|---|---|---|
| The nearest of 30 stone sources (median of 8 runs) | 4.89 µs | 4.92 µs |
| A stock change posted on the board (median of 8 runs) | 1.76 µs | 1.78 µs |
| A gatherer's leg started and ended, with work spots (median of 5 runs) | 11.9 µs | 11.8 µs |
| `--test-funnel`, Full, stone per game s (2 runs) | 331.3, 331.8 | 331.3, 330.3 |
| `crowd500`, average / p99 frame (mean of 5 runs) | 2.43 / 6.99 ms | 2.45 / 6.98 ms |

- One `crowd500` run after the change had a single 17.1 ms frame; the worst in the other four was 10.8 ms (10.5 ms before).
- Every test above gives the same results as before the change, and nothing leaks.
- **Step 2 (2026-12-27): frame times and work rates unchanged; a call on the board costs up to 0.15 µs more,** because it's found one class further up. Before → after:

| Measured | Before | After |
|---|---|---|
| The nearest of 30 stone sources (median of 8 runs) | 5.64 µs | 5.23 µs |
| A stock change posted on the board (median of 8 runs) | 1.94 µs | 2.03 µs |
| A stock change at a storage (median of 8 runs) | 3.36 µs | 3.50 µs |
| A reservation made or given back (median of 8 runs) | 1.20 µs | 1.26 µs |
| A gatherer's leg started and ended, with work spots (median of 5 runs) | 13.0 µs | 13.3 µs |
| `--test-funnel`, Full, stone per game s (2 runs) | 331.3, 329.8 | 330.8, 331.8 |
| `crowd500`, average / p99 frame (mean of 5 runs) | 2.38 / 6.75 ms | 2.39 / 6.81 ms |

- The leg, funnel and `crowd500` runs were made before the board's loops were untyped; the hauling tests were run again after it.
- The tests give the same results as before step 2, and nothing leaks. One failure showed now and then with and without the change: in `--test-outputs`, a storage removed under 40 haulers on coarse trips sometimes left 10 stone less than before. **Fixed 2026-12-28:** the stone was really lost. A removed storage is only freed at the end of the tick, and until then `Hauler._open` still took it for open, so a load due there on that tick went into it ([Logistics](logistics.md#performance-considerations)).
- `map_0` was checked with a script on both versions: the panel's text for a deposit, the cart, a pile, a mine and a storage is the same, and so are placing, cancelling and finishing a mine. It selected them from code, not by a left-click.
- **Step 1's revision (2026-12-28): costs unchanged,** before → after:

| Measured | Before | After |
|---|---|---|
| The nearest of 30 stone sources (median of 8 runs) | 5.22 µs | 5.28 µs |
| A stock change posted on the board (median of 8 runs) | 2.05 µs | 2.03 µs |
| A stock change at a storage (median of 8 runs) | 3.45 µs | 3.46 µs |
| A reservation made or given back (median of 8 runs) | 1.25 µs | 1.26 µs |
| A gatherer's leg started and ended, with work spots (median of 5 runs; single runs 12.6–14.0) | 12.9 µs | 13.3 µs |
| `--test-funnel`, Full, stone per game s (2 runs) | 332.8, 333.8 | 332.8, 333.3 |
| `crowd500`, average / p99 frame (mean of 3 runs) | 2.38 / 6.71 ms | 2.40 / 6.69 ms |
| `crowd500`, scheduler time per step (mean of 3 runs) | 0.798 ms | 0.799 ms |

- Every test above gives the same results as before the revision, the failure now and then in `--test-outputs` (fixed later that day, above) included, and nothing leaks. The `map_0` script gives the same text on both versions.
- **Step 2's revision (2026-12-29): costs unchanged,** before → after:

| Measured | Before | After |
|---|---|---|
| The nearest of 30 stone sources (median of 4 runs; single runs 4.52–4.73) | 4.59 µs | 4.70 µs |
| A stock change posted on the board (median of 4 runs) | 1.72 µs | 1.71 µs |
| A stock change at a storage (median of 4 runs) | 2.97 µs | 2.95 µs |
| A reservation made or given back (median of 4 runs) | 1.08 µs | 1.11 µs |
| `--test-funnel`, Full, stone per game s (1 run) | 333.3 | 330.3 |
| `crowd500`, average / p99 frame (mean of 2 runs) | 2.42 / 6.69 ms | 2.40 / 6.73 ms |
| `crowd500`, scheduler time per step (mean of 2 runs) | 0.793 ms | 0.808 ms |

- Every test above gives the same results as before the revision, and nothing leaks. `--test-build-menu` varies from run to run on both versions: its last mine sometimes can't be placed (3 of 20 runs before, 7 of 20 after), and Jolt often prints `ref_count <= 0` (18 and 15 of 20).

## Implementation notes

- New `class_name`s need `--headless --import` before a headless run.
- `AREA_BOUND` and the other reach constants are on `Interactable`.
- The selection panel (`SelectInfoContainer`) shows `Interactable.info()`, asked every frame while something is selected.
- `GUI` deselects an `Interactable` when it emits `removed`, and the panel closes if that's the one it shows. **Fixed 2026-12-28:** a removed one stayed in the selection, so every deselect after it failed.
- This doc is the reference for the classes; [Logistics](logistics.md), [Workforce](workforce.md), [NavGrid](nav-grid.md), [Pathing](pathing.md), [Spatial grid](spatial-grid.md) and [Buildings & Construction](../gameplay/buildings-and-construction.md) name them.

## Related

- [Logistics](logistics.md): the board, the cart and ground piles
- [Workforce](workforce.md): job slots
- [Buildings & Construction](../gameplay/buildings-and-construction.md)
- [Performance](performance.md#the-rules)
