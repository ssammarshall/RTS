class_name Job extends Resource

# Available Commands.
var schedule: Array[UnitCommand] = []
var current_command_index: int = 0
var workplace: Building

func work_at(unit: Unit, building: Building) -> void:
	if building == workplace: return
	if is_instance_valid(workplace): workplace.release_slot(unit, get_script())
	workplace = building
	if workplace: workplace.take_slot(unit, get_script())

func start_schedule(_unit: Unit) -> void:
	current_command_index = 0

func get_current_command() -> UnitCommand:
	return schedule[current_command_index]

# `previous` is the command that just ended.
func next_command(_previous: UnitCommand = null) -> UnitCommand:
	current_command_index += 1
	if current_command_index >= schedule.size(): current_command_index = 0
	
	return schedule[current_command_index]

# Where a load goes back to when no storage has room for it, once the job ends.
func home() -> Building:
	return workplace if is_instance_valid(workplace) else null

func copy() -> Job:
	var job := Job.new()
	return job

func think(_unit: Unit, _delta: float) -> void:
	pass

func teardown(_unit: Unit) -> void:
	pass
