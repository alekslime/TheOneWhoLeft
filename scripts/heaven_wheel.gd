extends Node3D
# The wheel of eyes in Heaven's rotunda: three turning rings around a burning heart.
# Most of the time it only watches. On the boss wave it comes down and fights:
#  - Only the eyes of the outermost ring are awake. Shoot them all out and the ring shatters,
#    the wheel sinks and reels for a moment, and the next ring wakes.
#  - With all three rings gone its heart lies open.
#  - In the story (`stares`) that does not end it: nothing that is looking can die. The one eye behind
#    the heart opens and burns you for as long as it sees you, until blink() (heaven_story.gd).
#  - It attacks with beams (a thin line follows you, stops, then fires: move or take cover),
#    a wave along the floor (jump)
#    and bursts of shots (knock them back into its eyes)

signal died
signal stare_began
signal ring_broken(left: int)      # how many rings are still whole
signal touched_floor(at: Vector3, strength: float)      # for rings in the water

const Sounds := preload("res://scripts/heaven_sounds.gd")
const HOVER_Y := 15.0              # where it hangs while it only watches
const FIGHT_Y := 8.5
const STAGGER_Y := 5.0
const EYE_LAYER := 16              # its own physics layer: shots hit it, bodies pass through
const EYE_HEALTH := 90.0
const HEART_HEALTH := 700.0
const STAGGER_TIME := 4.0

# radius, half width, engraved eyes, turning axis, turning speed, large eyes
const RINGS: Array = [
	[5.6, 1.05, 22.0, Vector3(0.25, 1.0, 0.1), 0.16, 6],
	[4.2, 0.85, 18.0, Vector3(1.0, 0.2, 0.3), -0.24, 5],
	[2.9, 0.7, 14.0, Vector3(0.2, 0.3, 1.0), 0.34, 4],
]

const BEAM_AIM := 0.85             # seconds the line follows you
const BEAM_LOCK := 0.4             # seconds it stands still before it fires
const BEAM_FIRE := 0.3
const BEAM_DAMAGE := 22.0
const BEAM_RADIUS := 0.85
const WAVE_WINDUP := 0.6           # it rears up, then drops
const WAVE_SPEED := 13.0
const WAVE_REACH := 29.0
const WAVE_DAMAGE := 18.0
const STARE_Y := 8.6
const STARE_BURN := 6.5            # a second, once it has found you
const GREAT := 5.2                 # the last eye's radius
const SHOT := preload("res://enemies/EnemyProjectile.tscn")
const SHOT_DAMAGE := 12.0

# One band of the wheel: pale metal with a row of eyes on the outer face.
const BAND_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float count = 18.0;
uniform float anger = 0.0;         // 0 = calm, 1 = a wave has just begun
uniform float shut = 0.0;
uniform vec3 player;
varying vec3 wp;
varying vec3 centre;
float rnd(float x) { return fract(sin(x * 91.7) * 4375.5); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre = MODEL_MATRIX[3].xyz;
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float light = 0.5 + 0.5 * n.y;
	vec3 col = mix(vec3(0.2, 0.17, 0.14), vec3(0.95, 0.87, 0.74), light * light);
	float x = UV.x * count;
	float id = floor(x);
	vec2 p = vec2(fract(x) - 0.5, (fract(UV.y) - 0.5) * 1.5) * 2.0;
	float blink = 1.0 - smoothstep(0.0, 0.12, abs(fract(TIME * 0.13 + rnd(id)) - 0.5));
	float open = (0.62 - 0.12 * (1.0 - anger)) * (1.0 - blink) * (1.0 - shut);
	float lid = open * (1.0 - p.x * p.x * 1.5);
	float d = abs(p.y) - lid;
	col *= 0.55 + 0.45 * smoothstep(0.0, 0.14, abs(d));                     // engraved lids
	if (d < 0.0) {
		col = vec3(1.0, 0.97, 0.92);
		vec3 to = normalize(player - wp);
		vec3 tx = normalize(dFdx(wp) * dFdy(UV.y) - dFdy(wp) * dFdx(UV.y) + vec3(1e-5));
		vec2 look = vec2(dot(to, tx) * sign(dFdx(UV.x) * dFdy(UV.y) - dFdy(UV.x) * dFdx(UV.y)), 0.0) * 0.2;
		float r = length(p - look);
		col = mix(col, mix(vec3(0.3, 0.27, 0.24), vec3(0.75, 0.02, 0.01), anger), 1.0 - smoothstep(0.3, 0.34, r));
		col = mix(col, vec3(0.01), 1.0 - smoothstep(0.14, 0.17, r));
	}
	ALBEDO = col;
}
"""

# A large eye. It always faces the player.
const EYE_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 player;
uniform float open = 0.0;          // 0 = a stone lid, 1 = wide open
uniform float glare = 0.0;         // 1 = about to fire
uniform float hurt = 0.0;          // 0..1, grows with the damage it has taken
uniform float flinch = 0.0;        // 1 right after a hit
uniform float seed = 0.0;
varying vec3 wp;
varying vec3 centre;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre = MODEL_MATRIX[3].xyz;
}
void fragment() {
	vec3 n = normalize(wp - centre);
	vec3 to = normalize(player - centre);
	vec3 side = normalize(cross(to, vec3(0.0, 1.0, 0.0)) + vec3(1e-4));
	vec3 up = cross(side, to);
	float c = dot(n, to);
	float blink = 1.0 - smoothstep(0.0, 0.05, abs(fract(TIME * 0.21 + seed) - 0.5));
	float lid = open * (1.0 - blink * (1.0 - glare)) * (0.82 - 0.3 * hurt) * (1.0 - 0.55 * flinch);
	vec3 stone = mix(vec3(0.2, 0.17, 0.14), vec3(0.9, 0.82, 0.7), 0.5 + 0.5 * n.y);
	vec3 col = vec3(1.0, 0.95, 0.88);
	float a = atan(dot(n, up), dot(n, side));
	float vein = smoothstep(0.86 - hurt * 0.7, 1.0 - hurt * 0.2, sin(a * 9.0 + sin(c * 14.0 + seed * 9.0) * 1.4)) * smoothstep(0.95, 0.2, c);
	col = mix(col, vec3(0.6, 0.02, 0.01), vein * 0.8);
	col = mix(col, vec3(0.75, 0.12, 0.08), hurt * 0.45);
	vec3 iris = mix(vec3(0.65, 0.01, 0.005), vec3(1.5, 0.35, 0.12), glare) * (0.75 + 0.35 * sin(a * 24.0));
	col = mix(col, iris, smoothstep(0.72, 0.74, c));
	col = mix(col, mix(vec3(0.005), vec3(2.0, 1.5, 1.2), glare), smoothstep(0.915 - glare * 0.02, 0.925 - glare * 0.02, c));
	float edge = abs(dot(n, up)) - lid;
	col = mix(col, stone * (0.55 + 0.45 * smoothstep(0.0, 0.15, edge)), step(0.0, edge));
	col = mix(col, stone, step(c, -0.1));
	ALBEDO = col;
}
"""

