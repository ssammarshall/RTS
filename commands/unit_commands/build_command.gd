class_name BuildCommand extends InteractCommand
# At a construction site: once there, the unit counts among its builders until the command ends.

var _building := false
var _stopped := false

func think(unit: Unit, delta: float) -> void:
	if _stopped:
		finished.emit()
		return
	super.think(unit, delta)

func next_think(_unit: Unit) -> float:
	return INF

# The unit stops building here at once; its next think ends the command.
func stop(unit: Unit) -> void:
	_leave(unit)
	_release()
	_stopped = true
	unit.wake()

func exit(unit: Unit) -> void:
	_leave(unit)
	super.exit(unit)

func _leave(unit: Unit) -> void:
	if _building and is_instance_valid(target): (target as Building).remove_builder(unit)
	_building = false

func interact(unit: Unit, _times := 1) -> void:
	var site := target as Building
	if site.construction_complete:
		finished.emit()
	elif not _building:
		_building = true
		site.add_builder(unit)
