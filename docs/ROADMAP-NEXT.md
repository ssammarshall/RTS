# Next Roadmap

The phases after the [initial gameplay roadmap](ROADMAP.md), from Phase 11 on. **Nothing here is built until the initial roadmap is done.** The order is decided (2026-12-28), but the features are still ideas: each one is designed in its feature doc, and its open questions answered, before it's built.

_Started: 2026-12-22. Restructured into phases: 2026-12-28_

## How to read this

Each item gives, in order:

- **Size, a rough estimate** made before any design. **S:** about one scope of an initial roadmap phase. **M:** two or three scopes. **L:** four or more.
- **Core or maybe.** Core items are in the phase plan decided 2026-12-28, or that plan can't work without them. Maybe items are marked so in the plan, wait for a measurement, or are older ideas the plan doesn't name, placed where they fit.
- **Needs:** what has to exist first. Everything needs the initial roadmap, so its phases are named only where an item builds directly on one.
- **Performance,** where an item could touch many units or the whole map. [The performance rules](technical/performance.md#the-rules) apply to every item, noted or not.

## Phases

```
FOUNDATION   11 World foundation → 12 Enemy AI & match rules
                                     │
TRIBES       13 Settlements, conquest & identity → 14 Food → 15 Control, respect & revolts
                                     │
MAIN MODE    16 ★ Versus mode
                                     │
EXPANSION    17 Pits, corruption & tech → 18 Humans

AFTER        Magic, dark lords, story campaign
```

---

### Phase 11: World foundation
**Docs:** [Regions](gameplay/regions.md), none yet for its other features; builds on [Performance](technical/performance.md), [NavGrid](technical/nav-grid.md), [Heightmap](technical/heightmap.md), [Units](technical/units.md) and [Spatial Grid](technical/spatial-grid.md) · **Status:** Idea

**Goal:** a world bigger than one map, which can be saved, explored, paused and sped up, before the systems that depend on it are built.

- [ ] **Border test** · S · core · needs: Phase 5's hauling and Phase 7's battle stress tests
  - Measure early what it costs to have neighboring regions loaded near a border. The result shapes everything else in this phase.
  - Performance: this item is the measurement. Known so far: even Dormant units cost something (2,500 gatherers add ~0.7 ms per step), and a navigation map build takes ~0.8 s on a worker thread and checks each free tile-border edge against every other, so it grows faster than the number of tiles.
- [ ] **Regions** · L · core · needs: the border test
  - The world is split into regions that feel seamless, with the neighbors loaded near a border. A zoomed-out view of the whole map lets the player pick a region to enter.
  - Performance: the code assumes one map (`Map.current`, one `NavGrid`, one heightmap). Loading a region has to be spread over frames, as spawning is.
- [ ] **Simulated regions** · L · core · needs: regions
  - Regions that aren't loaded carry on without units in the world: plain units become totals, and notable units stay individuals.
  - Performance: a simulated region is data with no nodes and no per-unit work. ~~It's advanced by a rare think.~~ Changed 2026-12-28: its output is worked out from rates and time away, and recalculated on events. Turning it into units and back goes through the spawn queue and the pool.
- [ ] **Save and load** · L · core · needs: regions, simulated regions
  - Comes this early so every later system adds its own saved data as it's built.
  - Performance: a save covers every unit's job, load, claims and reservations. Copy the state in a bounded time, then write it on a worker thread.
- [ ] **Fog of war** · M · core · needs: regions
  - There from the start of a game.
  - Performance: visibility is a coarse grid per faction, changed when a unit enters another cell. No per-unit vision areas, and no redrawing of the whole map every frame.
- [ ] **Minimap** · M · core · needs: regions, fog of war
  - Performance: one texture redrawn a few times a second from the grids and the heightmap, not a node per unit.
- [ ] **Pause and game speed** · S · core · needs: nothing new
  - `Esc` is free for a pause menu ([Camera & Control](gameplay/camera-and-control.md#phase-3)).
  - Performance: faster speeds multiply the cost of the simulation. More steps are limited by the cap of 2 per frame, and longer steps would put walking out of time with the scheduler, which counts ticks.

**Open questions:** in [Regions](gameplay/regions.md#open-questions).

### Phase 12: Enemy AI and match rules
**Docs:** [Match Rules](gameplay/match-rules.md), none yet for its other features; [Factions](lore/factions.md), [Chief](gameplay/chief.md) · **Status:** Idea

**Goal:** rival orc tribes that play the same game as the player, and a match that can be won or lost.

- [ ] **Rival tribes on screen** · L · core · needs: Phases 5–10
  - Rival orc tribes, constantly at war with each other, that build, fight and expand.
  - Performance: one scheduled think per tribe for its decisions, not one per unit. Its units use the same jobs, auto-sort and logistics board as the player's; each faction already has its own.
- [ ] **Rival tribes off screen** · L · core · needs: rival tribes on screen, Phase 11's simulated regions
  - They keep building, fighting and expanding in regions that aren't loaded.
  - Performance: battles and growth are worked out from totals and notable units, never plain unit by plain unit. How off-screen fights resolve is open in [Regions](gameplay/regions.md#open-questions).
- [ ] **Win and loss** · S · core · needs: rival tribes on screen
  - The last tribe standing wins, and until Phase 13 a tribe is out once all its warriors are dead (decided 2026-12-28, [Match Rules](gameplay/match-rules.md)). Phase 18 changes it to orcs against humans.
  - Performance: counters changed by events (a warrior or chieftain dies, a tribe falls), never scans.
- [ ] **Difficulty** · S · core · needs: rival tribes on screen
  - Settings as data.

**Open questions:** Do rival tribes see through the fog of war? More in [Match Rules](gameplay/match-rules.md#open-questions).

### Phase 13: Settlements, conquest and identity
**Docs:** [Settlements & Territory](gameplay/settlements-and-territory.md), [Faction Conquest](gameplay/faction-conquest.md), [Unit Identity](gameplay/unit-identity.md), [Combat](gameplay/combat.md) · **Status:** Idea

**Goal:** start as a warband, take settlements from other tribes, and lead orcs who are individuals.

- [ ] **Names** · S · core · needs: nothing new
  - Generated from a pool, changeable by the player, with titles for great feats.
- [ ] **Traits** · M · core · needs: Phase 6's unit stats
  - Performance: shared data that units reference by ID. Changed stats are worked out once and cached.
- [ ] **Fame, infamy and standing** · M · core · needs: Phase 7, names, traits
  - Performance: changed by events (a battle or duel won), never polled.
- [ ] **Unit inspection** · S · core · needs: names, traits, fame and standing
  - Click any unit for its stats, traits and infamy, partly hidden for other factions until learned.
- [ ] **Warband start** · M · core · needs: Phases 7 and 9, the cart from Phase 5
  - A chieftain, warriors, and slaves pulling a cart. Scouting for a first pit is the other start, in Phase 16.
- [ ] **Claims** · M · core · needs: Phase 12's rival tribes
  - Brings in the settlement itself: which buildings and units belong to it, and the area it claims, which grows with it. No faction can build a settlement in another's claim.
  - Performance: placement checks a claim every frame while placing, so claims are data on a grid, changed by events.
- [ ] **Subjugation** · M · core · needs: Phase 12's rival tribes
  - All warriors dead: everyone left is enslaved, or flees if nobody is there to round them up.
  - Performance: hundreds of units can change faction and caste at once, so it's spread over ticks.
- [ ] **Confederation** · M · core · needs: Phases 7 and 9 (duels, captains), traits
  - The chieftain beaten in a duel or slain, unless its warriors resist. How respect affects refused challenges waits for Phase 15.
  - Performance: spread over ticks, as for subjugation.
- [ ] **Capturing settlements** · M · core · needs: claims, subjugation, confederation
  - One at a time, under the conquest rules, with enough warriors present.
- [ ] **Raiding** · M · core · needs: Phase 7, Phase 12's rival tribes
  - Raids on other tribes for materials and slaves; humans join the targets in Phase 18.
  - Includes the **take captives** order: beat enemies down instead of killing them (moved here from the later combat commands, decided 2026-12-28).
  - Performance: a raid is a battle, covered by Phase 7's battle stress test.

### Phase 14: Food
**Docs:** none yet for food; [Unit Types](gameplay/unit-types.md#livestock--animals), [Unit Identity](gameplay/unit-identity.md#status-decided-2026-12-22), [Castes](gameplay/castes.md) · **Status:** Idea

**Goal:** every unit has to eat, and how a tribe feeds itself shapes how it plays.

**Decided 2026-12-28:** orcs mainly hunt, and can eat most animals and humans. Humans use livestock and farming, which arrive with them in Phase 18.

- [ ] **Animals** · M · core · needs: nothing new
  - Unit types with a few actions of their own. They can be selected and followed but never controlled.
  - Performance: they count toward the 3,000 units and use the same detail levels. Grazing and wandering are thinks.
- [ ] **Hunting** · M · core · needs: animals, Phase 7
  - Warriors hunt for meat, the orcs' main food. Human meat waits for Phase 18.
  - Performance: finding prey is a spatial grid query on a think.
- [ ] **Livestock** · M · core · needs: animals
  - Kept for food and labor, such as pulling carts. The player's units interact with them to direct them.
- [ ] **Mounts, war beasts and guard animals** · L · maybe · needs: animals, Phase 7
- [ ] **Daily needs** · M · core · needs: hunting
  - Every unit needs a base amount of food a day. Meat covers part of a tribe's upkeep.
  - Performance: worked out per settlement from its caste counts on a rare think, not per unit.
- [ ] **Rations by caste** · S · core · needs: daily needs
  - A menu sets how much food each caste gets.
- [ ] **Hunger and starvation** · M · core · needs: daily needs, unit status
  - Underfed units get temporary debuffs, then starve to death. Well-fed units get no bonus unless they eat something specific (to be determined).
  - Performance: a whole caste can go hungry at once, so its effects are spread over ticks.
- [ ] **Unit status** · S · core · needs: Phase 13's identity
  - Conditions such as hungry and tired. Injured waits for the injuries in [Unscheduled](#unscheduled).
  - Performance: changed by events, with the unit's stats cached until its status changes.
- [ ] **Separate food supplies and eating places by caste** · M · maybe · needs: rations by caste
  - For example, slaves apart from warriors.
  - Performance: thousands of units walking to meals is a second hauling economy. Dormant units have to eat without walking.
- [ ] **Food variety** · M · maybe · needs: rations by caste
  - Different nutritional benefits, assigned to castes or to individuals (the chieftain, a famous warrior).
- [ ] **Spoilage** · S · maybe · needs: daily needs
  - Performance: worked out per stockpile when it's read, not ticked per item.

### Phase 15: Control, respect and revolts
**Docs:** [Control & Respect](gameplay/control-and-respect.md), [Castes](gameplay/castes.md), [Slave Revolts](gameplay/slave-revolts.md), [Unit Identity](gameplay/unit-identity.md#standing-decided-2026-12-22), [Chief](gameplay/chief.md), [Faction Conquest](gameplay/faction-conquest.md#breaking-away-decided-2026-12-22), [Combat](gameplay/combat.md#challenges-and-duels-decided-2026-12-22) · **Status:** Idea

**Goal:** a tribe has to be held together. Weak control or lost respect brings challenges, revolts and splits.

- [ ] **Control and respect** · L · core · needs: Phase 11's regions, Phase 13's standing
  - Two values, tracked per region: how well the chieftain and captains hold the slaves, and what warriors think of the chieftain and each captain (decided 2026-12-28, [Control & Respect](gameplay/control-and-respect.md)).
  - Low control slows work, then brings theft and hidden weapons, then a revolt. Warriors with low respect still follow orders, sometimes slowly.
  - With no chieftain both fall over time, until revolts and splits end the game.
  - Includes shame, which can lower a unit's rank and caste, and its fame and infamy after a defeat.
  - Performance: changed by events and stored per region, one control value per faction and one respect value per leader, never worked out between every pair of units.
- [ ] **Slave masters** · M · core · needs: control and respect
  - Performance: a master's effect is applied to its group of slaves when the group changes, not to each slave every think.
- [ ] **Caste changes** · M · core · needs: Phase 6's castes, Phase 7's challenges
  - Slave to warrior by challenge, and warriors enslaved.
- [ ] **Brand marks** · S · core · needs: caste changes
  - A brand scar and white chalk mark slaves.
  - Performance: most units are slaves, so the marks can't add a draw call each or a new shader variant mid-game.
- [ ] **Slave fighting pit** · M · core · needs: caste changes, control and respect, Phase 13's traits
  - A building where slave fights entertain non-slaves. A slave's challenge to a warrior has to be fought in it, and stays the only way for a slave to become one; fights between slaves never promote (decided 2026-12-28, [Castes](gameplay/castes.md#the-slave-fighting-pit-decided-2026-12-28)).
  - Other duels and challenges can be fought anywhere, but holding one here gives bonuses: control and respect for a chieftain who wins, and a possible positive trait for a winner with an audience.
- [ ] ~~**Promotion by direct selection**~~ Dropped 2026-12-28: the player can set up a challenge but can't skip it.
- [ ] **Challenge effects** · S · core · needs: control and respect, the slave fighting pit
  - A slave losing a challenge raises control over the slaves, more so if it's killed or strung up afterwards.
- [ ] **Trait-driven duels** · M · core · needs: Phase 13's traits, fame and standing
  - Duels between same-caste orcs.
  - Performance: a rare roll for units with the right traits, using the spatial grid, not a check between every pair.
- [ ] **Deeper chieftain duels** · M · maybe · needs: Phase 13's confederation, control and respect
  - How, when, where and how often they happen, and whether they end in confederation or continued conflict.
- [ ] **Slave revolts** · L · core · needs: control and respect, slave masters
  - Stolen and hidden weapons, spreading, rounding up and the aftermath. The slave-to-warrior ratio and food count through control: too few warriors and hunger lower it (decided 2026-12-28). Meat lowers the risk (Phase 14).
  - Performance: a revolt is a battle that starts all at once, with many units turning Full. Spreading only rolls for slaves near it, on scheduled ticks.
- [ ] **Warrior plots** · M · core · needs: control and respect
  - Mutiny and civil war when respect is low: warriors quietly leave to form a faction, plot a subfaction to challenge the chieftain, or revolt openly, with or without the slaves (decided 2026-12-28).
  - A respected captain with low respect for the chieftain is a prime contender to split off and challenge.
  - Performance: as for slave revolts.
- [ ] **Breakaways** · M · core · needs: Phase 13's confederation, control and respect
  - Confederates split off, overthrow the chieftain or re-form their old faction.
- [ ] **Exiled chieftains** · M · core · needs: Phase 13's confederation, breakaways
  - Only a chieftain who loses a duel to a rival and survives can be exiled, in shame; one beaten in an internal challenge is still killed. Exile ends its leadership, so its tribe can be confederated (decided 2026-12-28).
  - It may found a new orc subfaction elsewhere.
- [ ] **Punishments and combat trials** · M · maybe · needs: control and respect
  - For warriors who flee a battle.

**Open questions:** How does a breakaway or a warrior plot differ from a slave revolt in practice? Numbers and thresholds are in [Control & Respect](gameplay/control-and-respect.md#open-questions).

### Phase 16: Versus mode ★ the main mode
**Docs:** none yet for its features; [World & Setting](lore/world.md#story-decided-2026-12-22), [Settlements & Territory](gameplay/settlements-and-territory.md#starts-decided-2026-12-22), [Orc Pits](gameplay/orc-pits.md#population-cap-decided-2026-12-22), [Factions](lore/factions.md) · **Status:** Idea

**Goal:** the game's main mode, playable from the menu to a win or a loss on a new map every time. "Versus mode" is a working name.

- [ ] **Random maps** · L · core · needs: Phase 11's regions
  - Performance: terrain, heightmap and navmesh are all made at load, so loading time grows with the map. Generate on worker threads.
- [ ] **Resources and map features** · M · core · needs: random maps
  - Where trees, stone, obsidian, animals and pits go.
  - Performance: thousands of trees and props can't be a node each unless Phase 5's tree measurements allow it.
- [ ] **Starts** · M · core · needs: random maps, Phase 13's warband start
  - The warband start, or scouting in from the map edge for a first pit. More types may follow, such as a caravan or a camp with a pit and few warriors.
- [ ] **Match setup menu** · M · core · needs: starts, Phase 12's difficulty
  - The player picks the mode, settings and faction before starting.
- [ ] **Population cap** · S · core · needs: the match setup menu
  - Performance: the cap keeps a match within the 3,000-unit target, so it has to count every tribe's units.
- [ ] **A few basic orc factions to choose from** · M · core · needs: the factions named and designed
- [ ] **Tutorial** · M · core · needs: the match setup menu
- [ ] **Audio** · M · core · needs: nothing new
  - Performance: hundreds of units can make a sound at once. Pool the players and cap how many sounds play.

**Open questions:** How many orc factions, and what sets them apart?

### Phase 17: Pits, corruption and tech
**Docs:** [Tech](gameplay/tech.md), [Orc Pits](gameplay/orc-pits.md), [World & Setting](lore/world.md#the-corruption-decided-2026-12-22), [Buildings & Construction](gameplay/buildings-and-construction.md) · **Status:** Idea

**Goal:** pits become living places to feed, fight over and lose, and tribes improve through tech.

- [ ] **Tech system** · L · core · needs: Phase 6
  - Upgrades across various areas, such as pit building upgrades that lower average casualties or speed up extraction.
  - A tech becomes available once its requirements are met, then is learned with resources and skilled orcs' time at the building it belongs to. Knowledge is faction-wide; physical improvements are paid for per building (decided 2026-12-28, [Tech](gameplay/tech.md)).
  - Performance: a learned tech changes values stored on the faction once, and a physical improvement changes its building's. Never the types, which every faction shares. Units don't look up techs every think.
- [ ] **Tech menu** · S · core · needs: the tech system
  - To view and manage tech. Until then, techs are learned from their building's own menu (decided 2026-12-28).
- [ ] **Carrying bodies** · M · core · needs: Phase 7's corpses
  - Performance: bodies become loads, so after a battle hundreds may need hauling. They stay pooled, and orc bodies still sink on a timer unless brought to a pit to enhance it (decided 2026-12-28).
- [ ] **Burial rites** · S · maybe · needs: carrying bodies
  - Burying chieftains, or strong or respected warriors, improves a pit.
- [ ] **Pit depletion** · S · core · needs: Phase 10
  - Pulling out too many orcs too quickly depletes a pit. Small pits can be fully depleted and become unusable; large ones only slow down. A nearly depleted pit gives next to no orcs and refills very slowly (decided 2026-12-28, [Orc Pits](gameplay/orc-pits.md#how-pits-form-grow-and-end-decided-2026-12-28)).
  - Performance: refilling is worked out from rates and time, not ticked.
- [ ] **Pit growth** · M · core · needs: pit depletion, Phase 7's corpses
  - Pits grow and shrink. Natural growth is extremely slow, and neglect never closes a pit. ~~New ones form where many orcs have died; only orc deaths and blood can create them.~~ Changed 2026-12-28: new, shallow ones form where enough orc bodies decompose close together, sunk ones included. Blood only enhances a pit.
  - Performance: bodies are counted per map cell where they sink, not by searching for them.
- [ ] **Pit cultivation** · M · core · needs: the tech system, pit growth, carrying bodies
  - Feeding and cultivating, unlocked by tech, is the main way to grow a pit's size and output (decided 2026-12-28).
  - ~~Pits are created and sustained by orc blood~~ Orc bodies create pits and orc blood enhances them (changed 2026-12-28), with human blood only a supplement (from Phase 18).
- [ ] **Pit types** · M · core · needs: Phase 10
  - Blightpit, Ironpit and Deeppit, each with its own slave, warrior and elite ratios. A new pit's type depends on its location and which orcs died (decided 2026-12-28).
- [ ] **Bloodpits** · S · core · needs: pit types, pit growth
  - ~~Temporary pits triggered by a nearby battle or a sacrifice.~~ Changed 2026-12-28: lasting pits that form on a battlefield, where the blood is, or where enough orcs are sacrificed close together.
- [ ] **Pit dangers** · S · core · needs: Phase 10
  - Pits swallow units that try to cross them.
  - Performance: the pit finds units on it through the spatial grid on its own think. Paths should avoid pits without a check per unit.
- [ ] **Extraction losses** · S · core · needs: Phase 10
  - Slaves can be lost while pulling orcs out.
- [ ] **Auto-assigned castes** · S · core · needs: Phase 6's laborers, Phase 15's caste changes
  - An option per pit puts new orcs into a caste by set criteria. Slaves need less food but have very limited potential; laborers need more food but can become skilled; warriors can be enslaved on the spot.
- [ ] **Spreading corruption** · L · core · needs: pit growth
  - It spreads and kills nearby plants. Barren land, rock and water stop it, so terrain is a natural barrier.
  - Corrupted land grows stronger orcs but kills forests and scares off animals, so feeding a pit costs wood and food nearby.
  - Performance: it can cover the whole map. A coarse grid with only the edge cells advanced, a few per think, and dead trees changed in batches.
- [ ] **Fire** · L · core · needs: spreading corruption (for burning pits)
  - Lumber, wood and planks can burn and be destroyed, whether built or not. Fire brings the simple burning and destruction of finished buildings it needs; damage by tool and material stays in [Unscheduled](#unscheduled) (decided 2026-12-28).
  - Burned pits let the land slowly recover, which gives humans a reason to attack them. Only fire destroys a large pit (decided 2026-12-28).
  - Performance: fire is a state per building or map cell that spreads on thinks, with pooled effects. Many buildings lost at once re-bake many navmesh tiles, so removals are batched.

### Phase 18: Humans
**Docs:** [Factions](lore/factions.md#human-factions), [Crafting & Materials](gameplay/crafting-and-materials.md), [Faction Conquest](gameplay/faction-conquest.md#human-factions-later), [Castes](gameplay/castes.md) · **Status:** Idea

**Goal:** humans arrive as the orcs' common enemy, first as one camp and then as full factions.

- [ ] **One simple hostile camp** · M · core · needs: Phase 12's enemy AI
  - Villagers and guards who fight orcs, with no economy yet.
- [ ] **Full human factions** · L · core · needs: the simple camp, Phase 13, Phase 14
  - Playable, with their own rosters, buildings and ranks. They grow slowly, offset by technology and walls, live on livestock and farming, and smith metal (iron, steel, alloys) into weapons and armor.
  - Bandits, and a walled settlement with a named ruler.
  - Their own conquest rules, and human and orc captives.
  - Performance: long walls are navmesh obstructions, so a siege that opens them re-bakes tiles and re-paths many units at once.
- [ ] **Retaliation** · M · maybe · needs: full human factions, Phase 17's fire
  - Humans hit back harder the more orcs raid them, and burn pits.
- [ ] **Win rule: orcs against humans** · S · core · needs: full human factions, Phase 12's win and loss
  - Orcs win by wiping out all humans, and humans by wiping out all orcs, with sub-objectives for each side (decided 2026-12-28, [Match Rules](gameplay/match-rules.md#winning-decided-2026-12-28)).
- [ ] **Diplomacy and relationships** · L · core · needs: full human factions
  - Mainly between humans, but also between orcs.
  - Performance: one value per pair of factions, changed by events. Combat targeting reads who is hostile for every candidate, so it has to be a plain lookup.
- [ ] **Stolen human gear** · S · core · needs: the simple camp, Phase 13's raiding
  - Looted from humans, raided from other tribes or traded for, and used as it is.
- [ ] **Breaking down human gear** · S · maybe · needs: stolen human gear, Phase 17's tech
  - Makes orc gear from it, as an unlock.
- [ ] **Bones** · M · core · needs: Phase 14's animals, the simple camp
  - Bones come only from humans and animals; dead orcs leave nothing behind.
  - Bone types, a bone tier of weapons and tools, single armor pieces (no full sets), trophies tied to infamy, standing and combat bonuses, and perhaps currency between orcs.
- [ ] **Gold** · M · core · needs: full human factions
  - For bribes, mercenaries, rituals and upgrades.
- [ ] **Human bodies fed to pits** · S · maybe · needs: the simple camp, Phase 17's carrying bodies and cultivation
  - Male bodies make stronger orcs, female bodies only return bones (**still an idea, may be reworked**).

**Open questions:** If orcs win together against humans, how does that fit orc tribes always being at war with each other ([Factions](lore/factions.md#orc-factions))? What does diplomacy between orcs look like?

## After this roadmap

Much further in the future, with no phase or size yet.

- **Magic**
- **Dark lords:** a magical dark lord as an alternative leader to the orc chieftain. Needs magic. Once they're in, they become the story's central antagonists ([World & Setting](lore/world.md#who-fights-whom-decided-2026-12-22)).
- **Story campaign:** a handmade map with predefined orc and human factions, and named characters with backstories ([World & Setting](lore/world.md#story-decided-2026-12-22)). Needs Phase 18 and dark lords.

## Unscheduled

Kept, but in no phase yet. An item moves into a phase when it's picked up. Sizes are estimates, as above.

**Combat** ([Combat](gameplay/combat.md))

- [ ] **Injuries and healers** · L · core · needs: Phase 14's unit status, Phase 13's traits
  - Wound types, medicine and disfigurement.
  - Performance: healing is a rare think, not a tick per wound.
- [ ] **Disease** · M · maybe · needs: injuries and healers, Phase 17's carrying bodies, Phase 18's humans
  - Can affect wounded and injured units. The aim is a version that spreads, including from rotting corpses, and hits humans harder than orcs. Designed with the features it needs (2026-12-28, [Combat](gameplay/combat.md#disease-maybe-2026-12-28)).
  - Performance: spreading rolls only for units near a sick one or a rotting corpse, through the spatial grid, on scheduled ticks.
- [ ] **Stealth** · L · core · needs: Phase 11's fog of war
  - Hiding and moving unseen, depending on terrain and unit. A completely new system.
  - Performance: detection is checked on thinks, only near hidden units.
- [ ] **Later combat commands** · M · core · needs: Phase 7, stamina
  - Charge, patrol, walk/run, fire at will and skirmish. Take captives moved to [Phase 13](#phase-13-settlements-conquest-and-identity).
- [ ] **Complex damage model** · M · core · needs: Phase 7
  - Performance: runs on every hit in a battle, so it's checked with the battle stress test.

**Buildings and economy** ([Buildings & Construction](gameplay/buildings-and-construction.md))

- [ ] **Lumber types** · M · core · needs: Phase 5's lumber camp, Phase 6
  - Lumber split into raw lumber (basic building), wood (tools and weapons) and planks (advanced buildings), processed at the camp or in a separate building (undecided).
  - Performance: each type is another kind on the logistics board, which can track at most 21.
- [ ] **Stump removal** · S · core · needs: Phase 5's trees
  - Possibly its own job needing shovels, with stumps giving extra wood (not lumber or planks).
  - Performance: each removed stump re-bakes its navmesh tile, so removals are batched.
- [ ] **Deep mines** · M · core · needs: Phase 5's mine
  - Mines on top of deep stone deposits, separate from mining camps.
- [ ] **Building damage** · M · core · needs: Phase 6's tools, Phase 7
  - Damaging finished buildings by material, such as a woodaxe against wood.
- [ ] **Sabotage** · M · core · needs: building damage or Phase 17's fire
  - Targeting storages or exposed materials to damage an enemy's economy.

**Technical** (moved from [ROADMAP.md](ROADMAP.md#unplanned-needs-design-before-it-can-be-scheduled) 2026-12-28)

- [ ] **Direct `RenderingServer` / `PhysicsServer3D` crowds** · L · maybe · needs: a profile showing node overhead is the bottleneck
  - Phase 2 prepares the ground. A full data/view split with no node for Dormant units was considered for Phase 2 and left out (2026-09-30).
  - Performance: this item is an optimization, so it needs a before and after number ([rule 1](technical/performance.md#the-rules)).
- [ ] **Vertex animation textures** · M · maybe · needs: animated unit models
  - For crowd animation.
  - Performance: skeletal animation for hundreds of units is heavy on the CPU, and this is the planned fix. Measure it first.
- [ ] **Extra formation shapes** · S · core · needs: Phase 8; the wedge also needs the charge command
  - Beyond `BOX` / `SCATTER`: line (fighting) and column (marching) after box, then wedge (decided 2026-12-22, [Formations](gameplay/formations.md#shapes-decided-2026-12-22)).
