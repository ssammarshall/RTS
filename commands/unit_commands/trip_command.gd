class_name TripCommand extends CoarseTripCommand
# A Dormant gatherer's loop made coarsely: each trip gathers a load at the pile and delivers it to the building.

var _gatherer: Gatherer
var _pile_index: int # The command to the pile in the gatherer's schedule; the one after it goes to the building.

func _init(gatherer: Gatherer, trip: int, to_pile_end: int, from_pile: Vector3) -> void:
	super(gatherer, trip, to_pile_end, from_pile)
	_gatherer = gatherer
	_pile_index = gatherer.current_command_index

# Promoted: the unit walks its legs again from where its trip has got to (Unit._unpark then jumps it along the leg).
func unpark(unit: Unit) -> void:
	var walked := settle(unit)
	if unit.current_job != job: finished.emit()
	elif walked < 0: job.start_schedule(unit)
	else:
		job.current_command_index = (_pile_index + 1) % job.schedule.size() if _loaded else _pile_index
		unit.set_command(job.get_current_command())
		unit.path_finder.start_jumping(walked)

# False if it doesn't go in full: the pile runs out, or the building is full.
func _trip(unit: Unit) -> bool:
	var spawn := _gatherer.resource_spawn
	var building := _gatherer.resource_building
	if not is_instance_valid(spawn) or not is_instance_valid(building): return false
	var full := spawn.gather(unit, unit.inventory.resource_limit)
	building.unit_interaction(unit)
	return full and unit.inventory.resource.amount == 0

func _pick_up(unit: Unit) -> bool:
	if is_instance_valid(_gatherer.resource_spawn): _gatherer.resource_spawn.gather(unit, unit.inventory.resource_limit)
	return true
