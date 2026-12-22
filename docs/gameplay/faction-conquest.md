# Faction Conquest

**Status:** Idea
**Roadmap phase:** Unplanned (needs [Combat](combat.md), Phase 7)

## Summary

Orc factions are constantly at war with each other. A defeated faction isn't simply wiped out. It's absorbed in one of two ways, **subjugation** or **confederation**, depending on how it was beaten.

## Design

### Subjugation (enslavement)

- **Condition:** every warrior of the opposing faction has been killed.
- **Result:** the entire remaining population is enslaved and joins the conquering faction's slave [caste](castes.md). A large influx of new slaves may raise the risk of [revolt](slave-revolts.md).

### Confederation

- **Condition:** the opposing **chieftain is defeated**, either:
  - in **1-to-1 combat** (a duel) against the conquering faction's chieftain, or
  - by being **slain in battle**.
- **Result:** the defeated faction joins the victor as a confederate, not as slaves.

## Open questions

- [ ] What does a confederated faction keep: its warriors, buildings, subfaction identity, its own (new) chieftain?
- [ ] Can confederates rebel or break away later?
- [ ] How is a chieftain duel started? Challenge and accept, forced, or a special command? Does the rest of the battle pause?
- [ ] If the chieftain dies in battle *and* all warriors are dead, which outcome applies?
- [ ] Do enslaved populations have any path to freedom or revolt?
- [ ] Does the player's own faction face the same rules? (Losing your chieftain = your faction is confederated = game over?)
- [ ] Do human factions follow different conquest rules?

## Performance considerations

- Absorbing a faction can move hundreds of units at once. Because factions and unit types are data ([Type Object](../technical/performance.md#the-rules)), converting a unit should just be a reference swap, spread across frames by the scheduler rather than done in a single frame.
- Win-condition checks ("all warriors dead", "chieftain slain") are event-driven counters, not scans of every unit.

## Implementation notes

- A unit's **faction and unit type must be changeable at runtime** (e.g. warrior → slave, or faction A → faction B). Design `UnitType` / `Faction` references with this in mind in Phase 2.
- Depends on [combat](combat.md) (Phase 7) and on the duel.
- Each faction keeps a live count of its warriors, updated on death/conversion events.

## Related

- [Factions](../lore/factions.md)
- [Castes](castes.md)
- [Slave Revolts](slave-revolts.md)
- [Combat](combat.md)
- [Chief Unit](chief.md)
- [Warrior Identity](warrior-identity.md): notoriety from duels and conquests
- [Unit Types](unit-types.md)
