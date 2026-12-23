extends RefCounted
# The Hell arena's air and horizon: the dead sun, the hell sky, fog and ambient per hall, the
# screen grade, and the burning skyline outside the halls. Made by scripts/arena_builder.gd,
# whose settings (fog, ambient, seed, the halls) it reads through `b`.

const Stages := preload("res://scripts/arena_stages.gd")
const Shaders := preload("res://scripts/arena_shaders.gd")
const ArenaNoise := preload("res://scripts/arena_noise.gd")

var b: Node                      # the ArenaBuilder
var env: Environment
var sky_mat: ShaderMaterial
var grade_mat: ShaderMaterial    # the screen shader (crt.gdshader) from the level, gets `hell` each hall
var sun: DirectionalLight3D
var sun_base: float = 1.0
var hell_level: float = 0.0
var backdrop_mats: Array = []
var look_tween: Tween


func _init(builder: Node) -> void:
	b = builder


func apply() -> void:
	var level: Node = b.arena_root.get_parent()

	# The old orange sun becomes a dim dead one. The sky draws a black eclipse in its direction.
	var sun_dir := Vector3(0.4, 0.47, 0.78).normalized()
	sun = level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(0.75, 0.8, 0.95)
		sun.light_energy = 1.0
		sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		sun.rotation_degrees = Vector3(-28.0, 35.0, 0.0)
		sun_dir = sun.global_transform.basis.z

	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		env = we.environment

		# Sky: custom hell sky (see Shaders.SKY_SHADER). Cheap radiance settings, it animates.
		var sky_shader := ArenaNoise.make_shader(Shaders.SKY_SHADER)
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sky_shader
		sky_mat.set_shader_parameter("sun_dir", sun_dir)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.background_mode = Environment.BG_SKY
		env.sky = sky

		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.fog_enabled = true
		env.fog_sky_affect = 0.4         # keep the sky dramatic, fog mostly stays in the halls
		env.fog_height = b.ground_y + b.ground_fog_height
		env.fog_height_density = b.ground_fog_density

		# Reflections cost a lot on integrated GPUs and only show on the Breach's polished
		# floor, so they are off in the halls (see apply_look).
		env.ssr_enabled = false
		env.ssr_max_steps = 48
		env.glow_enabled = false      # off in the halls: it made every lit surface glow. The Breach turns it on (see apply_look)
		env.glow_hdr_threshold = 1.25   # only things brighter than white bloom: the halo, the portal, the veins
		env.glow_intensity = 0.7
		env.glow_strength = 1.0
		env.glow_bloom = 0.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var crt := level.get_node_or_null("CanvasLayer/ColorRect2") as ColorRect
	if crt != null:
		grade_mat = crt.material as ShaderMaterial
		if grade_mat != null:
			grade_mat.set_shader_parameter("exposure", 1.2)
			grade_mat.set_shader_parameter("gamma", 1.2)
			grade_mat.set_shader_parameter("red_keep", 1.0)
			grade_mat.set_shader_parameter("black_crush", 0.02)
			grade_mat.set_shader_parameter("vignette_strength", 0.8)

	apply_look(0, true)


# Ambient, fog, sky and sun for a hall. Fades over a few seconds when you arrive.
func apply_look(k: int, instant: bool) -> void:
	var st: Dictionary = Stages.STAGES[k]
	sun_base = float(st["sun_e"])
	var amb: Color = st["ambient"]
	var amb_e: float = float(st["ambient_e"]) * b.ambient_energy / 0.8
	var fog: Color = st["fog"]
	var fog_d: float = float(st["fog_d"]) * 1.6      # haze
	var hell: float = float(st["hell"])
	var sun_col: Color = st.get("sun_color", Color(0.75, 0.8, 0.95))
	if look_tween != null:
		look_tween.kill()
	if env != null:
		env.glow_enabled = b.hell_glow and b._cathedral != null and hell >= 0.99
		env.ssr_enabled = hell >= 0.99
	if instant or env == null:
		if sun != null:
			sun.light_color = sun_col
		if env != null:
			env.ambient_light_color = amb
			env.ambient_light_energy = amb_e
			env.fog_light_color = fog
			env.fog_density = fog_d
		set_hell(hell)
		return
	look_tween = b.create_tween().set_parallel(true)
	look_tween.tween_property(env, "ambient_light_color", amb, 3.0)
	look_tween.tween_property(env, "ambient_light_energy", amb_e, 3.0)
	look_tween.tween_property(env, "fog_light_color", fog, 3.0)
	look_tween.tween_property(env, "fog_density", fog_d, 3.0)
	if sun != null:
		look_tween.tween_property(sun, "light_color", sun_col, 3.0)
	look_tween.tween_method(set_hell, hell_level, hell, 4.0)


