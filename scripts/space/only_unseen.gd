class_name OnlyUnseen
extends Node3D
# Each of its children is there only while the player is not looking at it: in sight it vanishes,
# and so does whatever you were standing on with it. Look away and it is back. Steps you can only
# climb backwards; a bridge that holds as long as you keep your eyes on the far side.
#
# "Looking" is the player's own camera, tested against the box round each child's meshes.

## Seconds out of sight before a child comes back (so a glance does not make it flicker).
@export var return_after := 0.25

var _boxes := {}                     # child -> AABB in this node's space
var _away := {}                      # child -> seconds out of sight


func _ready() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var inv := global_transform.affine_inverse()
	for c in get_children():
		if not c is Node3D:
			continue
		var box := AABB()
		var first := true
		# Meshes only: a light's reach is not where it is.
		for v: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false) + ([c] if c is GeometryInstance3D else []):
			var b := inv * v.global_transform * v.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if c is KitBlock:                # its mesh is internal: use its size
			var k := c as KitBlock
			box = inv * k.global_transform * AABB(-k.size * 0.5, k.size)
			first = false
		if not first:
			_boxes[c] = box
			_away[c] = 0.0


func _physics_process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for c: Node3D in _boxes:
		if not is_instance_valid(c):
			continue
		if not Blink.shut and _in_sight(cam, _boxes[c]):
			_away[c] = 0.0
			if c.visible:
				_show(c, false)
		else:
			_away[c] += delta
			if not c.visible and _away[c] >= return_after:
				_show(c, true)


func _in_sight(cam: Camera3D, box: AABB) -> bool:
	var xf := global_transform
	for k in 8:
		if cam.is_position_in_frustum(xf * box.get_endpoint(k)):
			return true
	return cam.is_position_in_frustum(xf * box.get_center())


func _show(c: Node3D, on: bool) -> void:
	c.visible = on
	c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
