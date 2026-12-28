class_name Gatherer extends Job

enum ResourceAnchor { BUILDING, SPAWN }
var anchor := ResourceAnchor.BUILDING

var resource_building: ResourceBuilding
var resource_spawn: ResourceSpawn

enum Replan { REEVALUATE = 1, SPAWN_DEPLETED = 2, DEPOSIT_BLOCKED = 4, CAPACITY_AVAILABLE = 8 }

var _unit: Unit
var _connected_building: Building
var _connected_spawn: ResourceSpawn
var _waiting := false
var _replan := 0

# Coarse trips: a Dormant unit that has jumped both legs of its loop makes the next trips with a TripCommand.
static var coarse_trips := true # Off to compare with walking every leg.
var _pile_leg := -1.0 # Length of the last leg to the pile, if it was jumped whole from where the loop leaves the building.
var _pile_spot := Vector3.ZERO
var _left_pile := false # The unit last left the pile on its loop, with a full load.
var _steady := false # The unit last left the building where it arrives from the pile, empty.

func _init() -> void:
	pass

func think(unit: Unit, _delta: float) -> void:
	if _replan == 0: return
	var replan := _replan
	_replan = 0
	_settle_trip(unit)

	if _waiting:
		if replan & Replan.CAPACITY_AVAILABLE: start_schedule(unit)
	elif replan & Replan.DEPOSIT_BLOCKED:
		_handle_deposit_blocked(unit)
	if unit.current_job != self: return

	if replan & Replan.REEVALUATE:
		reevaluate(unit)
	elif replan & Replan.SPAWN_DEPLETED:
		if _waiting: _replan |= Replan.SPAWN_DEPLETED # Re-plan once the unit is working again.
		else: reevaluate(unit)

func reevaluate(unit: Unit) -> void:
	_settle_trip(unit)
	if not anchor_valid():
		unit.set_job(null)
		return

	var previous_building := resource_building
	var previous_spawn := resource_spawn

	if anchor == ResourceAnchor.BUILDING: resource_spawn = null
	else: resource_building = null

	select_derived()

	if resource_building == previous_building and resource_spawn == previous_spawn:
		return

	start_schedule(unit)

func anchor_valid() -> bool:
	if anchor == ResourceAnchor.BUILDING:
		return resource_building != null
	return resource_spawn != null and resource_spawn.resource.amount > 0 # Spawn anchor must still have resources.

# Select the closest resource building or spawn based on the anchor type.
func select_derived() -> void:
	var closest_distance: float = INF
	if resource_building and not resource_spawn:
		for spawn in resource_building.nearby_resource_spawns:
			if spawn.resource.amount <= 0: continue # Skip depleted spawns.
			var dist := resource_building.global_position.distance_squared_to(spawn.global_position)
			if dist < closest_distance:
				closest_distance = dist
				resource_spawn = spawn
	elif resource_spawn and not resource_building:
		for building in resource_spawn.nearby_resource_buildings:
			if not _can_work_at(building): continue
			var dist := resource_spawn.global_position.distance_squared_to(building.global_position)
			if dist < closest_distance:
				closest_distance = dist
				resource_building = building

func start_schedule(unit: Unit) -> void:
	super.start_schedule(unit)
	_waiting = false
	_pile_leg = -1.0
	_left_pile = false
	_steady = false

	select_derived()

	if not resource_building or not resource_spawn:
		unit.set_job(null)
		if unit.command is DropOffCommand: return

		# Go to either the ResourceBuilding or ResourceSpawn if set.
		if resource_building: unit.set_command(MoveCommand.new(resource_building.global_position))
		elif resource_spawn: unit.set_command(MoveCommand.new(resource_spawn.global_position))
		return
	
	var misfit := _carrying(unit) and not resource_building.stock.allows(unit.inventory.resource.type)
	if resource_spawn.get_item_type() == ItemData.Type.NONE: # No item needed to gather resource.
		unit.inventory.unequip(unit) # Unequip any item the unit may have equipped. TODO: Check if the item can be saved before unequipping.
		set_first_command(InteractCommand.new(resource_spawn))
	elif not unit.inventory.has_item(resource_spawn.get_item_type()): # Unit does not have required item to gather resource. Go equip the item.
		if resource_building.get_item_type() != resource_spawn.get_item_type():
			printerr("ResourceBuilding and ResourceSpawn have different required item types. Cancel job. ", resource_building.get_item_type(), resource_spawn.get_item_type())
			unit.set_job(null)
			return
		set_first_command(InteractCommand.new(resource_building))
	elif _carrying(unit) and not misfit: # Deposit first.
		set_first_command(InteractCommand.new(resource_building))
	else: # Go to gather resource.
		set_first_command(InteractCommand.new(resource_spawn))

	_connect(unit)
	var drop_off := DropOffCommand.begin(unit, null) if misfit else null
	if drop_off: current_command_index = -1 # The schedule starts once it's done.
	unit.set_command(drop_off if drop_off else get_current_command())

