class_name Building extends StockHolder

var job: Job = null

# Work.
var slots: Dictionary[Script, int] = {}
var fixed: Dictionary[Script, int] = {}
var workers: Array[Unit] = []
var _jobs: Array[Job] = []
var _filled: Dictionary[Script, int] = {}
var _workforce: Workforce
var waiting_workers := 0 # For a load.

@export_category("RequiredChildren")
@export var preview_mesh: MeshInstance3D

# Construction.
var construction_complete := false
var cancelled := false
var _builders: Array[Unit] = []
var _built := 0.0
var _built_tick := 0
var _build_task: ThinkTask

const PREVIEW_TRANSPARENCY := 0.5
const BUILDING_PREVIEW_MATERIAL: ShaderMaterial = preload("res://world/buildings/building_preview_material.tres")
const WHITE_TRANSPARENT := Color("ffffff49")

func _ready() -> void:
	super._ready()
	preview_mesh.material_overlay = BUILDING_PREVIEW_MATERIAL
	preview_mesh.transparency = PREVIEW_TRANSPARENCY

func _update_lists() -> void:
	_update_workforce()
	super._update_lists()

func _priority_changed() -> void:
	if _workforce: _workforce.resort(self)
	super._priority_changed()

func is_built() -> bool:
	return construction_complete

func interaction_name(unit: Unit) -> String:
	if not can_build(): return ""
	for offered in _jobs:
		if offered is Builder and unit.type.allows_job(offered): return "Build"
	return ""

func info() -> String:
	var text := super.info() if construction_complete or cancelled else _site_info()
	if cancelled: text += "\nAbandoned"
	if _jobs.is_empty() or slots.is_empty(): return text
	text += "\nPriority %d" % priority
	for offered in _jobs:
		var job_script := offered.get_script() as Script
		text += "\n%s %d / %d" % [job_script.get_global_name(), filled(job_script), cap(job_script)]
	return text

func _site_info() -> String:
	var text := "%s\nBuilt %d%%" % [type.title, floori(build_progress() * 100.0)]
	for kind in StrategicResource.Type.values():
		if stock.allows(kind): text += "\n%s %d / %d" % [StrategicResource.Type.keys()[kind], stock.amount(kind), type.cost[kind]]
	return text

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
		set_preview_color(WHITE_TRANSPARENT)
	else:
		mesh.show()
		preview_mesh.hide()

# Whether any unit's reach touches this building's area where it is now. Placement previews move, so nothing is cached.
func units_in_reach() -> bool:
	var box := interaction_area_shape.shape as BoxShape3D
	if not box: return false
	var area := interaction_area_shape.global_transform
	var inverse := area.affine_inverse()
	var half := Vector2(box.size.x, box.size.z) * 0.5
	Units.grid.query_circle(Vector2(area.origin.x, area.origin.z), half.length() + UNIT_REACH_BOUND, _found)
	for unit: Unit in _found:
		if _touches(inverse * unit.global_position, half, unit.reach): return true
	return false

func set_preview_color(color: Color) -> void:
	preview_mesh.set_instance_shader_parameter("instance_color", color)

# A site's storage, slots and jobs are its cost, its builders and haulers; a built building's are its own, its haulers
# made here.
func _apply_type() -> void:
	_jobs.clear()
	if type: _make_jobs()
	if construction_complete or not type:
		super._apply_type()
		return
	stock.allowed = type.cost_flags()
	stock.capacity = type.cost_total()
	gives = 0
	storage = false
	_update_board()

func _make_jobs() -> void:
	slots = (type.slots if construction_complete else type.site_slots).duplicate()
	if construction_complete and job: _jobs.append(job)
	for job_script: Script in slots:
		if job and job_script == job.get_script(): continue
		var hauler: Hauler = job_script.new()
		hauler.building = self
		_jobs.append(hauler)

# Into a site, up to the rest of its cost.
func deliver(material: StrategicResource.Type, count: int, expected := 0) -> int:
	if construction_complete: return super.deliver(material, count, expected)
	_incoming[material] -= expected
	_incoming_total -= expected
	if cancelled:
		_post(material)
		return 0
	_settle()
	var added := stock.add(material, mini(count, type.cost.get(material, 0) - stock.amount(material)))
	if added == 0: _post(material)
	_plan_build()
	if added > 0: _wake_workers()
	return added

# What its haulers still bring of `material`, less what's on its way: the rest of a site's cost, or a storage's room.
func need_of(material: int) -> int:
	if storage: return room() if stock.allows(material) else 0
	if construction_complete or cancelled or not type: return 0
	return maxi(type.cost.get(material, 0) - stock.amount(material) - _incoming[material], 0)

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
	_update_lists()

func _wake_workers() -> void:
	if waiting_workers == 0: return
	for worker in workers:
		var hauler := worker.current_job as Hauler
		if hauler: hauler.wake_up()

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
	set_interactable_collision_layer(CollisionLayer.WORLD, true)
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
