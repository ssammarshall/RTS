class_name SelectInfoContainer extends PanelContainer

@export var label: Label

var selected_building: Building:
	set(building):
		selected_building = building
		if selected_building == null:
			text = " \n "
			hide()

var text: String:
	set(new_text):
		text = new_text
		label.text = text

func _ready() -> void:
	text = ""

func _process(_delta: float) -> void:
	if selected_building: display_building_info(selected_building)

func display_building_info(building: Building) -> void:
	var info := building.type.title
	var stock := building.stock
	if stock.capacity > 0:
		for kind in StrategicResource.Type.values():
			if stock.allows(kind): info += "\n%s %d" % [StrategicResource.Type.keys()[kind], stock.amount(kind)]
		info += "\n%d / %d" % [stock.total, stock.capacity]
	if building.job and not building.slots.is_empty():
		var job_script := building.job.get_script() as Script
		info += "\nPriority %d\n%s %d / %d" % [building.priority, job_script.get_global_name(), building.filled(job_script), building.cap(job_script)]
	var spawn := building as ResourceSpawn
	if spawn: info += "\n%s %d" % [StrategicResource.Type.keys()[spawn.resource.type], spawn.resource.amount]
	text = info
