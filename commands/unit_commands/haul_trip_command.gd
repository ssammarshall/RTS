class_name HaulTripCommand extends CoarseTripCommand
# A Dormant hauler's trips made coarsely: each picks up the reserved load and hands it over where it delivers (its
# building, or the storage it carries its building's outputs to), then reserves the next load between the same two. A
# source or destination that has moved since (a cart) ends the trips.

var _hauler: Hauler

func _init(hauler: Hauler, trip: int, to_source: int, at_source: Vector3) -> void:
	super(hauler, trip, to_source, at_source)
	_hauler = hauler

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

func _trip(unit: Unit) -> bool:
	return _hauler.make_trip(unit)

func _pick_up(unit: Unit) -> bool:
	return _hauler.reach_source(unit)

func _in_place() -> bool:
	return _hauler.in_place()
