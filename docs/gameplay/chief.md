# Chief Unit

**Status:** Idea (actions, third-person orders, succession and becoming chieftain decided 2026-12-22; exile, respect and losing slowly 2026-12-28)
**Roadmap phase:** 9; duels for confederation in 13, challenges to the chieftain, control and respect, and exile in 15 ([next roadmap](../ROADMAP-NEXT.md))

## Summary

The tribe's chieftain: a special unit with more actions and authority than regular units, and the natural anchor for formations and for third-person play.

## Design

### Who the chieftain is (decided 2026-12-22)

- **An orc:** the strongest, biggest and/or most intelligent of its tribe. The game starts with the chieftain already in command.
- **New chieftains** can come from a [pit](orc-pits.md), from another orc faction, or as an exile starting a new tribe.
- **One chieftain at a time.**
- Like nearly every unit, the chieftain has [individual identity](unit-identity.md): traits, fame and infamy, standing.

### Actions and authority (decided 2026-12-22)

- **Its presence raises morale**, and its death in combat at an enemy's hands is a big blow to the whole faction's morale ([Combat](combat.md)).
- **It promotes warriors to captains**, challenges rivals to duels, and sets **mandates**, e.g. warriors taking labor jobs during a shortage ([Castes](castes.md#labor-rules)).
- **Warriors respect it or don't** (decided 2026-12-28): the chieftain and each captain have their own respect, and together they hold control over the slaves ([Control & Respect](control-and-respect.md)). Warriors who don't respect it still follow orders, sometimes slowly, but may leave, plot against it or revolt.
- **It never does labor jobs**, skilled or unskilled: only warrior and chieftain jobs and actions ([Unit Types](unit-types.md)).
- **Formations:** always assigned as leader when part of a [group formation](formations.md).

### Orders in third person (decided 2026-12-22)

- **A chieftain or captain the player controls can select units and give commands** (see [Camera & Control Modes](camera-and-control.md)). Holding `Alt` brings up the mouse to select units, and a radial menu or a pop-up at the bottom of the screen lists the commands: **follow me**, **attack my target**, **hold here** and **fall back**.

### Look and stats

- **Visuals:** looks different from regular units.
- **Stats:** larger health pool. ~~Faster resource collection.~~ Dropped 2026-12-22: the chieftain does no labor jobs.

### Becoming chieftain (decided 2026-12-22)

- **By challenge:** a warrior of similar or greater strength can challenge the chieftain, and becomes chieftain if it wins. The previous chieftain is killed.
- **Reputation and standing** ([fame and infamy, standing](unit-identity.md)) play major parts before and after the challenge.
- **A respected captain with low respect for the chieftain** is a prime contender to split off and challenge (decided 2026-12-28, [Control & Respect](control-and-respect.md)).
- **Refusing an equal or stronger challenger** costs the chieftain respect (decided 2026-12-28).

### Duels and succession (decided 2026-12-22)

- **Duels:** a chieftain can fight a rival chieftain 1-to-1 ([Faction Conquest](faction-conquest.md)).
- ~~A chieftain beaten in a duel or slain in battle means their faction confederates with the victor.~~ Changed 2026-12-22: **a chieftain's death doesn't guarantee confederation**, for the player or the AI. If strong warriors or captains remain with the stats and traits to take over, they can try to defend the tribe against being confederated by force, and the winner should expect stragglers who refuse and fight back.
- **Exile** (decided 2026-12-28): a chieftain who loses a duel to a rival and survives can be exiled in shame, which ends its leadership. One beaten in an internal challenge is still killed.
- **The player's chieftain lost to an internal challenge:** the player carries on as the new chieftain.
- **The player's chieftain lost to an outside enemy:** the player needs a backup warrior ready to take command and resist confederation by force, and must have one ready before making a challenge that gets accepted.
- **With no chieftain**, the player can keep playing, but ~~gradually loses control of the tribe and its settlements~~ changed 2026-12-28: control and the warriors' respect both fall over time, and the revolts and splits that follow end in game over ([Control & Respect](control-and-respect.md)).

## Open questions

- [x] Which extra actions and authorities, specifically? (rally/command nearby units, construct special buildings, unlock abilities…) **Morale from its presence and a big loss at its death; promoting captains, challenging rivals to duels, setting mandates; no labor** (decided 2026-12-22).
- [ ] What orders can the chief give in third-person, and how are they input? **Hold `Alt` to select units; follow me, attack my target, hold here, fall back; captains can do it too** (decided 2026-12-22). Still open: a radial menu or a pop-up at the bottom of the screen.
- [x] Only one chief at a time? What happens when the *player's* chief dies? (the faction is confederated = game over? succession?) **One at a time, with succession; its death doesn't guarantee confederation; with no chieftain, control slips away until game over** (decided 2026-12-22).
- [ ] How does someone become chieftain: highest status/notoriety, a challenge? **A challenge by a warrior of similar or greater strength; the old chieftain is killed** (decided 2026-12-22). Still open: how reputation and standing play in, once those systems are built.
- [x] Is the chief an orc? How does it fit the [world lore](../lore/world.md)? **Yes: the strongest, biggest and/or most intelligent orc of its tribe, already in command when the game starts** (decided 2026-12-22).

## Performance considerations

- The chief is a [unit type](unit-types.md) with its own actions: data, not a subclass. The third-person controller only drives it while the player controls it.
- It can have a minimum [detail level](../technical/performance.md#simulation-detail-levels) (e.g. never Dormant) since the player tracks it closely, but it shouldn't be Full at all times.
- The morale its presence gives goes to units found near it through the spatial partition, on think, not through an `Area3D` around it.

## Implementation notes

- A `UnitType` resource with the chief's actions (see [Unit Types](unit-types.md); control tiers were dropped 2026-10-09)
- ~~Resource collection speed ties into `units/jobs/gatherer.gd`~~ (dropped 2026-12-22, no labor)
- The "larger health pool" needs [Combat](combat.md) (Phase 7), which comes before this phase.

## Related

- [Unit Types](unit-types.md)
- [Castes](castes.md)
- [Control & Respect](control-and-respect.md)
- [Faction Conquest](faction-conquest.md)
- [Unit Identity](unit-identity.md)
- [Group Formations](formations.md)
- [Camera & Control Modes](camera-and-control.md)
- [World & Setting](../lore/world.md)
