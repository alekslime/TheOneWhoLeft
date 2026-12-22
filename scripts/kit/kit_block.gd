@tool
class_name KitBlock
extends StaticBody3D
# A box of wall, floor or furniture. Place it, size it and pick its surface in the inspector; the
# mesh and the collision are made from that, so the scene file stays small.

@export var size := Vector3(4, 3, 0.5):
	set(v):
		size = v
		_refresh()
@export_enum("brick", "concrete", "dark_brick", "ceiling", "plaster", "marble", "rust", "plate", "floor", "slabs",
		"wood", "tiles", "flesh", "steel", "bone", "cloth", "carpet", "gold", "paper", "black", "fire", "hellfire",
		"bulb", "light", "giant_paper", "giant_wood") var surface := "brick":
	set(v):
		surface = v
		_refresh()
## Walls: how much flesh grows over it. Floors: how hard the cracks glow.
@export_range(0.0, 2.0) var flesh := 0.0:
	set(v):
		flesh = v
		_refresh()
@export_range(0.0, 1.0) var blood := 0.0:
	set(v):
		blood = v
		_refresh()
## For a piece of a wall that starts above the floor: how far down the floor is, and how high the
## whole wall, so the pattern carries on from the pieces beside it. 0 = this block is the wall.
@export var above_floor := 0.0:
	set(v):
		above_floor = v
		_refresh()
@export var wall_height := 0.0:
	set(v):
		wall_height = v
		_refresh()
@export var solid := true:
	set(v):
		solid = v
		_refresh()

const Materials := preload("res://scripts/kit/kit_materials.gd")

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = BoxMesh.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, INTERNAL_MODE_FRONT)
	_shape = CollisionShape3D.new()
	_shape.shape = BoxShape3D.new()
	add_child(_shape, false, INTERNAL_MODE_FRONT)
	_refresh()


func _refresh() -> void:
	if _mesh == null:
		return
	var box := _mesh.mesh as BoxMesh
	box.size = size
	# Light is worked out per vertex in this project: without some along the way, a lamp in the
	# middle of a long wall would not show.
	box.subdivide_width = clampi(int(size.x / 1.2), 0, 24)
	box.subdivide_height = clampi(int(size.y / 1.2), 0, 24)
	box.subdivide_depth = clampi(int(size.z / 1.2), 0, 24)
	_mesh.material_override = Materials.surface(surface, flesh, blood)
	_mesh.set_instance_shader_parameter("ground_y", global_position.y - size.y * 0.5 - above_floor)
	_mesh.set_instance_shader_parameter("top_height", maxf(wall_height if wall_height > 0.0 else size.y, 3.0))
	if Materials.CONTACT_SHADING:
		_mesh.set_instance_shader_parameter("kit_half", size * 0.5)
		_mesh.set_instance_shader_parameter("kit_wall", Vector2(above_floor, wall_height if wall_height > 0.0 else size.y))
	(_shape.shape as BoxShape3D).size = size
	_shape.disabled = not solid