# The loop's next command. A Dormant unit leaving the building, after jumping both legs of its loop whole, makes the
# next trips coarsely. The trip's length comes from the legs' lengths, so late thinks don't stretch it. The leg to the
# pile only counts from where the unit arrives at the building from the pile: its first visit (to fetch a tool, say) can
# end on the far side.
func next_command(previous: UnitCommand = null) -> UnitCommand:
	var regular := previous == get_current_command() and _unit.detail == Unit.Detail.DORMANT and _replan == 0
	var command := super.next_command(previous)
	var leg := _unit.path_finder.jumped if regular else -INF
	_unit.path_finder.jumped = 0.0 # A command that starts at its target walks no leg.
	var carried := _unit.inventory.resource.amount if _unit.inventory.resource else 0
	if (command as InteractCommand).target == resource_spawn: # Leaving the building.
		var pile_leg := _pile_leg
		_pile_leg = -1.0
		_steady = regular and _left_pile and carried == 0
		_left_pile = false
		if _steady and pile_leg >= 0.0 and leg >= 0.0 and coarse_trips:
			var tps := Engine.physics_ticks_per_second
			var to_pile_end := _walk_ticks(pile_leg) + roundi(_unit.inventory.resource_limit * InteractCommand.INTERACT_INTERVAL * tps)
			return TripCommand.new(self, to_pile_end + _walk_ticks(leg), to_pile_end, _pile_spot)
	else: # Leaving the pile.
		_left_pile = regular and carried == _unit.inventory.resource_limit
		_pile_leg = leg if _left_pile and _steady else -1.0
		_pile_spot = _unit.global_position
	return command

# Ticks a walking or jumping unit takes for a leg of `length`; it arrives on the first tick it's there by.
func _walk_ticks(length: float) -> int:
	return ceili(length / _unit.current_speed * Engine.physics_ticks_per_second)

func set_first_command(command: InteractCommand) -> void:
	schedule.clear()
	var other: Node3D = resource_building
	if command.target is ResourceBuilding: other = resource_spawn # Equip item or deposit first, then gather.
	command.from = other
	schedule.append(command)
	schedule.append(InteractCommand.new(other, command.target))

func _connect(unit: Unit) -> void:
	_disconnect()
	_unit = unit
	if not resource_building or not resource_spawn: return

	if anchor == ResourceAnchor.BUILDING:
		resource_building.removed.connect(_on_anchor_removed)
		resource_spawn.removed.connect(_on_derived_removed)
	else:
		resource_spawn.removed.connect(_on_anchor_removed)
		resource_building.removed.connect(_on_derived_removed)
		resource_spawn.nearby_buildings_changed.connect(_on_nearby_buildings_changed)

	resource_spawn.depleted.connect(_on_spawn_depleted)
	resource_building.capacity_available.connect(_on_capacity_available)
	resource_building.deposit_blocked.connect(_on_deposit_blocked)

	_connected_building = resource_building
	_connected_spawn = resource_spawn
	work_at(unit, resource_building)

