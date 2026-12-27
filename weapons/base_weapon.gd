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
# The sight line in this weapon's own space. Aiming puts sight_rear ads_distance in front of the
# eye and sight_front straight behind it, so the sights sit on the point the shots go to.
var sight_rear: Vector3 = Vector3(0.0, 0.1, 0.0)
var sight_front: Vector3 = Vector3(0.0, 0.1, -0.5)
var ads_distance: float = 0.25
const ADS_TIME: float = 0.16            # seconds to raise or lower the gun
var ads_amount: float = 0.0             # 0 = at the hip, 1 = aiming
var _hip: Transform3D

# ── Crit ──────────────────────────────────────────────────────────────────────
# Nothing here is luck. A shot is a crit if it goes through the head (crit_spot.gd), or if it is the
# first to land after a blink, when nobody saw it coming (blink.gd).
var head_multiplier: float = 2.5
var unseen_multiplier: float = 3.0

# ── Second fire (E) ───────────────────────────────────────────────────────────
var alt_name: String = ""               # shown when the gun comes up
var alt_cost: int = 1

# ── Input buffer: a click during the cooldown fires the moment the gun is ready,
#    so tapping fast never eats shots. Automatic weapons turn this off. ─────────
const FIRE_BUFFER_MS: int = 140
var buffer_shots: bool = true
var _buffered_until_ms: int = 0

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
	player = get_tree().get_first_node_in_group("player")
	_hip = transform
	_soften_metal()
	# These sit right at the ear, where distance falloff pins every one at its +3 dB cap and
	# volume_db does nothing. Without falloff the volumes set in each weapon count.
	for n in ["FireSound", "ReloadSound", "EmptySound", "CockSound"]:
		var snd := get_node_or_null(n) as AudioStreamPlayer3D
		if snd:
			snd.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED

# Full metal needs something to reflect, and these halls have nothing: it renders black.
# Work on copies, so the imported materials stay untouched.
const MAX_METALLIC: float = 0.3

func _soften_metal() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat = mi.get_active_material(i)
			if mat is BaseMaterial3D and mat.metallic > MAX_METALLIC:
				var copy: BaseMaterial3D = mat.duplicate()
				copy.metallic = MAX_METALLIC
				copy.albedo_color = Color(1.15, 1.15, 1.15)   # the black steel textures are nearly 0
				copy.emission_enabled = true                  # faint floor, so the shape never vanishes
				copy.emission = Color(0.05, 0.048, 0.05)
				mi.set_surface_override_material(i, copy)

func _on_fire_timer_timeout() -> void:
	can_fire = true
	if buffer_shots and visible and not is_reloading and Time.get_ticks_msec() < _buffered_until_ms:
		try_fire()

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
		if buffer_shots:
			_buffered_until_ms = Time.get_ticks_msec() + FIRE_BUFFER_MS
		return
	if current_ammo <= 0:
		start_reload()
		return
	_buffered_until_ms = 0
	_fire()
	_after_fire()

func try_alt() -> void:
	if is_reloading or not can_fire or alt_name == "":
		return
	if current_ammo < alt_cost:
		if current_ammo <= 0:
			start_reload()
		else:
			_dry()
		return
	_alt()

func _alt() -> void:
	pass

func _dry() -> void:
	if GameManager.juice:
		GameManager.juice.play("dry", -4.0)

func start_reload() -> void:
	if is_reloading or current_ammo == magazine_size:
		return
	is_reloading = true
	can_fire = false
	_buffered_until_ms = 0
	on_reload_start.emit()
	reload_timer.start()

func start_ads() -> void:
	is_ads = true

func stop_ads() -> void:
	is_ads = false

# Called every frame by the weapon manager, for the gun in your hands.
func update_ads(delta: float) -> void:
	var aiming: bool = player != null and player.is_ads and not player.gore_ads and not is_reloading
	ads_amount = move_toward(ads_amount, 1.0 if aiming else 0.0, delta / ADS_TIME)
	var t: float = smoothstep(0.0, 1.0, ads_amount)
	var animator_node := get_node_or_null("WeaponAnimator")
	if animator_node:
		animator_node.ads = t
	if t <= 0.0:
		transform = _hip
		return
	var line: Vector3 = sight_front - sight_rear
	var level := Basis(Vector3.RIGHT, -atan2(line.y, -line.z)) * Basis(Vector3.UP, atan2(line.x, -line.z))
	var in_view := Transform3D(level, Vector3(0.0, 0.0, -ads_distance) - level * sight_rear)
	# The gun is right at your eye now: take half the recoil out so it doesn't fill the screen.
	var mesh := get_node_or_null("WeaponMesh") as Node3D
	if mesh:
		in_view *= Transform3D.IDENTITY.interpolate_with(mesh.transform.affine_inverse(), 0.5)
	# relative to the holder, which cancels its bob: the sights stay on target while you walk
	transform = _hip.interpolate_with((get_parent() as Node3D).transform.affine_inverse() * in_view, t)

# Called by the weapon manager when switching to and away from this gun.
func on_draw() -> void:
	pass

