# Slave Revolts

**Status:** Idea
**Roadmap phase:** Unplanned (needs [Combat](combat.md), Phase 7)

## Summary

Slaves can rise up. Before a revolt they steal and hide weapons, and **how many weapons they've smuggled limits how big the revolt's main force can be**. Warriors guarding stockpiles and policing slaves are the main defense.

## Design

### Planning: contraband

- Slaves planning a revolt **steal weapons and hide them** in stashes.
- Weapons stockpiles that nobody is guarding are the obvious target, which is why warriors [guard materials and police slaves](castes.md).
- **Slave masters** ([Castes](castes.md#slave-masters-described-2026-10-13)) set how fast and how often riots and revolts happen, along with how fast slaves work and how long they last.

### The uprising

- **Main force = armed slaves.** The number of stolen weapons usually sets the size of the revolt's main force.
- **Unarmed revolters use their tools as weapons**, to much lesser effect ([Combat](combat.md)).
- **Spreading:** the bigger a revolt gets, the more likely other slaves are to join, **up to a limit**.

### Ending a revolt

- **Not every slave has to be killed.**
- Once the **main driving force is mostly eliminated**, the remaining slaves can be **corralled and pacified**.

## Open questions

- [ ] **What triggers a revolt?** Slave-to-warrior ratio, treatment, overwork, a charismatic slave leader, nearby enemies?
- [ ] Can the player **find and seize stashes** before a revolt (searching, informants, policing patrols)?
- [ ] Is there warning before it starts (unrest level, missing weapons in storage)?
- [ ] What's the join chance curve and the cap? Does the chance depend on distance to the fighting?
- [ ] How much counts as "mostly eliminated"? A share of the main force, the revolt leader, morale?
- [ ] What does **corralled and pacified** mean in practice: a round-up command, a timer, units returning to work?
- [ ] What happens afterwards: punishment, lost productivity, higher unrest, escaped slaves forming a new faction?
- [ ] Do AI factions have revolts too, and can the player stir them up in enemy tribes?
- [ ] Do human factions' captives revolt the same way?

## Performance considerations

- **Theft and unrest are rare *think*-tick rolls**, not per-frame checks.
- **Stashes are small data records** (location + count), not scene nodes, until they're discovered or used.
- **Spreading uses the [spatial partition](../technical/performance.md#spatial-partition):** only slaves in cells near the revolt roll to join, on scheduled ticks.
- **A revolt is a battle,** with many units switching to Full detail at once. It falls under the combat battle stress scenario.
- "Main force eliminated" is a counter on the revolt (armed members alive), updated on death events.

## Implementation notes

- A `Revolt` data object: members, main force count, stashes, state (planning / active / collapsing).
- Revolting slaves temporarily change allegiance, so this uses the runtime faction swap from Phase 2.

## Related

- [Castes](castes.md)
- [Combat](combat.md)
- [Buildings & Construction](buildings-and-construction.md): stockpiles are stored per building, so they can be stolen from
- [Crafting & Materials](crafting-and-materials.md)
- [Factions](../lore/factions.md)
