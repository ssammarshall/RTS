# Group Formations

**Status:** Idea (stub code exists; placing, facing, shapes and re-forming decided 2026-12-22)
**Roadmap phase:** 8; line, column and wedge unscheduled ([next roadmap](../ROADMAP-NEXT.md))

## Summary

Selected units move as a formation around a leader. The player drags out where the formation goes, each unit gets an offset from the leader, and units hold that offset while matching the leader's speed.

## Design

### Leader assignment

- After a unit selection, the group gets a leader.
- If the [chief](chief.md) is in the selection, the chief is automatically the leader.
- Otherwise, the group creates an **imaginary leader**: a virtual point that moves like a unit but has no body.

### Placing the formation

1. **Right-click press** starts the formation. ~~It sets the formation start, the top-left corner of the formation.~~ Changed 2026-12-22: **dragging sets the formation's width and facing**, as in Total War. A plain right-click keeps the current shape.
2. The leader's position within the formation is found from the formation's size and number of units, and saved as a global transform.
3. **Right-click release**: based on the number of units, each unit is assigned an **offset vector** from the leader's position.

- **Facing at the destination** (decided 2026-12-22): along the drag direction, or the direction of travel if the player only clicked.

### Shapes (decided 2026-12-22)

- **Box first**, as the roadmap plans, then **line** (for fighting) and **column** (for marching).
- **Wedge** comes later, with the charge command ([Combat](combat.md#rts-commands-decided-2026-12-22)).

### Moving in formation

- The leader moves to its assigned position. Every other unit moves toward its own offset from the leader and tries to match the leader's velocity.
- **Priority 1:** reach the correct offset position.
- **Priority 2:** once in position, match the leader's velocity.
- **Override:** if a unit gets too far from its offset, it ignores the leader's velocity and heads straight for its offset. **Too far is a fixed distance**, tuned by testing (decided 2026-12-22).
- **The imaginary leader's path** is left to the implementation (decided 2026-12-22). Suggested: the same pathfinding units use, with a path wide enough for the group.

### Re-forming and combat (decided 2026-12-22)

- **When a unit dies or leaves the group, units behind step up** to fill the gaps in the front.
- **During a fight, re-forming waits for a lull.**
- **The player sets whether a formation holds together once combat starts**, or lets its units break formation to fight.

## Open questions

- [x] Does dragging (press → release) set the formation's width/facing, or does the release only confirm the corner? **Dragging sets width and facing, as in Total War; a plain right-click keeps the current shape** (decided 2026-12-22).
- [x] Formation shapes: `BOX` and `SCATTER` exist in code. Are there others (line, wedge, column)? **Box first, then line and column; wedge later, with the charge command** (decided 2026-12-22).
- [x] How far is "too far" from the offset? A fixed distance, or scaled by formation size? **A fixed distance, tuned by testing** (decided 2026-12-22).
- [x] Which way does the formation face at the destination? Along the drag direction, or the direction of travel? **The drag direction, or the direction of travel after a plain click** (decided 2026-12-22).
- [x] How does the formation re-form when a unit dies or leaves the group? **Units behind step up to fill the front; during a fight, it waits for a lull** (decided 2026-12-22).
- [x] How does the imaginary leader path? It probably needs its own pathfinder (see [Navigation](navigation.md)). **Left to the implementation; suggested: units' own pathfinding, with a path wide enough for the group** (decided 2026-12-22).

## Performance considerations

- **Only the leader (real or imaginary) pathfinds.** Followers steer toward `leader transform × offset`, which is cheap.
- **Offsets are recomputed only when the group changes** (unit added, removed, killed, formation shape changed), using a dirty flag.
- The "too far from offset" check and velocity matching are *act* (per frame, cheap math). Re-forming and reassigning offsets are *think*.
- Neighbor separation inside the formation uses the spatial partition, not `Area3D`s.

## Implementation notes

- `units/groups/group.gd`: `enum FORMATION { BOX, SCATTER }`, `current_formation`
- `units/groups/formations/formation_sort.gd`: `set_formation`, `center_pos` implemented; `box_formation` is a stub
- ~~`units/components/flock_agent.gd`: could handle the "match leader velocity" behavior~~ Deleted in Phase 2 (2026-09-30). Alignment and cohesion ("match leader velocity") are rebuilt here on spatial-grid neighbors
- `user/modules/rts_modules/rts_order.gd`: right-click order input lives here

## Related

- [Chief Unit](chief.md): always the leader when selected
- [Navigation](navigation.md): formations depend on reliable pathing
- [Combat](combat.md)
