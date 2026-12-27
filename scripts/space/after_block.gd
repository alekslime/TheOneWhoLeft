@tool
class_name AfterBlock
extends StaticBody3D
# A block that is only there in the afterimage: shut your eyes, open them, and for a few seconds you
# can stand on it. See after_image.gd. Shown whole in the editor.

@export var size := Vector3(2.2, 0.3, 2.2):
	set(v):
		size = v
		if _mesh:
			_fit()

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _mat: ShaderMaterial


func _ready() -> void:
	_mat = AfterImage.material()
	_mesh = MeshInstance3D.new()
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, INTERNAL_MODE_FRONT)
	_shape = CollisionShape3D.new()
	add_child(_shape, false, INTERNAL_MODE_FRONT)
	_fit()
	set_physics_process(not Engine.is_editor_hint())


func _fit() -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	var hull := BoxShape3D.new()
	hull.size = size
	_shape.shape = hull
	_mat.set_shader_parameter("box", size)


func _physics_process(_delta: float) -> void:
	_shape.disabled = not AfterImage.there()
	AfterImage.show_on(_mesh, _mat)
