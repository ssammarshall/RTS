class_name Building extends Interactable

var stock := Stockpile.new()
@export var faction: Faction:
	set(value):
		faction = value
		if grid_handle >= 0: stock.faction = value
		_update_workforce()
		_update_board()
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
@export var preview_mesh: MeshInstance3D

# Construction.
var construction_complete := false
var cancelled := false
var removed_when_empty := false
var _builders: Array[Unit] = []
var _built := 0.0
var _built_tick := 0
var _build_task: ThinkTask

const PREVIEW_TRANSPARENCY := 0.5

func _enter_tree() -> void:
	super._enter_tree()
	if grid_handle < 0: return
	stock.faction = faction
	stock.changed = _on_stock_changed
	_update_workforce()
	_update_board()

func _exit_tree() -> void:
	stock.faction = null
	super._exit_tree()

func _ready() -> void:
	super._ready()
	preview_mesh.material_overlay = Global.BUILDING_PREVIEW_MATERIAL
	preview_mesh.transparency = PREVIEW_TRANSPARENCY

func _type_changed() -> void:
	if type: priority = type.priority
	_apply_type()

func _leave() -> void:
	_update_workforce()
	_update_board()

func is_built() -> bool:
	return construction_complete

func interaction_name(unit: Unit) -> String:
	if not can_build(): return ""
	for offered in _jobs:
		if offered is Builder and unit.type.allows_job(offered): return "Build"
	return ""

# Off the board before its workers are freed, so none takes its load here.
func remove() -> void:
	super.remove()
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

func display_building_preview(display: bool) -> void:
	if display:
		mesh.hide()
		preview_mesh.show()
		set_preview_color(Global.WHITE_TRANSPARENT)
	else:
		mesh.show()
		preview_mesh.hide()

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

# Hands a hauler the stock reserved for it; returns how much there was. Nothing if it stopped giving.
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
