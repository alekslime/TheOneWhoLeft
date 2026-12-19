extends Node3D
# The House: the story begins here. Nine years after he walked out of Hell, he comes home to his
# hiding place and somebody has been in it. You have to look at what you find. There is nothing to press; looking is enough (see gaze.gd).

const Rooms := preload("res://scripts/story/house_rooms.gd")
const Field := preload("res://scripts/story/house_field.gd")
const Looks := preload("res://scripts/story/house_looks.gd")
const StoryUI := preload("res://scripts/story/story_ui.gd")
const Gaze := preload("res://scripts/story/gaze.gd")
const Air := preload("res://scripts/story/house_air.gd")

const NEXT := "res://scenes/story/cellar.tscn"

# id: [where, size, reach, seconds, lines]
const THINGS := {
	"photo": [Vector3(-1.27, 1.52, -4.15), 0.35, 2.6, 0.9, ["Wanted. Every soul in Hell has one of these.", "Nobody down there ever got a good look at your face."]],
	"plates": [Vector3(-3.7, 0.8, -3.0), 0.6, 2.9, 0.9, ["You live alone. Somebody has laid the table for three.", "Two of them have already eaten."]],
	"drawing": [Vector3(3.05, 1.5, -4.68), 0.35, 3.0, 0.9, ["The way out of Hell. You drew it the day you got here.", "It is the only map there is."]],
	"heights": [Vector3(1.56, 0.95, -2.65), 0.3, 2.3, 0.9, ["One mark for every year they have not found you.", "Nine."]],
	"coats": [Vector3(1.2, 1.35, -0.85), 0.45, 2.4, 0.9, ["The coat you walked out in. It still smells of smoke."]],
	"soldier": [Vector3(5.94, 1.12, -2.75), 0.2, 2.2, 0.9, ["There was a kid who climbed out behind you.", "You kept a room ready. She never reached the top."]],
	"hearth": [Vector3(-4.0, 0.5, -5.9), 0.6, 2.6, 0.9, ["You never light it. You have had enough of fire."]],
	"study": [Vector3(1.3, 1.1, -6.12), 0.45, 2.2, 0.9, ["The hole you climbed out of is behind this door.", "Nine years, and you have never once turned the key."]],
}
const NEEDED: Array = ["photo", "plates", "drawing", "heights"]
const LOOK_HOLD := 5.0               # how long you have to look at the bed

enum Part { FIELD, INSIDE, OPEN, SEEN, BELOW }

var part: Part = Part.FIELD

var _rooms: Node3D
var _field: Node3D
var _ui: Node
var _gaze: Node
var _air: Node
var _sky: ShaderMaterial
var _found: Dictionary = {}
var _turned_away: int = 0
var _idle: float = 0.0
var _watched: float = 0.0            # grade: how red the world is

@onready var _player: CharacterBody3D = $Player
@onready var _grade: ShaderMaterial = $CanvasLayer/Grade.material


func _ready() -> void:
	MusicManager.set_process(false)          # the House has its own silence
	for layer in MusicManager.current_targets:
		if layer:
			layer.volume_db = -80.0

	_sky = Looks.make(Looks.SKY)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env: Environment = $WorldEnvironment.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	_rooms = Rooms.new()
	add_child(_rooms)
	_rooms.build()
	_field = Field.new()
	add_child(_field)
	_field.build(_sky)
	_air = Air.new()
	add_child(_air)

	_ui = StoryUI.new()
	add_child(_ui)
	_gaze = Gaze.new()
	_gaze.camera = _player.get_node("Head/Camera3D")
	_gaze.ui = _ui
	add_child(_gaze)
	for id in THINGS:
		var t: Array = THINGS[id]
		_gaze.add(id, t[0], t[1], t[2], t[3])
		_gaze.enable(id, false)
	_gaze.add("letters", _field.mailbox_at(), 0.3, 3.2)
	_gaze.add("swing", _field.swing_at(), 0.7, 9.0)
	_gaze.add("door", Vector3(0, 1.2, 0.15), 0.6, 2.8, 0.7, true)
	_gaze.add("bed", Vector3(0, 0.75, -10.9), 0.85, 4.2, LOOK_HOLD, true)
	_gaze.enable("bed", false)
	_gaze.seen.connect(_on_seen)
	_gaze.looked_away.connect(_on_looked_away)

	_player.set_calm(true)
	_set_grade(1.0)
	_begin()


func _exit_tree() -> void:
	MusicManager.set_process(true)


func _begin() -> void:
	_ui.say("Nobody leaves Hell.", 2.4)
	_ui.say("You did. Nine years ago.", 2.6)
	await get_tree().create_timer(5.2).timeout
	_ui.curtain(0.0, 3.5)


