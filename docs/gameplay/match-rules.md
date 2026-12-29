# Match Rules

**Status:** Idea (winning and losing decided 2026-12-28)
**Roadmap phase:** 12; conquest outcomes from 13, losing slowly from 15, orcs against humans from 18 ([next roadmap](../ROADMAP-NEXT.md#phase-12-enemy-ai-and-match-rules))

## Summary

How a match is won and lost. Until humans exist, the last orc tribe standing wins. Once they arrive, it's orcs against humans.

## Design

### Winning (decided 2026-12-28)

- **Until humans exist, the last tribe standing wins:** every rival is subjugated, confederated or destroyed ([Faction Conquest](faction-conquest.md)).
- **Before Phase 13,** which brings subjugation and confederation, a tribe is out once all its warriors are dead.
- **From Phase 18, orcs win by wiping out all humans, and humans by wiping out all orcs.** Each side has sub-objectives:
  - Orcs confederate and control other tribes.
  - Humans try to form alliances.

### Losing (decided 2026-12-28)

- **At once,** with no warriors and no settlements.
- **Slowly,** with no chieftain: the player keeps playing, but control and the warriors' respect both fall over time, and the revolts and splits that follow end in game over ([Chief](chief.md#duels-and-succession-decided-2026-12-22)). This needs Phase 15's [control and respect](control-and-respect.md).

## Open questions

- [ ] Do tribes that form during a match count as rivals to beat? Escaped slaves, breakaway confederates and exiled chieftains can all found one ([Slave Revolts](slave-revolts.md#afterwards-decided-2026-12-22), [Faction Conquest](faction-conquest.md#breaking-away-decided-2026-12-22), [Chief](chief.md#who-the-chieftain-is-decided-2026-12-22)).
- [ ] Does a living chieftain count as a warrior here? [Castes](castes.md#castes-and-their-work) has leaders and warriors apart.
- [ ] From Phase 18, do all orc tribes win together, and how does that fit them always being at war with each other ([Factions](../lore/factions.md#orc-factions))?

## Performance considerations

- **Counters changed by events, never scans:** a tribe's warriors and settlements are counted as they're gained and lost, and the rules are checked when a count reaches zero.

## Implementation notes

- `Faction.population` (`factions/faction.gd`) already counts a faction's units per caste, but only units in the world. Units in [simulated regions](regions.md#loaded-and-simulated-decided-2026-12-28) have to count too, or a tribe would look dead when its region unloads.

## Related

- [Faction Conquest](faction-conquest.md)
- [Chief Unit](chief.md)
- [Control & Respect](control-and-respect.md)
- [Settlements & Territory](settlements-and-territory.md)
- [Regions](regions.md)
- [Castes](castes.md)
- [Factions](../lore/factions.md)
- [World & Setting](../lore/world.md)
