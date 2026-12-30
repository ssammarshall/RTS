class_name Logistics extends RefCounted
# A faction's board of stock. Per material: the holders with some to spare and how much in all, what buildings still
# need below their minimums, by priority, and the storages with room for it. A hauler takes the nearest stock its
# priority may take; a storage's haulers only take outputs, the stock spare anywhere but at a storage; a producer's
# carry its outputs to the nearest storage with room. One that finds none waits here, and a wake-only think wakes as many
# as the stock or room that may have come for them can serve.

enum Line { ANY, OUTPUTS, ROOM } # Per material: stock spare anywhere, outputs only, room in a storage.

const PRIORITIES := 5
const LOAD := 10

var _offers: Array[Array] = [] # By line (_line): the suppliers of a material, then of its outputs, then the storages with room for it.
var _offer_index: Array[Dictionary] = []
var _free := PackedInt64Array()
var _free_outputs := PackedInt64Array()
var _room := PackedInt64Array()
var _unmet := PackedInt64Array() # By material * PRIORITIES + priority - 1.
var _queues: Array[Array] = [] # By line * PRIORITIES + priority - 1.
var _heads := PackedInt32Array()
var _queued := PackedInt32Array() # By line, as are the dirty bits and a job's `queued`.
var _dirty := 0
var _task: ThinkTask

func _init() -> void:
	var materials := StrategicResource.Type.size()
	for line in materials * Line.size():
		_offers.append([])
		_offer_index.append({})
	_free.resize(materials)
	_free_outputs.resize(materials)
	_room.resize(materials)
	_unmet.resize(materials * PRIORITIES)
	_queued.resize(materials * Line.size())
	for i in _queued.size() * PRIORITIES: _queues.append([])
	_heads.resize(_queues.size())

# A holder's spare stock of `material` is now `spare`, changed by `spare_delta`; what it needs changed by
# `unmet_delta`. An output is spare stock anywhere but at a storage.
func post(holder: StockHolder, material: int, spare: int, spare_delta: int, unmet_delta: int, priority: int, output: bool) -> void:
	_free[material] += spare_delta
	if output: _free_outputs[material] += spare_delta
	_unmet[material * PRIORITIES + priority - 1] += unmet_delta
	if _offer_index[material].has(holder) != (spare > 0):
		_relist(material, holder)
		if output: _relist(material + _free.size(), holder)
	var dirty := 1 << material if _queued[material] > 0 else 0
	var outputs := material + _free.size()
	if output and _queued[outputs] > 0: dirty |= 1 << outputs
	if dirty:
		_dirty |= dirty
		Scheduler.wake(_task)

# A storage's room is now `room`, changed by `delta`, for each material in `allowed`.
func post_room(holder: StockHolder, allowed: int, room: int, delta: int) -> void:
	var materials := _free.size()
	var relist := (room > 0) != (room - delta > 0)
	var dirty := 0
	for material in materials:
		if allowed & (1 << material) == 0: continue
		_room[material] += delta
		var line := material + Line.ROOM * materials
		if relist: _relist(line, holder)
		if delta > 0 and _queued[line] > 0: dirty |= 1 << line
	if dirty:
		_dirty |= dirty
		Scheduler.wake(_task)

# What a building at `priority` may take of `material`: the spare stock less what higher priorities still need.
func available(material: int, priority: int, outputs := false) -> int:
	var free := _free[material]
	for p in priority - 1: free -= _unmet[material * PRIORITIES + p]
	return mini(free, _free_outputs[material]) if outputs else free

# The supplier of `material` nearest `to`, if a building at `priority` may take any.
func nearest_source(material: int, to: Vector3, priority: int, exclude: StockHolder, outputs := false) -> StockHolder:
	if available(material, priority, outputs) <= 0: return null
	var best: StockHolder = null
	var best_distance := INF
	for holder in _offers[material + _free.size() if outputs else material]: # Untyped: a typed loop checks every class.
		if holder == exclude: continue
		var distance := to.distance_squared_to(holder.global_position)
		if distance < best_distance:
			best_distance = distance
			best = holder
	return best

# The storage with room for `material` nearest `to`.
func nearest_room(material: int, to: Vector3) -> StockHolder:
	var best: StockHolder = null
	var best_distance := INF
	for holder in _offers[_line(material, Line.ROOM)]:
		var distance := to.distance_squared_to(holder.global_position)
		if distance < best_distance:
			best_distance = distance
			best = holder
	return best

# Until `material` (or room for it) may have come for it. A job is queued once per line until it's woken.
func wait(job: Hauler, material: int, priority: int, kind := Line.ANY) -> void:
	var line := _line(material, kind)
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

# For each line that changed, wakes the waiting haulers each priority's share of it can serve, highest first. Room isn't
# held back by priority.
func _think(_delta: float) -> void:
	var dirty := _dirty
	_dirty = 0
	var materials := _free.size()
	for line in _queued.size():
		if dirty & (1 << line) == 0: continue
		var material := line % materials
		@warning_ignore("integer_division")
		var kind := line / materials
		if kind == Line.ROOM:
			var count := ceili(_room[material] / float(LOAD))
			for p in PRIORITIES:
				if count <= 0: break
				count = _wake(line, p, count)
			continue
		var free := _free[material]
		for p in PRIORITIES:
			var can := mini(free, _free_outputs[material]) if kind == Line.OUTPUTS else free
			if can <= 0: break
			_wake(line, p, ceili(can / float(LOAD)))
			free -= _unmet[material * PRIORITIES + p]

# Adds a holder to the line's list, or takes it out.
func _relist(line: int, holder: StockHolder) -> void:
	var index: int = _offer_index[line].get(holder, -1)
	if index < 0:
		_offer_index[line][holder] = _offers[line].size()
		_offers[line].append(holder)
		return
	var last: StockHolder = _offers[line].pop_back()
	_offer_index[line].erase(holder)
	if last != holder:
		_offers[line][index] = last
		_offer_index[line][last] = index

# Wakes up to `count` of the line's queued haulers at priority `p`; returns how many more it could have woken.
func _wake(line: int, p: int, count: int) -> int:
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
	return count

func _line(material: int, kind: Line) -> int:
	return material + kind * _free.size()
