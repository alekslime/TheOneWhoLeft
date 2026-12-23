extends RefCounted
# The Hell arena's materials: the ones every hall shares, and the gore, flesh and floor shaders
# each hall and corridor gets its own copies of. Made by scripts/arena_builder.gd, which keeps
# the level's numbers (wall height, floor height, flesh patches) and passes them in.

const Shaders := preload("res://scripts/arena_shaders.gd")
const ArenaNoise := preload("res://scripts/arena_noise.gd")
const TEX_DIR := "res://assets/arena/"

var shared: Dictionary = {}     # materials every hall uses
var gore_shader: Shader
var flesh_shader: Shader
var floor_shader: Shader


func make_shared() -> void:
	gore_shader = ArenaNoise.make_shader(Shaders.GORE_SHADER)
	flesh_shader = ArenaNoise.make_shader(Shaders.FLESH_SHADER)
	floor_shader = ArenaNoise.make_shader(Shaders.FLOOR_SHADER)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.12, 0.1, 0.1)
	steel.metallic = 0.8
	steel.roughness = 0.45
	shared["steel"] = steel

	var meat := StandardMaterial3D.new()
	meat.albedo_color = Color(0.3, 0.025, 0.03)
	meat.roughness = 0.25
	shared["gib_meat"] = meat

	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.62, 0.57, 0.46)
	bone.roughness = 0.85
	shared["gib_bone"] = bone

	var wood := StandardMaterial3D.new()    # burnt beams and pews
	wood.albedo_color = Color(0.1, 0.065, 0.05)
	wood.roughness = 0.95
	shared["wood"] = wood

	var flame := StandardMaterial3D.new()    # fire on braziers and sconces
	flame.albedo_color = Color(0.2, 0.2, 0.2)
	flame.emission_enabled = true
	flame.emission = Color(0.95, 0.92, 0.85)
	flame.emission_energy_multiplier = 4.0
	shared["flame"] = flame

	var flame_red := StandardMaterial3D.new()    # hell fire
	flame_red.albedo_color = Color(0.2, 0.0, 0.0)
	flame_red.emission_enabled = true
	flame_red.emission = Color(1.0, 0.05, 0.02)
	flame_red.emission_energy_multiplier = 4.5
	shared["flame_red"] = flame_red

	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(0.3, 0.05, 0.04)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.1, 0.05)
	bulb.emission_energy_multiplier = 5.0
	shared["bulb"] = bulb

	# One soft unlit quad for every particle (dust, ash, embers, sparks). Size comes from the emitter.
	var mote := StandardMaterial3D.new()
	mote.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote.billboard_keep_scale = true
	mote.vertex_color_use_as_albedo = true
	mote.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mote
	shared["mote_mesh"] = quad

	# Wet blood on the floor, dried blood on walls, black drain plates.
	var pool := ShaderMaterial.new()
	pool.shader = ArenaNoise.make_shader(Shaders.POOL_SHADER)
	shared["blood_pool"] = pool
	var wall_blood := StandardMaterial3D.new()
	wall_blood.albedo_color = Color(0.42, 0.02, 0.035)
	wall_blood.roughness = 0.35
	shared["blood_wall"] = wall_blood
	var drain := StandardMaterial3D.new()
	drain.albedo_color = Color(0.02, 0.02, 0.025)
	drain.roughness = 0.9
	shared["drain"] = drain
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.6, 2.6)      # the shader's ragged edge stays well inside this
	shared["pool_mesh"] = sheet

	# Stained glass: bone white and blood red mostly, a little silver and dried blood.
	var glass: Array = []
	for col in [Color(0.85, 0.88, 0.95), Color(0.85, 0.05, 0.04), Color(0.5, 0.55, 0.65), Color(0.45, 0.02, 0.03)]:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = col * 0.25
		gm.emission_enabled = true
		gm.emission = col
		gm.emission_energy_multiplier = 1.6
		glass.append(gm)
	shared["glass"] = glass
	shared["glass_colors"] = [Color(0.85, 0.88, 0.95), Color(0.85, 0.05, 0.04), Color(0.5, 0.55, 0.65), Color(0.45, 0.02, 0.03)]


# ── Per hall ─────────────────────────────────────────────────────────────────

