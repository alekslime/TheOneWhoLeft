class_name Lodger
extends Node3D
# THE LODGER. The Wheel blinked once, and two of them got out. It has no eyes, so nothing ever looked
# back at it, and it only walks while an eye is shut. His will do.
#
# It comes after you the way you came, step for step (_trail), but only while your eyes are closed, and
# faster the longer you keep them so. Open them and it stands where it got to: black, still, and in the
# afterimage plain to see. It cannot be shot. It does not walk into a light you stand in (safe_light.gd).
# If it reaches you your eyes come open by themselves.
#
# Asleep until the player walks into `wakes`; gone for good once they walk into `ends`.

signal caught(times: int)

const Body := preload("res://scripts/story/lodger_body.gd")
const SLOW := 4.5                    # m/s, as they close
const FAST := 11.0                   # after three seconds
const REACH := 1.25
const BEHIND := 16.0                 # never further than this, along the way you came
const HURT := 38.0
const CRUMB := 0.5

@export var wakes: Area3D
@export var ends: Area3D
@export var lines: PackedStringArray = ["It moved."]
@export var caught_lines: PackedStringArray = ["It has no face. It put it very close to yours.", "It only walks while your eyes are shut. So be quick.", "Stand in a light."]
@export var end_lines: PackedStringArray = []

var awake := false
var gone := false
var times := 0
var _trail := PackedVector3Array()
var _player: CharacterBody3D
var _level: StoryLevel
var _mesh: MeshInstance3D
var _after: MeshInstance3D
var _mat: ShaderMaterial
var _pose := "stand"
var _breath: AudioStreamPlayer3D
var _step_snd: AudioStreamPlayer3D
var _shriek: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _walked := 0.0
var _holding := 0.0                  # its face in yours, seconds left
var _glow: OmniLight3D


func _ready() -> void:
	_level = StoryLevel.of(self)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.012, 0.011, 0.012)
	black.roughness = 0.55
	_mesh = _figure(black)
	_mat = AfterImage.material(Color(1.0, 0.36, 0.24))
	_after = _figure(_mat)
	_after.layers = AfterImage.BIT
	_breath = _voice("lodger_breath", 2.6, -4.0, true)
	_breath.max_distance = 15.0
	_step_snd = _voice("lodger_step", 7.0, 0.0, false)
	_shriek = AudioStreamPlayer.new()
	_shriek.stream = load("res://assets/sounds/made/lodger_catch.ogg")
	add_child(_shriek)
	_pulse = AudioStreamPlayer.new()
	_pulse.stream = load("res://assets/sounds/made/lodger_near.ogg")
	add_child(_pulse)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.85, 0.9, 1.0)
	_glow.omni_range = 3.0
	_glow.light_energy = 0.0
	add_child(_glow)
	if wakes:
		wakes.body_entered.connect(func(b): if b.is_in_group("player"): wake())
	if ends:
		ends.body_entered.connect(func(b): if b.is_in_group("player") and awake: leave())
	_player = get_tree().get_first_node_in_group("player")


