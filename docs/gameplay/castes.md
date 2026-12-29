# Castes

**Status:** In progress (labor rules designed 2026-10-13; castes built in Phase 5 scope 2 the same day; laborers, skilled, caste changes and labor shortages decided 2026-12-22; when slaves can have weapons changed 2026-12-28; the slave fighting pit and slave challenges fought in it decided the same day)
**Roadmap phase:** 5 (labor rules), 6 (laborers and skilled), extended in 7 (warrior duties); slave masters, caste changes, the slave fighting pit and brand marks in 15, human castes in 18 ([next roadmap](../ROADMAP-NEXT.md))

## Summary

Orc society is divided into **castes**. An orc's caste comes from its type and its standing in the tribe, and it decides what work that orc does. **The orc economy runs on slave labor**, while warriors fight, guard and keep the slaves in line.

## Design

### Castes and their work

| Caste | Work |
|---|---|
| **Leaders**: the chieftain | Lead the tribe and its warriors (see [Chief](chief.md)); never labor jobs, skilled or unskilled |
| **Warriors**, led in warbands by **captains** | Combat; **guarding** stockpiles; **policing** slaves; **slave masters** (see below); **raiding** other tribes and humans; **hunting** |
| **Skilled** | Skilled jobs that most orcs can't do, e.g. **better weapons such as obsidian** |
| **Laborers** (decided 2026-12-22) | Free regular workers |
| **Slaves** | **Extracting** resources (mining, chopping); **transporting** materials; **constructing** buildings; making **basic tools and equipment** |

