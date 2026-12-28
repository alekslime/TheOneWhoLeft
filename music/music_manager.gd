extends Node
# The score (tools/audio/score.py makes it; assets/music/). An autoload.
#
# Every place has a set: four stems of the same length that always play together, in step
# (AudioStreamSynchronized). The bed is always there, and it is dread. The other three are a metal
# band: the drums and the riff come in as soon as somebody wants you dead, and the last stem when it
# is out of hand: rage, a crowd, or hardly any health left. They never fade in: they wait for the
# next beat and hit it. Walking away from a fight fades them out again in the opposite order.
#
# Which set plays follows the scene by itself (PLACES). A level can change it: play("boss"), and
# at_least(0.8, self) keeps the music up for a fight that has no enemies in it (the Hostess).
#
# ONE SHORT: the tune in all of it lacks its last note until the ending. See score.py.

const DIR := "res://assets/music/"
const BUS := "Music"
const STEMS := ["bed", "rhythm", "riff", "rage"]
const SETS := {                       # name -> how many stems, and how loud the set is as a whole (dB)
	"hell": [4, 0.0], "forge": [4, 0.0], "boss": [4, 0.0], "heaven": [4, 0.0], "guest": [4, 0.0], "blind": [4, 0.0], "dark": [4, 0.0],
	"title": [1, 0.0], "ending": [1, 0.0],
}
# scene file -> [set, the most intense it may get by itself]
const PLACES := {
	"TitleMenu": ["title", 0.0], "ending": ["ending", 0.0], "house": ["", 0.0],
	"cellar": ["hell", 1.0], "hooks": ["forge", 1.0], "abattoir": ["hell", 1.0], "breach": ["forge", 1.0],
	"corridor": ["blind", 1.0], "rooms": ["blind", 1.0], "blind_spot": ["blind", 1.0],
	"lights_out": ["dark", 1.0], "other_house": ["dark", 1.0], "mansion": ["guest", 1.0], "stairway": ["heaven", 0.0], "plaza": ["heaven", 1.0],
	"heaven": ["heaven", 1.0], "test_level": ["hell", 1.0],
}
# How much of each stem, from the intensity: [silent below, full above].
const CURVES := [[-1.0, 0.0], [0.05, 0.25], [0.28, 0.45], [0.66, 0.86]]
const MIX := [1.0, 1.0, 1.2, 0.7]    # the riff is in front of everything
const BED_UNDER_RIFF := 0.35         # the bed makes way for it, so that there is nothing between two chugs
# Seconds between two beats, where the band may come in (score.py).
const BEATS := {"hell": 60.0 / 132.0, "forge": 60.0 / 112.0, "boss": 60.0 / 164.0, "heaven": 60.0 / 96.0, "guest": 60.0 / 104.0,
	"blind": 0.5, "dark": 0.5}
const COMBAT_RANGE := 26.0
const RISE := 1.1                     # intensity per second
const FALL := 0.16
const CROWD := 7.0                    # this many enemies close by is as bad as it gets
const OPEN_HZ := 20500.0
const MUFFLED_HZ := 420.0

