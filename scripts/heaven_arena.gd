extends Node3D
# Heaven: a drowned marble city under a huge low sun. Root of scenes/levels/heaven.tscn.
#
# Two rooms: the plaza, and the rotunda behind the giant gate (heaven_rotunda.gd). Every
# WAVES_PER_ROOM waves the way between them opens and the fight moves to the other one.
#
# Everything is generated in code (no new assets). Two tricks keep it cheap on integrated GPUs:
#  - The marble is lit inside its own shader (bleached stone, sun haze), not by the engine. The
#    real sun and ambient light are weak and only reach guns and enemies, so those read dark.
#  - The wet floor is a half see-through sheet with a mirrored copy of the buildings under it and
#    a sky that repeats below the horizon. That replaces screen-space reflections.
#
# STORY. The story's Heaven (scenes/story/plaza.tscn) is this same place: there the node is a child
# of the StoryLevel, `story` is on, there are no waves, and story/heaven_story.gd opens the gate
# and wakes the wheel. The nodes it needs (Player, Sun, Enemies...) are its own children here and
# its siblings there.

const ArenaNoise := preload("res://scripts/arena_noise.gd")
const UI := preload("res://ui/hud/occult_ui.gd")

const HALF := Vector2(42.0, 58.0)             # the plaza, metres from the centre. The sun is toward -z.
const WAVES_PER_ROOM := 5
const Rotunda := preload("res://scripts/heaven_rotunda.gd")
const SUN_ELEVATION := 19.0                   # degrees
const MARBLE_LAYER := 2                       # visual layer the sun light skips

@export var seed_value: int = 7
## Part of a story level: no waves, no announcements (story/heaven_story.gd runs the fights).
@export var story := false

signal entered_room(room: int)

const MARBLE_SHADER := """
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
uniform vec3 sun_dir;
uniform float carve = 0.0;         // 1 = relief all over (friezes)
uniform float indoor = 0.0;        // 1 = lit by the pool of light in the rotunda instead of the sun
uniform float coffers = 0.0;       // 1 = the dome's sunken panels
uniform vec3 room;                 // centre of the rotunda
uniform float dread = 0.0;         // 1 = the wheel is awake: the light turns red
//NOISE//
varying vec3 wp;
varying vec3 lp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
}
void fragment() {
	float side = wp.y < 0.0 ? -1.0 : 1.0;      // below the floor = the reflection: shade it like the original
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	n.y *= side;
	vec2 p = abs(n.y) > 0.6 ? wp.xz : vec2(wp.x + wp.z, abs(wp.y));

	float lit = smoothstep(-0.35, 0.9, dot(n, sun_dir));
	vec3 col = mix(vec3(0.46, 0.425, 0.39), vec3(1.0, 0.95, 0.87), lit);
	if (indoor > 0.5) {
		vec3 at = vec3(wp.x, abs(wp.y), wp.z);
		vec3 up = room + vec3(0.0, 1.0, 0.0) - at;          // bounced off the bright floor
		vec3 high = room + vec3(0.0, 15.0, 0.0) - at;       // the wheel
		float l = max(dot(n, normalize(up)), 0.0) * 1.0 / (1.0 + dot(up, up) / 230.0);
		l += max(dot(n, normalize(high)), 0.0) * 0.75 / (1.0 + dot(high, high) / 170.0);
		col = vec3(0.085, 0.077, 0.07) + vec3(1.0, 0.91, 0.77) * l * 0.8;
		col *= mix(vec3(1.0), vec3(0.82, 0.4, 0.34), dread);
		if (coffers > 0.5) {
			vec3 d = at - room;
			float ring = atan(d.y - 16.0, length(d.xz)) * 5.4;
			vec2 cell = abs(fract(vec2(atan(d.z, d.x) * 4.4563, ring)) - 0.5) * 2.0;      // 28 panels around
			float edge = max(cell.x, cell.y);
			float fade = 1.0 - smoothstep(4.4, 5.6, ring);
			col *= 1.0 - fade * (0.4 * (1.0 - smoothstep(0.72, 0.78, edge)) + 0.22 * (1.0 - smoothstep(0.46, 0.5, edge)));
		}
	}
	col *= 0.93 + 0.1 * n.y;

	// Stone: soft clouds, thin veins, rain streaks.
	float cloud = fbm(p * 0.45);
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(vnoise(p * 0.6 + cloud * 3.0) - 0.5));
	float streak = vnoise(vec2(p.x * 2.2, p.y * 0.14));
	col *= 0.84 + 0.26 * cloud;
	col *= 1.0 - vein * 0.1 - smoothstep(0.55, 0.95, streak) * 0.13;

	// Column flutes (vertex colour r). They fade out before they get thinner than a pixel.
	float a = atan(lp.z, lp.x) * 3.1831;       // 20 flutes
	float keep = COLOR.r * (1.0 - smoothstep(0.25, 0.6, fwidth(a)));
	col *= 1.0 - keep * 0.34 * pow(0.5 + 0.5 * cos(a * 6.28318), 2.0);
	col *= 1.0 - COLOR.r * 0.1 * (1.0 - smoothstep(0.0, 0.03, abs(fract(lp.y / 3.4) - 0.5)));

	// Relief: capitals (vertex colour g) and friezes.
	float c = max(COLOR.g, carve);
	if (c > 0.01) {
		vec2 q = p * 2.6;
		float relief = vnoise(q) - vnoise(q + vec2(0.22, 0.3));       // emboss
		float groove = smoothstep(0.75, 1.0, abs(fract(p.x * 0.42) * 2.0 - 1.0));
		col *= 1.0 + c * (relief * 0.75 - groove * 0.14 - 0.06);
	}
	col *= 0.8 + 0.2 * smoothstep(0.0, 1.6, abs(wp.y));               // grounded

	// The sun bleeds over everything near it.
	vec3 v = wp - CAMERA_POSITION_WORLD;
	float dist = length(v);
	v /= dist;
	v.y *= side;
	float s = max(dot(v, sun_dir), 0.0);
	float veil = (pow(s, 5.0) * 0.26 + pow(s, 40.0) * 0.4) * clamp(dist / 45.0, 0.0, 1.0) * (1.0 - indoor);
	col = mix(col, vec3(1.08, 0.99, 0.87), clamp(veil, 0.0, 0.9));

	ALBEDO = vec3(0.35);               // what muzzle flashes and explosions can light
	EMISSION = col * 0.86;
}
"""

