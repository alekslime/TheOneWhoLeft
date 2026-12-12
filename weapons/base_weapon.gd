class_name BaseWeapon
extends Node3D

# ── Identity ──────────────────────────────────────────────────────────────────
@export var weapon_name: String = ""

# ── Stats (override per weapon) ──────────────────────────────────────────────
@export var damage: float = 10.0
@export var fire_rate: float = 1.0
@export var magazine_size: int = 6
@export var reload_time: float = 1.5

# ── ADS ───────────────────────────────────────────────────────────────────────
@export var ads_fov_multiplier: float = 0.65
var is_ads: bool = false

# ── Crit ──────────────────────────────────────────────────────────────────────
const CRIT_CHANCE: float = 0.15
const CRIT_MULTIPLIER: float = 3.0

# ── State ─────────────────────────────────────────────────────────────────────
var current_ammo: int
var can_fire: bool = true
var is_reloading: bool = false

# ── Signals ───────────────────────────────────────────────────────────────────
signal ammo_changed(current: int, maximum: int)
signal on_fire
signal on_reload_start
signal on_reload_end
signal on_empty

# ── References ────────────────────────────────────────────────────────────────
@onready var fire_timer: Timer = $FireTimer
@onready var reload_timer: Timer = $ReloadTimer

# ── Audio (assigned in child _ready()) ────────────────────────────────────────
var fire_sound: AudioStreamPlayer3D = null
var reload_sound: AudioStreamPlayer3D = null
var empty_sound: AudioStreamPlayer3D = null
var cock_sound: AudioStreamPlayer3D = null

# ── Player reference for screen shake ─────────────────────────────────────────
var player = null

func _ready() -> void:
	current_ammo = magazine_size
	fire_timer.wait_time = fire_rate
	fire_timer.one_shot = true
	reload_timer.wait_time = reload_time
	reload_timer.one_shot = true
	fire_timer.timeout.connect(_on_fire_timer_timeout)
	reload_timer.timeout.connect(_on_reload_timer_timeout)
	# Grab player reference for screen shake
	player = get_tree().get_first_node_in_group("player")

func _on_fire_timer_timeout() -> void:
	can_fire = true

func _on_reload_timer_timeout() -> void:
	current_ammo = magazine_size
	is_reloading = false
	can_fire = true
	ammo_changed.emit(current_ammo, magazine_size)
	on_reload_end.emit()

# ── Public API ────────────────────────────────────────────────────────────────
func try_fire() -> void:
	if is_reloading:
		return
	if not can_fire:
		return
	if current_ammo <= 0:
		start_reload()
		return
	_fire()
	_after_fire()

func start_reload() -> void:
	if is_reloading or current_ammo == magazine_size:
		return
	is_reloading = true
	can_fire = false
	on_reload_start.emit()
	reload_timer.start()

func start_ads() -> void:
	is_ads = true

func stop_ads() -> void:
	is_ads = false

func drain_fuel(_amount: float) -> void:
	pass

func get_camera() -> Camera3D:
	return get_viewport().get_camera_3d()

# ── Screen shake helper ───────────────────────────────────────────────────────
func do_shake(intensity: float) -> void:
	if player and player.has_method("shake"):
		player.shake(intensity)

# ── Damage calc ───────────────────────────────────────────────────────────────
func calculate_damage() -> float:
	if randf() < CRIT_CHANCE:
		return damage * CRIT_MULTIPLIER
	return damage

# ── Gun feel ─────────────────────────────────────────────────────────────────
var _muzzle_light: OmniLight3D = null
var _muzzle_tween: Tween = null

# kick = view kick in degrees, roll = random sideways tilt, fov = FOV punch, light = muzzle light brightness
func _feel_profile() -> Dictionary:
	match weapon_name:
		"The Remnant":
			return {"kick": 2.2, "roll": 0.8, "fov": 3.0, "light": 5.0}
		"The Grief":
			return {"kick": 3.0, "roll": 1.0, "fov": 4.0, "light": 6.0}
		"Ashen Repeater":
			return {"kick": 0.35, "roll": 0.25, "fov": 0.5, "light": 2.5}
		"The Hollow Round":
			return {"kick": 2.0, "roll": 0.6, "fov": 2.5, "light": 4.0}
	return {"kick": 1.0, "roll": 0.3, "fov": 1.0, "light": 3.0}

func _after_fire() -> void:
	var f: Dictionary = _feel_profile()
	if player and player.has_method("kick"):
		player.kick(f["kick"], randf_range(-f["roll"], f["roll"]))
	if player and "fov_kick" in player:
		player.fov_kick += f["fov"]
	_flash_muzzle_light(f["light"])

func _flash_muzzle_light(energy: float) -> void:
	var fp := get_node_or_null("FirePoint")
	if fp == null:
		return
	if _muzzle_light == null:
		_muzzle_light = OmniLight3D.new()
		_muzzle_light.light_color = Color(1.0, 0.72, 0.38)
		_muzzle_light.omni_range = 12.0
		_muzzle_light.shadow_enabled = false
		_muzzle_light.light_energy = 0.0
		fp.add_child(_muzzle_light)
	_muzzle_light.light_energy = energy
	if _muzzle_tween:
		_muzzle_tween.kill()
	_muzzle_tween = create_tween()
	_muzzle_tween.tween_property(_muzzle_light, "light_energy", 0.0, 0.07)

# ── Hit reporting (drives hit markers, hit sounds, enemy flash, wall sparks) ──
func report_hit(hit: Object, pos: Vector3, normal: Vector3, dmg: float) -> void:
	GameManager.report_hit(hit, pos, normal, dmg, dmg > damage * 1.5)

# ── Override in child weapons ─────────────────────────────────────────────────
func _fire() -> void:
	pass