func on_holster() -> void:
	ads_amount = 0.0
	transform = _hip
	if _reload_tween:
		_reload_tween.kill()
	if reload_sound:
		reload_sound.stop()

# ── Reload sound ─────────────────────────────────────────────────────────────
# reload.mp3 is one long recording with gaps. Play only its four sounds, spread over this
# gun's own reload_time, so the last one lands as the gun becomes ready.
var _reload_tween: Tween = null

func _play_reload_sound() -> void:
	if reload_sound == null:
		return
	if _reload_tween:
		_reload_tween.kill()
	# [when it plays, where it starts in the file, how long it is], all in seconds
	var cues: Array = [[0.08, 0.64, 0.31]]
	if reload_time >= 1.5:
		cues.append([reload_time * 0.36, 1.69, 0.36])
	cues.append([reload_time * 0.6 - 0.1, 2.23, 0.22])
	cues.append([reload_time - 0.42, 3.04, 0.43])
	_reload_tween = create_tween()
	var now: float = 0.0
	for c in cues:
		_reload_tween.tween_interval(maxf(float(c[0]) - now, 0.001))
		_reload_tween.tween_callback(reload_sound.play.bind(float(c[1])))
		_reload_tween.tween_interval(float(c[2]))
		_reload_tween.tween_callback(reload_sound.stop)
		now = maxf(float(c[0]), now) + float(c[2])

func drain_fuel(_amount: float) -> void:
	pass

func get_camera() -> Camera3D:
	return get_viewport().get_camera_3d()

# ── Screen shake helper (only ever raises the shake, a hit never softens a shot) ──
func do_shake(intensity: float) -> void:
	if player and player.has_method("shake"):
		var current = player.get("shake_intensity")
		if current == null or intensity > float(current):
			player.shake(intensity)

# ── Gun feel ─────────────────────────────────────────────────────────────────
# All the tuning for how a gun feels lives here, one dictionary per weapon.
#   kick/roll  camera kick in degrees        fov     FOV punch
#   light      muzzle light energy           flash   muzzle flash sprite size
#   shake      screen shake                  snd     synthesized shot layer + volume (dB)
#   tracer_*   bullet trail look             shove   enemy knockback in metres per hit
#   shell      eject a casing
func _feel_profile() -> Dictionary:
	match weapon_name:
		"The Remnant":
			return {"kick": 3.6, "roll": 1.1, "fov": 5.5, "light": 8.0, "flash": 0.75,
				"shake": 0.11, "snd": "revolver", "snd_db": -4.0,
				"tracer_w": 0.05, "tracer_life": 0.12, "tracer_color": Color(1.0, 0.85, 0.5),
				"shove": 0.45, "shell": true}
		"The Grief":
			return {"kick": 5.5, "roll": 1.6, "fov": 8.0, "light": 11.0, "flash": 1.2,
				"shake": 0.2, "snd": "shotgun", "snd_db": -4.0,
				"tracer_w": 0.025, "tracer_life": 0.08, "tracer_color": Color(1.0, 0.7, 0.35),
				"shove": 0.13, "shell": false}
		"Ashen Repeater":
			return {"kick": 0.8, "roll": 0.35, "fov": 0.8, "light": 3.5, "flash": 0.38,
				"shake": 0.03, "snd": "smg", "snd_db": -8.0,
				"tracer_w": 0.02, "tracer_life": 0.07, "tracer_color": Color(1.0, 0.9, 0.6),
				"shove": 0.05, "shell": true}
		"The Hollow Round":
			return {"kick": 4.5, "roll": 1.0, "fov": 6.5, "light": 7.0, "flash": 0.8,
				"shake": 0.15, "snd": "launcher", "snd_db": -2.0,
				"tracer_w": 0.0, "tracer_life": 0.0, "tracer_color": Color.WHITE,
				"shove": 0.0, "shell": false}
	return {"kick": 1.0, "roll": 0.3, "fov": 1.0, "light": 3.0, "flash": 0.4,
		"shake": 0.05, "snd": "smg", "snd_db": -4.0,
		"tracer_w": 0.03, "tracer_life": 0.09, "tracer_color": Color(1.0, 0.82, 0.4),
		"shove": 0.2, "shell": false}

# Runs after every shot: camera kick, FOV punch, shake, muzzle light + flash, shot sound, casing.
func _after_fire() -> void:
	var f: Dictionary = _feel_profile()
	if player and player.has_method("kick"):
		player.kick(float(f["kick"]), randf_range(-float(f["roll"]), float(f["roll"])))
	if player and "fov_kick" in player:
		player.fov_kick += float(f["fov"])
	do_shake(float(f["shake"]))
	_flash_muzzle_light(float(f["light"]))
	var j = GameManager.juice
	if j == null:
		return
	j.play(str(f["snd"]), float(f["snd_db"]), 1.0, 0.05)
	var fp := get_node_or_null("FirePoint")
	var cam := get_camera()
	if fp and cam:
		var forward: Vector3 = -cam.global_transform.basis.z
		j.muzzle(fp.global_position, forward, float(f["flash"]))
		if bool(f["shell"]):
			_eject_shell(fp.global_position, cam)

static var _last_casing_ms: int = 0