func _process(delta: float) -> void:
	var at := _player.global_position
	match part:
		Part.FIELD:
			if at.z < -1.3 and at.y > -0.5:
				_come_in()
		Part.INSIDE:
			_idle += delta
			if _idle > 50.0 and not _ui.is_talking():
				_idle = 0.0
				_ui.say("There is something here you have not looked at yet.")
		Part.OPEN:
			# The longer you look, the more the rest of the room falls away.
			var p: float = _gaze.progress("bed")
			_grade.set_shader_parameter("vignette_strength", lerpf(0.45, 1.0, p))
			_grade.set_shader_parameter("vignette_radius", lerpf(1.0, 0.55, p))
		Part.SEEN:
			if at.x > 9.5 and at.y < -3.0:
				_go_down()


# 1 = the colours of the evening, 0 = almost none. Red always stays.
func _set_grade(color: float) -> void:
	_grade.set_shader_parameter("saturation", lerpf(0.12, 1.0, color))
	_grade.set_shader_parameter("gamma", lerpf(1.18, 1.08, color))
	_grade.set_shader_parameter("exposure", lerpf(0.95, 0.9, color))


# ── What happens ─────────────────────────────────────────────────────────────

func _on_seen(id: String) -> void:
	match id:
		"letters":
			_ui.say("No stamps. Nobody knows you live here.")
			_ui.say("Every one of them says the same thing. COME BACK.")
		"swing":
			_ui.say("The rope has been cut. It was fine this morning.")
		"door":
			_ui.say("You locked this when you went out.", 2.6)
			_air.play("creak", Vector3(0, 1, 0))
			_rooms.swing(_rooms.front_door, 100.0, 2.2)
		"bed":
			_found_you()
		_:
			for line in THINGS[id][4]:
				_ui.say(line, 2.3)
			_found[id] = true
			_idle = 0.0
			if part == Part.INSIDE and NEEDED.all(func(n): return _found.has(n)):
				_open_bedroom()


func _come_in() -> void:
	part = Part.INSIDE
	_ui.hush()
	_rooms.swing(_rooms.front_door, 0.0, 0.22)
	await get_tree().create_timer(0.2).timeout
	_air.play("slam", Vector3(0, 1, 0))
	_air.go_quiet()
	_player.shake(0.12)
	_rooms.door_light = 0.0
	# The quiet he had here is over.
	var fade := create_tween()
	fade.tween_method(func(x: float):
		_rooms.day = x
		_field.set_wither(1.0 - x)
		_set_grade(x), 1.0, 0.0, 5.0)
	await get_tree().create_timer(4.0).timeout
	_ui.say("Somebody has been in the house.", 2.4)
	for id in THINGS:
		_gaze.enable(id, true)


func _open_bedroom() -> void:
	part = Part.OPEN
	while _ui.is_talking():
		await get_tree().create_timer(0.2).timeout
	_air.play("whisper", Vector3(0, 1.4, -8.5))
	_rooms.set_candles("hall", 0.0, 0.15)
	await get_tree().create_timer(1.6).timeout
	_air.play("creak", Vector3(0, 1, -7.5))
	_rooms.swing(_rooms.bedroom_door, 96.0, 3.0)
	_rooms.set_candles("bed_spill", 1.0, 2.5)
	_gaze.enable("bed", true)
	await get_tree().create_timer(2.2).timeout
	_ui.say("The bedroom.", 1.8)


func _on_looked_away(id: String) -> void:
	if id != "bed" or part != Part.OPEN or _ui.is_talking():
		return
	_turned_away += 1
	_ui.say(["You look away.", "You look away again.", "Look at it."][mini(_turned_away, 3) - 1], 1.6)


func _found_you() -> void:
	part = Part.SEEN
	_ui.hush()
	_grade.set_shader_parameter("vignette_strength", 0.45)
	_grade.set_shader_parameter("vignette_radius", 1.0)
	_ui.say("Something climbed up after you. It lay down in your bed to wait.", 3.2)
	await get_tree().create_timer(5.0).timeout
	_rooms.set_candles("bed", 0.12, 0.3)
	_air.play("groan", Vector3(0, 2, -13.0))
	_sky.set_shader_parameter("watch", 0.0)
	var t := create_tween().set_parallel(true)
	t.tween_method(func(x: float): _sky.set_shader_parameter("watch", x), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_rooms, "red", 1.0, 2.6)
	_rooms.open_eyes(3.6)
	_player.shake(0.1)
	await get_tree().create_timer(2.0).timeout
	_ui.say("FOUND YOU", 2.2, true)
	_ui.say("NOBODY LEAVES", 2.4, true)
	await get_tree().create_timer(6.0).timeout
	_air.play("unlock", Vector3(1.4, 1, -6.1))
	_rooms.swing(_rooms.study_door, -105.0, 2.6)
	_ui.say("The locked door is open.", 2.6)


func _go_down() -> void:
	part = Part.BELOW
	_player.set_physics_process(false)
	_ui.hush()
	_air.play("rumble", _player.global_position)
	await _ui.curtain(1.0, 1.6).finished
	_ui.say("You take your gun, and you go back down.", 3.0)
	await get_tree().create_timer(4.4).timeout
	get_tree().change_scene_to_file(NEXT)
