class_name WaitAtCommand extends InteractCommand
# A hauler with nothing to carry walks to a work spot at its building and stands there, keeping the spot's claim, until
# its job gives it another command. One already within reach waits where it stands.

var job: Hauler

func _init(hauler: Hauler, at: Building, _from: StockHolder = null) -> void:
	super(at, _from)
	job = hauler

# A job that ended stops waiting here (Hauler.teardown wakes the unit).
func think(unit: Unit, delta: float) -> void:
	if unit.current_job != job:
		finished.emit()
		return
	super.think(unit, delta)

func next_think(_unit: Unit) -> float:
	return INF

func interact(_unit: Unit, _times := 1) -> void:
	pass
