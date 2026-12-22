class_name Portal
extends Node3D
# A doorway into somewhere else. Place two Portals and point each `target` at the other: looking
# into one shows the view out of the other, and walking through moves you there with your speed and
# facing kept. The two can be far apart, at any angle (a wall door that comes out of a floor hatch
# turns your gravity with it), so a cupboard can open onto a cathedral.
#
# It does not need a door frame. A Portal the size of a whole cross-section, with the room built
# the same on both sides, is invisible: walk round a pillar and you are in another room.
#
# `target` can also be any Node3D, even a scaled one: then this is a window (`traversable` off)
# that shows the place around `target` as if it were behind this one. A dollhouse whose window
# shows the real room, live, is a Portal inside a scaled-down copy pointing at a marker in the room.
#
# The node's origin is the centre of the opening; it opens toward +Z (the side you look from).
# Leave at least a metre and a half empty behind a traversable one: the player's body steps in before
# the camera crosses. portal_view.gd draws all of them. Shots go through (see cast()).

signal crossed(count: int)

const View := preload("res://scripts/space/portal_view.gd")
const DEPTH := 0.6                   # the screen is a box this deep, so it never clips at the plane

@export var target: Node3D
@export var size := Vector2(2.0, 3.0)
@export var traversable := true
## May show up inside its own view, so two portals facing each other go on and on.
@export var recursive := false
@export var render_distance := 60.0
## After this many crossings it is gone, and what is really behind it is there. -1 = never.
@export var max_crossings := -1
## Said on the first crossing, the second, and so on.
@export var lines: PackedStringArray = []
## A knock on the screen when you go through (0 = none, which keeps an invisible portal invisible).
@export_range(0.0, 1.0) var jolt := 0.0

static var all: Array[Portal] = []

var count := 0
var open := true

var _screens: Array = []             # per viewer: [MeshInstance3D, ShaderMaterial] or null
var _prev := Vector3(0, 0, INF)      # where the eye was last time, in portal space

static var _shader: Shader


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	process_physics_priority = 1000          # after the player has moved
	View.ensure(self)


# Maps a point in front of this portal to the matching point beyond `target`.
func link() -> Transform3D:
	if target is Portal:
		return target.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * global_transform.affine_inverse()
	return target.global_transform * global_transform.affine_inverse()


# ── What portal_view.gd draws on it ──────────────────────────────────────────

func hide_screens() -> void:
	for s in _screens:
		if s != null:
			s[0].visible = false


# The opening as viewer number `viewer` sees it.
func screen(viewer: int) -> ShaderMaterial:
	while _screens.size() <= viewer:
		_screens.append(null)
	if _screens[viewer] == null:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SCREEN_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		var box := BoxMesh.new()
		box.size = Vector3(size.x, size.y, DEPTH)
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = mat
		mi.position.z = -DEPTH * 0.5
		mi.layers = View.layer(viewer)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_screens[viewer] = [mi, mat]
	_screens[viewer][0].visible = true
	return _screens[viewer][1]


const SCREEN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform int mode = 2;                // 0 the picture fills the screen, 1 it lies on the opening, 2 nothing to show
uniform vec3 eye;                    // the viewer, in portal space
uniform vec4 rect;                   // the part of the opening's plane the picture covers: corner, size
uniform vec3 blank : source_color = vec3(0.0);
uniform float shown = 1.0;
varying vec3 at;
void vertex() { at = VERTEX - vec3(0.0, 0.0, 0.3); }
void fragment() {
	vec3 col = blank;
	if (mode == 0) {
		col = textureLod(view, SCREEN_UV, 0.0).rgb;
	} else if (mode == 1) {
		vec3 hit = eye + (at - eye) * (eye.z / max(eye.z - at.z, 1e-4));
		vec2 uv = (hit.xy - rect.xy) / rect.zw;
		col = textureLod(view, vec2(uv.x, 1.0 - uv.y), 0.0).rgb;
	}
	ALBEDO = mix(blank, col, shown);
}
"""


# ── Going through ────────────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	try_cross()


# Also called right before drawing: the head bobs between physics steps and must never be caught
# on the wrong side for a frame.
func try_cross() -> void:
	if not open or not traversable or not (target is Portal) or not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not player.has_method("pass_through"):
		return
	var cam: Node3D = player.get("camera")
	var local := global_transform.affine_inverse() * (cam.global_position if cam else player.global_position)
	var inside := absf(local.x) < size.x * 0.5 + 0.1 and absf(local.y) < size.y * 0.5 + 0.6
	# A short step from one side to the other: being teleported past it is not a crossing.
	if _prev.z > 0.0 and local.z <= 0.0 and inside and _prev.distance_to(local) < 2.0:
		player.pass_through(link())
		(target as Portal)._prev = Vector3(0, 0, INF)
		local = Vector3(0, 0, INF)
		count += 1
		var level := StoryLevel.of(self)
		if level and count <= lines.size() and lines[count - 1] != "":
			level.say([lines[count - 1]])
		if max_crossings >= 0 and count >= max_crossings:
			open = false
		if jolt > 0.0:
			SpaceFX.jolt(self, jolt)
		crossed.emit(count)
	_prev = local


# intersect_ray() that goes on through portals. The answer has the hit (if any) plus "dir", the
# direction it arrived with, and "path", the [from, to] pieces it flew.
static func cast(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D) -> Dictionary:
	var path: Array = []
	for hop in 5:
		var hit := space.intersect_ray(query)
		var from := query.from
		var to: Vector3 = hit["position"] if hit else query.to
		var dir := from.direction_to(query.to)
		var best: Portal = null
		var best_at := to
		for p in all:
			if not p.open or not p.traversable or not (p.target is Portal):
				continue
			var inv := p.global_transform.affine_inverse()
			var a := inv * from
			var b := inv * best_at
			if a.z <= 0.0 or b.z > 0.0:
				continue
			var c := a.lerp(b, a.z / (a.z - b.z))
			if absf(c.x) < p.size.x * 0.5 and absf(c.y) < p.size.y * 0.5:
				best = p
				best_at = p.global_transform * c
		path.append([from, best_at])
		if best == null or hop == 4:
			hit["dir"] = dir
			hit["path"] = path
			return hit
		var m := best.link()
		query.to = m * query.to
		query.from = m * best_at + (m.basis * dir).normalized() * 0.01
	return {}


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return [open, count]


func restore_checkpoint(was: Variant) -> void:
	open = was[0]
	count = was[1]
