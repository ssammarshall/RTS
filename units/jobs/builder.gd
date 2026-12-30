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

func _again(unit: Unit, source: StockHolder, dest: StockHolder) -> bool:
	return not building.can_build() and super._again(unit, source, dest)

func _plan(unit: Unit) -> UnitCommand:
	if _amount == 0 and _serves() and building.can_build():
		_wait(false)
		var leg := _carried_leg(unit)
		return leg if leg else BuildCommand.new(building)
	return super._plan(unit)
