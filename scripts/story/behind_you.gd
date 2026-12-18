class_name BehindYou
extends Node3D
# The way out that is only ever behind you. Walking away from it goes on forever (a LoopTrigger).
# Once you have walked far enough, this node (a door and the wall around it) waits a few steps
# behind your back, and stays put as soon as you turn round.

signal found

@export var loop: LoopTrigger
@export var after_loops := 2
@export var distance := 7.0
@export var nearest_z := 0.0              # never further toward +Z than this

var _player: CharacterBody3D
var _found := false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")


func _physics_process(_delta: float) -> void:
	if _found or loop.count < after_loops:
		return
	var facing: Vector3 = -_player.camera.global_basis.z
	if facing.z < 0.15:
		global_position.z = minf(snappedf(_player.global_position.z + distance, 0.01), nearest_z)
	elif facing.z > 0.6:
		_found = true
		loop.enabled = false
		found.emit()
