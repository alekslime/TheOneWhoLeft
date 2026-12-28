class_name HeavenStory
extends Node
# The story's Heaven, played in the wave arena's city (heaven_arena.gd with `story` on).
# The plaza's fights run one after the other; when the last is won the giant gate opens behind
# you. Walking into the rotunda shuts it and wakes the wheel; each ring it loses calls in the
# next of `calls`. When it is blind the gates open again and everybody it kept is standing on
# the causeway, the kid in front: walking back to the doorway holds the door, and the game ends.
#
# It does not die of being shot (heaven_wheel.gd, `stares`): its last eye opens, and burns you while it
# sees you. Now the Lodger is let go. It walks to the wheel from behind your back, but only while your
# eyes are shut, and when it is there and you shut them once more, the Wheel blinks.
#
# What Heaven does to your eyes: the impossible triangle over the plaza (impossible_triangle.gd),
# the kid standing in the water where nobody stands, and the causeway that does not end (a pair of
# portals in the scene).

## The city: heaven_arena.gd, with `story` on.
@export var arena: Node3D
## The plaza's fights, in order. The first starts by its own trigger.
@export var fights: Array[Encounter] = []
## Called in as the wheel loses a ring. Inside the rotunda.
@export var calls: Array[Encounter] = []
@export var strength := 1.0
@export var gate_lines: PackedStringArray = ["The gate. Behind you."]
@export var ring_lines: PackedStringArray = ["It cannot see you. Shoot the heart.", "One ring left. Now it is afraid.", "One ring blind. It opens the next."]
@export var after_lines: PackedStringArray = ["The Wheel is blind.", "Listen. Every door in Hell is opening."]
## Fade in once it is blind: the kid and everybody else.
@export var crowd: Array[Ghost] = []
## Looked at once the crowd is there.
@export var them: GazePoint
## Only works once the wheel is blind.
@export var exit: LevelExit
@export var triangle: ImpossibleTriangle
## Where the kid stands in the reflection, with nothing above. Gone when you come near.
@export var in_the_water := Vector3(1.8, 0.0, 37.5)

@export var stare_lines: PackedStringArray = ["It cannot die while it is looking.", "Shut your eyes. Let it past you."]
@export var walk_lines: PackedStringArray = ["Footsteps. Going away from you, for once.", "It is under the wheel. Shut them once more."]
@export var blink_line := "The Wheel blinks."

const LodgerBody := preload("res://scripts/story/lodger_body.gd")
const WALK := [2.6, 6.0]             # m/s: as your eyes close, and after three seconds

enum Stage { PLAZA, GATE, WHEEL, FREE, STARE }
var stage := Stage.PLAZA
var _calls_left: Array = []
var _reflection: Ghost
var _it: Node3D                      # the Lodger, once it is let go
var _it_meshes: Array = []
var _it_mat: ShaderMaterial
var _it_steps: AudioStreamPlayer3D
var _it_walked := 0.0
var _it_there := false
var _it_said := 0
var _blinked := false
var _reflection_mat: StandardMaterial3D


func _ready() -> void:
	for i in range(1, fights.size()):
		var next: Encounter = fights[i]
		fights[i - 1].cleared.connect(func(): get_tree().create_timer(2.0, false).timeout.connect(next.start))
	if not fights.is_empty():
		fights[-1].cleared.connect(_open_gate)
	for f in calls:
		f.checkpoint = false
	for g in crowd:
		g.presence = 0.0
		g.visible = false
	exit.set_deferred("monitoring", false)
	arena.entered_room.connect(_on_entered_room)
	if triangle:
		triangle.arena = arena
		triangle.build()
		if not StoryLevel.of(self).has_checkpoint():
			_look_up.call_deferred()
	_reflection = Ghost.new()
	_reflection.name = "InTheWater"
	_reflection.height = 1.1
	_reflection.solid = 0.8
	_reflection.faces_player = false
	_reflection.position = in_the_water
	_reflection.rotation.y = PI
	arena._mirror.add_child(_reflection)        # the city upside down under the water
	# The floor mirrors what was on screen before anything see-through was drawn, so the figure is
	# solid (dithered to fade), and dark on the white water. No glow: nothing is there to give it.
	_reflection_mat = StandardMaterial3D.new()
	_reflection_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reflection_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	_reflection_mat.albedo_color = Color(0.07, 0.055, 0.05)
	_reflection._mesh.material_override = _reflection_mat
	_reflection._light.visible = false
	var wheel: Node3D = arena.wheel()
	wheel.ring_broken.connect(_on_ring_broken)
	wheel.died.connect(_on_died)
	wheel.stares = true
	wheel.stare_began.connect(_on_stare)


