# Orc Pits

**Status:** Idea (extraction decided 2026-12-22: slaves pull orcs out from a pit building; pits infinite for now)
**Roadmap phase:** 10; population cap in 16, the [Later](#later-not-in-phase-10) list in 17, human bodies in 18 ([next roadmap](../ROADMAP-NEXT.md))

## Summary

Orcs aren't trained or born. They're **mined**, pulled out of the ground at special map locations called **pits**. Pits are how the player gets new units. In the lore, pits are where evil, dark magic buried in the land wakes to orc blood ([World & Setting](../lore/world.md#the-corruption-decided-2026-12-22)).

## Design

### The pit (decided 2026-12-22)

- **A pit is its own type**, combining a resource spawn and a landmark: like a spawn, its resource is units; like a landmark, finding an undiscovered pit is a big moment, playing as orcs or as humans.
- Finding a pit for the first time triggers a discovery moment with [flavor text](../lore/flavor-text.md#first-pit-discovery).
- **Pits are infinite for now**, for simplicity.
- **The pit is a decal/mesh placed on the terrain**, not sculpted into it. It needs to be visually distinct: decaying vegetation, dark thick mud, and a shallow sunken hole (see [World & Setting](../lore/world.md)).
- ~~Pits are fixed locations on the map.~~ Changed 2026-12-22: how and where pits spawn on the map at the start of a game is worked out later.

### Extracting orcs (decided 2026-12-22)

- **Slaves pull orcs out by hand, with no tool, working from a pit building.** The building is placed at the side of the pit, overlapping it and reaching into and over it, so the workers can excavate properly.
- **Pulling out one orc takes several slaves**, and more the bigger or better the orc.
- **The cost is time and manpower**, with no direct resource cost. Strength matters: several weak slaves struggle to pull out a big warrior, while one big, strong slave can pull out small, weak orcs alone. Food becomes an indirect cost once there is a food system, since slaves need it for the energy to work.
- **What comes out depends on the pit's type and size**, in variety and in overall quality. With the building, the player has more control over which units to prioritize, if the pit offers that type.
- **Extraction without the building is possible**, but the orcs come out much weaker and smaller (from the pit's edges).

### Population cap (decided 2026-12-22)

- **The player sets a population cap before the game starts**, in an options menu added later. It isn't tied to the number of pits.

### Later (not in Phase 10)

- **Pits are dangerous.** A pit big enough slowly pulls down and kills units that try to cross it, like quicksand, strongest toward its center.
- **Pits grow and shrink.** They start as small indentations and widen or narrow depending on what is done with them.
- **Slaves can be lost during extraction.** The building vastly limits the losses; extracting without it raises them dramatically. Orcs lost to a pit give diminishing returns: losing one doesn't give one extra back, and what it does give depends on the type and quality of both the pit and the orc.
- **Finite pits.**

## Open questions

- [x] Who does the mining: existing units with a tool, or a building placed on the pit? **Slaves with no tool, working from a building at the pit's side** (decided 2026-12-22).
- [x] What does it cost to pull an orc (resources, time)? **Time and manpower; no direct resource cost** (decided 2026-12-22).
- [x] Are pits finite (like `ResourceSpawn` depletion) or infinite? **Infinite for now** (decided 2026-12-22).
- [x] Is the pit a `ResourceSpawn`, a `Landmark`, or its own type? **Its own type, combining both** (decided 2026-12-22).
- [x] Is there a pop cap, and is it tied to the number of pits? **Yes, set by the player before the game; not tied to pits** (decided 2026-12-22).
- [x] How is the terrain depression made: sculpted into the map, or a decal/mesh placed on it? **A decal/mesh** (decided 2026-12-22).
- [ ] How many slaves, how much strength and how much time each size of orc takes, and how a pit's type and size set what comes out.

## Performance considerations

- **Pool spawned orcs** (Object Pool): reuse unit instances instead of creating a new scene each time. Built in Phase 1: `Units.spawn()` queues spawns within a per-tick budget and reuses units given back with `Units.release()` (~38 µs per reused unit against ~105 µs for a new one).
- Pit visuals (mud, decay, bubbling) should be shaders or pooled particles with a visibility range, not per-frame scripts.
- The first-discovery check uses the spatial partition (a unit entering the pit's cell), not an `Area3D` watching every unit.

## Implementation notes

- The pit is its own type (decided 2026-12-22), but may borrow from both:
  - `world/buildings/resource/spawns/resource_spawn.gd` and `resource_building.gd`: the existing gather/deposit loop
  - `world/landmarks/landmark.gd`: a discoverable location
- **Ideas, not decided (2026-12-28):**
  - **A pit extends `Interactable`,** not `ResourceSpawn`, which requires a `StrategicResource` ([Building Classes](../technical/building-classes.md)). `Landmark` becomes a component, since a pit can't extend both.
  - **Placing the pit building needs an exception:** it must overlap its pit, but `RTSBuild.check_building_placement()` rejects any overlapping interaction area.
- `world/terrain/texture_blend.gdshader`: mud/decay texturing

## Related

- [World & Setting](../lore/world.md)
- [Flavor Text](../lore/flavor-text.md)
- [Castes](castes.md)
- [Buildings & Construction](buildings-and-construction.md)
