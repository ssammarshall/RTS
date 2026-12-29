class_name ResourceSpawn extends Interactable

signal depleted(spawn: ResourceSpawn)
signal nearby_buildings_changed(spawn: ResourceSpawn)

@export var resource: StrategicResource
@export var item_data: ItemData # The tool it needs.
var nearby_resource_buildings: Array[ResourceBuilding]
var job := Gatherer.new()

func _init() -> void:
	job.anchor = Gatherer.ResourceAnchor.SPAWN
	job.resource_spawn = self

func _ready() -> void:
	super._ready()
	assert(resource != null)

# Resource buildings already on the map link this spawn if it's in their range.
func _enter_tree() -> void:
	super._enter_tree()
	if grid_handle < 0: return
	for interactable in interactables_near(ResourceBuilding.RESOURCE_RANGE):
		if interactable is ResourceBuilding: (interactable as ResourceBuilding).add_spawn(self)

func _exit_tree() -> void:
	if grid_handle >= 0:
		for interactable in interactables_near(ResourceBuilding.RESOURCE_RANGE):
			if interactable is ResourceBuilding: (interactable as ResourceBuilding).remove_spawn(self)
	super._exit_tree()

func work_job(unit: Unit = null) -> Job:
	return job if not unit or unit.type.allows_job(job) else null

# A gatherer sent here takes a slot at a building it delivers to.
func has_slot_for(job_template: Job) -> bool:
	var job_script := job_template.get_script() as Script
	return nearby_resource_buildings.any(func(building: ResourceBuilding) -> bool: return building.free_slots(job_script) > 0)

# At the nearest building it delivers to that has a worker to free.
func make_room(job_template: Job) -> bool:
	var buildings := nearby_resource_buildings.duplicate()
	buildings.sort_custom(func(a: Building, b: Building) -> bool: return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	for building in buildings:
		if building.make_room(job_template): return true
	return false

func add_nearby_building(building: ResourceBuilding) -> void:
	if nearby_resource_buildings.has(building): return
	nearby_resource_buildings.append(building)
	nearby_buildings_changed.emit(self)

func remove_nearby_building(building: ResourceBuilding) -> void:
	if not nearby_resource_buildings.has(building): return
	nearby_resource_buildings.erase(building)
	nearby_buildings_changed.emit(self)

func extract(amount := 1) -> int:
	var extracted := clampi(resource.amount, 0, amount)
	if extracted <= 0: return 0
	resource.amount -= extracted
	if resource.amount <= 0: depleted.emit(self) # Fires once, on the crossing to empty.
	return extracted

func get_item_type() -> ItemData.Type:
	return item_data.type if item_data else ItemData.Type.NONE

func unit_interaction(unit: Unit, times := 1) -> bool:
	return gather(unit, times)

# Until its load is full; the interaction after that finishes the command.
func interactions_left(unit: Unit) -> int:
	var inventory := unit.inventory
	return maxi(inventory.resource_limit - inventory.resource.amount, 0) + 1 if inventory.resource else 1

func info() -> String:
	return "%s\n%s %d" % [super.info(), StrategicResource.Type.keys()[resource.type], resource.amount]

func interaction_name(unit: Unit) -> String:
	var inventory := unit.inventory
	if resource.amount <= 0: return ""
	if get_item_type() != ItemData.Type.NONE and not inventory.has_item(get_item_type()): return ""
	if inventory.resource and inventory.resource.type == resource.type and inventory.resource.amount >= inventory.resource_limit: return ""
	return "Gather"

# Up to `times` gathering interactions, each taking one resource with one use of the tool. False once the unit has to
# stop: it lacks the tool, its load is full or the spawn is empty (the interaction after that finishes the command).
func gather(unit: Unit, times: int) -> bool:
	var inventory := unit.inventory
	var tool_needed := get_item_type() != ItemData.Type.NONE
	if tool_needed and not inventory.has_item(get_item_type()): return false
	inventory.swap_resource_type(resource.type, unit)
	var n := mini(times, mini(inventory.resource_limit - inventory.resource.amount, resource.amount))
	var used := inventory.use_item(unit, n) if n > 0 else 0
	inventory.resource.amount += extract(used)
	return n == times and (used == n or not tool_needed)
