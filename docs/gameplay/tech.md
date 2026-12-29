# Tech

**Status:** Idea (how techs become available, are learned and are shared decided 2026-12-28)
**Roadmap phase:** 17; uses that need human gear or bones in 18 ([next roadmap](../ROADMAP-NEXT.md#phase-17-pits-corruption-and-tech))

## Summary

A tribe improves by learning techs. What it has done, found or already knows makes a tech available, and skilled orcs then learn it at the building it belongs to.

## Design

### Becoming available (decided 2026-12-28)

A tech becomes available once its requirements are met. A requirement can be:

- doing something enough times,
- discovering or accomplishing something, or
- knowing an earlier tech.

### Learning a tech (decided 2026-12-28)

- **An available tech is learned with resources and [skilled](castes.md) orcs' time,** at the building it belongs to.
- **There's no separate research building.**
- **A menu to view and manage tech comes later,** as its own item in Phase 17. Until then, techs are learned from their building's own menu.

### What a tech gives (decided 2026-12-28)

- **Knowledge is faction-wide.**
- **Physical improvements are paid for per building.**

### Uses

**Decided 2026-12-28:** feeding and cultivating [pits](orc-pits.md#how-pits-form-grow-and-end-decided-2026-12-28) is unlocked by tech.

**Ideas, not decided:**

| Area | Ideas |
|---|---|
| [Pits](orc-pits.md) | Faster extraction, fewer slaves lost |
| [Slaves](slave-revolts.md) | Searching for stashes, informants |
| [Crafting](crafting-and-materials.md) | Breaking down human gear, bone weapons and tools (both Phase 18) |
| [Carts](settlements-and-territory.md#the-cart-decided-2026-10-26) | Bigger carts with more pullers |

## Open questions

- [ ] The tech list.
- [ ] The exact requirements of each tech.
- [ ] The exact costs: which resources, and how much of skilled orcs' time.
- [ ] Where are techs with no obvious building learned, such as searching for stashes and informants? A cart isn't a building either: are its improvements paid for per cart?

## Performance considerations

- **Requirements are counted by events, never polled.** A faction's counter goes up when something happens, and only the techs that use that counter are checked.
- **A learned tech changes values stored on the faction once.** Units don't look up techs every think.
- **Never on the types:** `UnitType`, `BuildingType` and `CartType` are shared by every faction, so a change there would reach all of them.
- **A physical improvement is a value on its building,** changed once when it's finished.
- **Learning is work at a building,** so it runs on the scheduler like any other job.

## Implementation notes

- Nothing is built yet. It needs Phase 6's skilled caste.
- A tech is data (rule 7): a `Resource` with its requirements, costs, building and effects.
- `Faction` (`factions/faction.gd`) already holds each faction's stock and population, so its known techs and counters fit there.

## Related

- [Orc Pits](orc-pits.md)
- [Slave Revolts](slave-revolts.md)
- [Crafting & Materials](crafting-and-materials.md)
- [Settlements & Territory](settlements-and-territory.md)
- [Buildings & Construction](buildings-and-construction.md)
- [Castes](castes.md)
