extends Node
# Put on an enemy, it is one nobody has ever seen: two embers where its eyes are, and the rest of it
# only in the afterimage (after_image.gd). See enemy_variants.gd, "unseen".

var _enemy: Node3D
var _meshes: Array = []
var _mat: ShaderMaterial
var _eyes: Array = []


func _ready() -> void:
	_enemy = get_parent()
	_mat = AfterImage.material(Color(0.3, 0.75, 0.8))
	_meshes = _enemy.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.34, 0.08)
	glow.disable_fog = true
	for s in 2:
		var e := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.024
		ball.height = 0.048
		ball.radial_segments = 8
		ball.rings = 4
		e.mesh = ball
		e.material_override = glow
		e.top_level = true
		add_child(e)
		_eyes.append(e)


func _process(_delta: float) -> void:
	var dead: bool = _enemy.get("is_dead") == true
	for m: MeshInstance3D in _meshes:
		if dead:
			m.layers = 1 | AfterImage.BIT         # you get to see them once
			continue
		AfterImage.show_on(m, _mat)
		if Blink.after > 0.0 and m.material_overlay != _mat and not m.has_meta("hf_overlay"):
			m.material_overlay = _mat
	var head := CritSpot.head_of(_enemy)
	var model: Node3D = _enemy.get_node("Model")
	var ahead := model.global_basis.z.normalized()
	for i in 2:
		_eyes[i].visible = not dead and head != Vector3.INF
		_eyes[i].global_position = head + Vector3.DOWN * 0.1 + ahead * 0.17 + model.global_basis.x.normalized() * (0.045 if i else -0.045)