func set_hell(x: float) -> void:
	hell_level = x
	if sky_mat != null:
		sky_mat.set_shader_parameter("hell", x)
	for m in backdrop_mats:
		(m as ShaderMaterial).set_shader_parameter("hell", x)
	if grade_mat != null:
		grade_mat.set_shader_parameter("hell", x)


# ── Backdrop ─────────────────────────────────────────────────────────────────
# Skyline outside the halls, in the Arena's local space, along the whole chain. Burnt towers
# near the start, lava-veined spires further off that get taller toward the end, and a wall
# of them beyond the last hall, so the way forward always looks worse.

func build_backdrop() -> void:
	var shader := ArenaNoise.make_shader(Shaders.BACKDROP_SHADER)
	var ruin_mat := ShaderMaterial.new()
	ruin_mat.shader = shader
	var spire_mat := ShaderMaterial.new()
	spire_mat.shader = shader
	spire_mat.set_shader_parameter("lava", 1.0)
	backdrop_mats = [ruin_mat, spire_mat]

	var box := BoxMesh.new()
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 1.0
	spire.height = 1.0
	spire.radial_segments = 5

	var rng := RandomNumberGenerator.new()    # own seed so the skyline never shifts the layout
	rng.seed = b.seed_value + 99
	var ruin_xf: Array = []
	var spire_xf: Array = []

	var v_start: float = float(b._chambers[0]["v0"])
	var v_end: float = float(b._chambers[b._chambers.size() - 1]["v1"])
	var max_half: float = 0.0
	for c in b._chambers:
		max_half = maxf(max_half, float(c["w"]) / 2.0 + b.wall_thickness)
	var near_u: float = max_half + 70.0

	# Burnt-out towers on both sides, each with a broken, leaning top. A few behind the start,
	# and a cluster beyond the last hall.
	for i in 66:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var u: float = side * rng.randf_range(near_u, near_u + 110.0)
		var v: float = rng.randf_range(v_start - 130.0, v_end + 130.0)
		if i >= 54:
			u = rng.randf_range(-150.0, 150.0)
			v = (v_end + rng.randf_range(80.0, 190.0)) if i < 60 else (v_start - rng.randf_range(80.0, 190.0))
		var w: float = rng.randf_range(10.0, 26.0)
		var d: float = rng.randf_range(10.0, 24.0)
		var h: float = rng.randf_range(60.0, 140.0)    # tall enough to clear the walls
		var base := Vector3(u, -25.0, v)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
		ruin_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(w, h, d)), base + Vector3(0, h / 2.0, 0)))
		var chunk_h: float = h * rng.randf_range(0.15, 0.3)
		var chunk := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
		ruin_xf.append(Transform3D(chunk * Basis.from_scale(Vector3(w * 0.55, chunk_h, d * 0.55)), base + Vector3(rng.randf_range(-3.0, 3.0), h + chunk_h * 0.3, rng.randf_range(-3.0, 3.0))))

	# Far spires: more and taller the further along you are.
	for i in 30:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var u: float = side * rng.randf_range(max_half + 190.0, max_half + 300.0)
		var v: float = rng.randf_range(v_start - 200.0, v_end + 250.0)
		if i >= 22:
			u = rng.randf_range(-170.0, 170.0)
			v = v_end + rng.randf_range(170.0, 330.0)
		var prog: float = clampf((v - v_start) / maxf(v_end - v_start, 1.0), 0.0, 1.0)
		var rad: float = rng.randf_range(30.0, 55.0)
		var hgt: float = rng.randf_range(100.0, 200.0) * (0.6 + 0.8 * prog)
		var base := Vector3(u, -30.0, v)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
		spire_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(rad, hgt, rad)), base + Vector3(0, hgt / 2.0, 0)))

	b._add_multimesh(box, ruin_xf, ruin_mat, "BackdropRuins")
	b._add_multimesh(spire, spire_xf, spire_mat, "BackdropSpires")
	set_hell(hell_level)
