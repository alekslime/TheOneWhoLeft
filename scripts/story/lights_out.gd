class_name LightsOut
extends Area3D
# Walk in, and every lamp in `lamps` (a node: everything under it) goes out, one after another, from
# the furthest to the nearest.

@export var lamps: Node3D
@export var lines: PackedStringArray = []
@export var every := 0.45

var done := false


func _ready() -> void:
	monitorable = false
	body_entered.connect(func(b): if b.is_in_group("player"): go())


func go() -> void:
	if done:
		return
	done = true
	var at := (get_tree().get_first_node_in_group("player") as Node3D).global_position
	var all: Array = lamps.get_children().filter(func(n): return n is Node3D)
	all.sort_custom(func(a, b): return a.global_position.distance_to(at) > b.global_position.distance_to(at))
	for n: Node3D in all:
		_clunk(n)
		await get_tree().create_timer(every, false).timeout
		if not is_inside_tree():
			return
	var level := StoryLevel.of(self)
	if level:
		level.say(lines)


func _clunk(n: Node3D) -> void:
	n.visible = false
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/made/lights_out.ogg")
	p.unit_size = 12.0
	add_child(p)
	p.global_position = n.global_position
	p.play()
	p.finished.connect(p.queue_free)


func checkpoint_state() -> Variant:
	return done


func restore_checkpoint(was: Variant) -> void:
	done = was
	if done:
		for n in lamps.get_children():
			if n is Node3D:
				n.visible = false
