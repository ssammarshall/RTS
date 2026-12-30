class_name CoarseTripCommand extends UnitCommand
# A Dormant unit's trips between two places made coarsely: one think per trip instead of walking each leg. Each think
# picks up a load and delivers it at once, when the unit would arrive back where it delivers, so the load arrives on time
# and what it's picked up from gives it up a leg late. The trip's length was recorded from a trip the unit walked.
# Between thinks the unit stands where it left the place it delivers to.

var job: Job
var trip_ticks: int
var pickup_ticks: int
var pickup_spot: Vector3
var _delivery_spot: Vector3
var _type: UnitType
var _start := 0
var _settled := false
var _loaded := false

func _init(trip_job: Job, trip: int, to_pickup_end: int, from_pickup: Vector3) -> void:
	job = trip_job
	trip_ticks = trip
	pickup_ticks = to_pickup_end
	pickup_spot = from_pickup

func enter(unit: Unit) -> void:
	_start = Scheduler.tick
	_delivery_spot = unit.global_position
	_type = unit.type

# Makes the trips that have ended. One that can't go on, or a new job or type, sends the unit back to walking its legs.
func think(unit: Unit, _delta: float) -> void:
	if not _settled and unit.current_job == job and unit.type == _type and _catch_up(unit): return
	settle(unit)
	if unit.current_job == job: job.start_schedule(unit)
	else: finished.emit()

func next_think(_unit: Unit) -> float:
	return float(_start + trip_ticks - Scheduler.tick) / Engine.physics_ticks_per_second

func exit(unit: Unit) -> void:
	settle(unit)

# Stops the trips and puts the unit at the start of the leg its trip has got to, with the load it would carry by then.
# Returns how long it has walked that leg, in ticks: -1 if it was already settled or can't walk on from there.
func settle(unit: Unit) -> int:
	if _settled or not _catch_up(unit): return -1
	_settled = true
	var walked := Scheduler.tick - _start
	_loaded = walked >= pickup_ticks
	if _loaded:
		walked -= pickup_ticks
		if not _pick_up(unit): walked = -1
	unit.global_position = pickup_spot if _loaded else _delivery_spot
	Units.moved(unit)
	return walked if _in_place() else -1

# Makes every trip that has ended by now. One that can't be followed by another settles the unit where it ended.
func _catch_up(unit: Unit) -> bool:
	while Scheduler.tick - _start >= trip_ticks:
		_start += trip_ticks
		if not _trip(unit):
			_settled = true
			return false
	return true

# False if the unit can't make another.
func _trip(_unit: Unit) -> bool:
	return false

# For a trip stopped past the pickup. False if the unit can't walk on with the load.
func _pick_up(_unit: Unit) -> bool:
	return true

func _in_place() -> bool:
	return true
