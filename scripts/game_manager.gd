extends Node

# --- RUN STATS (reset by the wave spawner at the start of every run) ---
signal kills_changed(kills: int)

var kills: int = 0
var wave: int = 0
var time_elapsed: float = 0.0
var is_timing: bool = false
var health_drop_toggle: bool = false

# --- KILL FREEZE GATE ---
var is_freeze_active: bool = false
var freeze_cooldown: float = 0.0
const FREEZE_COOLDOWN_TIME: float = 1.0  # seconds before another freeze can trigger


func _process(delta: float) -> void:
	if is_timing:
		time_elapsed += delta
	if freeze_cooldown > 0.0:
		freeze_cooldown -= delta


func start_run() -> void:
	kills = 0
	wave = 0
	time_elapsed = 0.0
	is_timing = true
	is_freeze_active = false
	freeze_cooldown = 0.0
	kills_changed.emit(kills)


func stop_run() -> void:
	is_timing = false


func register_kill() -> void:
	kills += 1
	kills_changed.emit(kills)


func get_time_string() -> String:
	var minutes: int = int(time_elapsed) / 60
	var seconds: int = int(time_elapsed) % 60
	return "%02d:%02d" % [minutes, seconds]