const FLOOR_SHADER := """
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, depth_draw_never, fog_disabled;
uniform vec3 sun_dir;
uniform float water = 0.0;         // 0 = polished slabs, 1 = the flood around them
uniform float indoor = 0.0;        // 1 = the rotunda's round floor
uniform vec3 room;
uniform float dread = 0.0;
uniform float now = 0.0;
uniform vec4 drops[8];             // rings on the wet floor: x, z, start time, strength
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
//NOISE//
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 v = wp - CAMERA_POSITION_WORLD;
	float dist = length(v);
	v /= dist;
	float graze = pow(1.0 - clamp(-v.y, 0.0, 1.0), 3.0);
	vec2 p = wp.xz;
	float cloud = fbm(p * 0.3);
	float puddle = smoothstep(0.35, 0.7, vnoise(p * 0.17 + cloud));
	vec2 bend;                     // how far the surface pushes the reflection aside
	float crest = 0.0;
	vec3 col;
	float a;

	if (water > 0.5) {
		col = vec3(0.6, 0.575, 0.54);
		vec2 q = vec2(p.x * 0.35, p.y * 1.1);
		float r1 = vnoise(q + vec2(now * 0.15, now * 0.5));
		float r2 = vnoise(q * 2.3 - vec2(now * 0.4, now * 0.2));
		bend = vec2(r1 - 0.5, r2 - 0.5) * vec2(0.5, 1.0);
		a = mix(0.8, 0.12, graze) + (r1 - 0.5) * 0.14;
	} else {
		float vein = 1.0 - smoothstep(0.0, 0.045, abs(vnoise(p * 0.45 + cloud * 3.5) - 0.5));
		col = vec3(0.66, 0.62, 0.565) * (0.8 + 0.36 * cloud) * (1.0 - vein * 0.16);
		vec2 slab = p / 4.0;
		if (indoor > 0.5) {            // rings and spokes instead of squares
			vec2 q = p - room.xz;
			slab = vec2(length(q) / 4.0, atan(q.y, q.x) * 2.5465);
		}
		vec2 cell = abs(fract(slab) - 0.5);
		float w = fwidth(slab.x) + 0.004;
		float seam = smoothstep(0.5 - w - 0.004, 0.5, max(cell.x, cell.y)) * clamp(0.02 / w, 0.15, 1.0);
		col *= 1.0 - seam * 0.36;
		col *= 0.95 + 0.08 * hash21(floor(slab + 0.5));
		a = mix(0.9, 0.34, graze) - puddle * 0.16 * graze;
		// Standing water shivers, dry stone only smears a little.
		float s1 = vnoise(p * 1.7 + now * 0.35);
		float s2 = vnoise(p * 1.7 + vec2(40.0 - now * 0.3, 7.0));
		bend = (vec2(s1, s2) - 0.5) * (0.12 + 0.4 * puddle);
		for (int i = 0; i < 8; i++) {
			float age = now - drops[i].z;
			if (age < 1.6) {
				vec2 to = p - drops[i].xy;
				float d = length(to);
				float x = d - age * 2.4;
				float ring = sin(x * 13.0) * exp(-x * x * 9.0) * (1.0 - age / 1.6) * drops[i].w;
				bend += to / max(d, 0.05) * ring * 1.2;
				crest += ring;
			}
		}
	}
	// The path of light toward the sun, broken up by the surface.
	vec3 r = vec3(v.x, -v.y, v.z);
	float s = max(dot(normalize(r * vec3(1.0, 0.45, 1.0)), normalize(sun_dir * vec3(1.0, 0.45, 1.0))), 0.0);
	if (indoor > 0.5) {
		float q = length(p - room.xz);
		float pool = 1.0 - smoothstep(4.6, 6.4, q + (bend.x + bend.y) * 2.0);       // where the shaft of light lands
		col *= 0.2 + 0.75 * exp(-q * q / 150.0);
		col += vec3(1.0, 0.93, 0.82) * pool * 0.75;
		col *= mix(vec3(1.0), vec3(0.85, 0.42, 0.36), dread);
		a = mix(a * 0.85, 0.9, pool * 0.7);
	}
	float glint = (1.0 - indoor) * pow(s, 60.0) * (0.55 + 0.6 * vnoise(vec2(p.x * 1.3, p.y * 4.0 + now * 0.6)));
	col += vec3(1.0, 0.94, 0.84) * (glint * 0.5 + crest * 0.22);
	col = mix(col, vec3(0.85, 0.79, 0.69), 1.0 - exp(-dist * 0.0035 * (1.0 - 0.6 * indoor)));      // the level's fog

	// What is mirrored under the floor is already on screen: look it up, pushed aside by the surface.
	vec3 below = textureLod(screen, SCREEN_UV + bend * 0.09 / (1.0 + dist * 0.12), 0.0).rgb;
	ALBEDO = vec3(0.3);
	EMISSION = mix(below, col, clamp(a - crest * 0.2, 0.0, 1.0));
}
"""

