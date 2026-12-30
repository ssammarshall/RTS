class_name DropOffCommand extends InteractCommand
# Takes a load the unit's job can't use to the nearest storage with room; with none, back into `home` if it takes it,
# else the load is dropped on the ground.

var home: Building
var _material := 0
var _expected := 0

# Null if the unit carries nothing or its load was dropped. `own` is untyped: it may have been freed.
static func begin(unit: Unit, own) -> DropOffCommand:
	var carried := unit.inventory.resource
	if not carried or carried.amount <= 0: return null
	var current := unit.command as DropOffCommand
	if current: current._give_back() # Its room counts for the new choice.
	var board: Logistics = unit.faction.logistics if unit.faction else null
	var to := board.nearest_room(carried.type, unit.global_position) if board else null
	if not to and is_instance_valid(own) and own.takes_back(carried.type): to = own
	if not to:
		GroundPile.drop(unit)
		return null
	var command := DropOffCommand.new(to)
	if is_instance_valid(own): command.home = own
	return command

func enter(unit: Unit) -> void:
	var to := target as StockHolder
	_material = unit.inventory.resource.type
	_expected = mini(unit.inventory.resource.amount, to.room())
	to.expect(_material, _expected)
	super.enter(unit)

func think(unit: Unit, delta: float) -> void:
	if not _open():
		unit.set_command(begin(unit, home))
		return
	super.think(unit, delta)

func exit(unit: Unit) -> void:
	_give_back()
	super.exit(unit)

# What didn't fit goes elsewhere.
func interact(unit: Unit, _times := 1) -> void:
	var carried := unit.inventory.resource
	var count := carried.amount if carried and carried.type == _material else 0
	var expected := _expected
	_expected = 0
	var given := (target as StockHolder).deliver(_material, count, expected)
	if given > 0: carried.amount -= given
	unit.set_command(begin(unit, home))

func _chases() -> bool:
	return true

func _open() -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion(): return false
	return target == home or (target as StockHolder).storage

func _give_back() -> void:
	if _expected > 0 and is_instance_valid(target): (target as StockHolder).unexpect(_material, _expected)
	_expected = 0
