extends Node
# Draws every Portal. One of these exists while there are portals in the scene (Portal adds it).
#
# Each frame it starts from the player's camera, finds the openings that can be seen, and gives each
# a camera on the other side; then it does the same for what those cameras see, and so on until the
# budget is spent. The cameras are off-axis: they look straight through the opening and their near
# plane IS the opening, so nothing between the camera and the opening can get in the picture and
# nothing beyond it is cut off, from any angle.
#
# Every viewer (0 = the player, then one per camera) has its own render layer, because the same
# portal shows each of them something else. Render layers 14-20 belong to this file.

const Portals := preload("res://scripts/space/portal.gd")
const GameSettings := preload("res://scripts/game_settings.gd")
const BUDGET := 5                    # renders per frame at most
const SCALE: Array = [0.7, 0.5, 0.4, 0.33, 0.25]      # of the window, for each of them
const MAX_DEPTH := 4
const CLOSE := 1.5                   # nearer than this the picture is drawn like the player's own view
const FIRST_BIT := 19
const ALL_BITS := 0x3F << 14         # layers 15-20
const BODY_BIT := 1 << 13            # layer 14: the player's own body, only seen through portals

static var _one: Node = null

var _vps: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _rects: Array = []               # what each picture covered last frame, [portal, Vector4]
var _seen: Dictionary = {}           # portal -> frame it was last in sight of the player


static func ensure(beside: Node) -> void:
	if _one == null or not is_instance_valid(_one) or not _one.is_inside_tree():
		_one = new()
		_one.name = "PortalView"
		beside.add_child(_one, false, INTERNAL_MODE_BACK)


static func layer(viewer: int) -> int:
	return 1 << (FIRST_BIT - viewer)


func _ready() -> void:
	process_priority = 1000          # after everything that moves the camera
	# Nested, because the renderer draws a viewport's children before itself: the deepest first.
	var parent: Node = self
	for i in BUDGET:
		var vp := SubViewport.new()
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.handle_input_locally = false
		vp.gui_disable_input = true
		parent.add_child(vp)
		var cam := Camera3D.new()
		cam.current = true
		vp.add_child(cam)
		_vps.append(vp)
		_cams.append(cam)
		_rects.append([null, Vector4(0, 0, 1, 1)])
		parent = vp
	_keep_weapon_in_front.call_deferred()


# The gun reaches through an opening before the eye does. Drawn as if it were ten times nearer, it
# stays in front of the portal (and stops poking into walls).
func _keep_weapon_in_front() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.get("camera") == null:
		return
	for mi: MeshInstance3D in player.camera.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m:
				m.use_z_clip_scale = true
				m.z_clip_scale = 0.1


func _process(_delta: float) -> void:
	var main := get_viewport().get_camera_3d()
	if main == null:
		return
	for p in Portals.all:
		p.try_cross()
		p.hide_screens()
	main.cull_mask = (main.cull_mask & ~ALL_BITS & ~BODY_BIT) | layer(0)

	var window := Vector2(get_window().size)
	var aspect := window.x / maxf(window.y, 1.0)
	var env := main.get_world_3d().environment
	var blank := env.fog_light_color if env and env.fog_enabled else Color.BLACK
	var budget := 2 if GameSettings.values.get("low_graphics", false) else BUDGET
	var used := 0
	var old := _rects.duplicate()
	var viewers: Array = [_main_viewer(main, aspect)]
	var i := 0
	while i < viewers.size():
		var v: Dictionary = viewers[i]
		for s in _in_sight(v, i == 0):
			var p: Portal = s[1]
			var eye: Vector3 = s[2]
			var mat := p.screen(i)
			var far: float = v["eye"].distance_to(p.global_position)
			mat.set_shader_parameter("blank", blank)
			mat.set_shader_parameter("eye", eye)
			mat.set_shader_parameter("shown", 1.0 - smoothstep(p.render_distance * 0.8, p.render_distance, far))
			var again: int = v["chain"].count(p)
			if used < budget and v["depth"] < MAX_DEPTH and (p.recursive or again == 0):
				viewers.append(_open_view(used, i, v, p, eye, s[3], aspect, window, main))
				var fills: bool = viewers[-1]["fills"]
				mat.set_shader_parameter("view", _vps[used].get_texture())
				mat.set_shader_parameter("mode", 0 if fills else 1)
				mat.set_shader_parameter("rect", _rects[used][1])
				used += 1
				continue
			# Out of budget inside its own reflection: last frame's picture from further out, which
			# at that size cannot be told from the real thing.
			mat.set_shader_parameter("mode", 2)
			var up: Dictionary = v
			while up["parent"] >= 0:
				var mine: int = up["vp"]
				up = viewers[up["parent"]]
				if mine != v["vp"] and old[mine][0] == p:
					mat.set_shader_parameter("view", _vps[mine].get_texture())
					mat.set_shader_parameter("mode", 1)
					mat.set_shader_parameter("rect", old[mine][1])
					break
		i += 1
	for k in BUDGET:
		_vps[k].render_target_update_mode = SubViewport.UPDATE_ALWAYS if k < used else SubViewport.UPDATE_DISABLED
		if k >= used:
			_rects[k] = [null, Vector4(0, 0, 1, 1)]


# A viewer: where the eye is, and the four corner rays of what it can see, going round.
func _main_viewer(cam: Camera3D, aspect: float) -> Dictionary:
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	var b := cam.global_basis.orthonormalized()
	var rays: Array = []
	for c in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		rays.append(b * Vector3(c.x * t * aspect, c.y * t, -1.0))
	return {"eye": cam.global_position, "basis": b, "rays": rays, "depth": 0, "chain": [], "parent": -1, "vp": -1, "exit": null, "fills": true}


