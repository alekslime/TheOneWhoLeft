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

# Timestamps (seconds) set by the melee system, used to tell if a kill was a melee kill.
var last_melee_time: float = -10.0

# --- KILL FREEZE GATE ---
var is_freeze_active: bool = false
var freeze_cooldown: float = 0.0
const FREEZE_COOLDOWN_TIME: float = 1.0  # seconds before another freeze can trigger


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
	if freeze_cooldown > 0.0:
		freeze_cooldown -= delta


func start_run() -> void:
	kills = 0
	wave = 0
	score = 0
	time_elapsed = 0.0
	is_timing = true
	is_freeze_active = false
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
