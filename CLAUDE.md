# RTS (Godot 4, GDScript)

## Design docs

Planned gameplay features and lore live in [docs/](docs/README.md). Start with [docs/ROADMAP.md](docs/ROADMAP.md).

- The phases after the initial roadmap (11–18) and unscheduled ideas are in [docs/ROADMAP-NEXT.md](docs/ROADMAP-NEXT.md). None of it is built until the initial roadmap is done; don't design or build it unless asked.
- Before working on a feature, read its doc in `docs/gameplay/` or `docs/lore/`.
- **Performance is a hard constraint** (500 units on screen / 3,000 total on lower-end PCs). Any code that runs per unit or per frame must follow the rules in [docs/technical/performance.md](docs/technical/performance.md#the-rules): split think/act, no per-unit Timers or Area3Ds, use the spatial partition, and keep types as data. Point out existing code that breaks them.
- If a doc lists an **Open question** the task depends on, ask the user. Don't decide it in code.
- When a feature's behavior is decided or changed, update its doc, its status in `docs/README.md`, and its checklist in `docs/ROADMAP.md`.
- Core systems have reference docs in `docs/technical/` (scheduler, units, pathing, nav-grid, spatial-grid, heightmap). When one changes, update its doc; when a new major system is built, add one.
- Follow the conventions in `docs/README.md` (status values, section layout, `_template.md` for new docs).

## Commits

One line in the form `Prefix: summary`, with no description and no AI credit. `.claude/hooks/check_commit_message.py` enforces this.

- `Add:` a new feature or behavior
- `Fix:` a bug fix
- `Change:` a change to existing behavior
- `Refactor:` a restructure that keeps behavior the same
- `Update:` an engine, dependency or project-setting update
- `Docs:` a change to docs or other `.md` files only

Start the summary in lowercase unless it begins with a name (a class, key or acronym). Describe the resulting behavior, separate parts with `;`, and leave off the final period. Example: `Fix: deliveries wake only waiting workers; ended haulers leave the board's queue`.
