class_name Building extends StaticBody3D

signal removed(building: Building)

const UNIT_REACH_BOUND := 3.0 # More than any unit's reach.
const AREA_BOUND := 16.0 # More than any building's area reaches from its position.

var stock := Stockpile.new()
@export var type: BuildingType:
	set(value):
		type = value
		stock.allowed = value.stores if value else 0
		stock.capacity = value.capacity if value else 0
		if value:
			priority = value.priority
			slots = value.slots.duplicate()
@export var faction: Faction:
	set(value):
		faction = value
		if grid_handle >= 0: stock.faction = value
		_update_workforce()
@export var item_data: ItemData
var job: Job = null

# Work.
var priority := 3:
	set(value):
		priority = value
		if _workforce: _workforce.resort(self)
var slots: Dictionary[Script, int] = {}
var fixed: Dictionary[Script, int] = {}
var workers: Array[Unit] = []
var _filled: Dictionary[Script, int] = {}
var _workforce: Workforce

@export_category("RequiredChildren")
@export var mesh: Node3D
@export var preview_mesh: MeshInstance3D
@export var collision_shape: CollisionShape3D
@export var building_area: Area3D
@export var building_area_collision_shape: CollisionShape3D
@export var selectable_object: SelectableObject

# Construction.
var construction_complete := false
var pending_workers: Array[Unit] = []

# Preview.
var preview_material := ShaderMaterial.new()

var grid_handle := -1 # In the map's building_grid while the building is under the map.
var _map: Map
var _reach_inverse: Transform3D # Placed buildings don't move, so the area's frame is cached on first use.
var _reach_half := Vector2.ZERO

static var _found: Array = []

func _enter_tree() -> void:
	var map := Map.current
	if not map or not map.is_ancestor_of(self): return
	_map = map
	grid_handle = map.building_grid.insert(self, Vector2(global_position.x, global_position.z))
	stock.faction = faction
	_update_workforce()
	if get_collision_layer_value(Global.COLLISION_LAYER.WORLD): map.nav_grid.add_obstruction(self)

func _exit_tree() -> void:
	if grid_handle < 0: return
	_map.building_grid.remove(grid_handle)
	_map.nav_grid.remove_obstruction(self)
	stock.faction = null
	grid_handle = -1
	_update_workforce()
	_map = null

func _ready() -> void:
	select(false)
	
	set_building_collision_layer(Global.COLLISION_LAYER.BUILDING, true)
	building_area.set_collision_layer_value(Global.COLLISION_LAYER.BUILDING, true)
	building_area.set_collision_mask_value(Global.COLLISION_LAYER.BUILDING, true)
	
	preview_mesh.material_overlay = preview_material
	preview_material.shader = Global.BUILDING_PREVIEW

# This function needs to be overriden by Node inheriting Building.
func unit_interaction(_unit: Unit) -> void:
	pass

# What `unit` interacting here would do, for the third-person prompt; empty if nothing.
func interaction_name(_unit: Unit) -> String:
	return "" if construction_complete else "Build"

func remove() -> void:
	removed.emit(self)
	for unit in pending_workers:
		if is_instance_valid(unit) and unit.command is InteractCommand and (unit.command as InteractCommand).target == self:
			unit.set_command(null)
	pending_workers.clear()
	queue_free()
	_update_workforce()

# With `take_over`, a full building frees a worker's place for the unit.
func assign_worker(unit: Unit, take_over := false) -> void:
	if construction_complete:
		give_job(unit, take_over)
		return
	if not pending_workers.has(unit): pending_workers.append(unit)
	unit.set_command(InteractCommand.new(self))

func give_job(unit: Unit, take_over := false) -> void:
	if not job or not unit.type.allows_job(job): return
	if not has_slot_for(job) and not (take_over and make_room(job) and has_slot_for(job)): return
	unit.set_job(job.copy())

# Frees the place of the newest worker in the job that the player isn't driving; false if there's none.
func make_room(job_template: Job) -> bool:
	var job_script := job_template.get_script() as Script
	for i in range(workers.size() - 1, -1, -1):
		var worker := workers[i]
		if worker.driven or worker.current_job.get_script() != job_script: continue
		worker.set_job(null)
		return true
	return false

func cap(job_script: Script) -> int:
	return fixed.get(job_script, slots.get(job_script, 0))

func filled(job_script: Script) -> int:
	return _filled.get(job_script, 0)

func free_slots(job_script: Script) -> int:
	return cap(job_script) - filled(job_script) if construction_complete else 0

func has_slot_for(job_template: Job) -> bool:
	return free_slots(job_template.get_script()) > 0

