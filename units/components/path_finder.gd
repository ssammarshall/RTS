class_name PathFinder extends RefCounted

const WAYPOINT_REACHED := 1.0
const SPOT_REACHED := 0.25 # The last point of a leg without a target building.
const JOIN_DISTANCE := 3.0
const ARRIVAL_DEPTH := 0.1 # The arrival point is this far inside the unit's reach rather than on its edge.
const ARRIVAL_REACHED := 0.5 # A walking unit whose reach never touches the target stops this close to the path's end.
const ARRIVAL_NEAR := 3.0 # Within this of the arrival point a walking unit checks its reach every tick (it cuts corners).
const STUCK_TIME := 2.0
const PROGRESS := 0.5
const STUCK_TRIES := 3
const PASSED_NEAR := 3.0
const BUILDING_GUARD := 4.0
const CHASE_DISTANCE := 3.0

static var queries := 0
static var legs := 0
static var straight_legs := 0 # Legs that ended before their path query ran.
static var repaths := 0 # After a re-bake.
static var stuck_repaths := 0
static var stuck_legs := 0
static var passed_points := 0
static var guarded_points := 0
static var chases := 0
static var _found: Array = []

var unit: Unit
var target := Vector3.ZERO
var desired_velocity := Vector3.ZERO
var desired_yaw := 0.0
var jumped := 0.0 # How far a Dormant unit has jumped along this leg; -INF if it walked part of it.
var gave_up := false

var _path := PackedVector3Array()
var _index := 0
var _queue: Array[Vector3] = []
var _needs_path := false
var _query: PathQuery
var _route := "" # RouteCache key of this leg, empty for one-off legs.
var _reach: Interactable # The leg's target: the leg ends where the unit's reach first touches it.
var _waiting_for := "" # RouteCache key this finder waits on.
var _tiles := Rect2i()
var _change := 0
var _jump_tick := 0
var _arrival_index := -1
var _arrival_point := Vector3.ZERO
var _arrival_touches := false # Whether the unit's reach touches the target on the way, at _arrival_point.
var _progress_index := -1
var _progress_distance := 0.0
var _progress_tick := 0
var _stuck_tries := 0
var _clear_index := -1
var _clear := false

func _init(owner_unit: Unit) -> void:
	unit = owner_unit

# `route` shares the leg's path through RouteCache; the unit has to be standing at the route's from node.
func add_to_path_queue(pos: Vector3, route := "", reach: Interactable = null) -> void:
	if not unit.pathing: _start_leg(pos, route, reach)
	elif not _queue.has(pos): _queue.append(pos)

func end_pathing() -> void:
	if unit.pathing and _needs_path: straight_legs += 1
	_queue.clear()
	_path = PackedVector3Array()
	_index = 0
	_arrival_index = -1
	_needs_path = false
	_query = null
	_route = ""
	_reach = null
	desired_velocity = Vector3.ZERO
	unit.pathing = false
	unit.wake()

func think() -> void:
	if not unit.pathing: return
	if is_instance_valid(_reach) and _reach.global_position.distance_squared_to(target) > CHASE_DISTANCE * CHASE_DISTANCE: chase(_reach)
	elif _needs_path or _rebaked(): _request_path()
	elif unit.detail == Unit.Detail.DORMANT or unit.driven: _progress_index = -1
	else: _check_progress()

# A walking unit that hasn't come PROGRESS closer to its next point in STUCK_TIME re-paths from where it stands; its
# leg ends when that has failed STUCK_TRIES times. The next point is measured from the first think on each path.
func _check_progress() -> void:
	var heading := is_instance_valid(_reach) and _arrival_index >= 0 and _index >= _arrival_index
	var next := _arrival_point if heading else _path[mini(_index, _path.size() - 1)]
	var pos := unit.global_position
	var distance := Vector2(next.x - pos.x, next.z - pos.z).length()
	if _progress_index < 0 or _index != _progress_index or distance <= _progress_distance - PROGRESS:
		if _progress_index >= 0: _stuck_tries = 0
		_progress_index = _index
		_progress_distance = distance
		_progress_tick = Scheduler.tick
		return
	if Scheduler.tick - _progress_tick < STUCK_TIME * Engine.physics_ticks_per_second: return
	if _stuck_tries >= STUCK_TRIES:
		stuck_legs += 1
		gave_up = true
		_finish_leg()
		return
	_stuck_tries += 1
	stuck_repaths += 1
	_progress_index = -1
	_route = ""
	_request_path()

# Whether the map has merged a re-bake of a tile under the path since it was found.
func _rebaked() -> bool:
	var grid := Map.current.nav_grid
	if _change == grid.changes: return false
	if grid.changed_since(_tiles, _change):
		repaths += 1
		return true
	_change = grid.changes
	return false

# Aims the leg at where `building` is now, by reach. The unit keeps its old path until the new one comes in, or with
# `straight`, at the end of the old one, walks straight at the building.
func chase(building: Interactable, straight := false) -> void:
	chases += 1
	target = building.global_position
	_reach = building
	_route = ""
	_query = null
	_arrival_index = -1
	_progress_index = -1
	if straight:
		_path = PackedVector3Array([target])
		_index = 0
		_clear_index = -1
	_request_path()

