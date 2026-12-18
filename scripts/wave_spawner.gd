class_name WaveSpawner
extends Node

# Endless wave spawner.
#
# Each wave gets a point budget. Every enemy type has a cost, and the spawner
# "buys" a random mix of enemies until the budget runs out. The budget grows
# every wave, and new enemy types unlock at set waves (the first wave a type
# appears in is guaranteed to include a couple of them).
#
# Spawn positions are picked on a ring around the player and placed on the ground
# at the player's height (raycast), preferring spots behind / beside the player. To use hand-placed
# spawn points instead, add Marker3D nodes to the group "wave_spawn_point".

signal wave_started(wave: int, enemy_count: int)
signal wave_cleared(wave: int)
signal intermission_started(next_wave: int, seconds: float)
signal run_ended(wave: int)
signal boss_defeated(wave: int)       # the wave's boss is dead (its helpers may still be alive)

# --- TIMING ---
@export var first_wave_delay: float = 2.0
@export var intermission_time: float = 1.5
@export var spawn_interval: float = 0.3      # seconds between individual spawns
# The next wave starts when this many enemies (or fewer) are left, so waves overlap
# and there is almost no downtime. Set to 0 to wait for a full clear.
@export var overlap_remaining: int = 3

# --- DIFFICULTY ---
# budget = budget_base + budget_per_wave * n + budget_growth * n^2
@export var budget_base: float = 4.0
@export var budget_per_wave: float = 3.0
@export var budget_growth: float = 0.3
@export var max_alive: int = 30              # cap on simultaneous enemies
@export var enemy_speed_multiplier: float = 0.7  # scales every enemy's move_speed

# --- SPAWNING ---
@export var spawn_min_distance: float = 18.0
@export var spawn_max_distance: float = 35.0
@export var prefer_behind_from_wave: int = 3  # before this wave enemies may spawn in front of you
@export var ground_below_tolerance: float = 1.2  # a spawn surface may be this far below your feet
@export var ground_above_tolerance: float = 1.8  # ...or this far above them (low walls ok, roofs not)
@export var fall_rescue_depth: float = 3.0       # enemies this far below your ground get moved up to you

# --- ARENA ---
@export var arena_enabled: bool = true      # build walls + cover around the player's start
@export var arena_size: float = 100.0       # width and depth in metres
@export var arena_cover_count: int = 12

# --- DEBUG ---
@export var debug_log: bool = false          # prints spawn info to the Output panel

# --- REWARDS / DROPS ---
@export var clear_heal: float = 5.0          # HP restored instantly when a wave is cleared (kills heal you too)
@export var drops_enabled: bool = true
@export var health_drop_chance: float = 0.05 # base chance per kill (tougher enemies add to it)
@export var pity_kills: int = 20             # guaranteed health drop after this many kills without one
@export var clear_drop_count: int = 1        # medium health pickups placed near you when a wave is cleared
@export var pickup_lifetime: float = 25.0    # seconds a dropped pickup stays before vanishing

# cost = budget points; min_wave = first wave it can appear in; weight = how
# often it is picked relative to the others.
const ENEMY_TYPES: Array = [
	{"name": "believer", "path": "res://enemies/RemnantBeliever.tscn", "cost": 1, "min_wave": 1, "weight": 10.0},
	{"name": "fast",     "path": "res://scenes/enemies/fast_enemy.tscn", "cost": 2, "min_wave": 2, "weight": 6.0},
	{"name": "ranged",   "path": "res://enemies/RangedEnemy.tscn",       "cost": 3, "min_wave": 3, "weight": 4.0},
	# Disabled until it has a model again (Ch36_nonPBR.fbx was removed, so it spawned invisible).
	# {"name": "demon",    "path": "res://scenes/enemies/demon.tscn",      "cost": 5, "min_wave": 5, "weight": 3.0},
	{"name": "bound",    "path": "res://enemies/TheBound.tscn",          "cost": 5, "min_wave": 7, "weight": 2.0},
	# Variants: the same scenes with other stats and colours (see enemy_variants.gd).
	{"name": "frenzied", "path": "res://enemies/RemnantBeliever.tscn", "cost": 2, "min_wave": 5, "weight": 4.0, "variant": "frenzied"},
	{"name": "bloated",  "path": "res://enemies/RemnantBeliever.tscn", "cost": 3, "min_wave": 8, "weight": 2.5, "variant": "bloated"},
	{"name": "choirmaster", "path": "res://enemies/RangedEnemy.tscn",  "cost": 5, "min_wave": 9, "weight": 1.5, "variant": "choirmaster"},
]

