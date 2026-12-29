# Work Visuals

**Status:** Idea (the four indicators and their place in Phase 5 decided 2026-12-23)
**Roadmap phase:** 5 (before scope 12)

## Summary

What the player sees in the world of gathering, hauling and building: loads on the units carrying them, sites filling in as they're built, stock piling up at buildings, and short pop-ups when a load changes hands. Until now only the RTS selection panel's text shows any of it, and only for the selected building (found playing, 2026-12-23).

## Design

### Loads on units (decided 2026-12-23)

- **A unit carrying a load shows it,** by material: stone, wood, and so on. Gatherers walking between a deposit and the mine, and haulers walking between the mine, the cart, storage and sites, show whether they're loaded and with what.
- It's only a visual: the load is still the unit's inventory, and nothing reads the visual back.
- Until there's a carrying animation, the load is a prop on the unit.

### Sites (decided 2026-12-23)

- **Delivered materials pile up at the site** as haulers bring them, by material.
- **The building fills in as it's built,** following its progress, instead of staying a see-through ghost that turns solid at once when it's done.

### Stock (decided 2026-12-23)

- **Piles at buildings that store materials grow and shrink with their stock:** the cart, storage and the mine.

### Pop-ups (decided 2026-12-23)

- **A short pop-up at a building when a load changes hands:** "+10 Stone" when one is delivered (a gatherer's deposit included), "−10 Wood" when one is picked up.
- **Only near the camera.**

### When (decided 2026-12-23)

- **In Phase 5, before scope 12's hauling stress test,** so the test measures what the visuals cost with thousands of slaves working.

## Open questions

- [ ] What each load, pile and site looks like. Placeholders until models.
- [ ] How a site fills in: rising from the ground, a frame being filled, or its parts appearing one by one.
- [ ] How many steps a pile shows between empty and full.
- [ ] Who sees pop-ups: only the player's faction's buildings, or every faction's near the camera? In third person too?

## Performance considerations

Check against [the performance rules](../technical/performance.md#the-rules):

- **Loads on units are drawn for every carrying unit on screen** (up to 500), so they're measured first (rule 1) and must keep each unit to one mesh, one surface and one shader variant ([GPU](../technical/performance.md#gpu)). No node per unit. Candidates: a `MultiMesh` per material placed on the carrying units (its transforms follow them every frame, which is act work to measure), or the load built into the unit's mesh and shown through an instance shader parameter, if that needs no new shader variant. A load appears or goes on an event (a pickup, a deposit or a delivery), never by checking units each frame. Dormant units are off screen and show nothing, so coarse trips don't change.
- **Piles change on stock events** (`Stockpile.changed`), in steps, not every frame.
- **A site fills in from its settled progress.** A site settles its progress on events, with one think per site, so the visual is set then: a shader can carry on from the settled progress at the build rate, set only when the site settles, rather than a script updating every site every frame.
- **Pop-ups are pooled** (rule 10), made only near the camera, and capped, so a busy mine taking a deposit every few frames doesn't fill the screen or the frame. They're driven by the deliveries and pickups that already post to the board.

## Implementation notes

- Today the selection panel (`ui/rts/select_info_container.gd`) shows a selected building's stock, "Built N%" and job slots as text, rebuilt every frame while one is selected.
- A site is its see-through preview (`Building.display_building_preview`) until `complete_construction()` shows its mesh. `Building.build_progress()` gives a site's progress.
- A unit's load is `Inventory.resource` (a material and an amount); nothing shows it.
- `Stockpile.changed` fires with the material on every stock change; `StockHolder.deliver` (a site's in `Building`) and `StockHolder.pick_up` are the handovers, and `ResourceBuilding.deposit_resource` a gatherer's deposit.

## Related

- [Buildings & Construction](buildings-and-construction.md)
- [Logistics](../technical/logistics.md)
- [Settlements & Territory](settlements-and-territory.md#the-cart-decided-2026-10-26): the cart
- [Unit Types](unit-types.md)
- [Performance](../technical/performance.md)
