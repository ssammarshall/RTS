class_name GroundPile extends StockHolder
# Loads dropped on the ground. It isn't carved into the navmesh and is on the building layer only.
# It gives everything it holds as outputs, so haulers empty it, and it's removed once empty.

const MERGE_DISTANCE := 3.0
const SCENE_PATH := "res://world/buildings/ground_pile/ground_pile.tscn" # Loaded, not preloaded: the scene holds this script.

static var _scene: PackedScene

func _init() -> void:
	removed_when_empty = true

func info() -> String:
	return type.title + _stock_info()

# The unit's load goes onto the nearest of its faction's piles within MERGE_DISTANCE, or a new one at its feet.
static func drop(unit: Unit) -> void:
	var carried := unit.inventory.resource
	var map := Map.current
	if not carried or carried.amount <= 0 or not map or not map.is_ancestor_of(unit): return
	var at := unit.global_position
	var pile: GroundPile = null
	var nearest := INF
	map.interactable_grid.query_circle(Vector2(at.x, at.z), MERGE_DISTANCE, _found)
	for building: Interactable in _found:
		var candidate := building as GroundPile
		if not candidate or candidate.faction != unit.faction or candidate.is_queued_for_deletion(): continue
		var distance := Vector2(candidate.global_position.x - at.x, candidate.global_position.z - at.z).length_squared()
		if distance < nearest:
			nearest = distance
			pile = candidate
	if not pile:
		if not _scene: _scene = load(SCENE_PATH) as PackedScene
		pile = _scene.instantiate() as GroundPile
		pile.faction = unit.faction
		var heightmap := map.get_heightmap()
		if heightmap: at.y = heightmap.height_at(at.x, at.z)
		pile.position = map.to_local(at)
		map.add_child(pile)
	carried.amount -= pile.stock.add(carried.type, carried.amount)