const EnemyVariants := preload("res://scripts/enemy_variants.gd")

# Every THEME_EVERY waves from THEME_FIRST on, one kind of enemy takes over.
# mix = weights, cap = at most this many of a type, budget = multiplies the wave's points.
const THEME_FIRST: int = 5
const THEME_EVERY: int = 4
const THEME_MAX: int = 45        # enemies; cheap types would otherwise flood the late waves
const THEMES: Array = [
	{"title": "THE HUNT", "sub": "They only know how to run.", "min_wave": 5, "budget": 0.9,
		"mix": {"fast": 5.0, "frenzied": 4.0}, "cap": {"fast": 12}},
	{"title": "THE PROCESSION", "sub": "All of them. At once.", "min_wave": 5, "budget": 0.8,
		"mix": {"believer": 10.0, "frenzied": 1.0}, "cap": {}},
	{"title": "THE CHOIR", "sub": "Listen. Then move.", "min_wave": 9, "budget": 0.9,
		"mix": {"ranged": 5.0, "choirmaster": 2.0, "believer": 4.0}, "cap": {"ranged": 5, "choirmaster": 2}},
	{"title": "THE ROT", "sub": "Do not stand close when they fall.", "min_wave": 9, "budget": 0.9,
		"mix": {"bloated": 6.0, "believer": 4.0}, "cap": {"bloated": 10}},
]

# The boss comes at BOSS_FIRST and every BOSS_EVERY waves after that, with half a wave around it.
const BOSS_FIRST: int = 12
const BOSS_EVERY: int = 6
const BOSS: Dictionary = {"name": "warden", "path": "res://enemies/TheBound.tscn", "cost": 12, "variant": "warden"}
const BOSS_CALLS: Array = [0.66, 0.33]   # health left when it calls for help
const BOSS_CALL_COUNT: int = 4

# A level can bring its own boss: set these before the first wave. `boss_make` returns a node
# with max_health, current_health and is_dead. While it is not set, the Warden comes.
var boss_first: int = BOSS_FIRST
var boss_every: int = BOSS_EVERY
var boss_title: String = "THE WARDEN"
var boss_subtitle: String = "He was on duty the night you left."
var boss_make: Callable

enum State { WAITING, ACTIVE, STOPPED }

# Read by the HUD.
var state: State = State.WAITING
var wave: int = 0
var time_left: float = 0.0          # countdown while WAITING
var alive_count: int = 0
var to_spawn_count: int = 0
var spawned_this_wave: int = 0
var spawn_failures: int = 0

var _types: Array = []              # ENEMY_TYPES with the scenes loaded
var wave_title: String = ""         # set on themed and boss waves
var wave_subtitle: String = ""
var boss: Node3D = null             # the living boss, or null
var _queue: Array = []              # ENEMY_TYPES entries waiting to be spawned this wave
var _alive: Array = []              # live enemy nodes spawned by us
var _spawn_timer: float = 0.0
var _prune_timer: float = 0.0
var _player: Node3D = null
var _enemy_parent: Node = null
var _fail_streak: int = 0
const PLAYER_FEET_OFFSET: float = 0.9   # player origin is the centre of the capsule
var _stand_y: float = 0.0               # player's height the last time they stood on the ground
var _warned_no_spot: bool = false
var arena_rect: Rect2 = Rect2()    # set by the ArenaBuilder; enemies only spawn inside it (the hall you are in)
# Set by the ArenaBuilder to gate progression between halls:
var hold_waves: bool = false       # true while you walk to the next hall: no new wave starts
var hold_message: String = ""      # shown by the HUD instead of the countdown
var full_clear_wave: int = -1      # this wave must be completely cleared (the door opens after it)
var _straggler_time: float = 0.0
var _health_pickup_scene: PackedScene = null
var _boss_entry: Dictionary = {}
var _boss_calls: int = 0
var _last_theme: String = ""
var _kills_since_drop: int = 0


