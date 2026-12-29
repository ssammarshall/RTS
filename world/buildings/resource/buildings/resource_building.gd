class_name ResourceBuilding extends Building

enum DepositResult { DEPOSITED, PARTIAL, FULL }

const RESOURCE_RANGE := 50.0 # Spawns of the building's resource within this distance (centre to centre) are gathered from.

signal deposit_blocked(building: ResourceBuilding)
signal capacity_available(building: ResourceBuilding)

@export var item_data: ItemData # The tool it hands out.
var nearby_resource_spawns: Array[ResourceSpawn]

# The job has to exist before the building first enters the tree, where it links its spawns.
func _init() -> void:
	job = Gatherer.new()
	var g := job as Gatherer
	g.anchor = Gatherer.ResourceAnchor.BUILDING
	g.resource_building = self

func _ready() -> void:
	super._ready()
	assert(type != null)

# Spawns already on the map are linked here; spawns added later link themselves.
func _enter_tree() -> void:
	super._enter_tree()
	if grid_handle < 0: return
	for spawn in spawns_in_range(): add_spawn(spawn)

func _exit_tree() -> void:
	for spawn in nearby_resource_spawns.duplicate(): remove_spawn(spawn)
	super._exit_tree()

# Spawns of a material this building stores with some left, within RESOURCE_RANGE.
func spawns_in_range() -> Array[ResourceSpawn]:
	var spawns: Array[ResourceSpawn] = []
	for interactable in interactables_near(RESOURCE_RANGE):
		var rs := interactable as ResourceSpawn
		if rs and stock.allows(rs.resource.type) and rs.resource.amount > 0: spawns.append(rs)
	return spawns

func add_spawn(rs: ResourceSpawn) -> void:
	if not stock.allows(rs.resource.type) or rs.resource.amount <= 0 or nearby_resource_spawns.has(rs): return
	nearby_resource_spawns.append(rs)
	rs.depleted.connect(Callable(remove_spawn))
	if construction_complete: rs.add_nearby_building(self)
	if nearby_resource_spawns.size() == 1: # The only nearby spawn.
		var g := job as Gatherer
		g.resource_spawn = rs
		_offer_slots()

func remove_spawn(rs: ResourceSpawn) -> void:
	if not nearby_resource_spawns.has(rs): return
	nearby_resource_spawns.erase(rs)
	rs.remove_nearby_building(self)
	if rs.depleted.is_connected(Callable(remove_spawn)): rs.depleted.disconnect(Callable(remove_spawn))

	var g := job as Gatherer
	if g.resource_spawn == rs:
		g.resource_spawn = nearby_resource_spawns[0] if not nearby_resource_spawns.is_empty() else null

# Gatherers need a spawn to work.
func free_slots(job_script: Script) -> int:
	return 0 if nearby_resource_spawns.is_empty() and job_script == job.get_script() else super.free_slots(job_script)

func complete_construction() -> void:
	if construction_complete: return
	super.complete_construction()
	for spawn in nearby_resource_spawns:
		spawn.add_nearby_building(self)

func deposit_resource(unit: Unit) -> DepositResult:
	var carried := unit.inventory.resource
	if not carried or not stock.allows(carried.type): return DepositResult.DEPOSITED
	if stock.space() == 0: return DepositResult.FULL

	carried.amount -= stock.add(carried.type, carried.amount)
	return DepositResult.PARTIAL if carried.amount > 0 else DepositResult.DEPOSITED

func take(material: StrategicResource.Type, count: int) -> int:
	var was_full := stock.space() == 0
	var taken := stock.take(material, count)
	if was_full and stock.space() > 0: capacity_available.emit(self)
	return taken

func get_item_type() -> ItemData.Type:
	return item_data.type if item_data else ItemData.Type.NONE

func interaction_name(unit: Unit) -> String:
	if not construction_complete: return super.interaction_name(unit)
	var carried := unit.inventory.resource
	if carried and carried.amount > 0 and stock.allows(carried.type) and stock.space() > 0: return "Deposit"
	if get_item_type() != ItemData.Type.NONE and not unit.inventory.has_item(get_item_type()):
		return "Take " + (ItemData.Type.keys()[get_item_type()] as String).capitalize()
	return ""

func unit_interaction(unit: Unit, _times := 1) -> bool:
	if get_item_type() != ItemData.Type.NONE and not unit.inventory.has_item(get_item_type()):
		unit.inventory.equip(item_data, unit)

	if deposit_resource(unit) != DepositResult.DEPOSITED: deposit_blocked.emit(self)
	return false