var current := ""
var intensity := 0.0
var ceiling := 1.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _gains := [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
var _fades := [0.0, 0.0]              # each player's own level, for crossfades
var _streams := {}                    # set -> AudioStreamSynchronized
var _floors := {}                     # who -> least intensity they ask for
var _scene: Node = null
var _home := ""                       # the scene's own set
var _low: AudioEffectLowPassFilter
var _muffle := 0.0                    # 0 = open, 1 = under water
var _muffle_hold := 0.0               # real seconds
var _look := 0.0                      # time to the next head count
var _want := 0.0
var _beat := 0                        # the beat the active set was on last frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_players.append(p)


func _make_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx == -1:
		AudioServer.add_bus(1)
		idx = 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
	_low = AudioEffectLowPassFilter.new()
	_low.cutoff_hz = OPEN_HZ
	_low.resonance = 0.6
	AudioServer.add_bus_effect(idx, _low)


# Which set plays from now on; "" is silence. The scene's own comes back with the next scene.
func play(set_name: String, seconds := 1.5) -> void:
	if set_name == current:
		return
	current = set_name
	_active = 1 - _active
	var p := _players[_active]
	_fades[_active] = 0.0
	_gains[_active] = [1.0, 0.0, 0.0, 0.0]
	_fade_time = maxf(seconds, 0.05)
	p.stop()
	var stream := _stream(set_name)
	if stream:
		p.stream = stream
		_write(_active)
		p.play()

var _fade_time := 1.5


# A fight the head count cannot see. release() when it is over.
func at_least(amount: float, who: Object) -> void:
	_floors[who] = amount


func release(who: Object) -> void:
	_floors.erase(who)


# As if heard through a wall for a moment (eyes shut, a blow to the head).
func muffle(seconds: float) -> void:
	_muffle_hold = maxf(_muffle_hold, seconds)


func _stream(set_name: String) -> AudioStream:
	if not SETS.has(set_name):
		return null
	if _streams.has(set_name):
		return _streams[set_name]
	var count: int = SETS[set_name][0]
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = count
	for i in count:
		var path: String = DIR + (set_name if count == 1 else "%s_%s" % [set_name, STEMS[i]]) + ".ogg"
		if not ResourceLoader.exists(path):
			push_warning("MusicManager: %s is missing" % path)
			return null
		var ogg: AudioStreamOggVorbis = load(path).duplicate()
		ogg.loop = set_name != "ending"
		sync.set_sync_stream(i, ogg)
	_streams[set_name] = sync
	return sync


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_follow_scene()
	_look -= real
	if _look <= 0.0:
		_look = 0.2
		_want = _measure()
	intensity = move_toward(intensity, minf(_want, ceiling), real * (RISE if _want > intensity else FALL))
	var hit := _on_beat()
	for i in 2:
		var on := i == _active
		_fades[i] = move_toward(_fades[i], 1.0 if on else 0.0, real / _fade_time)
		if on:
			for k in 4:
				var to := smoothstep(CURVES[k][0], CURVES[k][1], intensity)
				if to <= _gains[i][k]:
					_gains[i][k] = move_toward(_gains[i][k], to, real * 0.5)
				elif hit:
					_gains[i][k] = to
		elif _fades[i] <= 0.0 and _players[i].playing:
			_players[i].stop()
		if _players[i].playing:
			_write(i)
	_muffle_hold -= real
	var shut := _muffle_hold > 0.0 or get_tree().paused
	_muffle = move_toward(_muffle, 1.0 if shut else 0.0, real * (12.0 if shut else 1.6))
	_low.cutoff_hz = OPEN_HZ * pow(MUFFLED_HZ / OPEN_HZ, _muffle)


# True in the frame a beat falls (always, for a set without any).
func _on_beat() -> bool:
	if not BEATS.has(current) or not _players[_active].playing:
		return true
	var ahead := AudioServer.get_time_to_next_mix() + 0.02      # so that the pick is in it as well
	var now := int((_players[_active].get_playback_position() + ahead) / BEATS[current])
	var fell := now != _beat
	_beat = now
	return fell


func _write(i: int) -> void:
	var sync := _players[i].stream as AudioStreamSynchronized
	if sync == null:
		return
	for k in sync.stream_count:
		var loud: float = _gains[i][k]
		if sync.stream_count == STEMS.size():
			loud *= MIX[k] * (lerpf(1.0, BED_UNDER_RIFF, _gains[i][2]) if k == 0 else 1.0)
		sync.set_sync_stream_volume(k, linear_to_db(maxf(loud, 0.0001)))
	_players[i].volume_db = linear_to_db(maxf(_fades[i], 0.0001))


# A new scene brings its own set.
func _follow_scene() -> void:
	var scene := get_tree().current_scene
	if scene == _scene or scene == null:
		return
	_scene = scene
	_floors.clear()
	_want = 0.0
	var id := scene.scene_file_path.get_file().get_basename()
	if PLACES.has(id):
		ceiling = PLACES[id][1]
		_home = PLACES[id][0]
		play(_home, 2.5)


# 0 = nobody about, 1 = as bad as it gets.
func _measure() -> float:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or player.get("is_dead") == true:
		return 0.0
	var least := 0.0
	for who in _floors.keys():
		if is_instance_valid(who):
			least = maxf(least, _floors[who])
		else:
			_floors.erase(who)
	var near := 0.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and e.get("is_dead") != true and e.is_visible_in_tree():
			var d: float = e.global_position.distance_to(player.global_position)
			if d < COMBAT_RANGE:
				near += 1.0 if d < COMBAT_RANGE * 0.6 else 0.6
	var boss := ""
	for b in get_tree().get_nodes_in_group("boss"):
		if b.get("is_dead") != true:
			boss = b.get_meta("boss_music", current)
			least = maxf(least, 0.8)
	if boss != "":
		play(boss, 0.4)
	elif current == "boss":
		play(_home, 4.0)
	if near <= 0.0:
		return least
	var out := 0.42 + 0.5 * minf(near / CROWD, 1.0)
	if player.get("current_health") != null and float(player.current_health) < 30.0:
		out += 0.2
	if player.get("is_raging") == true:
		out = 1.0
	return clampf(maxf(out, least), 0.0, 1.0)
