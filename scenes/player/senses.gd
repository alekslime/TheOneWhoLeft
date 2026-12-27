extends Node
# What your own body sounds and looks like: dashing, sliding, landing, being hurt, and nearly dying.
# Added to the player by player.gd, which calls in. Sounds: assets/sounds/made (tools/audio/sfx.py).

const Marks := preload("res://ui/hud/hurt_marks.gd")
const LOW := 0.3                     # below this much health the heart is all you hear

var _player: CharacterBody3D
var _marks: Control
var _slide: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _beat := 0.0


func _ready() -> void:
	_player = get_parent()
	_slide = _voice("slide", -9.0)
	if _slide.stream:
		_slide.stream = _slide.stream.duplicate()
		_slide.stream.loop = true
	_heart = _voice("heartbeat", -3.0)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_marks = Marks.new()
	_marks.player = _player
	layer.add_child(_marks)


func _voice(file: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/sounds/made/%s.ogg" % file)
	p.volume_db = db
	add_child(p)
	return p


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	if _slide.playing:
		var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
		_slide.pitch_scale = clampf(0.6 + speed / 22.0, 0.6, 1.5)
	var left: float = _player.current_health / _player.max_health
	if _player.is_dead or left > LOW or left <= 0.0:
		_beat = 0.0
		return
	_beat -= real
	if _beat <= 0.0:
		_beat = lerpf(0.55, 1.05, left / LOW)
		_heart.volume_db = lerpf(0.0, -9.0, left / LOW)
		_heart.play()


func _play(kind: String, db: float, pitch := 1.0) -> void:
	if GameManager.juice:
		GameManager.juice.play(kind, db, pitch, 0.06)


func hurt(amount: float, from: Vector3) -> void:
	if from.is_finite():
		_marks.add(from, clampf(amount / 25.0, 0.35, 1.0))
	if amount >= 24.0:
		MusicManager.muffle(0.35)


func dash() -> void:
	_play("dash", -3.0)


func jump() -> void:
	_play("jump", -4.0)


func land() -> void:
	_play("land", -6.0)


func slam() -> void:
	_play("slam", 0.0)


func slide(on: bool) -> void:
	if on:
		_slide.play()
	else:
		_slide.stop()
