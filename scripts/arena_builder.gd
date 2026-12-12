extends Node

# Builds a compact walled arena around the player's start position at runtime:
# four tall walls, scattered cover (low walls, blocks, pillars, platforms) and one
# raised platform with ramps. Everything is placed relative to the real ground the
# player stands on, so it works whatever the level geometry underneath looks like.
#
# Look: slaughterhouse / flesh bunker meets hell. Retro low-res CC0 textures for the base
# surfaces, with blood, flesh, veins and glowing floor cracks generated in the shaders.
# Plus procedural props: meat rails with chains and carcasses, gibs, pulsing flesh growths,
# flickering ember lights.
#
# Created by the WaveSpawner. When finished it tells the spawner where the arena is
# (spawner.arena_rect) so enemies never spawn outside the walls.

var size: float = 100.0          # arena width and depth in metres
var cover_count: int = 12
var chamfer: float = 24.0        # corner cut: the arena is an octagon (convex, so enemies can't get stuck on the perimeter)
var wall_height: float = 30.0   # 18m above the floor (12m sunk below). Low enough to see the skyline over it
var wall_thickness: float = 4.0
var seed_value: int = 7          # same seed = same layout every run

var atmosphere: bool = true      # dark sky, fog, dim light, wet floor. false = old look
var backdrop: bool = true        # burning ruined skyline, hell spires, rifts in the sky
var gore_props: bool = true      # carcasses, chains, gibs, flesh growths, ember lights
var fog_density: float = 0.008           # distance fog (walls fade out at the far end)
var ground_fog_density: float = 0.08     # extra mist that sits low, around knee height
var ground_fog_height: float = 5.0       # metres above the arena floor
var ambient_energy: float = 0.8          # raise this if it gets too dark to play

const TEX_DIR := "res://assets/arena/"

# Shared noise used by all three shaders.
const NOISE_GLSL := """
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}
float heartbeat(float t) {
	return pow(max(sin(t), 0.0), 6.0) * 0.6 + pow(max(sin(t - 0.9), 0.0), 6.0) * 0.4;
}
"""

