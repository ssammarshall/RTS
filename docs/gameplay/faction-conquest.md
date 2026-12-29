# Faction Conquest

**Status:** Idea (confederation, breaking away, the chieftain duel and the player's own faction decided 2026-12-22; exile, and warriors with low respect breaking away, 2026-12-28)
**Roadmap phase:** 13; breaking away in 15, human factions in 18 ([next roadmap](../ROADMAP-NEXT.md); needs [Combat](combat.md), Phase 7)

## Summary

Orc factions are constantly at war with each other. A defeated faction isn't simply wiped out. It's absorbed in one of two ways, **subjugation** or **confederation**, depending on how it was beaten.

## Design

### Subjugation (enslavement)

- **Condition:** every warrior of the opposing faction has been killed. If its chieftain died in battle too, it's subjugation (decided 2026-12-22): nobody is left to take over or resist.
- **Result:** the entire remaining population is enslaved and joins the conquering faction's slave [caste](castes.md). If no enemy orcs are nearby to capture and round them up, they can flee and possibly form a new faction of their own (decided 2026-12-22).
- **Conquered slaves are more likely to start, form or join [revolts](slave-revolts.md)** (decided 2026-12-22), especially new ones: being enslaved gives them a temporary negative trait that slowly wears off. Otherwise they're the same as other slaves, and any of them can earn freedom through a [challenge](castes.md#changing-caste-decided-2026-12-22).

### Confederation

- **A tribe can't be confederated while its chieftain lives** (decided 2026-12-22). An exiled chieftain no longer leads it, so it counts as gone ([Chief](chief.md#duels-and-succession-decided-2026-12-22), decided 2026-12-28).
- **Condition:** the opposing **chieftain is defeated**, either:
  - in **1-to-1 combat** (a duel) against the conquering faction's chieftain, or
  - by being **slain in battle**.
- ~~**Result:** the defeated faction joins the victor as a confederate, not as slaves.~~ Changed 2026-12-22: **a chieftain's death doesn't guarantee confederation** ([Chief](chief.md#duels-and-succession-decided-2026-12-22)). If strong warriors or captains remain with the stats and traits to take over, they can try to defend the tribe against being confederated by force, and the winner should expect stragglers who refuse and fight back.
- **A chieftain who loses a challenge away from home** leaves its warriors to declare a new chieftain before the opposing faction comes to claim their territory.
- **A leaderless faction:** a warband that finds one can kill its warriors until the rest submit, and they're confederated.
- **Result** (decided 2026-12-22): the confederated orcs and buildings belong to the victor, not as slaves. The orcs keep their **subfaction identity**: those who stay in their original settlement keep it, while those taken away lose it over a long time.
- **Settlements are taken one at a time:** enough warriors must be in a settlement before it counts as yours ([Settlements & Territory](settlements-and-territory.md)).

### Breaking away (decided 2026-12-22)

- **Confederates can rebel or break away.** With low [control and respect](control-and-respect.md), orcs with a subfaction identity can form a splinter faction and try to overthrow or kill the chieftain, or escape to re-form their faction (or a new one under another name).
- **Any warriors with low respect can break away too** (decided 2026-12-28, [Control & Respect](control-and-respect.md)): they may quietly leave to form a faction, plot a subfaction to challenge the chieftain, or revolt openly, with or without the slaves. A respected captain with low respect for the chieftain is a prime contender to lead a split.
- This should be different from a [slave revolt](slave-revolts.md).

### The chieftain duel (decided 2026-12-22)

- **Started by a challenge**, which either chieftain can declare only outside of combat, with its warband around it and in line of sight of the opposing chieftain.
- **The challenge can be refused** without penalty if the challenger is considered weaker. Refusing an orc of equal or greater strength costs the chieftain a lot of [respect](control-and-respect.md#respect-decided-2026-12-28).
- **Both sides stand back** while the chieftains duel.
- **What happens to the losing side** depends on its warriors, and whether any have traits that make them step forward, rebel, and so on ([Chief](chief.md#duels-and-succession-decided-2026-12-22)).

### The player's faction (decided 2026-12-22)

- **The player's faction follows the same rules**, but losing its chieftain isn't an instant game over ([Chief](chief.md#duels-and-succession-decided-2026-12-22)).

### Human factions (later)

- Ideally not every human faction is interested in conquest, at least against other humans. Most use diplomacy and treaties with each other rather than war, and can even confederate peacefully. All human factions hate and despise orcs.

## Open questions

- [x] What does a confederated faction keep: its warriors, buildings, subfaction identity, its own (new) chieftain? **Its orcs and buildings go to the victor; orcs keep their subfaction identity in their own settlement and lose it slowly elsewhere** (decided 2026-12-22).
- [ ] Can confederates rebel or break away later? **Yes: with low control and respect, a splinter faction can try to overthrow the chieftain or escape** (decided 2026-12-22). Still open: how that differs from a slave revolt in practice.
- [x] How is a chieftain duel started? Challenge and accept, forced, or a special command? Does the rest of the battle pause? **A challenge outside of combat, both warbands present and in sight; refusing a weaker challenger costs nothing; both sides stand back** (decided 2026-12-22).
- [x] If the chieftain dies in battle *and* all warriors are dead, which outcome applies? **Subjugation** (decided 2026-12-22).
- [x] Do enslaved populations have any path to freedom or revolt? **Yes to both: challenges for freedom, and conquered slaves revolt more readily** (decided 2026-12-22).
- [x] Does the player's own faction face the same rules? (Losing your chieftain = your faction is confederated = game over?) **The same rules, but losing the chieftain isn't an instant game over** (decided 2026-12-22).
- [ ] Do human factions follow different conquest rules? Later, with the human factions (2026-12-22).

## Performance considerations

- Absorbing a faction can move hundreds of units at once. Because factions and unit types are data ([Type Object](../technical/performance.md#the-rules)), converting a unit should just be a reference swap, spread across frames by the scheduler rather than done in a single frame.
- Win-condition checks ("all warriors dead", "chieftain slain") are event-driven counters, not scans of every unit.
- A confederate losing its subfaction identity over time is worked out from when it left its settlement, when something reads it, not ticked.

## Implementation notes

- A unit's **faction and unit type must be changeable at runtime** (e.g. warrior → slave, or faction A → faction B). Design `UnitType` / `Faction` references with this in mind in Phase 2.
- A confederate's subfaction identity lives on the unit (its identity record), since its faction changes.
- Depends on [combat](combat.md) (Phase 7) and on the duel.
- Each faction keeps a live count of its warriors, updated on death/conversion events.

## Related

- [Factions](../lore/factions.md)
- [Castes](castes.md)
- [Control & Respect](control-and-respect.md)
- [Slave Revolts](slave-revolts.md)
- [Combat](combat.md)
- [Chief Unit](chief.md)
- [Settlements & Territory](settlements-and-territory.md)
- [Unit Identity](unit-identity.md): fame and infamy from duels and conquests
- [Unit Types](unit-types.md)
