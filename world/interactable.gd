class_name Interactable extends StaticBody3D
# Something units walk up to and use: its place on the map, its reach and its work spots.

signal removed(interactable: Interactable)

const UNIT_REACH_BOUND := 3.0 # More than any unit's reach.
const AREA_BOUND := 16.0 # More than any interaction area reaches from its position.
const SPOT_GAP := 1.2 # Two capsule radii plus the separation gap.
const SPOT_REACH := 1.2 # A unit arrives within 0.25 m of its spot, inside a capsule's 1.5 m reach.
const SPOT_SNAP := 0.5 # A spot further than this from the navmesh is blocked, and one moved out of SPOT_REACH too.
const CLAIM_COST := 2.4 # Metres each claim already on a spot adds to it.

@export var type: BuildingType:
	set(value):
		type = value
		_type_changed()

@export_category("RequiredChildren")
@export var mesh: Node3D
@export var collision_shape: CollisionShape3D
@export var interaction_area: Area3D
@export var interaction_area_shape: CollisionShape3D
@export var selectable_object: SelectableObject

var grid_handle := -1 # In the map's interactable_grid while it's under the map.
var moving := false # A pulled cart.
var _map: Map
var _reach_inverse: Transform3D # The area's frame, cached on first use; a moving cart drops it each tick.
var _reach_half := Vector2.ZERO

# Work spots: the outline is found once, and whether each spot is on the navmesh again after a re-bake under them.
var _outline := PackedVector3Array()
var _spots := PackedVector3Array()
var _spot_open := PackedByteArray()
var _spot_claims := PackedInt32Array()
var _spots_tiles := Rect2i()
var _spots_change := -1

static var _found: Array = []

func _enter_tree() -> void:
	var map := Map.current
	if not map or not map.is_ancestor_of(self): return
	_map = map
	grid_handle = map.interactable_grid.insert(self, Vector2(global_position.x, global_position.z))
	if get_collision_layer_value(Global.COLLISION_LAYER.WORLD): map.nav_grid.add_obstruction(self)

func _exit_tree() -> void:
	if grid_handle < 0: return
	_map.interactable_grid.remove(grid_handle)
	_map.nav_grid.remove_obstruction(self)
	grid_handle = -1
	_leave()
	RouteCache.forget(self)
	_map = null

func _ready() -> void:
	select(false)
	set_collision_layer_value(Global.COLLISION_LAYER.BUILDING, true)
	interaction_area.set_collision_layer_value(Global.COLLISION_LAYER.BUILDING, true)
	interaction_area.set_collision_mask_value(Global.COLLISION_LAYER.BUILDING, true)

func _type_changed() -> void:
	pass

# Off its faction's lists, before anyone hears it was removed.
func _leave() -> void:
	pass

func remove() -> void:
	queue_free()
	_leave()
	removed.emit(self)

func is_built() -> bool:
	return true

# `times` interactions at once; true if the unit goes on interacting.
func unit_interaction(_unit: Unit, _times := 1) -> bool:
	return false

# How many until the unit thinks again.
func interactions_left(_unit: Unit) -> int:
	return 1

# What `unit` interacting here would do, for the third-person prompt; empty if nothing.
func interaction_name(_unit: Unit) -> String:
	return ""

func work_job(_unit: Unit = null) -> Job:
	return null

func has_slot_for(_job_template: Job) -> bool:
	return false

func make_room(_job_template: Job) -> bool:
	return false

# With `take_over`, a full building frees a worker's place for the unit.
func assign_worker(unit: Unit, take_over := false) -> bool:
	var offered := work_job(unit)
	if not offered or not unit.type.allows_job(offered): return false
	if not has_slot_for(offered) and not (take_over and make_room(offered) and has_slot_for(offered)): return false
	unit.set_job(offered.copy())
	return true

# Which of `units` go when they're all sent here.
func units_for_order(units: Array[Unit]) -> Array[Unit]:
	return units

# What the selection panel shows.
func info() -> String:
	return type.title

