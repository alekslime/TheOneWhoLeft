extends Node
# Child of an enemy that bursts after it dies. The body swells first: get away from it, or use it.

const FUSE := 0.55
const RADIUS := 5.0
const PLAYER_DAMAGE := 28.0      # at the centre, falls to a third at the edge
const ENEMY_DAMAGE := 90.0

var _fuse: float = -1.0


func _physics_process(delta: float) -> void:
	var enemy := get_parent() as Node3D
	if _fuse < 0.0:
		if enemy.get("is_dead"):
			_fuse = FUSE
			var model := enemy.get_node_or_null("Model") as Node3D
			if model:
				model.create_tween().tween_property(model, "scale", model.scale * Vector3(1.5, 1.1, 1.5), FUSE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			if GameManager.juice:
				GameManager.juice.play("gurgle", -4.0, 1.0, 0.08)
		return
	_fuse -= delta
	if _fuse <= 0.0:
		set_physics_process(false)
		_burst(enemy)


func _burst(enemy: Node3D) -> void:
	var at: Vector3 = enemy.global_position
	var model := enemy.get_node_or_null("Model") as Node3D
	if model:
		model.visible = false
	if GameManager.juice:
		GameManager.juice.boom(at)
	var player = get_tree().get_first_node_in_group("player")
	if player:
		var d: float = player.global_position.distance_to(at)
		if d < RADIUS and _in_sight(at, player):
			player.take_damage(PLAYER_DAMAGE * lerpf(1.0, 0.33, d / RADIUS), at)
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != enemy and not other.get("is_dead") and other.has_method("take_damage") \
				and other.global_position.distance_to(at) < RADIUS:
			other.take_damage(ENEMY_DAMAGE)


# Walls and cover protect you, other enemies don't.
func _in_sight(from: Vector3, player: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, player.global_position)
	var skip: Array[RID] = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is CollisionObject3D:
			skip.append(e.get_rid())
	query.exclude = skip
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == player
