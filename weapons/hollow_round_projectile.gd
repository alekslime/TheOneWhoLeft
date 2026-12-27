extends Node3D
# THE HOLLOW ROUND's shell: a small piece of nothing. It flies straight (through portals too), sticks
# to the first thing it meets, leans everything near toward itself for FUSE seconds, and then closes.
# E closes every shell you have out, wherever it is (hollow_round.gd).

const FUSE := 0.95
const PULL_RADIUS := 11.0
const BLAST_RADIUS := 8.5
const FULL_RADIUS := 3.0             # full damage inside this, fading to EDGE at the blast radius
const EDGE := 0.35
const LIFETIME := 5.0
const HOLE := preload("res://weapons/hole.gdshader")

var speed := 38.0
var damage := 65.0
var direction := Vector3.ZERO
var embedded := false
var player_node: Node3D = null

var _age := 0.0
var _fuse := FUSE
var _done := false
var _stuck_to: Node3D = null
var _stuck_at := Vector3.ZERO
var _lens: MeshInstance3D
var _lens_mat: ShaderMaterial
var _hum: AudioStreamPlayer3D

@onready var mesh: MeshInstance3D = $MeshInstance3D


func setup(dir: Vector3, dmg: float, p_node: Node3D) -> void:
	direction = dir.normalized()
	damage = dmg
	player_node = p_node


func _ready() -> void:
	add_to_group("hollow_shell")
	_lens = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 12
	_lens.mesh = ball
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = HOLE
	_lens.material_override = _lens_mat
	_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lens.scale = Vector3.ONE * 0.4
	add_child(_lens)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if embedded:
		_burn(delta)
		return
	if _age > LIFETIME:
		close()
		return
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + direction * speed * delta)
	if player_node:
		query.exclude = [player_node.get_rid()]
	var hit := Portal.cast(get_world_3d().direct_space_state, query)
	if hit.is_empty():
		close()
		return
	direction = hit["dir"]
	if hit.has("collider"):
		global_position = hit["position"] + hit["normal"] * 0.15
		_embed(hit["collider"])
	else:
		global_position = query.to


func _embed(on: Object) -> void:
	embedded = true
	if on is CharacterBody3D or on is StaticBody3D and on.has_method("take_damage"):
		_stuck_to = on
		_stuck_at = on.to_local(global_position)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = load("res://assets/sounds/made/hole.ogg")
	_hum.unit_size = 14.0
	_hum.volume_db = 2.0
	add_child(_hum)
	_hum.play()


# Before it closes, everything near leans in.
func _burn(delta: float) -> void:
	if is_instance_valid(_stuck_to):
		global_position = _stuck_to.to_global(_stuck_at)
	_fuse -= delta
	var t := 1.0 - clampf(_fuse / FUSE, 0.0, 1.0)
	mesh.scale = Vector3.ONE * (1.0 + 0.25 * sin(_age * (20.0 + 40.0 * t)))
	_lens.scale = Vector3.ONE * lerpf(0.5, 2.6, t * t)
	_lens_mat.set_shader_parameter("pull", 0.35 + t)
	for e in _near(PULL_RADIUS):
		if not (e is CharacterBody3D) or e == _stuck_to:
			continue
		var to: Vector3 = global_position - e.global_position
		var heavy := 0.3 if e.has_method("_apply_stun") else 1.0
		if Vector2(to.x, to.z).length() > 1.1:
			e.move_and_collide(Vector3(to.x, 0.0, to.z).normalized() * 9.0 * t * heavy * delta)
	if _fuse <= 0.0:
		close()


func _near(radius: float) -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e):
		return e is Node3D and e.get("is_dead") != true and e.global_position.distance_to(global_position) < radius)


func close() -> void:
	if _done:
		return
	_done = true
	remove_from_group("hollow_shell")
	var at := global_position
	if player_node and player_node.has_method("shake"):
		var far: float = player_node.global_position.distance_to(at)
		player_node.shake(clampf(remap(far, 3.0, 30.0, 0.55, 0.1), 0.1, 0.55))
	for e in _near(BLAST_RADIUS):
		var middle: Vector3 = e.global_position
		if e != _stuck_to and not _clear(at, middle, e):
			continue
		var d := maxf(middle.distance_to(at) - FULL_RADIUS, 0.0) / (BLAST_RADIUS - FULL_RADIUS)
		var dmg := damage * lerpf(1.0, EDGE, clampf(d, 0.0, 1.0))
		if e.has_method("_apply_stun"):
			e.take_damage(dmg, "hollow_round")
		else:
			e.take_damage(dmg)
		if GameManager.juice:
			GameManager.juice.enemy_hit(e, middle, at.direction_to(middle), dmg, false, 0.9)
		GameManager.report_hit(e, middle, Vector3.UP, dmg, false)
	if GameManager.juice:
		GameManager.juice.boom(at)
		GameManager.juice.implode(at)
	SpaceFX.jolt(self, 0.25)
	queue_free()


# Walls stop it, other enemies do not.
func _clear(from: Vector3, to: Vector3, target: Object) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var skip: Array[RID] = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is CollisionObject3D:
			skip.append(e.get_rid())
	if player_node:
		skip.append(player_node.get_rid())
	query.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == target