const FEATHER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;
uniform vec3 sun_dir;
const vec3 BOX = vec3(36.0, 16.0, 36.0);
varying float shade;
void vertex() {
	// Every quad drifts on its own and wraps around the camera, so a few look like many.
	float id = float(INSTANCE_ID);
	vec3 seed = fract(sin(vec3(id * 12.99, id * 78.23, id * 37.72)) * 43758.55);
	vec3 at = seed * BOX + vec3(sin(TIME * 0.5 + id) * 0.9, -TIME * (0.35 + seed.x * 0.3), cos(TIME * 0.4 + id * 2.0) * 0.9 + TIME * 0.3);
	at = mod(at - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5 + CAMERA_POSITION_WORLD;
	float a = TIME * (0.5 + seed.y) + id;
	float b = sin(TIME * (0.8 + seed.z) + id) * 0.9;
	vec3 x = vec3(cos(a), sin(b) * 0.5, sin(a));
	vec3 y = normalize(cross(x, vec3(sin(b), 0.4, cos(b))));
	VERTEX = at + (x * (UV.x - 0.5) * 0.3 + y * (UV.y - 0.5) * 0.085) * (0.6 + seed.z * 0.8);
	shade = abs(dot(normalize(cross(x, y)), sun_dir));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float width = (1.0 - p.x * p.x) * (0.75 - 0.25 * p.x);
	if (abs(p.y) > width || (abs(p.y) < 0.08 && p.x > 0.6)) discard;
	ALBEDO = mix(vec3(0.24, 0.215, 0.19), vec3(1.05, 1.0, 0.92), shade);
}
"""

const SKY_SHADER := """
shader_type sky;
uniform vec3 sun_dir;
//NOISE//
void sky() {
	vec3 d = vec3(EYEDIR.x, abs(EYEDIR.y), EYEDIR.z);      // repeats below the horizon: the floor is see-through
	float s = max(dot(d, sun_dir), 0.0);
	vec3 high = mix(vec3(0.25, 0.24, 0.24), vec3(0.36, 0.34, 0.325), s);
	vec3 low = mix(vec3(0.56, 0.53, 0.49), vec3(0.86, 0.79, 0.69), smoothstep(0.1, 1.0, s));
	vec3 col = mix(low, high, smoothstep(0.0, 0.62, d.y));

	// Torn cloud banks, thick near the horizon and gone overhead.
	vec2 q = d.xz / (d.y + 0.16);
	float c = fbm(q * 1.1 + fbm(q * 0.6) * 1.4);
	float bank = smoothstep(0.46, 0.74, c + 0.16 * (1.0 - smoothstep(0.1, 0.45, d.y))) * (1.0 - smoothstep(0.4, 0.75, d.y));
	col = mix(col, mix(vec3(0.6, 0.57, 0.53), vec3(0.92, 0.86, 0.77), smoothstep(0.3, 0.95, s)), bank * 0.6);

	col += vec3(1.0, 0.92, 0.8) * (pow(s, 12.0) * 0.07 + pow(s, 160.0) * 0.2);
	col = mix(col, vec3(1.4, 1.36, 1.28), smoothstep(0.9952, 0.9964, s));     // the disc, about ten degrees wide
	COLOR = col;
}
"""

const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float along = UV.y;                         // 0 = at the feet, 1 = the far end
	float body = (1.0 - smoothstep(0.35, 1.0, abs(p.x))) * smoothstep(0.0, 0.06, along) * (1.0 - along);
	ALBEDO = vec3(0.03, 0.025, 0.02);
	ALPHA = body * 0.75;
}
"""

# The standard column: 1 m radius, COLUMN_H tall, scaled per use. [radius, height, fluted, carved]
const COLUMN_H := 18.0
const COLUMN: Array = [
	[1.5, 0.0, 0, 0], [1.5, 0.35, 0, 0], [1.28, 0.5, 0, 0], [1.22, 0.72, 0, 0], [1.4, 0.86, 0, 0],
	[1.4, 1.05, 0, 0], [1.12, 1.25, 0, 0], [1.0, 1.5, 1, 0], [0.98, 6.0, 1, 0], [0.93, 11.0, 1, 0],
	[0.86, 15.0, 1, 0], [0.97, 15.1, 0, 0], [0.97, 15.3, 0, 0], [0.88, 15.4, 0, 1], [1.08, 16.2, 0, 1],
	[0.98, 16.3, 0, 1], [1.26, 17.0, 0, 1], [1.16, 17.1, 0, 1], [1.55, 17.75, 0, 1], [1.5, 18.0, 0, 0],
]

# A piece of shaft lying on the floor. The doubled rings keep the broken ends hard-edged.
const SHAFT: Array = [
	[0.0, 0.0, 0, 1], [1.0, 0.0, 0, 1], [1.0, 0.0, 1, 0], [1.0, 0.05, 1, 0],
	[0.95, 5.05, 1, 0], [0.95, 5.1, 1, 0], [0.95, 5.1, 0, 1], [0.0, 5.1, 0, 1],
]

var sun_dir := Vector3(0.0, sin(deg_to_rad(SUN_ELEVATION)), -cos(deg_to_rad(SUN_ELEVATION)))

var _rng := RandomNumberGenerator.new()
var _world: Node3D                 # buildings
var _mirror: Node3D                # the same, upside down under the floor
var _marble: ShaderMaterial
var _frieze: ShaderMaterial
var _columns: Array = []           # Transform3D lists, one multimesh each
var _stumps: Array = []
var _shafts: Array = []
var _blocks: Array = []            # unit boxes
var _drums: Array = []             # round bases, radius 1 and height 1
var _friezes: Array = []
var _gables: Array = []
var _obelisks: Array = []
var _shadows: Dictionary = {}      # enemy -> its long shadow
var _copies: Dictionary = {}       # enemy -> [[its mesh, the upside-down copy], ...]
var _solids: Dictionary = {}       # see-through material -> its solid version
var _pillar_shadows: Array = []
var _floors: Array = []            # floor materials, they need the time and the rings
var _drops: Array = []
var _next_drop: int = 0
var _step_timer: float = 0.0
var _enemy_step_timer: float = 0.0
var _was_on_floor: bool = true
var _time: float = 0.0
var _into: Array = []              # the two parents new geometry goes to: [upright, mirrored]
var _rotunda: Node3D
var _room: int = 0                 # 0 = plaza, 1 = rotunda
var _way_open: bool = false
var _shadow_mesh: PlaneMesh

@onready var _spawner: Node = _find("WaveSpawner")             # null in the story
@onready var _player: CharacterBody3D = _find("Player")
@onready var _grade: ShaderMaterial = _find("CanvasLayer/Grade").material
@onready var _sun: DirectionalLight3D = _find("Sun")


# Its own child in the wave arena, a sibling in the story level.
func _find(path: String) -> Node:
	var n := get_node_or_null(path)
	return n if n else get_parent().get_node_or_null(path)


# Runs before the HUD builds itself.
func _enter_tree() -> void:
	UI.light = true


func _exit_tree() -> void:
	UI.light = false


func _ready() -> void:
	_rng.seed = seed_value
	_marble = _material(MARBLE_SHADER)
	_frieze = _material(MARBLE_SHADER)
	_frieze.set_shader_parameter("carve", 1.0)
	_world = Node3D.new()
	_world.name = "City"
	add_child(_world)
	_mirror = Node3D.new()
	_mirror.name = "Reflection"
	_mirror.scale = Vector3(1.0, -1.0, 1.0)
	add_child(_mirror)
	_into = [_world, _mirror]

	_build_light()
	_build_floor()
	_build_city()
	_build_cover()
	_build_edge()
	_build_horizon()
	_flush(_marble, _frieze)
	_rotunda = Rotunda.new()
	_rotunda.name = "Rotunda"
	add_child(_rotunda)
	_rotunda.build(self)
	_build_shadows()
	_build_feathers()
	_build_sound()
	if story:
		return

	_spawner.arena_rect = Rect2(-HALF, HALF * 2.0)
	_spawner.full_clear_wave = WAVES_PER_ROOM
	_spawner.wave_cleared.connect(_on_wave_cleared)
	# The wheel fights on the last wave in the rotunda, every time you are there.
	_spawner.boss_first = WAVES_PER_ROOM * 2
	_spawner.boss_every = WAVES_PER_ROOM * 2
	_spawner.boss_title = "THE WHEEL"
	_spawner.boss_subtitle = "Put out its eyes."
	_spawner.boss_make = _wake_wheel
	_rotunda.wheel.ring_broken.connect(_on_ring_broken)
	_rotunda.wheel.died.connect(_on_wheel_died)
	_announce.call_deferred()


func _announce() -> void:
	_spawner.get_node("WaveHUD").announce("HEAVEN", "It was only ever the guard tower.")


# ── Moving between the rooms ─────────────────────────────────────────────────

func _on_wave_cleared(wave: int) -> void:
	if wave < _spawner.full_clear_wave or _way_open:
		return
	open_way()
	_spawner.hold_waves = true
	_spawner.hold_message = "THE WAY FORWARD IS OPEN"
	_spawner.get_node("WaveHUD").announce("THE GATE OPENS", "Behind you." if _room == 0 and _player.global_position.z < 40.0 else "")


func _on_ring_broken(left: int) -> void:
	_spawner.get_node("WaveHUD").announce("", ["It cannot see you. Shoot the heart.", "One ring left. Now it is afraid.", "One ring blind. It opens the next."][left])


func _on_wheel_died() -> void:
	_spawner.get_node("WaveHUD").announce("THE WHEEL IS BLIND", "Nothing is watching now.")
	for i in 2:
		_spawner._drop_health(_spawner._spot_near_player(), 2)      # two large ones


# Both gates slide open; walking through them moves you to the other room.
func open_way() -> void:
	if _way_open:
		return
	_way_open = true
	_rotunda.set_way(true)
	_show_rooms(true, true)


func wheel() -> Node3D:
	return _rotunda.wheel


# Straight into the rotunda with the gates shut, as if you had just walked in (a story checkpoint).
func put_in_rotunda() -> void:
	_room = 1
	_way_open = false
	_rotunda.wheel.reset()
	_rotunda.set_way(false)
	_show_rooms(false, true)


# The spawner asks for its boss. Every return it has more health.
func _wake_wheel() -> Node3D:
	var visit: int = _spawner.wave / _spawner.boss_every
	_rotunda.wheel.wake(1.0 + 0.4 * (visit - 1))
	return _rotunda.wheel


func _enter_room(room: int) -> void:
	_room = room
	if room == 1:
		_rotunda.wheel.reset()
		_rotunda.wheel.warm_up.call_deferred()
	_way_open = false
	_rotunda.set_way(false)
	entered_room.emit(room)
	if _spawner:
		_spawner.arena_rect = _rotunda.rect() if room == 1 else Rect2(-HALF, HALF * 2.0)
		_spawner.hold_waves = false
		_spawner.hold_message = ""
		_spawner.time_left = 3.5
		_spawner.full_clear_wave = _spawner.wave + WAVES_PER_ROOM
		if room == 1:
			_spawner.get_node("WaveHUD").announce("THE ROTUNDA", "It has not blinked since you left.")
		else:
			_spawner.get_node("WaveHUD").announce("HEAVEN", "The sun has not moved.")
	await get_tree().create_timer(1.6).timeout      # once the doors have met
	if _room == room and not _way_open:
		_show_rooms(room == 0, room == 1)


# What lies behind a closed door is not drawn.
func _show_rooms(plaza: bool, rotunda: bool) -> void:
	_world.visible = plaza
	_mirror.visible = plaza
	_rotunda.show_inside(rotunda)


func _track_rooms() -> void:
	var at := _player.global_position
	_sun.light_energy = move_toward(_sun.light_energy, 0.12 if _rotunda.is_inside(at) else 0.8, 0.02)
	if not _way_open:
		return
	if _room == 0 and _rotunda.is_inside(at):
		_enter_room(1)
	elif _room == 1 and at.z < HALF.y - 3.0:
		_enter_room(0)


# ── Light and sky ────────────────────────────────────────────────────────────

func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ArenaNoise.make_shader(code)
	m.set_shader_parameter("sun_dir", sun_dir)
	return m


func _build_light() -> void:
	var sun := _sun
	sun.look_at_from_position(sun_dir * 10.0, Vector3.ZERO)
	sun.light_cull_mask = 0xFFFFF & ~MARBLE_LAYER

	var sky := Sky.new()
	sky.sky_material = _material(SKY_SHADER)
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env: Environment = (_find("WorldEnvironment") as WorldEnvironment).environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky


# ── Geometry helpers ─────────────────────────────────────────────────────────

# Turns a [radius, height, fluted, carved] profile around the y axis.
func _lathe(profile: Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size():
		# The slope is taken from the neighbours, so the profile shades smoothly.
		var before: Array = profile[maxi(i - 1, 0)]
		var after: Array = profile[mini(i + 1, profile.size() - 1)]
		var slope := Vector2(float(after[1]) - float(before[1]), float(before[0]) - float(after[0])).normalized()
		for j in sides + 1:
			var a: float = TAU * j / sides
			st.set_color(Color(profile[i][2], profile[i][3], 0.0))
			st.set_normal(Vector3(cos(a) * slope.x, slope.y, sin(a) * slope.x))
			st.add_vertex(Vector3(cos(a) * float(profile[i][0]), profile[i][1], sin(a) * float(profile[i][0])))
	for i in profile.size() - 1:
		for j in sides:
			var k: int = i * (sides + 1) + j
			for idx in [k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1]:
				st.add_index(idx)
	return st.commit()


func _multimesh(mesh: Mesh, transforms: Array, material: Material) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	for parent in _into:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material
		mmi.layers = MARBLE_LAYER
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


# Turns everything collected so far into multimeshes and starts the lists over.
func _flush(marble: Material, frieze: Material) -> void:
	var white := func(mesh: PrimitiveMesh) -> Mesh: return _uncoloured(mesh)
	_multimesh(_lathe(COLUMN, 20), _columns, marble)
	_multimesh(_lathe(_cut(7.0), 20), _stumps, marble)
	_multimesh(_lathe(SHAFT, 20), _shafts, marble)
	_multimesh(white.call(BoxMesh.new()), _blocks, marble)
	_multimesh(white.call(BoxMesh.new()), _friezes, frieze)
	_multimesh(white.call(PrismMesh.new()), _gables, frieze)
	var needle := CylinderMesh.new()
	needle.radial_segments = 4
	needle.rings = 1
	needle.bottom_radius = 0.5
	needle.top_radius = 0.28
	needle.height = 1.0
	_multimesh(white.call(needle), _obelisks, marble)
	var drum := CylinderMesh.new()
	drum.top_radius = 1.0
	drum.bottom_radius = 1.0
	drum.height = 1.0
	drum.radial_segments = 24
	_multimesh(white.call(drum), _drums, marble)
	for list in [_columns, _stumps, _shafts, _blocks, _drums, _friezes, _gables, _obelisks]:
		list.clear()


# Meshes without vertex colours read as white in a shader, which would flute and carve them.
func _uncoloured(mesh: PrimitiveMesh) -> Mesh:
	var arrays := mesh.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color(0, 0, 0))
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


# The lower part of the column, broken off at `height`.
func _cut(height: float) -> Array:
	var part: Array = COLUMN.filter(func(p): return p[1] < height)
	part.append([0.96, height, 1, 0])
	part.append([0.8, height + 0.25, 0, 1])
	part.append([0.0, height - 0.1, 0, 1])
	return part


func _box(list: Array, size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	list.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), pos))