# Walls and cover: retro texture + blood splatter, drips, blood rising from the floor,
# and flesh with pulsing veins creeping down from the top and in patches.
const GORE_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.5, 0.4, 0.38);
uniform float tile = 8.0;            // metres per texture repeat
uniform float ground_y = 0.0;
uniform float flesh_amount = 1.0;
uniform float blood_amount = 1.0;
uniform float top_height = 30.0;     // visible wall height, flesh grows toward this
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float h = wp.y - ground_y;
	bool is_top = abs(wn.y) > 0.7;
	float u = is_top ? wp.x : dot(wp.xz, vec2(-wn.z, wn.x));
	float v = is_top ? wp.z : h;
	vec2 p = vec2(u, v);

	vec3 col = texture(tex, p / tile).rgb * tint;

	// Blood: splatter blotches, pooling up from the floor, long drips.
	float splat = smoothstep(0.74, 0.82, fbm(p * 0.35) + fbm(p * 2.5) * 0.12);
	float rise = 1.0 - smoothstep(0.0, 1.1, h + (fbm(p * 0.8) - 0.5) * 2.0);
	float cx = floor(u * 2.5);
	float hc = hash21(vec2(cx, 1.7));
	float fx = abs(fract(u * 2.5) - 0.5);
	float thin = 1.0 - smoothstep(0.0, 0.12 * hc + 0.03, fx);
	float y0 = 2.0 + hc * top_height * 0.6;
	float drip_len = 2.0 + hash21(vec2(cx, 9.1)) * 9.0;
	float drip = thin * step(h, y0) * (1.0 - smoothstep(0.0, drip_len, y0 - h));
	drip *= (hc > 0.72 && !is_top) ? 1.0 : 0.0;
	float blood = clamp(max(max(splat, rise), drip), 0.0, 1.0) * blood_amount;
	vec3 blood_col = mix(vec3(0.34, 0.015, 0.01), vec3(0.12, 0.005, 0.004), fbm(p * 1.7));
	col = mix(col, blood_col, blood * 0.9);

	// Flesh: creeps down from the top and grows in patches. Veins throb.
	float beat = heartbeat(TIME * 2.4);
	float patch = smoothstep(0.70, 0.76, fbm(p * 0.06 + 3.0));
	float up = smoothstep(top_height * 0.6, top_height * 0.9, h + (fbm(p * 0.12) - 0.5) * 14.0);
	float fm = clamp(max(patch * 0.9, up), 0.0, 1.0) * flesh_amount;
	vec2 w = p * 0.5 + vec2(fbm(p * 0.4), fbm(p * 0.4 + 5.0)) * 2.0;
	float ridge = 1.0 - abs(fbm(w) * 2.0 - 1.0);
	float veins = smoothstep(0.82, 0.97, ridge);
	vec3 flesh_col = mix(vec3(0.22, 0.025, 0.03), vec3(0.45, 0.08, 0.07), fbm(p * 1.2));
	flesh_col = mix(flesh_col, vec3(0.1, 0.01, 0.02), veins * 0.6);
	col = mix(col, flesh_col, fm);

	float wet = max(blood, fm);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.18, wet);
	SPECULAR = mix(0.2, 0.7, wet);
	EMISSION = vec3(0.6, 0.04, 0.03) * veins * fm * (0.12 + beat * 0.8);
}
"""

# Floor: dirty concrete, glossy blood pools (SSR reflects the ember lights), hell cracks that glow.
const FLOOR_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float crack_energy = 1.2;
uniform vec2 ritual_center = vec2(0.0);
varying vec3 wp;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	vec3 col = texture(tex, p / tile).rgb * vec3(0.62, 0.56, 0.52);
	float grime = fbm(p * 0.5);
	col *= 0.6 + 0.7 * grime;

	float pool_n = fbm(p * 0.045 + 11.0);
	float pool = smoothstep(0.57, 0.63, pool_n);
	float rim = smoothstep(0.52, 0.57, pool_n) * (1.0 - pool);
	float spots = smoothstep(0.72, 0.78, fbm(p * 0.4 + 4.0));
	float wet = max(pool, spots);
	col = mix(col, vec3(0.2, 0.025, 0.015), rim * 0.8);
	col = mix(col, vec3(0.14, 0.006, 0.005), wet * 0.95);

	float c = fbm(p * 0.09 + 2.0);
	float crack = 1.0 - smoothstep(0.0, 0.018, abs(c - 0.5));
	crack *= smoothstep(0.4, 0.6, fbm(p * 0.05 + 9.0));
	crack *= 1.0 - wet;
	float heat = 0.5 + 0.5 * sin(TIME * 1.3 + p.x * 0.05);

	// Summoning circle etched into the floor around the player's start.
	vec2 rc = p - ritual_center;
	float d = length(rc);
	float ang = atan(rc.y, rc.x);
	float ring1 = 1.0 - smoothstep(0.0, 0.2, abs(d - 10.0));
	float ring2 = 1.0 - smoothstep(0.0, 0.13, abs(d - 7.5));
	float spokes = (1.0 - smoothstep(0.0, 0.07, abs(sin(ang * 4.0)))) * step(7.5, d) * step(d, 10.0);
	float ritual = max(max(ring1, ring2), spokes);
	col = mix(col, vec3(0.04, 0.012, 0.01), step(d, 10.4) * 0.6);

	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.7 - grime * 0.2, 0.05, wet), 0.05, 0.8);
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.22, 0.04) * crack * (0.8 + 0.6 * heat) * crack_energy
			+ vec3(1.0, 0.3, 0.05) * ritual * (1.2 + 0.6 * heat);
}
"""

# Props (carcasses, flesh growths): pulsing wet flesh with veins. Object-space noise, so
# it stays put when the carcasses sway.
const FLESH_SHADER := """
shader_type spatial;
uniform float pulse = 1.0;
uniform float phase = 0.0;
varying vec3 lp;
//NOISE//
void vertex() {
	lp = VERTEX;
	VERTEX += NORMAL * heartbeat(TIME * 2.4 + phase) * 0.06 * pulse;
}
void fragment() {
	vec3 q = lp * 2.2;
	float n = fbm(q.xy + q.z * 1.3);
	float ridge = 1.0 - abs(fbm(q.yz * 1.5 + q.x) * 2.0 - 1.0);
	float veins = smoothstep(0.8, 0.96, ridge);
	vec3 base = mix(vec3(0.20, 0.02, 0.03), vec3(0.5, 0.1, 0.09), n);
	base = mix(base, vec3(0.08, 0.005, 0.01), veins * 0.6);
	ALBEDO = base;
	ROUGHNESS = 0.2;
	SPECULAR = 0.8;
	EMISSION = vec3(0.7, 0.04, 0.03) * veins * (0.1 + heartbeat(TIME * 2.4 + phase) * 0.9);
}
"""

