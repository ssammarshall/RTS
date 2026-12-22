class_name BuildingType extends Resource
# What every building of a type shares (Type Object / Flyweight).

@export var title := ""

@export_group("Storage")
@export_flags("Food", "Wood", "Gold", "Stone") var stores := 0
@export var capacity := 0
@export_flags("Food", "Wood", "Gold", "Stone") var gives := 0
@export var storage := false # Its haulers fill it from producers and piles.

@export_group("Work")
@export_range(1, 5) var priority := 3 # 1 is the highest.
@export var slots: Dictionary[Script, int] = {}

@export_group("Construction")
@export var cost: Dictionary[StrategicResource.Type, int] = {}
@export var build_seconds := 60.0 # For one builder, with everything delivered.
@export var site_slots: Dictionary[Script, int] = {}

func cost_total() -> int:
	var total := 0
	for material in cost: total += cost[material]
	return total

func cost_flags() -> int:
	var flags := 0
	for material in cost: flags |= 1 << material
	return flags
