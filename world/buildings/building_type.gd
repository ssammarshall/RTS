class_name BuildingType extends Resource
# What every building of a type shares (Type Object / Flyweight).

@export var title := ""

@export_group("Storage")
@export_flags("Food", "Wood", "Gold", "Stone") var stores := 0
@export var capacity := 0
