class_name Caste extends Resource
# A caste as data: the jobs its orcs may be handed.

@export var title := ""
@export var jobs: Array[Script] = []

func allows(job: Job) -> bool:
	return jobs.has(job.get_script())
