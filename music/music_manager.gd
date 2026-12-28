extends Node
# The score (tools/audio/score.py makes it; assets/music/). An autoload.
#
# Every place has a set: five stems of the same length that always play together, in step
# (AudioStreamSynchronized), and are let in one after the other as it gets worse:
#   bed      always. Dread.
#   pulse    an engine far below: somebody is in here with you, or you are being looked for
#   rhythm   drums, and   riff   guitars: they want you dead
#   rage     both feet and the saucer: a crowd, rage, hardly any health left, or you are killing fast
# They never fade in: they wait for the next beat and hit it. When the last one falls the band stops
# dead on the beat and one chord is left to ring.
#
# THE OTHER SIDE. Eyes shut is under water (depth 1): the world and the music sink, slow down and
# lose everything bright, only the engine still comes through, and something is heard that is not
# there with the eyes open (the bus "Under", which nothing muffles). The afterimage is the way back up.
#   Master <- World (every sound of the game), Music, Under
#
# Which set plays follows the scene by itself (PLACES). A level can change it: play("boss"), and
# at_least(0.8, self) keeps the music up for a fight that has no enemies in it (the Hostess).
#
# ONE SHORT: the tune in all of it lacks its last note until the ending. See score.py.

const DIR := "res://assets/music/"
const BUS := "Music"
const STEMS := ["bed", "pulse", "rhythm", "riff", "rage"]
const RIFF := 3
const SETS := {                       # name -> how many stems, and its lowest note (semitones over C)
	"hell": [5, 0], "forge": [5, 3], "boss": [5, 4], "heaven": [5, 4], "guest": [5, 4], "blind": [5, -1], "dark": [5, -3],
	"title": [1, 0], "ending": [1, 0],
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
const CURVES := [[-1.0, 0.0], [0.06, 0.14], [0.2, 0.4], [0.28, 0.45], [0.66, 0.86]]
const DROWNED := [1.0, 1.0, 0.35, 0.3, 0.5]      # what is left of each with the eyes shut
const BED_UNDER_RIFF := 0.35         # the bed makes way for it, so that there is nothing between two chugs
# Seconds between two beats, where the band may come in (score.py).
const BEATS := {"hell": 60.0 / 140.0, "forge": 60.0 / 112.0, "boss": 60.0 / 164.0, "heaven": 60.0 / 96.0, "guest": 60.0 / 104.0,
	"blind": 0.5, "dark": 0.5}
const COMBAT_RANGE := 26.0
const HEARD := 48.0                   # an enemy this far off already wakes the engine
const RISE := 1.1                     # intensity per second
const FALL := 0.16
const CROWD := 7.0                    # this many enemies close by is as bad as it gets
const OPEN_HZ := 20500.0
const MUFFLED_HZ := 420.0
const WATER := 4                      # effects on World and on Music that are only on under water
const WORLD_HZ := 520.0               # the guns and the steps, as they are heard from under water
const SINK := 0.16                    # the music runs this much slower at the bottom
const HEAT_KILL := 0.09               # every kill makes it worse for a while
const HEAT_FALL := 0.045              # per second

var current := ""
var intensity := 0.0
var ceiling := 1.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _gains := [[0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0]]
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
var depth := 0.0                      # 0 = here, 1 = the other side
var _heat := 0.0
var _fight := 0.0                     # how bad this one got, until it is won
var _quiet := 0.0                     # seconds without anybody
var _world: Array[AudioEffect] = []   # what the water does to World and to Music
var _under: AudioStreamPlayer
var _won: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for i in 2:
		_players.append(_player(BUS))
	_won = _player(BUS)
	_won.stream = load(DIR + "won.ogg")
	_under = _player("Under")
	var deep: AudioStreamOggVorbis = load(DIR + "under.ogg").duplicate()
	deep.loop = true
	_under.stream = deep
	GameManager.kill_event.connect(func(_i): _heat = minf(_heat + HEAT_KILL, 0.4))


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# A bus can only send to one on its left, so these three go in right after Master, and everything that
# sent to Master sends to World from now on. So does every player that is made without a bus.
func _make_buses() -> void:
	for i in 3:
		var bus: String = ["World", BUS, "Under"][i]
		AudioServer.add_bus(i + 1)
		AudioServer.set_bus_name(i + 1, bus)
		AudioServer.set_bus_send(i + 1, "Master")
	for i in range(4, AudioServer.bus_count):
		if AudioServer.get_bus_send(i) == &"Master":
			AudioServer.set_bus_send(i, "World")
	get_tree().node_added.connect(_route)
	for p in get_tree().root.find_children("*", "", true, false):
		_route(p)
	for bus in ["World", BUS]:
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = OPEN_HZ
		low.resonance = 0.6
		var sway := AudioEffectChorus.new()          # the surface, moving
		sway.voice_count = 2
		sway.dry = 0.7
		sway.wet = 0.6
		for v in 2:
			sway.set_voice_rate_hz(v, 0.35 + 0.3 * v)
			sway.set_voice_depth_ms(v, 5.0)
			sway.set_voice_cutoff_hz(v, 1200.0)
		var hall := AudioEffectReverb.new()
		hall.room_size = 0.95
		hall.damping = 0.9
		hall.wet = 0.35
		hall.dry = 0.8
		var at := AudioServer.get_bus_index(bus)
		for fx in [low, sway, hall]:
			_world.append(fx)
			AudioServer.add_bus_effect(at, fx)
		var level := AudioEffectHighPassFilter.new()     # a long reverb here leans to one side by a third
		level.cutoff_hz = 28.0
		AudioServer.add_bus_effect(at, level)
		if bus == BUS:
			var lid := AudioEffectHardLimiter.new()      # five stems at once
			lid.ceiling_db = -1.0
			AudioServer.add_bus_effect(at, lid)
	_low = _world[3]
	_wet(false)


func _route(n: Node) -> void:
	if (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D) and n.bus == &"Master":
		n.bus = &"World"


# The water is switched off while there is none.
func _wet(on: bool) -> void:
	for bus in ["World", BUS]:
		var at := AudioServer.get_bus_index(bus)
		for i in WATER:
			AudioServer.set_bus_effect_enabled(at, i, on)


# Which set plays from now on; "" is silence. The scene's own comes back with the next scene.
func play(set_name: String, seconds := 1.5) -> void:
	if set_name == current:
		return
	current = set_name
	_active = 1 - _active
	var p := _players[_active]
	_fades[_active] = 0.0
	_gains[_active] = [1.0, 0.0, 0.0, 0.0, 0.0]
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
	_heat = maxf(_heat - real * HEAT_FALL, 0.0)
	_sink(real)
	var hit := _on_beat()
	if hit:
		_finish()
	for i in 2:
		var on := i == _active
		_fades[i] = move_toward(_fades[i], 1.0 if on else 0.0, real / _fade_time)
		if on:
			for k in STEMS.size():
				var to := smoothstep(CURVES[k][0], CURVES[k][1], intensity)
				if to <= _gains[i][k]:
					_gains[i][k] = move_toward(_gains[i][k], to, real * 0.5)
				elif hit:
					_gains[i][k] = to
		elif _fades[i] <= 0.0 and _players[i].playing:
			_players[i].stop()
		if _players[i].playing:
			_write(i)


# How deep we are. Down at once, up slowly: the afterimage is still half the other side.
func _sink(real: float) -> void:
	_muffle_hold -= real
	var to := 0.0
	if Blink.shut:
		to = 1.0
	elif Blink.after > 0.0:
		to = 0.5 * Blink.after
	depth = move_toward(depth, to, real * (9.0 if to > depth else 1.4))
	var shut := _muffle_hold > 0.0 or get_tree().paused
	_muffle = move_toward(_muffle, 1.0 if shut else 0.0, real * (12.0 if shut else 1.6))
	var wet := depth > 0.002 or _muffle > 0.002
	if wet != AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(BUS), 0):
		_wet(wet)
	if wet:
		_low.cutoff_hz = OPEN_HZ * pow(MUFFLED_HZ / OPEN_HZ, maxf(depth, _muffle))
		_world[0].cutoff_hz = OPEN_HZ * pow(WORLD_HZ / OPEN_HZ, depth)
		for i in [1, 4]:
			_world[i].wet = 0.6 * depth
		for i in [2, 5]:
			_world[i].wet = 0.35 * depth
	# Tape in water: slower, and never quite steady. All stems are one stream, so they stay together.
	var sway := sin(Time.get_ticks_msec() * 0.0021) * 0.018 + sin(Time.get_ticks_msec() * 0.0053) * 0.008
	for p in _players:
		p.pitch_scale = 1.0 - depth * (SINK + sway)
	if depth > 0.01 and not _under.playing:
		_under.play(randf() * _under.stream.get_length())
	elif depth <= 0.01 and _under.playing:
		_under.stop()
	_under.volume_db = linear_to_db(maxf(sqrt(depth), 0.0001))


