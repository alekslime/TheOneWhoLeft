extends Node

# --- RUN STATS (reset by the wave spawner at the start of every run) ---
signal kills_changed(kills: int)
signal kill_event(info: Dictionary)   # fired once per kill with details about how it happened
signal parry_event
# Fired for every shot that lands: what was hit, where, surface normal, damage, crit?, enemy?
signal hit_event(hit: Object, pos: Vector3, normal: Vector3, damage: float, crit: bool, is_enemy: bool)

# Shooting juice (gunshot layers, tracers, hit reactions). Weapons call GameManager.juice.
var juice: Node = null

var kills: int = 0
var wave: int = 0
var score: int = 0
var time_elapsed: float = 0.0
var is_timing: bool = false
var health_drop_toggle: bool = false

# The DIFFICULTY setting: how much of every blow the player takes (game_settings.gd).
var damage_taken: float = 1.0
# When (seconds) the last headshot and the last sure shot after a blink landed.
var last_head_time: float = -10.0
var last_unseen_time: float = -10.0

# Timestamps (seconds) set by the melee system, used to tell if a kill was a melee kill.
var last_melee_time: float = -10.0

# --- KILL FREEZE GATE ---
var freeze_cooldown: float = 0.0
const FREEZE_COOLDOWN_TIME: float = 1.0  # real seconds before another kill freeze can trigger

# --- TIME SCALE ---
# The only place that sets Engine.time_scale. Two things slow the game down: slow motion (rage),
# which eases in and out, and hit-stops, which freeze it for a few real milliseconds. The slower
# of the two wins, and overlapping hit-stops keep the one that ends last.
const HITSTOP_SCALE := 0.05
const SLOWMO_EASE := 3.0          # per real second
var slowmo_target := 1.0
var _slowmo := 1.0
var _hitstop_left := 0.0          # real seconds
var _last_usec := 0


func _ready() -> void:
	# Hit markers, hit sounds, enemy hit flash and wall sparks live in their own node.
	var feedback := CanvasLayer.new()
	feedback.name = "HitFeedback"
	feedback.set_script(preload("res://scripts/hit_feedback.gd"))
	add_child(feedback)

	juice = Node.new()
	juice.name = "GunJuice"
	juice.set_script(preload("res://scripts/gun_juice.gd"))
	add_child(juice)


func _process(delta: float) -> void:
	if is_timing:
		time_elapsed += delta
	# Real time since the last frame: delta is scaled. Capped, so a pause or a hitch does not count.
	var now := Time.get_ticks_usec()
	var real := minf((now - _last_usec) / 1_000_000.0, 0.1) if _last_usec > 0 else 0.0
	_last_usec = now
	if freeze_cooldown > 0.0:
		freeze_cooldown -= real
	_hitstop_left = maxf(_hitstop_left - real, 0.0)
	_slowmo = lerpf(_slowmo, slowmo_target, 1.0 - exp(-SLOWMO_EASE * real))
	if absf(_slowmo - slowmo_target) < 0.001:
		_slowmo = slowmo_target
	Engine.time_scale = minf(_slowmo, HITSTOP_SCALE if _hitstop_left > 0.0 else 1.0)


# Where to put things spawned into the world (projectiles, shells, pickups, effects): the level, or
# the root for the moment between two scenes, when there is no level.
func world() -> Node:
	var tree := get_tree()
	return tree.current_scene if tree.current_scene else tree.root


# Freezes the game for `duration` real seconds. Await the returned signal to act once it is over.
func hitstop(duration: float) -> Signal:
	_hitstop_left = maxf(_hitstop_left, duration)
	Engine.time_scale = minf(Engine.time_scale, HITSTOP_SCALE)
	return get_tree().create_timer(duration, true, false, true).timeout


# Eases the game toward this speed (1.0 = normal) until it is set again.
func set_slowmo(target: float) -> void:
	slowmo_target = target


# Back to normal speed at once: on death, restart, leaving a level, the title screen.
func reset_time() -> void:
	slowmo_target = 1.0
	_slowmo = 1.0
	_hitstop_left = 0.0
	Engine.time_scale = 1.0


func start_run() -> void:
	kills = 0
	wave = 0
	score = 0
	time_elapsed = 0.0
	is_timing = true
	freeze_cooldown = 0.0
	last_melee_time = -10.0
	kills_changed.emit(kills)


func stop_run() -> void:
	is_timing = false


func register_kill() -> void:
	kills += 1
	kills_changed.emit(kills)
	kill_event.emit(_build_kill_info())


func register_parry() -> void:
	parry_event.emit()


func report_hit(hit: Object, pos: Vector3, normal: Vector3, damage: float, crit: bool = false) -> void:
	hit_event.emit(hit, pos, normal, damage, crit, damage > 0.0)


func get_time_string() -> String:
	var minutes: int = int(time_elapsed) / 60
	var seconds: int = int(time_elapsed) % 60
	return "%02d:%02d" % [minutes, seconds]


# Works out how a kill happened (air kill, melee, slide...) at the moment it is registered.
func _build_kill_info() -> Dictionary:
	var now: float = Time.get_ticks_msec() / 1000.0
	var info: Dictionary = {
		"air": false, "melee": false, "slide": false, "dash": false,
		"slam": false, "weapon": -1, "distance": 99.0,
		"head": now - last_head_time < 0.05, "unseen": now - last_unseen_time < 0.05,
	}
	var player = get_tree().get_first_node_in_group("player")
	if player:
		info["air"] = not player.is_on_floor()
		info["melee"] = now - last_melee_time < 0.35
		info["slide"] = player.get("is_sliding") == true
		info["dash"] = player.get("is_dashing") == true or now - float(player.get("last_dash_time")) < 0.4
		info["slam"] = now - float(player.get("last_slam_time")) < 0.4
		var wm = player.get("weapon_manager")
		if wm and wm.get("current_index") != null:
			info["weapon"] = int(wm.current_index)

	# The enemy that just died is flagged is_dead but not yet counted.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get("is_dead") == true and not e.has_meta("kill_counted"):
			e.set_meta("kill_counted", true)
			if player:
				info["distance"] = e.global_position.distance_to(player.global_position)
			break
	return info
