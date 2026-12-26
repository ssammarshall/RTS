class_name Inventory extends Resource

var equipped_item: Item
var resource: StrategicResource
var resource_limit: int = 10

func equip(item_data: ItemData, unit: Unit) -> void:
	var item := item_data.scene.instantiate() as Item
	if not item:
		printerr("Failed to instantiate item from scene: ", item_data.scene)
		return
	item.data = item_data
	item.durability = item_data.max_durability
	if equipped_item: unequip(unit)
	equipped_item = item
	for visual in item.find_children("*", "VisualInstance3D", true, false): Units.fit_far_ring(visual)
	unit.add_child(equipped_item)

func has_item(type: ItemData.Type) -> bool:
	if not equipped_item: return false
	elif equipped_item.get_item_type() == type: return true
	return false

# A load of another material is dropped on the ground first.
func swap_resource_type(new_type: StrategicResource.Type, unit: Unit) -> void:
	if resource and resource.type != new_type:
		GroundPile.drop(unit)
		resource.amount = 0
		resource.type = new_type
	elif not resource:
		resource = StrategicResource.new()
		resource.type = new_type

func unequip(unit: Unit) -> void:
	if equipped_item:
		unit.remove_child(equipped_item)
		equipped_item.queue_free()
		equipped_item = null

# Uses the equipped item up to `times` times and returns the uses made; a worn-out item is unequipped.
func use_item(unit: Unit, times := 1) -> int:
	if not equipped_item: return 0
	var used := equipped_item.use(times)
	if equipped_item.durability <= 0: unequip(unit)
	return used
