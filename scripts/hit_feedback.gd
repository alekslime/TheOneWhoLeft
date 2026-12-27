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
		_bullet_hole(pos, normal)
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


# ── Sounds (real recordings, see assets/sounds/CREDITS.txt) ──────────────────

func _build_sounds() -> void:
	# Wet meat impacts, a bone crunch for crits, a splat for kills.
	_hit_player = _make_player("hit", -5.0)
	_crit_player = _make_player("crit", -3.0)
	_kill_player = _make_player("kill", -1.0)


func _make_player(file: String, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var path := "res://assets/sounds/sfx/%s.ogg" % file
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = volume_db
	add_child(p)
	return p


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
			if m.material_overlay != _flash_material:
				m.set_meta("hf_overlay", m.material_overlay)      # its edge light (enemy_model.gd)
			m.material_overlay = _flash_material
	# Clear the flash shortly after (ignore time scale so hitstop doesn't hold it).
	var timer := get_tree().create_timer(0.06, true, false, true)
	timer.timeout.connect(func():
		for m in meshes:
			if is_instance_valid(m) and m.material_overlay == _flash_material:
				m.material_overlay = m.get_meta("hf_overlay", null)
	)


func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


# ── Bullet holes ─────────────────────────────────────────────────────────────

const HOLES := 48
var _holes: Array[Decal] = []
var _hole_i := 0
static var _hole_tex: ImageTexture


func _bullet_hole(pos: Vector3, normal: Vector3) -> void:
	if normal.length() < 0.5:
		return
	if _hole_tex == null:
		_hole_tex = _make_hole()
	_holes = _holes.filter(func(d): return is_instance_valid(d))
	var decal: Decal
	if _holes.size() < HOLES:
		decal = Decal.new()
		decal.texture_albedo = _hole_tex
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 22.0
		decal.distance_fade_length = 6.0
		GameManager.world().add_child(decal)
		_holes.append(decal)
	else:
		_hole_i = (_hole_i + 1) % _holes.size()
		decal = _holes[_hole_i]
	var side := Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP
	var x := side.cross(normal).normalized().rotated(normal, randf() * TAU)
	var s := randf_range(0.13, 0.22)
	decal.size = Vector3(s, 0.16, s)
	decal.global_transform = Transform3D(Basis(x, normal, x.cross(normal)), pos)
	decal.reset_physics_interpolation()


# A black pit, a chipped pale rim and a few cracks.
static func _make_hole() -> ImageTexture:
	const N := 48
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var edge: Array = []
	for i in 24:
		edge.append(r.randf_range(0.75, 1.25))
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			var a := (p.angle() / TAU + 0.5) * 24.0
			var ragged: float = lerpf(edge[int(a) % 24], edge[(int(a) + 1) % 24], fposmod(a, 1.0))
			var d := p.length() / ragged
			var pit := smoothstep(0.42, 0.3, d)
			var rim := smoothstep(0.78, 0.5, d)
			var c := Color(0.42, 0.39, 0.36).lerp(Color(0.015, 0.012, 0.01), pit)
			img.set_pixel(x, y, Color(c, maxf(pit * 0.95, rim * 0.5)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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