func _figure(m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Body.make("stand")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _voice(file: String, size: float, db: float, loop: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s: AudioStreamOggVorbis = load("res://assets/sounds/made/%s.ogg" % file).duplicate()
	s.loop = loop
	p.stream = s
	p.unit_size = size
	p.volume_db = db
	p.position.y = 1.8
	add_child(p)
	return p


func wake() -> void:
	if awake or gone:
		return
	awake = true
	_breath.play()
	_trail = PackedVector3Array([_feet()])
	if _level:
		_level.say(lines)


func leave() -> void:
	gone = true
	awake = false
	visible = false
	_breath.stop()
	if _level:
		_level.say(end_lines)


# Somewhere else in the level: no more steps to follow, it starts from `at`.
func put(at: Vector3) -> void:
	global_position = at
	_trail = PackedVector3Array([_feet()])
	reset_physics_interpolation()


func _feet() -> Vector3:
	return _player.global_position - _player.grav_frame.y * 0.9


func away() -> float:                 # how far it still has to walk
	var d := 0.0
	var at := global_position
	for c in _trail:
		d += at.distance_to(c)
		at = c
	return d + at.distance_to(_feet())


func _process(_delta: float) -> void:
	AfterImage.show_on(_after, _mat)


func _physics_process(delta: float) -> void:
	if _player == null or gone:
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	if _holding > 0.0:
		_hold(real)
		return
	if not awake or _player.is_dead:
		return
	_follow()
	if Blink.shut:
		_walk(real)
	elif away() > BEHIND and not AfterImage.there():
		_catch_up(away() - BEHIND)            # out of sight, it is never far


func _follow() -> void:
	var at := _feet()
	var last := _trail[-1] if not _trail.is_empty() else global_position
	if last.distance_to(at) > 6.0:                        # a door that was not a door
		put(at - (_player.global_basis * Vector3.FORWARD) * 9.0)
		_trail = PackedVector3Array([at])
	elif last.distance_to(at) > CRUMB and _player.is_on_floor():
		_trail.append(at)


# `far` metres along the way you came.
func _catch_up(far: float) -> float:
	while far > 0.0 and not _trail.is_empty():
		var to := _trail[0] - global_position
		if to.length() > far:
			global_position += to.normalized() * far
			return 0.0
		far -= to.length()
		global_position = _trail[0]
		_trail.remove_at(0)
	return far


func _walk(real: float) -> void:
	if _in_a_light():
		_turn()
		return
	var speed := lerpf(SLOW, FAST, clampf((Blink.shut_for - 0.3) / 2.6, 0.0, 1.0))
	var step := speed * real
	if global_position.distance_to(_feet()) < 3.0 and absf(global_position.y - _feet().y) < 1.0:
		_trail.clear()                                      # straight at you
		global_position = global_position.move_toward(_feet(), step)
	else:
		var left := _catch_up(step)
		if left > 0.0:
			global_position = global_position.move_toward(_feet(), left)
	_walked += step
	if _walked > 1.05:
		_walked = 0.0
		_step_snd.pitch_scale = randf_range(0.86, 1.06)
		_step_snd.play()
	var d := away()
	if d < 7.0 and not _pulse.playing:
		_pulse.volume_db = lerpf(0.0, -14.0, d / 7.0)
		_pulse.play()
	_turn()
	_take_pose("reach" if d < 4.5 else ("walk" if d < 11.0 else "stand"))
	if global_position.distance_to(_feet()) < REACH:
		_catch()


# Standing at the edge of the light you are in, and no further.
func _in_a_light() -> bool:
	for l in get_tree().get_nodes_in_group(&"safe_light"):
		if l.holds(_player.global_position) and global_position.distance_to(l.global_position) < l.radius + 0.9:
			_take_pose("stand")
			return true
	return false


func _turn() -> void:
	var to := _feet() - global_position
	if Vector2(to.x, to.z).length() > 0.1:
		rotation.y = atan2(to.x, to.z)


func _take_pose(p: String) -> void:
	if p == _pose:
		return
	_pose = p
	_mesh.mesh = Body.make(p)
	_after.mesh = _mesh.mesh


func _catch() -> void:
	times += 1
	_holding = 0.55
	Blink.after = 0.0
	_player.blink.open_eyes()
	Blink.after = 0.0
	_shriek.play()
	_glow.light_energy = 2.6
	SpaceFX.jolt(self, 1.0)
	_player.shake(0.32)
	_player.velocity = Vector3.ZERO
	_player.take_damage(HURT, Vector3.INF, true)
	_take_pose("reach")
	_hold(0.0)
	if _level and times <= caught_lines.size() and not _player.is_dead:
		_level.say([caught_lines[times - 1]])
	caught.emit(times)


func _hold(real: float) -> void:
	var cam: Camera3D = _player.camera
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.01 else Vector3.FORWARD
	# The head of this pose is 1.85 up and half a metre out in front.
	global_position = cam.global_position + ahead * 0.98 - Vector3.UP * 1.86 + Vector3(randf(), randf(), randf()) * 0.02
	rotation.y = atan2(-ahead.x, -ahead.z)
	_glow.position = Vector3(0.25, 2.1, 0.95)
	_holding -= real
	if _holding <= 0.0:
		_glow.light_energy = 0.0
		_after_catch(ahead)


# Back down the way you came, out of sight.
func _after_catch(ahead: Vector3) -> void:
	_take_pose("stand")
	var back := _feet() - ahead * BEHIND
	put(back)


func checkpoint_state() -> Variant:
	return [awake, gone, times]


func restore_checkpoint(was: Variant) -> void:
	gone = was[1]
	times = was[2]
	visible = not gone
	if was[0]:
		(func():
			awake = true
			_breath.play()
			put(_feet() + _player.global_basis.z * BEHIND)).call_deferred()
