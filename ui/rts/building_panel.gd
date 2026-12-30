class_name BuildingPanel extends PanelContainer

@export var building_scenes: Array[PackedScene]
@export var buttons: HBoxContainer

var user: User

func _ready() -> void:
	for scene in building_scenes:
		var building := scene.instantiate() as Building
		var button := Button.new()
		button.text = building.type.title
		building.free()
		button.pressed.connect(_place.bind(scene))
		buttons.add_child(button)

func _place(scene: PackedScene) -> void:
	SignalBus.start_building_placement.emit(user, scene.instantiate() as Building)