func set_interactable_collision_layer(layer: int, value: bool) -> void:
	if layer == 0 or layer > 32: return
	set_collision_layer_value(layer, value)

func select(value: bool) -> void:
	selectable_object.is_selected = value

# Whether a unit at `pos` with a reach of `radius` touches its interaction area, on the ground plane.
func in_reach(pos: Vector3, radius: float) -> bool:
	if not _cache_reach(): return false
	return _touches(_reach_inverse * pos, _reach_half, radius)

# How far `pos` is from its interaction area on the ground plane; 0 inside it.
func area_distance(pos: Vector3) -> float:
	if not _cache_reach(): return INF
	var local := _reach_inverse * pos
	return Vector2(maxf(absf(local.x) - _reach_half.x, 0.0), maxf(absf(local.z) - _reach_half.y, 0.0)).length()

static func _touches(local: Vector3, half: Vector2, radius: float) -> bool:
	var dx := maxf(absf(local.x) - half.x, 0.0)
	var dz := maxf(absf(local.z) - half.y, 0.0)
	return dx * dx + dz * dz <= radius * radius

# How far along a move from `a` to `b` (0 to 1) a unit with a reach of `radius` first touches its
# interaction area, on the ground plane; 0 if it already does, -1 if it doesn't on the way.
# The area's box grown by the radius has rounded corners; the box grown square is a cheap first check.
func reach_along(a: Vector3, b: Vector3, radius: float) -> float:
	if not _cache_reach(): return -1.0
	var local_a := _reach_inverse * a
	var local_b := _reach_inverse * b
	var p := Vector2(local_a.x, local_a.z)
	var d := Vector2(local_b.x - local_a.x, local_b.z - local_a.z)
	var h := _reach_half
	if is_inf(_box_entry(p, d, h + Vector2(radius, radius))): return -1.0
	var enter := minf(_box_entry(p, d, h + Vector2(radius, 0.0)), _box_entry(p, d, h + Vector2(0.0, radius)))
	for corner in [h, -h, Vector2(h.x, -h.y), Vector2(-h.x, h.y)]:
		enter = minf(enter, _circle_entry(p - corner, d, radius))
	return enter if is_finite(enter) else -1.0

# The open spot cheapest for a unit at `from`: its distance plus CLAIM_COST for each claim on it. -1 if there's none.
func claim_spot(from: Vector3) -> int:
	if not _check_spots(): return -1
	var pos := Vector2(from.x, from.z)
	var best := -1
	var best_cost := INF
	for i in _spots.size():
		if _spot_open[i] == 0: continue
		var cost := pos.distance_to(Vector2(_spots[i].x, _spots[i].z)) + CLAIM_COST * _spot_claims[i]
		if cost < best_cost:
			best_cost = cost
			best = i
	if best >= 0: _spot_claims[best] += 1
	return best

func release_spot(index: int) -> void:
	_spot_claims[index] -= 1

func spot_position(index: int) -> Vector3:
	return _spots[index]

func _check_spots() -> bool:
	if not _map or not _cache_reach(): return false
	var grid := _map.nav_grid
	if _outline.is_empty():
		_outline = _reach_outline()
		_spots = _outline.duplicate()
		_spot_open.resize(_outline.size())
		_spot_claims.resize(_outline.size())
		_spots_tiles = grid.tiles_under(_outline)
	elif _spots_change >= 0 and not grid.changed_since(_spots_tiles, _spots_change):
		_spots_change = grid.changes
		return true
	_spots_change = grid.changes
	var regions := grid.regions_around(global_position)
	for i in _outline.size():
		var on := NavGrid.closest_on(regions, _outline[i])
		_spots[i] = on
		var snapped_by := Vector2(on.x - _outline[i].x, on.z - _outline[i].z).length()
		_spot_open[i] = 1 if snapped_by <= SPOT_SNAP and area_distance(on) <= SPOT_REACH + 0.05 else 0
	return true

