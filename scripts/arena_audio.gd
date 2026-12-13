extends Node

# Sound for the halls. Created by the ArenaBuilder.
#
#  - One looping ambience bed per hall (and one for the corridors), crossfaded as you cross
#    between them.
#  - Random one-shots (creaks, chains, drips, groans, whispers...) placed in 3D around you, so
#    the space feels bigger than what you can see. Every hall has its own mix.
#  - Door sounds, placed at the door.
#  - Everything goes through an "ArenaSFX" bus with a reverb that changes with the room: open
#    and thin in the nave, big and wet in the hall of hooks, tight in the corridors.
#
# The sounds are synthesized by tools/make_arena_audio.py into assets/sounds/arena/. A missing
# file is just skipped, so you can delete or swap any of them.

const DIR := "res://assets/sounds/arena/"
const BUS := "ArenaSFX"
const CORRIDOR := -1
const FADE := 2.5                 # seconds to crossfade ambience beds

# Per state (hall index, or CORRIDOR):
#   amb: bed file, db: its volume, reverb: Vector3(room_size, wet, damping),
#   gap: seconds between one-shots, shots: [file, weight, min_db, max_db]
const STATES: Dictionary = {
	0: {
		"amb": "amb_nave", "db": -11.0, "reverb": Vector3(0.45, 0.14, 0.6), "gap": Vector2(5.0, 11.0),
		"shots": [["creak", 3, -12.0, -5.0], ["thud_far", 2, -11.0, -5.0], ["debris", 3, -14.0, -8.0]],
	},
	1: {
		"amb": "amb_hall", "db": -9.0, "reverb": Vector3(0.88, 0.34, 0.45), "gap": Vector2(4.0, 9.0),
		"shots": [["chain", 3, -10.0, -4.0], ["creak", 2, -11.0, -5.0], ["drip", 3, -13.0, -7.0], ["groan", 1, -14.0, -8.0]],
	},
	2: {
		"amb": "amb_abattoir", "db": -9.0, "reverb": Vector3(0.7, 0.2, 0.5), "gap": Vector2(4.0, 9.0),
		"shots": [["chain", 2, -10.0, -4.0], ["groan", 2, -12.0, -6.0], ["wet", 3, -11.0, -5.0], ["drip", 2, -13.0, -7.0]],
	},
	3: {
		"amb": "amb_breach", "db": -7.0, "reverb": Vector3(0.92, 0.3, 0.4), "gap": Vector2(3.5, 8.0),
		"shots": [["groan", 2, -10.0, -4.0], ["whisper", 3, -12.0, -6.0], ["rumble_far", 2, -9.0, -3.0], ["wail", 1, -14.0, -8.0], ["wet", 1, -12.0, -6.0]],
	},
	CORRIDOR: {
		"amb": "amb_corridor", "db": -14.0, "reverb": Vector3(0.62, 0.38, 0.5), "gap": Vector2(3.0, 7.0),
		"shots": [["drip", 3, -12.0, -6.0], ["creak", 1, -13.0, -7.0], ["thud_far", 1, -13.0, -7.0]],
	},
}

var _arena: Node3D
var _players: Array = []          # two AudioStreamPlayers, crossfaded
var _active: int = 0
var _state: int = -99
var _streams: Dictionary = {}
var _reverb: AudioEffectReverb
var _timer: float = 4.0
var _rng := RandomNumberGenerator.new()
var _fade_tween: Tween
var _reverb_tween: Tween


func setup(arena: Node3D) -> void:
	_arena = arena
	_rng.randomize()
	_setup_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Ambience%d" % i
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


func _setup_bus() -> void:
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
		_reverb = AudioEffectReverb.new()
		_reverb.room_size = 0.5
		_reverb.wet = 0.15
		_reverb.dry = 1.0
		AudioServer.add_bus_effect(idx, _reverb)
	else:
		for i in AudioServer.get_bus_effect_count(idx):
			var fx := AudioServer.get_bus_effect(idx, i)
			if fx is AudioEffectReverb:
				_reverb = fx
				break