func take_slot(unit: Unit, job_script: Script) -> void:
	workers.append(unit)
	_filled[job_script] = filled(job_script) + 1

func release_slot(unit: Unit, job_script: Script) -> void:
	workers.erase(unit)
	_filled[job_script] = filled(job_script) - 1
	_offer_slots()

# A count below 0 hands the job back to auto-sort.
func set_fixed(job_script: Script, count: int) -> void:
	if count < 0: fixed.erase(job_script)
	else: fixed[job_script] = mini(count, slots.get(job_script, 0))
	for i in range(workers.size() - 1, -1, -1):
		if filled(job_script) <= cap(job_script): break
		if workers[i].current_job.get_script() == job_script: workers[i].set_job(null)
	_offer_slots()

func _offer_slots() -> void:
	if _workforce: _workforce.wake()

func _update_workforce() -> void:
	var joined := faction.workforce if faction and job and grid_handle >= 0 and construction_complete and not slots.is_empty() and not is_queued_for_deletion() else null
	if joined == _workforce: return
	if _workforce: _workforce.remove_building(self)
	_workforce = joined
	if _workforce: _workforce.add_building(self)

func select(value: bool) -> void:
	selectable_object.is_selected = value

func display_building_preview(display: bool) -> void:
	if display:
		mesh.hide()
		preview_mesh.show()
		set_preview_color(Global.WHITE_TRANSPARENT)
	else:
		mesh.show()
		preview_mesh.hide()

# Whether a unit at `pos` with a reach of `radius` touches this building's area, on the ground plane.
func in_reach(pos: Vector3, radius: float) -> bool:
	if not _cache_reach(): return false
	return _touches(_reach_inverse * pos, _reach_half, radius)

# Whether any unit's reach touches this building's area where it is now. Placement previews move, so nothing is cached.
func units_in_reach() -> bool:
	var box := building_area_collision_shape.shape as BoxShape3D
	if not box: return false
	var area := building_area_collision_shape.global_transform
	var inverse := area.affine_inverse()
	var half := Vector2(box.size.x, box.size.z) * 0.5
	Units.grid.query_circle(Vector2(area.origin.x, area.origin.z), half.length() + UNIT_REACH_BOUND, _found)
	for unit: Unit in _found:
		if _touches(inverse * unit.global_position, half, unit.reach): return true
	return false

# How far `pos` is from this building's area on the ground plane; 0 inside it.
func area_distance(pos: Vector3) -> float:
	if not _cache_reach(): return INF
	var local := _reach_inverse * pos
	return Vector2(maxf(absf(local.x) - _reach_half.x, 0.0), maxf(absf(local.z) - _reach_half.y, 0.0)).length()

static func _touches(local: Vector3, half: Vector2, radius: float) -> bool:
	var dx := maxf(absf(local.x) - half.x, 0.0)
	var dz := maxf(absf(local.z) - half.y, 0.0)
	return dx * dx + dz * dz <= radius * radius

# How far along a move from `a` to `b` (0 to 1) a unit with a reach of `radius` first touches this
# building's area, on the ground plane; 0 if it already does, -1 if it doesn't on the way.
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

func _cache_reach() -> bool:
	if _reach_half != Vector2.ZERO: return true
	var box := building_area_collision_shape.shape as BoxShape3D
	if not box: return false
	_reach_inverse = building_area_collision_shape.global_transform.affine_inverse()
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

# The map's other buildings within `radius` of this one, on the ground plane.
func buildings_near(radius: float) -> Array[Building]:
	var near: Array[Building] = []
	var map := _map if _map else Map.current
	if not map: return near
	map.building_grid.query_circle(Vector2(global_position.x, global_position.z), radius, _found)
	for building: Building in _found:
		if building != self: near.append(building)
	return near

func get_item_type() -> ItemData.Type:
	return item_data.type if item_data else ItemData.Type.NONE

func set_building_collision_layer(layer: int, value: bool) -> void:
	if layer == 0 or layer > 32: return
	
	set_collision_layer_value(layer, value)

func set_preview_color(color: Color) -> void:
	preview_mesh.set_instance_shader_parameter("instance_color", color)

func start_construction() -> void:
	display_building_preview(false) # Show Building.
	set_building_collision_layer(Global.COLLISION_LAYER.WORLD, true) # Allow Building to interact with world.
	construction_complete = true
	if _map: _map.nav_grid.add_obstruction(self)
	_update_workforce()
	SignalBus.building_constructed.emit(self)

	for unit in pending_workers:
		if not is_instance_valid(unit): continue
		if unit.command is InteractCommand and (unit.command as InteractCommand).target == self:
			give_job(unit)
	pending_workers.clear()
