# Building Classes

**Status:** In progress (step 1, `Interactable` with `ResourceSpawn` on it, built 2026-12-27; step 2, `Depot`, is next, so `Cart` and `GroundPile` still extend `Building`)
**Roadmap phase:** 5 (after the pulled cart, before scope 8)

## Summary

`Building` is split into three classes in one chain, so carts, ground piles and resource spawns stop carrying construction, job slots and placement they never use. Nothing the player sees changes.

## Why

- `world/buildings/building.gd` (680 lines before step 1) held four things: reach and work spots, stock and hauling, job slots, and construction. `Cart`, `GroundPile` and `ResourceSpawn` extended it and set `construction_complete = true` to skip the parts that don't apply (`Cart` and `GroundPile` still do).
- Scopes 8–11 add to buildings (the lumber camp, mine placement, the building menu, self-assigning). The split gets bigger the longer it waits.
- **Trees aren't the reason:** thousands of them can't each be a node whatever they extend ([Buildings & Construction](../gameplay/buildings-and-construction.md#performance-considerations)). Scope 8 still measures how they're stored.

## Design

```
Interactable (StaticBody3D)      something units walk up to and use
├── ResourceSpawn                what it holds, and its Gatherer job
└── Depot                        holds stock and is on its faction's board
    ├── Cart
    ├── GroundPile
    └── Building                 built, staffed and placed
        └── ResourceBuilding
```

| Class | Holds |
|---|---|
| **`Interactable`** (`world/interactable.gd`) | `type`, `item_data`, the mesh, collision shape, area and selection; its place in `Map.building_grid`; the navmesh obstruction, if units collide with it; reach (`in_reach`, `area_distance`, `reach_along`) and its cache; work spots; `moving` (from the pulled cart) and `moved()`; `buildings_near`; `remove()` and `removed`; `unit_interaction`, `interaction_name`, `assign_worker` |
| **`Depot`** (`world/depot.gd`) | `stock`, `faction`, `priority`, `gives`, `storage`; stock reserved and on its way; everything posted on the board (`_post`, `_check_room`, `_update_board`); `spare_of`, `need_of`, `room`, `reserve`, `expect`, `pick_up`, `deliver`, `take`, `takes_back`; haulers waiting for its outputs; `removed_when_empty` |
| **`Building`** (`world/buildings/building.gd`) | the site (cost, delivery into it, builders, progress, `cancel`, `complete_construction`); job slots, workers and the workforce; the placement preview and `units_in_reach` |

- **Subclasses fill in, the base doesn't ask what it is.** `Interactable.is_built()` is true and `Building` answers with `construction_complete`; this replaces the flag `Cart`, `GroundPile` and `ResourceSpawn` set on themselves (the first two until step 2).
- **`assign_worker` stays in one place,** on `Interactable`, using `work_job`, `has_slot_for` and `make_room`, which offer nothing by default. `Building` and `ResourceSpawn` override those three; `Cart` overrides `assign_worker` itself, as now.
- **Two hooks keep the order.** The `type` setter calls `_type_changed()`, where `Building` takes the type's priority and applies the type. `remove()` and `_exit_tree` call `_leave()`, where `Building` leaves the workforce and the board: before `removed` is emitted, so no worker freed by it takes its load back there.
- **`ResourceSpawn` isn't a `Depot`:** it has its own `resource`, no faction and nothing on the board.
- **A cancelled site stays a `Building`** that gives everything it holds, as now.
- **`BuildingType` isn't split.** It's shared per type, so fields a pile or cart leaves at their defaults cost nothing.

### Who takes what

| Takes | Where |
|---|---|
| `Interactable` | `Map.building_grid` and every loop over it, `NavGrid` obstructions, `PathFinder._reach`, `InteractCommand`, `Unit.is_at`, RTS click-select and right-click orders, third-person `E` / `F`, `SignalBus.building_selected`, the selection panel |
| `Depot` | `Logistics`, `Hauler`'s source and destination, `HaulCommand`, `DropOffCommand` |
| `Building` | `Workforce`, `Job.workplace` and `home()`, `Hauler.building`, `WaitAtCommand`, `BuildCommand`, `RTSBuild`, `Map.buildings`, the other building signals |

### Build order

Two refactors, each keeping behavior the same and committed on its own:

1. *(built 2026-12-27)* **`Interactable`,** with `ResourceSpawn` moved onto it. `Cart` and `GroundPile` are still `Building`s. In the tables above, what's listed for `Depot` is on `Building` until step 2.
2. **`Depot`,** with `Cart` and `GroundPile` moved onto it.

**Done when:** both are in; `building.gd` has no code only a cart, pile or spawn uses; the tests below pass with only their types changed; and the measured costs are unchanged.

## Risks

- **Typed loops and variables.** `for building: Building in _found` fails at runtime, not when the script loads, once the grid returns something that isn't a `Building`. Every loop over `Map.building_grid` and `NavGrid._obstructions` was retyped in step 1, in `benchmarks/` too, and so were the handlers connected to `removed`, which take an `Interactable`. A typed array's `has()` is the same: `Map.buildings.has()` prints an engine error for anything that isn't a `Building`, so check the class first.
- **Order inside `remove()`, `_enter_tree` and `_exit_tree`.** A building leaves the board before its workers are freed, so none takes its load back there. Splitting these across `super` calls must keep that order.
- **Calls on the hot path.** Two extra function calls on a stock change cost ~0.5 µs in scope 7 ([Logistics](logistics.md#performance-considerations)). So `_post` stays one function on `Depot`, and `Building.need_of` replaces the base's instead of calling it.
- **Property setters can't be overridden.** `type`, `faction` and `priority` do work in their setters that belongs to different classes. Each setter calls a method the subclasses extend.
- **The stone deposit's highlight** was also its `preview_mesh`, so `Building._ready` gave it the preview's overlay and transparency. A spawn has no preview, so `stone_pile_demo.tscn` sets both on the highlight itself; a selected deposit looks the same (step 1).
- **Scenes:** `stone_pile_demo.tscn` lost `preview_mesh` in step 1; `cart.tscn` and `ground_pile.tscn` lose it in step 2, with their preview node.

## Open questions

None.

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

## Implementation notes

- New `class_name`s need `--headless --import` before a headless run.
- `AREA_BOUND` and the other reach constants are on `Interactable`.
- The selection panel (`SelectInfoContainer`) shows any `Interactable`'s title, a spawn's resource, and stock, progress, priority and jobs for a `Building` (stock for a `Depot` in step 2).
- When it's built, this doc becomes the reference for the classes, and [Logistics](logistics.md), [Workforce](workforce.md), [NavGrid](nav-grid.md), [Pathing](pathing.md), [Spatial grid](spatial-grid.md) and [Buildings & Construction](../gameplay/buildings-and-construction.md) name the new ones.

## Related

- [Logistics](logistics.md): the board, the cart and ground piles
- [Workforce](workforce.md): job slots
- [Buildings & Construction](../gameplay/buildings-and-construction.md)
- [Performance](performance.md#the-rules)
