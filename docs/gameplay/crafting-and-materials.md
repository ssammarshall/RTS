# Crafting & Materials

**Status:** Idea
**Roadmap phase:** 6

## Summary

Raw wood and stone are turned into tools, weapons and armor through a chain of staffed buildings. Better materials make better gear. Orcs top out at **obsidian**, while humans have **real metal smithing**, which is one of their main advantages over orcs.

## Design

### Production chain

```
Trees ──(woodaxe)──► Lumber camp ──► Wood ─────────────┐
                                                      ├──► Tool shop ──► Tools, basic weapons
Stone deposits ──(pickaxe)──► Mine ──► Stone ─────────┤
                                         │            │
                                         └──► Stonecutter ──► Sharpened stone ──► Tool shop: better tools, sharper weapons
                                                                                  
Various materials (incl. obsidian) ──► Blacksmith ──► Weapons
```

### Materials

| Material | Source | Used for |
|---|---|---|
| **Wood** | Trees, chopped with woodaxes, stored at the lumber camp | Building costs, tools, weapons |
| **Stone** | Stone deposits, mined with pickaxes, stored at the mine | Building costs, tools, weapons, sharpening |
| **Sharpened stone** | Stone sharpened at the stonecutter | Better tools and sharper weapons |
| **Obsidian** | Very difficult to gather | The strongest orc material. Very hard to craft, but extremely durable and sharp once made into weapons at a blacksmith. |
| **Bones, skulls** | _(source open)_ | Orc armor |

### Tools

- Tools let workers gather (pickaxe → stone, woodaxe → wood). Gathering tools are kept at the building that stores their resource.
- The equipped tool sets **gathering speed**. Until then every unit gathers at one fixed rate (`InteractCommand.INTERACT_INTERVAL`, one resource per 1/60 s).
- Tools also **speed up workers** building structures and crafting weapons.

### Weapons

- **Tool shop:** basic weapons, and sharper ones when using sharpened stone.
- **Blacksmith:** weapons from various materials; the only place obsidian weapons can be made.
- **Tools as weapons:** tools can be used as weapons, to much lesser effect ([Combat](combat.md)).
- **Weapons are contraband for slaves.** Slaves normally don't carry weapons, and weapon stockpiles are what slaves steal from when planning a [revolt](slave-revolts.md).
- **Who crafts what:** slaves make basic tools and equipment; **skilled/specialized orcs** are required for better weapons such as obsidian ([Castes](castes.md)).
- Workers at the stonecutter, tool shop and blacksmith can **specialize** for better and/or faster output (see [Buildings & Construction](buildings-and-construction.md#staffing-and-specialization)).

### Armor

- **Orcs:** most wear no armor at all and instead decorate themselves with feathers, bones and paint. What armor they do have is bones, skulls, and the occasional piece stolen from humans.
- **Humans:** full metal armor (see below).

### Orcs vs humans

- **Humans** have real smithing with **iron, steel, gold** etc., and make both weapons and armor from them. This is one of their main advantages over orcs.
- **Orcs** work with wood, stone, sharpened stone, bone and obsidian, plus whatever they take from humans.

## Open questions

- [ ] List of tools (pickaxe, woodaxe, hammer…?) and basic weapons (club, spear…?) with their recipes.
- [ ] How much faster does a tool make a worker? Does the tool's material matter (stone vs sharpened stone)?
- [ ] **Durability:** do tools and weapons wear out and break? ("Extremely durable" obsidian suggests yes.)
- [ ] **Obsidian:** where is it found, and what makes it difficult? Rare deposits, a special tool, danger, slow gathering?
- [ ] What "various materials" does the blacksmith take? Where do tool shop weapons stop and blacksmith weapons start?
- [ ] Where do bones and skulls come from: dead enemies, livestock, hunting? Which building makes bone armor?
- [ ] **Stolen human armor and weapons:** looted from dead humans, raids, trade? Can orcs ever reuse human metal?
- [ ] Are paint, feathers and bones purely cosmetic, or do they give bonuses (e.g. status, intimidation)?
- [ ] Does gear stay with an individual unit (and count toward its [identity](warrior-identity.md))?

## Performance considerations

- **Items and materials are data** (Type Object / Flyweight): one shared `ItemData` per item type. A unit holds a reference, plus durability if durability is added.
- **Crafting jobs run on the scheduler** (see [Buildings & Construction](buildings-and-construction.md#performance-considerations)).
- Equipment should only affect how a unit looks when that's visible up close: at Reduced/Dormant detail, skip gear meshes and attachments.
- Gear bonuses (tool speed, weapon damage) are cached on the unit and recalculated only when its equipment changes (dirty flag).

## Implementation notes

- `items/item_data.gd`: `enum Type { NONE, PICKAXE, AXE, SWORD, SHIELD, SPEAR }`. A fixed enum won't scale to materials × item kinds. Moving to data (`ItemData` with kind + material + stats) is the rule 7 approach.
- `items/strategic_resource.gd`: `enum Type { Food, Wood, Gold, Stone }` would need Sharpened stone and Obsidian (and bone?). The same data-vs-enum question applies.
- `units/components/inventory.gd`: equip/unequip/use item already exist.
- Weapons and armor only matter once [combat](combat.md) exists (Phase 7). Phase 6 can make and equip them before then.
- Materials are stored per building and must be hauled ([Buildings & Construction](buildings-and-construction.md#storage)), so production buildings need their inputs delivered.

## Related

- [Buildings & Construction](buildings-and-construction.md)
- [Castes](castes.md)
- [Combat](combat.md)
- [Slave Revolts](slave-revolts.md)
- [Factions](../lore/factions.md): orc appearance, human advantages
- [Warrior Identity](warrior-identity.md)
- [Performance](../technical/performance.md)
