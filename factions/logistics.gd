class_name Logistics extends RefCounted
# A faction's board of stock. Per material: the buildings with some to spare and how much in all, and what buildings
# still need below their minimums, by priority. A hauler takes the nearest stock its priority may take; a storage's
# haulers only take outputs, the stock spare anywhere but at a storage. One that finds none waits here, and a wake-only
# think wakes as many as the stock that may have come for them can serve.

const PRIORITIES := 5
const LOAD := 10

var _suppliers: Array[Array] = [] # By line (_line): every supplier of a material, then the outputs'.
var _supplier_index: Array[Dictionary] = []
var _free := PackedInt64Array()
var _free_outputs := PackedInt64Array()
var _unmet := PackedInt64Array() # By material * PRIORITIES + priority - 1.
var _queues: Array[Array] = [] # By line * PRIORITIES + priority - 1 (_line).
var _heads := PackedInt32Array()
var _queued := PackedInt32Array() # By line, as are the dirty bits and a job's `queued`.
var _dirty := 0
var _task: ThinkTask

func _init() -> void:
	var materials := StrategicResource.Type.size()
	for line in materials * 2:
		_suppliers.append([])
		_supplier_index.append({})
	_free.resize(materials)
	_free_outputs.resize(materials)
	_unmet.resize(materials * PRIORITIES)
	_queued.resize(materials * 2)
	for i in _queued.size() * PRIORITIES: _queues.append([])
	_heads.resize(_queues.size())

# A building's spare stock of `material` is now `spare`, changed by `spare_delta`; what it needs changed by
# `unmet_delta`. An output is spare stock anywhere but at a storage.
func post(building: Building, material: int, spare: int, spare_delta: int, unmet_delta: int, priority: int, output: bool) -> void:
	_free[material] += spare_delta
	if output: _free_outputs[material] += spare_delta
	_unmet[material * PRIORITIES + priority - 1] += unmet_delta
	if _supplier_index[material].has(building) != (spare > 0):
		_relist(material, building)
		if output: _relist(material + _free.size(), building)
	var dirty := 1 << material if _queued[material] > 0 else 0
	var outputs := material + _free.size()
	if output and _queued[outputs] > 0: dirty |= 1 << outputs
	if dirty:
		_dirty |= dirty
		Scheduler.wake(_task)

# What a building at `priority` may take of `material`: the spare stock less what higher priorities still need.
func available(material: int, priority: int, outputs := false) -> int:
	var free := _free[material]
	for p in priority - 1: free -= _unmet[material * PRIORITIES + p]
	return mini(free, _free_outputs[material]) if outputs else free

# The supplier of `material` nearest `to`, if a building at `priority` may take any.
func nearest_source(material: int, to: Vector3, priority: int, exclude: Building, outputs := false) -> Building:
	if available(material, priority, outputs) <= 0: return null
	var best: Building = null
	var best_distance := INF
	for building: Building in _suppliers[_line(material, outputs)]:
		if building == exclude: continue
		var distance := to.distance_squared_to(building.global_position)
		if distance < best_distance:
			best_distance = distance
			best = building
	return best

# Until `material` may have come for it. A job is queued once per line until it's woken.
func wait(job: Hauler, material: int, priority: int, outputs := false) -> void:
	var line := _line(material, outputs)
	var bit := 1 << line
	if job.queued & bit: return
	job.queued |= bit
	_queues[line * PRIORITIES + priority - 1].append(job)
	_queued[line] += 1
	if not _task: _task = Scheduler.add(_think, INF)

# A job that ended leaves the queues it's in.
func forget(job: Job) -> void:
	for line in _queued.size():
		if job.queued & (1 << line) == 0: continue
		for q in range(line * PRIORITIES, (line + 1) * PRIORITIES):
			var at := _queues[q].find(job, _heads[q])
			if at >= 0:
				_queues[q].remove_at(at)
				_queued[line] -= 1
				break
	job.queued = 0

# For each line that changed, wakes the waiting haulers each priority's share of it can serve, highest first.
func _think(_delta: float) -> void:
	var dirty := _dirty
	_dirty = 0
	var materials := _free.size()
	for line in _queued.size():
		if dirty & (1 << line) == 0: continue
		var material := line % materials
		var free := _free[material]
		for p in PRIORITIES:
			var can := mini(free, _free_outputs[material]) if line >= materials else free
			if can <= 0: break
			_wake(line, p, ceili(can / float(LOAD)))
			free -= _unmet[material * PRIORITIES + p]

# Adds a supplier to the line's list, or takes it out.
func _relist(line: int, building: Building) -> void:
	var index: int = _supplier_index[line].get(building, -1)
	if index < 0:
		_supplier_index[line][building] = _suppliers[line].size()
		_suppliers[line].append(building)
		return
	var last: Building = _suppliers[line].pop_back()
	_supplier_index[line].erase(building)
	if last != building:
		_suppliers[line][index] = last
		_supplier_index[line][last] = index

func _wake(line: int, p: int, count: int) -> void:
	var q := line * PRIORITIES + p
	var queue := _queues[q]
	var head := _heads[q]
	var bit := 1 << line
	while count > 0 and head < queue.size():
		var job: Hauler = queue[head]
		queue[head] = null
		head += 1
		_queued[line] -= 1
		job.queued &= ~bit
		if job.wake_up(): count -= 1
	if head >= queue.size():
		queue.clear()
		head = 0
	elif head >= 64 and head * 2 >= queue.size():
		_queues[q] = queue.slice(head)
		head = 0
	_heads[q] = head

# `material` from any supplier, or from outputs only.
func _line(material: int, outputs: bool) -> int:
	return material + _free.size() if outputs else material
