extends Node

# GunJuice: everything that makes shooting feel good, in one place.
# Created by GameManager (GameManager.juice). Weapons call into it; nothing here needs art assets.
#   - layered synthesized gunshots (sub thump + crack + tail), so shots have weight
#   - tracers, muzzle flash sprite, muzzle sparks
#   - enemy hit reaction: blood burst, knockback shove, squash pop, gibs on kill
#   - boom(): big explosion feedback (flash, rumble, camera shake)

const MIX_RATE := 22050
const POOL_SIZE := 12

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i: int = 0
var _flash_tex: GradientTexture2D
var _blood_mat: StandardMaterial3D
var _gib_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _shoves: Dictionary = {}    # instance_id -> {"node": Node3D, "vel": Vector3}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

	# name, duration, thump f0, thump f1, thump decay, thump amp, crack decay, crack amp, tail decay, tail amp, tail smooth
	_streams["revolver"] = _synth(0.6, 230.0, 52.0, 14.0, 0.95, 70.0, 1.0, 7.0, 0.5, 0.12)
	_streams["shotgun"]  = _synth(0.85, 170.0, 38.0, 9.0, 1.0, 40.0, 1.1, 5.0, 0.7, 0.08)
	_streams["smg"]      = _synth(0.18, 280.0, 120.0, 38.0, 0.7, 110.0, 0.9, 28.0, 0.25, 0.25)
	_streams["launcher"] = _synth(0.7, 130.0, 34.0, 10.0, 1.1, 35.0, 0.6, 6.0, 0.6, 0.06)
	_streams["boom"]     = _synth(1.3, 95.0, 22.0, 4.0, 1.2, 25.0, 0.6, 3.5, 0.9, 0.05)
	_streams["thud"]     = _synth(0.14, 170.0, 60.0, 38.0, 0.9, 0.0, 0.0, 55.0, 0.3, 0.2)
	_streams["tell"]    = _synth(0.3, 700.0, 1500.0, 9.0, 0.6, 0.0, 0.0, 30.0, 0.05, 0.3)
	_streams["gib"]      = _synth(0.3, 120.0, 40.0, 14.0, 1.0, 30.0, 0.5, 12.0, 0.7, 0.1)

	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	_flash_tex = GradientTexture2D.new()
	_flash_tex.gradient = g
	_flash_tex.fill = GradientTexture2D.FILL_RADIAL
	_flash_tex.fill_from = Vector2(0.5, 0.5)
	_flash_tex.fill_to = Vector2(1.0, 0.5)
	_flash_tex.width = 128
	_flash_tex.height = 128

	_blood_mat = _unshaded(Color(0.75, 0.02, 0.02))
	_gib_mat = _unshaded(Color(0.45, 0.02, 0.02))
	_spark_mat = _unshaded(Color(1.0, 0.8, 0.35))


func _physics_process(delta: float) -> void:
	# Knockback: slide enemies with move_and_collide so it works on every enemy type
	# and never pushes them through walls.
	for id in _shoves.keys():
		var d: Dictionary = _shoves[id]
		var n = d["node"]
		if n == null or not is_instance_valid(n) or n.get("is_dead") == true:
			_shoves.erase(id)
			continue
		var v: Vector3 = d["vel"]
		(n as CharacterBody3D).move_and_collide(v * delta)
		v *= exp(-14.0 * delta)
		if v.length() < 0.3:
			_shoves.erase(id)
		else:
			d["vel"] = v


# ── Audio ────────────────────────────────────────────────────────────────────

func play(kind: String, vol_db: float = 0.0, pitch: float = 1.0, jitter: float = 0.05) -> void:
	var s = _streams.get(kind)
	if s == null:
		return
	var p: AudioStreamPlayer = _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(1.0 - jitter, 1.0 + jitter)
	p.play()


# Sub thump (pitch-dropping sine) + crack (bright noise burst) + tail (muffled noise), soft clipped.
func _synth(dur: float, f0: float, f1: float, thump_decay: float, thump_amp: float,
		crack_decay: float, crack_amp: float, tail_decay: float, tail_amp: float,
		tail_smooth: float) -> AudioStreamWAV:
	var count: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var lp := 0.0
	var prev_n := 0.0
	for i in count:
		var t: float = float(i) / MIX_RATE
		var f: float = lerpf(f0, f1, 1.0 - exp(-t * 25.0))
		phase += TAU * f / MIX_RATE
		var thump: float = sin(phase) * exp(-thump_decay * t) * thump_amp
		var n: float = randf() * 2.0 - 1.0
		var crack: float = (n - prev_n) * 0.5 * exp(-crack_decay * t) * crack_amp
		prev_n = n
		lp = lerpf(lp, n, tail_smooth)
		var tail: float = lp * exp(-tail_decay * t) * tail_amp
		var s: float = tanh((thump + crack + tail) * 1.6)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


# ── Muzzle + tracer ──────────────────────────────────────────────────────────

