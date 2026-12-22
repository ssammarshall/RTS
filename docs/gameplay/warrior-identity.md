# Warrior Identity

**Status:** Idea
**Roadmap phase:** Unplanned (needs [Combat](combat.md), Phase 7)

## Summary

Individual orc warriors aren't interchangeable. Each can have its own **traits and characteristics**, and builds its own **notoriety, fame and status**. This fits the orcs' warrior culture, where strength and reputation matter (see [Factions](../lore/factions.md#orc-culture)).

## Design

- **Traits / characteristics:** individual qualities of a warrior.
- **Notoriety / fame / status:** a reputation each warrior earns individually.
- Status and standing tie into the orc's **[caste](castes.md)**.

## Open questions

- [ ] Which units get individual identity: warriors only, or leaders too? (Slaves and livestock probably don't.)
- [ ] What traits exist, and do they affect stats, behavior, or only flavor?
- [ ] Are traits fixed at birth (pulled from a pit), earned, or both?
- [ ] What earns notoriety: kills, duels, conquests, surviving battles? Can it be lost?
- [ ] Are notoriety, fame and status three separate values or one?
- [ ] What does status unlock: promotion to commander/lord, eligibility to become chieftain, followers?
- [ ] Do warriors have individual names? Generated how?
- [ ] Is enemy warrior notoriety visible (a feared, named enemy champion)?

## Performance considerations

- **The shared type stays shared; only what's different is stored per unit.** Stats come from the shared `UnitType` (Flyweight). Each warrior stores only what makes it unique: a small data record (name, trait IDs, notoriety values) that isn't a node and doesn't update every frame.
- Traits are shared data `Resource`s; a warrior references them by ID and doesn't hold its own copy.
- Notoriety changes on events (kill, duel won, battle survived), never by polling.
- Stats modified by traits are computed once and cached, and only recomputed when a trait or status changes (dirty flag).

## Implementation notes

- A per-unit identity record attached to the unit data, alongside `Inventory`. The slot exists since Phase 2 scope 10: `Unit.identity`, a `UnitIdentity` (`units/unit_identity.gd`, RefCounted) with no fields yet, kept through type and faction changes and cleared when the unit is released to the pool.
- Must survive the unit changing faction or type (e.g. a famous warrior whose faction gets confederated).

## Related

- [Castes](castes.md)
- [Unit Types](unit-types.md)
- [Faction Conquest](faction-conquest.md)
- [Factions](../lore/factions.md)
- [Performance](../technical/performance.md)
