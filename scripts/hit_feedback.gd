extends CanvasLayer

# Hit feedback: a hit marker on the crosshair, hit / crit / kill sounds,
# a white flash on enemies when they are hit, and sparks where shots hit walls.
# Created by GameManager, driven by GameManager.hit_event and kill_event.

const MARKER_FADE := 0.22
const SOUND_COOLDOWN_MS := 40

enum Kind { HIT, CRIT, KILL }

var marker: Control
var _marker_time: float = 0.0
var _marker_kind: int = Kind.HIT
var _marker_priority: int = -1

var _hit_player: AudioStreamPlayer
var _crit_player: AudioStreamPlayer
var _kill_player: AudioStreamPlayer
var _last_sound_ms: int = 0

var _flash_material: StandardMaterial3D
var _spark_material: StandardMaterial3D


func _ready() -> void:
	layer = 3
	_build_marker()
	_build_sounds()

	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1, 1, 1, 0.7)

	_spark_material = StandardMaterial3D.new()
	_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_material.albedo_color = Color(1.0, 0.75, 0.3)

	GameManager.hit_event.connect(_on_hit)
	GameManager.kill_event.connect(_on_kill)


func _process(delta: float) -> void:
	if _marker_time > 0.0:
		_marker_time = maxf(_marker_time - delta, 0.0)
		marker.queue_redraw()
		if _marker_time <= 0.0:
			_marker_priority = -1


# ── Events ───────────────────────────────────────────────────────────────────

func _on_hit(hit: Object, pos: Vector3, normal: Vector3, _damage: float, crit: bool, is_enemy: bool) -> void:
	if not is_enemy:
		_spawn_sparks(pos, normal)
		return
	var killed: bool = hit != null and is_instance_valid(hit) and hit.get("is_dead") == true
	if killed:
		return    # the kill event handles the marker and sound
	_show_marker(Kind.CRIT if crit else Kind.HIT)
	_play(_crit_player if crit else _hit_player, 1.0)
	if hit is Node3D and is_instance_valid(hit):
		_flash_enemy(hit)


func _on_kill(_info: Dictionary) -> void:
	_show_marker(Kind.KILL)
	_play(_kill_player, 1.0)


# ── Hit marker ───────────────────────────────────────────────────────────────

func _build_marker() -> void:
	marker = Control.new()
	marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.draw.connect(_draw_marker)
	add_child(marker)


func _show_marker(kind: int) -> void:
	# A kill overrides a crit, which overrides a plain hit, until the marker fades.
	if kind < _marker_priority:
		_marker_time = maxf(_marker_time, MARKER_FADE * 0.6)
		return
	_marker_kind = kind
	_marker_priority = kind
	_marker_time = MARKER_FADE
	marker.queue_redraw()


func _draw_marker() -> void:
	if _marker_time <= 0.0:
		return
	var t: float = _marker_time / MARKER_FADE          # 1 -> 0
	var color: Color
	var size: float
	match _marker_kind:
		Kind.KILL:
			color = Color(1.0, 0.15, 0.1)
			size = 15.0
		Kind.CRIT:
			color = Color(1.0, 0.85, 0.2)
			size = 12.0
		_:
			color = Color.WHITE
			size = 10.0
	color.a = clampf(t * 1.6, 0.0, 1.0)
	var pop: float = 1.0 + 0.4 * t                     # starts bigger, settles
	var gap: float = 7.0 * pop
	var len: float = size * pop
	var c: Vector2 = marker.size / 2.0
	var width: float = 3.0 if _marker_kind == Kind.KILL else 2.0
	for dir in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var d: Vector2 = dir.normalized()
		marker.draw_line(c + d * gap, c + d * (gap + len), color, width, true)


# ── Sounds (generated, no audio files needed) ────────────────────────────────

func _build_sounds() -> void:
	# Wet impact thumps instead of pings: a low sine that drops in pitch plus a dull noise burst.
	# Nothing above ~2 kHz, so there is nothing to ring or 'clink'.
	_hit_player = _make_player(_make_thump(150.0, 60.0, 0.11, 34.0, 0.45, 1100.0), -5.0)
	_crit_player = _make_player(_make_thump(210.0, 50.0, 0.17, 24.0, 0.55, 1700.0), -3.0)
	_kill_player = _make_player(_make_thump(120.0, 36.0, 0.34, 11.0, 0.6, 2200.0), -1.0)


func _make_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	return p


func _make_thump(f_start: float, f_end: float, duration: float, decay: float, noise: float, noise_cut: float) -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	var lp: float = 0.0
	var a: float = clampf(noise_cut * TAU / rate, 0.0, 1.0)    # one-pole low-pass: dull, wet noise
	for i in count:
		var t: float = float(i) / rate
		var env: float = exp(-decay * t)
		var f: float = f_end + (f_start - f_end) * exp(-t * 35.0)    # pitch drops fast: a thud, not a tone
		phase += TAU * f / rate
		lp += a * ((randf() * 2.0 - 1.0) - lp)
		var attack: float = minf(t / 0.004, 1.0)                     # 4 ms ramp, no click at the start
		var s: float = (sin(phase) * (1.0 - noise) + lp * noise * 3.0) * env * attack
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _make_tone(freq: float, duration: float, decay: float, noise: float) -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / rate
		var env: float = exp(-decay * t)
		var s: float = sin(TAU * freq * t) * (1.0 - noise) + (randf() * 2.0 - 1.0) * noise
		data.encode_s16(i * 2, int(clampf(s * env, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _play(p: AudioStreamPlayer, pitch: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_sound_ms < SOUND_COOLDOWN_MS:
		return    # shotgun pellets would otherwise stack into noise
	_last_sound_ms = now
	p.pitch_scale = pitch * randf_range(0.9, 1.1)
	p.play()


# ── Enemy hit flash ──────────────────────────────────────────────────────────

func _flash_enemy(enemy: Node3D) -> void:
	var meshes: Array = []
	if enemy.has_meta("hf_meshes"):
		meshes = enemy.get_meta("hf_meshes")
	else:
		_collect_meshes(enemy, meshes)
		enemy.set_meta("hf_meshes", meshes)
	for m in meshes:
		if is_instance_valid(m):
			m.material_overlay = _flash_material
	# Clear the flash shortly after (ignore time scale so hitstop doesn't hold it).
	var timer := get_tree().create_timer(0.06, true, false, true)
	timer.timeout.connect(func():
		for m in meshes:
			if is_instance_valid(m):
				m.material_overlay = null
	)


func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


# ── Wall sparks ──────────────────────────────────────────────────────────────

func _spawn_sparks(pos: Vector3, normal: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var sparks := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, 0.07)
	box.material = _spark_material
	sparks.mesh = box
	sparks.amount = 9
	sparks.lifetime = 0.3
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = normal if normal.length() > 0.01 else Vector3.UP
	sparks.spread = 55.0
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 9.0
	sparks.gravity = Vector3(0, -14.0, 0)
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.4
	scene.add_child(sparks)
	sparks.global_position = pos + normal * 0.03
	sparks.emitting = true
	get_tree().create_timer(0.6).timeout.connect(sparks.queue_free)