func _collider(size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.add_child(node)
	add_child(body)
	body.position = pos
	body.rotation.y = yaw


func _round_collider(radius: float, height: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	node.shape = shape
	body.add_child(node)
	add_child(body)
	body.position = pos


# ── The plaza ────────────────────────────────────────────────────────────────

func _build_floor() -> void:
	_collider(Vector3(HALF.x * 2.0 + 10.0, 2.0, HALF.y * 2.0 + 10.0), Vector3(0.0, -1.0, 0.0))
	var slabs := _material(FLOOR_SHADER)
	var flood := _material(FLOOR_SHADER)
	flood.set_shader_parameter("water", 1.0)
	_floors = [slabs, flood]
	for i in 8:
		_drops.append(Vector4(0.0, 0.0, -10.0, 0.0))
	_sheet(Rect2(-HALF, HALF * 2.0), slabs, 2.0)      # fine enough for muzzle flashes to light it
	var far := 900.0
	_sheet(Rect2(-far, -far, far * 2.0, far - HALF.y), flood, far)
	_sheet(Rect2(-far, HALF.y, far * 2.0, far - HALF.y), flood, far)
	_sheet(Rect2(-far, -HALF.y, far - HALF.x, HALF.y * 2.0), flood, far)
	_sheet(Rect2(HALF.x, -HALF.y, far - HALF.x, HALF.y * 2.0), flood, far)


func _sheet(rect: Rect2, material: ShaderMaterial, cell: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = rect.size
	plane.subdivide_width = int(rect.size.x / cell)
	plane.subdivide_depth = int(rect.size.y / cell)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	material.render_priority = -20          # under blood, shadows and effects
	mi.material_override = material
	mi.layers = MARBLE_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = Vector3(rect.get_center().x, 0.0, rect.get_center().y)


# One column on its square plinth, with the flat slab on top. `h` includes both.
func _column(x: float, z: float, h: float, r: float, solid := false) -> void:
	var plinth := r * 0.7
	var shaft := h - plinth - r * 0.45
	var giant := r > 2.0      # round base: enemies walk straight at you and would stop at a wide flat one
	if giant:
		_drums.append(Transform3D(Basis.from_scale(Vector3(r * 1.75, plinth, r * 1.75)), Vector3(x, plinth / 2.0, z)))
	else:
		_box(_blocks, Vector3(r * 3.3, plinth, r * 3.3), Vector3(x, plinth / 2.0, z))
	_box(_blocks, Vector3(r * 3.2, r * 0.45, r * 3.2), Vector3(x, h - r * 0.225, z))
	var turn := Basis(Vector3.UP, _rng.randf() * TAU)
	_columns.append(Transform3D(Basis.from_scale(Vector3(r, shaft / COLUMN_H, r)) * turn, Vector3(x, plinth, z)))
	if solid:
		_collider(Vector3(r * 2.9, h, r * 2.9), Vector3(x, h / 2.0, z))
	elif absf(x) < HALF.x and absf(z) < HALF.y:
		if giant:
			_round_collider(r * 1.7, h, Vector3(x, h / 2.0, z))
		else:
			_collider(Vector3(r * 2.9, h, r * 2.9), Vector3(x, h / 2.0, z))
		_pillar_shadows.append(Transform3D(Basis.from_scale(Vector3(r * 1.9, 1.0, r * 2.4)), Vector3(x, 0.015, z + r * 1.4)))


# Beam, frieze and cornice from a to b, resting on top of columns `h` tall.
func _entablature(a: Vector2, b: Vector2, h: float, r: float) -> void:
	var mid := (a + b) / 2.0
	var along := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.y - a.y)
	_box(_blocks, Vector3(r * 2.2, r * 1.3, along + r * 2.2), Vector3(mid.x, h + r * 0.65, mid.y), yaw)
	_box(_friezes, Vector3(r * 2.0, r * 1.7, along + r * 2.0), Vector3(mid.x, h + r * 2.15, mid.y), yaw)
	_box(_blocks, Vector3(r * 3.0, r * 0.35, along + r * 3.0), Vector3(mid.x, h + r * 3.15, mid.y), yaw)
	_box(_blocks, Vector3(r * 3.8, r * 0.4, along + r * 3.8), Vector3(mid.x, h + r * 3.5, mid.y), yaw)


# An open temple: two rows of columns along z with a gable at each end.
func _temple(x: float, z0: float, z1: float, width: float, count: int, h: float, r: float) -> void:
	for side in [-0.5, 0.5]:
		for i in count:
			_column(x + width * side, lerpf(z0, z1, float(i) / (count - 1)), h, r)
		_entablature(Vector2(x + width * side, z0), Vector2(x + width * side, z1), h, r)
	for z in [z0, z1]:
		_column(x - width / 6.0, z, h, r)
		_column(x + width / 6.0, z, h, r)
		_entablature(Vector2(x - width / 2.0, z), Vector2(x + width / 2.0, z), h, r)
		var w := width + r * 3.8
		var top := h + r * 3.7
		_gables.append(Transform3D(Basis.from_scale(Vector3(w * 0.9, w * 0.16, r * 2.0)), Vector3(x, top + w * 0.08, z)))
		for s in [-1.0, 1.0]:       # the sloping cornice over it
			var slope := atan2(w * 0.18, w * 0.5)
			var len := w * 0.5 / cos(slope) + r * 0.3
			var tilt := Basis(Vector3.BACK, -s * slope)
			_blocks.append(Transform3D(tilt * Basis.from_scale(Vector3(len, r * 0.45, r * 3.2)), Vector3(x + s * w * 0.25, top + w * 0.09 + r * 0.2, z)))


func _build_city() -> void:
	# Two pairs of giants around the start; the second pair carries the gate behind you.
	for s in [-1.0, 1.0]:
		_column(s * 17.0, 31.0, 44.0, 2.5)
		_column(s * 17.0, 48.5, 44.0, 2.5)
	_entablature(Vector2(-17.0, 48.5), Vector2(17.0, 48.5), 44.0, 2.5)

	_temple(-32.0, -50.0, 8.0, 11.0, 11, 14.0, 0.85)
	_temple(32.0, -50.0, -8.0, 13.0, 7, 19.0, 1.1)

	# A colonnade that has lost its far end, right of the start.
	for i in 5:
		_column(31.0, 2.0 + i * 6.0, 14.0, 0.9)
	_entablature(Vector2(31.0, 2.0), Vector2(31.0, 20.0), 14.0, 0.9)
	for i in 3:
		_column(-31.0, 18.0 + i * 6.5, 14.0, 0.9)
	_entablature(Vector2(-31.0, 18.0), Vector2(-31.0, 24.5), 14.0, 0.9)


# Low ruins in the open middle. Short enough that nothing gets stuck behind them.
func _build_cover() -> void:
	for at in [Vector2(-12, 14), Vector2(13, -2), Vector2(-14, -26), Vector2(9, -40)]:
		_stump(at, _rng.randf_range(0.95, 1.15))
	for at in [Vector3(10, 17, 0.5), Vector3(-9, -8, -0.7), Vector3(15, -24, 1.2), Vector3(-4, -42, 0.2)]:
		_fallen(Vector2(at.x, at.y), at.z)
	for at in [Vector3(-19, 1, 0.3), Vector3(3, -18, 0.1), Vector3(20, 10, -0.4), Vector3(-2, 30, 0.0)]:
		var size := Vector3(_rng.randf_range(2.6, 3.6), _rng.randf_range(1.0, 1.5), 1.6)
		_box(_blocks, size, Vector3(at.x, size.y / 2.0, at.y), at.z)
		_box(_blocks, Vector3(size.x + 0.4, 0.25, size.z + 0.4), Vector3(at.x, size.y + 0.1, at.y), at.z)
		_collider(Vector3(size.x + 0.2, size.y + 0.22, size.z + 0.2), Vector3(at.x, (size.y + 0.22) / 2.0, at.y), at.z)


func _stump(at: Vector2, r: float) -> void:
	var tall := _rng.randf_range(0.45, 0.75)       # of the 7 m stump
	_box(_blocks, Vector3(r * 3.3, 0.6, r * 3.3), Vector3(at.x, 0.3, at.y))
	_stumps.append(Transform3D(Basis.from_scale(Vector3(r, tall, r)), Vector3(at.x, 0.6, at.y)))
	_collider(Vector3(r * 2.9, 7.0 * tall + 0.6, r * 2.9), Vector3(at.x, (7.0 * tall + 0.6) / 2.0, at.y))


func _fallen(at: Vector2, yaw: float) -> void:
	var r := 0.95
	var length := 4.0
	var lying := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -PI / 2.0)      # y of the shaft -> x
	var start := Vector3(at.x, r * 0.93, at.y) - Basis(Vector3.UP, yaw).x * length / 2.0
	_shafts.append(Transform3D(lying * Basis.from_scale(Vector3(r, length / 5.1, r)), start))
	_collider(Vector3(length, r * 1.85, r * 1.7), Vector3(at.x, r * 0.925, at.y), yaw)


# A low parapet shows where the plaza ends; the wall above it is invisible.
func _build_edge() -> void:
	var gap: float = Rotunda.DOOR / 2.0 + Rotunda.LEAF_POCKET      # the gate's own walls fill this
	for s in [-1.0, 1.0]:
		_parapet(Vector2(s * HALF.x, -HALF.y), Vector2(s * HALF.x, HALF.y))
		_parapet(Vector2(s * HALF.x, HALF.y), Vector2(s * gap, HALF.y))
		_collider(Vector3(HALF.x - gap + 2.0, 60.0, 2.0), Vector3(s * (HALF.x + gap + 2.0) / 2.0, 30.0, HALF.y + 0.6))
		_collider(Vector3(2.0, 60.0, HALF.y * 2.0 + 4.0), Vector3(s * (HALF.x + 0.6), 30.0, 0.0))
	_parapet(Vector2(-HALF.x, -HALF.y), Vector2(HALF.x, -HALF.y))
	_collider(Vector3(HALF.x * 2.0 + 4.0, 60.0, 2.0), Vector3(0.0, 30.0, -HALF.y - 0.6))


func _parapet(a: Vector2, b: Vector2) -> void:
	var mid := (a + b) / 2.0
	var along := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.y - a.y)
	_box(_blocks, Vector3(0.7, 0.9, along), Vector3(mid.x, 0.45, mid.y), yaw)
	_box(_blocks, Vector3(1.0, 0.2, along), Vector3(mid.x, 1.0, mid.y), yaw)
	var posts := maxi(roundi(along / 9.0), 1)
	for i in posts + 1:
		var at := a.lerp(b, float(i) / posts)
		_box(_blocks, Vector3(1.3, 1.7, 1.3), Vector3(at.x, 0.85, at.y))


