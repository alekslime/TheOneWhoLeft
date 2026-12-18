@tool
class_name KitDoor
extends KitBlock
# A slab that slides up out of the way. Encounters close and open the doors they are given; a
# LevelExit, a button or code can call open() and close() too.

@export var start_open := false
@export var seconds := 1.1

var is_open := false

var _home := Vector3.ZERO
var _tween: Tween


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_home = position
	if start_open:
		is_open = true
		position = _up()
		_shape.disabled = true


func open() -> void:
	if not is_open:
		is_open = true
		_slide(_up(), "door_open")


func close() -> void:
	if is_open:
		is_open = false
		_slide(_home, "door_seal")


func _up() -> Vector3:
	return _home + basis.y * (size.y - 0.05)


func _slide(to: Vector3, sound: String) -> void:
	if _tween:
		_tween.kill()
	_shape.set_deferred("disabled", is_open)     # solid again at once when it closes
	_tween = create_tween()
	_tween.tween_property(self, "position", to, seconds if is_open else seconds * 0.4).set_trans(Tween.TRANS_QUAD)
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/arena/%s.ogg" % sound)
	p.unit_size = 12.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return is_open


func restore_checkpoint(was_open: Variant) -> void:
	is_open = was_open
	position = _up() if is_open else _home
	_shape.disabled = is_open
