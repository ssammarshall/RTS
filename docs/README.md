# Design Docs

Living design notes for gameplay, lore, and technical foundations. These are the source of truth for *what* the game should become; the code is the source of truth for *what it is now*.

Start with **[ROADMAP.md](ROADMAP.md)**, the initial gameplay roadmap. It orders the basic features and orc gameplay below into phases. The phases after it (11–18) and the ideas in no phase yet are in **[ROADMAP-NEXT.md](ROADMAP-NEXT.md)**, not built until the initial roadmap is done.

## Layout

```
docs/
├── README.md              ← you are here: index + conventions
├── ROADMAP.md             ← initial gameplay roadmap: phased plan for the basic features and orc gameplay
├── ROADMAP-NEXT.md        ← the phases after it (11–18) and unscheduled ideas, not built until it's done
├── _template.md           ← copy this when adding a new feature doc
├── technical/             ← cross-cutting engineering rules, and how the core systems work
│   ├── performance.md     ← performance targets and rules every feature follows
│   ├── scheduler.md       ← think/act split, timing wheel, time budget
│   ├── units.md           ← Units autoload: registry, detail levels, act loop, movers, spawning
│   ├── pathing.md         ← path following, shared routes, arrival by reach
│   ├── nav-grid.md        ← tiled navigation mesh and building obstructions
│   ├── heightmap.md       ← terrain heights for units without a body
│   ├── workforce.md       ← job slots, idle workers and auto-sort
│   ├── building-classes.md ← what Interactable, StockHolder and Building each hold
│   └── spatial-grid.md    ← SpatialGrid, Units.grid, Map.interactable_grid
├── gameplay/              ← mechanics, systems, controls
│   ├── unit-types.md
│   ├── unit-identity.md
│   ├── buildings-and-construction.md
│   ├── work-visuals.md
│   ├── crafting-and-materials.md
│   ├── castes.md
│   ├── control-and-respect.md
│   ├── combat.md
│   ├── slave-revolts.md
│   ├── faction-conquest.md
│   ├── settlements-and-territory.md
│   ├── regions.md
│   ├── match-rules.md
│   ├── navigation.md
│   ├── formations.md
│   ├── chief.md
│   ├── camera-and-control.md
│   ├── orc-pits.md
│   └── tech.md
└── lore/                  ← setting, story, and in-game text
    ├── world.md
    ├── factions.md
    └── flavor-text.md
```

## Index