# Drowned towers out in the flood, thicker toward the sun.
func _build_horizon() -> void:
	for i in 46:
		var a := _rng.randf_range(-1.0, 1.0)
		a = signf(a) * pow(absf(a), 1.6) * PI
		var d := _rng.randf_range(130.0, 420.0)
		if absf(a) < 0.05:
			continue                 # keep the line to the sun clear
		var h := _rng.randf_range(14.0, 60.0)
		var w := h * _rng.randf_range(0.12, 0.2)
		var at := Vector3(sin(a) * d, 0.0, -cos(a) * d)
		_obelisks.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(w, h, w)), at + Vector3.UP * h / 2.0))
		_box(_blocks, Vector3(w * 1.2, h * 0.14, w * 1.2), at + Vector3.UP * h * 0.07, _rng.randf())
	for side in [-1.0, 1.0]:         # broken arcades wading off on both sides
		for i in 9:
			if _rng.randf() < 0.8:
				_column(side * (70.0 + i * 5.0), -70.0 + i * 13.0, 20.0, 1.3)


# ── Enemies on the wet floor ─────────────────────────────────────────────────
# A soft stretched shadow pointing away from the sun, and an upside-down copy under the floor
# that follows the same skeleton. Real shadows and reflections would cost far more.

const REFLECT_RANGE := 32.0


