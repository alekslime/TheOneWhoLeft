@tool
class_name KitStairs
extends StaticBody3D
# A flight of stairs. Origin at the middle of the foot; it climbs toward -Z. You walk on a smooth
# ramp under the steps you see.

const Materials := preload("res://scripts/kit/kit_materials.gd")

@export var run := 6.0:
	set(v):
		run = v
		_refresh()
@export var rise := 3.0:
	set(v):
		rise = v
		_refresh()
@export var width := 3.0:
	set(v):
		width = v
		_refresh()
@export var surface := "dark_brick":
	set(v):
		surface = v
		_refresh()

var _steps: MultiMeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_steps = MultiMeshInstance3D.new()
	_steps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_steps, false, INTERNAL_MODE_FRONT)
	_shape = CollisionShape3D.new()
	_shape.shape = BoxShape3D.new()
	add_child(_shape, false, INTERNAL_MODE_FRONT)
	_refresh()


func _refresh() -> void:
	if _steps == null or run <= 0.0 or rise <= 0.0:
		return
	var n := maxi(roundi(rise / 0.2), 1)
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.5, run / n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, rise * (i + 1) / n - 0.25 - 0.1, -run * (i + 0.5) / n)))
	_steps.multimesh = mm
	_steps.material_override = Materials.surface(surface)
	_steps.set_instance_shader_parameter("ground_y", global_position.y - 3.0)
	var slope := Vector3(0, rise, -run)
	var b := Basis(Vector3.RIGHT, atan2(rise, run))
	(_shape.shape as BoxShape3D).size = Vector3(width, 0.4, slope.length())
	_shape.transform = Transform3D(b, slope * 0.5 - b.y * 0.2)