func _outdated() -> bool:
	return is_instance_valid(_reach) and _reach.global_position != target

# Whether the path ends out of reach of where it was aimed: that's off the navmesh.
func _falls_short() -> bool:
	var end := _path[_path.size() - 1]
	return Vector2(end.x - target.x, end.z - target.z).length_squared() > unit.reach * unit.reach

# A leg with a target ends once the unit's reach touches it, on the way to _arrival_point. Where a cart no longer is, it
# aims again at once, but waits for the next think if the path fell short of the cart, so it doesn't query every tick.
func steer() -> void:
	var pos := unit.global_position
	var reach_leg := is_instance_valid(_reach)
	if reach_leg and _arrival_index < 0: _find_arrival()
	var followed := _arrival_index if reach_leg else _path.size()
	while _index < followed:
		var point := _path[_index]
		var reached := SPOT_REACHED if not reach_leg and _index == followed - 1 else WAYPOINT_REACHED
		var to_point := Vector2(point.x - pos.x, point.z - pos.z)
		var distance := to_point.length_squared()
		if distance > reached * reached and (distance > PASSED_NEAR * PASSED_NEAR or not _passed(to_point)): break
		_index += 1
	var next: Vector3
	if reach_leg:
		var heading := _index >= followed
		var to_arrival := Vector2(_arrival_point.x - pos.x, _arrival_point.z - pos.z).length_squared()
		if (heading or _reach.moving or to_arrival <= ARRIVAL_NEAR * ARRIVAL_NEAR) and _reach.in_reach(pos, unit.reach):
			_arrive()
			return
		if heading and to_arrival <= ARRIVAL_REACHED * ARRIVAL_REACHED and (not _arrival_touches or _outdated()):
			if _outdated() and not _falls_short(): chase(_reach, true)
			elif _needs_path or _outdated() and _reach.moving: desired_velocity = Vector3.ZERO
			else: _arrive()
			return
		next = _arrival_point if heading else _path[_index]
	elif _index < followed:
		next = _path[_index]
	else:
		_finish_leg()
		return
	var dir := Vector2(next.x - pos.x, next.z - pos.z).normalized()
	desired_velocity = Vector3(dir.x, 0.0, dir.y) * unit.current_speed
	desired_yaw = atan2(-dir.x, -dir.y)

# A unit pushed beside its path, within PASSED_NEAR of a point, has passed it once it's beyond it toward the first point
# at least WAYPOINT_REACHED further on (paths have duplicate points and tiny jogs), unless the point is near a building:
# one squeezed between its path and a building before a corner is beyond it too.
func _passed(to_point: Vector2) -> bool:
	if _index + 1 >= _path.size(): return false
	var point := _path[_index]
	var out := Vector2.ZERO
	for i in range(_index + 1, _path.size()):
		out = Vector2(_path[i].x - point.x, _path[i].z - point.z)
		if out.length_squared() >= WAYPOINT_REACHED * WAYPOINT_REACHED: break
	if to_point.dot(out) >= 0.0: return false
	if _clear_index != _index:
		_clear_index = _index
		_clear = not _near_building(_path[_index])
		if not _clear: guarded_points += 1
	if _clear: passed_points += 1
	return _clear

# The unit's own cart is always right behind it, so it doesn't count.
func _near_building(point: Vector3) -> bool:
	Map.current.interactable_grid.query_circle(Vector2(point.x, point.z), Interactable.AREA_BOUND + BUILDING_GUARD, _found)
	for building: Interactable in _found:
		if building != unit.pulling and building.area_distance(point) <= BUILDING_GUARD: return true
	return false

# Jumps count from `ticks_ago`: a leg a Dormant unit has been walking that long. The leg isn't jumped whole.
func start_jumping(ticks_ago := 0) -> void:
	_jump_tick = Scheduler.tick - ticks_ago
	_arrival_index = -1
	jumped = -INF

# A Dormant unit moves as far along its path as it would have walked since the last jump.
func jump() -> void:
	var distance := (Scheduler.tick - _jump_tick) * unit.current_speed / Engine.physics_ticks_per_second
	_jump_tick = Scheduler.tick
	if distance <= 0.0: return
	if _arrival_index < 0 or _outdated(): _find_arrival()
	var pos := unit.global_position
	var lift := Vector3.UP * unit.height * 0.5
	var budget := distance
	while true:
		var point := _arrival_point if _index >= _arrival_index else _path[_index] + lift
		var step := Vector2(point.x - pos.x, point.z - pos.z).length()
		if step > distance:
			unit.global_position = pos.lerp(point, distance / step)
			jumped += budget
			return
		distance -= step
		pos = point
		if _index >= _arrival_index: break
		_index += 1
	unit.global_position = pos
	jumped += budget - distance
	if (_outdated() or _needs_path and is_instance_valid(_reach)) and not _reach.in_reach(pos, unit.reach): chase(_reach, true)
	else: _arrive()

