extends Ward
# One of a crowd of the same person (encounter.gd, "twins"). Only one of them is there: the one that
# leaves an afterimage. Hit another and it was never the right one, they have changed places. When the
# real one dies, so do the rest. The false ones hit softer.

const COUNT := 5

var pack: Array = []                 # all of them, shared
var real := false
var _enemy: Node3D
var _meshes: Array = []
var _mat: ShaderMaterial
var _laugh: AudioStreamPlayer3D
var _gone := false
var _still := 0.0


func _ready() -> void:
	_enemy = get_parent()
	_meshes = _enemy.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	_mat = AfterImage.material(Color(0.7, 1.0, 0.75))
	if not real:
		_enemy.set("attack_damage", _enemy.get("attack_damage") * 0.4)
		_enemy.set("gives_rage", false)
	_laugh = AudioStreamPlayer3D.new()
	_laugh.stream = load("res://assets/sounds/made/twin.ogg")
	_laugh.unit_size = 9.0
	add_child(_laugh)


func turned_aside() -> bool:
	if real:
		return false
	if _still <= 0.0:                    # the other pellets of the same blast do not count
		_still = 0.25
		_laugh.pitch_scale = randf_range(0.9, 1.15)
		_laugh.play()
		_change_places()
	return true


func _change_places() -> void:
	var others := pack.filter(func(t): return is_instance_valid(t) and t != self and not t._gone)
	if others.is_empty():
		return
	var with = others.pick_random()
	var here := _enemy.global_position
	_enemy.global_position = with._enemy.global_position
	with._enemy.global_position = here
	_enemy.reset_physics_interpolation()
	with._enemy.reset_physics_interpolation()


func _process(delta: float) -> void:
	_still -= delta
	if _gone:
		return
	var one = _the_real_one()
	if not real and (one == null or one._enemy.get("is_dead") == true):
		_vanish()
		return
	if not real:
		return
	_mat.set_shader_parameter("left", 1.0 if Blink.shut else Blink.after)
	var on: bool = (Blink.shut or Blink.after > 0.0) and not _enemy.get("is_dead")
	for m: MeshInstance3D in _meshes:
		if m.has_meta("hf_overlay"):
			continue
		if on and m.material_overlay != _mat:
			m.material_overlay = _mat
		elif not on and m.material_overlay == _mat:
			m.material_overlay = null


func _the_real_one() -> Object:
	for t in pack:
		if is_instance_valid(t) and t.real:
			return t
	return null


# Ash, where somebody was.
func _vanish() -> void:
	_gone = true
	var ash := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.07
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.2, 0.18, 0.17)
	bit.material = m
	ash.mesh = bit
	ash.amount = 40
	ash.one_shot = true
	ash.explosiveness = 0.95
	ash.lifetime = 1.4
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(0.25, 0.8, 0.2)
	ash.spread = 60.0
	ash.direction = Vector3.UP
	ash.gravity = Vector3(0, -1.5, 0)
	ash.initial_velocity_max = 1.6
	ash.scale_amount_min = 0.3
	_enemy.get_parent().add_child(ash)
	ash.global_position = _enemy.global_position
	ash.emitting = true
	ash.finished.connect(ash.queue_free)
	_enemy.queue_free()
