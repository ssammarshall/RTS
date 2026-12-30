class_name Hauler extends Job
# Keeps its building stocked: a load at a time of what the building still needs, from the nearest stock the faction's
# board lets it take (a storage's from producers and piles). A producer's haulers with nothing to fetch for it carry its
# outputs to the nearest storage with room. The load is reserved at the source and expected where it goes until it's
# handed over. One it already carries that its building doesn't need goes to storage first (DropOffCommand). With nothing
# to carry it walks back to its building and waits at a work spot there (WaitAtCommand) to be woken by the board or the
# building.

# Coarse trips: a Dormant hauler that has jumped both legs of a trip whole makes the next trips between the same source
# and destination with a HaulTripCommand.
static var coarse_trips := true

var building: Building
var queued := 0 # The board's lines whose queue holds this job (Logistics._line).
var output_queued := false

var _unit: Unit
var _material := 0
var _amount := 0
var _source: StockHolder
var _dest: StockHolder
var _loaded := false
var _waiting := false
var _replan := false
var _queued_on := 0
var _leg := 0
var _in_full := false
var _steady := false
var _source_leg := -1.0
var _source_spot := Vector3.ZERO
var _source_at := Vector3.ZERO
var _dest_at := Vector3.ZERO

func start_schedule(unit: Unit) -> void:
	super.start_schedule(unit)
	_unit = unit
	_steady = false
	_source_leg = -1.0
	if not _serves():
		unit.set_job(null)
		return
	work_at(unit, building)
	unit.set_command(_plan(unit))

# The next leg. A Dormant hauler leaving where it delivered, after jumping both legs of a trip whole with its load picked
# up and handed over in full, makes the next trips between the same two coarsely. The leg to the source only counts from
# there, and only if both still stand where they did.
func next_command(previous: UnitCommand = null) -> UnitCommand:
	var ended := previous as HaulCommand if previous and previous.get_instance_id() == _leg else null
	var regular := ended != null and _in_full and _unit.detail == Unit.Detail.DORMANT
	var leg := _unit.path_finder.jumped if regular else -INF
	_unit.path_finder.jumped = 0.0 # A command that starts at its target walks no leg.
	var source := _source
	var dest := _dest
	var command := _plan(_unit)
	if ended and ended.target != dest: # Leaving the source.
		_source_leg = leg if _steady else -1.0
		_source_spot = _unit.global_position
		_steady = false
		return command
	var source_leg := _source_leg
	_source_leg = -1.0
	_steady = regular and leg >= 0.0 and command.get_instance_id() == _leg and not _loaded
	if not _steady: return command
	var stood := _source == source and _dest == dest and in_place()
	_source_at = _source.global_position
	_dest_at = _dest.global_position
	if source_leg >= 0.0 and stood and coarse_trips:
		var to_source := _walk_ticks(source_leg)
		return HaulTripCommand.new(self, to_source + _walk_ticks(leg), to_source, _source_spot)
	return command

# Ticks a walking or jumping unit takes for a leg of `length`; it arrives on the first tick it's there by.
func _walk_ticks(length: float) -> int:
	return ceili(length / _unit.current_speed * Engine.physics_ticks_per_second)

# Woken while waiting: a hauler that still has nothing to carry keeps waiting where it was going, with its claim.
func think(unit: Unit, _delta: float) -> void:
	if not _replan: return
	_replan = false
	if not _waiting: return
	var command := _plan(unit)
	var waiting := unit.command as WaitAtCommand
	if not (command is WaitAtCommand and waiting and waiting.job == self): unit.set_command(command)

# False if the job wasn't waiting, or was already woken.
func wake_up() -> bool:
	if not _waiting or _replan or not _unit: return false
	_replan = true
	_unit.wake()
	return true

# False once the source it's walking to stopped giving the load, or the storage it's taking it to stopped taking it.
func leg_open(at: StockHolder) -> bool:
	if at == _dest: return _open(at)
	return at != _source or _loaded or _source.gives & (1 << _material) != 0

