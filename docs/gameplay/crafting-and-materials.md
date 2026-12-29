# Crafting & Materials

**Status:** Idea (tools, tiers, durability, obsidian edges, the workshop and blacksmith split and who keeps gear decided 2026-12-22)
**Roadmap phase:** 6; stolen human gear, breaking it down and bones in 18 ([next roadmap](../ROADMAP-NEXT.md))

## Summary

Raw wood and stone are turned into tools, weapons and armor through a chain of staffed buildings. Better materials make better gear. Orcs top out at **obsidian**, while humans have **real metal smithing**, which is one of their main advantages over orcs.

## Design

### Production chain

```
Trees ──(woodaxe)──► Lumber camp ──► Wood ─────────────┐
                                                      ├──► Workshop ──► Tools, basic weapons
Stone deposits ──(pickaxe)──► Mine ──► Stone ─────────┤
                                         │            │
                                         └──► Stonecutter ──► Sharpened stone ──► Workshop: better tools, sharper weapons

Wooden weapons + obsidian ──► Blacksmith ──► Obsidian-edged weapons
```

### Materials

| Material | Source | Used for |
|---|---|---|
| **Wood** | Trees, chopped with woodaxes, stored at the lumber camp | Building costs, tools, weapons |
| **Stone** | Stone deposits, mined with pickaxes, stored at the mine | Building costs, tools, weapons, sharpening |
| **Sharpened stone** | Stone sharpened at the stonecutter | Better tools and sharper weapons |
| **Obsidian** | A few rare deposits, only in volcanic areas (see below) | Edges for wooden weapons, at a blacksmith. The sharpest orc material, but brittle. |
| **Bones, skulls** | Humans and animals (later) | Weapons, tools, a few armor pieces, trophies, decoration (later) |

