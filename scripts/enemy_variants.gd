extends RefCounted
# Tougher kinds of the existing enemies for the later waves: same scenes, other numbers and
# colours. Called by the WaveSpawner right after the enemy has entered the tree.

const DeathBurst := preload("res://scripts/death_burst.gd")


static func apply(enemy: Node3D, kind: String) -> void:
	enemy.set_meta("variant", kind)
	match kind:
		"frenzied":      # fast and fragile
			_health(enemy, 45.0)
			enemy.move_speed = 11.5
			enemy.attack_damage = 9.0
			enemy.windup = 0.2
			_look(enemy, Color(1.0, 0.6, 0.55), Color(1.0, 0.16, 0.1), Vector3(0.9, 1.0, 0.9))
		"bloated":       # slow, bursts when it dies
			_health(enemy, 110.0)
			enemy.move_speed = 5.0
			_look(enemy, Color(0.72, 0.85, 0.5), Color(0.65, 1.0, 0.2), Vector3(1.4, 1.0, 1.4))
			enemy.add_child(DeathBurst.new())
		"choirmaster":   # longer volleys
			_health(enemy, 110.0)
			enemy.burst_count = 5
			_look(enemy, Color(0.8, 0.7, 1.0), Color(0.75, 0.4, 1.0), Vector3.ONE * 1.12)
		"unseen":        # two eyes in the dark, and the rest only in the afterimage
			enemy.add_child(preload("res://scripts/story/unseen_enemy.gd").new())
		"stitched":      # can only be hurt while there is an afterimage
			_look(enemy, Color(0.78, 0.8, 0.74), Color(0.3, 0.5, 0.45), Vector3(0.94, 1.06, 0.94))
			enemy.add_child(preload("res://scripts/story/stitched.gd").new())
		"warden":        # the boss: a giant Bound
			_health(enemy, 600.0)        # it also shrugs off most of the damage, see the_bound.gd
			enemy.move_speed = 5.5
			enemy.attack_damage = 35.0
			enemy.attack_range = 2.8
			enemy.rage_on_kill = 100.0
			_look(enemy, Color(0.5, 0.2, 0.18), Color(1.0, 0.3, 0.1), Vector3.ONE * 1.35)
			_grow_collider(enemy, 1.35)
			enemy.set_meta("boss_title", "THE WARDEN")
			enemy.set_meta("boss_music", "boss")
			enemy.add_to_group("boss")


static func _health(enemy: Node3D, amount: float) -> void:
	enemy.max_health = amount
	enemy.current_health = amount


static func _look(enemy: Node3D, skin: Color, rim: Color, size: Vector3) -> void:
	var model = enemy.get_node_or_null("Model")
	if model:
		model.set_look(skin, rim)
		model.scale *= size


# Bigger shape, same feet. The shape is shared by every enemy of this scene, so copy it first.
static func _grow_collider(enemy: Node3D, k: float) -> void:
	var node := enemy.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if node == null or not (node.shape is CapsuleShape3D):
		return
	var feet: float = node.position.y - node.shape.height / 2.0
	var shape: CapsuleShape3D = node.shape.duplicate()
	shape.height *= k
	shape.radius *= k
	node.shape = shape
	node.position.y = feet + shape.height / 2.0
