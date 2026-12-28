class_name RollCall
extends Node3D
# Everybody sits in a ring under a lamp. In the afterimage one of the chairs is empty: whoever sits in
# it is not one of them. Look at him there until he knows that you know. Every blink they have changed
# places. Three times, and the last one is standing behind you.

signal finished

const People := preload("res://scripts/kit/kit_people.gd")
const LodgerBody := preload("res://scripts/story/lodger_body.gd")
const Materials := preload("res://scripts/kit/kit_materials.gd")
const HOLD := 0.8

@export var seats := 9
@export var radius := 4.2
@export var rounds := 3
@export var lines: PackedStringArray = []
## Said after each one that was found.
@export var round_lines: PackedStringArray = []
@export var wrong_lines: PackedStringArray = []
@export var opens: Array[KitDoor] = []
@export var starts: Encounter

var found := 0
var done := false
var odd := 0                          # which seat
var _figures: Array = []              # [root, [after meshes]]
var _look := 0.0
var _looking_at := -1
var _was_shut := false
var _wrongs := 0
var _said := false
var _mat: ShaderMaterial
var _snd: AudioStreamPlayer3D
var _behind: AfterFigure


func _ready() -> void:
	_mat = AfterImage.material(Color(0.45, 0.95, 0.88))
	var gown := StandardMaterial3D.new()
	gown.albedo_color = Color(0.42, 0.44, 0.4)
	gown.roughness = 1.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.5, 0.42, 0.36)
	skin.roughness = 1.0
	var man := People.make("sit")
	for i in seats:
		var a := TAU * i / seats
		var root := Node3D.new()
		add_child(root)
		root.position = Vector3(sin(a), 0, cos(a)) * radius
		root.rotation.y = a + PI                     # all of them facing the middle
		var chair := KitProp.new()
		chair.kind = "chair"
		root.add_child(chair)
		var ghosts: Array = []
		for k in 2:
			var body := MeshInstance3D.new()
			body.mesh = man[k]
			body.material_override = gown if k == 0 else skin
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(body)
			var ghost := MeshInstance3D.new()
			ghost.mesh = man[k]
			ghost.material_override = _mat
			ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.layers = AfterImage.BIT
			root.add_child(ghost)
			ghosts.append(ghost)
		_figures.append([root, ghosts])
	odd = randi() % seats
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 14.0
	add_child(_snd)
	_behind = AfterFigure.new()
	_behind.name = "Behind"             # checkpoints go by name
	_behind.pose = "reach"
	_behind.visible = false
	add_child(_behind)


func _process(delta: float) -> void:
	if Blink.shut and not _was_shut and not done:
		odd = (odd + 1 + randi() % (seats - 1)) % seats      # they have changed places
	_was_shut = Blink.shut
	for i in seats:
		for g: MeshInstance3D in _figures[i][1]:
			AfterImage.show_on(g, _mat)
			g.visible = done or i != odd
	if done or Blink.shut or Blink.after <= 0.05:
		_look = 0.0
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > radius * 3.2:
		return
	var best := -1
	var angle := 0.13
	for i in seats:
		var to: Vector3 = _figures[i][0].global_position + Vector3.UP * 1.0 - cam.global_position
		var a := (-cam.global_basis.z).angle_to(to)
		if a < angle:
			angle = a
			best = i
	if best != _looking_at:
		_looking_at = best
		_look = 0.0
	if best < 0:
		return
	_look += delta
	var level := StoryLevel.of(self)
	if best == odd and level:
		level.ui.gaze = clampf(_look / HOLD, 0.0, 1.0)
	if _look < HOLD:
		return
	_look = -1.0
	if best == odd:
		_right(cam)
	elif level and _wrongs < wrong_lines.size():
		level.say([wrong_lines[_wrongs]])
		_wrongs += 1


func _right(cam: Camera3D) -> void:
	var level := StoryLevel.of(self)
	if level:
		level.ui.gaze = 0.0
		if found < round_lines.size():
			level.say([round_lines[found]])
	found += 1
	_snd.stream = load("res://assets/sounds/made/roll_call.ogg")
	_snd.pitch_scale = 1.0 - 0.08 * found
	_snd.play()
	SpaceFX.jolt(self, 0.4)
	if found < rounds:
		odd = (odd + 1 + randi() % (seats - 1)) % seats
		Blink.after = minf(Blink.after, 0.12)                # and the picture goes
		return
	done = true
	# He is not sitting down any more.
	var back := cam.global_basis.z
	back.y = 0.0
	_behind.global_position = cam.global_position + back.normalized() * 1.5
	_behind.global_position.y = global_position.y
	_behind.rotation.y = atan2(-back.x, -back.z) - global_rotation.y
	_behind.visible = true
	for d in opens:
		d.open()
	if starts:
		starts.start()
	finished.emit()
	if level:
		level.save_checkpoint()


func checkpoint_state() -> Variant:
	return [found, done]


func restore_checkpoint(was: Variant) -> void:
	found = was[0]
	done = was[1]
	if done:
		for d in opens:
			d.open()
