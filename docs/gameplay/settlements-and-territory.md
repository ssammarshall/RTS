# Settlements & Territory

**Status:** Idea (claims, capture, starts, the warband's load and the cart's pullers decided 2026-12-22; the cart's mode decided 2026-12-23; a pulled cart open to haulers built 2026-12-27; named territories are regions, decided 2026-12-28)
**Roadmap phase:** 13; the choice of starts in 16 ([next roadmap](../ROADMAP-NEXT.md); the start needs [Combat](combat.md), Phase 7; Phase 5 uses a stand-in)

## Summary

The game starts with a small **warband** on the move. The ideal start is to find an existing settlement, kill its leader and most of its warriors, and take it over. A new settlement can't be built in territory another faction has claimed, so depending on the start, capturing one may be the only way in.

## Design

### Starts (decided 2026-12-22)

- **Ideally the player chooses between two starts:** the warband start below, capturing an existing settlement, or scouting inward from the map edge to find a first [pit](orc-pits.md) to settle at.
- Later game modes may offer more start types, such as a caravan with no camp but strong warriors, or a starting camp with an orc pit but few warriors.

### The warband start (described 2026-10-13)

- The player starts with a small **warband**: a group of warrior orcs, the **chieftain** (the player's main character, see [Chief](chief.md)) and a group of **slaves** (10 to start).
- **Some slaves pull a cart** with the starting resources. Resources must be carried and transported wherever they're consumed, during the journey or at the destination ([storage model](buildings-and-construction.md#storage)).
- **What the warband carries** (decided 2026-12-22): the materials it carries now, plus some basic tools and weapons, and food provisions once there is a food system. Placeholder amounts for now; later, starting provisions depend on the start type, the game mode and custom game settings.

### The cart (decided 2026-10-26)

- **The cart isn't a building:** it's an object a unit takes up and pulls behind it. Pulling slows the puller, and later lowers its melee defence too (with [Combat](combat.md); there are no combat stats yet).
- **Now (Phase 5 scope 7):** one slave pulls it at a time (pulling is labor), at 0.6 of its speed, empty or full. Standing, it works like a storage on its faction's board: haulers fetch from it and outputs go to it. ~~Taken up, it leaves the board; loads promised from it are given back and haulers on their way to it plan again.~~ Changed 2026-12-23, built 2026-12-27: **taken up, it stays a storage on the board,** so haulers fetch from it and outputs go to it while it's pulled; haulers chase it and hand over their load once they're within reach of where it is. **There's no chase limit** (decided 2026-12-26): they follow it however far it's pulled. In RTS, right-clicking it with slaves selected sends the nearest one to take it up, and move orders then pull it; right-clicking it with its puller selected, or giving the puller a job, lets go. In third person, `E` at the cart takes it up or lets go.
- **A cart's mode** (decided 2026-12-23): receive only (outputs go to it, nothing is fetched from it), hand out only (haulers fetch from it, nothing is brought to it) or both, the default. Set in the building menu (Phase 5 scope 10).
- **If its pullers die or flee, the cart stops** until someone starts pulling it again (decided 2026-12-22).
- **Anyone can take materials from a cart**, whoever owns it (decided 2026-12-22).
- **Later (a future scope, described 2026-10-26, extended 2026-12-22):** what the cart carries sets its weight, and the more it carries, the more strength or orcs it takes to pull: several small units (slaves) or one or more strong ones (warriors). The **cart type** sets how many orcs can help pull it, and whether animals or livestock can be assigned instead; animals haul by cart better than orcs or slaves. Carts can be upgraded so more units can pull them and they carry more at a time (an idea for a [tech](tech.md), 2026-12-28). Strength raises a unit's own carry limit only slightly, and not while it handles a cart ([Buildings](buildings-and-construction.md)).
- The warband travels together. There are enough resources to start a small settlement.

### Capturing a settlement

- **The ideal start is to find an existing settlement,** kill its leader and most of its warriors, and capture it.
- ~~The settlement's leftover slaves and warriors either convert to the player's faction, or disappear: die, form smaller rogue factions, or get captured by someone else.~~ Changed 2026-12-22: **capturing follows the [conquest](faction-conquest.md) rules.** If all its warriors are dead, everyone left is enslaved, or flees if nobody is there to round them up; if its warriors submit, the settlement is confederated. Each unit's own traits also play a major part in how it reacts.
- **Settlements are taken one at a time** (decided 2026-12-22): subjugating or confederating a faction needs enough warriors physically present in a settlement before it counts as yours.
- **A faction's other settlements:** when one falls, the location of the conquered faction's other settlements far away is revealed on the map. Each can stay and fight, surrender willingly or flee; usually a warrior or captain there tries to take over and resist, depending on that group's traits.

### Territory

- **Settlements can't be constructed in territory already claimed by another faction.** Depending on the start, the player may have no choice but to capture an existing settlement.
- **A settlement claims an area around itself** (decided 2026-12-22), which grows as the settlement's size and population grow.
- **The map is divided into [regions](regions.md)** (decided 2026-12-28), which older notes called named territories.
- **Possible extension: claims by region.** Placing a settlement claims part of its region, and the faction's share grows slowly as it develops. A region's borders limit how far its influence spreads until the faction places more settlements outside them. Two factions can each hold part of the same region.

## Open questions

- [ ] How is territory claimed, and how far does a settlement's claim reach? Can it grow? **A settlement claims an area around itself, growing with its size and population** (decided 2026-12-22). Still open: whether claims work by region, with its borders limiting them ([Territory](#territory)).
- [x] How does a captured settlement's population choose to convert, die, go rogue or be captured by others? **By the conquest rules, plus each unit's traits** (decided 2026-12-22).
- [x] How does the cart travel: speed, how many slaves pull it, what happens if the pullers die or flee? **For now one slave at 0.6 of its speed** (decided 2026-10-26); weight, several or strong pullers and upgrades later ([The cart](#the-cart-decided-2026-10-26)). **If the pullers die or flee, the cart stops until someone pulls it again; anyone can take from it** (decided 2026-12-22).
- [x] What does the warband carry, and how much? **Its materials, some basic tools and weapons, and food later; placeholder amounts** (decided 2026-12-22).
- [x] How does this tie into [Faction Conquest](faction-conquest.md)'s subjugation and confederation? **Capturing uses the conquest rules, one settlement at a time** (decided 2026-12-22).

## Performance considerations

- **Territory checks during building placement** run every frame while placing, so a claim is data on a grid (or a few circles per faction), not a physics query.
- A claim that grows with its settlement changes on events (a building finished, the population changing), not by polling.
- Converting a captured settlement's population is a reference swap per unit spread over ticks by the scheduler, as for [Faction Conquest](faction-conquest.md).

## Implementation notes

- **Phase 5 stand-in:** the map starts with the cart holding wood and stone (amounts as data). ~~It doesn't move or need pulling~~: changed 2026-10-26, it's pulled ([The cart](#the-cart-decided-2026-10-26)). **Built 2026-10-26 (scope 7):** `map_0` starts with a cart by the starting units holding 300 wood and 500 stone in 1,000, with no haulers of its own ([Logistics](../technical/logistics.md#the-cart)).
- `world/carts/cart.gd` (`Cart`), `cart_type.gd` (`CartType`: the castes that may pull it, `pull_speed`, `hitch`), `cart.tres`, `cart.tscn` (a box placeholder on two back wheels, with handles at its front, until its model). In code a `Cart` extends `StockHolder` ([Building Classes](../technical/building-classes.md)) for its stockpile, the board and interaction; it isn't placed, built or staffed, isn't carved into the navmesh and units don't collide with it. The puller's `Unit.speed_factor` slows it; `Unit.pulling` is its cart.
- Weight and several pullers: `CartType.castes` and `pull_speed` are where the labor rule goes; the cart follows one puller on a fixed shaft (`hitch`).
- Not built yet (decided 2026-12-22): today only the cart's own faction's haulers use it, through its faction's board.
- Not built yet (decided 2026-12-23): the cart's mode, with scope 10's building menu. How haulers chase a pulled cart is in [Logistics](../technical/logistics.md#the-cart).

## Related

- [Regions](regions.md)
- [Buildings & Construction](buildings-and-construction.md)
- [Faction Conquest](faction-conquest.md)
- [Chief](chief.md)
- [Castes](castes.md)
- [Combat](combat.md)
- [Orc Pits](orc-pits.md)
- [Tech](tech.md)
- [Factions](../lore/factions.md)