# Hell sky: dark dome, lit red clouds, glowing rifts tearing open, a black eclipse sun.
const SKY_SHADER := """
shader_type sky;
uniform vec3 sun_dir = vec3(0.3, 0.45, 0.84);
//NOISE//
void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.22, 0.05, 0.02), vec3(0.012, 0.004, 0.004), pow(up, 0.45));
	if (d.y < 0.0) {
		col = vec3(0.03, 0.01, 0.006);
	}
	vec2 uv = d.xz / (abs(d.y) * 0.8 + 0.35);
	float t = TIME * 0.012;
	float clouds = fbm(uv * 1.3 + vec2(t, t * 0.5));
	col += vec3(0.28, 0.035, 0.015) * smoothstep(0.42, 0.78, clouds) * (0.25 + up);
	float rn = fbm(uv * 0.9 + 3.0 + vec2(0.0, t * 3.0));
	float rift = 1.0 - smoothstep(0.0, 0.03, abs(rn - 0.5));
	rift *= smoothstep(0.05, 0.4, d.y);
	col += vec3(1.0, 0.3, 0.05) * rift * (0.9 + 0.3 * sin(TIME * 0.7 + uv.x * 3.0));
	float a = dot(d, normalize(sun_dir));
	float disc = smoothstep(0.9945, 0.9950, a);
	col += vec3(1.0, 0.25, 0.05) * pow(max(a, 0.0), 80.0) * 1.5;
	col = mix(col, vec3(0.0), disc);
	COLOR = col;
}
"""