const HEART_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float hurt = 0.0;
void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(1.3, 1.24, 1.12), vec3(1.3, 0.16, 0.08), hurt * (0.35 + 0.65 * edge));
}
"""

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(1.1, 0.06, 0.03), vec3(1.6, 1.4, 1.25), smoothstep(0.45, 0.85, face));
}
"""

const SCORCH_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float age = 0.0;           // 0 = just burnt, 1 = gone
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float edge = 0.62 + 0.16 * sin(a * 7.0) * sin(a * 3.0 + 1.0) + 0.1 * sin(a * 17.0);
	float burn = 1.0 - smoothstep(edge * 0.35, edge, length(p));
	ALBEDO = mix(vec3(1.4, 0.35, 0.08), vec3(0.03, 0.025, 0.02), smoothstep(0.0, 0.16, age));
	ALPHA = burn * 0.85 * (1.0 - smoothstep(0.55, 1.0, age));
}
"""

const RAY_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = vec3(1.0, 0.9, 0.75) * face * face * UV.y * UV.y * 0.8;
}
"""

const WAVE_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
void fragment() {
	float spikes = 0.45 + 0.35 * abs(sin(UV.x * 180.0 + TIME * 9.0)) * abs(sin(UV.x * 71.0));
	if (UV.y > spikes) discard;
	ALBEDO = mix(vec3(1.5, 1.2, 1.0), vec3(1.0, 0.05, 0.02), UV.y / spikes);
}
"""


# One of the large eyes. Weapons, melee and parried shots treat it like any enemy.
class Eye extends StaticBody3D:
	signal burst(eye: Eye)
	var max_health: float = EYE_HEALTH
	var current_health: float = EYE_HEALTH
	var is_dead: bool = false
	var awake: bool = false
	var mat: ShaderMaterial
	var body: MeshInstance3D
	var _wince: Tween

	# How far from the middle a shot still counts as in the pupil (crit_spot.gd).
	func pupil() -> float:
		return 0.3

	func _flinch() -> void:
		mat.set_shader_parameter("hurt", 1.0 - current_health / max_health)
		if _wince:
			_wince.kill()
		_wince = create_tween().set_parallel(true)
		_wince.tween_method(func(x: float): mat.set_shader_parameter("flinch", x), 1.0, 0.0, 0.3)
		_wince.tween_property(body, "scale", Vector3.ONE, 0.3).from(Vector3.ONE * 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	func take_damage(amount: float) -> void:
		if is_dead or not awake:
			return
		current_health = maxf(current_health - amount, 0.0)
		if current_health <= 0.0:
			is_dead = true
			burst.emit(self)
		else:
			_flinch()


# The heart takes damage the same way, but a single blow can't end it.
class Heart extends StaticBody3D:
	signal hurt
	signal stopped
	var max_health: float = HEART_HEALTH
	var current_health: float = HEART_HEALTH
	var is_dead: bool = false

	func take_damage(amount: float) -> void:
		if is_dead:
			return
		current_health = maxf(current_health - minf(amount, 130.0), 0.0)
		hurt.emit()
		if current_health <= 0.0:
			is_dead = true
			stopped.emit()


enum State { WATCHING, WAKING, FIGHTING, REELING, DYING, GONE, STARING }

# Read by the wave spawner and the HUD's boss bar.
var max_health: float = 1.0
var current_health: float = 1.0
var is_dead: bool = false
var marks: Array = []              # where the boss bar gets a notch: health left when each ring breaks
var state: State = State.WATCHING

var player: Node3D
var anger: float = 0.0             # 1 = a wave has just begun

var stares := false
var _great: MeshInstance3D
var _great_mat: ShaderMaterial
var _found := 0.0                  # seconds it has had you in sight
var _ball: SphereMesh

var _mirror: Node3D                # parent of the upside-down copies
var _pairs: Array = []             # [mesh, its copy under the floor]
var _rings: Array = []             # [pivot, axis, speed, band, eyes]
var _band_mats: Array = []
var _heart: MeshInstance3D
var _heart_body: Heart
var _heart_mat: ShaderMaterial
var _ring: int = 0                 # the one that is awake
var _timer: float = 0.0
var _strength: float = 1.0         # grows every time it comes back
var _y: float = HOVER_Y
var _time: float = 0.0
var _pieces: Array = []            # falling parts of a broken ring: [mesh, velocity, axis, spin, rest time]
var _beams: Array = []             # running beams, see _start_beam
var _attack_timer: float = 2.0
var _attack_count: int = 0
var _windup: float = 0.0
var _beat: float = 0.0             # time to the next heartbeat
var _voices: Dictionary = {}       # sound -> its player
var _beam_mat: ShaderMaterial
var _waves: Array = []             # [mesh, radius, has hit]
var _wave_mat: ShaderMaterial
var _wave_mesh: ArrayMesh


func build(mirror: Node3D, layers: int) -> void:
	_mirror = mirror
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	_ball = ball
	for i in RINGS.size():
		var c: Array = RINGS[i]
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.basis = Basis(Vector3(0.3, 0.0, 1.0).normalized(), PI * (0.5 if i == 0 else 0.2 * i))
		var m := _material(BAND_SHADER)
		m.set_shader_parameter("count", c[2])
		_band_mats.append(m)
		var band := _mesh(_band(c[0], c[1]), m, pivot, layers)
		var eyes: Array = []
		for k in c[5]:
			var a: float = TAU * k / c[5]
			var eye := Eye.new()
			eye.mat = _material(EYE_SHADER)
			eye.mat.set_shader_parameter("seed", randf())
			eye.collision_layer = 0
			eye.collision_mask = 0
			eye.burst.connect(_on_eye_burst)
			var shape := CollisionShape3D.new()
			shape.shape = SphereShape3D.new()
			shape.shape.radius = 1.1
			eye.add_child(shape)
			pivot.add_child(eye)
			eye.position = Vector3(cos(a), 0.0, sin(a)) * float(c[0])
			eye.body = _mesh(ball, eye.mat, eye, layers)
			eyes.append(eye)
		_rings.append([pivot, (c[3] as Vector3).normalized(), c[4], band, eyes])
	var core := SphereMesh.new()
	core.radius = 1.2
	core.height = 2.4
	core.radial_segments = 24
	core.rings = 12
	_heart_mat = _material(HEART_SHADER)
	_heart_body = Heart.new()
	_heart_body.collision_layer = 0
	_heart_body.collision_mask = 0
	_heart_body.hurt.connect(func(): _heart_mat.set_shader_parameter("hurt", 1.0 - 0.75 * _heart_body.current_health / _heart_body.max_health))
	_heart_body.stopped.connect(func(): _begin_stare() if stares else _die())
	var heart_shape := CollisionShape3D.new()
	heart_shape.shape = SphereShape3D.new()
	heart_shape.shape.radius = 1.4
	_heart_body.add_child(heart_shape)
	add_child(_heart_body)
	_heart = _mesh(core, _heart_mat, _heart_body, layers)
	_beam_mat = _material(BEAM_SHADER)
	for kind in ["groan", "charge", "beam", "shatter", "heart"]:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = Sounds.get_sound(kind)
		voice.unit_size = 28.0
		voice.max_polyphony = 3
		add_child(voice)
		_voices[kind] = voice
	_wave_mat = _material(WAVE_SHADER)
	_wave_mesh = _band(1.0, 0.5)


func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


# A mesh and its copy under the wet floor.
func _mesh(mesh: Mesh, material: Material, parent: Node3D, layers: int = 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.layers = layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var copy: MeshInstance3D = mi.duplicate()
	_mirror.add_child(copy)
	_pairs.append([mi, copy])
	return mi


func _drop_mesh(mi: MeshInstance3D) -> void:
	for pair in _pairs:
		if pair[0] == mi:
			pair[1].queue_free()
			_pairs.erase(pair)
			break
	mi.queue_free()


# A hoop: outside, inside and both rims. UV.x runs around it, UV.y across the face.
func _band(radius: float, width: float, span: float = TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(roundi(56.0 * span / TAU), 4)
	var thick := 0.16
	var corners: Array = [
		[Vector2(radius, -width), Vector2(radius, width), Vector2(1, 0), 0.0, 1.0],
		[Vector2(radius - thick, width), Vector2(radius - thick, -width), Vector2(-1, 0), 0.0, 1.0],
		[Vector2(radius, width), Vector2(radius - thick, width), Vector2(0, 1), 0.0, 0.0],
		[Vector2(radius - thick, -width), Vector2(radius, -width), Vector2(0, -1), 0.0, 0.0],
	]
	var v := 0
	for c in corners:
		for i in steps + 1:
			var a: float = span * i / steps
			for k in 2:
				var p: Vector2 = c[k]
				st.set_normal(Vector3(cos(a) * c[2].x, c[2].y, sin(a) * c[2].x))
				st.set_uv(Vector2(float(i) / steps * span / TAU, lerpf(0.0, 0.999, c[3 + k])))
				st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		for i in steps:
			var k := v + i * 2
			for idx in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
				st.add_index(idx)
		v += (steps + 1) * 2
	return st.commit()


# ── Every frame ──────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	anger = move_toward(anger, 0.0, delta * 0.12)
	match state:
		State.WAKING:
			_timer -= delta
			if _timer <= 0.0:
				_start_ring(0)
		State.REELING:
			_timer -= delta
			if _timer <= 0.0:
				_start_ring(_ring + 1)
		State.FIGHTING:
			_attack(delta)
		State.STARING:
			_stare(delta)
	_update_beams(delta)
	_update_waves(delta)
	_update_pieces(delta)
	_update_heart(delta)
	_open_to_parries()
	_move(delta)


func _move(delta: float) -> void:
	var goal := HOVER_Y
	var spin := 1.0 + anger * 5.0
	match state:
		State.WAKING, State.FIGHTING:
			goal = FIGHT_Y if _windup <= 0.0 else FIGHT_Y + 4.0
			spin = 2.2 if _windup <= 0.0 else 7.0
		State.REELING:
			goal = STAGGER_Y
			spin = 0.35
		State.STARING:
			goal = STARE_Y
			spin = 0.0
		State.DYING:
			goal = FIGHT_Y
			spin = 0.0
	_y = lerpf(_y, goal, 1.0 - exp(-delta * 2.2))
	position.y = _y + sin(_time * 0.6) * 0.35
	for r in _rings:
		r[0].basis = (Basis(r[1], r[2] * delta * spin) * r[0].basis).orthonormalized()
	for m in _band_mats:
		m.set_shader_parameter("anger", smoothstep(0.0, 0.5, anger))
		m.set_shader_parameter("shut", 0.0 if state == State.WATCHING else 1.0)      # only the targets look at you
		m.set_shader_parameter("player", player.global_position)
	for r in _rings:
		for eye in r[4]:
			eye.mat.set_shader_parameter("player", player.global_position + Vector3.UP * 0.5)
	var flip := Transform3D(Basis.from_scale(Vector3(1.0, -1.0, 1.0)), Vector3.ZERO)
	for pair in _pairs:
		pair[1].visible = pair[0].is_visible_in_tree()
		pair[1].global_transform = flip * pair[0].global_transform


# ── The fight ────────────────────────────────────────────────────────────────

func boss_title() -> String:
	return "THE WHEEL"


func boss_left() -> float:
	return current_health / max_health


func boss_marks() -> Array:
	return marks


func is_awake() -> bool:
	return state in [State.WAKING, State.FIGHTING, State.REELING, State.STARING]


# Whole again and only watching. Called whenever you enter the rotunda.
func reset() -> void:
	state = State.WATCHING
	is_dead = false
	_drop_great()
	if is_in_group("boss"):
		remove_from_group("boss")
	_windup = 0.0
	_y = HOVER_Y
	for b in _beams:
		_end_beam(b)
	_beams.clear()
	for w in _waves:
		_drop_mesh(w[0])
	_waves.clear()
	for p in _pieces:
		_drop_mesh(p[0])
	_pieces.clear()
	_heart.visible = true
	_heart.scale = Vector3.ONE
	_heart_body.is_dead = false
	_heart_body.collision_layer = 0
	_heart_mat.set_shader_parameter("hurt", 0.0)
	for r in _rings:
		r[3].visible = true
		for eye in r[4]:
			eye.is_dead = false
			eye.visible = true
			_sleep(eye)


# Draws every effect once, tiny and inside the heart, so the first real one doesn't hitch.
func warm_up() -> void:
	var line := CylinderMesh.new()
	var tiny: Array = [_mesh(line, _beam_mat, self), _mesh(_wave_mesh, _wave_mat, self)]
	for mi in tiny:
		mi.scale = Vector3.ONE * 0.01
	_splash(global_position, 1, Color.WHITE, 0.01)
	await get_tree().create_timer(0.5).timeout
	for mi in tiny:
		_drop_mesh(mi)


# The boss wave begins. `strength` multiplies its health.
func wake(strength: float) -> void:
	reset()
	_strength = strength
	add_to_group("boss")
	for r in _rings:
		for eye in r[4]:
			eye.max_health = EYE_HEALTH * strength
			eye.current_health = eye.max_health
	_heart_body.max_health = HEART_HEALTH * strength
	_heart_body.current_health = _heart_body.max_health
	state = State.WAKING
	_timer = 2.6
	_count_health()
	max_health = current_health
	marks.clear()
	var left := max_health
	for r in _rings:
		left -= r[4].size() * EYE_HEALTH * strength
		marks.append(left / max_health)
	_sound("boom", -2.0, 0.35)
	_say("groan", 2.0, 0.7)
	_shake(0.25)


func _start_ring(i: int) -> void:
	state = State.FIGHTING
	_ring = i
	_attack_timer = 1.4
	if i >= _rings.size():             # nothing left around the heart
		_heart_body.add_to_group("enemies")
		_heart_body.collision_layer = EYE_LAYER
		_heart_mat.set_shader_parameter("hurt", 0.25)
		_sound("bell", -2.0, 0.7)
		return
	for eye in _rings[i][4]:
		eye.awake = true
		eye.collision_layer = EYE_LAYER
		eye.add_to_group("enemies")
		var m: ShaderMaterial = eye.mat
		create_tween().tween_method(func(x): m.set_shader_parameter("open", x), 0.0, 1.0, randf_range(0.2, 0.5))
	_sound("bell", -6.0, 0.85)


func _sleep(eye: Eye) -> void:
	eye.awake = false
	eye.collision_layer = 0
	eye.mat.set_shader_parameter("open", 0.0)
	eye.mat.set_shader_parameter("glare", 0.0)
	eye.mat.set_shader_parameter("hurt", 0.0)
	if eye.is_in_group("enemies"):
		eye.remove_from_group("enemies")


func _count_health() -> void:
	var total := 0.0
	for r in _rings:
		for eye in r[4]:
			total += 0.0 if eye.is_dead else eye.current_health
	total += _heart_body.current_health
	current_health = total


func _process(_delta: float) -> void:
	if state != State.WATCHING:
		_count_health()


func _on_eye_burst(eye: Eye) -> void:
	GameManager.register_kill()        # counts for style, healing and rage like any kill
	if player.has_method("add_rage"):
		player.add_rage(8.0)
	eye.visible = false
	eye.set_deferred("collision_layer", 0)
	_sound("gib", 0.0, 0.8)
	_splash(eye.global_position, 26, Color(0.6, 0.01, 0.01), 0.14)
	if eye.is_in_group("enemies"):
		eye.remove_from_group.call_deferred("enemies")
	if _rings[_ring][4].all(func(e): return e.is_dead):
		_break_ring()


func _break_ring() -> void:
	var r: Array = _rings[_ring]
	var radius: float = RINGS[_ring][0]
	for i in 8:
		var a: float = TAU * i / 8.0
		_splash(r[0].to_global(Vector3(cos(a), 0.0, sin(a)) * radius), 5, Color(0.72, 0.65, 0.55), 0.3)
	_shatter(r[0], r[3], radius, RINGS[_ring][1])
	r[3].visible = false
	_say("shatter", 1.0)
	if GameManager.juice:
		GameManager.juice.boom(global_position)
	_shake(0.45)
	state = State.REELING
	_timer = STAGGER_TIME
	_windup = 0.0
	ring_broken.emit(_rings.size() - 1 - _ring)
	for b in _beams:
		_end_beam(b)
	_beams.clear()


# The ring comes apart into curved pieces that drop to the floor.
func _shatter(pivot: Node3D, band: MeshInstance3D, radius: float, width: float) -> void:
	const PARTS := 7
	var span := TAU / PARTS
	var mesh := _band(radius, width, span * 0.94)
	for i in PARTS:
		var mi := _mesh(mesh, band.material_override, get_parent(), band.layers)
		mi.global_transform = pivot.global_transform * Transform3D(Basis(Vector3.UP, span * i), Vector3.ZERO)
		var out := (mi.global_basis * Vector3(cos(span / 2.0), 0.0, sin(span / 2.0))).normalized()
		_pieces.append([mi, out * randf_range(2.0, 4.5) + Vector3.UP * randf_range(1.0, 4.0),
				Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), randf_range(0.6, 1.6), 0.0, radius])


func _update_pieces(delta: float) -> void:
	for p in _pieces.duplicate():
		var mi: MeshInstance3D = p[0]
		# The mesh is an arc around its origin: move it by its middle, not by that origin.
		var mid := mi.global_transform * (Vector3(cos(0.42), 0.0, sin(0.42)) * float(p[5]))
		if p[4] > 0.0:
			p[4] -= delta
			if p[4] < 0.6:
				mid.y -= delta * 1.5       # sinks away
				_place_piece(mi, mi.global_basis, mid, p[5])
			if p[4] <= 0.0:
				_drop_mesh(mi)
				_pieces.erase(p)
			continue
		p[1].y -= 17.0 * delta
		mid += p[1] * delta
		var turned: Basis = (Basis(p[2], p[3] * delta) * mi.global_basis).orthonormalized()
		if mid.y < 0.45:
			mid.y = 0.45
			touched_floor.emit(mid, 1.4)
			_splash(mid, 7, Color(0.9, 0.86, 0.8), 0.1)
			if p[1].y < -5.0:
				p[1] = Vector3(p[1].x * 0.5, -p[1].y * 0.22, p[1].z * 0.5)
			else:
				p[4] = 4.0             # lies still for a while
		_place_piece(mi, turned, mid, p[5])


func _place_piece(mi: MeshInstance3D, turned: Basis, mid: Vector3, radius: float) -> void:
	mi.global_transform = Transform3D(turned, mid - turned * (Vector3(cos(0.42), 0.0, sin(0.42)) * radius))


# Bits of `color` thrown out from a point.
func _splash(at: Vector3, amount: int, color: Color, bit: float) -> void:
	var p := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * bit
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	box.material = m
	p.mesh = box
	p.amount = amount
	p.lifetime = 1.3
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 100.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 9.0
	p.angular_velocity_max = 400.0
	p.gravity = Vector3(0.0, -16.0, 0.0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func _sound(kind: String, db: float, pitch: float) -> void:
	if GameManager.juice:
		GameManager.juice.play(kind, db, pitch, 0.04)


func _say(kind: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer3D = _voices[kind]
	voice.volume_db = db
	voice.pitch_scale = pitch * randf_range(0.96, 1.04)
	voice.play()


func _shake(amount: float) -> void:
	if player.has_method("shake"):
		player.shake(amount)


# ── Attacks ──────────────────────────────────────────────────────────────────

func _attack(delta: float) -> void:
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_y -= 2.2
			_start_wave()
		return
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	_attack_count += 1
	# The fewer rings, the angrier. The heart alone counts as a fourth stage.
	_attack_timer = [2.7, 2.5, 2.3, 2.0][_ring]
	if _ring >= 1 and _attack_count % 3 == 0:
		_windup = WAVE_WINDUP
		_sound("bell", -2.0, 0.75)
		return
	if _ring >= 2 and _attack_count % 3 == 1:
		_volley(5 if _ring == 2 else 7)
		return
	var from: Array = []
	if _ring >= _rings.size():
		from = [_heart_body]
	else:
		from = _rings[_ring][4].filter(func(e): return not e.is_dead)
	from.shuffle()
	for i in mini(from.size(), mini(_ring + 1, 3)):
		_start_beam(from[i], i * 0.35)


func _start_beam(eye: Node3D, delay: float) -> void:
	var line := CylinderMesh.new()
	line.top_radius = 1.0
	line.bottom_radius = 1.0
	line.height = 1.0
	line.radial_segments = 10
	line.rings = 1
	var mi := _mesh(line, _beam_mat, get_parent())
	mi.visible = false
	_beams.append({"eye": eye, "mesh": mi, "t": -delay, "aim": _feet(), "hit": false, "fired": false, "charging": false})


# Beams strike the floor under you, so they don't blind you.
func _feet() -> Vector3:
	return player.global_position + Vector3.DOWN * 0.75


func _update_beams(delta: float) -> void:
	for b in _beams.duplicate():
		b["t"] += delta
		var t: float = b["t"]
		var eye: Node3D = b["eye"]
		if eye.is_dead or t > BEAM_AIM + BEAM_LOCK + BEAM_FIRE:
			_end_beam(b)
			_beams.erase(b)
			continue
		if t < 0.0:
			continue
		if not b["charging"]:
			b["charging"] = true
			_say("charge", -5.0)
		if eye is Eye:
			eye.mat.set_shader_parameter("glare", smoothstep(0.0, BEAM_AIM + BEAM_LOCK, t))
		if t < BEAM_AIM and not Blink.lost:
			b["aim"] = _feet()
		var from: Vector3 = eye.global_position
		from += from.direction_to(b["aim"]) * 0.9
		var to := _beam_end(from, b["aim"])
		var firing: bool = t > BEAM_AIM + BEAM_LOCK
		var width := 0.025 if t < BEAM_AIM else 0.06
		if firing:
			width = 0.42 * (1.0 - (t - BEAM_AIM - BEAM_LOCK) / BEAM_FIRE * 0.6)
			if not b["fired"]:
				b["fired"] = true
				_say("beam", -1.0)
				_shake(0.12)
				_splash(to, 8, Color(1.0, 0.75, 0.6), 0.08)
				if to.y < 0.2:
					_scorch(to)
					touched_floor.emit(to, 1.0)
			if not b["hit"]:
				var near := Geometry3D.get_closest_point_to_segment(player.global_position, from, to)
				if near.distance_to(player.global_position) < BEAM_RADIUS:
					b["hit"] = true
					player.take_damage(BEAM_DAMAGE, from)
		_lay_beam(b["mesh"], from, to, width)


# A burn that glows, darkens and fades.
func _scorch(at: Vector3) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * randf_range(2.2, 3.0)
	var m := _material(SCORCH_SHADER)
	m.render_priority = -10
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(at.x, 0.025, at.z)
	mi.rotation.y = randf() * TAU
	var fade := mi.create_tween()
	fade.tween_method(func(x: float): m.set_shader_parameter("age", x), 0.0, 1.0, 7.0)
	fade.tween_callback(mi.queue_free)


func _end_beam(b: Dictionary) -> void:
	_drop_mesh(b["mesh"])
	if b["eye"] is Eye:
		b["eye"].mat.set_shader_parameter("glare", 0.0)


# Where the beam stops: walls and columns block it, bodies don't.
func _beam_end(from: Vector3, through: Vector3) -> Vector3:
	var far := from + from.direction_to(through) * 80.0
	var query := PhysicsRayQueryParameters3D.create(from, far, 1)
	var skip: Array[RID] = [(player as CollisionObject3D).get_rid()]
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is CollisionObject3D:
			skip.append(e.get_rid())
	query.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return far if hit.is_empty() else hit["position"]


func _lay_beam(mi: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var along := to - from
	var y := along.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.visible = along.length() > 0.1
	mi.global_transform = Transform3D(Basis(x * width, along, x.cross(y) * width), (from + to) / 2.0)


# A ring of fire that runs outward along the floor. Jump over it.
func _start_wave() -> void:
	_sound("boom", -6.0, 0.7)
	_shake(0.15)
	var mi := _mesh(_wave_mesh, _wave_mat, get_parent())
	_waves.append([mi, 1.5, false])


func _update_waves(delta: float) -> void:
	for w in _waves.duplicate():
		w[1] += WAVE_SPEED * delta
		if w[1] > WAVE_REACH:
			_drop_mesh(w[0])
			_waves.erase(w)
			continue
		w[0].global_transform = Transform3D(Basis.from_scale(Vector3(w[1], 1.0, w[1])), Vector3(global_position.x, 0.5, global_position.z))
		if w[2]:
			continue
		var at := player.global_position
		var away := Vector2(at.x - global_position.x, at.z - global_position.z).length()
		if absf(away - w[1]) < 0.5 and at.y - 0.9 < 0.5:      # feet
			w[2] = true
			player.take_damage(WAVE_DAMAGE, global_position)


# A fan of slow shots. Parried ones fly back at the eye you are looking at.
func _volley(count: int) -> void:
	_sound("bell", -10.0, 1.0)
	var from := global_position
	var aim := from.direction_to(player.global_position)
	for i in count:
		var shot: Area3D = SHOT.instantiate()
		GameManager.world().add_child(shot)
		var dir := aim.rotated(Vector3.UP, (i - (count - 1) / 2.0) * 0.16)
		shot.global_position = from + dir * 2.0
		shot.initialize(dir, 13.0, SHOT_DAMAGE)


# Shots only notice bodies on the normal layer. Parried ones must find the eyes too.
func _open_to_parries() -> void:
	if state == State.WATCHING:
		return
	for shot in get_tree().get_nodes_in_group("enemy_projectile"):
		if shot.parried:
			shot.collision_mask |= EYE_LAYER


# Lying open, it beats: faster as it weakens.
func _update_heart(delta: float) -> void:
	if state != State.FIGHTING or _ring < _rings.size():
		return
	_beat -= delta
	if _beat > 0.0:
		return
	var left: float = _heart_body.current_health / _heart_body.max_health
	_beat = lerpf(0.42, 0.95, left)
	_say("heart", 2.0)
	var thump := _heart.create_tween()
	thump.tween_property(_heart, "scale", Vector3.ONE * 1.3, 0.07)
	thump.tween_property(_heart, "scale", Vector3.ONE, 0.25)


# ── The last eye (story) ─────────────────────────────────────────────────────

func _begin_stare() -> void:
	if state == State.STARING:
		return
	state = State.STARING
	for b in _beams:
		_end_beam(b)
	_beams.clear()
	_heart_body.set_deferred("collision_layer", 0)
	_heart_body.remove_from_group.call_deferred("enemies")
	_heart.visible = false
	_great_mat = _material(EYE_SHADER)
	_great_mat.set_shader_parameter("seed", 0.37)
	_great_mat.set_shader_parameter("hurt", 0.55)
	_great_mat.set_shader_parameter("glare", 1.0)              # it does not blink by itself
	_great = _mesh(_ball, _great_mat, self)
	_great.scale = Vector3.ONE * GREAT
	_found = -3.0
	var m := _great_mat
	create_tween().tween_method(func(x): m.set_shader_parameter("open", x), 0.0, 1.0, 1.6)
	_say("groan", 4.0, 0.6)
	_sound("bell", 0.0, 0.5)
	_shake(0.35)
	stare_began.emit()


# Straight to it, for whoever died there.
func skip_to_stare() -> void:
	for r in _rings:
		r[3].visible = false
		for eye in r[4]:
			eye.is_dead = true
			eye.visible = false
	_heart_body.current_health = 0.0
	_heart_body.is_dead = true
	_begin_stare()


# How far it has you: 0 out of sight, 1 burning.
func found() -> float:
	return clampf(_found, 0.0, 1.0) if state == State.STARING else 0.0


func _stare(delta: float) -> void:
	_great_mat.set_shader_parameter("player", player.global_position + Vector3.UP * 0.5)
	var from := global_position
	var query := PhysicsRayQueryParameters3D.create(from, player.global_position + Vector3.UP * 0.5, 1)
	query.exclude = [(player as CollisionObject3D).get_rid()]
	var hidden: bool = Blink.shut or not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	_found = maxf(_found - delta * 3.0, 0.0) if hidden and _found > 0.0 else _found + delta
	_found = minf(_found, 1.4)
	if _found >= 1.0 and not hidden:
		_burning -= delta
		if _burning <= 0.0:
			_burning = 0.5
			player.take_damage(STARE_BURN * 0.5, from, true)

var _burning := 0.0


# The lid comes down for the first time in nine years. What was let in is in there when it opens.
func blink(who: Mesh) -> void:
	if state != State.STARING:
		return
	state = State.REELING
	_timer = 1000.0
	_found = 0.0
	var m := _great_mat
	var t := create_tween()
	t.tween_method(func(x): m.set_shader_parameter("open", x), 1.0, 0.0, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_interval(2.4)
	t.tween_callback(func():
		var it := MeshInstance3D.new()
		it.mesh = who
		var black := StandardMaterial3D.new()
		black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		black.albedo_color = Color(0.0, 0.0, 0.0)
		it.material_override = black
		_great.add_child(it)
		var to := (player.global_position - global_position).normalized()
		it.global_transform = Transform3D(Basis.looking_at(-to, Vector3.UP) * 2.4, global_position + to * (GREAT - 0.2) - Vector3.UP * 3.6)
		_say("groan", 5.0, 1.5)
		_shake(0.5))
	t.tween_method(func(x): m.set_shader_parameter("open", x), 0.0, 1.25, 0.25)
	t.tween_interval(3.2)
	t.tween_callback(_die)


func _drop_great() -> void:
	if _great:
		_drop_mesh(_great)
		_great = null


# ── The end ──────────────────────────────────────────────────────────────────

func _die() -> void:
	state = State.DYING
	_drop_great()
	_heart.visible = true
	died.emit()                        # before the gate has its own message
	for b in _beams:
		_end_beam(b)
	_beams.clear()
	for w in _waves:
		_drop_mesh(w[0])
	_waves.clear()
	_heart_body.set_deferred("collision_layer", 0)
	_heart_body.remove_from_group.call_deferred("enemies")
	_sound("boom", 0.0, 0.3)
	_say("groan", 4.0, 0.5)
	_shake(0.3)
	_break_open()
	var swell := create_tween()
	swell.tween_property(_heart, "scale", Vector3.ONE * 2.6, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	swell.tween_property(_heart, "scale", Vector3.ONE * 0.01, 0.12)
	swell.tween_callback(_gone)


# Shafts of light break out of the heart one after another.
func _break_open() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 1.5
	cone.bottom_radius = 0.05
	cone.height = 1.0
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 12
	var light := _material(RAY_SHADER)
	for i in 14:
		var holder := Node3D.new()
		_heart_body.add_child(holder)
		holder.basis = Basis(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), randf() * TAU)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = light
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.5
		holder.add_child(mi)
		holder.scale = Vector3.ONE * 0.01
		var grow := holder.create_tween()
		grow.tween_interval(i * 0.08)
		grow.tween_property(holder, "scale", Vector3(1.0, 26.0, 1.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		grow.tween_interval(1.42 - i * 0.08 - 0.35)
		grow.tween_callback(holder.queue_free)


# What is left of it comes down slowly.
func _feather_fall() -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.42, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.98, 0.94)
	quad.material = m
	p.mesh = quad
	p.amount = 120
	p.lifetime = 9.0
	p.one_shot = true
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 5.5
	p.damping_min = 1.2
	p.damping_max = 2.0
	p.gravity = Vector3(0.0, -1.1, 0.0)
	p.angle_max = 360.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	get_parent().add_child(p)
	p.global_position = global_position
	p.emitting = true
	p.finished.connect(p.queue_free)


func _white_out() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1                    # over the world, under the HUD
	var flash := ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.0, 0.97, 0.92, 0.95)
	layer.add_child(flash)
	add_child(layer)
	var fade := layer.create_tween()
	fade.tween_property(flash, "color:a", 0.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_callback(layer.queue_free)


func _gone() -> void:
	_white_out()
	_feather_fall()
	state = State.GONE
	_heart.visible = false
	_splash(global_position, 70, Color(1.0, 0.95, 0.85), 0.2)
	if GameManager.juice:
		GameManager.juice.boom(global_position)
	_shake(0.6)
	# Its light takes everything it called with it.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is CharacterBody3D and not e.is_dead:
			e.take_damage(9999.0)
	GameManager.register_kill()
	is_dead = true                     # the wave can end now