# At the source the load is picked up; where it goes it's handed over.
func arrived(unit: Unit, at: StockHolder) -> void:
	if _amount == 0: return
	if at == _source and not _loaded:
		var got := _source.pick_up(_material, _amount)
		unit.inventory.swap_resource_type(_material, unit)
		unit.inventory.resource.amount += got
		if got < _amount and is_instance_valid(_dest): _dest.unexpect(_material, _amount - got)
		_in_full = got == _amount
		_amount = got
		_loaded = got > 0
	elif at == _dest and _loaded:
		var unit_load := unit.inventory.resource
		var expected := _amount
		_amount = 0
		_loaded = false
		var count := unit_load.amount if unit_load and unit_load.type == _material else 0
		if count > 0: unit_load.amount -= count
		var given := _dest.deliver(_material, count, expected)
		if count > given: unit_load.amount += count - given
		_in_full = given == expected and count == expected

# A coarse trip: the reserved load picked up and handed over at once, and the next one reserved. False unless it all
# went in full and the next load is between the same two. With the destination moved, the load is only picked up.
func make_trip(unit: Unit) -> bool:
	var source := _source
	var dest := _dest
	if not _serves() or not is_instance_valid(source) or not _open(dest): return false
	if not in_place():
		reach_source(unit)
		return false
	arrived(unit, source)
	var picked_up := _in_full
	arrived(unit, dest)
	return picked_up and _in_full and _again(unit, source, dest)

# A trip stopped past the source: the load is picked up there. False unless in full.
func reach_source(unit: Unit) -> bool:
	if not is_instance_valid(_source) or not _stands(_source, _source_at): return false
	arrived(unit, _source)
	return _in_full

# Whether the source and destination of its trips stand where they did when a trip was recorded.
func in_place() -> bool:
	return is_instance_valid(_source) and is_instance_valid(_dest) and _stands(_source, _source_at) and _stands(_dest, _dest_at)

static func _stands(at: StockHolder, pos: Vector3) -> bool:
	return not at.moving and at.global_position == pos

func _again(unit: Unit, source: StockHolder, dest: StockHolder) -> bool:
	return _serves() and _reserve(unit) and _source == source and _dest == dest

func teardown(unit: Unit) -> void:
	var trip := unit.command as HaulTripCommand
	if trip and trip.job == self: trip.stop(unit)
	var waiting := unit.command as WaitAtCommand
	if waiting and waiting.job == self: unit.wake()
	_release()
	var board := instance_from_id(_queued_on) as Logistics if queued else null
	if board: board.forget(self)
	if output_queued and is_instance_valid(building): building.forget_output_wait(self)
	_wait(false)
	_replan = false
	_unit = null

func home() -> Building:
	return building if is_instance_valid(building) else null

func copy() -> Hauler:
	var hauler := Hauler.new()
	hauler.building = building
	return hauler

func _serves() -> bool:
	return is_instance_valid(building) and (building.storage or _carries() or not building.construction_complete and not building.cancelled)

# A built producer's haulers carry its outputs.
func _carries() -> bool:
	return building.construction_complete and not building.storage and building.gives != 0

# Its building, or a storage that still takes loads: a removed one is only freed at the end of the tick. Untyped: it may
# have been freed.
func _open(dest) -> bool:
	return is_instance_valid(dest) and not dest.is_queued_for_deletion() and (dest == building or dest.storage)

# The leg the load is on, or a new load. A load carried from before goes first. With none it waits at its building,
# sharing the leg's route from where it delivered.
func _plan(unit: Unit) -> UnitCommand:
	_wait(false)
	if not _serves(): return WaitForCapacityCommand.new()
	var delivered_at = _dest # Untyped: it may have been freed.
	if _amount > 0 and not (_open(_dest) and (_loaded or is_instance_valid(_source) and _source.gives & (1 << _material))): _release()
	if _amount == 0:
		var leg := _carried_leg(unit)
		if leg: return leg
	if _amount > 0: return _haul(_dest, _source) if _loaded else _haul(_source, _dest)
	if _reserve(unit): return _haul(_source, _dest)
	_wait(true)
	return WaitAtCommand.new(self, building, delivered_at if is_instance_valid(delivered_at) else null)