- ~~Obsidian: very hard to craft, but extremely durable and sharp once made into weapons.~~ Changed 2026-12-22: obsidian is sharp but brittle (see [Obsidian](#obsidian-decided-2026-12-22)).

### Tools (decided 2026-12-22)

- **The tools:** the **pickaxe** (stone), the **woodaxe** (wood) and the **hammer** (weapon and armor smithing), all made from wood and stone. Basic tools need no bones.
- Tools let workers gather (pickaxe → stone, woodaxe → wood). Gathering tools are kept at the building that stores their resource.
- **Tools come in tiers, set by their material:** sharpened stone performs better than ordinary or dulled stone. The tier affects both gathering speed and durability, durability more. Obsidian is never a tool tier.
- The equipped tool sets **gathering speed**. Until then every unit gathers at one fixed rate (`InteractCommand.INTERACT_INTERVAL`, one resource per 1/60 s).
- Tools also **speed up workers** building structures and crafting weapons.

### Weapons (decided 2026-12-22)

- **Basic clubs and spears use only wood.** Weapons above the basic tier need better materials (stone, sharpened stone and so on).
- **Workshop:** basic weapons, and sharper ones from sharpened stone.
- ~~**Blacksmith:** weapons from various materials; the only place obsidian weapons can be made.~~ Changed 2026-12-22: for orcs, **the blacksmith adds obsidian edges to weapons** once there's obsidian. That's the whole split between the two buildings.
- **Orcs can take and use human weapons** as they are ([stolen gear](#stolen-human-gear-decided-2026-12-22)).
- **Tools as weapons:** tools can be used as weapons, to much lesser effect ([Combat](combat.md)).
- **Weapons are contraband for slaves.** ~~Slaves normally don't carry weapons~~ Changed 2026-12-28: slaves can loot and carry weapons, but normally don't equip them ([the exceptions](castes.md#labor-rules)). Weapon stockpiles are what slaves steal from when planning a [revolt](slave-revolts.md).
- **Who crafts what:** slaves make basic tools and equipment; **the skilled** are required for better weapons such as obsidian ([Castes](castes.md)).
- Workers at the stonecutter, workshop and blacksmith can **specialize** for better and/or faster output (see [Buildings & Construction](buildings-and-construction.md#staffing-and-specialization)).

### Obsidian (decided 2026-12-22)

- **Where:** a few rare deposits, only in volcanic areas.
- **Gathering:** a little loose obsidian lies on the surface, which any slave can collect. Rich deposits need a high-tier pickaxe and a lot of time.
- **What makes it difficult:** mostly its rarity and skilled crafting. The worker's skill sets how much obsidian each weapon takes.
- **Use:** weapons only, never tools or armor. It's a modification: wooden clubs and spears edged with obsidian.
- **The sharpest orc material, but brittle:** the edge breaks over time, especially against human metal armor, and must be reapplied.

### Durability (decided 2026-12-22)

- **Tools and weapons wear out and break.** Their material tier strongly affects how long they last. Obsidian edges break fastest ([Combat](combat.md#durability-decided-2026-12-22)).

### Gear and who keeps it (decided 2026-12-22)

- **Slaves don't own tools;** they borrow them.
- **Warriors keep their gear** unless the player reassigns or swaps it.
- **A dead unit's gear drops and can be looted** by any unit, of any faction ([Combat](combat.md#death-decided-2026-12-22), decided 2026-12-28). Like materials, it must be carried back to storage to be used again, or be equipped by another orc in the field.

### Armor

- **Orcs:** most wear no armor at all and instead decorate themselves with feathers, bones and paint. What armor they do have is the occasional piece stolen from humans, and later a few bone pieces (no full sets) and skulls.
- **Paint, feathers and bones** are cosmetic, give a bonus, or both, depending on the piece (decided 2026-12-22).
- **Humans:** full metal armor (see below).

### Bones (later)

- Bones come from humans and animals (decided 2026-12-22). Orcs use them for weapons, tools, decoration and intimidation, and perhaps as currency between orcs. There are some bone armor pieces but no full sets; skulls and the like can be trophies tied to fame and infamy, standing and some combat bonuses. The bones resource needs more design before it's used. Bone weapons and tools are an idea for a [tech](tech.md) (2026-12-28).

### Stolen human gear (decided 2026-12-22)

- **Where it comes from:** looted from humans, taken in raids on other tribes that looted it earlier, or traded for with other orc tribes.
- **Orcs use human weapons as they are.** Breaking human gear down into orc gear, by its material, is a possible later [tech](tech.md).

### Orcs vs humans

- **Humans** have real smithing with **iron, steel and alloys**, and make both weapons and armor from them, a deeper blacksmith system that orcs don't get. This is one of their main advantages over orcs.
- **Orcs** work with wood, stone, sharpened stone and obsidian, later bone, plus whatever they take from humans.

## Open questions

- [ ] List of tools (pickaxe, woodaxe, hammer…?) and basic weapons (club, spear…?) with their recipes. **Pickaxe, woodaxe and hammer from wood and stone; clubs and spears from wood; tiers from better materials** (decided 2026-12-22). Still open: the exact amounts, and the weapons above the basic tier.
- [ ] How much faster does a tool make a worker? Does the tool's material matter (stone vs sharpened stone)? **The material sets the tier, which affects speed and, more, durability** (decided 2026-12-22). Still open: the actual speed and durability numbers.
- [x] **Durability:** do tools and weapons wear out and break? ("Extremely durable" obsidian suggests yes.) **Yes, by material tier** (decided 2026-12-22).
- [x] **Obsidian:** where is it found, and what makes it difficult? Rare deposits, a special tool, danger, slow gathering? **Rare volcanic deposits; rarity and skilled crafting; a brittle edge on wooden weapons** (decided 2026-12-22).
- [x] What "various materials" does the blacksmith take? Where do tool shop weapons stop and blacksmith weapons start? **The workshop makes stone and sharpened stone weapons; the blacksmith adds obsidian edges** (decided 2026-12-22).
- [ ] Where do bones and skulls come from: dead enemies, livestock, hunting? Which building makes bone armor? **Humans and animals; the bones resource waits for more design** (decided 2026-12-22). Still open: which bone types do what, and which building makes bone armor.
- [x] **Stolen human armor and weapons:** looted from dead humans, raids, trade? Can orcs ever reuse human metal? **All three; human weapons are used as they are; breaking gear down is a possible later unlock** (decided 2026-12-22).
- [x] Are paint, feathers and bones purely cosmetic, or do they give bonuses (e.g. status, intimidation)? **Cosmetic, a bonus, or both, by piece** (decided 2026-12-22).
- [ ] Does gear stay with an individual unit (and count toward its [identity](unit-identity.md))? **Slaves borrow tools; warriors keep their gear; a dead unit's gear drops to be looted** (decided 2026-12-22). Still open: whether gear counts toward a warrior's identity.

## Performance considerations

- **Items and materials are data** (Type Object / Flyweight): one shared `ItemData` per item type. A unit holds a reference, plus its durability.
- **Wear is applied on use events** (a hit, a gathering trip), never per frame. A Dormant gatherer's coarse trip wears its tool once per trip.
- **Crafting jobs run on the scheduler** (see [Buildings & Construction](buildings-and-construction.md#performance-considerations)).
- Equipment should only affect how a unit looks when that's visible up close: at Reduced/Dormant detail, skip gear meshes and attachments.
- Gear bonuses (tool speed, weapon damage) are cached on the unit and recalculated only when its equipment changes (dirty flag).

## Implementation notes

- `items/item_data.gd`: `enum Type { NONE, PICKAXE, AXE, SWORD, SHIELD, SPEAR }`. A fixed enum won't scale to materials × item kinds. Moving to data (`ItemData` with kind + material + stats) is the rule 7 approach.
- `items/strategic_resource.gd`: `enum Type { Food, Wood, Gold, Stone }` would need Sharpened stone and Obsidian (and bones later). The same data-vs-enum question applies.
- `units/components/inventory.gd`: equip/unequip/use item already exist.
- **Ideas, not decided (2026-12-28),** for when items and materials become data:
  - **`Stockpile` holds counts of materials and a list of individual items,** since each item has its own durability. Storage buildings and `GroundPile` both get this from it.
  - **A unit's load can be items,** not only a `StrategicResource` (`Inventory.resource` now).
  - **The board can track at most 21 kinds:** `Logistics` uses 64-bit masks with three lines per material (stock spare anywhere, outputs, room in a storage). Gear could be grouped by category on the board ([Logistics](../technical/logistics.md)).
- Weapons and armor only matter once [combat](combat.md) exists (Phase 7). Phase 6 can make and equip them before then.
- Materials are stored per building and must be hauled ([Buildings & Construction](buildings-and-construction.md#storage)), so production buildings need their inputs delivered.

## Related

- [Buildings & Construction](buildings-and-construction.md)
- [Castes](castes.md)
- [Combat](combat.md)
- [Slave Revolts](slave-revolts.md)
- [Factions](../lore/factions.md): orc appearance, human advantages
- [Unit Identity](unit-identity.md)
- [Tech](tech.md)
- [Performance](../technical/performance.md)
