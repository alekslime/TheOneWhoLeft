@tool
class_name KitBall
extends StaticBody3D
# A ball you can stand on, any surface the blocks have. With a GravityZone in SPHERE mode around
# it, it is a small world of its own. Mesh and collision are made at load, like KitBlock's.

@export var radius := 4.0:
	set(v):
		radius = v
		_refresh()
@export var surface := "flesh":
	set(v):
		surface = v
		_refresh()
@export_range(0.0, 2.0) var flesh := 1.0:
	set(v):
		flesh = v
		_refresh()

const Materials := preload("res://scripts/kit/kit_materials.gd")

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = SphereMesh.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, INTERNAL_MODE_FRONT)
	_shape = CollisionShape3D.new()
	_shape.shape = SphereShape3D.new()
	add_child(_shape, false, INTERNAL_MODE_FRONT)
	_refresh()


func _refresh() -> void:
	if _mesh == null:
		return
	var m := _mesh.mesh as SphereMesh
	m.radius = radius
	m.height = radius * 2.0
	# Lit per vertex: enough rings that a lamp beside it shows.
	m.radial_segments = clampi(int(radius * 8.0), 16, 64)
	m.rings = clampi(int(radius * 4.0), 8, 32)
	_mesh.material_override = Materials.surface(surface, flesh, 0.5)
	_mesh.set_instance_shader_parameter("ground_y", global_position.y - radius)
	_mesh.set_instance_shader_parameter("top_height", maxf(radius * 2.0, 3.0))
	(_shape.shape as SphereShape3D).radius = radius
