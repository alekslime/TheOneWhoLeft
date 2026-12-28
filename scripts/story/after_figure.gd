@tool
class_name AfterFigure
extends Node3D
# Somebody who is only in the afterimage (space/after_image.gd): shut your eyes, look again, and there
# they are. `who` is a prisoner, or the Lodger. Faces +Z, origin on the floor. Shown whole in the editor.

const People := preload("res://scripts/kit/kit_people.gd")
const Lodger := preload("res://scripts/story/lodger_body.gd")

@export_enum("lodger", "prisoner") var who := "lodger":
	set(v):
		who = v
		_make()
## The Lodger: stand, walk, reach, lean, crouch, sit. A prisoner: sit, lie, slump.
@export var pose := "stand":
	set(v):
		pose = v
		_make()
## Turns to you, each time you blink.
@export var faces_you := false
## Is not there any more once you are this close (0 = stays).
@export var shy := 0.0
## Said the first time it is seen from this near (0 = never).
@export var lines: PackedStringArray = []
@export var heard_at := 0.0

var _mat: ShaderMaterial
var _meshes: Array = []
var _was := false
var _said := false


func _ready() -> void:
	_mat = AfterImage.material(Color(1.0, 0.42, 0.3) if who == "lodger" else Color(0.5, 0.9, 0.85))
	_make()


func _make() -> void:
	if _mat == null:
		return
	for m in _meshes:
		m.queue_free()
	_meshes.clear()
	var shapes: Array = []
	if who == "lodger" and Lodger.POSES.has(pose):
		shapes = [Lodger.make(pose)]
	elif who == "prisoner" and People.POSES.has(pose):
		shapes = People.make(pose)
	for s in shapes:
		var m := MeshInstance3D.new()
		m.mesh = s
		m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 1 if Engine.is_editor_hint() else AfterImage.BIT
		add_child(m, false, INTERNAL_MODE_FRONT)
		_meshes.append(m)
		if not Engine.is_editor_hint():
			var c := AfterImage.core(s)
			add_child(c, false, INTERNAL_MODE_FRONT)
			_meshes.append(c)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var on := AfterImage.there()
	if on:
		var cam := get_viewport().get_camera_3d()
		if cam and not _was:
			var to := cam.global_position - global_position
			if faces_you:
				rotation.y += angle_difference(global_rotation.y, atan2(to.x, to.z))
			visible = shy <= 0.0 or to.length() > shy
		if cam and not _said and heard_at > 0.0 and not Blink.shut and visible:
			var at := global_position + Vector3.UP * 1.2 - cam.global_position
			if at.length() < heard_at and (-cam.global_basis.z).dot(at.normalized()) > 0.85:
				_said = true
				var level := StoryLevel.of(self)
				if level:
					level.say(lines)
	_was = on
	for m in _meshes:
		AfterImage.show_on(m, _mat)


func checkpoint_state() -> Variant:
	return _said


func restore_checkpoint(was: Variant) -> void:
	_said = was
