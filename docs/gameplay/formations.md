# Group Formations

**Status:** Idea (stub code exists)
**Roadmap phase:** 8

## Summary

Selected units move as a formation around a leader. The player drags out where the formation goes, each unit gets an offset from the leader, and units hold that offset while matching the leader's speed.

## Design

### Leader assignment

- After a unit selection, the group gets a leader.
- If the [chief](chief.md) is in the selection, the chief is automatically the leader.
- Otherwise, the group creates an **imaginary leader**: a virtual point that moves like a unit but has no body.

### Placing the formation

1. **Right-click press** sets the formation start, the **top-left corner** of the formation.
2. The leader's position within the formation is found from the formation's size and number of units, and saved as a global transform.
3. **Right-click release**: based on the number of units, each unit is assigned an **offset vector** from the leader's position.

### Moving in formation

- The leader moves to its assigned position. Every other unit moves toward its own offset from the leader and tries to match the leader's velocity.
- **Priority 1:** reach the correct offset position.
- **Priority 2:** once in position, match the leader's velocity.
- **Override:** if a unit gets too far from its offset, it ignores the leader's velocity and heads straight for its offset.

## Open questions

- [ ] Does dragging (press → release) set the formation's width/facing, or does the release only confirm the corner?
- [ ] Formation shapes: `BOX` and `SCATTER` exist in code. Are there others (line, wedge, column)?
- [ ] How far is "too far" from the offset? A fixed distance, or scaled by formation size?
- [ ] Which way does the formation face at the destination? Along the drag direction, or the direction of travel?
- [ ] How does the formation re-form when a unit dies or leaves the group?
- [ ] How does the imaginary leader path? It probably needs its own pathfinder (see [Navigation](navigation.md)).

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
