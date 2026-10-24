class_name BuildingType extends Resource
# What every building of a type shares (Type Object / Flyweight).

@export var title := ""

@export_group("Storage")
@export_flags("Food", "Wood", "Gold", "Stone") var stores := 0
@export var capacity := 0

@export_group("Work")
@export_range(1, 5) var priority := 3 # 1 is the highest.
@export var slots: Dictionary[Script, int] = {}