func _ready() -> void:
	for t in ENEMY_TYPES:
		var scene = load(t["path"])
		if scene is PackedScene:
			var entry: Dictionary = t.duplicate()
			entry["scene"] = scene
			_types.append(entry)
		else:
			push_warning("WaveSpawner: could not load %s" % t["path"])
	_boss_entry = BOSS.duplicate()
	_boss_entry["scene"] = load(BOSS["path"])
	var pickup = load("res://pickupable/HealthPickup.tscn")
	if pickup is PackedScene:
		_health_pickup_scene = pickup
	else:
		push_warning("WaveSpawner: HealthPickup.tscn not found, drops disabled")
	_enemy_parent = get_parent().get_node_or_null("Enemies")
	if _enemy_parent == null:
		_enemy_parent = get_parent()
	if arena_enabled:
		var builder := Node.new()
		builder.name = "ArenaBuilder"
		builder.set_script(preload("res://scripts/arena_builder.gd"))
		builder.set("size", arena_size)
		builder.set("cover_count", arena_cover_count)
		add_child(builder)
	var meter := Node.new()
	meter.name = "StyleMeter"
	meter.set_script(preload("res://scripts/style_meter.gd"))
	add_child(meter)
	if debug_log:
		print("[WaveSpawner] loaded %d/%d enemy types, enemy parent: %s" % [_types.size(), ENEMY_TYPES.size(), _enemy_parent.get_path()])
	call_deferred("_begin_run")


func _begin_run() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_stand_y = _player.global_position.y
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

	if _player is CharacterBody3D and (_player as CharacterBody3D).is_on_floor():
		_stand_y = _player.global_position.y

	match state:
		State.WAITING:
			_prune_tick(delta)
			alive_count = _alive.size()
			if hold_waves:
				return      # walking to the next hall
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

	_prune_tick(delta)
	_update_boss()

	alive_count = _alive.size()
	to_spawn_count = _queue.size()

	# Wave is done once everything has spawned and only a few stragglers remain. The last wave
	# of a hall has to be fully cleared, since the next wave happens somewhere else.
	var allowed: int = 0 if wave == full_clear_wave else overlap_remaining
	if wave == full_clear_wave and _queue.is_empty() and not _alive.is_empty() and _alive.size() <= overlap_remaining and boss == null:
		# An enemy stuck behind something must not lock the door forever.
		_straggler_time += delta
		if _straggler_time > 25.0:
			for e in _alive:
				if is_instance_valid(e):
					e.queue_free()
			_alive.clear()
	else:
		_straggler_time = 0.0
	if _queue.is_empty() and _alive.size() <= allowed and boss == null:
		_finish_wave()


func _prune_tick(delta: float) -> void:
	_prune_timer -= delta
	if _prune_timer <= 0.0:
		_prune_timer = 0.05
		_prune_alive()


func _start_wave() -> void:
	wave += 1
	GameManager.wave = wave
	_queue = _build_wave(wave)
	to_spawn_count = _queue.size()
	spawned_this_wave = 0
	_spawn_timer = 0.0
	state = State.ACTIVE
	if debug_log:
		print("[WaveSpawner] wave %d: %d enemies queued" % [wave, _queue.size()])
	wave_started.emit(wave, _queue.size())


