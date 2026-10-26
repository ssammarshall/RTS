class_name Stockpile extends RefCounted
# A building's own stock: several materials sharing one capacity. Its amounts count toward its faction's totals.

var allowed := 0
var capacity := 0
var total := 0
var changed: Callable
var faction: Faction:
	set(value):
		for material in _amounts.size():
			if faction: faction.add_stock(material, -_amounts[material])
			if value: value.add_stock(material, _amounts[material])
		faction = value

var _amounts := PackedInt64Array()

func _init() -> void:
	_amounts.resize(StrategicResource.Type.size())

func allows(material: StrategicResource.Type) -> bool:
	return (allowed & (1 << material)) != 0

func amount(material: StrategicResource.Type) -> int:
	return _amounts[material]

func space() -> int:
	return maxi(capacity - total, 0)

# Adds up to `count` of `material`; returns how much fit.
func add(material: StrategicResource.Type, count: int) -> int:
	var added := mini(count, space()) if allows(material) else 0
	if added > 0: _change(material, added)
	return added

# Takes up to `count` of `material`; returns how much there was.
func take(material: StrategicResource.Type, count: int) -> int:
	var taken := mini(count, _amounts[material])
	if taken > 0: _change(material, -taken)
	return taken

func _change(material: StrategicResource.Type, delta: int) -> void:
	_amounts[material] += delta
	total += delta
	if faction: faction.add_stock(material, delta)
	if changed.is_valid(): changed.call(material)