func _build_shadows() -> void:
	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2(1.7, 6.0)
	_shadow_mesh.center_offset = Vector3(0.0, 0.0, 2.6)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADOW_SHADER
	m.render_priority = -10
	_shadow_mesh.material = m
	_find("Enemies").child_entered_tree.connect(_add_enemy)

	# The columns throw the same kind of shadow.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _shadow_mesh
	mm.instance_count = _pillar_shadows.size()
	for i in _pillar_shadows.size():
		mm.set_instance_transform(i, _pillar_shadows[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _add_enemy(enemy: Node) -> void:
	if not enemy is CharacterBody3D:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _shadow_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_shadows[enemy] = mi
	# The plaza is longer than the distance at which enemies lose interest. A straggler asleep
	# at the far end would keep the gate shut.
	for range_name in ["activation_range", "chase_range"]:
		if range_name in enemy:
			enemy.set(range_name, 200.0)
	enemy.tree_exiting.connect(_remove_enemy.bind(enemy))
	_add_copies.call_deferred(enemy)      # after the spawner has coloured it


func _add_copies(enemy: Variant) -> void:
	if not is_instance_valid(enemy) or not _shadows.has(enemy):
		return
	var pairs: Array = []
	for original: MeshInstance3D in enemy.find_children("*", "MeshInstance3D", true, false):
		if original.mesh == null:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = original.mesh
		copy.skin = original.skin
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in original.mesh.get_surface_count():
			copy.set_surface_override_material(i, _solid(original.get_active_material(i)))
		add_child(copy)
		var bones := original.get_node_or_null(original.skeleton) as Skeleton3D
		if bones != null and original.skin != null:
			copy.skeleton = copy.get_path_to(bones)
		pairs.append([original, copy])
	_copies[enemy] = pairs


# See-through parts (hair, cloth) would be drawn over the floor instead of under it.
func _solid(material: Material) -> Material:
	var base := material as BaseMaterial3D
	if base == null or base.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR]:
		return material
	if not _solids.has(base):
		_solids[base] = base.duplicate()
		_solids[base].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return _solids[base]


func _remove_enemy(enemy: Node) -> void:
	if _shadows.has(enemy):
		_shadows[enemy].queue_free()
		_shadows.erase(enemy)
	for pair in _copies.get(enemy, []):
		pair[1].queue_free()
	_copies.erase(enemy)


func _process(delta: float) -> void:
	_time += delta
	var eye: Vector3 = _player.global_position
	var flip := Transform3D(Basis.from_scale(Vector3(1.0, -1.0, 1.0)), Vector3.ZERO)
	for enemy in _shadows:
		var at: Vector3 = enemy.global_position
		_shadows[enemy].visible = not enemy.is_dead
		_shadows[enemy].global_position = Vector3(at.x, 0.03, at.z)
		var near: bool = at.distance_squared_to(eye) < REFLECT_RANGE * REFLECT_RANGE
		for pair in _copies.get(enemy, []):
			if not is_instance_valid(pair[0]):
				pair[1].visible = false
				continue
			pair[1].visible = near and pair[0].is_visible_in_tree()
			if near:
				pair[1].global_transform = flip * pair[0].global_transform
				pair[1].material_override = pair[0].material_override      # the white hit flash
	_update_rings(delta)
	_update_rays()
	_track_rooms()


# ── Rings on the water, light rays, feathers ─────────────────────────────────

func _update_rings(delta: float) -> void:
	var on_floor := _player.is_on_floor()
	var moving := Vector2(_player.velocity.x, _player.velocity.z).length()
	_step_timer -= delta
	if on_floor and not _was_on_floor:
		_ring(_player.global_position, 1.0)
	elif on_floor and moving > 2.0 and _step_timer <= 0.0:
		_step_timer = clampf(3.2 / moving, 0.2, 0.5)
		_ring(_player.global_position, 0.5)
	_was_on_floor = on_floor

	_enemy_step_timer -= delta
	if _enemy_step_timer <= 0.0 and not _shadows.is_empty():
		_enemy_step_timer = 0.16
		var enemy: Node3D = _shadows.keys().pick_random()
		if not enemy.is_dead and enemy.is_on_floor() and enemy.velocity.length() > 1.0 \
				and enemy.global_position.distance_to(_player.global_position) < 22.0:
			_ring(enemy.global_position, 0.6)

	for m in _floors:
		m.set_shader_parameter("now", _time)
		m.set_shader_parameter("drops", _drops)


func _ring(at: Vector3, strength: float) -> void:
	_drops[_next_drop] = Vector4(at.x, at.z, _time, strength)
	_next_drop = (_next_drop + 1) % _drops.size()


# Tells the screen shader where the sun is. The rays fade as you turn away from it.
func _update_rays() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var facing: float = (-cam.global_basis.z).dot(sun_dir)
	var strength := 0.0 if _rotunda.is_inside(cam.global_position) else smoothstep(0.45, 0.85, facing)
	_grade.set_shader_parameter("rays", strength)
	if strength > 0.0:
		var at := cam.unproject_position(cam.global_position + sun_dir * 100.0)
		_grade.set_shader_parameter("sun_uv", at / get_viewport().get_visible_rect().size)


func _build_feathers() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 90
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 150, 1000))      # placed by the shader
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Feathers"
	mmi.multimesh = mm
	mmi.material_override = _material(FEATHER_SHADER)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ── Sound ────────────────────────────────────────────────────────────────────
# A far-off choir: three real voices holding a chord (assets/sounds/heaven/choir.ogg, two takes
# offset so it never breathes out), looped.

func _build_sound() -> void:
	var path := "res://assets/sounds/heaven/choir.ogg"
	if not ResourceLoader.exists(path):
		return
	var choir: AudioStreamOggVorbis = (load(path) as AudioStreamOggVorbis).duplicate()
	choir.loop = true
	var player := AudioStreamPlayer.new()
	player.name = "Choir"
	player.stream = choir
	player.volume_db = -22.0
	player.autoplay = true
	add_child(player)

