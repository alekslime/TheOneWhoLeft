class_name FollowHim
extends Node3D
# A room with several dark doors that all lead back into it. The way on is through the right ones in
# the right order, and only the man in the afterimage (runner.gd) knows it.

@export var doors: Array[LoopTrigger] = []
## Which door, each time.
@export var order: PackedInt32Array = [2, 0, 1]
## Where every door leads until then, and where the last right one does.
@export var back_in: Node3D
@export var onward: Node3D
@export var runner: Runner
## Where he starts, in the runner's space. From there he goes through the right door.
@export var start := Vector3(0, 0, 4)
@export var right_lines: PackedStringArray = []
@export var wrong_lines: PackedStringArray = []

var step := 0
var _wrongs := 0


func _ready() -> void:
	for i in doors.size():
		doors[i].looped.connect(func(_n): _through(i))
	_point_the_way()


func _point_the_way() -> void:
	var done := step >= order.size()
	for i in doors.size():
		doors[i].target = onward if not done and step == order.size() - 1 and i == order[step] else back_in
	if done:
		return
	var door := runner.to_local(doors[order[step]].global_position)
	door.y = 0.0
	runner.route = PackedVector3Array([start, start.lerp(door + Vector3(0, 0, 5), 0.6), door + Vector3(0, 0, 3.0), door])


func _through(i: int) -> void:
	var level := StoryLevel.of(self)
	if step < order.size() and i == order[step]:
		if level and step < right_lines.size():
			level.say([right_lines[step]])
		step += 1
	else:
		if level and _wrongs < wrong_lines.size():
			level.say([wrong_lines[_wrongs]])
		_wrongs += 1
		step = 0
	SpaceFX.jolt(self, 0.35)
	_point_the_way.call_deferred()


func checkpoint_state() -> Variant:
	return step


func restore_checkpoint(was: Variant) -> void:
	step = was
	_point_the_way()
