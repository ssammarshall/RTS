# Combat

**Status:** Idea (first version decided 2026-12-22: melee and ranged, damage minus armor, basic morale, RTS orders and stances, durability; who can loot, and passive units defending themselves, decided 2026-12-28; take captives moved to Phase 13, where challenges and duels are fought and carried bodies decided, and disease noted as a maybe, the same day)
**Roadmap phase:** 7; take captives in 13, trait-driven duels, slaves' challenges and punishments in 15, carried bodies in 17, injuries, disease, stealth, the other later commands and a complex damage model unscheduled ([next roadmap](../ROADMAP-NEXT.md))

## Summary

Health, damage, weapons and armor, fought both from the RTS view and in third person. Many later systems depend on combat: the chief's health pool, duels, [conquest](faction-conquest.md), [slave revolts](slave-revolts.md), fame and infamy, and the warrior caste's guarding, raiding and hunting.

## Design

What's already decided elsewhere:

- **Warriors are the combat caste** ([Castes](castes.md)). Slaves normally have no weapons.
- **Weapons and armor** come from [Crafting & Materials](crafting-and-materials.md). Obsidian is the sharpest orc material, but brittle. Humans have metal weapons and armor, which is one of their main advantages.
- **Most orcs have no armor**; what they have is stolen human pieces, and later bone pieces and skulls.
- **Tools can be used as weapons, but much less effectively.** This matters mostly for revolting slaves.
- **Third-person combat** for the player-controlled unit ([Camera & Control](camera-and-control.md)).
- The chief has a larger health pool, its presence raises morale and its death is a big blow to it ([Chief](chief.md)).

### Melee and ranged (decided 2026-12-22)

- **Both melee and ranged.** Magic may come later.

### Damage (decided 2026-12-22)

- **Start simple: weapon damage plus a strength bonus, minus armor.** Strength is each unit's own stat, added in this phase ([Unit Types](unit-types.md#stats-decided-2026-12-22)). A more complex model comes later.

### Challenges and duels (decided 2026-12-22)

