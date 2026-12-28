class_name HaulTripCommand extends UnitCommand
# A Dormant hauler's trips made coarsely: one think per trip instead of walking each leg. Each think picks up the
# reserved load and hands it over at once, when the unit would arrive back where it delivers (its building, or the
# storage it carries its building's outputs to), and reserves the next load between the same two; the source gives up its
# stock a leg late. The trip's length was recorded from a trip the unit walked. Between thinks the unit stands where it
# left the place it delivers to. A source or destination that has moved since (a cart) ends the trips.

var job: Hauler
var trip_ticks: int
var source_ticks: int
var source_spot: Vector3
var _dest_spot: Vector3
var _type: UnitType
var _start := 0
var _settled := false

func _init(hauler: Hauler, trip: int, to_source: int, at_source: Vector3) -> void:
	job = hauler
	trip_ticks = trip
	source_ticks = to_source
	source_spot = at_source

func enter(unit: Unit) -> void:
	_start = Scheduler.tick
	_dest_spot = unit.global_position
	_type = unit.type

# Makes the trips that have ended. A trip that doesn't go in full or whose next load is elsewhere, or a new job or type,
# sends the unit back to walking its legs.
func think(unit: Unit, _delta: float) -> void:
	if not _settled and unit.current_job == job and unit.type == _type and _catch_up(unit): return
	settle(unit)
	if unit.current_job == job: job.start_schedule(unit)
	else: finished.emit()

func next_think(_unit: Unit) -> float:
	return float(_start + trip_ticks - Scheduler.tick) / Engine.physics_ticks_per_second

func exit(unit: Unit) -> void:
	settle(unit)

# Promoted: the unit walks its legs again from where its trip has got to (Unit._unpark then jumps it along the leg).
func unpark(unit: Unit) -> void:
	var walked := settle(unit)
	if unit.current_job != job:
		finished.emit()
		return
	job.start_schedule(unit)
	if walked >= 0: unit.path_finder.start_jumping(walked)

# The job is ending: the unit is put where its trip has got to, and its next think ends the command.
func stop(unit: Unit) -> void:
	settle(unit)
	unit.wake()

# Stops the trips and puts the unit at the start of the leg its trip has got to, with the load picked up if it's past the
# source. Returns how long it has walked that leg, in ticks: -1 if it was already settled, a trip didn't go in full or an
# end of the leg moved.
func settle(unit: Unit) -> int:
	if _settled or not _catch_up(unit): return -1
	_settled = true
	var walked := Scheduler.tick - _start
	var loaded := walked >= source_ticks
	if loaded:
		walked -= source_ticks
		if not job.reach_source(unit): walked = -1
	unit.global_position = source_spot if loaded else _dest_spot
	Units.moved(unit)
	return walked if job.in_place() else -1

func _catch_up(unit: Unit) -> bool:
	while Scheduler.tick - _start >= trip_ticks:
		_start += trip_ticks
		if not job.make_trip(unit):
			_settled = true
			return false
	return true