# On a beat: is it over? Then nobody plays on.
func _finish() -> void:
	if _fight < 0.4 or _quiet < 0.9:
		return
	_fight = 0.0
	_heat = 0.0
	intensity = 0.0
	_want = 0.0
	if not BEATS.has(current):
		return
	for k in range(1, STEMS.size()):
		_gains[_active][k] = 0.0
	_won.pitch_scale = pow(2.0, SETS[current][1] / 12.0)
	_won.play()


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
			loud *= lerpf(1.0, DROWNED[k], depth) * (lerpf(1.0, BED_UNDER_RIFF, _gains[i][RIFF] * (1.0 - depth)) if k == 0 else 1.0)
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
	_heat = 0.0
	_fight = 0.0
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
	var far := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and e.get("is_dead") != true and e.is_visible_in_tree():
			var d: float = e.global_position.distance_to(player.global_position)
			far = far or d < HEARD
			if d < COMBAT_RANGE:
				near += 1.0 if d < COMBAT_RANGE * 0.6 else 0.6
	for f in get_tree().get_nodes_in_group("encounters"):
		if f.running:                     # between two of them it is not over
			far = true
			least = maxf(least, 0.2 if _fight < 0.4 else 0.45)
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
		_quiet = _quiet + 0.2 if least < 0.4 else 0.0
		return maxf(least, 0.15 if far else 0.0)
	_quiet = 0.0
	var out := 0.42 + 0.5 * minf(near / CROWD, 1.0) + _heat
	if player.get("current_health") != null and float(player.current_health) < 30.0:
		out += 0.2
	if player.get("is_raging") == true:
		out = 1.0
	out = clampf(maxf(out, least), 0.0, 1.0)
	_fight = maxf(_fight, minf(out, ceiling))
	return out
