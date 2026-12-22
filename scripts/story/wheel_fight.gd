class_name WheelFight
extends Node3D
# The wheel of eyes (heaven_wheel.gd) in a story level. It hangs over this node and watches; the
# trigger wakes it. Each Encounter child is called in as a ring breaks. Put the node on the
# floor (y = 0) in the middle of a round room about 30 m in radius and 20 m high.

signal won

const Wheel := preload("res://scripts/heaven_wheel.gd")

@export var trigger: Area3D
@export var lock: Array[KitDoor] = []
@export var reward: Array[KitDoor] = []
@export var strength := 1.0
@export var ring_lines: PackedStringArray = ["It cannot see you. Shoot the heart.", "One ring left. Now it is afraid.", "One ring blind. It opens the next."]
@export var after_lines: PackedStringArray = ["The Wheel is blind.", "Listen. Every door in Hell is opening."]

var wheel: Node3D
var _calls: Array = []


func _ready() -> void:
	var unseen := Node3D.new()          # the wheel also makes copies for Heaven's reflecting floor
	unseen.visible = false
	add_child(unseen)
	wheel = Wheel.new()
	wheel.player = get_tree().get_first_node_in_group("player")
	add_child(wheel)
	wheel.build(unseen, 1)
	wheel.ring_broken.connect(_on_ring_broken)
	wheel.died.connect(_on_died)
	_calls = find_children("*", "Encounter", false)
	for f: Encounter in _calls:
		f.checkpoint = false
	wheel.warm_up()
	trigger.body_entered.connect(func(body): if body.is_in_group("player"): start())


func start() -> void:
	if wheel.state != Wheel.State.WATCHING:
		return
	for d in lock:
		d.close()
	wheel.wake(strength)
	add_to_group("fight")              # full speed and red light (story/pace.gd)
	StoryLevel.of(self).say(["Put out its eyes."])


func _on_ring_broken(left: int) -> void:
	StoryLevel.of(self).say([ring_lines[left]])
	if not _calls.is_empty():
		_calls.pop_front().start()


func _on_died() -> void:
	remove_from_group("fight")
	await get_tree().create_timer(4.0, false).timeout
	StoryLevel.of(self).say(after_lines)
	for d in lock + reward:
		d.open()
	won.emit()