func _finish_wave() -> void:
	wave_cleared.emit(wave)
	if clear_heal > 0.0 and _player.has_method("heal"):
		_player.heal(clear_heal)
	if drops_enabled:
		for i in clear_drop_count:
			_drop_health(_spot_near_player(), 1)
	state = State.WAITING
	time_left = intermission_time
	alive_count = _alive.size()
	to_spawn_count = 0
	intermission_started.emit(wave + 1, time_left)


func _end_run() -> void:
	state = State.STOPPED
	GameManager.stop_run()
	run_ended.emit(wave)


# ── Wave composition ─────────────────────────────────────────────────────────

func get_budget(n: int) -> int:
	return int(round(budget_base + budget_per_wave * n + budget_growth * n * n))


func is_boss_wave(n: int) -> bool:
	return n >= boss_first and (n - boss_first) % boss_every == 0


func _pick_theme(n: int) -> Dictionary:
	if n < THEME_FIRST or (n - THEME_FIRST) % THEME_EVERY != 0 or is_boss_wave(n):
		return {}
	var options: Array = THEMES.filter(func(t): return t["min_wave"] <= n and t["title"] != _last_theme)
	return {} if options.is_empty() else options.pick_random()


func _build_themed_wave(theme: Dictionary, budget: int) -> Array:
	var list: Array = []
	var count: Dictionary = {}
	while budget > 0 and list.size() < THEME_MAX:
		var options: Array = []
		for t in _types:
			var id: String = t["name"]
			if theme["mix"].has(id) and t["cost"] <= budget and int(count.get(id, 0)) < int(theme["cap"].get(id, 999)):
				var entry: Dictionary = t.duplicate()
				entry["weight"] = theme["mix"][id]
				options.append(entry)
		if options.is_empty():
			break
		var pick: Dictionary = _pick_weighted(options)
		list.append(pick)
		count[pick["name"]] = int(count.get(pick["name"], 0)) + 1
		budget -= pick["cost"]
	return list


func _build_wave(n: int) -> Array:
	var budget: int = get_budget(n)
	var list: Array = []
	wave_title = ""
	wave_subtitle = ""
	var theme: Dictionary = _pick_theme(n)
	if not theme.is_empty():
		_last_theme = theme["title"]
		wave_title = theme["title"]
		wave_subtitle = theme["sub"]
		return _build_themed_wave(theme, int(budget * float(theme["budget"])))
	var boss_wave: bool = is_boss_wave(n) and _boss_entry["scene"] is PackedScene
	if boss_wave:
		wave_title = boss_title
		wave_subtitle = boss_subtitle
		budget /= 2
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
						list.append(t)
						budget -= t["cost"]

	# Fill the rest of the budget with a weighted random mix.
	while budget > 0:
		var options: Array = available.filter(func(t): return t["cost"] <= budget)
		if options.is_empty():
			break
		var pick: Dictionary = _pick_weighted(options)
		list.append(pick)
		budget -= pick["cost"]

	list.shuffle()
	if boss_wave:
		list.append(_boss_entry)      # the queue is taken from the back: the boss comes first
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

