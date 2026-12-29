class_name SelectInfoContainer extends PanelContainer

@export var label: Label

var selected_interactable: Interactable:
	set(value):
		selected_interactable = value
		if selected_interactable == null:
			text = " \n "
			hide()

var text: String:
	set(new_text):
		text = new_text
		label.text = text

func _ready() -> void:
	text = ""

func _process(_delta: float) -> void:
	if selected_interactable: display_info(selected_interactable)

func display_info(selected: Interactable) -> void:
	text = selected.info()
