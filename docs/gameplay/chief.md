# Chief Unit

**Status:** Idea
**Roadmap phase:** 9

## Summary

The tribe leader: a special unit with more actions and authority than regular units, and the natural anchor for formations and for third-person play.

## Design

- **Role:** tribe leader, with extra actions and authority.
- **Formations:** always assigned as leader when part of a [group formation](formations.md).
- **Player-controlled:** can give orders while the player is controlling the chief directly (see [Camera & Control Modes](camera-and-control.md)).
- **Visuals:** looks different from regular units.
- **Stats:** larger health pool and faster resource collection.
- **Duels:** a chieftain can fight a rival chieftain 1-to-1. A chieftain beaten in a duel or slain in battle means their faction confederates with the victor (see [Faction Conquest](faction-conquest.md)).
- Chieftains are warriors too, so they have [individual identity](warrior-identity.md) (traits, notoriety, status).

## Open questions

- [ ] Which extra actions and authorities, specifically? (rally/command nearby units, construct special buildings, unlock abilities…)
- [ ] What orders can the chief give in third-person, and how are they input?
- [ ] Only one chief at a time? What happens when the *player's* chief dies? (the faction is confederated = game over? succession?)
- [ ] How does someone become chieftain: highest status/notoriety, a challenge?
- [ ] Is the chief an orc? How does it fit the [world lore](../lore/world.md)?

## Performance considerations

- The chief is a [unit type](unit-types.md) with its own actions: data, not a subclass. The third-person controller only drives it while the player controls it.
- It can have a minimum [detail level](../technical/performance.md#simulation-detail-levels) (e.g. never Dormant) since the player tracks it closely, but it shouldn't be Full at all times.

## Implementation notes

- A `UnitType` resource with the chief's actions (see [Unit Types](unit-types.md); control tiers were dropped 2026-10-09)
- Resource collection speed ties into `units/jobs/gatherer.gd`
- The "larger health pool" needs [Combat](combat.md) (Phase 7), which comes before this phase.

## Related

- [Unit Types](unit-types.md)
- [Faction Conquest](faction-conquest.md)
- [Warrior Identity](warrior-identity.md)
- [Group Formations](formations.md)
- [Camera & Control Modes](camera-and-control.md)
- [World & Setting](../lore/world.md)
