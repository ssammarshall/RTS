class_name Building extends StaticBody3D

signal removed(building: Building)

const UNIT_REACH_BOUND := 3.0 # More than any unit's reach.
const AREA_BOUND := 16.0 # More than any building's area reaches from its position.
const SPOT_GAP := 1.2 # Two capsule radii plus the separation gap.
const SPOT_REACH := 1.2 # A unit arrives within 0.25 m of its spot, inside a capsule's 1.5 m reach.
const SPOT_SNAP := 0.5 # A spot further than this from the navmesh is blocked, and one moved out of SPOT_REACH too.
const CLAIM_COST := 2.4 # Metres each claim already on a spot adds to it.

var stock := Stockpile.new()
@export var type: BuildingType:
	set(value):
		type = value
		if value: priority = value.priority
		_apply_type()
@export var faction: Faction:
	set(value):
		faction = value
		if grid_handle >= 0: stock.faction = value
		_update_workforce()
		_update_board()
@export var item_data: ItemData
var job: Job = null

# Work.
var priority := 3:
	set(value):
		priority = value
		if _workforce: _workforce.resort(self)
		_update_board()
var slots: Dictionary[Script, int] = {}
var fixed: Dictionary[Script, int] = {}
var workers: Array[Unit] = []
var _jobs: Array[Job] = []
var _filled: Dictionary[Script, int] = {}
var _workforce: Workforce

# Hauling: what it may give, whether it's a built storage, stock promised to haulers and loads on their way, its workers
# waiting for a load (its own haulers waiting for its outputs also queued), and what it posted on its faction's board.
var gives := 0
var storage := false
var waiting_workers := 0
var _output_queue: Array[Hauler] = []
var _reserved := _per_material()
var _incoming := _per_material()
var _incoming_total := 0
var _full := false
var _board: Logistics
var _posted_spare := _per_material()
var _posted_unmet := _per_material()
var _posted_priority := 0
var _posted_storage := false
var _posted_room := 0
var _posted_room_flags := 0

@export_category("RequiredChildren")
@export var mesh: Node3D
@export var preview_mesh: MeshInstance3D
@export var collision_shape: CollisionShape3D
@export var building_area: Area3D
@export var building_area_collision_shape: CollisionShape3D
@export var selectable_object: SelectableObject

# Construction.
var construction_complete := false
var cancelled := false
var removed_when_empty := false
var _builders: Array[Unit] = []
var _built := 0.0
var _built_tick := 0
var _build_task: ThinkTask

const PREVIEW_TRANSPARENCY := 0.5

var grid_handle := -1 # In the map's building_grid while the building is under the map.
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
	grid_handle = map.building_grid.insert(self, Vector2(global_position.x, global_position.z))
	stock.faction = faction
	stock.changed = _on_stock_changed
	_update_workforce()
	_update_board()
	if get_collision_layer_value(Global.COLLISION_LAYER.WORLD): map.nav_grid.add_obstruction(self)

func _exit_tree() -> void:
	if grid_handle < 0: return
	_map.building_grid.remove(grid_handle)
	_map.nav_grid.remove_obstruction(self)
	stock.faction = null
	grid_handle = -1
	_update_workforce()
	_update_board()
	RouteCache.forget(self)
	_map = null

func _ready() -> void:
	select(false)
	
	set_building_collision_layer(Global.COLLISION_LAYER.BUILDING, true)
	building_area.set_collision_layer_value(Global.COLLISION_LAYER.BUILDING, true)
	building_area.set_collision_mask_value(Global.COLLISION_LAYER.BUILDING, true)
	
	preview_mesh.material_overlay = Global.BUILDING_PREVIEW_MATERIAL
	preview_mesh.transparency = PREVIEW_TRANSPARENCY

# This function needs to be overriden by Node inheriting Building.
func unit_interaction(_unit: Unit) -> void:
	pass

