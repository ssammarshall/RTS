class_name Builder extends Hauler
# Raises its site while what's delivered allows: stands at a work spot there, adding its share. With nothing to build
# it hauls for the site.

# The site woke it: what it was building is built.
func think(unit: Unit, delta: float) -> void:
	if _replan and unit.command is BuildCommand:
		_replan = false
		unit.set_command(_plan(unit))
		return
	super.think(unit, delta)

func stop_building() -> void:
	if _replan or not _unit: return
	_replan = true
	_unit.wake()

# A builder whose job ends without a new one would otherwise stand building.
func teardown(unit: Unit) -> void:
	var command := unit.command as BuildCommand
	if command and command.target == building: command.stop(unit)
	super.teardown(unit)

func copy() -> Builder:
	var builder := Builder.new()
	builder.building = building
	return builder

func _again(unit: Unit, source: Building, dest: Building) -> bool:
	return not building.can_build() and super._again(unit, source, dest)

func _plan(unit: Unit) -> UnitCommand:
	var unit_load := unit.inventory.resource
	if _amount == 0 and _serves() and building.can_build() and not (unit_load and unit_load.amount > 0 and building.need_of(unit_load.type) > 0):
		_wait(false)
		return BuildCommand.new(building)
	return super._plan(unit)
