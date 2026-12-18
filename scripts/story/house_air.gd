extends Node3D
# The sound of the House. The evening outside (wind and birds) is made in code; the rest are the
# arena's own sounds, used sparsely.

const RATE := 11025
const SOUNDS := {
	"creak": ["arena/creak", 0.0, 0.9],
	"slam": ["arena/door_seal", 2.0, 1.25],
	"whisper": ["arena/whisper", 2.0, 0.9],
	"groan": ["arena/groan", 4.0, 0.6],
	"unlock": ["house/unlock", 6.0, 1.0],
	"rumble": ["arena/rumble_far", 4.0, 0.8],
}

static var _evening: AudioStreamWAV

var _outside: AudioStreamPlayer
var _house: AudioStreamPlayer


func _ready() -> void:
	if _evening == null:
		_evening = _make_evening()
	_outside = _loop(_evening, -8.0)
	_house = _loop(load("res://assets/sounds/arena/amb_corridor.ogg"), -60.0)


func _loop(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.finished.connect(p.play)           # for sounds that don't loop by themselves
	add_child(p)
	p.play()
	return p


# The door is shut: no more birds.
func go_quiet() -> void:
	create_tween().tween_property(_outside, "volume_db", -70.0, 0.5)
	create_tween().tween_property(_house, "volume_db", -10.0, 7.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)


func play(id: String, at: Vector3) -> void:
	var s: Array = SOUNDS[id]
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/%s.ogg" % s[0])
	p.volume_db = s[1]
	p.pitch_scale = s[2]
	p.unit_size = 8.0
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)


# Twelve seconds of wind in grass, with a few birds far off.
static func _make_evening() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var count := RATE * 12
	var wave := PackedFloat32Array()
	wave.resize(count)
	var low := 0.0
	var soft := 0.0
	for i in count:
		var x := float(i) / count                    # whole turns, so it loops without a seam
		var gust := 0.55 + 0.3 * sin(TAU * x * 2.0) + 0.15 * sin(TAU * x * 5.0 + 1.0)
		low += ((rng.randf() * 2.0 - 1.0) - low) * 0.18
		soft += (low - soft) * 0.35
		wave[i] = soft * gust * 0.5
	for bird in 11:
		var start := int(rng.randf_range(0.02, 0.9) * count)
		var base := rng.randf_range(2100.0, 3300.0)
		var loud := rng.randf_range(0.02, 0.07)
		for note in rng.randi_range(2, 5):
			var long := int(RATE * rng.randf_range(0.05, 0.12))
			var bend := rng.randf_range(-700.0, 900.0)
			var phase := 0.0
			for i in long:
				var k := start + i
				if k >= count:
					break
				var t := float(i) / long
				phase += (base + bend * t) / RATE
				wave[k] += sin(TAU * phase) * sin(PI * t) * loud
			start += long + int(RATE * rng.randf_range(0.03, 0.12))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave[i], -1.0, 1.0) * 30000.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.loop_end = count
	out.data = data
	return out
