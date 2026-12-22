extends Node

enum COLLISION_LAYER {
	NONE,
	WORLD,
	UNIT,
	RESERVED,
	BUILDING,
	TERRAIN
}

# Scenes.

# Buildings.
# Production Buildings.
const MINE: PackedScene = preload("uid://g4mdodnqw4f5")
const STORAGE: PackedScene = preload("res://world/buildings/storage/storage.tscn")

# UI.
const GROUP_CARD: PackedScene = preload("uid://bk2ukam6im5of")
const UNIT_CARD: PackedScene = preload("uid://cmvjcr2lua8ob")

# Materials.
const BUILDING_PREVIEW_MATERIAL: ShaderMaterial = preload("res://world/buildings/building_preview_material.tres")

# Colors.
var GREEN_TRANSPARENT := Color("43e34366")
var RED_TRANSPARENT := Color("fa0d4e49")
var WHITE_TRANSPARENT := Color("ffffff49")
var YELLOW_TRANSPARENT := Color("ffe64366")
