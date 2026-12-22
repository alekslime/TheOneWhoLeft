@tool
class_name PowerSwitch
extends Node3D
# A lever in a box on the wall. Walk up to it and it is thrown: the bulb on it burns, `thrown`
# fires, and `starts` (a fight) begins. A Breaker counts them.
#
# The origin sits on the wall, the box sticks out along +Z and the lever swings down. It works on any
# wall, floor or ceiling, the right way up for whoever can reach it.

signal thrown

const Materials := preload("res://scripts/kit/kit_materials.gd")
const LIT := Color(1.0, 0.32, 0.12)

## Begins when it is thrown.
@export var starts: Encounter
## Said when it is thrown.
@export var lines: PackedStringArray = []
## How close you have to come.
@export var reach := 1.8

var on := false

var _lever: Node3D
var _bulb: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = reach
	shape.shape = s
	area.add_child(shape)
	area.position = Vector3(0, 0, 0.6)
	add_child(area)
	area.body_entered.connect(func(b: Node3D): if b.is_in_group("player"): throw())


func _build() -> void:
	for c in get_children(true):
		if c.has_meta("kit"):
			c.free()
	var box := _box(Vector3(0.6, 0.9, 0.3), Vector3(0, 0, 0.15), Materials.surface("steel"))
	add_child(box)
	_add(_box(Vector3(0.7, 0.08, 0.34), Vector3(0, 0.49, 0.17), Materials.surface("rust")))
	_add(_box(Vector3(0.7, 0.08, 0.34), Vector3(0, -0.49, 0.17), Materials.surface("rust")))
	_lever = Node3D.new()
	_lever.position = Vector3(0, 0, 0.32)
	_add(_lever)
	var arm := _box(Vector3(0.07, 0.5, 0.07), Vector3(0, 0.25, 0), Materials.surface("steel"))
	arm.set_meta("kit", false)
	_lever.add_child(arm)
	var grip := _box(Vector3(0.18, 0.1, 0.1), Vector3(0, 0.5, 0), Materials.surface("bone"))
	grip.set_meta("kit", false)
	_lever.add_child(grip)
	_bulb = StandardMaterial3D.new()
	_bulb.emission_enabled = true
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	bulb.mesh = sphere
	bulb.material_override = _bulb
	bulb.position = Vector3(0, 0.62, 0.2)
	_add(bulb)
	_light = OmniLight3D.new()
	_light.light_color = LIT
	_light.omni_range = 4.0
	_light.position = Vector3(0, 0.62, 0.5)
	_add(_light)
	_show()


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.set_meta("kit", true)
	return mi


func _add(n: Node3D) -> void:
	n.set_meta("kit", true)
	add_child(n)


func _show() -> void:
	_lever.rotation.x = deg_to_rad(150.0 if on else 30.0)
	_bulb.albedo_color = LIT if on else Color(0.15, 0.03, 0.02)
	_bulb.emission = LIT if on else Color(0.05, 0.0, 0.0)
	_bulb.emission_energy_multiplier = 4.0 if on else 0.5
	_light.light_energy = 1.6 if on else 0.0
	_light.visible = on


func throw() -> void:
	if on:
		return
	on = true
	var t := create_tween()
	t.tween_property(_lever, "rotation:x", deg_to_rad(150.0), 0.25).set_trans(Tween.TRANS_BACK)
	_show()
	_lever.rotation.x = deg_to_rad(30.0)
	var level := StoryLevel.of(self)
	if level and not lines.is_empty():
		level.say(lines)
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/sounds/arena/door_seal.ogg")
	p.unit_size = 10.0
	p.pitch_scale = 1.6
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	SpaceFX.jolt(self, 0.25)
	thrown.emit()
	if starts:
		starts.start()


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return on


func restore_checkpoint(was_on: Variant) -> void:
	on = was_on
	_show()
