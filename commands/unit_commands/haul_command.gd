class_name HaulCommand extends InteractCommand
# A hauler's leg: it picks up its load at the source, or hands it over at its building. Either may be a cart being pulled.

var job: Hauler

func _init(hauler: Hauler, _to: StockHolder, _from: StockHolder = null) -> void:
	super(_to, _from)
	job = hauler

# A source that stops giving on the way ends the leg, and the job plans again.
func think(unit: Unit, delta: float) -> void:
	if unit.current_job == job and is_instance_valid(target) and not job.leg_open(target as StockHolder):
		finished.emit()
		return
	super.think(unit, delta)

func _chases() -> bool:
	return true

func interact(unit: Unit, _times := 1) -> void:
	if unit.current_job == job: job.arrived(unit, target as StockHolder)
	finished.emit()
