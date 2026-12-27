class_name HiddenName
extends Node3D
# A name scratched where nobody looks. You only see it in the afterimage (after_image.gd): blink, find
# it, and keep your eyes on it for a moment. It is remembered for good (story_names.gd), and the ending
# has something to say about it. Close by there is a whisper. Faces +Z.

const Names := preload("res://scripts/story/story_names.gd")
const SCRAWL := preload("res://assets/font/DeadSecretary.ttf")
const REACH := 9.0
const HOLD := 0.7
const HEARD := 7.0

@export var who := ""

var _label: Label3D
var _trace: Label3D
var _seen := 0.0
var _whisper: AudioStreamPlayer3D
var found := false


func _ready() -> void:
	found = Names.has(who)
	_label = _text(Color(0.5, 1.0, 0.92))
	_label.layers = AfterImage.BIT
	_trace = _text(Color(0.55, 0.1, 0.07) if found else Color(0.5, 0.42, 0.38))
	_trace.modulate.a = 0.75 if found else 0.035          # found ones stay, and are red
	_trace.no_depth_test = false
	if not found:
		_whisper = AudioStreamPlayer3D.new()
		var s: AudioStreamOggVorbis = load("res://assets/sounds/arena/whisper.ogg").duplicate()
		s.loop = true
		_whisper.stream = s
		_whisper.max_distance = HEARD
		_whisper.unit_size = 1.6
		_whisper.volume_db = -3.0
		add_child(_whisper)
		_whisper.play()


func _text(c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = " ".join(Array(who.split(" ")).map(preload("res://menus/menu_kit.gd").ink))
	l.font = SCRAWL
	l.font_size = 180
	l.pixel_size = 0.0032
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.modulate = c
	l.position.z = 0.02
	l.rotation.z = 0.05 * (hash(who) % 5 - 2)
	add_child(l)
	return l


func _process(delta: float) -> void:
	if found:
		_label.visible = false
		return
	AfterImage.show_on(_label)
	_label.modulate.a = 1.0 if Blink.shut else smoothstep(0.0, 0.5, Blink.after)
	var cam := get_viewport().get_camera_3d()
	if cam == null or Blink.shut or Blink.after <= 0.05:
		_seen = 0.0
		return
	var to := global_position - cam.global_position
	var looking := to.length() < REACH and (-cam.global_basis.z).dot(to.normalized()) > 0.955 \
			and to.dot(global_basis.z) < 0.0 and _clear(cam.global_position)
	_seen = _seen + delta if looking else 0.0
	if _seen >= HOLD:
		_find()


func _clear(from: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, global_position + global_basis.z * 0.12)
	var p := get_tree().get_first_node_in_group("player")
	if p:
		q.exclude = [p.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _find() -> void:
	found = true
	Names.add(who)
	_whisper.stop()
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/sounds/made/name.ogg")
	a.volume_db = -3.0
	add_child(a)
	a.play()
	_trace.modulate = Color(0.75, 0.12, 0.08, 0.0)
	create_tween().tween_property(_trace, "modulate:a", 0.8, 1.6)
	var level := StoryLevel.of(self)
	if level:
		level.ui.note("%s     %d OF %d" % [who, Names.count(), Names.ALL.size()], 4.0)
