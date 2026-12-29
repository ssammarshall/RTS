# Slave Revolts

**Status:** Idea (triggers, warnings, spreading, the end and the aftermath decided 2026-12-22; how control leads to a revolt 2026-12-28)
**Roadmap phase:** 15 ([next roadmap](../ROADMAP-NEXT.md); needs [Combat](combat.md), Phase 7)

## Summary

Slaves can rise up. Before a revolt they steal and hide weapons, and **how many weapons they've smuggled limits how big the revolt's main force can be**. Warriors guarding stockpiles and policing slaves are the main defense.

## Design

### What triggers a revolt (decided 2026-12-22)

- **Low control over the slaves, overwork, and slaves' negative traits.** Newly captured slaves and enslaved warriors are likelier to revolt ([Castes](castes.md#changing-caste-decided-2026-12-22)).
- **Control falls in steps** (decided 2026-12-28, [Control & Respect](control-and-respect.md)): slaves first work slower, then steal and hide weapons, then revolt. Overwork, new captives, hunger and too few warriors lower it; strong slave masters, enough guards, slaves losing challenges, displayed rebels and slave fighting pit events raise it.
- **Warriors with low respect** (decided 2026-12-28): many of them lower control too, and warriors who revolt openly may do it with the slaves.
- **A revolt doesn't need a leader**, but one raises its morale and strength. A leader arises in secret to start it, and only if it has leadership traits and good standing among the slaves.
- **Nearby enemies**, especially ones attacking the player, set off any revolt that was going to happen anyway.
- **A slave losing a challenge to a warrior raises control over the slaves**, who become less willing to revolt. Dying in the fight or being killed afterwards has the same effect; being strung up as an example until death lasts longer ([Castes](castes.md#changing-caste-decided-2026-12-22)).
- ~~The slave-to-warrior ratio and food come later.~~ Changed 2026-12-28: both count through control, as too few warriors and hunger.

### Planning: contraband

- Slaves planning a revolt **steal weapons and hide them** in stashes.
- Weapons stockpiles that nobody is guarding are the obvious target, which is why warriors [guard materials and police slaves](castes.md).
- **Slave masters** ([Castes](castes.md#slave-masters-described-2026-10-13)) set how fast and how often riots and revolts happen, along with how fast slaves work and how long they last.
- **Stashes can be found and seized before a revolt** (decided 2026-12-22), but it's difficult. Searching, informants and policing can stop a revolt before it starts, but need investment to work well (possibly a future [tech](tech.md), unit or building).
- **Warning signs** (decided 2026-12-22): weapons missing from storage and a rough unrest level, but never the exact moment.

### The uprising

- **Main force = armed slaves.** The number of stolen weapons usually sets the size of the revolt's main force.
- **Slaves carrying looted weapons equip them to attack** during a revolt (decided 2026-12-28, [Castes](castes.md#labor-rules)).
- **Unarmed revolters use their tools as weapons**, to much lesser effect ([Combat](combat.md)).
- **Spreading:** the bigger a revolt gets, the more likely other slaves are to join. Slaves closer to the fighting are likelier to join, adjusted by their traits. ~~Up to a limit~~: changed 2026-12-22, **there's no cap**. Instead, warriors limit the spread by capturing, corralling and separating slaves from the main revolt, which also makes its leaders and troublemakers easier to target.
- **Each slave reacts by its traits** (decided 2026-12-22): it flees the fighting and corrals itself, joins the fighting, or flees the settlement.
- **Slave masters and guards round up slaves automatically** and keep them apart from the revolting group. Every warrior nearby kills any attacking slave near it. Units don't go back to work until the situation is under control.

### Ending a revolt (decided 2026-12-22)

- **Not every slave has to be killed.**
- ~~Once the main driving force is mostly eliminated, the remaining slaves can be corralled and pacified.~~ Changed 2026-12-22: **a revolt ends when its morale is crushed**, even if its leader survives. Killing its leaders and troublemakers is the main way to crush it ([Combat](combat.md)).
- Some slaves flee as the revolt dies down, or as soon as it starts if their morale or leadership traits are bad enough.
- **A surviving leader tries to escape**, and its standing among the slaves falls.

### Afterwards (decided 2026-12-22)

- **Escaped slaves:** a big enough group can form its own faction, or join a nearby rival. Escaped slaves who are caught can be put back to work, or killed for control bonuses.
- **The remaining slaves work as before**, unless too many slaves got away or too many warriors died. Then they start plotting the next revolt and/or escape, which lowers productivity for a time.
- **Revolting slaves captured alive can be strung up on display**, which raises control (decided 2026-12-28) and the other slaves' productivity for a while. The bonus fades some time after the displayed slaves have died.

### Other factions (decided 2026-12-22)

- **AI factions have revolts too**, and the player can stir them up in enemy tribes.
- Human factions' captives come later, with the human factions.

## Open questions

- [x] **What triggers a revolt?** Slave-to-warrior ratio, treatment, overwork, a charismatic slave leader, nearby enemies? **Low control, overwork and negative traits; a secret leader helps; nearby enemies set it off** (decided 2026-12-22).
- [x] Can the player **find and seize stashes** before a revolt (searching, informants, policing patrols)? **Yes, but it's difficult and needs investment** (decided 2026-12-22).
- [x] Is there warning before it starts (unrest level, missing weapons in storage)? **Missing weapons and a rough unrest level, never the exact moment** (decided 2026-12-22).
- [ ] What's the join chance curve and the cap? Does the chance depend on distance to the fighting? **No cap; closer slaves are likelier to join, adjusted by traits** (decided 2026-12-22). Still open: the actual chances.
- [ ] How much counts as "mostly eliminated"? A share of the main force, the revolt leader, morale? **It ends when its morale is crushed, even if the leader survives** (decided 2026-12-22). Still open: the exact morale threshold.
- [x] What does **corralled and pacified** mean in practice: a round-up command, a timer, units returning to work? **Slaves react by their traits; slave masters and guards round them up automatically; work resumes once it's under control** (decided 2026-12-22).
- [x] What happens afterwards: punishment, lost productivity, higher unrest, escaped slaves forming a new faction? **Escapees can form a faction or join a rival; lost productivity only after a costly revolt; captives strung up on display** (decided 2026-12-22).
- [x] Do AI factions have revolts too, and can the player stir them up in enemy tribes? **Yes to both** (decided 2026-12-22).
- [ ] Do human factions' captives revolt the same way? Later; it will probably depend on the human faction and the type of slaves it owns (2026-12-22).

## Performance considerations

- **Theft and unrest are rare *think*-tick rolls**, not per-frame checks.
- **Stashes are small data records** (location + count), not scene nodes, until they're discovered or used.
- **Spreading uses the [spatial partition](../technical/performance.md#spatial-partition):** only slaves in cells near the revolt roll to join, on scheduled ticks.
- **A revolt is a battle,** with many units switching to Full detail at once. It falls under the combat battle stress scenario.
- A revolt's morale is a value on the revolt, changed on events (a leader or troublemaker killed, members lost), never polled.

## Implementation notes

- A `Revolt` data object: members, main force count, leader, morale, stashes, state (planning / active / collapsing).
- Revolting slaves temporarily change allegiance, so this uses the runtime faction swap from Phase 2.

## Related

- [Control & Respect](control-and-respect.md)
- [Castes](castes.md)
- [Combat](combat.md)
- [Faction Conquest](faction-conquest.md)
- [Buildings & Construction](buildings-and-construction.md): stockpiles are stored per building, so they can be stolen from
- [Crafting & Materials](crafting-and-materials.md)
- [Tech](tech.md): searching for stashes and informants
- [Factions](../lore/factions.md)