# Seconds until a Dormant unit arrives, capped at `limit`, so its next jump lands on arrival.
func time_to_arrival(limit: float) -> float:
	if _arrival_index < 0: _find_arrival()
	var pos := unit.global_position
	var lift := Vector3.UP * unit.height * 0.5
	var distance := 0.0
	for i in range(_index, _arrival_index):
		var point := _path[i] + lift
		distance += Vector2(point.x - pos.x, point.z - pos.z).length()
		pos = point
	distance += Vector2(_arrival_point.x - pos.x, _arrival_point.z - pos.z).length()
	return minf(distance / unit.current_speed, limit)

# Where the unit arrives: where its reach would first touch the leg's target, or the end of the path. Found once per
# path: walking or jumping, the unit follows the points before _arrival_index, then goes to _arrival_point.
func _find_arrival() -> void:
	var pos := unit.global_position
	var lift := Vector3.UP * unit.height * 0.5
	_arrival_index = maxi(_path.size() - 1, _index)
	_arrival_point = _path[_path.size() - 1] + lift if not _path.is_empty() else pos
	_arrival_touches = false
	for i in range(_index, _path.size()):
		var point := _path[i] + lift
		var reach := _reach.reach_along(pos, point, unit.reach - ARRIVAL_DEPTH) if is_instance_valid(_reach) else -1.0
		if reach >= 0.0:
			_arrival_index = i
			_arrival_point = pos.lerp(point, reach)
			_arrival_touches = true
			return
		pos = point

func _arrive() -> void:
	_index = _path.size()
	_finish_leg()

func is_active() -> bool:
	return is_instance_valid(unit) and unit.pathing and unit.is_inside_tree()

func take_route(route_key: String, route: RouteCache.Route) -> void:
	if _waiting_for == route_key: _waiting_for = ""
	if not is_active() or not _needs_path or _route != route_key: return
	if not _join(route): _request_path()

# Until its path query has run, the unit walks straight at the target.
func _start_leg(pos: Vector3, route := "", reach: Interactable = null) -> void:
	if unit.pathing and _needs_path: straight_legs += 1
	legs += 1
	target = pos
	_path = PackedVector3Array([pos])
	_index = 0
	_arrival_index = -1
	_clear_index = -1
	_query = null
	_route = route
	_reach = reach
	_progress_index = -1
	_stuck_tries = 0
	gave_up = false
	_jump_tick = Scheduler.tick
	jumped = 0.0 if unit.detail == Unit.Detail.DORMANT else -INF
	unit.pathing = true
	_request_path(true)
	unit.wake()

func _request_path(leg_start := false) -> void:
	_needs_path = true
	if not _route.is_empty():
		if _waiting_for == _route: return
		if _use_route(leg_start): return
		_route = ""
	if _query: return
	queries += 1
	_query = PathQuery.request(unit.global_position, target, _take_path)

# Joins a shared route near the unit, or waits for one being queried. Only a unit at the start of its leg may start a query.
func _use_route(leg_start: bool) -> bool:
	for route: RouteCache.Route in RouteCache.get_routes(_route):
		if _join(route): return true
	if not RouteCache.is_querying(_route) and (not leg_start or RouteCache.is_full(_route)): return false
	_waiting_for = _route
	RouteCache.request(_route, unit.global_position, target, self)
	return true

# Continues from the route's segment closest to the unit, if that is within JOIN_DISTANCE. RouteCache's routes are up
# to date with the map.
func _join(shared: RouteCache.Route) -> bool:
	if not shared: return false
	var route := shared.path
	var pos := Vector2(unit.global_position.x, unit.global_position.z)
	var best := JOIN_DISTANCE * JOIN_DISTANCE
	var index := -1
	for i in route.size() - 1:
		var a := Vector2(route[i].x, route[i].z)
		var closest := Geometry2D.get_closest_point_to_segment(pos, a, Vector2(route[i + 1].x, route[i + 1].z))
		var distance := pos.distance_squared_to(closest)
		if distance < best:
			best = distance
			index = i if closest == a else i + 1
	if index < 0: return false
	_path = route
	_index = index
	_arrival_index = -1
	_clear_index = -1
	_needs_path = false
	_progress_index = -1
	_tiles = shared.tiles
	_change = Map.current.nav_grid.changes
	return true

# A query from an earlier leg was dropped when this one started. One requested before a re-bake under its path reached
# the map makes the next think re-path.
func _take_path(query: PathQuery) -> void:
	if query != _query: return
	_query = null
	if not _needs_path or not _route.is_empty() or not is_active(): return # A shared route's leg gets its path from RouteCache.
	if query.path.is_empty(): return # Map not synced yet: keep walking straight, the next think asks again.
	_path = query.path
	_index = 0
	_arrival_index = -1
	_clear_index = -1
	_needs_path = false
	_progress_index = -1
	_tiles = Map.current.nav_grid.tiles_under(_path)
	_change = query.change

func _finish_leg() -> void:
	if _queue.is_empty(): end_pathing()
	else: _start_leg(_queue.pop_front())
