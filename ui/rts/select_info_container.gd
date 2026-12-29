class_name SelectInfoContainer extends PanelContainer

@export var label: Label

var selected_building: Interactable:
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

func display_building_info(selected: Interactable) -> void:
	var info := selected.type.title
	var depot := selected as Depot
	if depot: info += _stock_info(depot)
	var building := selected as Building
	if building: info += _work_info(building)
	var spawn := selected as ResourceSpawn
	if spawn: info += "\n%s %d" % [StrategicResource.Type.keys()[spawn.resource.type], spawn.resource.amount]
	text = info

static func _stock_info(depot: Depot) -> String:
	var info := ""
	var stock := depot.stock
	var site := depot as Building
	if site and (site.construction_complete or site.cancelled): site = null
	if site: info += "\nBuilt %d%%" % floori(site.build_progress() * 100.0)
	if stock.capacity > 0:
		for kind in StrategicResource.Type.values():
			if not stock.allows(kind): continue
			info += "\n%s %d" % [StrategicResource.Type.keys()[kind], stock.amount(kind)]
			if site: info += " / %d" % site.type.cost[kind]
		if not site and not depot is GroundPile: info += "\n%d / %d" % [stock.total, stock.capacity]
	return info

static func _work_info(building: Building) -> String:
	var info := ""
	if building.cancelled: info += "\nAbandoned"
	if not building.jobs().is_empty() and not building.slots.is_empty():
		info += "\nPriority %d" % building.priority
		for job in building.jobs():
			var job_script := job.get_script() as Script
			info += "\n%s %d / %d" % [job_script.get_global_name(), building.filled(job_script), building.cap(job_script)]
	return info
