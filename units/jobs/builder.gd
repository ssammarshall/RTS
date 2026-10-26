class_name Builder extends Job
# Raises its site: stands at a work spot there, adding its share while the site has delivered materials to build with.

var site: Building

func start_schedule(unit: Unit) -> void:
	super.start_schedule(unit)
	if not is_instance_valid(site) or site.construction_complete:
		unit.set_job(null)
		return
	schedule.clear()
	schedule.append(BuildCommand.new(site))
	work_at(unit, site)
	unit.set_command(get_current_command())

# A builder whose job ends without a new one would otherwise stand building.
func teardown(unit: Unit) -> void:
	var command := unit.command as BuildCommand
	if command and command.target == site: command.stop(unit)

func copy() -> Builder:
	var builder := Builder.new()
	builder.site = site
	return builder
