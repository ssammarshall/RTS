# Settlements & Territory

**Status:** Idea
**Roadmap phase:** Unplanned (the start needs [Combat](combat.md), Phase 7; Phase 5 uses a stand-in)

## Summary

The game starts with a small **warband** on the move. The ideal start is to find an existing settlement, kill its leader and most of its warriors, and take it over. A new settlement can't be built in territory another faction has claimed, so depending on the start, capturing one may be the only way in.

## Design

### The warband start (described 2026-10-13)

- The player starts with a small **warband**: a group of warrior orcs, the **chieftain** (the player's main character, see [Chief](chief.md)) and a group of **slaves** (10 to start).
- **Some slaves pull a cart** with the starting resources. Resources must be carried and transported wherever they're consumed, during the journey or at the destination ([storage model](buildings-and-construction.md#storage)).

### The cart (decided 2026-10-26)

- **The cart isn't a building:** it's an object a unit takes up and pulls behind it. Pulling slows the puller, and later lowers its melee defence too (with [Combat](combat.md); there are no combat stats yet).
- **Now (Phase 5 scope 7):** one slave pulls it at a time (pulling is labor), at 0.6 of its speed, empty or full. Standing, it works like a storage on its faction's board: haulers fetch from it and outputs go to it. Taken up, it leaves the board; loads promised from it are given back and haulers on their way to it plan again. In RTS, right-clicking it with slaves selected sends the nearest one to take it up, and move orders then pull it; right-clicking it with its puller selected, or giving the puller a job, lets go. In third person, `E` at the cart takes it up or lets go.
- **Later (a future scope, described 2026-10-26):** what the cart carries sets its weight, and the weight sets how much labor pulling it takes: several small units (slaves) or one or more strong ones (warriors). Carts can be upgraded so more units can pull them and they carry more at a time.
- The warband travels together. There are enough resources to start a small settlement.

### Capturing a settlement

- **The ideal start is to find an existing settlement,** kill its leader and most of its warriors, and capture it.
- The settlement's leftover slaves and warriors either **convert** to the player's faction, or **disappear**: die, form smaller rogue factions, or get captured by someone else. Compare [Faction Conquest](faction-conquest.md) (subjugation and confederation).

### Territory

- **Settlements can't be constructed in territory already claimed by another faction.** Depending on the start, the player may have no choice but to capture an existing settlement.

## Open questions

- [ ] How is territory claimed, and how far does a settlement's claim reach? Can it grow?
- [ ] How does a captured settlement's population choose to convert, die, go rogue or be captured by others?
- [ ] How does the cart travel: speed, how many slaves pull it, what happens if the pullers die or flee? **For now one slave at 0.6 of its speed** (decided 2026-10-26); weight, several or strong pullers and upgrades later ([The cart](#the-cart-decided-2026-10-26)). What happens if the pullers die or flee is still open.
- [ ] What does the warband carry, and how much?
- [ ] How does this tie into [Faction Conquest](faction-conquest.md)'s subjugation and confederation?

## Performance considerations

- **Territory checks during building placement** run every frame while placing, so a claim is data on a grid (or a few circles per faction), not a physics query.
- Converting a captured settlement's population is a reference swap per unit spread over ticks by the scheduler, as for [Faction Conquest](faction-conquest.md).

## Implementation notes

- **Phase 5 stand-in:** the map starts with the cart holding wood and stone (amounts as data). ~~It doesn't move or need pulling~~: changed 2026-10-26, it's pulled ([The cart](#the-cart-decided-2026-10-26)). **Built 2026-10-26 (scope 7):** `map_0` starts with a cart by the starting units holding 300 wood and 500 stone in 1,000, with no haulers of its own ([Logistics](../technical/logistics.md#the-cart)).
- `world/carts/cart.gd` (`Cart`), `cart_type.gd` (`CartType`: the castes that may pull it, `pull_speed`, `hitch`), `cart.tres`, `cart.tscn` (a box placeholder on two back wheels, with handles at its front, until its model). In code a `Cart` extends `Building` for its stockpile, the board and interaction, but it isn't placed, built or staffed, isn't carved into the navmesh and units don't collide with it. The puller's `Unit.speed_factor` slows it; `Unit.pulling` is its cart.
- Weight and several pullers: `CartType.castes` and `pull_speed` are where the labor rule goes; the cart follows one puller on a fixed shaft (`hitch`).

## Related

- [Buildings & Construction](buildings-and-construction.md)
- [Faction Conquest](faction-conquest.md)
- [Chief](chief.md)
- [Castes](castes.md)
- [Combat](combat.md)
- [Factions](../lore/factions.md)
