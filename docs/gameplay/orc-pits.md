# Orc Pits

**Status:** Idea
**Roadmap phase:** 10

## Summary

Orcs aren't trained or born. They're **mined**, pulled out of the ground at special map locations called **pits**. Pits are how the player gets new units.

## Design

- Pits are fixed locations on the map.
- Orcs are "mined" from pits, much like other resources are gathered.
- Pits need to be visually distinct: decaying vegetation, dark thick mud, and terrain sunk into a shallow hole (see [World & Setting](../lore/world.md)).
- Finding a pit for the first time triggers a discovery moment with [flavor text](../lore/flavor-text.md#first-pit-discovery).

## Open questions

- [ ] Who does the mining: existing units with a tool, or a building placed on the pit?
- [ ] What does it cost to pull an orc (resources, time)?
- [ ] Are pits finite (like `ResourceSpawn` depletion) or infinite?
- [ ] Is the pit a `ResourceSpawn`, a `Landmark`, or its own type?
- [ ] Is there a pop cap, and is it tied to the number of pits?
- [ ] How is the terrain depression made: sculpted into the map, or a decal/mesh placed on it?

## Performance considerations

- **Pool spawned orcs** (Object Pool): reuse unit instances instead of creating a new scene each time. Built in Phase 1: `Units.spawn()` queues spawns within a per-tick budget and reuses units given back with `Units.release()` (~38 µs per reused unit against ~105 µs for a new one).
- Pit visuals (mud, decay, bubbling) should be shaders or pooled particles with a visibility range, not per-frame scripts.
- The first-discovery check uses the spatial partition (a unit entering the pit's cell), not an `Area3D` watching every unit.

## Implementation notes

- `world/buildings/resource/spawns/resource_spawn.gd` and `resource_building.gd`: the existing gather/deposit loop may be reusable
- `world/landmarks/landmark.gd`: possible base for a discoverable location
- `world/terrain/texture_blend.gdshader`: mud/decay texturing

## Related

- [World & Setting](../lore/world.md)
- [Flavor Text](../lore/flavor-text.md)
