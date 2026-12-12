extends Node

# Builds a compact walled arena around the player's start position at runtime:
# four tall walls, scattered cover (low walls, blocks, pillars, platforms) and one
# raised platform with ramps. Everything is placed relative to the real ground the
# player stands on, so it works whatever the level geometry underneath looks like.
#
# Created by the WaveSpawner. When finished it tells the spawner where the arena is
# (spawner.arena_rect) so enemies never spawn outside the walls.

var size: float = 100.0          # arena width and depth in metres
var cover_count: int = 12
var wall_height: float = 42.0
var wall_thickness: float = 4.0
var seed_value: int = 7          # same seed = same layout every run
var atmosphere: bool = true      # dark sky, fog, dim light, wet floor. false = old look
var fog_density: float = 0.008           # distance fog (walls fade out at the far end)
var ground_fog_density: float = 0.08     # extra mist that sits low, around knee height
var ground_fog_height: float = 5.0       # metres above the arena floor
var ambient_energy: float = 0.35         # raise this if it gets too dark to play

const WALL_SHADER := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.04, 0.04, 0.05, 1.0);
uniform vec4 line_color : source_color = vec4(0.9, 0.2, 0.1, 1.0);
uniform float cell_size = 4.0;
uniform float line_energy = 1.2;
varying vec3 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}
void fragment() {
	vec3 an = abs(ln);
	vec2 p;
	if (an.y > 0.7) {
		p = lp.xz;
	} else if (an.x > an.z) {
		p = lp.zy;
	} else {
		p = lp.xy;
	}
	vec2 q = p / cell_size;
	vec2 g = abs(fract(q - 0.5) - 0.5) / fwidth(q);
	float l = 1.0 - clamp(min(g.x, g.y) / 1.5, 0.0, 1.0);
	ALBEDO = mix(base_color.rgb, line_color.rgb * 0.5, l);
	EMISSION = line_color.rgb * l * line_energy;
	ROUGHNESS = 0.9;
}
"""

# Dark, wet, stained floor. Faint broken grid so it reads as the same place as the walls.
# Low roughness lets SSR throw the red wall lines back up off the ground.
const FLOOR_SHADER := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.022, 0.016, 0.016, 1.0);
uniform vec4 stain_color : source_color = vec4(0.05, 0.004, 0.003, 1.0);
uniform vec4 line_color : source_color = vec4(0.9, 0.2, 0.1, 1.0);
uniform float cell_size = 12.0;
uniform float line_energy = 0.22;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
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
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float grime = fbm(p * 0.6);
	float stain = smoothstep(0.45, 0.75, fbm(p * 0.08));
	vec2 q = p / cell_size;
	vec2 g = abs(fract(q - 0.5) - 0.5) / fwidth(q);
	float l = 1.0 - clamp(min(g.x, g.y) / 1.2, 0.0, 1.0);
	l *= 0.35 + 0.65 * smoothstep(0.35, 0.7, fbm(p * 0.15 + 7.0));
	vec3 col = base_color.rgb * (0.6 + 0.8 * grime);
	col = mix(col, stain_color.rgb, stain * 0.85);
	ALBEDO = col;
	EMISSION = line_color.rgb * l * line_energy;
	ROUGHNESS = clamp(0.18 + grime * 0.35 - stain * 0.12, 0.05, 0.7);
	SPECULAR = 0.6;
}
"""

var arena_root: Node3D
var ground_y: float = 0.0
var center: Vector3 = Vector3.ZERO
var half: float = 50.0
var cover_positions: Array = []
var built: bool = false

var _player: Node3D
var _wall_material: ShaderMaterial
var _cover_material: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_build()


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

	_wall_material = _make_material(Color(0.04, 0.04, 0.05), Color(0.9, 0.2, 0.1), 4.0, 1.4)
	_cover_material = _make_material(Color(0.07, 0.07, 0.08), Color(0.55, 0.6, 0.75), 2.0, 0.8)

	_build_walls()
	_build_centerpiece()
	_build_cover()
	if atmosphere:
		_build_floor()
		_apply_atmosphere()

	var rect := Rect2(Vector2(center.x - half, center.z - half), Vector2(size, size))
	var spawner: Node = get_parent()
	if "arena_rect" in spawner:
		spawner.arena_rect = rect
	built = true


# ── Geometry helpers ─────────────────────────────────────────────────────────

