class_name HeavenStory
extends Node
# The story's Heaven, played in the wave arena's city (heaven_arena.gd with `story` on).
# The plaza's fights run one after the other; when the last is won the giant gate opens behind
# you. Walking into the rotunda shuts it and wakes the wheel; each ring it loses calls in the
# next of `calls`. When it is blind the gates open again and everybody it kept is standing on
# the causeway, the kid in front: walking back to the doorway holds the door, and the game ends.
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

enum Stage { PLAZA, GATE, WHEEL, FREE }
var stage := Stage.PLAZA
var _calls_left: Array = []
var _reflection: Ghost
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


# You come in looking up, at the triangle, while it still closes.
func _look_up() -> void:
	var player := StoryLevel.of(self).player
	player.pitch = deg_to_rad(13.0)
	player.head.rotation.x = player.pitch


func _process(_delta: float) -> void:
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


func _on_died() -> void:
	stage = Stage.FREE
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