func _spawn_enemy(entry: Dictionary) -> bool:
	if entry["name"] == BOSS["name"] and boss_make.is_valid():
		boss = boss_make.call()
		boss.set_meta("wave_cost", entry["cost"])
		_boss_calls = 0
		_alive.append(boss)
		spawned_this_wave += 1
		return true

	var pos = _find_spawn_position()
	if pos == null:
		spawn_failures += 1
		_fail_streak += 1
		if debug_log and _fail_streak == 1:
			push_warning("WaveSpawner: could not find a spawn position (navmesh/floor not found), retrying")
		if _fail_streak < 10:
			return false   # try again next tick (e.g. navmesh not ready yet)
		# Last resort so a wave can never stall: spawn on a ring around the player.
		var a: float = randf() * TAU
		pos = _player.global_position + Vector3(cos(a), 0.0, sin(a)) * spawn_min_distance
		pos.y = _stand_y - PLAYER_FEET_OFFSET
		if arena_rect.has_area():
			var inner: Rect2 = arena_rect.grow(-3.0)
			pos = Vector3(clampf(pos.x, inner.position.x, inner.end.x), pos.y, clampf(pos.z, inner.position.y, inner.end.y))
	_fail_streak = 0

	var enemy: Node3D = (entry["scene"] as PackedScene).instantiate() as Node3D
	# Enemies normally only react when the player is nearby. In a wave shooter
	# they should always hunt the player, wherever they spawned.
	if "chase_range" in enemy:
		enemy.chase_range = 9999.0
	if "activation_range" in enemy:
		enemy.activation_range = 9999.0

	enemy.set_meta("wave_cost", entry["cost"])
	_enemy_parent.add_child(enemy)
	enemy.global_position = (pos as Vector3) + Vector3(0.0, 1.0, 0.0)
	if entry.has("variant"):
		EnemyVariants.apply(enemy, entry["variant"])
	if entry["name"] == BOSS["name"]:
		boss = enemy
		_boss_calls = 0
	if enemy_speed_multiplier != 1.0 and "move_speed" in enemy:
		enemy.move_speed *= enemy_speed_multiplier
	_alive.append(enemy)
	spawned_this_wave += 1
	if debug_log:
		print("[WaveSpawner] spawned %s at %s (player at %s, your floor y=%.1f)" % [enemy.name, enemy.global_position.snappedf(0.1), _player.global_position.snappedf(0.1), _stand_y - PLAYER_FEET_OFFSET])
	return true


# The boss calls for help as it weakens. They join the wave like any other enemy.
func _update_boss() -> void:
	if boss == null:
		return
	if not is_instance_valid(boss) or boss.is_dead:
		boss = null
		boss_defeated.emit(wave)
		return
	if _boss_calls < BOSS_CALLS.size() and boss.current_health / boss.max_health <= float(BOSS_CALLS[_boss_calls]):
		_boss_calls += 1
		var helpers: Array = _types.filter(func(t): return t["name"] == "believer")
		if not helpers.is_empty():
			for i in BOSS_CALL_COUNT:
				_queue.append(helpers[0])
		if GameManager.juice:
			GameManager.juice.play("roar", -2.0, 0.8, 0.0)


func _prune_alive() -> void:
	var still_alive: Array = []
	for e in _alive:
		if not is_instance_valid(e):
			continue
		if e.get("is_dead"):
			_on_enemy_killed(e)
			continue
		# Rescue enemies stuck far below the ground you stand on (fell through, or landed
		# on a lower platform you can't see): move them up to your level after a second.
		var floor_y: float = _stand_y - PLAYER_FEET_OFFSET
		if e.global_position.y < floor_y - fall_rescue_depth:
			var below: float = float(e.get_meta("below_time", 0.0)) + 0.05
			e.set_meta("below_time", below)
			if below > 1.0:
				e.set_meta("below_time", 0.0)
				var p = _find_spawn_position(true)
				if p == null:
					p = _spot_near_player()
				e.global_position = (p as Vector3) + Vector3(0.0, 1.0, 0.0)
				if e is CharacterBody3D:
					(e as CharacterBody3D).velocity = Vector3.ZERO
		else:
			e.set_meta("below_time", 0.0)
		still_alive.append(e)
	_alive = still_alive


func _find_spawn_position(close: bool = false) -> Variant:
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

	var min_d: float = 8.0 if close else spawn_min_distance
	var max_d: float = 16.0 if close else spawn_max_distance
	for attempt in 40:
		var angle: float = randf() * TAU
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		# First tries prefer behind/beside the player so enemies don't pop in view.
		if not close and wave >= prefer_behind_from_wave and attempt < 25 and dir.dot(forward) > 0.35:
			continue
		var candidate: Vector3 = origin + dir * randf_range(min_d, max_d)
		var ground = _ground_at(candidate)
		if ground == null:
			continue
		if (ground as Vector3).distance_to(origin) < min_d * 0.8:
			continue
		return ground
	if not close:
		# Nothing at your height far away (small plateau?): try closer before giving up.
		var near = _find_spawn_position(true)
		if near != null:
			return near
		if debug_log and not _warned_no_spot:
			_warned_no_spot = true
			push_warning("WaveSpawner: no ground at your height to spawn on (feet y=%.1f)" % (_stand_y - PLAYER_FEET_OFFSET))
	return null