func _eject_shell(muzzle_pos: Vector3, cam: Camera3D) -> void:
	# Built in code (no scene or audio asset needed): a little brass cylinder that bounces off the floor.
	var shell := RigidBody3D.new()
	shell.collision_layer = 0      # never block bullets or the player
	shell.collision_mask = 1       # but still bounce off the floor
	shell.mass = 0.05
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.012
	shape.height = 0.04
	col.shape = shape
	shell.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.012
	mesh.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.62, 0.2)
	mat.metallic = 0.9
	mat.roughness = 0.35
	mesh.material = mat
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(mi)
	GameManager.world().add_child(shell)
	var b: Basis = cam.global_transform.basis
	shell.global_position = muzzle_pos + b.z * 0.35 + b.x * 0.1
	var vel: Vector3 = b.x * randf_range(1.8, 3.0) + b.y * randf_range(1.5, 2.6) + b.z * randf_range(0.0, 0.8)
	if player is CharacterBody3D:
		vel += (player as CharacterBody3D).velocity * 0.6
	shell.linear_velocity = vel
	shell.angular_velocity = Vector3(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
	if Time.get_ticks_msec() - _last_casing_ms > 90:       # the repeater throws more than anyone can hear
		_last_casing_ms = Time.get_ticks_msec()
		var tink := AudioStreamPlayer3D.new()
		tink.stream = load("res://assets/sounds/made/casing_%d.ogg" % randi_range(1, 3))
		tink.volume_db = 4.0
		tink.pitch_scale = randf_range(0.9, 1.12)
		tink.max_polyphony = 1
		shell.add_child(tink)
		shell.contact_monitor = true
		shell.max_contacts_reported = 1
		shell.body_entered.connect(func(_b): tink.play(), CONNECT_ONE_SHOT)
	get_tree().create_timer(1.6).timeout.connect(shell.queue_free)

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

var _muzzle_light: OmniLight3D = null
var _muzzle_tween: Tween = null

# Portal.cast, and the skulls that lean out of their capsules (crit_spot.gd).
func cast(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D) -> Dictionary:
	var result: Dictionary = Portal.cast(space, query)
	var path: Array = result.get("path", [])
	for i in path.size():
		var head := CritSpot.on_the_way(get_tree(), path[i][0], path[i][1], query.exclude)
		if head.is_empty():
			continue
		var dir: Vector3 = path[i][0].direction_to(path[i][1])
		path[i][1] = head[1]
		return {"collider": head[0], "position": head[1], "normal": -dir, "dir": dir, "path": path.slice(0, i + 1)}
	return result

# ── Hit handling shared by every weapon ──────────────────────────────────────
# Applies damage, plays the enemy reaction (blood, knockback, gibs), reports the hit
# for the hit marker. Returns the damage dealt (0 for walls).
func _apply_hit(hit: Object, pos: Vector3, normal: Vector3, dir: Vector3,
		dmg_override: float = -1.0, shove_override: float = -1.0) -> float:
	var dmg := 0.0
	if hit != null and hit.has_method("take_damage"):
		dmg = dmg_override if dmg_override >= 0.0 else damage
		var crit := false
		if player and player.get("blink") and player.blink.take_sure_shot():
			dmg *= unseen_multiplier
			crit = true
			_ring("sure", -1.0)
		elif CritSpot.hit(hit, pos, dir):
			dmg *= head_multiplier
			crit = true
			GameManager.last_head_time = Time.get_ticks_msec() / 1000.0
			_ring("head", -5.0)
		hit.take_damage(dmg)
		var j = GameManager.juice
		if j:
			var shove: float = shove_override if shove_override >= 0.0 else float(_feel_profile()["shove"])
			j.enemy_hit(hit, pos, dir, dmg, crit, shove)
		report_hit(hit, pos, normal, dmg, crit)
	else:
		report_hit(hit, pos, normal, 0.0)
	return dmg

var _rang: int = -1

# Once a shot, however many pellets of it land there.
func _ring(kind: String, db: float) -> void:
	if _rang == Engine.get_process_frames():
		return
	_rang = Engine.get_process_frames()
	if GameManager.juice:
		GameManager.juice.play(kind, db, 1.0, 0.04)

# `path`: the pieces the shot flew if it went through portals (Portal.cast).
func _tracer(to: Vector3, path: Array = []) -> void:
	var f: Dictionary = _feel_profile()
	var fp := get_node_or_null("FirePoint")
	var j = GameManager.juice
	if j and fp and float(f["tracer_w"]) > 0.0:
		if path.is_empty():
			path = [[fp.global_position, to]]
		for i in path.size():
			j.tracer(fp.global_position if i == 0 else path[i][0], path[i][1], f["tracer_color"], float(f["tracer_w"]), float(f["tracer_life"]))

# ── Hit reporting (drives hit markers, hit sounds, enemy flash, wall sparks) ──
func report_hit(hit: Object, pos: Vector3, normal: Vector3, dmg: float, crit: bool = false) -> void:
	GameManager.report_hit(hit, pos, normal, dmg, crit)

# ── Override in child weapons ─────────────────────────────────────────────────
func _fire() -> void:
	pass
