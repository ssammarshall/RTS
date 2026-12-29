# Factions

**Status:** Idea (choosing a faction, what subfactions change, why orcs war, human growth and where slaves come from decided 2026-12-22)

## Summary

The game will have multiple factions: **orc factions** and **human factions**, each with its own **subfactions**. The orc factions are constantly at war with each other.

## Orc culture

- **Built around warriors and strength.** Strength and a warrior's reputation carry the most weight in orc society.
- **Inspirations** (decided 2026-12-22): broad ideas borrowed from tribal cultures such as the Apache and many African peoples, focusing on their more barbaric and violent practices: raiding, torture, killing and enslavement. The orc factions themselves are entirely fictional.
- Individual orcs earn **fame and infamy** and **standing** (see [Unit Identity](../gameplay/unit-identity.md)).
- **Caste system:** orcs are divided into castes by type and standing in the tribe: leaders, warriors, skilled, laborers and slaves (see [Castes](../gameplay/castes.md)).
- **The economy runs on slave labor.** Slaves extract, haul, build and make basic tools. Warriors guard the stockpiles, police the slaves, raid other tribes and humans, and hunt. Warriors don't do manual labor unless the chieftain mandates it during a shortage, or the player assigns them.
- **Where slaves come from** (decided 2026-12-22): they're either born slaves, designated when pulled from a pit, or captured from other tribes and enslaved.
- **Slaves go unarmed** except in a revolt, a challenge or a duel, or when defending themselves (the last added 2026-12-28, see [Castes](../gameplay/castes.md#labor-rules)). In slave fights in the slave fighting pit they have only what they carry or can grab. Slaves planning to revolt steal and hide weapons (see [Slave Revolts](../gameplay/slave-revolts.md)).
- Orcs are pulled from the earth at [pits](../gameplay/orc-pits.md) (see [World & Setting](world.md)).
- **The chieftain duel** (decided 2026-12-22): declared outside of combat, with both warbands present and in line of sight of each other; both sides stand back while the chieftains fight ([Faction Conquest](../gameplay/faction-conquest.md#the-chieftain-duel-decided-2026-12-22)).

### Appearance and gear

- **Most orcs wear no armor.** They decorate themselves with **feathers, bones and paint**, each piece cosmetic, a bonus, or both.
- The armor they do have is the occasional piece **stolen from humans**, and later a few pieces of **bone** and **skulls**.
- ~~Their best material is obsidian: hard to gather and craft, but extremely durable and sharp once made into weapons.~~ Changed 2026-12-22: their best material is **obsidian**, rare and found only in volcanic areas. It's the sharpest orc material but brittle: an edge on wooden clubs and spears that breaks over time and must be reapplied. Otherwise they work with wood, stone and sharpened stone (see [Crafting & Materials](../gameplay/crafting-and-materials.md)).

## Orc factions

- **Constant war** (decided 2026-12-22): orc factions are always fighting one another, primarily by their nature, but also for power, pride, control, resources, pits and honor ([World & Setting](world.md)).
- **What happens to a defeated faction** (mechanics in [Faction Conquest](../gameplay/faction-conquest.md)):
  - **Subjugation:** when all of a faction's warriors are killed, its entire remaining population is enslaved.
  - **Confederation:** ~~when a faction's chieftain is defeated, either in 1-to-1 combat against the rival chieftain or by being slain in battle, the faction confederates with the victor.~~ Changed 2026-12-22: a faction whose chieftain is defeated, in a duel or in battle, can be confederated, unless strong warriors or captains resist. A faction is never confederated while its chieftain lives.
- **The player chooses a faction before starting** (decided 2026-12-22). Versus mode has a few basic orc factions; the story campaign has predefined orc and human factions.
- **What makes subfactions different** (decided 2026-12-22): playstyle, visuals and lore. Factions prioritize different units and may have starting bonuses, e.g. a higher rate of a specific trait in new orcs. Different types of warriors and weapons feed into each faction's playstyle once they're added.
- Subfactions: _to be defined._

## Human factions

- **Real smithing:** humans work iron, steel and alloys into weapons and armor. This is one of their main advantages over orcs (see [Crafting & Materials](../gameplay/crafting-and-materials.md#orcs-vs-humans)).
- **Slow growth** (decided 2026-12-22): human populations grow much more slowly than orcs', which is a disadvantage. Their advantages are technology and, for some, large stone walls and defenses. Details come with the human factions.
- **All human factions hate and despise orcs** (decided 2026-12-22). Some keep human and/or orc slaves. Among themselves, most use diplomacy and treaties rather than war.
- Subfactions: _to be defined._

## Open questions

- [ ] How many factions, and which one does the player start as? **The player chooses before starting; versus mode has a few basic orc factions, the story campaign predefined orc and human ones** (decided 2026-12-22). Still open: the number of factions.
- [ ] What makes a subfaction different: units, buildings, economy, playstyle, or only visuals and lore? **Playstyle, visuals and lore; unit priorities and starting bonuses** (decided 2026-12-22). Still open: the actual factions and their bonuses.
- [ ] Which specific cultures and aspects inspire each orc faction (social structure, rites of passage, dress, architecture, music)? **Broad ideas from tribal cultures such as the Apache and many African peoples, focusing on raiding, torture, killing and enslavement; the factions are fictional** (decided 2026-12-22). Still open: which aspects go to which faction.
- [x] Why are orc factions always at war: resources, pits, honor, a lost unity? **All of it: primarily their nature, but also power, pride, control, resources, pits and honor** (decided 2026-12-22).
- [x] Do humans get units differently from orcs (born/trained vs. mined from pits)? **Yes: humans grow much more slowly, offset by technology and walls; details later** (decided 2026-12-22).
- [ ] How do humans and orcs relate: war, trade, humans enslaved by orcs or the other way round? **Every human faction hates orcs; some keep human and/or orc slaves** (decided 2026-12-22). Still open: trade, and whether orcs enslave humans.
- [ ] Is there a cultural ritual around the chieftain duel (a challenge custom, witnesses, terms)? **Declared outside of combat, both warbands present and in sight; both sides stand back** (decided 2026-12-22). Still open: any further ceremony or terms.
- [ ] Where do slaves come from besides conquest: raids on other tribes, captured humans, weaklings born into it? **Born slaves, designated at the pit, or captured from other tribes** (decided 2026-12-22). Still open: whether orcs also enslave captured humans.

## Implementation notes

- **Factions and subfactions are data, not code:** a `Faction` `Resource` with an optional parent faction, a unit roster of `UnitType` resources, building set and visual theme. Adding a subfaction should mean adding data, not new scripts ([performance rule 7](../technical/performance.md#the-rules), Type Object pattern).
- Units share meshes and stats per type (Flyweight), which keeps memory and draw calls down as more factions are added.
- Factions can absorb each other, so a unit's faction reference must be changeable at runtime.
- **Built in Phase 2 scope 10 (2026-10-02):** `Faction` (`factions/faction.gd`) with `title`, `parent`, `color` and `roster`; the faction is on the unit (`Unit.faction`). Buildings and a visual theme come later. Two placeholder factions, `factions/green.tres` and `red.tres`, stand in until the factions are named.
- A starting bonus such as a higher rate of a trait is faction data read when a unit is created, not a per-unit check.

## Related

- [World & Setting](world.md)
- [Crafting & Materials](../gameplay/crafting-and-materials.md)
- [Castes](../gameplay/castes.md)
- [Slave Revolts](../gameplay/slave-revolts.md)
- [Faction Conquest](../gameplay/faction-conquest.md)
- [Unit Identity](../gameplay/unit-identity.md)
- [Unit Types](../gameplay/unit-types.md)
- [Performance](../technical/performance.md)
