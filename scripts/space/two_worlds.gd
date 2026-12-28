@tool
class_name TwoWorlds
extends Node3D
# Its children are there with your eyes open, or only in the afterimage, and are solid only while they
# are there. A wall that is gone for the seconds after a blink; the rest of a house nobody showed you.
# Something you stand in the way of waits until you have moved.

@export_enum("only while you look", "only in the afterimage") var there := 0
## Where nobody may stand when it comes back, in this node's space. Empty: it does not ask.
@export var keep_clear := AABB()
@export var sound := true

var on := true
var _bodies: Array = []              # [body, its layer]
var _snd: AudioStreamPlayer3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for b: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
		_bodies.append([b, b.collision_layer])
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = load("res://assets/sounds/made/two_worlds.ogg")
	_snd.unit_size = 7.0
	add_child(_snd)
	_set_on(there == 0)
	set_process(true)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var want := AfterImage.there() == (there == 1)
	if want == on:
		return
	if want and _in_the_way():
		return
	_set_on(want)
	if sound and not Blink.shut:
		_snd.pitch_scale = 0.8 if want == (there == 0) else 1.1
		_snd.play()


func _in_the_way() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and keep_clear.size != Vector3.ZERO and keep_clear.grow(0.45).has_point(to_local(p.global_position))


func _set_on(v: bool) -> void:
	on = v
	visible = v
	for b in _bodies:
		if is_instance_valid(b[0]):
			b[0].collision_layer = b[1] if v else 0
