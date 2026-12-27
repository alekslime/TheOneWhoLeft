class_name HostessScene
extends Node3D
# The Hostess: the scene at the centre of the mansion, and a fight with one verb. She cannot be shot. Keep your
# eyes on her and she stands still and becomes real; look away too long and she comes for you. Her
# guests do their best to make you look away. Three times, and then she only wants to be seen.
#
# Children: a Ghost, Marker3Ds she moves between, and one Encounter per round (started here).

signal finished

@export var ghost: Ghost
@export var reward: Array[KitDoor] = []
@export var look_needed := 3.2            # seconds of looking per round
@export var patience := 4.0               # seconds she waits, unlooked at
@export var damage := 14.0
@export var round_lines: PackedStringArray = [
	"Sit down. Everybody sits down in the end.",
	"I have a room for you. It has been ready for nine years.",
	"It only blinked because I made it look at me. You owe me, guest.",
]
@export var last_lines: PackedStringArray = ["Stop looking at me.", "STOP LOOKING AT ME."]
@export var after_lines: PackedStringArray = ["Nobody had ever looked at her for that long.", "The Guest House has no hostess. You can check out."]

enum State { WAITING, HAUNT, RUSH, LAST, GONE }

var state: State = State.WAITING
var round_no := 0
var looked := 0.0

var _level: StoryLevel
var _ignored := 0.0
var _spots: Array = []
var _fights: Array = []
var _warned := false
var _busy := false                        # between rounds


func _ready() -> void:
	_level = StoryLevel.of(self)
	_spots = find_children("*", "Marker3D", false)
	_fights = find_children("*", "Encounter", false)
	for f: Encounter in _fights:
		f.checkpoint = false


func start() -> void:
	if state != State.WAITING:
		return
	state = State.HAUNT
	add_to_group("boss")
	add_to_group("fight")              # full speed and red light for the whole scene (story/pace.gd)
	MusicManager.at_least(0.45, self)
	_level.player.blink.shut_eyes.connect(_on_blink)
	_next_round()


func boss_title() -> String:
	return "THE HOSTESS"


# Every round is one share of it, the last one included.
func boss_left() -> float:
	var need := look_needed if state != State.LAST else look_needed * 1.8
	var now := 0.0 if _busy else clampf(looked / need, 0.0, 1.0)
	return 1.0 - (round_no + now) / float(_fights.size() + 1)


func boss_marks() -> Array:
	return range(1, _fights.size() + 1).map(func(i): return i / float(_fights.size() + 1))


# She has waited nine years for you to look away.
func _on_blink() -> void:
	if state != State.HAUNT or _busy:
		return
	_ignored = patience + 1.0
	if not _warned:
		_warned = true
		_level.say(["Do not shut your eyes. She moves when you do."])


func _next_round() -> void:
	_busy = false
	looked = 0.0
	_ignored = 0.0
	if round_no < _fights.size():
		_fights[round_no].start()


# How directly the player looks at her, and nothing in the way.
func seen() -> bool:
	if Blink.shut:
		return false
	var cam: Camera3D = _level.player.camera
	var at := ghost.global_position + Vector3.UP * ghost.height * 0.75
	var to := at - cam.global_position
	if (-cam.global_basis.z).angle_to(to) > atan2(0.75, to.length()) + 0.07:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, at, 1)
	q.exclude = [_level.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit["collider"] is CharacterBody3D


func _process(delta: float) -> void:
	if state == State.WAITING or state == State.GONE or _busy or _level.player.is_dead:
		return
	var need := look_needed if state != State.LAST else look_needed * 1.8
	var looking := seen()
	if state == State.RUSH:
		_rush(delta)
		return
	if looking:
		looked += delta
		_ignored = 0.0
	else:
		looked = maxf(looked - delta * (1.5 if state == State.LAST else 0.25), 0.0)
		_ignored += delta
	ghost.solid = lerpf(ghost.solid, looked / need, 0.1)
	_level.ui.gaze = looked / need
	if looked >= need:
		_round_won()
	elif state == State.HAUNT and _ignored > patience:
		state = State.RUSH
		ghost.faces_player = true


# She crosses the room at you. Turn and look, and she stops where she is.
func _rush(delta: float) -> void:
	if seen():
		state = State.HAUNT
		_ignored = 0.0
		return
	var to := _level.player.global_position - ghost.global_position
	to.y = 0.0
	ghost.global_position += to.normalized() * 8.5 * delta
	if to.length() < 1.3:
		_level.player.take_damage(damage, ghost.global_position, true)
		_level.player.shake(0.3)
		state = State.HAUNT
		_ignored = 0.0
		_move()


func _round_won() -> void:
	_busy = true
	if state == State.LAST:
		_let_go()
		return
	_level.say([round_lines[round_no % round_lines.size()]])
	round_no += 1
	await _move()
	if round_no < _fights.size():
		await get_tree().create_timer(1.5, false).timeout
		_next_round()
		return
	# Nobody left but the two of you.
	while _fights.any(func(f): return not f.done):
		await get_tree().create_timer(0.3, false).timeout
	state = State.LAST
	MusicManager.at_least(0.9, self)
	ghost.global_position = global_position
	_level.say(last_lines)
	_next_round()


func _move() -> void:
	await ghost.fade(0.0, 0.5).finished
	if not _spots.is_empty():
		var far: Array = _spots.filter(func(s): return s.global_position.distance_to(_level.player.global_position) > 6.0)
		ghost.global_position = (far if not far.is_empty() else _spots).pick_random().global_position
	await ghost.fade(1.0, 0.6).finished


func _let_go() -> void:
	state = State.GONE
	remove_from_group("fight")
	remove_from_group("boss")
	MusicManager.release(self)
	await ghost.fade(0.0, 4.0).finished
	_level.say(after_lines)
	for d in reward:
		d.open()
	finished.emit()
