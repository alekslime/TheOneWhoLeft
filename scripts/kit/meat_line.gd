class_name MeatLine
extends Node3D
# A conveyor overhead: every child rides along this node's -Z at `speed` while `running`, and
# comes round to the start again after `length` metres. Hang carcasses (KitProps) under it.
# A Breaker can switch it on.

@export var running := false:
	set(v):
		running = v
		set_physics_process(v)
@export var length := 40.0
@export var speed := 1.4


func _ready() -> void:
	set_physics_process(running)


func _physics_process(delta: float) -> void:
	for c in get_children():
		if c is Node3D:
			var z: float = (c as Node3D).position.z - speed * delta
			if z < -length * 0.5:
				z += length
			(c as Node3D).position.z = z


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return running


func restore_checkpoint(was: Variant) -> void:
	running = was