# What `unit` interacting here would do, for the third-person prompt; empty if nothing.
func interaction_name(unit: Unit) -> String:
	if not can_build(): return ""
	for offered in _jobs:
		if offered is Builder and unit.type.allows_job(offered): return "Build"
	return ""

# Off the board before its workers are freed, so none takes its load here.
func remove() -> void:
	queue_free()
	_update_workforce()
	_update_board()
	removed.emit(self)
	if not construction_complete: _dismiss_builders()
	else:
		for unit in workers.duplicate():
			if unit.current_job is Hauler: unit.set_job(null)
	if _build_task: Scheduler.remove(_build_task)

# The jobs it hands out: a site's builders and haulers, or a built building's own job.
func jobs() -> Array[Job]:
	return _jobs

# The job to hand out next: the one with the most free slots, of those `unit` may take if it's given.
func work_job(unit: Unit = null) -> Job:
	var best: Job = null
	var best_free := -(1 << 30)
	for offered in _jobs:
		if unit and not unit.type.allows_job(offered): continue
		var free := free_slots(offered.get_script())
		if free > best_free:
			best = offered
			best_free = free
	return best

func has_free_slot() -> bool:
	for offered in _jobs:
		if free_slots(offered.get_script()) > 0: return true
	return false

# With `take_over`, a full building frees a worker's place for the unit.
func assign_worker(unit: Unit, take_over := false) -> bool:
	var offered := work_job(unit)
	if not offered or not unit.type.allows_job(offered): return false
	if not has_slot_for(offered) and not (take_over and make_room(offered) and has_slot_for(offered)): return false
	unit.set_job(offered.copy())
	return true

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
	return cap(job_script) - filled(job_script)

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
	var joined := faction.workforce if faction and not _jobs.is_empty() and grid_handle >= 0 and not slots.is_empty() and not is_queued_for_deletion() else null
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

# After it moved (a cart let go): its reach, work spots, routes and place in the map's grid are found again.
func moved() -> void:
	_reach_half = Vector2.ZERO
	_outline.clear()
	_spots_change = -1
	RouteCache.forget(self)
	if grid_handle >= 0: _map.building_grid.move(grid_handle, Vector2(global_position.x, global_position.z))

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

# A site's storage, slots and jobs are its cost, its builders and haulers; a built building's are its own, its haulers
# made here.
func _apply_type() -> void:
	_jobs.clear()
	if not type:
		stock.allowed = 0
		stock.capacity = 0
		return
	stock.allowed = type.stores if construction_complete else type.cost_flags()
	stock.capacity = type.capacity if construction_complete else type.cost_total()
	slots = (type.slots if construction_complete else type.site_slots).duplicate()
	gives = type.gives if construction_complete else 0
	storage = construction_complete and type.storage
	if construction_complete and job: _jobs.append(job)
	for job_script: Script in slots:
		if job and job_script == job.get_script(): continue
		var hauler: Hauler = job_script.new()
		hauler.building = self
		_jobs.append(hauler)
	_update_board()

# Up to `count` of `material` toward the site's cost, or into a built building that stores it, of which `expected` was on
# its way; returns how much it took.
func deliver(material: StrategicResource.Type, count: int, expected := 0) -> int:
	_incoming[material] -= expected
	_incoming_total -= expected
	if storage:
		var stored := stock.add(material, mini(count, room()))
		if stored == 0: _post(material)
		return stored
	if construction_complete:
		var returned := stock.add(material, count)
		if returned == 0: _post(material)
		return returned
	if cancelled:
		_post(material)
		return 0
	_settle()
	var added := stock.add(material, mini(count, type.cost.get(material, 0) - stock.amount(material)))
	if added == 0: _post(material)
	_plan_build()
	if added > 0: _wake_workers()
	return added

func takes_back(material: StrategicResource.Type) -> bool:
	return construction_complete and not is_queued_for_deletion() and stock.allows(material) and room() > 0

