class_name EnemyModel
extends Node3D

# A Mixamo character plus its animation library. Reusable for the other enemies.

@export var animations: AnimationLibrary

var _anim: AnimationPlayer


func _ready() -> void:
	var found := find_children("*", "AnimationPlayer", true, false)
	if found.is_empty() or animations == null:
		push_warning("EnemyModel: missing AnimationPlayer or animation library")
		return
	_anim = found[0]
	_anim.add_animation_library("enemy", animations)
	play("idle")
	# Start each enemy at a different point so a group doesn't move in lockstep.
	if _anim.current_animation != "":
		_anim.seek(randf() * _anim.current_animation_length, true)


func play(anim_name: String, speed: float = 1.0, from: float = -1.0) -> void:
	if _anim == null:
		return
	var full := "enemy/" + anim_name
	_anim.speed_scale = speed
	if from >= 0.0:
		_anim.play(full, 0.1)
		_anim.seek(from, true)
	elif _anim.assigned_animation != full:
		_anim.play(full, 0.15)


# Mixamo characters look toward +Z.
func face(target: Vector3) -> void:
	var to := target - global_position
	if Vector2(to.x, to.z).length() > 0.01:
		global_rotation.y = atan2(to.x, to.z)
