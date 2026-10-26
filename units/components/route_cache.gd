class_name RouteCache extends RefCounted
# Legs many units repeat (a gatherer's pile to mine and back) share their paths per (from node, to node, work spot).
# A unit starting the leg at the from node queries it, units starting it meanwhile wait for that query.
# A route is dropped once the navigation map merges a re-bake of a tile under it: a key's routes are checked when the
# key is read, so a re-bake costs nothing until then. A building's routes go when it leaves the map.

const MAX_ROUTES := 4 # Per key: units spread around a building, and a route only serves units near it.

static var _routes := {} # key -> Array of Route, each queried from a different spot at the from node
static var _checked := {} # key -> NavGrid change its routes were last checked at
static var _keys_of := {} # building instance id -> its keys, as a set
static var _waiting := {} # key -> Array of PathFinders waiting for the key's query
static var _grid_id := 0

class Route:
	var path: PackedVector3Array
	var tiles: Rect2i

	func _init(route_path: PackedVector3Array, route_tiles: Rect2i) -> void:
		path = route_path
		tiles = route_tiles

static func key(from: Node3D, to: Node3D, spot := -1) -> String:
	return "%d>%d#%d" % [from.get_instance_id(), to.get_instance_id(), spot]

# Every route returned is up to date with the navigation map.
static func get_routes(route_key: String) -> Array:
	_sync()
	var routes: Array = _routes.get(route_key, [])
	if routes.is_empty(): return routes
	var grid := Map.current.nav_grid
	var since: int = _checked[route_key]
	if since == grid.changes: return routes
	routes = routes.filter(func(route: Route) -> bool: return not grid.changed_since(route.tiles, since))
	if routes.is_empty():
		_routes.erase(route_key)
		_checked.erase(route_key)
	else:
		_routes[route_key] = routes
		_checked[route_key] = grid.changes
	return routes

static func is_full(route_key: String) -> bool:
	return get_routes(route_key).size() >= MAX_ROUTES

static func is_querying(route_key: String) -> bool:
	return _waiting.has(route_key)

# `from` is only used by the request that starts the query: it has to be a unit standing at the from node.
static func request(route_key: String, from: Vector3, to: Vector3, finder: PathFinder) -> void:
	if _waiting.has(route_key):
		_waiting[route_key].append(finder)
		return
	_waiting[route_key] = [finder]
	PathFinder.queries += 1
	PathQuery.request(from, to, _take.bind(route_key))

# The routes of a building leaving the map.
static func forget(building: Node3D) -> void:
	for route_key: String in _keys_of.get(building.get_instance_id(), {}):
		_routes.erase(route_key)
		_checked.erase(route_key)
	_keys_of.erase(building.get_instance_id())

# A route queried before a re-bake under it reached the map isn't kept, and its units query their own paths.
static func _take(query: PathQuery, route_key: String) -> void:
	var finders: Array = _waiting[route_key]
	_waiting.erase(route_key)
	var route: Route = null
	if not query.path.is_empty():
		var grid := Map.current.nav_grid
		var tiles: Rect2i = grid.tiles_under(query.path)
		if not grid.changed_since(tiles, query.change):
			route = Route.new(query.path, tiles)
			var routes := get_routes(route_key)
			if routes.is_empty():
				routes = []
				_routes[route_key] = routes
				_index(route_key)
			if routes.size() < MAX_ROUTES: routes.append(route)
			_checked[route_key] = grid.changes
	for finder: PathFinder in finders: finder.take_route(route_key, route)

static func _index(route_key: String) -> void:
	var ids := route_key.get_slice("#", 0).split(">")
	for id in ids: _keys_of.get_or_add(int(id), {})[route_key] = true

static func _sync() -> void:
	var grid := Map.current.nav_grid
	if grid.get_instance_id() == _grid_id: return
	_routes.clear()
	_checked.clear()
	_keys_of.clear()
	_grid_id = grid.get_instance_id()
