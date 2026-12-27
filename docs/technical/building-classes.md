# Building Classes

**Status:** Designed (2026-12-27, not built yet; today everything below extends `Building`)
**Roadmap phase:** 5 (after the pulled cart, before scope 8)

## Summary

`Building` is split into three classes in one chain, so carts, ground piles and resource spawns stop carrying construction, job slots and placement they never use. Nothing the player sees changes.

## Why

- `world/buildings/building.gd` (680 lines) holds four things: reach and work spots, stock and hauling, job slots, and construction. `Cart`, `GroundPile` and `ResourceSpawn` extend it and set `construction_complete = true` to skip the parts that don't apply.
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
| **`Interactable`** (`world/interactable.gd`) | `type`, `item_data`, the collision shape, area and selection; its place in `Map.building_grid`; the navmesh obstruction, if units collide with it; reach (`in_reach`, `area_distance`, `reach_along`) and its cache; work spots; `moving` (from the pulled cart) and `moved()`; `buildings_near`; `remove()` and `removed`; `unit_interaction`, `interaction_name`, `assign_worker` |
| **`Depot`** (`world/depot.gd`) | `stock`, `faction`, `priority`, `gives`, `storage`; stock reserved and on its way; everything posted on the board (`_post`, `_check_room`, `_update_board`); `spare_of`, `need_of`, `room`, `reserve`, `expect`, `pick_up`, `deliver`, `take`, `takes_back`; haulers waiting for its outputs; `removed_when_empty` |
| **`Building`** (`world/buildings/building.gd`) | the site (cost, delivery into it, builders, progress, `cancel`, `complete_construction`); job slots, workers and the workforce; the placement preview and `units_in_reach` |

- **Subclasses fill in, the base doesn't ask what it is.** `Interactable.is_built()` is true and `Building` answers with `construction_complete`; this replaces the flag `Cart`, `GroundPile` and `ResourceSpawn` set on themselves.
- **`assign_worker` stays in one place,** on `Interactable`, using `work_job`, `has_slot_for` and `make_room`, which offer nothing by default. `Building` and `ResourceSpawn` override those three; `Cart` overrides `assign_worker` itself, as now.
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

1. **`Interactable`,** with `ResourceSpawn` moved onto it. `Cart` and `GroundPile` are still `Building`s.
2. **`Depot`,** with `Cart` and `GroundPile` moved onto it.

**Done when:** both are in; `building.gd` has no code only a cart, pile or spawn uses; the tests below pass with only their types changed; and the measured costs are unchanged.

## Risks

- **Typed loops and variables.** `for building: Building in _found` fails at runtime, not when the script loads, once the grid returns something that isn't a `Building`. Every loop over `Map.building_grid` and `NavGrid._obstructions` is retyped in step 1, in `benchmarks/` too (19 of its scripts name `Building`).
- **Order inside `remove()`, `_enter_tree` and `_exit_tree`.** A building leaves the board before its workers are freed, so none takes its load back there. Splitting these across `super` calls must keep that order.
- **Calls on the hot path.** Two extra function calls on a stock change cost ~0.5 µs in scope 7 ([Logistics](logistics.md#performance-considerations)). So `_post` stays one function on `Depot`, and `Building.need_of` replaces the base's instead of calling it.
- **Property setters can't be overridden.** `type`, `faction` and `priority` do work in their setters that belongs to different classes. Each setter calls a method the subclasses extend.
- **The stone deposit's highlight** is also its `preview_mesh`, so `Building._ready` gives it the preview's overlay and transparency. Once a spawn has no preview, its scene has to set them itself or selecting a deposit looks different.
- **Scenes:** `cart.tscn`, `ground_pile.tscn` and `stone_pile_demo.tscn` lose `preview_mesh`; the first two also lose their preview node.

## Open questions

None.

## Performance considerations

- Nothing new runs per tick or per unit, and nothing gets a new node.
- **Measured before and after each step,** alternating: `--haul-costs`, `--test-funnel` and `crowd500`.
- **Tests:** `--test-haul`, `--test-storage`, `--test-outputs`, `--test-loads`, `--test-build`, `--test-build-menu`, `--test-autosort`, `--test-castes`, `--test-work`, `--test-control`, `--test-interact`, `--test-select`, `--test-links`, `--test-spots`, `--test-clearance`, `--test-cross`, `--test-carve`, and the pulled cart's own test. `--test-haul` with `--verbose` checks for leaks.
- By eye in `map_0`: select a deposit, the cart, a pile and a mine; place, cancel and finish a mine.

## Implementation notes

- New `class_name`s need `--headless --import` before a headless run.
- `Building.AREA_BOUND` and the other reach constants move to `Interactable`.
- The selection panel shows stock for a `Depot`, and progress, priority and jobs for a `Building`.
- When it's built, this doc becomes the reference for the classes, and [Logistics](logistics.md), [Workforce](workforce.md), [NavGrid](nav-grid.md), [Pathing](pathing.md), [Spatial grid](spatial-grid.md) and [Buildings & Construction](../gameplay/buildings-and-construction.md) name the new ones.

## Related

- [Logistics](logistics.md): the board, the cart and ground piles
- [Workforce](workforce.md): job slots
- [Buildings & Construction](../gameplay/buildings-and-construction.md)
- [Performance](performance.md#the-rules)