# You come in looking up, at the triangle, while it still closes.
func _look_up() -> void:
	var player := StoryLevel.of(self).player
	player.pitch = deg_to_rad(13.0)
	player.head.rotation.x = player.pitch


func _process(delta: float) -> void:
	if stage == Stage.STARE:
		_let_it_walk(delta / maxf(Engine.time_scale, 0.001))
	if _reflection and _reflection_mat.albedo_color.a > 0.99:
		var me := StoryLevel.of(self).player.global_position
		if Vector2(me.x - in_the_water.x, me.z - in_the_water.z).length() < 4.0:
			var t := create_tween()
			t.tween_property(_reflection_mat, "albedo_color:a", 0.0, 1.4)
			t.tween_callback(_reflection.hide)


func _open_gate() -> void:
	if stage != Stage.PLAZA:
		return
	stage = Stage.GATE
	await get_tree().create_timer(1.5, false).timeout
	arena.open_way()
	StoryLevel.of(self).say(gate_lines)


func _on_entered_room(room: int) -> void:
	if room == 1 and stage == Stage.GATE:
		_start_wheel()


func _start_wheel() -> void:
	stage = Stage.WHEEL
	var level := StoryLevel.of(self)
	level.save_checkpoint()
	await get_tree().create_timer(2.5, false).timeout
	if stage != Stage.WHEEL or level.player.is_dead:
		return
	_calls_left = calls.duplicate()
	arena.wheel().wake(strength)
	arena.wheel().anger = 1.0
	add_to_group("fight")              # full speed and red light (story/pace.gd)
	level.say(["Put out its eyes."])


func _on_ring_broken(left: int) -> void:
	StoryLevel.of(self).say([ring_lines[left]])
	if not _calls_left.is_empty():
		_calls_left.pop_front().start()


# ── The last eye ─────────────────────────────────────────────────────────────

func _on_stare() -> void:
	stage = Stage.STARE
	var level := StoryLevel.of(self)
	level.player.heal(60.0)
	level.player.blink.rest = 1.6
	level.player.blink.cooldown = 0.0
	level.say(stare_lines)
	level.save_checkpoint()
	_it = Node3D.new()
	arena.add_child(_it)
	_it_mat = AfterImage.material(Color(1.0, 0.36, 0.24))
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.015, 0.013, 0.014)
	for m in [black, _it_mat]:
		var mi := MeshInstance3D.new()
		mi.mesh = LodgerBody.make("stand")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_it.add_child(mi)
		_it_meshes.append(mi)
	_it_steps = AudioStreamPlayer3D.new()
	_it_steps.stream = load("res://assets/sounds/made/lodger_step.ogg")
	_it_steps.unit_size = 14.0
	_it.add_child(_it_steps)
	# At your back, as it always was.
	var wheel: Node3D = arena.wheel()
	var from := level.player.global_position - wheel.global_position
	from.y = 0.0
	from = from.normalized() if from.length() > 1.0 else Vector3.FORWARD
	var at: Vector3 = level.player.global_position + from * 2.5 - wheel.global_position
	at.y = 0.0
	at = at.limit_length(25.0)
	if at.length() < 13.0:
		at = from * 13.0
	_it.global_position = Vector3(wheel.global_position.x + at.x, 0.0, wheel.global_position.z + at.z)
	_it.rotation.y = atan2(-at.x, -at.z)