# The portals this viewer sees, the largest first: [size in view, portal, eye in portal space, Rect2].
func _in_sight(v: Dictionary, player: bool) -> Array:
	var out: Array = []
	for p in Portals.all:
		if not p.open or p.target == null or not p.is_visible_in_tree():
			continue
		var inv := p.global_transform.affine_inverse()
		var eye: Vector3 = inv * v["eye"]
		if eye.z <= 0.0 or eye.length() > p.render_distance + p.size.length():
			continue
		var h := p.size * 0.5
		var poly: Array = [Vector3(-h.x, h.y, 0), Vector3(h.x, h.y, 0), Vector3(h.x, -h.y, 0), Vector3(-h.x, -h.y, 0)]
		for k in 4:                  # cut the opening to the edges of the view
			var a: Vector3 = v["rays"][k]
			var n: Vector3 = inv.basis * a.cross(v["rays"][(k + 1) % 4])
			poly = _clip(poly, n, -n.dot(eye))
		if v["exit"] != null:        # only what lies beyond the opening this viewer looks through
			var pl: Plane = v["exit"]
			var n2: Vector3 = inv.basis * pl.normal
			poly = _clip(poly, n2, pl.normal.dot(p.global_position) - pl.d - 0.02)
		if poly.size() < 3:
			continue
		if not _unblocked(v, p, poly):
			if not player or Engine.get_process_frames() - _seen.get(p, -100) > 6:
				continue
		elif player:
			_seen[p] = Engine.get_process_frames()
		var r := Rect2(poly[0].x, poly[0].y, 0, 0)
		for q in poly:
			r = r.expand(Vector2(q.x, q.y))
		out.append([r.get_area() / maxf(eye.length_squared(), 0.1), p, eye, r])
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out


# Keeps the part of the polygon where n·p + d >= 0.
func _clip(poly: Array, n: Vector3, d: float) -> Array:
	var out: Array = []
	for k in poly.size():
		var a: Vector3 = poly[k]
		var b: Vector3 = poly[(k + 1) % poly.size()]
		var da := n.dot(a) + d
		var db := n.dot(b) + d
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


# Is any of a few points of the opening in plain view? Walls are what the physics knows.
func _unblocked(v: Dictionary, p: Portal, poly: Array) -> bool:
	var mid := Vector3.ZERO
	for q in poly:
		mid += q
	mid /= poly.size()
	var points: Array = [mid]
	for k in poly.size():
		points.append(mid.lerp(poly[k], 0.94))
		points.append(mid.lerp((poly[k] + poly[(k + 1) % poly.size()]) * 0.5, 0.94))
	var space := p.get_world_3d().direct_space_state
	for q in points:
		var to: Vector3 = p.global_transform * (q + Vector3(0, 0, 0.05))
		var from: Vector3 = v["eye"]
		if v["exit"] != null:
			var start: Variant = (v["exit"] as Plane).intersects_segment(from, to)
			if start != null:
				from = start
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		if hit.is_empty() or hit["collider"] is CharacterBody3D:
			return true
	return false


# Puts camera `k` behind `p`'s target, to look through the part `r` of its opening.
func _open_view(k: int, from: int, v: Dictionary, p: Portal, eye: Vector3, r: Rect2, aspect: float, window: Vector2, main: Camera3D) -> Dictionary:
	var vp := _vps[k]
	var want := Vector2i((window * SCALE[k]).max(Vector2(16, 16)))
	if vp.size != want:
		vp.size = want
	var cam := _cams[k]
	var m := p.link()
	var s := m.basis.get_scale().x
	var normal := (m.basis * p.global_basis.z).normalized()          # back toward the camera
	var through := m * p.global_position
	cam.environment = main.environment
	cam.attributes = main.attributes
	cam.far = main.far * maxf(s, 1.0)
	cam.cull_mask = (main.cull_mask & ~ALL_BITS) | BODY_BIT | layer(k + 1)

	var fills: bool = from == 0 and eye.z < CLOSE and p.traversable
	var rays: Array = []
	var basis: Basis
	if fills:
		basis = (m.basis * v["basis"]).orthonormalized()
		# As far as it can go without cutting into what is beyond the opening.
		var near := INF
		for c in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			near = minf(near, -((v["basis"] as Basis).inverse() * (p.global_transform * Vector3(c.x, c.y, 0) - v["eye"])).z)
		cam.set_perspective(main.fov, clampf(near * 0.95, 0.02, 1.0), cam.far)
		for ray in v["rays"]:
			rays.append(m.basis * ray)
	else:
		basis = (m.basis * p.global_basis).orthonormalized()
		r = r.grow(0.01)
		var mid := r.get_center()
		var high := maxf(r.size.y, r.size.x / aspect)
		r = Rect2(mid - Vector2(high * aspect, high) * 0.5, Vector2(high * aspect, high))
		cam.set_frustum(high * s, (mid - Vector2(eye.x, eye.y)) * s, maxf(eye.z * s, 0.002), cam.far)
		for c in [Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position]:
			rays.append(m.basis * (p.global_basis * (Vector3(c.x, c.y, 0) - eye)))
	cam.global_transform = Transform3D(basis, m * (v["eye"] as Vector3))
	_rects[k] = [p, Vector4(r.position.x, r.position.y, r.size.x, r.size.y)]
	return {"eye": cam.global_position, "basis": basis, "rays": rays, "depth": v["depth"] + 1, "chain": v["chain"] + [p],
		"parent": from, "vp": k, "exit": Plane(-normal, through), "fills": fills}