# What it may give of `material`: its stock less what's promised to haulers.
func spare_of(material: int) -> int:
	return stock.amount(material) - _reserved[material] if gives & (1 << material) else 0

# What its haulers still bring of `material`, less what's on its way: the rest of a site's cost, or a storage's room.
func need_of(material: int) -> int:
	if storage: return room() if stock.allows(material) else 0
	if construction_complete or cancelled or not type: return 0
	return maxi(type.cost.get(material, 0) - stock.amount(material) - _incoming[material], 0)

# A storage's space less what's on its way.
func room() -> int:
	return maxi(stock.capacity - stock.total - _incoming_total, 0)

func reserve(material: int, count: int) -> void:
	_reserved[material] += count
	_post(material)

func unreserve(material: int, count: int) -> void:
	_reserved[material] -= count
	_post(material)

func expect(material: int, count: int) -> void:
	_incoming[material] += count
	_incoming_total += count
	_post(material)

func unexpect(material: int, count: int) -> void:
	_incoming[material] -= count
	_incoming_total -= count
	_post(material)

# Hands a hauler the stock reserved for it; returns how much there was. Nothing if it stopped giving (a cart taken up).
func pick_up(material: int, count: int) -> int:
	_reserved[material] -= count
	var taken := take(material, count) if gives & (1 << material) else 0
	if taken == 0: _post(material)
	return taken

func take(material: StrategicResource.Type, count: int) -> int:
	return stock.take(material, count)

func board() -> Logistics:
	return _board

# A site with deliveries is left where it is as a pile that haulers empty; one without goes.
func cancel() -> void:
	if construction_complete or cancelled: return
	if stock.total == 0:
		remove()
		return
	cancelled = true
	removed_when_empty = true
	_dismiss_builders()
	if _build_task:
		Scheduler.remove(_build_task)
		_build_task = null
	gives = (1 << StrategicResource.Type.size()) - 1
	slots.clear()
	_jobs.clear()
	_update_workforce()
	_update_board()

func _on_stock_changed(material: int) -> void:
	_post(material)
	if removed_when_empty and stock.total == 0: remove()

# Moves what it posts to the board it's on now, at its priority now, as a storage or not.
func _update_board() -> void:
	var on: Logistics = faction.logistics if faction and grid_handle >= 0 and not is_queued_for_deletion() else null
	if on != _board or priority != _posted_priority or storage != _posted_storage:
		if _board:
			for material in _posted_spare.size():
				_board.post(self, material, 0, -_posted_spare[material], -_posted_unmet[material], _posted_priority, not _posted_storage)
			_board.post_room(self, _posted_room_flags, 0, -_posted_room)
		_posted_spare.fill(0)
		_posted_unmet.fill(0)
		_posted_room = 0
		_board = on
		_posted_priority = priority
		_posted_storage = storage
	for material in _posted_spare.size(): _post(material)

# Its unmet need is what's below its minimum, which lower priorities can't take: all of a site's need. A storage's
# minimum is 0 and its maximum its capacity (decided 2026-10-26).
func _post(material: int) -> void:
	if storage: _check_room()
	if not _board: return
	var spare := spare_of(material)
	var unmet := 0 if storage else need_of(material)
	var spare_delta := spare - _posted_spare[material]
	var unmet_delta := unmet - _posted_unmet[material]
	if spare_delta == 0 and unmet_delta == 0: return
	_posted_spare[material] = spare
	_posted_unmet[material] = unmet
	_board.post(self, material, spare, spare_delta, unmet_delta, priority, not storage)
	if unmet_delta > 0: _wake_workers()
	if spare_delta > 0 and not _output_queue.is_empty(): _wake_output_queue(ceili(spare_delta / float(Logistics.LOAD)))