| Doc | Area | Status |
|---|---|---|
| [Performance](technical/performance.md) | Technical | In progress (Phases 0–2 done, 2026-10-09; Phase 3 checked, 2026-10-11; Phase 4 done, 2026-10-13) |
| [Scheduler](technical/scheduler.md) | Technical | Done (Phase 1; runs the path query batch since Phase 4 scope 5) |
| [Units autoload](technical/units.md) | Technical | Done for Phases 1–3 (pins, far ring, the driven unit) |
| [Pathing](technical/pathing.md) | Technical | Done for Phases 1–2; scoped queries on worker threads, big orders over ticks, local re-paths and stuck re-paths built (Phase 4 scopes 3, 5–8, 2026-10-13); routes per work spot, checked when read (Phase 5 scope 4, 2026-10-23) |
| [NavGrid](technical/nav-grid.md) | Technical | Done (48 m tiles kept; every solid building an obstruction, a bake per mesh: Phase 4 scope 2; scoped regions and closest point: scope 3, 2026-10-11; seams joined after start-up, 2026-10-12) |
| [Spatial grid](technical/spatial-grid.md) | Technical | Done for Phase 2 (cell size rechecked in Phase 7) |
| [Heightmap](technical/heightmap.md) | Technical | Done (Phase 2 scope 7) |
| [Workforce](technical/workforce.md) | Technical | Done for Phase 5 scope 3 (job slots, priorities, auto-sort; 2026-10-13); sites and builders since scope 5, several jobs per building since scope 6 (2026-10-26) |
| [Logistics](technical/logistics.md) | Technical | In progress (Phase 5 scope 6, 2026-10-26: the board, haulers into sites, cancelled sites as piles, coarse trips; scope 7: storage and the cart the same day, outputs carried to storage 2026-12-21; waiting at the building and never losing a load decided 2026-12-22; waiting at the building built 2026-12-23; ground piles for loads that would be lost built the same day; loads that can't be delivered taken to storage 2026-12-26; haulers chasing a pulled cart 2026-12-27; the cart's mode decided 2026-12-23) |
| [Building Classes](technical/building-classes.md) | Technical | In progress (built 2026-12-27: `Building` split into `Interactable`, `StockHolder` and `Building`, in Phase 5 before scope 8; resource spawns are `Interactable`s, carts and ground piles `StockHolder`s; revised 2026-12-28: callers ask an `Interactable` instead of checking its type, and its members don't say "building"; `Depot` renamed `StockHolder`, decided 2026-12-28, not built yet) |
| [Unit Types](gameplay/unit-types.md) | Gameplay | In progress (types and factions are data; actions per type, control tiers dropped 2026-10-09; ranks, stats and animal control decided 2026-12-22, per-unit stats in Phase 6's first scope) |
| [Unit Identity](gameplay/unit-identity.md) | Gameplay | Idea (who has identity, traits, fame and infamy, standing and names decided 2026-12-22; each unit's own stats come in Phase 6; plain units may have no stored name or traits, and control and respect as their own system, 2026-12-28) |
| [Faction Conquest](gameplay/faction-conquest.md) | Gameplay | Idea (confederation, breaking away, the chieftain duel and the player's own faction decided 2026-12-22; exile, and warriors with low respect breaking away, 2026-12-28) |
| [Buildings & Construction](gameplay/buildings-and-construction.md) | Gameplay | In progress (Phase 5, designed 2026-10-13; scopes 1–3 built the same day: building types and stockpiles, castes, slots and auto-sort; scope 4 2026-10-23: work spots; scope 5 2026-10-26: construction over time; scope 6 the same day: hauling into sites, coarse trips; scope 7: storage and the cart, then outputs carried to storage 2026-12-21): haulers keep their building stocked, priorities 1–5 with min/max, job slots and auto-sort, built as materials arrive; the workshop's name, buffers, trees, specialization and damage to sites decided 2026-12-22; the cart's mode decided 2026-12-23; a pulled cart open to haulers 2026-12-27 |
| [Work Visuals](gameplay/work-visuals.md) | Gameplay | Idea (loads on units, sites filling in, stock piles and pop-ups decided 2026-12-23, built in Phase 5 before scope 12) |
| [Crafting & Materials](gameplay/crafting-and-materials.md) | Gameplay | Idea (tools, tiers, durability, obsidian edges, the workshop and blacksmith split and who keeps gear decided 2026-12-22) |
| [Castes](gameplay/castes.md) | Gameplay | In progress (Phase 5 scope 2, 2026-10-13): slave and warrior castes as data, per-faction counts; slaves do all labor (building since scope 5); slave masters later; laborers and skilled in Phase 6, caste changes and labor shortages decided 2026-12-22; when slaves can have weapons changed 2026-12-28; the slave fighting pit and slave challenges fought in it decided the same day |
| [Control & Respect](gameplay/control-and-respect.md) | Gameplay | Idea (the two values, what changes them and what low values lead to decided 2026-12-28; Phase 15) |
| [Combat](gameplay/combat.md) | Gameplay | Idea (first version decided 2026-12-22: melee and ranged, damage minus armor, basic morale, RTS orders and stances, durability; who can loot, and passive units defending themselves, decided 2026-12-28; take captives moved to Phase 13, where challenges and duels are fought and carried bodies decided, and disease noted as a maybe, the same day) |
| [Slave Revolts](gameplay/slave-revolts.md) | Gameplay | Idea (triggers, warnings, spreading, the end and the aftermath decided 2026-12-22; how control leads to a revolt 2026-12-28) |
| [Settlements & Territory](gameplay/settlements-and-territory.md) | Gameplay | Idea (warband start, capture, claimed territory; Phase 5 uses a cart stand-in, on `map_0` since 2026-10-26, pulled by a slave; weight and upgrades later; claims, capture, starts and the cart's pullers decided 2026-12-22; the cart's mode decided 2026-12-23; a pulled cart open to haulers built 2026-12-27; named territories are regions, decided 2026-12-28) |
| [Regions](gameplay/regions.md) | Gameplay | Idea (borders, loaded and simulated regions, and notable units decided 2026-12-28; Phase 11) |
| [Match Rules](gameplay/match-rules.md) | Gameplay | Idea (winning and losing decided 2026-12-28; Phase 12) |
| [Navigation](gameplay/navigation.md) | Gameplay | Done (Phase 4, 2026-10-13; work spots built in Phase 5 scope 4, 2026-10-23): scoped navmesh queries on worker threads, every solid building an obstruction, big orders handed out over ticks, re-bakes re-path only what they touch) |
| [Group Formations](gameplay/formations.md) | Gameplay | Idea (stub code exists; placing, facing, shapes and re-forming decided 2026-12-22) |
| [Chief Unit](gameplay/chief.md) | Gameplay | Idea (actions, third-person orders, succession and becoming chieftain decided 2026-12-22; exile, respect and losing slowly 2026-12-28) |
| [Camera & Control Modes](gameplay/camera-and-control.md) | Gameplay | Done (Phase 3, 2026-10-11) |
| [Orc Pits](gameplay/orc-pits.md) | Gameplay | Idea (extraction decided 2026-12-22: slaves pull orcs out from a pit building; pits infinite in Phase 10; how pits form, grow and end decided 2026-12-28, Phase 17) |
| [Tech](gameplay/tech.md) | Gameplay | Idea (how techs become available, are learned and are shared decided 2026-12-28; Phase 17) |
| [World & Setting](lore/world.md) | Lore | Idea (where pits and orcs come from, who fights whom, chieftains and the story's shape decided 2026-12-22; what wakes the corruption and creates pits changed 2026-12-28) |
| [Factions](lore/factions.md) | Lore | Idea (choosing a faction, what subfactions change, why orcs war, human growth and where slaves come from decided 2026-12-22) |
| [Flavor Text](lore/flavor-text.md) | Lore | Drafting (shown as a short overlay over the game and saved to a journal, decided 2026-12-22) |

## Conventions

**Status values** (keep these consistent so they're easy to search):

- `Idea`: captured and not designed yet
- `Designed`: behavior is decided and ready to build
- `In progress`: being implemented
- `Done`: shipped; the doc now describes how it works
- `Cut`: dropped. Keep the doc and note why.

**Each feature doc has:**

- A **Status** line at the top
- **Summary**: one or two sentences
- **Design**: the actual rules and behavior
- **Open questions**: undecided items. Resolve them here and don't guess in code.
- **Performance considerations**: how the feature follows [the performance rules](technical/performance.md#the-rules)
- **Implementation notes**: relevant existing scripts and technical approach
- **Related**: links to other docs

**Technical system docs** (`technical/`, other than performance) describe how a built system works: Design is how it works today, Performance considerations holds its measured numbers. Write one when a major system is built and keep it current when it changes.

**Rules of thumb:**

- One feature or lore topic per file. Split a doc once it covers two separate things.
- Every feature must follow [the performance rules](technical/performance.md#the-rules). The targets are 500 units on screen and 3,000 on the map on lower-end PCs.
- Gameplay docs describe mechanics. Lore docs describe the fiction. When a topic has both (e.g. pits), write one of each and link them.
- Any exact wording the player will see goes in [lore/flavor-text.md](lore/flavor-text.md), so all in-game prose lives in one place.
- When a feature ships, update its status here, in the doc, and in the roadmap.
- New feature: copy [_template.md](_template.md), add a row to the index above, and slot it into the roadmap.

> `docs/.gdignore` keeps Godot from scanning this folder. Edit these files in VS Code.
