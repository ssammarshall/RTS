# Control & Respect

**Status:** Idea (the two values, what changes them and what low values lead to decided 2026-12-28)
**Roadmap phase:** 15 ([next roadmap](../ROADMAP-NEXT.md#phase-15-control-respect-and-revolts))

## Summary

Two values say how well a tribe is held together. **Control** is the hold its chieftain and captains have on the slaves, and **respect** is what its warriors think of them. When either is low, the tribe starts to come apart: revolts, plots and splits.

## Design

### The two values (decided 2026-12-28)

- **Control** is how well the chieftain and captains hold the slaves.
- **Respect** is what warriors think of the chieftain and captains. Each of them has their own.
- **Both are tracked per [region](regions.md).**

### Control (decided 2026-12-28)

| Raises it | Lowers it |
|---|---|
| Strong [slave masters](castes.md#slave-masters-described-2026-10-13) | Overwork |
| Enough guards | New captives |
| Slaves losing [challenges](castes.md#changing-caste-decided-2026-12-22) | Hunger |
| Rebels strung up on [display](slave-revolts.md#afterwards-decided-2026-12-22) | Too few warriors |
| Events in the [slave fighting pit](castes.md#the-slave-fighting-pit-decided-2026-12-28) | Many warriors with low respect |

**As control falls,** slaves first work slower, then steal and hide weapons, then [revolt](slave-revolts.md).

### Respect (decided 2026-12-28)

| Raises it | Lowers it |
|---|---|
| Winning duels, challenges and battles | Refusing an equal or stronger challenger |
| Wins in the slave fighting pit | Warriors doing labor |
| Sharing food and loot | Losing battles |
| | Hunger |

**Warriors with low respect still follow orders, sometimes slowly.** They may also:

- quietly leave to form a faction of their own,
- plot a subfaction to challenge the chieftain, or
- revolt openly, with or without the slaves.

**Many warriors with low respect also lower control,** which can lead to slave revolts.

**A respected captain with low respect for the chieftain** is a prime contender to split off and challenge ([Chief](chief.md#becoming-chieftain-decided-2026-12-22)).

### With no chieftain (decided 2026-12-28)

- **Control and the warriors' respect both fall over time.** The revolts and splits that follow end the game ([Match Rules](match-rules.md#losing-decided-2026-12-28)).

## Open questions

- [ ] The numbers: how much each cause raises or lowers a value, and how fast.
- [ ] The thresholds: how low control is before slaves slow down, steal and revolt, and how low respect is before warriors slow down, leave, plot or revolt.

## Performance considerations

- **Changed by events, never polled:** a duel won, captives brought in, a warrior killed. Slow causes such as overwork and hunger are a rare think per region, read from counts and not by scanning units.
- **Few values:** one control value per faction in a region, and one respect value per leader there. Nothing is stored between pairs of units.
- **Effects are applied when a threshold is crossed,** not checked by every unit. Work speed is read from the region's value, and plots and theft are rare rolls on the scheduler.
- **A slow reaction to an order is a delay set once,** when the order is handed out.
- **[Simulated regions](regions.md#loaded-and-simulated-decided-2026-12-28)** keep both values, since neither needs units in the world.

## Implementation notes

- Nothing is built yet. It needs Phase 11's regions, Phase 13's standing, and [Combat](combat.md) (Phase 7) for duels, challenges and battles.
- `Faction.population` (`factions/faction.gd`) counts units per caste for the whole faction. "Too few warriors" needs those counts per region.

## Related

- [Castes](castes.md): slave masters, challenges and the slave fighting pit
- [Slave Revolts](slave-revolts.md)
- [Chief Unit](chief.md)
- [Faction Conquest](faction-conquest.md): breaking away, and refusing a duel
- [Combat](combat.md): challenges and duels
- [Unit Identity](unit-identity.md): standing, and the shame that lowers it
- [Regions](regions.md)
- [Match Rules](match-rules.md)