# A full storage's haulers wait until there's room again. The board knows its room for each material it takes.
func _check_room() -> void:
	var free_room := room()
	if _full and free_room > 0: _wake_workers()
	_full = free_room == 0
	if not _board or free_room == _posted_room and stock.allowed == _posted_room_flags: return
	if stock.allowed != _posted_room_flags:
		_board.post_room(self, _posted_room_flags, 0, -_posted_room)
		_posted_room = 0
		_posted_room_flags = stock.allowed
	_board.post_room(self, stock.allowed, free_room, free_room - _posted_room)
	_posted_room = free_room

# Until it has outputs to spare. A hauler is queued once until it's woken.
func wait_for_outputs(hauler: Hauler) -> void:
	if hauler.output_queued: return
	hauler.output_queued = true
	_output_queue.append(hauler)

func forget_output_wait(hauler: Hauler) -> void:
	if not hauler.output_queued: return
	hauler.output_queued = false
	_output_queue.erase(hauler)

func _wake_output_queue(count: int) -> void:
	while count > 0 and not _output_queue.is_empty():
		var hauler: Hauler = _output_queue.pop_back()
		hauler.output_queued = false
		if hauler.wake_up(): count -= 1

func _wake_workers() -> void:
	if waiting_workers == 0: return
	for worker in workers:
		var hauler := worker.current_job as Hauler
		if hauler: hauler.wake_up()

static func _per_material() -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(StrategicResource.Type.size())
	return counts

func add_builder(unit: Unit) -> void:
	_settle()
	_builders.append(unit)
	_plan_build()

func remove_builder(unit: Unit) -> void:
	_settle()
	_builders.erase(unit)
	_plan_build()

func build_progress() -> float:
	return 1.0 if construction_complete else _built_by(Scheduler.tick) / type.build_seconds

# Whether what's been delivered allows more building than is done.
func can_build() -> bool:
	return not construction_complete and not cancelled and _built_by(Scheduler.tick) < _buildable()

func _built_by(tick: int) -> float:
	return minf(_built + _builders.size() * float(tick - _built_tick) / Engine.physics_ticks_per_second, _buildable())

# A site's capacity is its whole cost.
func _buildable() -> float:
	return type.build_seconds if stock.total >= stock.capacity else type.build_seconds * stock.total / stock.capacity

func _settle() -> void:
	if construction_complete: return
	_built = _built_by(Scheduler.tick)
	_built_tick = Scheduler.tick

# Thinks again when the builders here will have built all that's delivered; finishes once it's all built.
func _plan_build() -> void:
	if construction_complete: return
	if _built >= type.build_seconds:
		complete_construction()
		return
	var left := _buildable() - _built
	if _builders.is_empty() or left <= 0.0:
		if _build_task: Scheduler.schedule_in(_build_task, INF)
		for unit in _builders:
			var builder := unit.current_job as Builder
			if builder: builder.stop_building()
		return
	if not _build_task: _build_task = Scheduler.add(_on_build_think, INF)
	Scheduler.schedule_in(_build_task, left / _builders.size())

func _on_build_think(_delta: float) -> void:
	_settle()
	_plan_build()

# Built now, using up the cost delivered.
func complete_construction() -> void:
	if construction_complete or cancelled: return
	construction_complete = true
	for material in type.cost: stock.take(material, type.cost[material])
	_apply_type()
	if _build_task:
		Scheduler.remove(_build_task)
		_build_task = null
	display_building_preview(false)
	set_building_collision_layer(Global.COLLISION_LAYER.WORLD, true)
	if _map: _map.nav_grid.add_obstruction(self)
	_update_workforce()
	_offer_slots()
	SignalBus.building_constructed.emit(self)
	_dismiss_builders()

# Once built, builders take its job where they may and there's a slot, the site's slots given back first so they don't
# count against the building's. The rest, and anyone else building here, stop.
func _dismiss_builders() -> void:
	var crew := workers.duplicate()
	if construction_complete:
		for unit in crew: unit.current_job.work_at(unit, null)
	for unit in crew:
		if not construction_complete or not assign_worker(unit): unit.set_job(null)
	for unit in _builders.duplicate(): unit.set_command(null)