# Points SPOT_GAP apart around the area's box grown by SPOT_REACH, on the ground.
func _reach_outline() -> PackedVector3Array:
	var h := _reach_half
	var r := SPOT_REACH
	var corners := [Vector2(h.x, h.y), Vector2(-h.x, h.y), Vector2(-h.x, -h.y), Vector2(h.x, -h.y)]
	var sides := [h.y * 2.0, h.x * 2.0, h.y * 2.0, h.x * 2.0]
	var length := (h.x + h.y) * 4.0 + TAU * r
	var count := maxi(floori(length / SPOT_GAP), 1)
	var step := length / count
	var area := _reach_inverse.affine_inverse()
	var heightmap := _map.get_heightmap()
	var points := PackedVector3Array()
	for n in count:
		var s := n * step
		var local := Vector2.ZERO
		for side in 4:
			var angle := side * PI * 0.5
			var start: Vector2 = corners[(side + 3) % 4] + Vector2.from_angle(angle) * r
			var along := Vector2.from_angle(angle + PI * 0.5)
			if s <= sides[side]:
				local = start + along * s
				break
			s -= sides[side]
			if s <= PI * 0.5 * r:
				local = corners[side] + Vector2.from_angle(angle + s / r) * r
				break
			s -= PI * 0.5 * r
		var point := area * Vector3(local.x, 0.0, local.y)
		point.y = heightmap.height_at(point.x, point.z) if heightmap else global_position.y
		points.append(point)
	return points

func _cache_reach() -> bool:
	if _reach_half != Vector2.ZERO: return true
	var box := interaction_area_shape.shape as BoxShape3D
	if not box: return false
	_reach_inverse = interaction_area_shape.global_transform.affine_inverse()
	_reach_half = Vector2(box.size.x, box.size.z) * 0.5
	return true

# The fraction of the move p → p + d at which it enters the box -half..half, or INF if it doesn't.
static func _box_entry(p: Vector2, d: Vector2, half: Vector2) -> float:
	var x := _slab(p.x, p.x + d.x, half.x)
	var z := _slab(p.y, p.y + d.y, half.y)
	var enter := maxf(x.x, z.x)
	return enter if enter <= minf(x.y, z.y) else INF

# The fraction of the move p → p + d at which it comes within radius of the origin, or INF if it doesn't.
static func _circle_entry(p: Vector2, d: Vector2, radius: float) -> float:
	var c := p.length_squared() - radius * radius
	if c <= 0.0: return 0.0
	var a := d.length_squared()
	var b := p.dot(d)
	var discriminant := b * b - a * c
	if a == 0.0 or discriminant < 0.0: return INF
	var t := (-b - sqrt(discriminant)) / a
	return t if t >= 0.0 and t <= 1.0 else INF

# The part of a move from `a` to `b` (as fractions 0 to 1) that lies within -half..half on one axis; empty if enter > leave.
static func _slab(a: float, b: float, half: float) -> Vector2:
	var d := b - a
	if is_zero_approx(d): return Vector2(0.0, 1.0) if absf(a) <= half else Vector2(1.0, 0.0)
	var t0 := (-half - a) / d
	var t1 := (half - a) / d
	return Vector2(maxf(minf(t0, t1), 0.0), minf(maxf(t0, t1), 1.0))

# After it moved (a cart let go): its reach, work spots, routes and place in the map's grid are found again.
func moved() -> void:
	_reach_half = Vector2.ZERO
	_outline.clear()
	_spots_change = -1
	RouteCache.forget(self)
	if grid_handle >= 0: _map.interactable_grid.move(grid_handle, Vector2(global_position.x, global_position.z))

# The map's other interactables within `radius` of this one, on the ground plane.
func interactables_near(radius: float) -> Array[Interactable]:
	var near: Array[Interactable] = []
	var map := _map if _map else Map.current
	if not map: return near
	map.interactable_grid.query_circle(Vector2(global_position.x, global_position.z), radius, _found)
	for interactable: Interactable in _found:
		if interactable != self: near.append(interactable)
	return near
