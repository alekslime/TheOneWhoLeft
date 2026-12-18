extends Node3D
# The sound of the House. The evening outside is a real recording of wind and birds
# (assets/sounds/house/evening.ogg); the rest are the arena's own sounds, used sparsely.

const SOUNDS := {
	"creak": ["arena/creak", 0.0, 0.9],
	"slam": ["arena/door_seal", 2.0, 1.25],
	"whisper": ["arena/whisper", 2.0, 0.9],
	"groan": ["arena/groan", 4.0, 0.6],
	"unlock": ["house/unlock", 6.0, 1.0],
	"rumble": ["arena/rumble_far", 4.0, 0.8],
}

var _outside: AudioStreamPlayer
var _house: AudioStreamPlayer


func _ready() -> void:
	_outside = _loop(load("res://assets/sounds/house/evening.ogg"), -6.0)
	_house = _loop(load("res://assets/sounds/arena/amb_corridor.ogg"), -60.0)


func _loop(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if stream is AudioStreamOggVorbis:
		stream = stream.duplicate()      # our own copy, so the loop flag stays ours
		stream.loop = true
	p.stream = stream
	p.volume_db = db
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

