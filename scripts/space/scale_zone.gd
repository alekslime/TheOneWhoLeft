class_name ScaleZone
extends Area3D
# Enemies inside it are as big as where they stand says: `small` at its -X side, `big` at its +X
# side, in between on the way. They grow and shrink as they cross, body and hit shape together
# (feet stay on the floor), and go back to their own size once they leave. Give it a BoxShape3D.
#
# Made for the Ames room (ames_room.gd): there the deep corner already makes them look half their
# size, and this makes them really smaller as well.

@export var small := 0.55
@export var big := 1.6
## How fast they change, per second (so a teleport does not pop).
@export var rate := 2.5

var _inside: Array[Node3D] = []
var _sizes := {}                      # enemy -> [size now, capsule height, radius, feet, model scale]


func _ready() -> void:
	monitorable = false
	body_entered.connect(func(b): if b.is_in_group("enemies") and b is CharacterBody3D and b not in _inside: _inside.append(b))
	body_exited.connect(func(b): _inside.erase(b))


func _physics_process(delta: float) -> void:
	var half := ((get_child(0) as CollisionShape3D).shape as BoxShape3D).size.x * 0.5
	for e: Node3D in _sizes.keys():
		if not is_instance_valid(e):
			_sizes.erase(e)
			continue
		var goal := 1.0
		if e in _inside:
			var x := clampf(to_local(e.global_position).x / half, -1.0, 1.0)
			goal = lerpf(small, big, x * 0.5 + 0.5)
		_resize(e, move_toward(_sizes[e][0], goal, rate * delta))
		if goal == 1.0 and _sizes.has(e) and _sizes[e][0] == 1.0:
			_sizes.erase(e)                # back to its own size: let it go
	for e in _inside:
		if is_instance_valid(e) and not _sizes.has(e):
			_remember(e)


func _remember(e: Node3D) -> void:
	var node := e.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var model := e.get_node_or_null("Model") as Node3D
	if node == null or not node.shape is CapsuleShape3D or model == null:
		return
	node.shape = node.shape.duplicate()      # shared by every enemy of that scene
	var c := node.shape as CapsuleShape3D
	_sizes[e] = [1.0, c.height, c.radius, node.position.y - c.height * 0.5, model.scale]


func _resize(e: Node3D, k: float) -> void:
	var s: Array = _sizes[e]
	if s[0] == k:
		return
	s[0] = k
	var node := e.get_node("CollisionShape3D") as CollisionShape3D
	var c := node.shape as CapsuleShape3D
	c.height = s[1] * k
	c.radius = s[2] * k
	node.position.y = s[3] + c.height * 0.5
	(e.get_node("Model") as Node3D).scale = s[4] * k