func _exit_tree() -> void:
	# The bus belongs to this run of the level only, so a restart doesn't stack up copies.
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx != -1:
		AudioServer.remove_bus(idx)


# Which bed and one-shot mix is active. Hall index, or CORRIDOR. Cheap to call every frame.
func set_state(s: int) -> void:
	if s == _state or not STATES.has(s) or _players.is_empty():
		return
	_state = s
	var def: Dictionary = STATES[s]
	var cur: AudioStreamPlayer = _players[_active]
	var nxt: AudioStreamPlayer = _players[1 - _active]
	_active = 1 - _active

	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	var stream: AudioStream = _load(String(def["amb"]), true)
	if stream != null:
		nxt.stream = stream
		nxt.volume_db = -60.0
		nxt.play(_rng.randf() * stream.get_length())     # different starting point every visit
		_fade_tween.tween_property(nxt, "volume_db", float(def["db"]), FADE)
	_fade_tween.tween_property(cur, "volume_db", -60.0, FADE)
	_fade_tween.tween_callback(cur.stop).set_delay(FADE + 0.1)

	if _reverb != null:
		var rv: Vector3 = def["reverb"]
		if _reverb_tween != null:
			_reverb_tween.kill()
		_reverb_tween = create_tween().set_parallel(true)
		_reverb_tween.tween_property(_reverb, "room_size", rv.x, FADE)
		_reverb_tween.tween_property(_reverb, "wet", rv.y, FADE)
		_reverb_tween.tween_property(_reverb, "damping", rv.z, FADE)
	_timer = minf(_timer, 3.0)


func _process(delta: float) -> void:
	if not STATES.has(_state):
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var def: Dictionary = STATES[_state]
	var gap: Vector2 = def["gap"]
	_timer = _rng.randf_range(gap.x, gap.y)
	_play_one_shot(def["shots"])


# ── Doors ────────────────────────────────────────────────────────────────────

func door_open(door: Node3D) -> void:
	_door_sound(door, "door_open", -1.0)


func door_seal(door: Node3D) -> void:
	_door_sound(door, "door_seal", 1.0)


func _door_sound(door: Node3D, file: String, db: float) -> void:
	var stream: AudioStream = _load(file, false)
	if stream == null or door == null or _arena == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = BUS
	p.volume_db = db
	p.unit_size = 30.0          # doors are big: audible from across a hall
	p.max_distance = 220.0
	_arena.add_child(p)
	p.position = Vector3(0.0, 3.5, door.position.z)
	p.finished.connect(p.queue_free)
	p.play()


# ── One-shots ────────────────────────────────────────────────────────────────

func _play_one_shot(shots: Array) -> void:
	var total: float = 0.0
	for s in shots:
		total += float(s[1])
	var roll: float = _rng.randf() * total
	var pick: Array = shots[0]
	for s in shots:
		roll -= float(s[1])
		if roll <= 0.0:
			pick = s
			break
	var stream: AudioStream = _load(String(pick[0]), false)
	var listener: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if stream == null or listener == null or _arena == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = BUS
	p.volume_db = _rng.randf_range(float(pick[2]), float(pick[3]))
	p.pitch_scale = _rng.randf_range(0.88, 1.12)
	p.unit_size = 12.0
	p.max_distance = 90.0
	_arena.add_child(p)
	var ang: float = _rng.randf() * TAU
	p.global_position = listener.global_position + Vector3(cos(ang), 0.6, sin(ang)) * _rng.randf_range(9.0, 32.0)
	p.finished.connect(p.queue_free)
	p.play()


# ── Loading ──────────────────────────────────────────────────────────────────

func _load(file: String, loop: bool) -> AudioStream:
	var key: String = file + ("#loop" if loop else "")
	if _streams.has(key):
		return _streams[key]
	var stream: AudioStream = null
	var path: String = DIR + file + ".wav"
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStreamWAV:
			stream = (res as AudioStreamWAV).duplicate()      # our own copy, the loop flags stay ours
			if loop:
				var wav := stream as AudioStreamWAV
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_streams[key] = stream
	return stream
