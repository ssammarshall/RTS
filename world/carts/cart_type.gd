class_name CartType extends BuildingType
# A cart's data on top of its storage: who may pull it and how it slows them.

@export_group("Pulling")
@export var castes: Array[Caste] = []
@export var pull_speed := 0.6 # The puller's speed is multiplied by this.
@export var hitch := 2.8 # From the puller to the cart's centre.