func make_mats(wall_height: float, ground_y: float, patch_lo: float, flesh: float, blood: float, top_override: float = -1.0) -> Dictionary:
	# Tile sizes are metres per texture repeat, picked so the photo textures come out at real
	# scale: a brick ~0.25m, a diamond-plate group ~0.5m. They used to be 4-8m, which made every
	# brick over a metre long and everything in the arena look tiny next to the player.
	var top: float = wall_height - 12.0
	if top_override > 0.0:
		top = top_override
	var m: Dictionary = {}
	m["wall_ns"] = gore_mat("wall_concrete", Color(0.85, 0.78, 0.74), 2.4, flesh, blood, top, ground_y, patch_lo)
	m["wall_ew"] = gore_mat("wall_brick", Color(0.9, 0.8, 0.76), 1.15, flesh, blood, top, ground_y, patch_lo)
	m["rust"] = gore_mat("cover_rust", Color(0.9, 0.8, 0.72), 2.0, flesh * 0.2, blood * 0.8, top, ground_y, patch_lo)
	m["brick"] = gore_mat("wall_brick", Color(0.85, 0.75, 0.7), 1.0, flesh * 0.2, blood, top, ground_y, patch_lo)
	m["concrete"] = gore_mat("wall_concrete", Color(0.8, 0.72, 0.68), 2.0, flesh * 0.15, blood, top, ground_y, patch_lo)
	m["corrugated"] = gore_mat("cover_corrugated", Color(0.8, 0.72, 0.68), 0.9, flesh * 0.2, blood * 0.9, top, ground_y, patch_lo)
	m["plate"] = gore_mat("cover_plate", Color(0.75, 0.68, 0.65), 0.9, 0.0, blood * 0.8, top, ground_y, patch_lo)
	m["rail"] = gore_mat("cover_rust", Color(0.4, 0.3, 0.28), 1.0, 0.0, blood * 0.3, top, ground_y, patch_lo)
	# Ceilings: dark stained concrete. Flesh only in a few patches (top_height 999 turns off the
	# "flesh creeps down from the top" band, which swallowed a low ceiling whole) and fewer blood splats.
	m["ceiling"] = gore_mat("wall_concrete", Color(0.4, 0.35, 0.34), 2.4, flesh * 0.4, blood * 0.35, 999.0, ground_y, patch_lo)
	m["ceiling"].set_shader_parameter("patch_lo", 0.8)
	# Ribs and beams under the ceiling: dry dark brick. hellstone is wet flesh (gloss + pulsing
	# emission), which lit up like neon against the red lights up there.
	m["rib"] = gore_mat("wall_brick", Color(0.38, 0.3, 0.28), 1.4, 0.15, 0.25, 999.0, ground_y, patch_lo)
	m["rib"].set_shader_parameter("patch_lo", 0.82)
	m["hellstone"] = gore_mat("wall_brick", Color(0.65, 0.5, 0.46), 1.4, 1.0, 1.0, top, ground_y, patch_lo)
	return m


func gore_mat(tex_name: String, tint: Color, tile: float, flesh: float, blood: float, top: float, ground_y: float, patch_lo: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = gore_shader
	var path: String = TEX_DIR + tex_name + ".png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("tile", tile)
	mat.set_shader_parameter("ground_y", ground_y)
	mat.set_shader_parameter("flesh_amount", flesh)
	mat.set_shader_parameter("blood_amount", blood)
	mat.set_shader_parameter("top_height", top)
	mat.set_shader_parameter("patch_lo", patch_lo)
	return mat


func flesh_mat(pulse: float, phase: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = flesh_shader
	mat.set_shader_parameter("pulse", pulse)
	mat.set_shader_parameter("phase", phase)
	return mat


func floor_mat(blood: float, crack: float, ritual: float, centre_world: Vector3, slab: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = floor_shader
	var path: String = TEX_DIR + "floor.png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("ritual_center", Vector2(centre_world.x, centre_world.z))
	mat.set_shader_parameter("ritual_on", ritual)
	mat.set_shader_parameter("blood_amount", blood)
	mat.set_shader_parameter("crack_energy", crack)
	mat.set_shader_parameter("slab", slab)
	return mat
