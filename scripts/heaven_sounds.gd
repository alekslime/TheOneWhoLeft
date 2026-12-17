extends RefCounted
# The wheel's voice. Made in code the first time it is needed, so there are no sound files.

const RATE := 11025

static var _made: Dictionary = {}


static func get_sound(kind: String) -> AudioStreamWAV:
	if not _made.has(kind):
		match kind:
			"groan": _made[kind] = _make(2.2, _groan)
			"charge": _made[kind] = _make(1.25, _charge)
			"beam": _made[kind] = _make(0.7, _beam)
			"shatter": _made[kind] = _make(1.4, _shatter)
			"heart": _made[kind] = _make(0.55, _heart)
	return _made[kind]


static func _make(seconds: float, voice: Callable) -> AudioStreamWAV:
	var count := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var edge := minf(minf(t / 0.005, (seconds - t) / 0.03), 1.0)      # no clicks
		data.encode_s16(i * 2, int(clampf(voice.call(t, t / seconds) * edge, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


# t = seconds, x = 0..1 through the sound.

static func _groan(t: float, x: float) -> float:
	var f := 46.0 + 9.0 * sin(t * 2.1)
	var s := 0.0
	for k in [1.0, 2.02, 3.01, 4.97]:
		s += sin(TAU * f * k * t + sin(t * 5.0 * k)) / k
	return tanh(s * 1.6) * sin(PI * x) * 0.8


static func _charge(t: float, x: float) -> float:
	var f := 240.0 + 520.0 * x * x
	return (sin(TAU * f * t) + 0.5 * sin(TAU * f * 1.5 * t)) * x * x * 0.4 * (0.7 + 0.3 * sin(t * 90.0))


static func _beam(t: float, x: float) -> float:
	var saw := fmod(t * (150.0 - 70.0 * x), 1.0) * 2.0 - 1.0
	return tanh((saw + (randf() * 2.0 - 1.0) * 0.9 + sin(TAU * 52.0 * t) * 1.4) * 1.5) * exp(-x * 5.0)


static func _shatter(t: float, x: float) -> float:
	var crack := (randf() * 2.0 - 1.0) * exp(-x * 6.0)
	var grit := (randf() * 2.0 - 1.0) * exp(-x * 3.0) * (1.0 if sin(t * 61.0) * sin(t * 37.0) > 0.35 else 0.0)
	var bell := (sin(TAU * 523.0 * t) + sin(TAU * 787.0 * t) * 0.7 + sin(TAU * 1180.0 * t) * 0.4) * exp(-x * 4.0) * 0.28
	return crack * 0.8 + grit * 0.6 + bell + sin(TAU * 44.0 * t) * exp(-x * 5.0) * 0.6


static func _heart(t: float, _x: float) -> float:
	var one := sin(TAU * 48.0 * t) * exp(-t * 18.0)
	var two := sin(TAU * 42.0 * (t - 0.2)) * exp(-(t - 0.2) * 16.0) * 0.7 if t > 0.2 else 0.0
	return tanh((one + two) * 2.4)
