class_name WaveSpawner
extends Node

# Endless wave spawner.
#
# Each wave gets a point budget. Every enemy type has a cost, and the spawner
# "buys" a random mix of enemies until the budget runs out. The budget grows
# every wave, and new enemy types unlock at set waves (the first wave a type
# appears in is guaranteed to include a couple of them).
#
# Spawn positions are picked on a ring around the player and snapped onto the
# navmesh, preferring spots behind / beside the player. To use hand-placed
# spawn points instead, add Marker3D nodes to the group "wave_spawn_point".

signal wave_started(wave: int, enemy_count: int)
signal wave_cleared(wave: int)
signal intermission_started(next_wave: int, seconds: float)
signal run_ended(wave: int)

# --- TIMING ---
@export var first_wave_delay: float = 4.0
@export var intermission_time: float = 6.0
@export var spawn_interval: float = 0.5      # seconds between individual spawns

# --- DIFFICULTY ---
# budget = budget_base + budget_per_wave * n + budget_growth * n^2
@export var budget_base: float = 4.0
@export var budget_per_wave: float = 3.0
@export var budget_growth: float = 0.3
@export var max_alive: int = 20              # cap on simultaneous enemies

# --- SPAWNING ---
@export var spawn_min_distance: float = 22.0
@export var spawn_max_distance: float = 45.0

# --- REWARDS ---
@export var clear_heal: float = 25.0         # HP restored when a wave is cleared

# cost = budget points; min_wave = first wave it can appear in; weight = how
# often it is picked relative to the others.
const ENEMY_TYPES: Array = [
	{"name": "believer", "path": "res://enemies/RemnantBeliever.tscn", "cost": 1, "min_wave": 1, "weight": 10.0},
	{"name": "fast",     "path": "res://scenes/enemies/fast_enemy.tscn", "cost": 2, "min_wave": 2, "weight": 6.0},
	{"name": "ranged",   "path": "res://enemies/RangedEnemy.tscn",       "cost": 3, "min_wave": 3, "weight": 4.0},
	{"name": "demon",    "path": "res://scenes/enemies/demon.tscn",      "cost": 5, "min_wave": 5, "weight": 3.0},
	{"name": "bound",    "path": "res://enemies/TheBound.tscn",          "cost": 5, "min_wave": 7, "weight": 2.0},
]

enum State { WAITING, ACTIVE, STOPPED }

# Read by the HUD.
var state: State = State.WAITING
var wave: int = 0
var time_left: float = 0.0          # countdown while WAITING
var alive_count: int = 0
var to_spawn_count: int = 0

var _types: Array = []              # ENEMY_TYPES with the scenes loaded
var _queue: Array = []              # PackedScenes waiting to be spawned this wave
var _alive: Array = []              # live enemy nodes spawned by us
var _spawn_timer: float = 0.0
var _prune_timer: float = 0.0
var _player: Node3D = null
var _enemy_parent: Node = null


func _ready() -> void:
	for t in ENEMY_TYPES:
		var scene = load(t["path"])
		if scene is PackedScene:
			var entry: Dictionary = t.duplicate()
			entry["scene"] = scene
			_types.append(entry)
		else:
			push_warning("WaveSpawner: could not load %s" % t["path"])
	_enemy_parent = get_parent().get_node_or_null("Enemies")
	if _enemy_parent == null:
		_enemy_parent = get_parent()
	call_deferred("_begin_run")


func _begin_run() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	GameManager.start_run()
	time_left = first_wave_delay
	state = State.WAITING
	intermission_started.emit(1, time_left)


func _process(delta: float) -> void:
	if _player == null or state == State.STOPPED:
		return

	if _player.get("is_dead"):
		_end_run()
		return

	match state:
		State.WAITING:
			time_left -= delta
			if time_left <= 0.0:
				_start_wave()
		State.ACTIVE:
			_process_active(delta)


func _process_active(delta: float) -> void:
	# Trickle enemies in rather than dropping the whole wave at once.
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and not _queue.is_empty() and _alive.size() < max_alive:
		if _spawn_enemy(_queue[_queue.size() - 1]):
			_queue.pop_back()
		_spawn_timer = spawn_interval

	_prune_timer -= delta
	if _prune_timer <= 0.0:
		_prune_timer = 0.1
		_prune_alive()

	alive_count = _alive.size()
	to_spawn_count = _queue.size()

	if _queue.is_empty() and _alive.is_empty():
		_finish_wave()


func _start_wave() -> void:
	wave += 1
	GameManager.wave = wave
	_queue = _build_wave(wave)
	to_spawn_count = _queue.size()
	_spawn_timer = 0.0
	state = State.ACTIVE
	wave_started.emit(wave, _queue.size())


