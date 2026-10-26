class_name Workforce extends RefCounted
# A faction's idle workers and its built buildings with job slots. Auto-sort fills open slots on scheduled thinks:
# idle workers first, at the highest priority (1) they can work, nearest first. A building whose slot stays open for
# STEAL_DELAY takes a worker from the lowest-priority building that has one. Counts the player set are never taken from.

const BUDGET_USEC := 500
const STEAL_DELAY := 5.0

var auto_sort := true:
	set(value):
		auto_sort = value
		if value: wake()

var _idle: Array[Unit] = []
var _idle_index: Dictionary[Unit, int] = {}
var _buildings: Array[Building] = []
var _waiting: Dictionary[Building, int] = {}
var _task: ThinkTask

func idle_count() -> int:
	return _idle.size()

func set_idle(unit: Unit, idle: bool) -> void:
	var index: int = _idle_index.get(unit, -1)
	if idle == (index >= 0): return
	if idle:
		_idle_index[unit] = _idle.size()
		_idle.append(unit)
		wake()
		return
	var last: Unit = _idle.pop_back()
	_idle_index.erase(unit)
	if last != unit:
		_idle[index] = last
		_idle_index[last] = index

func add_building(building: Building) -> void:
	_buildings.insert(_buildings.bsearch_custom(building, _ranks_before, false), building)
	wake()

func remove_building(building: Building) -> void:
	_buildings.erase(building)
	_waiting.erase(building)

func resort(building: Building) -> void:
	_buildings.erase(building)
	add_building(building)

func wake() -> void:
	if not _task: _task = Scheduler.add(_think, INF)
	Scheduler.wake(_task)

static func _ranks_before(a: Building, b: Building) -> bool:
	return a.priority < b.priority

func _think(_delta: float) -> void:
	if not auto_sort: return
	var deadline := Time.get_ticks_usec() + BUDGET_USEC
	var open: Array[Building] = _buildings.filter(func(building: Building) -> bool: return building.has_free_slot())
	var spots := PackedVector2Array()
	var jobs: Array[Array] = []
	for building in open:
		spots.append(Vector2(building.global_position.x, building.global_position.z))
		jobs.append(building.jobs())
	var i := _idle.size() - 1
	while i >= 0 and not open.is_empty():
		if Time.get_ticks_usec() >= deadline:
			Scheduler.wake(_task)
			return
		var unit := _idle[i]
		i -= 1
		if unit.driven: continue
		var building := _best_for(unit, open, spots, jobs)
		if building: building.assign_worker(unit)
	_steal(deadline)

# The nearest building with a slot the unit may take, at the highest priority that has one. Only a building nearer
# than the best so far is checked for a slot.
func _best_for(unit: Unit, open: Array[Building], spots: PackedVector2Array, jobs: Array[Array]) -> Building:
	var best: Building = null
	var best_distance := INF
	var pos := Vector2(unit.global_position.x, unit.global_position.z)
	for b in open.size():
		var building := open[b]
		if best and building.priority > best.priority: break
		var distance := pos.distance_squared_to(spots[b])
		if distance >= best_distance: continue
		if not _takes(building, jobs[b], unit): continue
		best = building
		best_distance = distance
	return best

static func _takes(building: Building, jobs: Array, unit: Unit) -> bool:
	for job: Job in jobs:
		if building.free_slots(job.get_script()) > 0 and unit.type.allows_job(job): return true
	return false

func _steal(deadline: int) -> void:
	var delay := roundi(STEAL_DELAY * Engine.physics_ticks_per_second)
	var next := -1
	for building in _buildings:
		var job_script := building.work_job().get_script() as Script
		if building.free_slots(job_script) <= 0 or building.fixed.has(job_script):
			_waiting.erase(building)
			continue
		var since: int = _waiting.get_or_add(building, Scheduler.tick)
		if Scheduler.tick - since < delay:
			next = since + delay if next < 0 else mini(next, since + delay)
			continue
		while building.free_slots(job_script) > 0:
			if Time.get_ticks_usec() >= deadline:
				Scheduler.wake(_task)
				return
			var worker := _donor_worker(building)
			if not worker: break
			building.assign_worker(worker)
			if not worker.current_job or worker.current_job.workplace != building: break
		if building.free_slots(job_script) <= 0: _waiting.erase(building)
	if next >= 0 and not _task.is_scheduled(): Scheduler.schedule_in(_task, float(next - Scheduler.tick) / Engine.physics_ticks_per_second)

# A worker of the lowest-priority building below `building` that has one it may give up.
func _donor_worker(building: Building) -> Unit:
	for i in range(_buildings.size() - 1, -1, -1):
		var donor := _buildings[i]
		if donor.priority <= building.priority: return null
		for w in range(donor.workers.size() - 1, -1, -1):
			var worker := donor.workers[w]
			if worker.driven or not worker.type.allows_job(building.work_job()) or donor.fixed.has(worker.current_job.get_script()): continue
			return worker
	return null