# Finds walkable ground at the same height as the ground you are standing on (so enemies
# and pickups end up where you can reach them, not on a platform above or below you).
func _ground_at(candidate: Vector3) -> Variant:
	if arena_rect.has_area() and not arena_rect.grow(-3.0).has_point(Vector2(candidate.x, candidate.z)):
		return null     # outside the walls
	var space := _player.get_world_3d().direct_space_state
	var floor_y: float = _stand_y - PLAYER_FEET_OFFSET
	# Only look inside the band around your floor height: a lower platform is never hit.
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(candidate.x, floor_y + ground_above_tolerance + 0.3, candidate.z),
		Vector3(candidate.x, floor_y - ground_below_tolerance, candidate.z))
	var exclude: Array[RID] = []
	if _player is CollisionObject3D:
		exclude.append((_player as CollisionObject3D).get_rid())
	for e in _alive:
		if is_instance_valid(e) and e is CollisionObject3D:
			exclude.append((e as CollisionObject3D).get_rid())
	query.exclude = exclude
	query.hit_from_inside = true      # starting inside a pillar reports a zero normal, rejected below

	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit["normal"]
	if normal.y < 0.6:
		return null     # a wall or steep slope
	return hit["position"]


# ── Drops ────────────────────────────────────────────────────────────────────

func _on_enemy_killed(e: Node3D) -> void:
	if not drops_enabled or _health_pickup_scene == null:
		return
	_kills_since_drop += 1
	var cost: int = int(e.get_meta("wave_cost", 1))
	var chance: float = health_drop_chance + 0.04 * (cost - 1)
	var ratio: float = _player_health_ratio()
	if ratio < 0.35:
		chance *= 2.5
	elif ratio < 0.6:
		chance *= 1.5
	if _kills_since_drop >= pity_kills or randf() < chance:
		_kills_since_drop = 0
		_drop_health(e.global_position, _roll_pickup_size(cost))


# 0 = small (10 HP), 1 = medium (25 HP), 2 = large (50 HP)
func _roll_pickup_size(cost: int) -> int:
	var r: float = randf()
	if cost >= 5:
		return 2 if r < 0.2 else 1
	return 1 if r < 0.2 else 0


func _drop_health(origin: Vector3, size: int) -> void:
	if _health_pickup_scene == null:
		return
	var ground = _ground_at(origin)
	if ground == null:
		ground = _spot_near_player()   # the enemy died somewhere you can't reach: drop it by you
	var at: Vector3 = ground as Vector3
	var pickup = _health_pickup_scene.instantiate()
	pickup.lifetime = pickup_lifetime
	pickup.setup(size, at)          # must be called before it enters the tree
	get_parent().add_child(pickup)
	if debug_log:
		print("[WaveSpawner] dropped health (size %d) at %s" % [size, at.snappedf(0.1)])


func _spot_near_player() -> Vector3:
	var origin: Vector3 = _player.global_position
	for i in 10:
		var a: float = randf() * TAU
		var spot: Vector3 = origin + Vector3(cos(a), 0.0, sin(a)) * randf_range(4.0, 8.0)
		var ground = _ground_at(spot)
		if ground != null:
			return ground
	return Vector3(origin.x, _stand_y - PLAYER_FEET_OFFSET, origin.z)


func _player_health_ratio() -> float:
	var cur = _player.get("current_health")
	var mx = _player.get("max_health")
	if cur == null or mx == null or float(mx) <= 0.0:
		return 1.0
	return float(cur) / float(mx)
