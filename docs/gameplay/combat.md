# Combat

**Status:** Idea
**Roadmap phase:** 7

## Summary

Health, damage, weapons and armor, fought both from the RTS view and in third person. Many later systems depend on combat: the chief's health pool, duels, [conquest](faction-conquest.md), [slave revolts](slave-revolts.md), notoriety, and the warrior caste's guarding, raiding and hunting.

## Design

What's already decided elsewhere:

- **Warriors are the combat caste** ([Castes](castes.md)). Slaves normally have no weapons.
- **Weapons and armor** come from [Crafting & Materials](crafting-and-materials.md). Obsidian is the best orc material. Humans have metal weapons and armor, which is one of their main advantages.
- **Most orcs have no armor**; what they have is bone, skulls, or stolen human pieces.
- **Tools can be used as weapons, but much less effectively.** This matters mostly for revolting slaves.
- **Duels and challenges:** 1-to-1 fights, including chieftain duels that decide [confederation](faction-conquest.md). Slaves can be armed for a challenge or a duel.
- **Third-person combat** for the player-controlled unit ([Camera & Control](camera-and-control.md)).
- The chief has a larger health pool ([Chief](chief.md)).

## Open questions

- [ ] Melee only, or ranged too (spears thrown, bows, slings)?
- [ ] Damage model: flat damage minus armor, weapon vs armor type bonuses, material tiers?
- [ ] What's a **challenge** versus a **duel**? Who can issue them, and what do they decide besides chieftain confederation?
- [ ] Morale or fleeing? (Revolts end when the "main driving force" is eliminated, which suggests morale matters.)
- [ ] Health regeneration, injuries, or healing?
- [ ] How is third-person combat controlled (attack, block, dodge)? How is it balanced against RTS-controlled units?
- [ ] RTS combat commands: attack-move, stances (aggressive / defensive / hold)?
- [ ] Do weapons wear out in combat (durability)?
- [ ] Death: do corpses stay, and are bones/skulls from the dead a source of armor?

## Performance considerations

- **Battles are the worst case for performance:** many units switch to Full detail at once. The stress test needs a battle scenario (e.g. 250 vs 250) before this phase is done.
- **Target selection is a *think* task** using the [spatial partition](../technical/performance.md#spatial-partition). There are no per-unit `Area3D` aggro ranges.
- **Attack timing runs off the scheduler or animation events**, not per-unit `Timer`s.
- **Damage is applied as events,** and health bars and UI update on the event queue rather than every frame.
- **Projectiles, hit effects and corpses are pooled.**
- Far-away fights (Reduced/Dormant) can be resolved coarsely, e.g. damage per think tick without animations.

## Implementation notes

- `items/item_data.gd` already has `SWORD`, `SHIELD`, `SPEAR` types (to be moved to data in Phase 6).
- `units/components/inventory.gd` handles equipping.
- The RigidBody3D controller (Phase 0/2) gives physical feel for third-person combat and knockback.

## Related

- [Castes](castes.md)
- [Crafting & Materials](crafting-and-materials.md)
- [Slave Revolts](slave-revolts.md)
- [Faction Conquest](faction-conquest.md)
- [Chief Unit](chief.md)
- [Performance](../technical/performance.md)
