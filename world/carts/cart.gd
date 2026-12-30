class_name Cart extends StockHolder
# Not a building: an object a unit takes up and pulls behind it, slowed by it. It's a storage on its faction's board,
# standing or pulled; haulers chase it.

const WAKE_DISTANCE := 20.0 # Further than a unit and the cart close in before the unit's next think.

@export var starting_stock: Dictionary[StrategicResource.Type, int] = {}
var puller: Unit

func _ready() -> void:
	super._ready()
	for material in starting_stock: stock.add(material, starting_stock[material])
	set_physics_process(false)

func may_pull(unit: Unit) -> bool:
	return unit.type != null and (type as CartType).castes.has(unit.type.caste)

func interaction_name(unit: Unit) -> String:
	return "Pull" if not puller and may_pull(unit) else ""

# A right-click: its puller lets go; a unit that may pull it walks over and takes it up.
func assign_worker(unit: Unit, _take_over := false) -> bool:
	if unit == puller:
		let_go()
		return true
	if puller or not may_pull(unit): return false
	unit.take_control()
	unit.set_command(InteractCommand.new(self))
	return true

func unit_interaction(unit: Unit, _times := 1) -> bool:
	if not puller and may_pull(unit): take_up(unit)
	return false

# Its puller, to let go; else the nearest that may pull it.
func units_for_order(units: Array[Unit]) -> Array[Unit]:
	var taker: Array[Unit] = []
	if units.has(puller):
		taker.append(puller)
		return taker
	var best_distance := INF
	for unit in units:
		var distance := unit.global_position.distance_squared_to(global_position)
		if may_pull(unit) and distance < best_distance:
			best_distance = distance
			taker.clear()
			taker.append(unit)
	return taker

func take_up(unit: Unit) -> void:
	if unit.pulling: unit.pulling.let_go()
	puller = unit
	moving = true
	unit.pulling = self
	unit.set_speed_factor((type as CartType).pull_speed)
	set_physics_process(true)
	_wake_comers()

func let_go() -> void:
	if is_instance_valid(puller):
		puller.pulling = null
		puller.set_speed_factor(1.0)
	puller = null
	moving = false
	set_physics_process(false)
	moved()

func remove() -> void:
	if moving: let_go()
	super.remove()

# Units about to reach a work spot here aim at the cart itself at once, so they don't pass it.
func _wake_comers() -> void:
	Units.grid.query_circle(Vector2(global_position.x, global_position.z), WAKE_DISTANCE, _found)
	for unit: Unit in _found:
		var command := unit.command as InteractCommand
		if command and command.target == self: unit.wake()

# On a shaft `hitch` long behind its puller, facing it (the model's front is -Z).
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(puller):
		let_go()
		return
	var at := puller.global_position
	var away := Vector3(global_position.x - at.x, 0.0, global_position.z - at.z)
	if away.length_squared() < 0.0001: return
	away = away.normalized()
	var pos := at + away * (type as CartType).hitch
	var heightmap := _map.get_heightmap() if _map else null
	pos.y = heightmap.height_at(pos.x, pos.z) if heightmap else global_position.y
	global_transform = Transform3D(Basis.looking_at(-away), pos)
	_reach_half = Vector2.ZERO
	if grid_handle >= 0: _map.interactable_grid.move(grid_handle, Vector2(pos.x, pos.z))
