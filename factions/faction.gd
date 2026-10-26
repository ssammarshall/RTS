class_name Faction extends Resource
# A faction or subfaction as data. Which faction a unit belongs to is on the unit (Unit.faction), so it can change.

@export var title := ""
@export var parent: Faction # Set for a subfaction.
@export var color := Color.WHITE
@export var roster: Array[UnitType] = []

var stock := PackedInt64Array()
var population: Dictionary[Caste, int] = {}
var workforce := Workforce.new()
var logistics := Logistics.new()

func _init() -> void:
	stock.resize(StrategicResource.Type.size())

func add_stock(material: int, delta: int) -> void:
	stock[material] += delta

func add_population(caste: Caste, delta: int) -> void:
	var count: int = population.get(caste, 0) + delta
	if count == 0: population.erase(caste)
	else: population[caste] = count