func _let_it_walk(real: float) -> void:
	if _it == null:                      # just put back here, and it has not opened its eye yet
		return
	AfterImage.show_on(_it_meshes[1], _it_mat)
	var wheel: Node3D = arena.wheel()
	SpaceFX.hold(self, {"split": wheel.found() * 0.09, "warp": wheel.found() * 0.12})
	if not Blink.shut or _blinked:
		return
	var level := StoryLevel.of(self)
	if _it_there:
		if Blink.shut_for > 0.9:
			_blinked = true
			_the_wheel_blinks()
		return
	var under := Vector3(wheel.global_position.x, 0.0, wheel.global_position.z)
	var step := lerpf(WALK[0], WALK[1], clampf(Blink.shut_for / 3.0, 0.0, 1.0)) * real
	_it.global_position = _it.global_position.move_toward(under, step)
	_it_walked += step
	if _it_walked > 1.05:
		_it_walked = 0.0
		_it_steps.pitch_scale = randf_range(0.88, 1.05)
		_it_steps.play()
	if _it_said == 0 and Blink.shut_for > 0.8:
		_it_said = 1
		level.say([walk_lines[0]])
	var left := _it.global_position.distance_to(under)
	var pose := "walk" if int(left / 1.05) % 2 else "stand"
	if left < 0.3:
		_it_there = true
		pose = "reach"
		level.say([walk_lines[1]])
	for m in _it_meshes:
		m.mesh = LodgerBody.make(pose)


func _the_wheel_blinks() -> void:
	var level := StoryLevel.of(self)
	SpaceFX.release(self)
	var snd := AudioStreamPlayer.new()
	snd.stream = load("res://assets/sounds/made/wheel_blink.ogg")
	add_child(snd)
	snd.play()
	MusicManager.muffle(3.6)
	level.ui.hush()
	arena.wheel().blink(LodgerBody.make("reach"))
	# The light in Heaven came out of it.
	var layer := CanvasLayer.new()
	layer.layer = 0
	var dark := ColorRect.new()
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.color = Color(0, 0, 0, 0)
	layer.add_child(dark)
	add_child(layer)
	var t := create_tween()
	t.tween_property(dark, "color:a", 0.985, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		_it.visible = false
		level.player.shake(0.4)
		level.say([blink_line], true))
	t.tween_interval(2.4)
	t.tween_callback(func():
		snd.stream = load("res://assets/sounds/made/wheel_scream.ogg")
		snd.play())
	t.tween_property(dark, "color:a", 0.0, 0.12)
	t.tween_callback(layer.queue_free)


func _on_died() -> void:
	stage = Stage.FREE
	SpaceFX.release(self)
	remove_from_group("fight")
	await get_tree().create_timer(4.0, false).timeout
	var level := StoryLevel.of(self)
	level.say(after_lines)
	arena.open_way()
	for g in crowd:
		g.visible = true
		g.fade(1.0, 3.0)
	if them:
		level.wake(them)
	exit.set_deferred("monitoring", true)


func checkpoint_state() -> Variant:
	return stage


func restore_checkpoint(was: Variant) -> void:
	if int(was) == Stage.PLAZA:
		_resume_fights.call_deferred()      # once every fight has its own state back
	elif int(was) == Stage.GATE:
		stage = Stage.GATE
		arena.open_way()
	elif int(was) == Stage.STARE:
		stage = Stage.GATE
		arena.put_in_rotunda()
		stage = Stage.STARE
		(func():
			await get_tree().create_timer(1.0, false).timeout
			stage = Stage.WHEEL
			add_to_group("fight")
			arena.wheel().wake(strength)
			arena.wheel().skip_to_stare()).call_deferred()
	elif int(was) >= Stage.WHEEL:
		# Back in the rotunda, the gate shut behind you, and it wakes again.
		stage = Stage.GATE
		arena.put_in_rotunda()
		_start_wheel()


# A checkpoint between two fights: the next one comes, as it would have.
func _resume_fights() -> void:
	for i in range(1, fights.size()):
		if fights[i - 1].done and not fights[i].done and not fights[i].running:
			get_tree().create_timer(2.0, false).timeout.connect(fights[i].start)
			return