func _make_material(base: Color, line: Color, cell: float, energy: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = WALL_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("line_color", line)
	mat.set_shader_parameter("cell_size", cell)
	mat.set_shader_parameter("line_energy", energy)
	return mat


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


# ── Atmosphere ───────────────────────────────────────────────────────────────

func _build_floor() -> void:
	var shader := Shader.new()
	shader.code = FLOOR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var plane := PlaneMesh.new()
	plane.size = Vector2(size + wall_thickness * 2.0, size + wall_thickness * 2.0)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "WetFloor"
	floor_mesh.mesh = plane
	floor_mesh.material_override = mat
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(floor_mesh)
	# Just above the real ground so it doesn't z-fight with it.
	floor_mesh.global_position = Vector3(center.x, ground_y + 0.05, center.z)


func _apply_atmosphere() -> void:
	var level: Node = arena_root.get_parent()

	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment

		# Sky: near-black, with a dried-blood glow low on the horizon.
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.008, 0.004, 0.004)
		sky_mat.sky_horizon_color = Color(0.11, 0.028, 0.012)
		sky_mat.ground_horizon_color = Color(0.03, 0.01, 0.006)
		sky_mat.ground_bottom_color = Color(0, 0, 0)
		sky_mat.sky_curve = 0.1
		sky_mat.sun_angle_max = 45.0     # big soft smear instead of a hard disc
		sky_mat.sun_curve = 0.35
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky

		# Dim rust ambient so the grid becomes the main light source.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.16, 0.05, 0.03)
		env.ambient_light_energy = ambient_energy

		# Fog: swallows the tops of the walls, mist crawls along the ground.
		env.fog_enabled = true
		env.fog_light_color = Color(0.09, 0.02, 0.01)
		env.fog_density = fog_density
		env.fog_sky_affect = 0.55        # keeps a little horizon glow through the fog
		env.fog_height = ground_y + ground_fog_height
		env.fog_height_density = ground_fog_density

		# Wet floor reflects the red wall lines.
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.glow_enabled = true

	# The old orange sun becomes a dim, low, dead one that shows as a smear on the horizon.
	var sun := level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(0.75, 0.18, 0.1)
		sun.light_energy = 0.7
		sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
		sun.rotation_degrees = Vector3(-7.0, 35.0, 0.0)


# ── Walls ────────────────────────────────────────────────────────────────────

func _build_walls() -> void:
	var t: float = wall_thickness
	var span: float = size + t * 2.0
	var bottom: float = ground_y - 12.0
	var height: float = wall_height
	var cy: float = bottom + height / 2.0
	var s := Vector3(span, height, t)
	_add_box(s, Vector3(center.x, cy, center.z - half - t / 2.0), 0.0, _wall_material, "WallNorth")
	_add_box(s, Vector3(center.x, cy, center.z + half + t / 2.0), 0.0, _wall_material, "WallSouth")
	_add_box(s, Vector3(center.x - half - t / 2.0, cy, center.z), PI / 2.0, _wall_material, "WallWest")
	_add_box(s, Vector3(center.x + half + t / 2.0, cy, center.z), PI / 2.0, _wall_material, "WallEast")


# ── Raised platform with a ramp on each side ─────────────────────────────────

func _build_centerpiece() -> void:
	var px: float = center.x + half * 0.45
	var pz: float = center.z + half * 0.3
	var gy = _flat_ground_at(px, pz)
	if gy == null:
		return
	var base_y: float = gy
	var plat := Vector3(14.0, 3.0, 14.0)
	_add_box(plat, Vector3(px, base_y + plat.y / 2.0 - 0.3, pz), 0.0, _cover_material, "Platform")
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
		var ramp := _add_box(Vector3(length, thick, 10.0), Vector3(pos2.x, pos2.y, pz), 0.0, _cover_material, "Ramp")
		ramp.rotation.z = -side * angle


# ── Scattered cover ──────────────────────────────────────────────────────────

func _build_cover() -> void:
	# kind: [width range, height range, depth range, weight]
	var kinds: Array = [
		{"name": "LowWall",  "w": Vector2(6, 10), "h": Vector2(1.1, 1.4), "d": Vector2(1.0, 1.6), "weight": 4},
		{"name": "Block",    "w": Vector2(5, 7),  "h": Vector2(3.0, 3.6), "d": Vector2(5, 7),     "weight": 3},
		{"name": "Pillar",   "w": Vector2(2.5, 3.5), "h": Vector2(8, 11), "d": Vector2(2.5, 3.5), "weight": 3},
		{"name": "HighBlock", "w": Vector2(8, 10), "h": Vector2(4.0, 4.6), "d": Vector2(8, 10),   "weight": 2},
	]
	var placed: int = 0
	var attempts: int = 0
	while placed < cover_count and attempts < 300:
		attempts += 1
		var x: float = center.x + _rng.randf_range(-half + 8.0, half - 8.0)
		var z: float = center.z + _rng.randf_range(-half + 8.0, half - 8.0)
		var p := Vector2(x, z)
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
		_add_box(Vector3(w, h, d), Vector3(x, gy + h / 2.0 - 0.3, z), yaw, _cover_material, "%s%d" % [k["name"], placed])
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
