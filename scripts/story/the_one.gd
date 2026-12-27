extends Node3D
# You: a long coat, a hat, no face. The player never sees this body directly, only through
# portals (it is on the render layer that portal_view.gd keeps for it). Child of the player.

const Cellar := preload("res://scripts/cellar_arena.gd")
const Portals := preload("res://scripts/space/portal_view.gd")

var walker: Node = null               # whose velocity moves the legs (the player, or runner.gd)
var _legs: Array = []
var _walk := 0.0


func _ready() -> void:
	position.y = -0.9                    # the player's origin is at the hip
	# In a level without portals nothing else keeps the body out of your own sight.
	if walker == null:
		walker = get_parent()
	var eyes := walker.get_node_or_null("Head/Camera3D") as Camera3D
	if eyes:
		eyes.cull_mask &= ~Portals.BODY_BIT
	var coat := _mat(Color(0.24, 0.19, 0.15))
	var skin := _mat(Color(0.5, 0.42, 0.34))
	_part(Cellar._lathe([Vector2(0.27, 0.42), Vector2(0.23, 0.8), Vector2(0.19, 1.05), Vector2(0.24, 1.35), Vector2(0.23, 1.46), Vector2(0.08, 1.54), Vector2(0.0, 1.55)], 10, []), coat, Vector3.ZERO, Vector3(1, 1, 0.7))
	_part(Cellar._lathe([Vector2(0.0, 1.5), Vector2(0.07, 1.53), Vector2(0.1, 1.62), Vector2(0.095, 1.72), Vector2(0.0, 1.8)], 10, []), skin)
	_part(Cellar._lathe([Vector2(0.0, 1.71), Vector2(0.2, 1.71), Vector2(0.2, 1.735), Vector2(0.11, 1.74), Vector2(0.1, 1.86), Vector2(0.0, 1.87)], 12, []), coat)
	for s in [-1.0, 1.0]:
		var arm := _part(Cellar._lathe([Vector2(0.0, -0.68), Vector2(0.045, -0.66), Vector2(0.05, -0.3), Vector2(0.07, 0.0), Vector2(0.0, 0.04)], 7, []), coat, Vector3(s * 0.25, 1.42, 0))
		arm.rotation = Vector3(0.9 if s > 0 else 0.1, 0, s * 0.1)          # the right one holds the gun out
		var leg := _part(Cellar._lathe([Vector2(0.0, -0.8), Vector2(0.06, -0.8), Vector2(0.055, -0.4), Vector2(0.08, 0.0), Vector2(0.0, 0.02)], 7, []), coat, Vector3(s * 0.1, 0.8, 0))
		_legs.append(leg)


func _process(delta: float) -> void:
	var v: Vector3 = walker.get("velocity") if walker.get("velocity") != null else Vector3.ZERO
	_walk += v.length() * delta * 2.2
	var swing := sin(_walk) * minf(v.length() * 0.12, 0.6)
	_legs[0].rotation.x = swing
	_legs[1].rotation.x = -swing


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _part(mesh: Mesh, mat: Material, at := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	mi.layers = Portals.BODY_BIT
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
