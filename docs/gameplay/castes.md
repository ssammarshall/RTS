# Castes

**Status:** In progress (labor rules designed 2026-10-13; castes built in Phase 5 scope 2 the same day)
**Roadmap phase:** 5 (labor rules), extended in 7 (warrior duties)

## Summary

Orc society is divided into **castes**. An orc's caste comes from its type, its status and its standing in the tribe, and it decides what work that orc does. **The orc economy runs on slave labor**, while warriors fight, guard and keep the slaves in line.

## Design

### Castes and their work

| Caste | Work |
|---|---|
| **Leaders**: chieftain, lords, commanders | Lead the tribe and its warriors (see [Chief](chief.md)) |
| **Warriors** | Combat; **guarding** stockpiles; **policing** slaves; **slave masters** (see below); **raiding** other tribes and humans; **hunting** |
| **Skilled / specialized orcs** | Specialized production that slaves can't do, e.g. **better weapons such as obsidian** |
| **Slaves / weaklings** | **Extracting** resources (mining, chopping); **transporting** materials; **constructing** buildings; making **basic tools and equipment** |

### Labor rules

- **Warriors are built for combat and shouldn't be assigned manual labor** (chopping wood, mining stone…), **unless the slave/weakling population is too small**.
- **Slaves normally have no weapons.** The only exceptions are when they're **revolting**, or taking part in a **challenge** or **duel**.
- Only skilled/specialized orcs can make the better weapons (obsidian).
- **Phase 5 (decided 2026-10-13): slaves do all labor, and warriors are never handed labor jobs.** The labor-shortage fallback and any penalty stay open; slaves and weaklings are one caste until weaklings are designed.

### Slave masters (described 2026-10-13)

- Stronger orcs or warriors are assigned as **slave masters**, who control the slave population. They set how fast and how often riots and revolts happen ([Slave Revolts](slave-revolts.md)), how fast slaves work and how long they last, and are in charge of where resources go.
- A slave master either **auto-sorts** slaves to buildings by the buildings' priority, or puts a set number of slaves on specific buildings ([priorities and job slots](buildings-and-construction.md#priorities-and-job-slots-decided-2026-10-13)).
- **Phase 5:** auto-sort and the per-building counts are a faction setting; the slave master unit and its effects come later.

### How castes relate to other systems

- **Actions** ([Unit Types](unit-types.md)): each unit type has its own actions in third person; slaves/weaklings will have specific, limited ones. There are no control tiers (dropped 2026-10-09).
- **Status and standing** ([Warrior Identity](warrior-identity.md)): notoriety and status help set an orc's standing and possibly its caste.
- **Conquest** ([Faction Conquest](faction-conquest.md)): a subjugated faction's whole population joins the conqueror's slave caste.
- **Revolts** ([Slave Revolts](slave-revolts.md)): what happens when the slave caste pushes back.

## Open questions

- [ ] Are **slaves** and **weaklings** the same caste? (e.g. weaklings are born-weak free orcs who do labor, and slaves are captured?) One caste in Phase 5 (decided 2026-10-13).
- [ ] **Labor shortage fallback:** is it automatic (warriors pick up labor jobs when there aren't enough slaves) or up to the player (allowed, with a penalty)? What counts as "too small"?
- [ ] Is there any penalty for making warriors do labor (lost status, unhappiness, slower work)?
- [ ] Can an orc change caste? Slave → warrior through a challenge, warrior → slave as a punishment, promotion to skilled?
- [ ] How is a slave master assigned, how many slaves can one master manage, and how do masters change work speed, lifespan and revolts?
- [ ] How does a skilled/specialized orc get that way (see specialization in [Buildings](buildings-and-construction.md#staffing-and-specialization))?
- [ ] Do human factions have castes or classes too (serfs, soldiers, smiths)?

## Performance considerations

- **Caste is a field on the unit's data** (part of its type/identity), not a class or node.
- **Checking whether an orc can do a job is a table lookup** (caste → allowed jobs).
- **"Is the slave population too small?" uses per-faction caste counters,** updated on birth/death/enslavement/promotion events and never counted by scanning units.

## Implementation notes

- **Built in Phase 5 scope 2 (2026-10-13).** A `Caste` (`units/caste.gd`, a Resource) is one row of the caste → job table: a `title` and the `jobs` (job scripts) its orcs may be handed. The castes are `.tres` files in `units/castes/`: `slave.tres` (the Gatherer, the Builder since scope 5 and the Hauler since scope 6) and `warrior.tres` (no jobs). Skilled and leader castes are added with the jobs or units that need them (Phases 6 and 9).
- `UnitType.caste` replaced `allowed_jobs`. `UnitType.allows_job()` asks the caste, and every job hand-out goes through it: `Building.assign_worker` (an RTS right-click, `F` in third person, auto-sort; called `give_job` until scope 5) and `Unit.set_type()`, which drops a job the new caste doesn't allow. Both capsule types are slaves; the harness's big capsule is the warrior.
- The caste comes from the type only. The identity record (`Unit.identity`) can override it once changing caste is designed (open question above).
- **Per-faction counts:** `Faction.population` (caste → count of the faction's registered units), changed when a unit registers or unregisters and when its type or faction changes while registered (`Unit._count_in_faction`); a caste with none is dropped from it. The RTS HUD shows the player's after its stock totals. Measured (`--test-castes`): the counting adds 1.8 µs to a `set_type()`, and a faction change costs 1.8–2.2 µs.
- ~~**Not covered until scope 5:** an RTS right-click on an *unbuilt* building sends the unit to build it whatever its caste, since construction is still an `InteractCommand` and not a job.~~ **Closed in scope 5 (2026-10-26):** building is the Builder job, so a warrior right-clicked on a site gets nothing and goes nowhere, and `E` and `F` aren't offered to it there (`--test-build`).

## Related

- [Unit Types](unit-types.md)
- [Warrior Identity](warrior-identity.md)
- [Slave Revolts](slave-revolts.md)
- [Buildings & Construction](buildings-and-construction.md)
- [Combat](combat.md)
- [Factions](../lore/factions.md)