- **A challenge is a claim to another's rank or position:** a slave challenges a warrior, or a warrior challenges the chieftain (only at similar or greater strength). A slave who formally challenges a warrior and beats it earns its freedom and becomes a warrior; attacking or killing a warrior without a proper challenge isn't a path to freedom, only revolting or escaping ([Castes](castes.md#changing-caste-decided-2026-12-22)). Slaves can be armed for a challenge.
- **A duel is between two units of the same or similar caste**, and comes from traits, fame and standing, e.g. an orc whose trait makes it jealous of, or likely to defy, a same-caste orc with higher perceived standing ([Unit Identity](unit-identity.md)). Trait-driven duels are mostly later content.
- **A chieftain against a rival chieftain is also a duel.** Losing it opens a faction to confederation but doesn't guarantee it ([Faction Conquest](faction-conquest.md), [Chief](chief.md#duels-and-succession-decided-2026-12-22)).
- **A slave's challenge to a warrior has to be fought in the [slave fighting pit](castes.md#the-slave-fighting-pit-decided-2026-12-28)** (decided 2026-12-28). Every other challenge and duel can be fought anywhere, but holding it in the pit gives bonuses.
- **Results change respect and control** (decided 2026-12-28, [Control & Respect](control-and-respect.md)): the chieftain and captains gain respect by winning duels, challenges and battles, and lose it by losing battles or refusing an equal or stronger challenger. Slaves losing challenges raise control over the slaves.

### Morale (decided 2026-12-22)

- **Every unit has morale.**
- **In combat:** once most of an attacking or defending force is defeated, the remaining units with the lowest morale or leadership break and flee.
- **In revolts:** the player culls the revolt's leaders and troublemakers to crush its morale ([Slave Revolts](slave-revolts.md#ending-a-revolt-decided-2026-12-22)).
- **Fleeing combat costs a warrior a lot of standing.**
- **The first version has basic morale only:** losing units break and flee. Later, runaway warriors can be killed, shamed or enslaved as punishment, or put through combat trials to win back their standing.

### Health and wounds (decided 2026-12-22)

- **The first version has slow natural healing only.**
- **Later, wounds come in types.** Flesh wounds heal over time on their own. Injuries (deep cuts, broken limbs) need a healer, a skilled job (possibly with magic or alchemy). Low health doesn't always mean injured, but does mean easier to kill. An orc isn't guaranteed to survive every injury; that depends on the player's investment in medicine. Surviving a grave injury disfigures an orc but raises its standing. Injuries can leave permanent or temporary negative traits.

### Third-person combat (decided 2026-12-22)

- **Ideally RTS-controlled units have the same variety of combat options** as a player-controlled unit, though a player-controlled one is more effective. Needs a lot of testing.

### RTS commands (decided 2026-12-22)

Inspired by Age of Empires and Total War.

- **Orders (first version):**
  - **Attack.**
  - **Attack-move:** walk to a point, fighting anything met on the way.
  - **Guard:** protect a unit, building or stockpile. Also covers warriors' stockpile guard duty.
  - **Fall back:** an ordered retreat, unlike fleeing from low morale.
- **Stances (first version):**
  - **Aggressive:** chase any enemy in sight.
  - **Defensive:** fight nearby enemies, then return to position. The default.
  - **Hold ground:** fight only what's in reach, never move.
  - **Passive:** ~~don't fight unless ordered~~ changed 2026-12-28: never start a fight unless ordered, but fight back when attacked, without chasing an attacker who runs away. Suits slaves.
- **Later, once stamina and ranged weapons work:** charge (a strong first hit at a stamina cost), patrol, a walk/run toggle, fire at will, skirmish (ranged units back away from melee), and take captives (beat enemies down instead of killing them). Changed 2026-12-28: take captives comes with raiding in Phase 13, ahead of the others.

### Durability (decided 2026-12-22)

- **Weapons wear out and break**, depending on their material tier ([Crafting & Materials](crafting-and-materials.md)). Obsidian edges break fastest.

### Death (decided 2026-12-22)

- **In the first version a dead orc's body stays for a while, then sinks into the ground** (in the lore, the earth swallows dead orcs: [World & Setting](../lore/world.md#the-corruption-decided-2026-12-22)).
- **Its gear drops to be looted** ([Crafting & Materials](crafting-and-materials.md)).
- **Any unit can loot gear directly from any pile,** whichever faction it belongs to (decided 2026-12-28). That includes slaves, who carry looted weapons but only equip them to defend themselves or to attack during a revolt ([Castes](castes.md#labor-rules)).
- **Haulers only collect from their own faction's piles** (decided 2026-12-28).
- Bones come only from humans and animals, later.
- **Later, bodies can be carried** (decided 2026-12-28, Phase 17). Orc bodies still sink on a timer unless they're brought to a [pit](orc-pits.md#how-pits-form-grow-and-end-decided-2026-12-28) to enhance it. Sunk bodies keep decomposing in the ground, and enough of them close together form a new pit.
- **Maybe: rites** for strong or respected warriors.

### Disease (maybe, 2026-12-28)

- **A maybe, for later.** The aim is a version that spreads, including from rotting corpses.
- **It hits humans harder than orcs.**
- **Design it with the related features:** injuries and healers, carried bodies, and humans.

## Open questions

- [x] Melee only, or ranged too (spears thrown, bows, slings)? **Both; magic maybe later** (decided 2026-12-22).
- [ ] Damage model: flat damage minus armor, weapon vs armor type bonuses, material tiers? **Weapon damage plus a strength bonus, minus armor, to start** (decided 2026-12-22). Still open: the actual numbers.
- [x] What's a **challenge** versus a **duel**? Who can issue them, and what do they decide besides chieftain confederation? **A challenge claims another's rank; a duel is between same-caste units, from traits, fame and standing** (decided 2026-12-22).
- [ ] Morale or fleeing? (Revolts end when the "main driving force" is eliminated, which suggests morale matters.) **Every unit has morale; once most of a force is beaten, the lowest-morale units flee** (decided 2026-12-22). Still open: the thresholds.
- [ ] Health regeneration, injuries, or healing? **Slow natural healing first; wound types, healers and disfigurement later** (decided 2026-12-22). Still open: the specifics of medicine.
- [ ] How is third-person combat controlled (attack, block, dodge)? How is it balanced against RTS-controlled units? **RTS units ideally get the same options, the player-controlled one is more effective** (decided 2026-12-22). Still open: the actual moves and controls.
- [x] RTS combat commands: attack-move, stances (aggressive / defensive / hold)? **Attack, attack-move, guard, fall back; aggressive, defensive (the default), hold ground and passive stances** (decided 2026-12-22).
- [x] Do weapons wear out in combat (durability)? **Yes, by material tier; obsidian edges break fastest** (decided 2026-12-22).
- [x] Death: do corpses stay, and are bones/skulls from the dead a source of armor? **Bodies stay a while, then sink into the ground; gear drops; bones only from humans and animals, later** (decided 2026-12-22).
- [ ] If disease is added, which corpses lie long enough to rot and spread it? Orc bodies sink on a timer; what happens to human and animal bodies isn't decided.

## Performance considerations

- **Battles are the worst case for performance:** many units switch to Full detail at once. The stress test needs a battle scenario (e.g. 250 vs 250) before this phase is done.
- **Target selection is a *think* task** using the [spatial partition](../technical/performance.md#spatial-partition). There are no per-unit `Area3D` aggro ranges.
- **Attack timing runs off the scheduler or animation events**, not per-unit `Timer`s.
- **Damage is applied as events,** and health bars and UI update on the event queue rather than every frame.
- **Morale breaks on events** (a force's losses counted as they happen), not by checking every unit each frame; slow healing is a rare think, not a per-frame tick.
- **Projectiles, hit effects and corpses are pooled.**
- **Disease (maybe) spreads by rolls** only for units near a sick one or a rotting corpse, through the spatial grid, on scheduled ticks.
- Far-away fights (Reduced/Dormant) can be resolved coarsely, e.g. damage per think tick without animations.

## Implementation notes

- `items/item_data.gd` already has `SWORD`, `SHIELD`, `SPEAR` types (to be moved to data in Phase 6).
- `units/components/inventory.gd` handles equipping.
- The RigidBody3D controller (Phase 0/2) gives physical feel for third-person combat and knockback.

## Related

- [Castes](castes.md)
- [Control & Respect](control-and-respect.md)
- [Crafting & Materials](crafting-and-materials.md)
- [Slave Revolts](slave-revolts.md)
- [Faction Conquest](faction-conquest.md)
- [Chief Unit](chief.md)
- [Unit Identity](unit-identity.md)
- [Unit Types](unit-types.md)
- [Orc Pits](orc-pits.md)
- [Performance](../technical/performance.md)