func muzzle(pos: Vector3, forward: Vector3, size: float = 0.5, color: Color = Color(1.0, 0.8, 0.45)) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.albedo_texture = _flash_tex
	m.albedo_color = color
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = pos + forward * 0.1
	var s0 := Vector3(size * randf_range(0.8, 1.3), size * randf_range(0.8, 1.3), 1.0)
	mi.scale = s0
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", s0 * 0.15, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(mi.queue_free)

	var sparks := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.02, 0.02, 0.09)
	box.material = _spark_mat
	sparks.mesh = box
	sparks.amount = 8
	sparks.lifetime = 0.16
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = forward
	sparks.spread = 22.0
	sparks.initial_velocity_min = 7.0
	sparks.initial_velocity_max = 15.0
	sparks.gravity = Vector3(0, -6.0, 0)
	scene.add_child(sparks)
	sparks.global_position = pos
	sparks.emitting = true
	get_tree().create_timer(0.5).timeout.connect(sparks.queue_free)


func tracer(from: Vector3, to: Vector3, color: Color = Color(1.0, 0.82, 0.4), width: float = 0.03, life: float = 0.09) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var length: float = from.distance_to(to)
	if length < 0.5:
		return
	var box := BoxMesh.new()
	box.size = Vector3(width, width, length)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	box.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	var dir: Vector3 = (to - from).normalized()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up), (from + to) * 0.5)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_property(mi, "scale", Vector3(0.1, 0.1, 1.0), life)
	tw.chain().tween_callback(mi.queue_free)


# ── Enemy hits ───────────────────────────────────────────────────────────────

# dir = the direction the shot was travelling (blood and knockback go that way).
func enemy_hit(enemy: Object, pos: Vector3, dir: Vector3, dmg: float, crit: bool, shove_dist: float) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var killed: bool = enemy.get("is_dead") == true
	_blood(pos, dir, dmg, crit, killed)
	if killed:
		play("gib", -4.0, randf_range(0.9, 1.1), 0.05)
		return
	play("thud", -9.0, 1.0, 0.12)
	if enemy is CharacterBody3D:
		_shove(enemy, dir, shove_dist)
		_pulse(enemy)


func _blood(pos: Vector3, dir: Vector3, dmg: float, crit: bool, killed: bool) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var amount: int = clampi(int(dmg / 3.0), 5, 22)
	if crit:
		amount += 6
	if killed:
		amount += 14
	var p := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 0.05) if not killed else Vector3(0.1, 0.1, 0.1)
	box.material = _gib_mat if killed else _blood_mat
	p.mesh = box
	p.amount = amount
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = (dir + Vector3.UP * 0.5).normalized()
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0 if not killed else 14.0
	p.gravity = Vector3(0, -18.0, 0)
	scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)


func _shove(enemy: Node3D, dir: Vector3, dist: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01 or dist <= 0.0:
		return
	var script: Script = enemy.get_script()
	if script != null and script.resource_path.contains("demon"):
		dist *= 0.3    # demons barely flinch
	var id: int = enemy.get_instance_id()
	var vel: Vector3 = flat.normalized() * dist * 14.0
	if _shoves.has(id):
		vel += (_shoves[id]["vel"] as Vector3)
	vel = vel.limit_length(1.8 * 14.0)    # shotgun pellets stack, but cap the total shove
	_shoves[id] = {"node": enemy, "vel": vel}


# A quick squash on hit. Only the visible model: the physics engine can't stretch a body.
func _pulse(enemy: Node3D) -> void:
	var n := enemy.get_node_or_null("Model") as Node3D
	if n == null:
		n = enemy.get_node_or_null("MeshInstance3D") as Node3D
	if n == null:
		return
	if not n.has_meta("gj_scale"):
		n.set_meta("gj_scale", n.scale)
	var base: Vector3 = n.get_meta("gj_scale")
	if n.has_meta("gj_tween"):
		var old = n.get_meta("gj_tween")
		if old is Tween and old.is_valid():
			old.kill()
	n.scale = base
	var tw := n.create_tween()
	n.set_meta("gj_tween", tw)
	tw.tween_property(n, "scale", base * Vector3(1.1, 0.92, 1.1), 0.03)
	tw.tween_property(n, "scale", base, 0.08)


# ── Explosions ───────────────────────────────────────────────────────────────

func boom(pos: Vector3) -> void:
	play("boom", 0.0, 1.0, 0.04)
	var scene := get_tree().current_scene
	if scene == null:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("shake"):
		var d: float = player.global_position.distance_to(pos)
		var amt: float = clampf(remap(d, 4.0, 30.0, 0.35, 0.08), 0.08, 0.35)
		if amt > float(player.get("shake_intensity")):
			player.shake(amt)
		if "fov_kick" in player:
			player.fov_kick += 6.0
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.2)
	l.omni_range = 22.0
	l.light_energy = 12.0
	l.shadow_enabled = false
	scene.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.3)
	tw.tween_callback(l.queue_free)
	muzzle(pos, Vector3.UP, 5.0, Color(1.0, 0.5, 0.2))


func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m
