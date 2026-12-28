class_name InteractCommand extends UnitCommand

const INTERACT_INTERVAL := 1.0 / 60.0
const REACH_SLACK := 0.5 # How far a unit can be pushed out of its reach and still count as at its target.

static var work_spots := true # Off to compare with arriving by reach.

var target: Node3D
var from: Node3D
var _spot := -1
var _spotless := false
var _elapsed: float = 0.0
var _arrived := false

func _init(_target: Node3D, _from: Node3D = null) -> void:
	target = _target
	from = _from
	assert(target != null)

# Called once UnitCommand is set to active command.
func enter(unit: Unit) -> void:
	_elapsed = 0.0
	_arrived = false
	_spotless = false
	if unit.is_at(target, REACH_SLACK): return
	_walk(unit, is_instance_valid(from) and unit.is_at(from, REACH_SLACK))

# To a work spot at a building, sharing the route from `from` if the unit stands there; by reach without a spot, and to
# a cart being pulled.
func _walk(unit: Unit, shared: bool) -> void:
	var building := target as Interactable
	var moving := _moves(target)
	if moving: _release()
	elif building and _spot < 0 and not _spotless and work_spots: _spot = building.claim_spot(unit.global_position)
	var route := RouteCache.key(from, target, _spot) if shared and not moving and not _moves(from) else ""
	if _spot >= 0: unit.path_finder.add_to_path_queue(building.spot_position(_spot), route)
	else: unit.path_finder.add_to_path_queue(target.global_position, route, building)

# The first think at the target interacts once; after that, once per INTERACT_INTERVAL of elapsed time.
# A unit walking there waits for its leg to end; one pushed away from its target, or whose leg ended stuck, walks there
# again. One whose spot turned out out of reach walks there by reach. A cart that's pulled away is chased, or ends the
# command.
func think(unit: Unit, delta: float) -> void:
	if not is_instance_valid(target):
		finished.emit()
		return
	var moving := _moves(target)
	if moving and not _chases():
		finished.emit()
		return
	if unit.pathing:
		if moving and _spot >= 0:
			_release()
			unit.path_finder.chase(target as Interactable)
		return
	if not unit.is_at(target, REACH_SLACK):
		if _arrived or unit.path_finder.gave_up or _spot < 0 and _chases() and target.global_position != unit.path_finder.target: _walk(unit, false)
		elif _spot >= 0:
			_release()
			_spotless = true
			_walk(unit, false)
		_arrived = false
		return
	if _arrived:
		_elapsed += delta
	else:
		_arrived = true
		_elapsed = INTERACT_INTERVAL
	var times := floori(_elapsed / INTERACT_INTERVAL + 0.001)
	if times <= 0: return
	_elapsed -= times * INTERACT_INTERVAL
	interact(unit, times)

# While gathering, think again when the load is full: the interaction after the last gather finishes the command.
func next_think(unit: Unit) -> float:
	if not _arrived: return Unit.FALLBACK_THINK if not unit.pathing and _moves(target) else INF
	var remaining := 1
	if target is ResourceSpawn and unit.inventory.resource:
		remaining = maxi(unit.inventory.resource_limit - unit.inventory.resource.amount, 0) + 1
	return remaining * INTERACT_INTERVAL - _elapsed

# Called once UnitCommand is finished or changed.
func exit(unit: Unit) -> void:
	if unit.pathing: unit.path_finder.end_pathing()
	_release()

func _chases() -> bool:
	return false

static func _moves(node: Node3D) -> bool:
	return node is Interactable and (node as Interactable).moving

func _release() -> void:
	if _spot >= 0 and is_instance_valid(target): (target as Interactable).release_spot(_spot)
	_spot = -1

# `times` interactions at once: gathering takes one resource per interaction; a building is used once. Sites are
# built with a BuildCommand.
func interact(unit: Unit, times := 1) -> void:
	if target is ResourceSpawn:
		if (target as ResourceSpawn).gather(unit, times): return

	elif target is Interactable:
		var b := target as Interactable
		if b.is_built(): b.unit_interaction(unit)
	
	finished.emit()
