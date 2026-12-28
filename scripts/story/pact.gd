class_name Pact
extends Node3D
# The kitchen table, and the Lodger on the other side of it. All chapter long you learned to be quick
# with your eyes. Here you have to do the other thing: shut them and keep them shut until they open by
# themselves, `times` times over, while it gets up, comes round the table and bends down to your ear.
# It does not want you. Origin on the floor under the table; it sits at -Z, your chair is at +Z.

signal agreed

const LodgerBody := preload("res://scripts/story/lodger_body.gd")

@export var times := 3
@export var near := 3.4               # you have to be this close to the table
@export var lines: PackedStringArray = []
@export var hold_lines: PackedStringArray = []
@export var flinch_lines: PackedStringArray = []
@export var last_lines: PackedStringArray = []
@export var opens: Array[KitDoor] = []

const PLACES := [["sit", Vector3(0, 0, -1.25), 0.0], ["stand", Vector3(0, 0, -1.7), 0.0], ["lean", Vector3(-1.35, 0, -0.2), 0.0], ["lean", Vector3.INF, 0.0]]

var held := 0
var done := false
var _was := false
var _longest := 0.0
var _greeted := false
var _flinched := 0
var _mesh: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _snd: AudioStreamPlayer3D
var _breath: AudioStreamPlayer3D


func _ready() -> void:
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.012, 0.011, 0.012)
	black.roughness = 0.5
	_mat = AfterImage.material(Color(1.0, 0.36, 0.24))
	_mesh = _figure(black)
	_ghost = _figure(_mat)
	_ghost.layers = AfterImage.BIT
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = load("res://assets/sounds/made/lodger_step.ogg")
	_snd.unit_size = 8.0
	add_child(_snd)
	_breath = AudioStreamPlayer3D.new()
	var s: AudioStreamOggVorbis = load("res://assets/sounds/made/lodger_breath.ogg").duplicate()
	s.loop = true
	_breath.stream = s
	_breath.unit_size = 3.0
	_breath.max_distance = 12.0
	add_child(_breath)
	_breath.play()
	_stand(0)


func _figure(m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _stand(i: int) -> void:
	var p: Array = PLACES[mini(i, PLACES.size() - 1)]
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var at: Vector3 = p[1]
	if at == Vector3.INF and player:         # at your shoulder, mouth to your ear, if it had one
		at = to_local(player.global_position + player.global_basis * Vector3(0.75, 0, 0.35))
		at.y = 0.0
	var face := (to_local(player.global_position) if player else Vector3(0, 0, 2)) - at
	for m in [_mesh, _ghost]:
		m.mesh = LodgerBody.make(p[0])
		m.position = at
		m.rotation.y = atan2(face.x, face.z) if i > 0 else 0.0
	_breath.position = at + Vector3.UP * 1.5


func _physics_process(_delta: float) -> void:
	AfterImage.show_on(_ghost, _mat)
	if done:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	var level := StoryLevel.of(self)
	var here := to_local(player.global_position).length() < near
	if here and not _greeted:
		_greeted = true
		if level:
			level.say(lines)
	if Blink.shut and here:
		if not _was:
			_longest = 0.0
		if int(Blink.shut_for / 0.62) != int(_longest / 0.62):
			_snd.position = _mesh.position.lerp(to_local(player.global_position), 0.3 * held)
			_snd.pitch_scale = randf_range(0.9, 1.05)
			_snd.play()
		_longest = Blink.shut_for
	elif _was:
		if _longest >= Blink.MAX_SHUT - 0.15:
			_held(level)
		elif here:
			if level and _flinched < flinch_lines.size():
				level.say([flinch_lines[_flinched]])
			_flinched += 1
	_was = Blink.shut and here


func _held(level: StoryLevel) -> void:
	held += 1
	_stand(held)
	SpaceFX.jolt(self, 0.25)
	if held < times:
		if level and held - 1 < hold_lines.size():
			level.say([hold_lines[held - 1]])
		return
	done = true
	if level:
		level.say(last_lines)
	agreed.emit()
	await get_tree().create_timer(4.0, false).timeout
	_breath.stop()
	_mesh.visible = false
	for d in opens:
		d.open()
	if level:
		level.save_checkpoint()


func checkpoint_state() -> Variant:
	return done


func restore_checkpoint(was: Variant) -> void:
	if was:
		done = true
		_mesh.visible = false
		_ghost.visible = false
		_breath.stop()
		for d in opens:
			d.open()
