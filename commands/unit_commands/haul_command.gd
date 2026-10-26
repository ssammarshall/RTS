class_name HaulCommand extends InteractCommand
# A hauler's leg: it picks up its load at the source, or hands it over at its building.

var job: Hauler

func _init(hauler: Hauler, _to: Building, _from: Building = null) -> void:
	super(_to, _from)
	job = hauler

func interact(unit: Unit, _times := 1) -> void:
	if unit.current_job == job: job.arrived(unit, target as Building)
	finished.emit()
