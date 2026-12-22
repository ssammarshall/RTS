class_name BuildingPanel extends PanelContainer

@export var button: Button
@export var storage_button: Button

var user: User

func _ready() -> void:
	button.pressed.connect(_place.bind(Global.MINE))
	storage_button.pressed.connect(_place.bind(Global.STORAGE))

func _place(scene: PackedScene) -> void:
	SignalBus.start_building_placement.emit(user, scene.instantiate() as Building)
