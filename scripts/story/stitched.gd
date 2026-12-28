extends Ward
# Put on an enemy, it is one of the patients who sewed their own eyes shut so that the Wheel could not
# look out of them. Nothing done to them in plain sight is real to them: they can only be hurt while
# there is an afterimage. The thread over their eyes burns while they can. See enemy_variants.gd.

const DARK := Color(0.05, 0.035, 0.03)
const LIT := Color(0.5, 1.0, 0.92)

var _enemy: Node3D
var _meshes: Array = []
var _thread: MeshInstance3D
var _look: StandardMaterial3D
var _mat: ShaderMaterial
var _dull: AudioStreamPlayer3D
var _quiet := 0.0
static var _told := false


func _ready() -> void:
	_enemy = get_parent()
	_mat = AfterImage.material(Color(0.4, 0.95, 0.85))
	_meshes = _enemy.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	_look = StandardMaterial3D.new()
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.disable_fog = true
	_thread = MeshInstance3D.new()
	_thread.mesh = _stitches()
	_thread.material_override = _look
	_thread.top_level = true
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_thread)
	_dull = AudioStreamPlayer3D.new()
	_dull.stream = load("res://assets/sounds/made/stitched.ogg")
	_dull.unit_size = 9.0
	add_child(_dull)


# Two seams across the face, with the thread standing out of them.
static func _stitches() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar := BoxMesh.new()
	for side in [-1.0, 1.0]:
		bar.size = Vector3(0.075, 0.009, 0.012)
		st.append_from(bar, 0, Transform3D(Basis(), Vector3(side * 0.047, 0, 0)))
		for i in 4:
			bar.size = Vector3(0.007, 0.042, 0.016)
			st.append_from(bar, 0, Transform3D(Basis(Vector3.BACK, (i % 2 - 0.5) * 0.7), Vector3(side * (0.02 + i * 0.018), 0, 0.003)))
	return st.commit()


func open() -> bool:
	return Blink.shut or Blink.after > 0.0


func turned_aside() -> bool:
	if open():
		return false
	if _quiet <= 0.0:
		_quiet = 0.12
		_dull.pitch_scale = randf_range(0.85, 1.1)
		_dull.play()
	if not _told:
		_told = true
		var level := StoryLevel.of(_enemy)
		if level:
			level.say(["It does not feel that. Shut your eyes first."])
	return true


func _process(delta: float) -> void:
	_quiet -= delta
	var dead: bool = _enemy.get("is_dead") == true
	var on := open() and not dead
	_look.albedo_color = LIT if on else DARK
	_mat.set_shader_parameter("left", (1.0 if Blink.shut else Blink.after) * 0.8)
	for m: MeshInstance3D in _meshes:
		if m.has_meta("hf_overlay"):
			continue
		if on and m.material_overlay != _mat:
			m.material_overlay = _mat
		elif not on and m.material_overlay == _mat:
			m.material_overlay = null
	var head := CritSpot.head_of(_enemy)
	_thread.visible = head != Vector3.INF and not dead
	if _thread.visible:
		var model: Node3D = _enemy.get_node("Model")
		var ahead := model.global_basis.z.normalized()
		var b := Basis.looking_at(-ahead, Vector3.UP)
		_thread.global_transform = Transform3D(b * CritSpot.size_of(_enemy), head + Vector3.DOWN * 0.07 + ahead * 0.165)
