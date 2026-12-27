class_name Runner
extends Node3D
# You, nine years ago, on the way out. Only in the afterimage (after_image.gd): each time you blink
# he starts a few steps ahead of you and runs on along `route` until he fades. Follow him.

const TheOne := preload("res://scripts/story/the_one.gd")
const SPEED := 6.2

## Where he runs, in this node's space, on the floor.
@export var route: PackedVector3Array = []
@export var ahead := 3.0

var velocity := Vector3.ZERO         # his legs go by it (the_one.gd)
var _body: Node3D
var _mat: ShaderMaterial
var _at := 0.0                       # metres along the route
var _steps: AudioStreamPlayer3D
var _step := 0.0
var _was := false


func _ready() -> void:
	_mat = AfterImage.material(Color(0.55, 0.85, 1.0))
	_body = Node3D.new()
	add_child(_body)
	var man := TheOne.new()
	_body.add_child(man)
	man.position.y = 0.0
	man.walker = self
	for m: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _mat
	_steps = AudioStreamPlayer3D.new()
	_steps.stream = load("res://assets/sounds/footstep.mp3")
	_steps.unit_size = 7.0
	_steps.volume_db = -3.0
	_body.add_child(_steps)
	_body.visible = false


func _process(delta: float) -> void:
	var on := AfterImage.there() and route.size() > 1
	if on and not _was:
		_at = _nearest(get_tree().get_first_node_in_group("player").global_position) + ahead
	_was = on
	_body.visible = on and _at < _length() - 0.05
	if not _body.visible:
		return
	var from := _point(_at)
	if not Blink.shut:
		_at += SPEED * delta
	var to := _point(_at)
	var way := _point(_at + 0.3) - _point(_at - 0.3)
	velocity = (to - from) / maxf(delta, 0.0001) if not Blink.shut else way.normalized() * SPEED
	_body.position = to
	if Vector2(way.x, way.z).length() > 0.01:
		_body.rotation.y = atan2(-way.x, -way.z)
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		AfterImage.show_on(m, _mat)
	_step -= delta
	if _step <= 0.0 and velocity.length() > 1.0 and not Blink.shut:
		_step = 0.27
		_steps.pitch_scale = randf_range(0.7, 0.85)
		_steps.play()


func _length() -> float:
	var l := 0.0
	for i in range(1, route.size()):
		l += route[i].distance_to(route[i - 1])
	return l


func _point(at: float) -> Vector3:
	at = clampf(at, 0.0, _length())
	for i in range(1, route.size()):
		var d := route[i].distance_to(route[i - 1])
		if at <= d:
			return route[i - 1].lerp(route[i], at / maxf(d, 0.001))
		at -= d
	return route[-1]


func _nearest(world: Vector3) -> float:
	var p := to_local(world)
	var best := INF
	var out := 0.0
	var done := 0.0
	for i in range(1, route.size()):
		var c := Geometry3D.get_closest_point_to_segment(p, route[i - 1], route[i])
		if c.distance_to(p) < best:
			best = c.distance_to(p)
			out = done + c.distance_to(route[i - 1])
		done += route[i].distance_to(route[i - 1])
	return out
