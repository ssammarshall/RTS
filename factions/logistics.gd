class_name Logistics extends RefCounted
# A faction's board of stock. Per material: the buildings with some to spare and how much in all, and what buildings
# still need below their minimums, by priority. A hauler takes the nearest stock its priority may take. One that finds
# none waits here, and a wake-only think wakes as many as the stock that may have come for them can serve.

const PRIORITIES := 5
const LOAD := 10

var _suppliers: Array[Array] = []
var _supplier_index: Array[Dictionary] = []
var _free := PackedInt64Array()
var _unmet := PackedInt64Array() # By material * PRIORITIES + priority - 1, as are the queues.
var _queues: Array[Array] = []
var _heads := PackedInt32Array()
var _queued := PackedInt32Array()
var _dirty := 0
var _task: ThinkTask

func _init() -> void:
	var materials := StrategicResource.Type.size()
	for material in materials:
		_suppliers.append([])
		_supplier_index.append({})
	_free.resize(materials)
	_queued.resize(materials)
	_unmet.resize(materials * PRIORITIES)
	for i in materials * PRIORITIES: _queues.append([])
	_heads.resize(materials * PRIORITIES)

# A building's spare stock of `material` is now `spare`, changed by `spare_delta`; what it needs changed by `need_delta`.
func post(building: Building, material: int, spare: int, spare_delta: int, need_delta: int, priority: int) -> void:
	_free[material] += spare_delta
	_unmet[material * PRIORITIES + priority - 1] += need_delta
	var index: int = _supplier_index[material].get(building, -1)
	if spare > 0 and index < 0:
		_supplier_index[material][building] = _suppliers[material].size()
		_suppliers[material].append(building)
	elif spare <= 0 and index >= 0:
		var last: Building = _suppliers[material].pop_back()
		_supplier_index[material].erase(building)
		if last != building:
			_suppliers[material][index] = last
			_supplier_index[material][last] = index
	if _queued[material] > 0:
		_dirty |= 1 << material
		Scheduler.wake(_task)

# What a building at `priority` may take of `material`: the spare stock less what higher priorities still need.
func available(material: int, priority: int) -> int:
	var free := _free[material]
	for p in priority - 1: free -= _unmet[material * PRIORITIES + p]
	return free

# The supplier of `material` nearest `to`, if a building at `priority` may take any.
func nearest_source(material: int, to: Vector3, priority: int, exclude: Building) -> Building:
	if available(material, priority) <= 0: return null
	var best: Building = null
	var best_distance := INF
	for building: Building in _suppliers[material]:
		if building == exclude: continue
		var distance := to.distance_squared_to(building.global_position)
		if distance < best_distance:
			best_distance = distance
			best = building
	return best

# Until `material` may have come for it. A job is queued once per material until it's woken.
func wait(job: Hauler, material: int, priority: int) -> void:
	var bit := 1 << material
	if job.queued & bit: return
	job.queued |= bit
	_queues[material * PRIORITIES + priority - 1].append(job)
	_queued[material] += 1
	if not _task: _task = Scheduler.add(_think, INF)

# A job that ended leaves the queues it's in.
func forget(job: Job) -> void:
	for material in _free.size():
		if job.queued & (1 << material) == 0: continue
		for q in range(material * PRIORITIES, (material + 1) * PRIORITIES):
			var at := _queues[q].find(job, _heads[q])
			if at >= 0:
				_queues[q].remove_at(at)
				_queued[material] -= 1
				break
	job.queued = 0

# For each material that changed, wakes the waiting haulers each priority's share of it can serve, highest first.
func _think(_delta: float) -> void:
	var dirty := _dirty
	_dirty = 0
	for material in _free.size():
		if dirty & (1 << material) == 0: continue
		var free := _free[material]
		for p in PRIORITIES:
			if free <= 0: break
			_wake(material, p, ceili(free / float(LOAD)))
			free -= _unmet[material * PRIORITIES + p]

func _wake(material: int, p: int, count: int) -> void:
	var q := material * PRIORITIES + p
	var queue := _queues[q]
	var head := _heads[q]
	var bit := 1 << material
	while count > 0 and head < queue.size():
		var job: Hauler = queue[head]
		queue[head] = null
		head += 1
		_queued[material] -= 1
		job.queued &= ~bit
		if job.wake_up(): count -= 1
	if head >= queue.size():
		queue.clear()
		head = 0
	elif head >= 64 and head * 2 >= queue.size():
		_queues[q] = queue.slice(head)
		head = 0
	_heads[q] = head
