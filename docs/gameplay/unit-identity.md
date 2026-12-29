# Unit Identity

**Status:** Idea (who has identity, traits, fame and infamy, standing and names decided 2026-12-22; each unit's own stats come in Phase 6; plain units may have no stored name or traits, and control and respect as their own system, 2026-12-28)
**Roadmap phase:** 6 (its first fields, the unit's own stats), 13 (names, traits, fame and infamy, standing, inspection); status in 14, control and respect in 15 ([next roadmap](../ROADMAP-NEXT.md); needs [Combat](combat.md), Phase 7)

## Summary

Units aren't interchangeable. Nearly every unit has its own **name**, **stats** and **traits**, and builds its own **fame and infamy** and **standing**. This fits the orcs' warrior culture, where strength and reputation matter (see [Factions](../lore/factions.md#orc-culture)).

## Design

### Who has identity (decided 2026-12-22)

- ~~Orc warriors.~~ Changed 2026-12-22: **nearly every unit type** has identity: orcs and humans, slaves, warriors, chieftains, animals.
- **Animals** have very basic traits.
- **Slaves** have access to the same traits, but in a more limited way. Most are basic workers who do as they're told (by slave masters or revolt leaders), with little personality. Some behave very differently, which can lead to challenges, revolts or better work. Not every slave is unique.
- **Plain units may have no stored name or traits** (2026-12-28). Outside the loaded [regions](regions.md#notable-and-plain-units-decided-2026-12-28) they're only totals, and are regenerated when their region loads. Notable units (chieftains, captains, famous warriors) stay individuals everywhere. Exactly what counts as notable is open there, including whether renaming a plain unit makes it notable.

### Stats (decided 2026-12-22)

- The primary stats players can see on a unit are **strength, intelligence, speed, menace/charisma, stamina/vigor and experience**, and traits can change them. How they're stored and when each arrives is in [Unit Types](unit-types.md#stats-decided-2026-12-22).

### Traits (decided 2026-12-22)

- **Traits affect behavior and learning**, and can change stats directly: an orc born with more muscle mass has a higher strength.
- **Traits come from three sources:** assigned at birth or creation; gained through an action, a repeated action or an event; and tied to the unit's faction, subfaction, caste and maybe race (orc or human).
- **Some traits are temporary**, e.g. the negative trait of the newly enslaved, which wears off slowly ([Castes](castes.md)).
- **The first list:** aggressiveness, willingness to challenge authority, jealousy of a same-caste orc's standing, and the temporary trait of the newly enslaved. The list and the names will be heavily edited and added to later.

### Fame and infamy (decided 2026-12-22)

- **The reputation mechanic is fame and infamy**, tied to each unit's own reputation. Infamy is what older notes called notoriety.
- **Fame and infamy are two ends of one scale, seen differently by whoever is looking.** An orc that has won many battles is famous in its own faction, infamous to its enemies, and unnoticed by factions with no tie to anyone involved. A famous human is unknown to orcs unless its fame comes from killing orcs, or the orcs get intel on it.
- **Winning battles earns it.** A human that kills orcs becomes known to orcs.
- **Ideally it can't be lost**, unless the unit is defeated and shamed (see [Standing](#standing-decided-2026-12-22)).
- **An enemy's reputation is known** if it was earned against your faction, or if you get intel on it. Eventually the player can click any unit, of any faction, to see its stats, traits and infamy, with some of it hidden for units outside your faction until more is learned about them.

### Standing (decided 2026-12-22)

- **Standing** is a unit's caste, rank and place in its faction.
- ~~**Higher standing feeds a future control/respect system**, like the control over slave populations: how likely other units are to take orders from a unit and obey it. A higher-ranking unit has more command, control and respect among its own caste and the castes below it.~~ Changed 2026-12-28: **control and respect are their own system** ([Control & Respect](control-and-respect.md)). Respect is what warriors think of the chieftain and each captain, and control is how well those leaders hold the slaves. Warriors with low respect still follow orders, sometimes slowly.
- **Shame** comes with that system, so units can go down in rank and caste as well as up ([Castes](castes.md#changing-caste-decided-2026-12-22)).

### Status (decided 2026-12-22)

- **Status** now means a unit's condition: hungry, injured or tired, from being fed, wounded in combat, or exhausted from running or fighting. It comes later. Where older notes use "status" for rank they mean standing, and for reputation, fame and infamy.

### Names (decided 2026-12-22)

- **Every orc and human gets a name**, generated when it's created from a pool of names (written later). The player can change it.
- **Titles** can be added to a name after great feats, or after surviving or witnessing a major event.

## Open questions

- [x] Which units get individual identity: warriors only, or leaders too? (Slaves and livestock probably don't.) **Nearly every unit: orcs, humans, animals, slaves, warriors, chieftains; animals' traits are very basic, and most slaves are plain** (decided 2026-12-22).
- [ ] What traits exist, and do they affect stats, behavior, or only flavor? **Behavior, learning and stats; a first list of four** (decided 2026-12-22). Still open: whether temporary traits get a separate name or system.
- [x] Are traits fixed at birth (pulled from a pit), earned, or both? **Both, plus traits from faction, subfaction, caste and maybe race; some are temporary** (decided 2026-12-22).
- [ ] What earns notoriety: kills, duels, conquests, surviving battles? Can it be lost? **Winning battles; ideally lost only through defeat and shame** (decided 2026-12-22). Still open: the full list of what earns it, once more of the surrounding systems are built.
- [x] Are notoriety, fame and status three separate values or one? **Fame and infamy are one scale, seen by the viewer; status is a unit's condition, a separate system** (decided 2026-12-22).
- [ ] What does status unlock: promotion to commander/lord, eligibility to become chieftain, followers? **Standing feeds the future control/respect system: how willingly other units obey** (decided 2026-12-22). That system was decided 2026-12-28 ([Control & Respect](control-and-respect.md)). Still open: how standing affects respect and control, beyond who is chieftain or captain.
- [x] Do warriors have individual names? Generated how? **Every orc and human, from a pool of names; the player can rename them; titles for great feats** (decided 2026-12-22).
- [x] Is enemy warrior notoriety visible (a feared, named enemy champion)? **Only if it was earned against your faction, or through intel** (decided 2026-12-22).

## Performance considerations

- **The shared type stays shared; only what's different is stored per unit.** Base stats come from the shared `UnitType` (Flyweight). Each unit stores only what makes it unique: a small data record (name, its own stats, trait IDs, fame and infamy) that isn't a node and doesn't update every frame.
- Not every slave is unique, which keeps most of the 3,000 records small.
- Traits are shared data `Resource`s; a unit references them by ID and doesn't hold its own copy.
- Fame and infamy change on events (a battle or duel won), never by polling.
- Stats modified by traits are computed once and cached, and only recomputed when a trait (or later, a status) changes (dirty flag).

## Implementation notes

- A per-unit identity record attached to the unit data, alongside `Inventory`. The slot exists since Phase 2 scope 10: `Unit.identity`, a `UnitIdentity` (`units/unit_identity.gd`, RefCounted) with no fields yet, kept through type and faction changes and cleared when the unit is released to the pool. Its first fields, the unit's own stats, come in Phase 6 (decided 2026-12-22).
- Must survive the unit changing faction or type (e.g. a famous warrior whose faction gets confederated).

## Related

- [Unit Types](unit-types.md)
- [Castes](castes.md)
- [Control & Respect](control-and-respect.md)
- [Chief Unit](chief.md)
- [Combat](combat.md)
- [Faction Conquest](faction-conquest.md)
- [Regions](regions.md)
- [Slave Revolts](slave-revolts.md)
- [Factions](../lore/factions.md)
- [Performance](../technical/performance.md)