- **Ranks** (decided 2026-12-22), lowest to highest: slaves, skilled slaves, laborers, skilled, warriors, captains, leaders. **Skilled slaves** are slaves who learned a skill (see [Changing caste](#changing-caste-decided-2026-12-22)). The chieftain is the only leader for now.
- **Slaves and weaklings are one caste** (decided 2026-12-22). A slave is either **born one** (designated when pulled from a [pit](orc-pits.md)) or **captured** from another tribe and enslaved, and either way is branded as a slave. Slaves from your own pit tend to share similar traits; those taken from another tribe share a different set, plus the penalties of recent capture and enslavement (a temporary negative trait, see [Unit Identity](unit-identity.md)).
- Mining, chopping and hauling are typically slave work, but not only slaves do them.
- **Laborers and skilled arrive in Phase 6** (decided 2026-12-22). "Skilled" is the caste's name.
- **The number of slaves doesn't directly change warriors' strength** (decided 2026-12-22). Slave labor fuels the economy and the war effort, so a shortage hurts warriors only indirectly, e.g. through low food or poorer weapons.
- **Human factions have castes or classes too**, and some keep human and/or orc slaves (decided 2026-12-22). Their details come with the human factions.

### Labor rules

- **Warriors are built for combat and aren't put on manual labor** (chopping wood, mining stone…) by the game.
- **Labor shortages** (decided 2026-12-22): the game detects a shortage itself, but warriors never take labor jobs on their own. The chieftain can set **mandates** that make warriors take labor jobs during shortages ([Chief](chief.md)).
- **The player can assign any unit to a task below its caste** (decided 2026-12-22): a warrior can do hard labor, but a slave can't be a slave master. Livestock and the chieftain are the exceptions.
- **Warriors doing labor** (decided 2026-12-22) perform exceptionally well at slave jobs, but over time build resentment toward the chieftain and/or the tribe, and negative traits. It lowers their **respect** for the chieftain and captains (decided 2026-12-28, [Control & Respect](control-and-respect.md)). Low control and low respect bring more challenges, revolts, or even mutiny and civil war.
- **Slaves normally have no weapons.** The only exceptions are when they're **revolting**, taking part in a **challenge** or **duel**, or (added 2026-12-28) **defending themselves** when attacked, e.g. by wild animals or humans. In a slave fight in the [slave fighting pit](#the-slave-fighting-pit-decided-2026-12-28), a slave has only what it carries or can grab (decided 2026-12-28).
- **Slaves can carry weapons without equipping them** (decided 2026-12-28), whether freshly crafted, dropped or looted from a pile, as any unit can ([Combat](combat.md#death-decided-2026-12-22)). A slave only equips a looted weapon when it's ready to use it: to defend itself, to attack during a revolt, or in a slave fight in the pit.
- Only the skilled can make the better weapons (obsidian).
- **Phase 5 (decided 2026-10-13): slaves do all labor, and warriors are never handed labor jobs.** Mandates and assigning below caste come later.

### Changing caste (decided 2026-12-22)

- **Slave to warrior: through a challenge.** A slave who formally challenges a warrior and beats it in combat earns its freedom and becomes a warrior ([Combat](combat.md)). Attacking or killing a warrior without a proper challenge isn't a path to freedom: that slave is simply revolting or escaping. **This is the only way up** (decided 2026-12-28): the player can set up a challenge but can't skip it. It has to be fought in the [slave fighting pit](#the-slave-fighting-pit-decided-2026-12-28), and fights between slaves never promote.
- **A slave who loses a challenge** and dies in the fight raises the faction's [control](control-and-respect.md#control-decided-2026-12-28) over its slaves, who become less willing to revolt. One who survives can be killed for the same effect, or strung up as an example until it dies, for a longer-lasting one ([Slave Revolts](slave-revolts.md)).
- **Warrior to slave.** Enemy warriors can be enslaved, and most likely have traits for aggressiveness and willingness to challenge authority. Your own warriors can ideally be enslaved too, most likely as punishment for challenging the chieftain, losing and surviving. Warriors fresh from a pit can be enslaved at once for an extra strong workforce, but are more likely to revolt, escape or challenge authority.
- **Laborer to skilled: through work and exposure**, with enough intelligence. Very few orcs are born skilled.
- **Slaves can't learn a skill** unless they already have a trait that helps with it. A slave who learns one stays a slave, since it is already branded, and ranks as a skilled slave. Slaves can also work skilled jobs at a penalty, where the player allows it ([Buildings](buildings-and-construction.md#staffing-and-specialization)).
- Standing can also fall: shame can lower an orc's rank and caste ([Unit Identity](unit-identity.md#standing-decided-2026-12-22)).

### The slave fighting pit (decided 2026-12-28)

A building where slaves fight to entertain the tribe's non-slaves. It can also host duels and challenges.

- **Slave fights never promote.** The slaves are unarmed, unless one carries a tool or weapon or is within grabbing range of one.
- **A slave's challenge to a warrior has to be fought here.** Every other challenge and duel can be fought anywhere.
- **Holding a duel or challenge here gives bonuses:** a chieftain who wins gains control and respect, and a winner with an audience can gain a positive [trait](unit-identity.md#traits-decided-2026-12-22).
- **Its events raise control** over the slaves ([Control & Respect](control-and-respect.md)).

### Slave masters (described 2026-10-13)

- Stronger orcs or warriors are assigned as **slave masters**, who control the slave population. They set how fast and how often riots and revolts happen ([Slave Revolts](slave-revolts.md)), how fast slaves work and how long they last, and are in charge of where resources go.
- **Slave masters are assigned automatically**, unless the player overrides it, e.g. to pick a specific warrior (decided 2026-12-22). There can be several.
- **How many slaves a master manages, and how well, depends on its traits and stats**, mainly menace and strength (decided 2026-12-22).
- **Strong slave masters raise control** over the slaves (decided 2026-12-28, [Control & Respect](control-and-respect.md)).
- A slave master either **auto-sorts** slaves to buildings by the buildings' priority, or puts a set number of slaves on specific buildings ([priorities and job slots](buildings-and-construction.md#priorities-and-job-slots-decided-2026-10-13)).
- **Phase 5:** auto-sort and the per-building counts are a faction setting; the slave master unit and its effects come later.

### How castes relate to other systems

- **Actions** ([Unit Types](unit-types.md)): each unit type has its own actions in third person; slaves will have specific, limited ones. There are no control tiers (dropped 2026-10-09).
- **Standing, and fame and infamy** ([Unit Identity](unit-identity.md)): an orc's fame and infamy help set its standing, and standing can raise or lower its rank and caste.
- **Conquest** ([Faction Conquest](faction-conquest.md)): a subjugated faction's whole population joins the conqueror's slave caste.
- **Revolts** ([Slave Revolts](slave-revolts.md)): what happens when the slave caste pushes back.
- **Control and respect** ([Control & Respect](control-and-respect.md)): how well the slaves are held, and what warriors think of the chieftain and captains.

## Open questions

- [x] Are **slaves** and **weaklings** the same caste? (e.g. weaklings are born-weak free orcs who do labor, and slaves are captured?) One caste in Phase 5 (decided 2026-10-13). **The same caste: a slave is born one or captured, and branded** (decided 2026-12-22).
- [ ] **Labor shortage fallback:** is it automatic (warriors pick up labor jobs when there aren't enough slaves) or up to the player (allowed, with a penalty)? What counts as "too small"? **Not automatic: the chieftain's mandates, or the player assigning units below their caste; the game detects shortages itself** (decided 2026-12-22). Still open: the exact rule for detecting a shortage, e.g. open jobs with nobody to fill them.
- [x] Is there any penalty for making warriors do labor (lost status, unhappiness, slower work)? **They work exceptionally well, but build resentment and negative traits over time** (decided 2026-12-22).
- [ ] Can an orc change caste? Slave → warrior through a challenge, warrior → slave as a punishment, promotion to skilled? **Yes: slave to warrior by challenge, warriors enslaved, laborers become skilled through work** (decided 2026-12-22). Still open: the full why and how of enslaving your own warriors as punishment.
- [ ] How is a slave master assigned, how many slaves can one master manage, and how do masters change work speed, lifespan and revolts? **Automatically unless the player overrides it; several masters; their traits and stats, mainly menace and strength, set how many slaves they manage and how well** (decided 2026-12-22). Still open: the numbers, and exactly how a master changes work speed, lifespan and revolts.
- [x] How does a skilled/specialized orc get that way (see specialization in [Buildings](buildings-and-construction.md#staffing-and-specialization))? **Laborers with enough intelligence move up through work and exposure; very few are born skilled** (decided 2026-12-22).
- [ ] The slave fighting pit's numbers: how close grabbing range is, how big an audience has to be, and how much its bonuses are worth.
- [x] Do human factions have castes or classes too (serfs, soldiers, smiths)? **Yes, and some keep human and/or orc slaves; details later** (decided 2026-12-22).

## Performance considerations

- **Caste is a field on the unit's data** (part of its type/identity), not a class or node.
- **Checking whether an orc can do a job is a table lookup** (caste → allowed jobs).
- **Detecting a labor shortage uses per-faction caste counters,** updated on birth/death/enslavement/promotion events and never counted by scanning units.
- **The slave fighting pit's audience is found through the [spatial partition](../technical/performance.md#spatial-partition)** when a fight ends, not with an `Area3D` around the pit.

## Implementation notes

- **Built in Phase 5 scope 2 (2026-10-13).** A `Caste` (`units/caste.gd`, a Resource) is one row of the caste → job table: a `title` and the `jobs` (job scripts) its orcs may be handed. The castes are `.tres` files in `units/castes/`: `slave.tres` (the Gatherer, the Builder since scope 5 and the Hauler since scope 6) and `warrior.tres` (no jobs). Laborer and skilled castes come in Phase 6, leaders in Phase 9.
- `UnitType.caste` replaced `allowed_jobs`. `UnitType.allows_job()` asks the caste, and every job hand-out goes through it: `Interactable.assign_worker` (an RTS right-click, `F` in third person, auto-sort; called `give_job` until scope 5) and `Unit.set_type()`, which drops a job the new caste doesn't allow. Both capsule types are slaves; the harness's big capsule is the warrior.
- The caste comes from the type only. The identity record (`Unit.identity`) can override it once caste changes are built (decided 2026-12-22, not scheduled yet).
- **Per-faction counts:** `Faction.population` (caste → count of the faction's registered units), changed when a unit registers or unregisters and when its type or faction changes while registered (`Unit._count_in_faction`); a caste with none is dropped from it. The RTS HUD shows the player's after its stock totals. Measured (`--test-castes`): the counting adds 1.8 µs to a `set_type()`, and a faction change costs 1.8–2.2 µs.
- ~~**Not covered until scope 5:** an RTS right-click on an *unbuilt* building sends the unit to build it whatever its caste, since construction is still an `InteractCommand` and not a job.~~ **Closed in scope 5 (2026-10-26):** building is the Builder job, so a warrior right-clicked on a site gets nothing and goes nowhere, and `E` and `F` aren't offered to it there (`--test-build`).

## Related

- [Unit Types](unit-types.md)
- [Unit Identity](unit-identity.md)
- [Control & Respect](control-and-respect.md)
- [Slave Revolts](slave-revolts.md)
- [Buildings & Construction](buildings-and-construction.md)
- [Combat](combat.md)
- [Chief Unit](chief.md)
- [Orc Pits](orc-pits.md)
- [Factions](../lore/factions.md)
