class_name Hauler extends Job
# Keeps its building stocked: a load at a time of what the building still needs, from the nearest stock the faction's
# board lets it take. The load is reserved at the source and expected at the building until it's handed over. With
# nothing to fetch it stands and waits to be woken by the board or the building.

var building: Building
var queued := 0 # Materials whose queue on the board holds this job.

var _unit: Unit
var _material := 0
var _amount := 0
var _source: Building
var _loaded := false
var _waiting := false
var _replan := false

func start_schedule(unit: Unit) -> void:
	super.start_schedule(unit)
	_unit = unit
	if not _serves():
		unit.set_job(null)
		return
	work_at(unit, building)
	unit.set_command(_plan(unit))

func next_command(_previous: UnitCommand = null) -> UnitCommand:
	return _plan(_unit)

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

# At the source the load is picked up; at the building it's handed over.
func arrived(unit: Unit, at: Building) -> void:
	if _amount == 0: return
	if at == _source and not _loaded:
		var got := _source.pick_up(_material, _amount)
		unit.inventory.swap_resource_type(_material)
		unit.inventory.resource.amount += got
		if got < _amount: building.unexpect(_material, _amount - got)
		_amount = got
		_loaded = got > 0
	elif at == building and _loaded:
		var load := unit.inventory.resource
		var expected := _amount
		_amount = 0
		_loaded = false
		var count := load.amount if load and load.type == _material else 0
		if count > 0: load.amount -= count
		var given := building.deliver(_material, count, expected)
		if count > given: load.amount += count - given

func teardown(_unit_param: Unit) -> void:
	_release()
	_waiting = false
	_replan = false
	_unit = null

func copy() -> Hauler:
	var hauler := Hauler.new()
	hauler.building = building
	return hauler

func _serves() -> bool:
	return is_instance_valid(building) and not building.construction_complete and not building.cancelled

# The leg the load is on, or a new load; a load carried from before is delivered first if the building needs it.
func _plan(unit: Unit) -> UnitCommand:
	_waiting = false
	if not _serves(): return WaitForCapacityCommand.new()
	var load := unit.inventory.resource
	if _amount == 0 and load and load.amount > 0:
		_amount = mini(load.amount, building.need_of(load.type))
		if _amount > 0:
			_material = load.type
			_loaded = true
			_source = null
			building.expect(_material, _amount)
	if _amount > 0:
		if _loaded: return HaulCommand.new(self, building, _source)
		if is_instance_valid(_source): return HaulCommand.new(self, _source, building)
		_release()
	if _reserve(unit): return HaulCommand.new(self, _source, building)
	_waiting = true
	return WaitForCapacityCommand.new()

# A load of the needed material whose nearest stock is nearest, reserved there and expected at the building.
func _reserve(unit: Unit) -> bool:
	var board := building.board()
	if not board: return false
	var at := building.global_position
	var best_distance := INF
	_source = null
	for material in StrategicResource.Type.size():
		if building.need_of(material) <= 0: continue
		var source := board.nearest_source(material, at, building.priority, building)
		if not source:
			board.wait(self, material, building.priority)
			continue
		var distance := at.distance_squared_to(source.global_position)
		if distance < best_distance:
			best_distance = distance
			_source = source
			_material = material
	if not _source: return false
	_amount = mini(unit.inventory.resource_limit, mini(building.need_of(_material), mini(_source.spare_of(_material), board.available(_material, building.priority))))
	_loaded = false
	_source.reserve(_material, _amount)
	building.expect(_material, _amount)
	return true

func _release() -> void:
	if _amount > 0:
		if not _loaded and is_instance_valid(_source): _source.unreserve(_material, _amount)
		if is_instance_valid(building): building.unexpect(_material, _amount)
	_amount = 0
	_loaded = false
	_source = null
