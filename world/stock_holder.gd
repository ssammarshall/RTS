class_name StockHolder extends Interactable
# Holds stock and posts it on its faction's board.

var stock := Stockpile.new()
@export var faction: Faction:
	set(value):
		faction = value
		if grid_handle >= 0: stock.faction = value
		_update_lists()
var priority := 3:
	set(value):
		priority = value
		_priority_changed()

# Hauling: what it may give, whether it's a built storage, stock promised to haulers and loads on their way, its own
# haulers waiting for its outputs, and what it posted on its faction's board.
var gives := 0
var storage := false
var removed_when_empty := false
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

func _enter_tree() -> void:
	super._enter_tree()
	if grid_handle < 0: return
	stock.faction = faction
	stock.changed = _on_stock_changed
	_update_lists()

func _exit_tree() -> void:
	stock.faction = null
	super._exit_tree()

func _type_changed() -> void:
	if type: priority = type.priority
	_apply_type()

func _leave() -> void:
	_update_lists()

# On its faction's lists while it's on the map.
func _update_lists() -> void:
	_update_board()

func _priority_changed() -> void:
	_update_board()

func _apply_type() -> void:
	if not type:
		stock.allowed = 0
		stock.capacity = 0
		return
	stock.allowed = type.stores
	stock.capacity = type.capacity
	gives = type.gives
	storage = type.storage
	_update_board()

# Up to `count` of `material`, of which `expected` was on its way; returns how much it took.
func deliver(material: StrategicResource.Type, count: int, expected := 0) -> int:
	_incoming[material] -= expected
	_incoming_total -= expected
	var added := stock.add(material, mini(count, room()) if storage else count)
	if added == 0: _post(material)
	return added

func takes_back(material: StrategicResource.Type) -> bool:
	return is_built() and not is_queued_for_deletion() and stock.allows(material) and room() > 0

# What it may give of `material`: its stock less what's promised to haulers.
func spare_of(material: int) -> int:
	return stock.amount(material) - _reserved[material] if gives & (1 << material) else 0

# What haulers may still bring of `material`, less what's on its way: a storage's room.
func need_of(material: int) -> int:
	return room() if storage and stock.allows(material) else 0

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

func info() -> String:
	var text := super.info() + _stock_info()
	if stock.capacity > 0: text += "\n%d / %d" % [stock.total, stock.capacity]
	return text

func _stock_info() -> String:
	var text := ""
	if stock.capacity == 0: return text
	for kind in StrategicResource.Type.values():
		if stock.allows(kind): text += "\n%s %d" % [StrategicResource.Type.keys()[kind], stock.amount(kind)]
	return text

func board() -> Logistics:
	return _board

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

func _wake_workers() -> void:
	pass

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

static func _per_material() -> PackedInt32Array:
	var counts := PackedInt32Array()
	counts.resize(StrategicResource.Type.size())
	return counts
