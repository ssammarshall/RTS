# Regions

**Status:** Idea (borders, loaded and simulated regions, and notable units decided 2026-12-28)
**Roadmap phase:** 11 ([next roadmap](../ROADMAP-NEXT.md#phase-11-world-foundation))

## Summary

The world is split into **regions** that are separate but feel seamless. Only the region the player is in, and any neighbor they're close to, has its units in the world. Every other region carries on as totals and rates, so the world can be bigger than one map.

## Design

### Regions and borders (decided 2026-12-28)

- **Regions and named territories are the same thing.** The docs use "region" everywhere. How a settlement claims land in one is in [Settlements & Territory](settlements-and-territory.md#territory).
- **Zoomed out, the player sees the whole map** and picks a region to enter.
- **Up close, borders are obvious** and can be crossed without a break.

### Loaded and simulated (decided 2026-12-28)

- **Loaded:** the region the player is in, plus any neighbor they're close to. Each unit in it is Full, Reduced or Dormant, as today ([detail levels](../technical/performance.md#simulation-detail-levels)).
- **Simulated:** every other region. This is a fourth level, but it applies to a whole region instead of a unit. A simulated region has no unit nodes, only group totals and its notable units.
- **Its output is worked out from rates and time away,** and recalculated on events such as a raid, a full storage or a depleted pit (pits are infinite until [Phase 17](../ROADMAP-NEXT.md#phase-17-pits-corruption-and-tech)).
- **AI factions use the same system.**
- **Control and respect are tracked per region** ([Control & Respect](control-and-respect.md)).

### Notable and plain units (decided 2026-12-28)

- **Notable units stay individuals everywhere:** chieftains, captains and famous warriors.
- **Plain units become totals,** and are regenerated when their region loads. They may have no stored name or traits ([Unit Identity](unit-identity.md#who-has-identity-decided-2026-12-22)).
- **Famous warriors can die off screen.** The player is notified about their own, and learns about a rival's only through intel.

## Open questions

- [ ] Exactly what counts as notable? For example, whether a plain unit the player has renamed does.
- [ ] What does a total store?
- [ ] How do groups (units, carts, armies) travel between regions?
- [ ] How do off-screen fights resolve?
- [ ] Is the [3,000-unit target](../technical/performance.md#targets) per loaded area or for the whole map?

## Performance considerations

- **A simulated region has no per-unit or per-frame work.** Its output is calculated when something reads it or an event changes its rates, never polled.
- **Loading a region creates many units at once,** so it's spread over frames through the spawn queue and the pool ([Units](../technical/units.md)).
- **The cost of having neighbors loaded near a border isn't known yet.** Phase 11's border test measures it before anything here is built.
- Whole-map totals and notable units are data without nodes ([rule 6](../technical/performance.md#the-rules)).

## Implementation notes

- **The code assumes one map:** `Map.current`, one `NavGrid`, one heightmap. A navigation map build already takes ~0.8 s on a worker thread, and grows faster than the number of tiles ([performance](../technical/performance.md#navigation-at-scale)).
- **Simulated isn't a new `Unit.Detail` value** (`units/unit.gd`), since it belongs to the region.
- **Unloading a region can't just release its units.** `Units.release()` clears a unit's identity and job and drops its load as a ground pile, and unregistering takes it out of `Faction.population`. Totals and notable units' records have to be saved first, and still count for their faction.
- **The whole-map view is new:** the RTS camera stops at 55 m (`camera_zoom_max` in `camera/modules/rts_camera.gd`), and units fade out at 200 m.
- In [NavGrid](../technical/nav-grid.md), "region" means a navmesh tile's `NavigationRegion3D`, which is something else.

## Related

- [Settlements & Territory](settlements-and-territory.md)
- [Unit Identity](unit-identity.md)
- [Match Rules](match-rules.md)
- [Control & Respect](control-and-respect.md)
- [Camera & Control Modes](camera-and-control.md)
- [Orc Pits](orc-pits.md)
- [Performance](../technical/performance.md)
- [Units autoload](../technical/units.md)
