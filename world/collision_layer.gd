class_name CollisionLayer
# The physics layers named in the project settings: their numbers, and a mask for each.

const WORLD := 1
const UNIT := 2
const RESERVED := 3
const BUILDING := 4
const TERRAIN := 5

const WORLD_MASK := 1 << (WORLD - 1)
const UNIT_MASK := 1 << (UNIT - 1)
const RESERVED_MASK := 1 << (RESERVED - 1)
const BUILDING_MASK := 1 << (BUILDING - 1)
const TERRAIN_MASK := 1 << (TERRAIN - 1)