# For a load carried from before: to the building if it needs it, else to storage. Null without one, or if it was dropped.
func _carried_leg(unit: Unit) -> UnitCommand:
	var unit_load := unit.inventory.resource
	if not unit_load or unit_load.amount <= 0: return null
	var need := building.need_of(unit_load.type)
	if need <= 0: return DropOffCommand.begin(unit, building)
	_amount = mini(unit_load.amount, need)
	_material = unit_load.type
	_loaded = true
	_source = null
	_dest = building
	building.expect(_material, _amount)
	return _haul(building, null)

func _wait(value: bool) -> void:
	if value == _waiting: return
	_waiting = value
	if is_instance_valid(building): building.waiting_workers += 1 if value else -1

func _wait_on(board: Logistics, material: int, priority: int, kind: Logistics.Line) -> void:
	_queued_on = board.get_instance_id()
	board.wait(self, material, priority, kind)

func _haul(to: StockHolder, from: StockHolder) -> HaulCommand:
	var leg := HaulCommand.new(self, to, from)
	_leg = leg.get_instance_id()
	_in_full = false
	return leg

# A load of the needed material whose nearest stock is nearest, reserved there and expected at the building; with none
# needed, a producer's outputs.
func _reserve(unit: Unit) -> bool:
	var board := building.board()
	if not board: return false
	var at := building.global_position
	var outputs := building.storage
	var best_distance := INF
	_source = null
	for material in StrategicResource.Type.size():
		if building.need_of(material) <= 0: continue
		var source := board.nearest_source(material, at, building.priority, building, outputs)
		if not source:
			_wait_on(board, material, building.priority, Logistics.Line.OUTPUTS if outputs else Logistics.Line.ANY)
			continue
		var distance := at.distance_squared_to(source.global_position)
		if distance < best_distance:
			best_distance = distance
			_source = source
			_material = material
	if not _source: return _carries() and _reserve_output(unit, board)
	_dest = building
	_amount = mini(unit.inventory.resource_limit, mini(building.need_of(_material), mini(_source.spare_of(_material), board.available(_material, building.priority, outputs))))
	_loaded = false
	_source.reserve(_material, _amount)
	building.expect(_material, _amount)
	return true

# A load of the building's spare stock whose nearest storage with room is nearest, reserved here and expected there. It
# fills that storage, so it's what the storage's priority may take of outputs. It waits at the building with nothing to
# spare, on the board for room with no storage that has some, and on the board for outputs if what's spare is held back
# for higher priorities.
func _reserve_output(unit: Unit, board: Logistics) -> bool:
	var at := building.global_position
	var best_distance := INF
	var spare := false
	_dest = null
	for material in StrategicResource.Type.size():
		if building.spare_of(material) <= 0: continue
		spare = true
		var dest := board.nearest_room(material, at)
		if not dest:
			_wait_on(board, material, building.priority, Logistics.Line.ROOM)
			continue
		if board.available(material, dest.priority, true) <= 0:
			_wait_on(board, material, dest.priority, Logistics.Line.OUTPUTS)
			continue
		var distance := at.distance_squared_to(dest.global_position)
		if distance < best_distance:
			best_distance = distance
			_dest = dest
			_material = material
	if not spare: building.wait_for_outputs(self)
	if not _dest: return false
	_source = building
	_amount = mini(unit.inventory.resource_limit, mini(building.spare_of(_material), mini(_dest.need_of(_material), board.available(_material, _dest.priority, true))))
	_loaded = false
	_source.reserve(_material, _amount)
	_dest.expect(_material, _amount)
	return true

func _release() -> void:
	if _amount > 0:
		if not _loaded and is_instance_valid(_source): _source.unreserve(_material, _amount)
		if is_instance_valid(_dest): _dest.unexpect(_material, _amount)
	_amount = 0
	_loaded = false
	_source = null
	_dest = null
