# Logistics

**Status:** In progress (Phase 5 scope 6, 2026-10-26: hauling into sites and coarse trips; scope 7: storage and the cart the same day, outputs carried to storage 2026-12-21; pinned sources and designated storage in scope 10)
**Roadmap phase:** 5

## Summary

Each faction's `Logistics` board (`factions/logistics.gd`, `Faction.logistics`) knows, per material, which buildings have stock to spare and how much, what buildings still need below their minimums, by priority, and which storages have room for it. Haulers (`units/jobs/hauler.gd`) take one load at a time from it, into their building or, for a producer's, its outputs out to a storage, so no hauler looks through buildings. The rules are in [Buildings & Construction](../gameplay/buildings-and-construction.md#hauling-decided-2026-10-13).

## Design

### What buildings post

- **Spare stock:** what a building may give of a material (`Building.gives`, flags copied from `BuildingType.gives` once it's built; a mine gives stone, a storage what it stores, a pile everything) less what's promised to haulers (`_reserved`). A site gives nothing. Spare stock anywhere but at a storage is an **output** (`Building.storage`), counted apart on the board.
- **Need** (`need_of`): what its haulers still bring, less what's on its way (`_incoming`): the rest of a site's cost, or a storage's room (its capacity less what it holds and what's on its way, `room()`) for each material it stores.
- **Unmet need** (`unmet_of`), what's below its minimum and held back from lower priorities, is what the board gets. A site's minimum and maximum are its cost (decided 2026-10-26), so all of its need is unmet. A storage's minimum is 0 and its maximum its capacity (decided 2026-10-26), so it posts none: it fills with what's spare but never holds stock back from other buildings. Production buildings post theirs in Phase 6.
- **Room:** a built storage posts its room for each material it takes whenever it changes (`Building._check_room`, `Logistics.post_room`): a pickup or a load expected there changes it, a delivery doesn't (what was on its way arrives).
- **Posting is by events,** never by scanning: a building recomputes one material and posts the difference when its stock changes (`Stockpile.changed`, so a gatherer's deposit counts too), when a load is reserved, picked up, expected or delivered, and when it's built or cancelled. It takes back everything it posted when it leaves the map or its faction, and re-posts its need when its priority changes (`Building._update_board`, `_post`).
- **The board keeps** per material the suppliers and, apart, the suppliers of outputs (each an array with an index per building, O(1) to add and remove, changed only when a building starts or stops having some to spare), the free total and the free outputs, and the unmet need per priority. Per material it also lists the storages with room (changed only when a storage's room crosses zero) and their total room, which is only read to wake haulers waiting for room.

### Taking a load

- **What a priority may take:** the free total less the unmet need of every higher priority (`Logistics.available`). Equal priorities don't hold stock back from each other. A storage's haulers may take that much of the free outputs, no more.
- **A hauler's trip** (`Hauler._reserve`): of the materials its building still needs, the one whose nearest supplier is nearest the building; the load is the least of its carry limit, the need, that supplier's spare and what its priority may take. The load is reserved at the supplier and expected at the building, so two haulers never come for the same stock and a site is never over-delivered.
- **A producer's haulers carry its outputs** when it needs nothing (decided 2026-10-26; a built mine always, until pickaxes): of the materials its building has spare, the one whose nearest storage with room (`Logistics.nearest_room`) is nearest (`Hauler._reserve_output`). The load is the least of its carry limit, the spare, that storage's room and what the storage's priority may take of outputs: it fills that storage, which competes at its priority, so stock a higher-priority site still needs stays where it is. Reserved at its building and expected at the storage. Until the menu's designated storage (scope 10) it's the nearest with room.
- **The legs** are `HaulCommand`s (an `InteractCommand`, so with work spots and shared routes): at the supplier `Building.pick_up` hands over the reserved stock, where it goes (`Hauler._dest`: its building, or the storage it carries outputs to) `Building.deliver` takes it and clears what was expected, in one post each.
- **When a trip doesn't happen:** a job that ends gives back what it reserved or expected (`Hauler._release`; a load already picked up stays in the unit's inventory). A supplier that's gone is noticed at the hauler's next think (on arrival, or within the 1 s fallback while walking); it gives back what it expected and plans again. A load carried from before (a gatherer made a hauler) is delivered first if the building needs it, or by a producer's hauler to the nearest storage with room. A storage that stops taking loads (removed, or a cart taken up) ends the leg or coarse trip to it (`Hauler.leg_open`, `make_trip`): the hauler gives back what it expected there and takes what it carries to another storage, or waits for room with it.

### Waiting

- **A hauler that finds nothing waits where it stands** (`WaitForCapacityCommand`, no think scheduled), queued on the board under each material its building needs that no supplier could give it, at its building's priority. Each material has three lines (`Logistics.Line`, `_line`): haulers that take from any supplier, a storage's, which take outputs only, and producers' haulers waiting for room in a storage. A job is in a line's queue once until it's woken (`Hauler.queued`); a job that ends leaves the queues it's in (`Logistics.forget`, from `Hauler.teardown`).
- **The board's think** (wake-only, one per faction) runs when something was posted for a line haulers are queued on (counted per line, so stone arriving doesn't wake it for haulers waiting for wood, and stock moving at a storage doesn't wake storage haulers). For each line that changed it wakes, highest priority first, as many queued haulers as that priority's share of the free stock (or free outputs) can serve, a load (10) each; for room, as many as the storages' room can take, not held back by priority. Queues pop from the front and skip jobs no longer waiting.
- **A producer's hauler with nothing to carry waits at its building** (`Building.wait_for_outputs`, a queue on the building, `Hauler.output_queued`), and its spare stock growing wakes a load's worth (one for a gatherer's deposit of 10). With stock but no storage with room for it, it waits on the board for room; with its stock held back for higher priorities, on the board for outputs at that storage's priority, so a site cancelled or reprioritised frees it without a deposit.
- **A building wakes its own waiting workers** when its need grows (a hauler's job ended and gave back what it expected) or a delivery arrives (builders can build again), only if some are waiting: it counts them (`Building.waiting_workers`, kept by `Hauler._wait`), so a delivery doesn't look through its workers when none waits.

### Builders

- **`Builder` extends `Hauler`.** A builder builds while what's delivered allows (`Building.can_build`); when it's all built in, the site tells its builders (`Builder.stop_building`) and every one of them hauls for the site (decided 2026-10-26), then builds again when it's back and there's something to build. A builder carrying a load the site needs delivers it first.

### Storage

- **A storage building** (`BuildingType.storage`; `world/buildings/types/storage.tres`, `world/buildings/storage/storage.tscn`, a box placeholder until its model) holds any mix of what its type stores in one capacity; until the menu's toggles (scope 10) it takes every material. Once built its 20 haulers fill it from **producers and piles, never another storage** (decided 2026-10-26), so two storages don't trade loads, and producers' own haulers bring it their outputs. It gives everything it holds, so sites' haulers fetch from it when it's the nearest stock.
- **A built building's haulers** are made from its type's slots (`Building._apply_type`), so a storage site's builders and haulers become the storage's haulers, and auto-sort fills the rest.
- **A full storage's haulers wait at it** (counted in `waiting_workers`, not queued on the board), and it wakes them when it has room again (`Building._check_room`, on the change from full to not), not on every pickup.
- **Removing a built building ends its haulers' jobs** (gatherers end theirs from the `removed` signal).

### The cart

- **A cart** (`world/carts/cart.gd`, `Cart extends Building`; decided 2026-10-26 that it isn't a building) is a storage of wood and stone (1,000) with no haulers, on `map_0` by the starting units with its `starting_stock` (300 wood, 500 stone). It's built from the start (`construction_complete` in `_init`, like a pile), isn't carved into the navmesh and is on the building layer only, so units don't collide with it but can right-click and select it.
- **Taken up** (`Cart.take_up`, by a unit whose caste `CartType.castes` lists): it gives nothing and isn't a storage, so it leaves the board. Haulers walking to it plan again at their next think (`HaulCommand.think` asks `Hauler.leg_open`), giving back what they reserved, and a pick-up there (a coarse trip) gets nothing (`Building.pick_up`). It trails its puller on a shaft `hitch` long, set each physics tick while it's pulled (one node, not per unit), and the puller's `Unit.speed_factor` is `CartType.pull_speed`.
- **Let go** (`Cart.let_go`: a right-click by its puller, the puller given a job, released or retyped to a caste that can't pull, or `E` in third person): it finds its reach, work spots, routes and place in the map's grid again (`Building.moved`) and is a storage there.

### Coarse trips

- **A Dormant hauler on a steady loop makes whole trips, one think each** (`HaulTripCommand`, `commands/unit_commands/haul_trip_command.gd`), after gatherers' ([Units](units.md#coarse-trips)). Once it has jumped both legs of a trip whole (the leg to the source starting where it delivers: its building, or for a producer's hauler the storage), and picked up and handed over the load in full, it leaves on a trip instead of the leg to the source, if the next load is between the same two (`Hauler.next_command`).
- **A trip's length** is the two legs' walking time, each rounded up to whole ticks the way a jumping unit arrives. Picking up and handing over take no time.
- **The think** (`Hauler.make_trip`), when the unit would arrive back where it delivers: it picks up the reserved load and hands it over at once, then reserves the next. The source gives up its stock a leg late; reserved, no other hauler could take it meanwhile. A trip that doesn't go in full, a next load between two others or none, a storage that stopped taking loads, or a builder that could build now (`Builder._again`), sends the unit back to its legs from where it delivers.
- **Settling** (`HaulTripCommand.settle`): the unit is put at the start of the leg its trip has got to, with the load picked up if it's past the source (`Hauler.reach_source`). Promoted, it walks that leg, its jump clock wound back by the time it has walked it. A job that ends settles it first (`Hauler.teardown`), so what was reserved or expected is given back as on foot.
- `Hauler.coarse_trips` off makes Dormant haulers jump every leg (the harness's `--no-trips`, with gatherers').

### Cancelled sites

- **A cancelled site with deliveries stays where it is as a pile** (`Building.cancel`, decided 2026-10-26): it can't be built, its workers lose their jobs, it gives everything it holds, and it's removed once haulers have emptied it. A site with nothing delivered is removed. The undo key in build mode cancels the last placed site.

### Slots

- **A site hands out builders and haulers** (`BuildingType.site_slots`, the mine 10 and 10); a built mine 50 gatherers and 50 haulers (`BuildingType.slots`). When a site is built its crew gives back the site's slots before taking the building's jobs (`Building._dismiss_builders`), or the site's haulers' slots would count against the building's haulers. `Building.work_job(unit)` is the job with the most free slots that the unit may take, so auto-sort, right-clicks and `F` fill a building's jobs evenly ([Workforce](workforce.md)).

## Open questions

- [ ] Waiting haulers stand where their last plan left them; at their building would read better. A producer's haulers that find no stone after a delivery wait at the storage, a leg from the mine, so a deposit sends one there and back before it carries.
- [ ] A load a hauler can't deliver (its job ended, or a gatherer's load of another material) stays in its inventory until it picks up another material, which replaces it.

## Performance considerations

- **Nothing runs per tick.** Posting is a few array updates per stock change; the board's think only runs when something changed for a material haulers wait for; waiting haulers and builders schedule no thinks.
- **`--test-haul`** (2026-10-26, editor build): the nearest of 30 stone suppliers 5.5 µs; a reservation made or given back 1.5 µs; a stock change posted on the board 2.1 µs against 0.6 µs without (a gatherer's deposit, ~1,000 a second with 3,000 gatherers: ~1.5 ms a second). 30 sites with 600 slaves hauling and building from their stress site's mines: all built in 13.0 s, 466–479 scheduler runs a second, no frame over 16.6 ms (frames 1.89 / 6.11 / 9.60 ms, with 30 sites re-baking).
- **`crowd500`, 3,000 gatherers** (A/B in one session, 2026-10-26): 2.61–2.66 ms average, p99 8.60–8.86 before; 2.61–2.67, 8.60–8.75 with the board.
- **Auto-sort:** 500 idle slaves placed at 95–105 µs a slave against 83–105 µs before (five runs each, alternating); the worst think 0.88–1.29 ms against 0.74–0.90 ms. To recheck in scope 12.
- **Coarse trips** (`--test-haul`, 2026-10-26; `--haul-trips` alone): 40 haulers carrying 45 m: a trip 6.34 s walking, 6.27 s Dormant jumping each leg, 6.28 s on coarse trips, 6.34 s walking again. Their scheduler time 4.4 ms a second jumping (32 thinks, with path queries) against 1.0 ms on coarse trips (6 thinks); a trip's think ~85–95 µs in the run (picking up ~24, delivering ~38, the next reservation ~28), 25–28 µs timed in a loop. A promotion off coarse trips 37 µs.
- **Found and fixed (2026-10-26, decided to fix before scope 7):** a delivery called every one of the site's workers to wake the waiting ones (`Building._wake_workers`): 26 µs a delivery with 40 workers, walking or on coarse trips, though none was waiting; it now looks only when `waiting_workers` > 0. And a job that ended while queued stayed counted on the board until a load came for its queue, so each post woke the board's think: in the full test it ran ~6 times a second on its own. Now an ended job leaves its queues (`forget`) and the count is per material.
- **Checked** (`--test-haul`): 10 haulers at a site needing wood no one has bring its 100 stone, then all 10 wait, counted at the site and queued for wood only; 10 stone arriving doesn't wake the board; their jobs ended, nothing is left queued, in the wood queues or waiting at the site. **The 40 haulers' scheduler time** (A/B in one session, alternating, the machine slower than in the morning): on coarse trips 1,085 and 1,211 µs a second before, 918 and 804 after; jumping each leg 5,728 and 5,851 before, 5,566 and 5,128 after. The 30-site case alone: frames 1.91 / 6.17–6.19 / 8.4–11.2 ms, none over 16.6 ms in three runs; run after the rest of the test (~4 minutes in) it had 5–8 frames over 16.6 ms, before and after the fix: the laptop's GPU throttling.
- **Storage** (scope 7, 2026-10-26): the board's costs unchanged (`--haul-costs`, three runs each, alternating): the nearest of 30 stone sources 4.98–5.41 µs against 5.35–6.04 µs before, a reservation 1.05–1.12 against 1.11–1.18, a gatherer's deposit posted 1.73–1.80 against 1.83–1.98. A first version cost ~0.5 µs more per post and ~0.6 µs more per search, from two function calls on the post and a storage check per supplier in the search; the outputs' own supplier list (changed only when a building starts or stops having some to spare) and inlining fixed both. A stock change at a storage 2.25 µs (it checks its room too). `--test-storage`: 10 Dormant storage haulers on coarse trips like any hauler; stock moving at a storage marks no outputs line and wakes none of them; 10 stone at a mine wakes 1.
- **Found (2026-10-26, scope 7):** a hauler's job and its last leg hold each other (`Hauler._leg`, `HaulCommand.job`; commands are `Resource`s), so every hauler job that ends leaks both, since the coarse trips commit: the "ObjectDB instances leaked at exit" warning after `--haul-trips` (~40 jobs) and `--haul-many` (~450). Clearing `_leg` in `teardown` leaves nothing leaked (checked with `--verbose`); a fix of its own, next.

- **Outputs** (scope 7, 2026-12-21, headless; numbers in [Buildings & Construction](../gameplay/buildings-and-construction.md#build-order)): the board's costs unchanged (`--haul-costs`, A/B alternating); a stock change at a storage 3.13–3.24 µs against 2.21–2.35, from posting its room, which the board relists only when it crosses zero; the nearest of 30 storages with room 3.6–4.3 µs. Waiting haulers schedule no thinks. 40 Dormant haulers carrying to a storage cost what 40 hauling into a site do: 3.6–3.7 ms of scheduler time a second jumping each leg, 0.96–0.99 ms on coarse trips.
- **Found (2026-12-21):** haulers that outpace what their mine produces wait between loads and seldom get onto coarse trips, so each load costs ~4 thinks (the wake, both legs jumped with their path queries, the delivery) instead of 1: 20 Dormant haulers carrying 10 gatherers' 3.5 loads a second took ~2.1 ms of scheduler time a second, twice the gatherers' own. Decided the same day: judged in scope 12's hauling stress test.

## Implementation notes

- `factions/logistics.gd` (`Line`, `post`, `post_room`, `available`, `nearest_source`, `nearest_room`, `wait`, `forget`, `_think`, `_line`, `_relist`), `factions/faction.gd` (`logistics`)
- `world/buildings/building.gd`: `gives`, `storage`, `waiting_workers`, `spare_of`, `need_of`, `room`, `reserve` / `unreserve`, `expect` / `unexpect`, `pick_up`, `take`, `deliver(material, count, expected)`, `cancel`, `cancelled`, `board()`, `_update_board`, `_post`, `_check_room` (posts the room), `wait_for_outputs` / `forget_output_wait`, `_wake_output_queue`, `_wake_workers`, `_dismiss_builders`, `jobs()`, `work_job(unit)`, `has_free_slot()`, `moved()`
- `world/buildings/stockpile.gd`: `changed`, called with the material after every change
- `world/buildings/building_type.gd`: `gives`, `storage`; `world/buildings/types/mine.tres` gives stone, built 50 gatherers and 50 haulers, its site 10 builders and 10 haulers; `storage.tres`; `world/buildings/storage/storage.tscn` (a box placeholder until its model); the RTS build panel has a Storage button
- `world/carts/cart.gd` (`Cart`), `cart_type.gd` (`CartType`), `cart.tres`, `cart.tscn` (a box placeholder on two back wheels, with handles at its front); `map_0.tscn` places the cart; `units/unit.gd` (`pulling`, `speed_factor`, `set_speed_factor`); `commands/unit_commands/haul_command.gd` (`think`); `units/jobs/hauler.gd` (`leg_open`); `user/modules/rts_modules/rts_order.gd` (the nearest selected unit takes a cart); `user/modules/unit_control_modules/unit_interact.gd` ("E: Let go"); `third_person_controller.gd` (run and crouch slowed too)
- `units/jobs/hauler.gd` (`_dest`, `_carries`, `_open`, `_reserve_output`, `output_queued`, `next_command`, `make_trip`, `reach_source`, `coarse_trips`), `units/jobs/builder.gd` (extends `Hauler`), `commands/unit_commands/haul_command.gd`, `commands/unit_commands/haul_trip_command.gd`
- `world/maps/map.gd`: the undo key cancels instead of removing
- Harness: `benchmarks/haul_test.gd` (`--test-haul`; `--haul-trips`, `--haul-many` or `--haul-costs` for that case alone); `benchmarks/storage_test.gd` (`--test-storage`); `benchmarks/outputs_test.gd` (`--test-outputs`; `--outputs-trips` or `--outputs-costs` alone); `StressTest.builders_only()` and `hold_stock()` keep `--test-build` and the older tests about building alone

## Related

- [Buildings & Construction](../gameplay/buildings-and-construction.md)
- [Workforce](workforce.md)
- [Scheduler](scheduler.md)
- [Units](units.md#coarse-trips)
- [Navigation](../gameplay/navigation.md#work-spots-decided-2026-10-11-moved-to-phase-5-the-same-day-built-2026-10-23)
