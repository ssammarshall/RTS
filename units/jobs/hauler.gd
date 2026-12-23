class_name Hauler extends Job
# Keeps its building stocked: a load at a time of what the building still needs, from the nearest stock the faction's
# board lets it take (a storage's from producers and piles). The load is reserved at the source and expected where it
# goes until it's handed over. With nothing to fetch it stands and waits to be woken by the board or the building.

# Coarse trips: a Dormant hauler that has jumped both legs of a trip whole makes the next trips between the same source
# and destination with a HaulTripCommand.
static var coarse_trips := true

var building: Building
var queued := 0 # The board's lines whose queue holds this job (Logistics._line).

var _unit: Unit
var _material := 0
var _amount := 0
var _source: Building
var _dest: Building
var _loaded := false
var _waiting := false
var _replan := false
var _queued_on: Logistics
var _leg: HaulCommand
var _in_full := false
var _steady := false
var _source_leg := -1.0
var _source_spot := Vector3.ZERO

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
# there.
func next_command(previous: UnitCommand = null) -> UnitCommand:
	var ended := _leg if previous == _leg else null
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
	_steady = regular and leg >= 0.0 and command == _leg and not _loaded
	if _steady and source_leg >= 0.0 and _source == source and _dest == dest and coarse_trips:
		var to_source := _walk_ticks(source_leg)
		return HaulTripCommand.new(self, to_source + _walk_ticks(leg), to_source, _source_spot)
	return command

# Ticks a walking or jumping unit takes for a leg of `length`; it arrives on the first tick it's there by.
func _walk_ticks(length: float) -> int:
	return ceili(length / _unit.current_speed * Engine.physics_ticks_per_second)

func think(unit: Unit, _delta: float) -> void:
	if not _replan: return
	_replan = false
	if _waiting: unit.set_command(_plan(unit))

# False if the job wasn't waiting, or was already woken.
func wake_up() -> bool:
	if not _waiting or _replan or not _unit: return false
	_replan = true
	_unit.wake()
	return true

# False once the source it's walking to stopped giving the load, or the storage it's taking it to stopped taking it (a
# cart taken up).
func leg_open(at: Building) -> bool:
	if at == _dest: return _open(at)
	return at != _source or _loaded or _source.gives & (1 << _material) != 0

# At the source the load is picked up; where it goes it's handed over.
func arrived(unit: Unit, at: Building) -> void:
	if _amount == 0: return
	if at == _source and not _loaded:
		var got := _source.pick_up(_material, _amount)
		unit.inventory.swap_resource_type(_material)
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
# went in full and the next load is between the same two.
func make_trip(unit: Unit) -> bool:
	var source := _source
	var dest := _dest
	if not _serves() or not is_instance_valid(source) or not _open(dest): return false
	arrived(unit, source)
	var picked_up := _in_full
	arrived(unit, dest)
	return picked_up and _in_full and _again(unit, source, dest)

# A trip stopped past the source: the load is picked up there. False unless in full.
func reach_source(unit: Unit) -> bool:
	if not is_instance_valid(_source): return false
	arrived(unit, _source)
	return _in_full

func _again(unit: Unit, source: Building, dest: Building) -> bool:
	return _serves() and _reserve(unit) and _source == source and _dest == dest

func teardown(unit: Unit) -> void:
	var trip := unit.command as HaulTripCommand
	if trip and trip.job == self: trip.stop(unit)
	_release()
	if queued and _queued_on: _queued_on.forget(self)
	_wait(false)
	_replan = false
	_unit = null

func copy() -> Hauler:
	var hauler := Hauler.new()
	hauler.building = building
	return hauler

func _serves() -> bool:
	return is_instance_valid(building) and (building.storage or not building.construction_complete and not building.cancelled)

# Its building, or a storage that still takes loads. Untyped: it may have been freed.
func _open(dest) -> bool:
	return is_instance_valid(dest) and (dest == building or dest.storage)

# The leg the load is on, or a new load; a load carried from before is delivered first if the building needs it.
func _plan(unit: Unit) -> UnitCommand:
	_wait(false)
	if not _serves(): return WaitForCapacityCommand.new()
	if _amount > 0 and not (_open(_dest) and (_loaded or is_instance_valid(_source) and _source.gives & (1 << _material))): _release()
	var load := unit.inventory.resource
	if _amount == 0 and load and load.amount > 0:
		var to := building if building.need_of(load.type) > 0 else null
		if to:
			_amount = mini(load.amount, to.need_of(load.type))
			_material = load.type
			_loaded = true
			_source = null
			_dest = to
			to.expect(_material, _amount)
	if _amount > 0: return _haul(_dest, _source) if _loaded else _haul(_source, _dest)
	if _reserve(unit): return _haul(_source, _dest)
	_wait(true)
	return WaitForCapacityCommand.new()

func _wait(value: bool) -> void:
	if value == _waiting: return
	_waiting = value
	if is_instance_valid(building): building.waiting_workers += 1 if value else -1

func _haul(to: Building, from: Building) -> HaulCommand:
	_leg = HaulCommand.new(self, to, from)
	_in_full = false
	return _leg

# A load of the needed material whose nearest stock is nearest, reserved there and expected at the building.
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
			_queued_on = board
			board.wait(self, material, building.priority, outputs)
			continue
		var distance := at.distance_squared_to(source.global_position)
		if distance < best_distance:
			best_distance = distance
			_source = source
			_material = material
	if not _source: return false
	_dest = building
	_amount = mini(unit.inventory.resource_limit, mini(building.need_of(_material), mini(_source.spare_of(_material), board.available(_material, building.priority, outputs))))
	_loaded = false
	_source.reserve(_material, _amount)
	building.expect(_material, _amount)
	return true

func _release() -> void:
	if _amount > 0:
		if not _loaded and is_instance_valid(_source): _source.unreserve(_material, _amount)
		if is_instance_valid(_dest): _dest.unexpect(_material, _amount)
	_amount = 0
	_loaded = false
	_source = null
	_dest = null
