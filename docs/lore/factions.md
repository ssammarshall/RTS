# Factions

**Status:** Idea

## Summary

The game will have multiple factions: **orc factions** and **human factions**, each with its own **subfactions**. The orc factions are constantly at war with each other.

## Orc culture

- **Built around warriors and strength.** Strength and a warrior's reputation carry the most weight in orc society.
- **Heavily inspired by Native American and African tribal societies.**
- Individual warriors earn **notoriety, fame and status** (see [Warrior Identity](../gameplay/warrior-identity.md)).
- **Caste system:** orcs are divided into castes by type, status and standing in the tribe: leaders, warriors, skilled orcs, and slaves/weaklings (see [Castes](../gameplay/castes.md)).
- **The economy runs on slave labor.** Slaves extract, haul, build and make basic tools. Warriors guard the stockpiles, police the slaves, raid other tribes and humans, and hunt. Warriors don't do manual labor unless there aren't enough slaves.
- **Slaves go unarmed** except in a revolt, a challenge or a duel. Slaves planning to revolt steal and hide weapons (see [Slave Revolts](../gameplay/slave-revolts.md)).
- Orcs are pulled from the earth at [pits](../gameplay/orc-pits.md) (see [World & Setting](world.md)).

### Appearance and gear

- **Most orcs wear no armor.** They decorate themselves with **feathers, bones and paint**.
- The armor they do have is made of **bones and skulls**, plus the occasional piece **stolen from humans**.
- Their best material is **obsidian**: hard to gather and craft, but extremely durable and sharp once made into weapons. Otherwise they work with wood, stone and sharpened stone (see [Crafting & Materials](../gameplay/crafting-and-materials.md)).

## Orc factions

- **Constant war:** orc factions are always fighting one another.
- **What happens to a defeated faction** (mechanics in [Faction Conquest](../gameplay/faction-conquest.md)):
  - **Subjugation:** when all of a faction's warriors are killed, its entire remaining population is enslaved.
  - **Confederation:** when a faction's chieftain is defeated, either in 1-to-1 combat against the rival chieftain or by being slain in battle, the faction confederates with the victor.
- Subfactions: _to be defined._

## Human factions

- **Real smithing:** humans work iron, steel, gold and other metals into weapons and armor. This is one of their main advantages over orcs (see [Crafting & Materials](../gameplay/crafting-and-materials.md#orcs-vs-humans)).
- Subfactions: _to be defined._

## Open questions

- [ ] How many factions, and which one does the player start as?
- [ ] What makes a subfaction different: units, buildings, economy, playstyle, or only visuals and lore?
- [ ] Which specific cultures and aspects inspire each orc faction (social structure, rites of passage, dress, architecture, music)?
- [ ] Why are orc factions always at war: resources, pits, honor, a lost unity?
- [ ] Do humans get units differently from orcs (born/trained vs. mined from pits)?
- [ ] How do humans and orcs relate: war, trade, humans enslaved by orcs or the other way round?
- [ ] Is there a cultural ritual around the chieftain duel (a challenge custom, witnesses, terms)?
- [ ] Where do slaves come from besides conquest: raids on other tribes, captured humans, weaklings born into it?

## Implementation notes

- **Factions and subfactions are data, not code:** a `Faction` `Resource` with an optional parent faction, a unit roster of `UnitType` resources, building set and visual theme. Adding a subfaction should mean adding data, not new scripts ([performance rule 7](../technical/performance.md#the-rules), Type Object pattern).
- Units share meshes and stats per type (Flyweight), which keeps memory and draw calls down as more factions are added.
- Factions can absorb each other, so a unit's faction reference must be changeable at runtime.
- **Built in Phase 2 scope 10 (2026-10-02):** `Faction` (`factions/faction.gd`) with `title`, `parent`, `color` and `roster`; the faction is on the unit (`Unit.faction`). Buildings and a visual theme come later. Two placeholder factions, `factions/green.tres` and `red.tres`, stand in until the factions are named.

## Related

- [World & Setting](world.md)
- [Crafting & Materials](../gameplay/crafting-and-materials.md)
- [Castes](../gameplay/castes.md)
- [Slave Revolts](../gameplay/slave-revolts.md)
- [Faction Conquest](../gameplay/faction-conquest.md)
- [Warrior Identity](../gameplay/warrior-identity.md)
- [Unit Types](../gameplay/unit-types.md)
- [Performance](../technical/performance.md)
