# Unit Types

**Status:** In progress (types and factions are data since Phase 2 scope 10, 2026-10-02; control tiers dropped 2026-10-09; the third-person controller that reads a type's actions comes in Phase 3)
**Roadmap phase:** 2

## Summary

**Every unit in the player's faction is playable**: the player can take any of them over in third person. What varies is *what you can do* once you're in control: each type has its own actions. A slave or an animal has a few specific ones, a warrior or a chieftain others.

All units share one base, so selection, groups, jobs and commands work the same for everyone.

## Design

### Actions

- **No control tiers** (decided 2026-10-09, replacing Full / Limited): every unit is a generic unit, and **each type has its own actions**. Slaves and livestock will have specific, limited actions, just as every other type will have actions of its own. They're worked out when the types, their stats and their identities are designed.
- **Moving and interacting are basic: every unit can do them** (decided 2026-10-02). A type's actions only cover what goes beyond them: today self-assigning to jobs, fighting, giving orders and abilities.
- **No unit jumps** (decided 2026-10-02).
- Only units of **your own faction** can be taken over.
- A unit's **[caste](castes.md)** (leader, warrior, skilled, slave/weakling) decides what work it does.
- Every unit is selectable, groupable and orderable in RTS mode.
- Warriors and leaders can have [individual identity](warrior-identity.md) (traits, notoriety, status).
- A unit's type can change at runtime (e.g. an enemy warrior enslaved through [conquest](faction-conquest.md) becomes a slave of your faction), and its actions with it.

### Livestock / animals

- Owned animals count as units of your faction: selectable, orderable, and controllable with their type's actions.

### Faction variants

- Each [faction and subfaction](../lore/factions.md) has its own roster built from the same building blocks.

## Open questions

- [ ] Full list of ranks (chieftain, lord, commander, warrior…) and how their abilities differ.
- [ ] Each type's actions, worked out as the types are designed (slaves, livestock, warriors, leaders…). Can a slave gather in third person? Can an animal be ridden?
- [ ] What are livestock for: food, labor, war beasts, mounts?
- [ ] Can a slave be promoted, or freed and become a warrior?
- [ ] How do rosters differ between orc and human factions?

## Implementation notes

- **Build it with components, not a class split.** Keep a single `Unit` base. The third-person *controller* (`ThirdPersonController`, on the `User`) **drives only the unit the player has taken over**, and nothing is added to the other units. What it allows comes from the unit's type's actions. It's built in Phase 3 (moved from Phase 2, 2026-09-30); the controlled unit drives the pooled body Phase 2 gives every Full unit, in direct mode (decided 2026-10-09).
- **Unit types are data** (built in Phase 2 scope 10, 2026-10-02; Type Object / Flyweight, [performance rule 7](../technical/performance.md#the-rules)). A `UnitType` (`units/unit_type.gd`, a Resource; the types are `.tres` files in `units/types/`) holds:
  - its look: `title`, `portrait`, `mesh` (centred on the unit, which stands half its height above the ground; one surface, with LODs) and `material`, shared by every unit of the type. The capsule types share `units/meshes/capsule.tres`, body and nose in one surface (Phase 2 scope 11)
  - its stats: `speed`, `turn_speed`, `radius`, `height`, `reach`, `carry_limit`, and `run_speed` / `crouch_speed` for the third-person controller (defaults 14 and 3 m/s; `run_speed` was 8, below `speed`, until Phase 3 scope 8)
  - `caste`: a [`Caste`](castes.md#implementation-notes) whose `jobs` are the job scripts its units may take (`UnitType.allows_job()`, which `Building.assign_worker` checks). Replaced `allowed_jobs` in Phase 5 scope 2 (2026-10-13)
  - `actions`: flags for what goes beyond moving and interacting (self-assign jobs, fight, give orders, abilities). Nothing reads them until Phase 3. There's no control tier: `control_tier` (Full / Limited) was removed in Phase 3 scope 3 (tiers dropped 2026-10-09, removed 2026-10-11).
  - `lowest_detail`: the lowest simulation detail level its units drop to
- **A new type is a `.tres` only.** `benchmarks/types/big_capsule.tres` (local) is the test: a bigger, slower capsule with no jobs (a warrior since Phase 5 scope 2) and a lowest level of Reduced.
- **The faction is on the unit, not the type** (decided 2026-09-30): a type can be shared between factions. `Faction` (`factions/faction.gd`) holds `title`, `parent`, `color` and `roster` as data, plus two running counts: `stock` (its buildings' stockpiles, Phase 5 scope 1) and `population` (its registered units per caste, scope 2).
- **Changing type and faction at runtime** (needed for conquest): `Unit.set_type()` applies the type's look and stats and drops a job its caste doesn't allow (its current command finishes, as with other job drops). For a unit in the game it also sets the unit on the ground for its new height, swaps its body if its size changed, updates its radius in the grid and raises its detail level to the type's lowest. It emits `type_changed`, and the unit card updates its portrait. Setting `faction` moves the unit's count between the factions' `population`.
- **Identity slot:** `Unit.identity`, a `UnitIdentity` (`units/unit_identity.gd`, RefCounted, empty until [warrior identity](warrior-identity.md) is designed). It's kept through type and faction changes and cleared when the unit is released to the pool.
- **One unit scene:** `units/unit.tscn`. The green and red capsules are `units/types/green_capsule.tres` and `red_capsule.tres`, sharing one material each (the unit materials are no longer `resource_local_to_scene`). A unit placed in a map has `type` and `faction` set in the inspector; it shows the scene's plain capsule in the editor and takes its type's look when the game runs.
- **Placeholder content** (decided 2026-10-02): both capsule types have every action, and both are slaves (Phase 5 scope 2). Green and red are two placeholder factions (`factions/green.tres`, `red.tres`) until the lore names factions. Since Phase 3 scope 2 (2026-10-09) the user has a faction (`User.faction`) and RTS selection only takes its units, so the red capsules in `map_0` can't be selected.
- **Keep type and performance cost separate.** A unit's CPU cost comes from its [simulation detail level](../technical/performance.md#simulation-detail-levels), not its type. A type can only set a *minimum* level (e.g. a chieftain never drops below Reduced), and pays that level's cost everywhere.

## Performance considerations

- **Making every unit playable costs nothing extra**, because the controller only exists on the one unit currently being controlled. The other 2,999 carry no controller logic.
- Every type must be able to run Reduced/Dormant with no body and no per-frame logic, whatever its actions.
- Animals follow the same detail levels as other units, and grazing/wandering is a *think* task.
- **Measured (Phase 2 scope 10):** types add nothing to the act loop, since the stats it reads are copied onto the unit. `set_type` costs 2–5 µs (every spawn calls it), 25–38 µs when it changes a Full unit's size; switching 500 units at once costs 3–8 ms in one frame. Separation with each pair's radii costs 6–7% more than one distance for all ([details](../technical/performance.md#unit-types-factions-identity-built-2026-10-02)).
- **Drawing (Phase 2 scope 11):** a type's mesh is one surface with LODs (the capsule is 492 triangles), since every unit is drawn in several passes. Unit materials stay on one shader variant: a new one (vertex colours, say) is built the first time a unit gets it, ~12 ms once ([details](../technical/performance.md#gpu-basics-built-2026-10-02)).

## Related

- [Castes](castes.md)
- [Chief Unit](chief.md)
- [Warrior Identity](warrior-identity.md)
- [Faction Conquest](faction-conquest.md)
- [Camera & Control Modes](camera-and-control.md)
- [Performance](../technical/performance.md)
- [Factions](../lore/factions.md)
