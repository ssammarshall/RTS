class_name GUI extends CanvasLayer

var user: User

# Nodes.
@export var available_units: AvailableUnitsContainer
@export var select_info: SelectInfoContainer
@export var building_panel: BuildingPanel
@export var totals_label: Label

@onready var fps_label = $FPSLabel

var selected_objects: Array[Interactable]
var _shown_stock := PackedInt64Array()
var _shown_population: Dictionary[Caste, int] = {}

func _ready() -> void:
	await owner.ready
	
	user = owner as User
	assert(user != null)
	
	user.clear_all_selected.connect(Callable(_on_clear_all_selected))
	
	available_units.user = user
	
	select_info.hide()
	SignalBus.interactable_selected.connect(Callable(_on_interactable_selected))
	
	building_panel.user = user
	building_panel.hide()
	SignalBus.set_build_mode.connect(Callable(_on_set_build_mode))
	
	match user.current_mode:
		user.MODE.RTS:
			for i in user.control_groups.size():
				available_units.load_group(user.control_groups[i])

func _physics_process(_delta: float) -> void:
	fps_label.set_text("FPS: %d" % Engine.get_frames_per_second())

func _process(_delta: float) -> void:
	if not user or not user.faction: return
	var faction := user.faction
	if faction.stock == _shown_stock and faction.population == _shown_population: return
	_shown_stock = faction.stock
	_shown_population = faction.population.duplicate()
	var parts := PackedStringArray()
	for kind in _shown_stock.size(): parts.append("%s %d" % [StrategicResource.Type.keys()[kind], _shown_stock[kind]])
	for caste in _shown_population: parts.append("%s %d" % [caste.title, _shown_population[caste]])
	totals_label.text = "    ".join(parts)

func _on_clear_all_selected() -> void:
	while not selected_objects.is_empty(): _deselect(selected_objects.back())

func _deselect(interactable: Interactable) -> void:
	selected_objects.erase(interactable)
	interactable.removed.disconnect(_deselect)
	interactable.select(false)
	if select_info.selected_interactable == interactable: select_info.selected_interactable = null

func _on_interactable_selected(interactable: Interactable) -> void:
	if interactable.is_queued_for_deletion(): return # Its removed signal is already out.
	if not selected_objects.has(interactable):
		selected_objects.append(interactable)
		interactable.removed.connect(_deselect)
		interactable.select(true)
	
	if not select_info.visible:
		select_info.show()
	select_info.selected_interactable = interactable

func _on_set_build_mode(value: bool) -> void:
	building_panel.visible = value