func _finish_wave() -> void:
	wave_cleared.emit(wave)
	if clear_heal > 0.0 and _player.has_method("heal"):
		_player.heal(clear_heal)
	state = State.WAITING
	time_left = intermission_time
	alive_count = 0
	to_spawn_count = 0
	intermission_started.emit(wave + 1, time_left)


func _end_run() -> void:
	state = State.STOPPED
	GameManager.stop_run()
	run_ended.emit(wave)


# ── Wave composition ─────────────────────────────────────────────────────────

func get_budget(n: int) -> int:
	return int(round(budget_base + budget_per_wave * n + budget_growth * n * n))


func _build_wave(n: int) -> Array:
	var budget: int = get_budget(n)
	var list: Array = []
	var available: Array = _types.filter(func(t): return t["min_wave"] <= n)
	if available.is_empty():
		return list

	# Introduce any type that unlocks this wave (not wave 1, everything is new then).
	if n > 1:
		for t in available:
			if t["min_wave"] == n:
				var count: int = 1 if t["cost"] >= 3 else 2
				for i in count:
					if budget >= t["cost"]:
						list.append(t["scene"])
						budget -= t["cost"]

	# Fill the rest of the budget with a weighted random mix.
	while budget > 0:
		var options: Array = available.filter(func(t): return t["cost"] <= budget)
		if options.is_empty():
			break
		var pick: Dictionary = _pick_weighted(options)
		list.append(pick["scene"])
		budget -= pick["cost"]

	list.shuffle()
	return list


func _pick_weighted(options: Array) -> Dictionary:
	var total: float = 0.0
	for o in options:
		total += o["weight"]
	var roll: float = randf() * total
	for o in options:
		roll -= o["weight"]
		if roll <= 0.0:
			return o
	return options[options.size() - 1]


# ── Spawning ─────────────────────────────────────────────────────────────────

func _spawn_enemy(scene: PackedScene) -> bool:
	var pos = _find_spawn_position()
	if pos == null:
		return false   # try again next tick (e.g. navmesh not ready yet)

	var enemy: Node3D = scene.instantiate() as Node3D
	# Enemies normally only react when the player is nearby. In a wave shooter
	# they should always hunt the player, wherever they spawned.
	if "chase_range" in enemy:
		enemy.chase_range = 9999.0
	if "activation_range" in enemy:
		enemy.activation_range = 9999.0

	_enemy_parent.add_child(enemy)
	enemy.global_position = (pos as Vector3) + Vector3(0.0, 1.0, 0.0)
	_alive.append(enemy)
	return true


func _prune_alive() -> void:
	var still_alive: Array = []
	for e in _alive:
		if not is_instance_valid(e):
			continue
		if e.get("is_dead"):
			continue
		# Safety net: anything that fell out of the world is removed.
		if e.global_position.y < _player.global_position.y - 100.0:
			e.queue_free()
			continue
		still_alive.append(e)
	_alive = still_alive


func _find_spawn_position() -> Variant:
	# Hand-placed spawn points take priority if the level has any.
	var markers: Array = get_tree().get_nodes_in_group("wave_spawn_point")
	if not markers.is_empty():
		var far: Array = markers.filter(func(m): return m.global_position.distance_to(_player.global_position) > 12.0)
		var pool: Array = far if not far.is_empty() else markers
		return (pool[randi() % pool.size()] as Node3D).global_position

	var origin: Vector3 = _player.global_position
	var forward := Vector3.FORWARD
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		forward = -cam.global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized() if forward.length() > 0.001 else Vector3.FORWARD

	var map: RID = _player.get_world_3d().navigation_map
	for attempt in 30:
		var angle: float = randf() * TAU
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		# First tries prefer behind/beside the player so enemies don't pop in view.
		if attempt < 20 and dir.dot(forward) > 0.35:
			continue
		var candidate: Vector3 = origin + dir * randf_range(spawn_min_distance, spawn_max_distance)
		var snapped_pos = _snap_to_floor(candidate, map)
		if snapped_pos == null:
			continue
		if (snapped_pos as Vector3).distance_to(origin) < spawn_min_distance * 0.8:
			continue
		return snapped_pos
	return null


func _snap_to_floor(candidate: Vector3, map: RID) -> Variant:
	# 1) Snap onto the navmesh (keeps spawns off walls, props and trees).
	if NavigationServer3D.map_get_iteration_id(map) != 0:
		var p: Vector3 = NavigationServer3D.map_get_closest_point(map, candidate)
		if Vector2(p.x, p.z).distance_to(Vector2(candidate.x, candidate.z)) < 4.0:
			return p
	# 2) Fallback: raycast down onto whatever floor is there.
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		candidate + Vector3(0.0, 50.0, 0.0),
		candidate - Vector3(0.0, 100.0, 0.0))
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		return hit["position"]
	return null