func _disconnect() -> void:
	if _connected_building:
		if _connected_building.removed.is_connected(_on_anchor_removed): _connected_building.removed.disconnect(_on_anchor_removed)
		if _connected_building.removed.is_connected(_on_derived_removed): _connected_building.removed.disconnect(_on_derived_removed)
		if _connected_building is ResourceBuilding:
			var rb := _connected_building as ResourceBuilding
			if rb.capacity_available.is_connected(_on_capacity_available): rb.capacity_available.disconnect(_on_capacity_available)
			if rb.deposit_blocked.is_connected(_on_deposit_blocked): rb.deposit_blocked.disconnect(_on_deposit_blocked)
	if _connected_spawn:
		if _connected_spawn.removed.is_connected(_on_anchor_removed): _connected_spawn.removed.disconnect(_on_anchor_removed)
		if _connected_spawn.removed.is_connected(_on_derived_removed): _connected_spawn.removed.disconnect(_on_derived_removed)
		if _connected_spawn.nearby_buildings_changed.is_connected(_on_nearby_buildings_changed): _connected_spawn.nearby_buildings_changed.disconnect(_on_nearby_buildings_changed)
		if _connected_spawn.depleted.is_connected(_on_spawn_depleted): _connected_spawn.depleted.disconnect(_on_spawn_depleted)
	_connected_building = null
	_connected_spawn = null

# A unit on coarse trips is put where its trip has got to before anything re-plans it.
func _settle_trip(unit: Unit) -> void:
	if unit.command is TripCommand:
		(unit.command as TripCommand).settle(unit)
		unit.wake()

func _unit_active() -> bool:
	return is_instance_valid(_unit) and _unit.is_inside_tree()

func _on_anchor_removed(_anchor: Interactable) -> void:
	if _unit_active(): _unit.set_job(null) # Anchor is fixed intent; without it the job cannot continue.

func _on_derived_removed(_derived: Interactable) -> void:
	if _unit_active(): reevaluate(_unit) # Find the derived ResourceAnchor or cancel if none remain.

func _on_nearby_buildings_changed(_spawn: ResourceSpawn) -> void:
	_request(Replan.REEVALUATE) # Optimize to the closest building; only connected for spawn anchors.

func _on_spawn_depleted(_spawn: ResourceSpawn) -> void:
	_request(Replan.SPAWN_DEPLETED)

# A unit delivering to this building right now is handled at once; its command is about to finish.
func _on_deposit_blocked(building: ResourceBuilding) -> void:
	if not _unit_active() or not _carrying(_unit): return
	if _unit.command is InteractCommand and (_unit.command as InteractCommand).target == building: _handle_deposit_blocked(_unit)
	else: _request(Replan.DEPOSIT_BLOCKED)

func _handle_deposit_blocked(unit: Unit) -> void:
	if not _carrying(unit) or unit.command is DropOffCommand: return
	var target := find_building_with_space()
	if not target:
		_waiting = true
		unit.set_command(WaitForCapacityCommand.new())
		return

	resource_building = target
	if anchor == ResourceAnchor.BUILDING: resource_spawn = null
	start_schedule(unit)

func _carrying(unit: Unit) -> bool:
	return unit.inventory.resource != null and unit.inventory.resource.amount > 0

func _request(replan: Replan) -> void:
	if not _unit_active(): return
	_replan |= replan
	_unit.wake()

func find_building_with_space() -> ResourceBuilding:
	if not resource_spawn: return null
	var closest: ResourceBuilding = null
	var closest_distance: float = INF
	for building in resource_spawn.nearby_resource_buildings:
		if building.stock.space() == 0 or not _can_work_at(building): continue
		var dist := resource_spawn.global_position.distance_squared_to(building.global_position)
		if dist < closest_distance:
			closest_distance = dist
			closest = building
	return closest

func _can_work_at(building: Building) -> bool:
	return building == workplace or building.free_slots(get_script()) > 0

func _on_capacity_available(_building: ResourceBuilding) -> void:
	if _waiting: _request(Replan.CAPACITY_AVAILABLE)

func teardown(unit: Unit) -> void:
	_settle_trip(unit)
	_disconnect()
	_unit = null
	_replan = 0

func home() -> Building:
	return resource_building if is_instance_valid(resource_building) else null

func copy() -> Gatherer:
	var gatherer := Gatherer.new()
	gatherer.anchor = anchor
	gatherer.resource_building = resource_building
	gatherer.resource_spawn = resource_spawn
	return gatherer
