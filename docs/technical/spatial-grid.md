# Spatial grid

**Status:** Done for Phase 2 (units and buildings are in it; placement, picking, resource linking and separation use it)
**Roadmap phase:** 2

## Summary

A uniform grid on the ground plane that answers "what's near here" without looping over every entity or using one `Area3D` per entity ([rule 5](performance.md#the-rules)). There are two: `Units.grid` for units and `Map.interactable_grid` for everything units walk up to and use (buildings, resource spawns, carts and ground piles).

## Design

### SpatialGrid

- `insert(item, pos, radius = 0) -> handle`, `move(handle, pos)`, `set_radius(handle, radius)`, `remove(handle)`. Handles are reused after `remove`, and positions are 2D (`x`, `z`). The radius is only for separation.
- `move` stores the new position every time but **re-files the item only when it enters another cell** (2.6–5% of moves for a unit walking at 10 m/s with 8 m cells).
- `query_circle(center, radius, out)` / `query_rect(rect, out)`: replace `out`'s contents with the items inside. They test the stored positions, not the items, so a query never touches a node.
- `separation(handle, gap) -> Vector2`: the push away from the other items closer than their two radii plus `gap`, each weighted from 1 on top of it to 0 at that distance. Each item is first tested against the widest distance any pair could have (the item's radius plus `gap` plus the largest radius inserted), so most neighbours cost one distance check, as with one distance for all. Built for [separation](units.md#separation): it returns a sum instead of a list, so it allocates nothing and never touches a node.
- Cells live in a Dictionary of handle arrays keyed by `(x << 32) + z`, so the grid needs no map bounds; empty cells are erased. A Dictionary lookup measured the same as a flat array (0.12 against 0.11 µs).
- An item knows its handle (`Unit.grid_handle`, `Interactable.grid_handle`); the grid keeps each handle's position, radius, cell and slot in packed arrays, so removing is a swap with the last item in its cell.

### Units.grid (8 m cells)

- Every registered unit, with its type's radius: inserted on register, removed on unregister, its radius updated when its type changes (`Units.retyped`), moved in the [act loop](units.md#act-loop) after each unit acts, and after each Dormant jump (`Units.moved`). A Dormant unit's grid position is where it last jumped.
- **"Can't build on units"** (`Building.units_in_reach`): units around the building's area, each checked with its reach against the area box where the building is now; 7 µs per check.
- **Click and hover select** (`Units.pick`): units near the part of the mouse ray less than 2.5 m above the terrain, then the one whose capsule the ray passes through nearest the camera; 7 µs per pick.
- **Separation** (`Units` act loop): each acting unit's push away from the units closer than their two radii plus 0.2 m (1.2 m for two capsules), every 2 ticks ([Units](units.md#separation)).
- Planned: combat targeting.

### Map.interactable_grid (32 m cells)

- Every `Interactable` ([Building Classes](building-classes.md)) under the map: placed buildings, resource spawns, carts and ground piles. Each registers itself on `_enter_tree` if `Map.current` is one of its ancestors and unregisters on `_exit_tree`. Placement previews hang off the scene root, so they're never in it; a placed building registers when it's re-parented under the map.
- **A pulled cart** is the only one that moves: it updates its own position each physics tick (`Cart`, [Logistics](logistics.md#the-cart)).
- `Interactable.interactables_near(radius)` queries it (a preview queries `Map.current` without being in it).
- **Resource linking** uses it instead of the old `NearbyResourcesArea`: a `ResourceBuilding` links the spawns of its resource within 50 m (`RESOURCE_RANGE`, centre to centre) when it registers, and a `ResourceSpawn` links itself to the resource buildings in range when it registers. Links break on depletion and when either side leaves the tree. The placement preview's colour calls `spawns_in_range()` every frame (8.5 µs).
- **Ground piles:** a dropped load joins the nearest of its faction's piles within 3 m (`GroundPile.drop`, [Logistics](logistics.md#ground-piles)).

## Open questions

- [x] Cell size for units: **8 m**, cheapest or tied at every query radius measured and for moves (decided 2026-09-30). Recheck with the battle stress test (Phase 7): in a much denser crowd, a small query at 8 m scans more units per cell.

## Performance considerations

Grid test (Phase 2 scope 2, editor debug build; moves synthetic at 10 m/s, queries around the ~1,040 on-screen units of a 3,000-unit crowd):

| Cells | Move, 60 / 30 ticks | Query r 1.5 m | r 5 m | r 20 m | r 50 m |
|---|---|---|---|---|---|
| 2 m | 0.49 / 0.55 µs | 2.24 µs | 9.0 µs | 83 µs | 439 µs |
| 4 m | 0.42 / 0.48 µs | 1.62 µs | 4.4 µs | 29 µs | 120 µs |
| **8 m** | **0.40 / 0.42 µs** | **1.49 µs** | **3.0 µs** | **13 µs** | **41 µs** |

- In the act loop the update costs ~0.9 µs per acting unit (reading `global_position` plus the move), ~1 ms per step at 3,000 units with the crowd camera. The Phase 2 movers will know each unit's new position without reading the node.
- Insert ~1 µs, remove ~0.5 µs.
- `separation` at 1.2 m: ~2.6 µs per call in the act loop with the crowd camera (1.40 ms per step for 1,053 acting units, each every 2 ticks). Most of it is iterating the units in the 1–4 cells it touches. With each pair's radii (Phase 2 scope 10) it costs 6–7% more: 0.69 → 0.74 ms per step for `crowd500`'s 521 acting units.

## Implementation notes

- `world/spatial_grid.gd` (`SpatialGrid`, RefCounted)
- `autoload/units.gd` (`grid`, `moved`, `retyped`), `units/unit.gd` (`grid_handle`)
- `world/maps/map.gd` (`current`, `interactable_grid`), `world/interactable.gd` (`grid_handle`, `interactables_near`), `world/buildings/building.gd` (`units_in_reach`), `world/buildings/resource/buildings/resource_building.gd` and `world/buildings/resource/spawns/resource_spawn.gd` (linking), `world/buildings/ground_pile/ground_pile.gd` (`drop`)
- `user/modules/rts_modules/rts_build.gd` and `rts_select.gd` (placement and selection queries)
- Harness: `--test-grid` (`benchmarks/grid_test.gd`), `--test-links` (`benchmarks/links_test.gd`), `--test-select` (`benchmarks/select_test.gd`)

## Related

- [Units](units.md)
- [Pathing](pathing.md)
- [Performance](performance.md#spatial-partition)