# Distant silhouettes: burnt-out towers with fires in the windows, and lava-veined spires.
# Unshaded, does its own haze so it sits properly against the sky.
const BACKDROP_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float lava = 0.0;
uniform vec3 arena_center = vec3(0.0);
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 horizon = vec3(0.22, 0.05, 0.02);
	float dist = length(wp.xz - arena_center.xz);
	float h = wp.y - arena_center.y;
	bool is_top = wn.y > 0.7;
	float u = dot(wp.xz, vec2(-wn.z, wn.x));
	vec3 col = vec3(0.014, 0.009, 0.009);
	col += horizon * 0.9 * (1.0 - smoothstep(0.0, 45.0, h));
	vec2 cell = vec2(u / 4.0, h / 5.0);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	float lit = step(0.93, hash21(id + 3.7));
	float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.7) * lit;
	win *= is_top ? 0.0 : 1.0;
	col += vec3(1.0, 0.35, 0.08) * win * (0.7 + 0.3 * sin(TIME * 3.0 + hash21(id) * 20.0)) * (1.0 - lava);
	if (lava > 0.5) {
		float rn = fbm(vec2(u * 0.05, h * 0.04) + TIME * 0.02);
		float vein = 1.0 - smoothstep(0.0, 0.035, abs(rn - 0.5));
		col += vec3(1.0, 0.3, 0.04) * vein * 1.6;
	}
	col = mix(col, horizon * 0.55, (1.0 - exp(-dist * 0.004)) * 0.5);
	ALBEDO = col;
}
"""

var arena_root: Node3D
var ground_y: float = 0.0
var center: Vector3 = Vector3.ZERO
var half: float = 50.0
var cover_positions: Array = []
var built: bool = false

var _player: Node3D
var _rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _gore_shader: Shader
var _flesh_shader: Shader
var _carcasses: Array = []
var _lights: Array = []
var _time: float = 0.0


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	if not built:
		return
	_time += delta
	for c in _carcasses:
		if is_instance_valid(c):
			var ph: float = c.get_meta("ph")
			c.rotation.z = sin(_time * 0.5 + ph) * 0.05
			c.rotation.x = cos(_time * 0.37 + ph) * 0.04
	for l in _lights:
		if is_instance_valid(l):
			var ph: float = l.get_meta("ph")
			var base: float = l.get_meta("base")
			l.light_energy = base * (0.72 + 0.28 * sin(_time * 13.0 + ph) * sin(_time * 7.3 + ph * 1.7))


func _build() -> void:
	# Wait for the level's physics bodies to be registered before casting rays.
	await get_tree().physics_frame
	await get_tree().physics_frame

	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		push_warning("ArenaBuilder: no player found, arena not built")
		return

	var level: Node = get_parent().get_parent()
	if level == null:
		level = get_tree().current_scene
	arena_root = Node3D.new()
	arena_root.name = "Arena"
	level.add_child(arena_root)

	half = size / 2.0
	_rng.seed = seed_value

	# Ground under the player = the ground the whole arena is built on.
	var start: Vector3 = _player.global_position
	var hit: Dictionary = _ray_down(start + Vector3(0, 2, 0), 300.0)
	ground_y = hit["position"].y if not hit.is_empty() else start.y - 1.0
	center = Vector3(start.x, ground_y, start.z)

	_make_materials()
	_build_walls()
	_build_centerpiece()
	_build_nests()
	_build_cover()
	if atmosphere:
		_build_floor()
		_apply_atmosphere()
	if backdrop:
		_build_backdrop()
	if gore_props:
		_build_rails_and_carcasses()
		_build_growths()
		_build_gibs()
		_build_ember_lights()

	# The spawner only knows rectangles: give it the biggest square that fits inside the octagon.
	var inner: float = half - chamfer / 2.0
	var rect := Rect2(Vector2(center.x - inner, center.z - inner), Vector2(inner * 2.0, inner * 2.0))
	var spawner: Node = get_parent()
	if "arena_rect" in spawner:
		spawner.arena_rect = rect
	built = true


# ── Materials ────────────────────────────────────────────────────────────────

func _make_materials() -> void:
	_gore_shader = Shader.new()
	_gore_shader.code = GORE_SHADER.replace("//NOISE//", NOISE_GLSL)
	_flesh_shader = Shader.new()
	_flesh_shader.code = FLESH_SHADER.replace("//NOISE//", NOISE_GLSL)

	var top: float = wall_height - 12.0
	_mats["wall_ns"] = _gore_mat("wall_concrete", Color(0.85, 0.78, 0.74), 8.0, 1.0, 1.0, top)
	_mats["wall_ew"] = _gore_mat("wall_brick", Color(0.9, 0.8, 0.76), 6.0, 1.0, 1.0, top)
	_mats["rust"] = _gore_mat("cover_rust", Color(0.9, 0.8, 0.72), 5.0, 0.2, 0.8, top)
	_mats["brick"] = _gore_mat("wall_brick", Color(0.85, 0.75, 0.7), 4.0, 0.2, 1.0, top)
	_mats["concrete"] = _gore_mat("wall_concrete", Color(0.8, 0.72, 0.68), 5.0, 0.15, 1.0, top)
	_mats["corrugated"] = _gore_mat("cover_corrugated", Color(0.8, 0.72, 0.68), 4.0, 0.2, 0.9, top)
	_mats["plate"] = _gore_mat("cover_plate", Color(0.75, 0.68, 0.65), 4.0, 0.0, 0.8, top)
	_mats["rail"] = _gore_mat("cover_rust", Color(0.4, 0.3, 0.28), 3.0, 0.0, 0.3, top)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.12, 0.1, 0.1)
	steel.metallic = 0.8
	steel.roughness = 0.45
	_mats["steel"] = steel

	var meat := StandardMaterial3D.new()
	meat.albedo_color = Color(0.3, 0.025, 0.03)
	meat.roughness = 0.25
	_mats["gib_meat"] = meat

	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.62, 0.57, 0.46)
	bone.roughness = 0.85
	_mats["gib_bone"] = bone


func _gore_mat(tex_name: String, tint: Color, tile: float, flesh: float, blood: float, top: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _gore_shader
	var path: String = TEX_DIR + tex_name + ".png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("tile", tile)
	mat.set_shader_parameter("ground_y", ground_y)
	mat.set_shader_parameter("flesh_amount", flesh)
	mat.set_shader_parameter("blood_amount", blood)
	mat.set_shader_parameter("top_height", top)
	return mat


func _flesh_mat(pulse: float, phase: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _flesh_shader
	mat.set_shader_parameter("pulse", pulse)
	mat.set_shader_parameter("phase", phase)
	return mat


# ── Geometry helpers ─────────────────────────────────────────────────────────

func _add_box(box_size: Vector3, pos: Vector3, yaw: float, material: Material, node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mesh.mesh = bm
	mesh.material_override = material
	body.add_child(mesh)
	arena_root.add_child(body)
	body.global_position = pos
	body.rotation.y = yaw
	return body


# Visual only, no collision.
func _add_mesh(mesh: Mesh, pos: Vector3, material: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(mi)
	mi.global_position = pos
	return mi


func _add_multimesh(mesh: Mesh, transforms: Array, material: Material, node_name: String) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(mmi)
	mmi.global_position = Vector3.ZERO   # transforms above are world space


func _ray_down(from: Vector3, length: float, exclude_player: bool = true) -> Dictionary:
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, length, 0))
	if exclude_player and _player is CollisionObject3D:
		query.exclude = [(_player as CollisionObject3D).get_rid()]
	return space.intersect_ray(query)


# Flat, walkable ground close to the arena floor level at this x/z? Returns its y or null.
func _flat_ground_at(x: float, z: float) -> Variant:
	var hit: Dictionary = _ray_down(Vector3(x, ground_y + 25.0, z), 60.0)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit["normal"]
	var y: float = hit["position"].y
	if normal.y < 0.9 or absf(y - ground_y) > 2.0:
		return null
	return y


func _in_arena(p: Vector2, margin: float) -> bool:
	var dx: float = absf(p.x - center.x)
	var dz: float = absf(p.y - center.z)
	return dx <= half - margin and dz <= half - margin and dx + dz <= (half * 2.0 - chamfer) - margin * 1.414


func _rand_in_arena(margin: float) -> Vector2:
	var p := Vector2.ZERO
	for i in 20:
		p = Vector2(
			center.x + _rng.randf_range(-half + margin, half - margin),
			center.z + _rng.randf_range(-half + margin, half - margin))
		if _in_arena(p, margin):
			return p
	return Vector2(center.x, center.z)


# ── Atmosphere ───────────────────────────────────────────────────────────────

func _build_floor() -> void:
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = FLOOR_SHADER.replace("//NOISE//", NOISE_GLSL)
	mat.shader = shader
	var path: String = TEX_DIR + "floor.png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("ritual_center", Vector2(center.x, center.z))
	var plane := PlaneMesh.new()
	plane.size = Vector2(size + wall_thickness * 2.0, size + wall_thickness * 2.0)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "BloodFloor"
	floor_mesh.mesh = plane
	floor_mesh.material_override = mat
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(floor_mesh)
	# Just above the real ground so it doesn't z-fight with it.
	floor_mesh.global_position = Vector3(center.x, ground_y + 0.05, center.z)


func _apply_atmosphere() -> void:
	var level: Node = arena_root.get_parent()

	# The old orange sun becomes a dim dead one. The sky draws a black eclipse in its direction.
	var sun_dir := Vector3(0.4, 0.47, 0.78).normalized()
	var sun := level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(0.85, 0.5, 0.35)
		sun.light_energy = 1.0
		sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		sun.rotation_degrees = Vector3(-28.0, 35.0, 0.0)
		sun_dir = sun.global_transform.basis.z

	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment

		# Sky: custom hell sky (see SKY_SHADER). Cheap radiance settings, it animates.
		var sky_shader := Shader.new()
		sky_shader.code = SKY_SHADER.replace("//NOISE//", NOISE_GLSL)
		var sky_mat := ShaderMaterial.new()
		sky_mat.shader = sky_shader
		sky_mat.set_shader_parameter("sun_dir", sun_dir)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.background_mode = Environment.BG_SKY
		env.sky = sky

		# Dim rust ambient so the ember lights and glowing cracks do the real work.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.32, 0.22, 0.2)
		env.ambient_light_energy = ambient_energy

		# Fog: swallows the tops of the walls, mist crawls along the ground.
		env.fog_enabled = true
		env.fog_light_color = Color(0.07, 0.035, 0.03)
		env.fog_density = fog_density
		env.fog_sky_affect = 0.2         # keep the sky dramatic, fog mostly stays in the arena
		env.fog_height = ground_y + ground_fog_height
		env.fog_height_density = ground_fog_density

		# Wet floor reflects the embers.
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.glow_enabled = true


# ── Walls ────────────────────────────────────────────────────────────────────

func _build_walls() -> void:
	var t: float = wall_thickness
	var c: float = chamfer
	var bottom: float = ground_y - 12.0
	var height: float = wall_height
	var cy: float = bottom + height / 2.0
	var s := Vector3(size - c * 2.0 + t * 2.0, height, t)
	_add_box(s, Vector3(center.x, cy, center.z - half - t / 2.0), 0.0, _mats["wall_ns"], "WallNorth")
	_add_box(s, Vector3(center.x, cy, center.z + half + t / 2.0), 0.0, _mats["wall_ns"], "WallSouth")
	_add_box(s, Vector3(center.x - half - t / 2.0, cy, center.z), PI / 2.0, _mats["wall_ew"], "WallWest")
	_add_box(s, Vector3(center.x + half + t / 2.0, cy, center.z), PI / 2.0, _mats["wall_ew"], "WallEast")
	# The four cut corners.
	var diag := Vector3(c * sqrt(2.0) + t * 2.0, height, t)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var n := Vector2(sx, sz).normalized()
			var mid := Vector2(center.x + sx * (half - c / 2.0), center.z + sz * (half - c / 2.0))
			var pos: Vector2 = mid + n * (t / 2.0)
			_add_box(diag, Vector3(pos.x, cy, pos.y), atan2(-n.x, -n.y), _mats["wall_ew"], "WallCorner")


# ── Raised platform with a ramp on each side ─────────────────────────────────

func _build_centerpiece() -> void:
	var px: float = center.x + half * 0.45
	var pz: float = center.z + half * 0.3
	var gy = _flat_ground_at(px, pz)
	if gy == null:
		return
	var base_y: float = gy
	var plat := Vector3(14.0, 3.0, 14.0)
	_add_box(plat, Vector3(px, base_y + plat.y / 2.0 - 0.3, pz), 0.0, _mats["plate"], "Platform")
	cover_positions.append(Vector2(px, pz))
	# Keep other cover away from the platform and its ramps.
	for dx in [-20.0, -13.0, 13.0, 20.0]:
		cover_positions.append(Vector2(px + dx, pz))

	var rise: float = plat.y - 0.3
	var run: float = 12.0
	var angle: float = atan2(rise, run)
	var length: float = sqrt(run * run + rise * rise)
	var thick: float = 0.6
	for side in [1.0, -1.0]:
		# Slope line goes from the platform edge (top) down to the ground.
		var edge_x: float = px + side * (plat.x / 2.0)
		var mid := Vector2(edge_x + side * run / 2.0, base_y + rise / 2.0)
		var normal := Vector2(side * sin(angle), cos(angle))   # points up and away from the platform
		var pos2: Vector2 = mid - normal * (thick / 2.0)
		var ramp := _add_box(Vector3(length, thick, 10.0), Vector3(pos2.x, pos2.y, pz), 0.0, _mats["plate"], "Ramp")
		ramp.rotation.z = -side * angle


# ── Sandbag nests: a crescent of low wall in each cut corner ─────────────────

func _build_nests() -> void:
	var seg_w: float = 3.8
	var h: float = 1.5
	for k in 4:
		var a: float = PI / 4.0 + k * PI / 2.0
		var c2 := Vector2(center.x, center.z) + Vector2(cos(a), sin(a)) * 31.0
		cover_positions.append(c2)
		var face: float = a + PI        # the crescent faces the middle of the arena
		for i in 5:
			var phi: float = face + deg_to_rad(-50.0 + i * 25.0)
			var px: float = c2.x + cos(phi) * 7.0
			var pz: float = c2.y + sin(phi) * 7.0
			var gy = _flat_ground_at(px, pz)
			if gy == null:
				continue
			_add_box(Vector3(seg_w, h, 1.3), Vector3(px, gy + h / 2.0 - 0.3, pz), atan2(-cos(phi), -sin(phi)), _mats["brick"], "Nest%d_%d" % [k, i])


# ── Scattered cover ──────────────────────────────────────────────────────────

func _build_cover() -> void:
	# kind: [width range, height range, depth range, weight, material]
	var kinds: Array = [
		{"name": "LowWall",  "w": Vector2(6, 10), "h": Vector2(1.1, 1.4), "d": Vector2(1.0, 1.6), "weight": 4, "mat": "brick"},
		{"name": "Block",    "w": Vector2(5, 7),  "h": Vector2(3.0, 3.6), "d": Vector2(5, 7),     "weight": 3, "mat": "rust"},
		{"name": "Pillar",   "w": Vector2(2.5, 3.5), "h": Vector2(8, 11), "d": Vector2(2.5, 3.5), "weight": 3, "mat": "concrete"},
		{"name": "HighBlock", "w": Vector2(8, 10), "h": Vector2(4.0, 4.6), "d": Vector2(8, 10),   "weight": 2, "mat": "corrugated"},
	]
	var placed: int = 0
	var attempts: int = 0
	while placed < cover_count and attempts < 300:
		attempts += 1
		var x: float = center.x + _rng.randf_range(-half + 8.0, half - 8.0)
		var z: float = center.z + _rng.randf_range(-half + 8.0, half - 8.0)
		var p := Vector2(x, z)
		if not _in_arena(p, 8.0):
			continue
		if p.distance_to(Vector2(center.x, center.z)) < 12.0:
			continue    # keep the player's start clear
		var too_close := false
		for q in cover_positions:
			if p.distance_to(q) < 11.0:
				too_close = true
				break
		if too_close:
			continue
		var gy = _flat_ground_at(x, z)
		if gy == null:
			continue
		var k: Dictionary = _pick_kind(kinds)
		var w: float = _rng.randf_range(k["w"].x, k["w"].y)
		var h: float = _rng.randf_range(k["h"].x, k["h"].y)
		var d: float = _rng.randf_range(k["d"].x, k["d"].y)
		var yaw: float = deg_to_rad(_rng.randi_range(0, 11) * 15.0)
		_add_box(Vector3(w, h, d), Vector3(x, gy + h / 2.0 - 0.3, z), yaw, _mats[k["mat"]], "%s%d" % [k["name"], placed])
		cover_positions.append(p)
		placed += 1


func _pick_kind(kinds: Array) -> Dictionary:
	var total: float = 0.0
	for k in kinds:
		total += k["weight"]
	var roll: float = _rng.randf() * total
	for k in kinds:
		roll -= k["weight"]
		if roll <= 0.0:
			return k
	return kinds[0]


# ── Backdrop ─────────────────────────────────────────────────────────────────

func _build_backdrop() -> void:
	var shader := Shader.new()
	shader.code = BACKDROP_SHADER.replace("//NOISE//", NOISE_GLSL)
	var ruin_mat := ShaderMaterial.new()
	ruin_mat.shader = shader
	ruin_mat.set_shader_parameter("arena_center", center)
	var spire_mat := ShaderMaterial.new()
	spire_mat.shader = shader
	spire_mat.set_shader_parameter("arena_center", center)
	spire_mat.set_shader_parameter("lava", 1.0)

	var box := BoxMesh.new()
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 1.0
	spire.height = 1.0
	spire.radial_segments = 5

	var rng := RandomNumberGenerator.new()    # own seed so the skyline never shifts the arena layout
	rng.seed = seed_value + 99
	var ruin_xf: Array = []
	var spire_xf: Array = []

	# Ring of burnt-out towers, each with a broken, leaning top.
	for i in 44:
		var ang: float = (i + rng.randf_range(-0.4, 0.4)) / 44.0 * TAU
		var dist: float = rng.randf_range(115.0, 165.0)
		var w: float = rng.randf_range(10.0, 26.0)
		var d: float = rng.randf_range(10.0, 24.0)
		var h: float = rng.randf_range(60.0, 140.0)   # tall enough to clear the arena walls
		var base := Vector3(center.x + cos(ang) * dist, ground_y - 25.0, center.z + sin(ang) * dist)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
		ruin_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(w, h, d)), base + Vector3(0, h / 2.0, 0)))
		var chunk_h: float = h * rng.randf_range(0.15, 0.3)
		var chunk := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
		ruin_xf.append(Transform3D(chunk * Basis.from_scale(Vector3(w * 0.55, chunk_h, d * 0.55)), base + Vector3(rng.randf_range(-3.0, 3.0), h + chunk_h * 0.3, rng.randf_range(-3.0, 3.0))))

	# Far ring of lava-veined spires. Hell breaking through behind the ruins.
	for i in 16:
		var ang: float = (i + rng.randf_range(-0.4, 0.4)) / 16.0 * TAU
		var dist: float = rng.randf_range(230.0, 320.0)
		var rad: float = rng.randf_range(30.0, 60.0)
		var hgt: float = rng.randf_range(100.0, 230.0)
		var base := Vector3(center.x + cos(ang) * dist, ground_y - 30.0, center.z + sin(ang) * dist)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
		spire_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(rad, hgt, rad)), base + Vector3(0, hgt / 2.0, 0)))

	_add_multimesh(box, ruin_xf, ruin_mat, "BackdropRuins")
	_add_multimesh(spire, spire_xf, spire_mat, "BackdropSpires")


# ── Gore props ───────────────────────────────────────────────────────────────

# A meat rail along each wall, with chains and hanging carcasses.
func _build_rails_and_carcasses() -> void:
	var rail_y: float = ground_y + 7.0
	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.045
	link_mesh.outer_radius = 0.095
	link_mesh.rings = 8
	link_mesh.ring_segments = 6
	var carcass_mesh := CapsuleMesh.new()
	carcass_mesh.radius = 0.42
	carcass_mesh.height = 2.3
	carcass_mesh.radial_segments = 8
	carcass_mesh.rings = 3

	var link_xf: Array = []
	# [inward normal, along-wall axis]
	var sides: Array = [
		[Vector3(0, 0, 1), Vector3(1, 0, 0)],    # north wall
		[Vector3(0, 0, -1), Vector3(1, 0, 0)],   # south wall
		[Vector3(1, 0, 0), Vector3(0, 0, 1)],    # west wall
		[Vector3(-1, 0, 0), Vector3(0, 0, 1)],   # east wall
	]
	var idx: int = 0
	for s in sides:
		var n: Vector3 = s[0]
		var a: Vector3 = s[1]
		var wall_face: Vector3 = center - n * half
		var rail_center := Vector3(wall_face.x, rail_y, wall_face.z) + n * 1.8

		var rail := BoxMesh.new()
		var rail_len: float = size - chamfer * 2.0 - 4.0
		rail.size = Vector3(rail_len, 0.22, 0.22) if absf(a.x) > 0.5 else Vector3(0.22, 0.22, rail_len)
		_add_mesh(rail, rail_center, _mats["rail"], "MeatRail%d" % idx)

		for i in 3:
			var off: float = _rng.randf_range(-(half - chamfer - 3.0), half - chamfer - 3.0)
			var chain_len: float = _rng.randf_range(2.8, 5.0)
			var anchor: Vector3 = rail_center + a * off
			var links: int = int(chain_len / 0.13)
			for j in links:
				var pos := anchor - Vector3(0, 0.12 + j * 0.13, 0)
				var b := Basis(Vector3.UP, (j % 2) * PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0)
				link_xf.append(Transform3D(b, pos))
			var ph: float = _rng.randf_range(0.0, TAU)
			var carcass := _add_mesh(carcass_mesh, anchor - Vector3(0, chain_len + 1.1, 0), _flesh_mat(0.3, ph), "Carcass%d_%d" % [idx, i])
			carcass.scale = Vector3(1.0, _rng.randf_range(0.9, 1.15), 0.8)
			carcass.set_meta("ph", ph)
			_carcasses.append(carcass)
		idx += 1
	_add_multimesh(link_mesh, link_xf, _mats["steel"], "Chains")


# Pulsing flesh tumours growing out of the base of the walls and a few in the open.
func _build_growths() -> void:
	var blob := SphereMesh.new()
	blob.radius = 1.0
	blob.height = 2.0
	blob.radial_segments = 12
	blob.rings = 8
	var start := Vector2(center.x, center.z)
	for g in 14:
		var pos2: Vector2
		if g < 10:
			# Against a wall.
			var side: int = g % 4
			var along: float = _rng.randf_range(-(half - chamfer - 3.0), half - chamfer - 3.0)
			var inset: float = _rng.randf_range(1.0, 2.5)
			match side:
				0: pos2 = Vector2(center.x + along, center.z - half + inset)
				1: pos2 = Vector2(center.x + along, center.z + half - inset)
				2: pos2 = Vector2(center.x - half + inset, center.z + along)
				_: pos2 = Vector2(center.x + half - inset, center.z + along)
		else:
			pos2 = _rand_in_arena(10.0)
			if pos2.distance_to(start) < 15.0:
				continue
		var ph: float = _rng.randf_range(0.0, TAU)
		var mat := _flesh_mat(1.0, ph)
		var parts: int = _rng.randi_range(3, 5)
		for k in parts:
			var r: float = _rng.randf_range(0.5, 1.4)
			var off := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
			var mi := _add_mesh(blob, Vector3(pos2.x, ground_y + r * 0.5, pos2.y) + off, mat, "Growth%d_%d" % [g, k])
			mi.scale = Vector3(r, r * _rng.randf_range(0.7, 1.2), r)


# Chunks of meat and bone scattered in clusters around the floor.
func _build_gibs() -> void:
	var meat_mesh := SphereMesh.new()
	meat_mesh.radius = 0.25
	meat_mesh.height = 0.35
	meat_mesh.radial_segments = 6
	meat_mesh.rings = 3
	var bone_mesh := CylinderMesh.new()
	bone_mesh.top_radius = 0.035
	bone_mesh.bottom_radius = 0.05
	bone_mesh.height = 0.9
	bone_mesh.radial_segments = 5
	var meat_xf: Array = []
	var bone_xf: Array = []
	var start := Vector2(center.x, center.z)
	for c in 16:
		var cp: Vector2 = _rand_in_arena(6.0)
		if cp.distance_to(start) < 6.0:
			continue
		for i in _rng.randi_range(6, 12):
			var p := cp + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU))
			b = b.scaled(Vector3(_rng.randf_range(0.4, 1.6), _rng.randf_range(0.4, 1.2), _rng.randf_range(0.4, 1.6)))
			meat_xf.append(Transform3D(b, Vector3(p.x, ground_y + 0.12, p.y)))
		for i in _rng.randi_range(2, 4):
			var p := cp + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0)
			bone_xf.append(Transform3D(b, Vector3(p.x, ground_y + 0.1, p.y)))
	_add_multimesh(meat_mesh, meat_xf, _mats["gib_meat"], "GibsMeat")
	_add_multimesh(bone_mesh, bone_xf, _mats["gib_bone"], "GibsBone")


# Dim flickering red-orange lights along the walls. They light the cover and glint on the wet floor.
func _build_ember_lights() -> void:
	for i in 8:
		var side: int = i % 4
		var along: float = _rng.randf_range(-(half - chamfer - 3.0), half - chamfer - 3.0)
		var inset: float = 3.0
		var pos := Vector3.ZERO
		match side:
			0: pos = Vector3(center.x + along, ground_y + 3.0, center.z - half + inset)
			1: pos = Vector3(center.x + along, ground_y + 3.0, center.z + half - inset)
			2: pos = Vector3(center.x - half + inset, ground_y + 3.0, center.z + along)
			_: pos = Vector3(center.x + half - inset, ground_y + 3.0, center.z + along)
		var l := OmniLight3D.new()
		l.name = "Ember%d" % i
		l.light_color = Color(1.0, 0.4, 0.12)
		l.omni_range = 36.0
		l.omni_attenuation = 1.5
		l.shadow_enabled = false
		arena_root.add_child(l)
		l.global_position = pos
		var base: float = _rng.randf_range(2.5, 4.0)
		l.light_energy = base
		l.set_meta("base", base)
		l.set_meta("ph", _rng.randf_range(0.0, TAU))
		_lights.append(l)
