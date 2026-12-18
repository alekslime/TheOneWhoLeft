extends Node
# Builds scenes/levels/space_lab.tscn: a hub with four doors, each a Portal into a test area for
# one space trick. After that the scene is an ordinary editable scene; rerun this only to start over.
#   godot --path . res://tools/make_space_lab.tscn

const OUT := "res://scenes/levels/space_lab.tscn"
const H := 4.0

var root: Node3D
var _mats := {}


func _ready() -> void:
	root = Node3D.new()
	root.name = "SpaceLab"
	_env()
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	_own(root, player, "Player")
	player.position = Vector3(0, 1.0, 3.0)

	# Hub: a 12 x 12 room, a door in each wall.
	var hub := _group("Hub", Vector3.ZERO)
	_room(hub, Vector3(12, H, 12), Color(0.55, 0.5, 0.45), ["n", "s", "e", "w"])
	_light(hub, Vector3(0, 3.6, 0), Color(1, 0.9, 0.75), 14.0)
	_label(hub, "N: bigger inside   W: endless corridor   E: gravity   S: recursion", Vector3(0, 3.2, 5.9), PI)

	# North: a closet that opens onto a hall 30 x 60, 18 high.
	var hall := _group("BigHall", Vector3(300, 0, 0))
	_room(hall, Vector3(30, 18, 60), Color(0.35, 0.3, 0.3), ["s"])
	for i in 6:
		for sx in [-1, 1]:
			_box(hall, "Pillar%d%s" % [i, "L" if sx < 0 else "R"], Vector3(sx * 9, 9, 22 - i * 10), Vector3(2, 18, 2), Color(0.45, 0.4, 0.38))
	_light(hall, Vector3(0, 14, 0), Color(1, 0.6, 0.4), 45.0)
	_light(hall, Vector3(0, 6, -24), Color(0.6, 0.7, 1), 25.0)
	_pair(hub, Vector3(0, 0, -6), 0.0, hall, Vector3(0, 0, 30), PI, "North")

	# West: a corridor that never ends. Every 5 m the same arch; a LoopTrigger 30 m in puts you
	# back 20 m, so walking away from the hub goes on forever. Turn round to get out.
	var cor := _group("Corridor", Vector3(-300, 0, 0))
	_box(cor, "Floor", Vector3(0, -0.25, -25), Vector3(4, 0.5, 60), Color(0.3, 0.28, 0.26))
	_box(cor, "Ceiling", Vector3(0, 3.75, -25), Vector3(4, 0.5, 60), Color(0.3, 0.28, 0.26))
	_box(cor, "WallL", Vector3(-2.25, 1.75, -25), Vector3(0.5, 3.5, 60), Color(0.4, 0.35, 0.3))
	_box(cor, "WallR", Vector3(2.25, 1.75, -25), Vector3(0.5, 3.5, 60), Color(0.4, 0.35, 0.3))
	_box(cor, "End", Vector3(0, 1.75, 5.25), Vector3(4, 3.5, 0.5), Color(0.4, 0.35, 0.3))
	_box(cor, "FarEnd", Vector3(0, 1.75, -55.25), Vector3(4, 3.5, 0.5), Color(0, 0, 0))
	for i in 12:
		var z := -2.5 - i * 5.0
		_box(cor, "Rib%d" % i, Vector3(0, 3.3, z), Vector3(4, 0.4, 0.4), Color(0.55, 0.2, 0.15))
		if i % 2 == 0:
			_light(cor, Vector3(0, 3.0, z), Color(1, 0.7, 0.4), 6.0)
	var loop := LoopTrigger.new()
	_own(cor, loop, "Loop")
	loop.position = Vector3(0, 1.75, -32.5)
	_shape(loop, Vector3(4, 3.5, 0.2))
	var back := Marker3D.new()
	_own(cor, back, "LoopTarget")
	back.position = Vector3(0, 1.75, -12.5)
	loop.target = back
	_pair(hub, Vector3(-6, 0, 0), PI * 0.5, cor, Vector3(0, 0, 4.0), PI, "West")

	# East: gravity. A room where the far half pulls you onto the wall, and a tube you can walk
	# all the way round.
	var grav := _group("Gravity", Vector3(0, 0, 300))
	_room(grav, Vector3(16, 16, 16), Color(0.3, 0.35, 0.4), ["s", "n"], ["s"])
	var wall_zone := GravityZone.new()
	_own(grav, wall_zone, "WallZone")
	wall_zone.position = Vector3(5, 8, 0)
	wall_zone.rotation = Vector3(0, 0, PI * 0.5)        # +Y turns to -X: the east wall is the floor
	_shape(wall_zone, Vector3(16, 6, 16))
	_light(grav, Vector3(0, 12, 0), Color(0.8, 0.9, 1), 30.0)
	var tube := CSGCylinder3D.new()
	_own(grav, tube, "Tube")
	tube.radius = 4.5
	tube.height = 24.0
	tube.sides = 20
	tube.use_collision = true
	tube.position = Vector3(0, 4.4, -20)
	tube.rotation = Vector3(PI * 0.5, 0, 0)
	tube.material = _mat(Color(0.5, 0.45, 0.35))
	var hole := CSGCylinder3D.new()
	_own(tube, hole, "Inside")
	hole.radius = 4.0
	hole.height = 24.2
	hole.sides = 20
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	_box(grav, "TubeCap", Vector3(0, 4.4, -32.3), Vector3(10, 10, 0.5), Color(0.2, 0.2, 0.2))
	var tz := GravityZone.new()
	_own(grav, tz, "TubeZone")
	tz.mode = GravityZone.Mode.CYLINDER
	tz.position = Vector3(0, 4.4, -21)
	tz.rotation = Vector3(PI * 0.5, 0, 0)
	_cyl_shape(tz, 4.0, 22.0)
	for i in 4:
		_light(grav, Vector3(0, 4.5, -12 - i * 6), Color(1, 0.8, 0.5), 7.0)
	_pair(hub, Vector3(6, 0, 0), -PI * 0.5, grav, Vector3(0, 0, 8), PI, "East")

	# South: recursion. Two portals facing each other across a room, and a dollhouse window.
	var rec := _group("Recursion", Vector3(0, 0, -300))
	_room(rec, Vector3(12, H, 12), Color(0.45, 0.42, 0.5), ["n"])
	var pa := _portal(rec, "MirrorA", Vector3(-5.9, 1.6, 0), PI * 0.5, Vector2(2.4, 3.2))
	var pb := _portal(rec, "MirrorB", Vector3(5.9, 1.6, 0), -PI * 0.5, Vector2(2.4, 3.2))
	pa.target = pb
	pb.target = pa
	for p in [pa, pb]:
		p.recursive = true
		p.traversable = false
	_box(rec, "Table", Vector3(0, 0.45, 2), Vector3(1.6, 0.9, 1.2), Color(0.35, 0.25, 0.2))
	_box(rec, "Dollhouse", Vector3(0, 1.2, 2), Vector3(1.0, 0.6, 0.7), Color(0.6, 0.55, 0.5))
	_box(rec, "Statue", Vector3(2.5, 1, -2), Vector3(0.6, 2, 0.6), Color(0.8, 0.75, 0.7))
	var marker := Marker3D.new()
	_own(rec, marker, "DollhouseView")
	marker.position = Vector3(0, 1.7, 5.5)    # looking north into the room
	marker.scale = Vector3.ONE * 8.0
	var doll := _portal(rec, "DollhouseWindow", Vector3(0, 1.2, 1.64), PI, Vector2(0.8, 0.5))
	doll.traversable = false
	doll.target = marker
	_light(rec, Vector3(0, 3.6, 0), Color(0.9, 0.85, 1), 14.0)
	_pair(hub, Vector3(0, 0, 6), PI, rec, Vector3(0, 0, -6), 0.0, "South")

	_save()


# ── helpers ──────────────────────────────────────────────────────────────────

func _own(parent: Node, n: Node, nm: String) -> void:
	n.name = nm
	parent.add_child(n)
	n.owner = root


func _group(nm: String, pos: Vector3) -> Node3D:
	var g := Node3D.new()
	_own(root, g, nm)
	g.position = pos
	return g


func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_mats[c] = m
	return _mats[c]


func _box(parent: Node, nm: String, pos: Vector3, size: Vector3, c: Color) -> CSGBox3D:
	var b := CSGBox3D.new()
	_own(parent, b, nm)
	b.size = size
	b.position = pos
	b.use_collision = true
	b.material = _mat(c)
	return b


# A box room centred on the group, floor at y = 0, with a 2.4 x 3.2 door gap in the listed walls.
func _room(g: Node3D, size: Vector3, c: Color, doors: Array, vests = null) -> void:
	if vests == null:
		vests = doors
	var t := 0.5
	_box(g, "Floor", Vector3(0, -t * 0.5, 0), Vector3(size.x + t * 2, t, size.z + t * 2), c.darkened(0.3))
	_box(g, "Ceiling", Vector3(0, size.y + t * 0.5, 0), Vector3(size.x + t * 2, t, size.z + t * 2), c.darkened(0.5))
	var walls := {"n": [Vector3(0, 0, -1), size.x], "s": [Vector3(0, 0, 1), size.x], "e": [Vector3(1, 0, 0), size.z], "w": [Vector3(-1, 0, 0), size.z]}
	for k in walls:
		var d: Vector3 = walls[k][0]
		var w: float = walls[k][1]
		var center := Vector3(d.x * (size.x + t) * 0.5, size.y * 0.5, d.z * (size.z + t) * 0.5)
		var along := Vector3(absf(d.z), 0, absf(d.x))
		var thick := Vector3(absf(d.x), 0, absf(d.z)) * t
		if not doors.has(k):
			_box(g, "Wall_" + k, center, along * w + thick + Vector3(0, size.y, 0), c)
			continue
		var side := (w - 2.4) * 0.5
		for s in [-1, 1]:
			_box(g, "Wall_%s%d" % [k, s], center + along * s * (1.2 + side * 0.5), along * side + thick + Vector3(0, size.y, 0), c)
		_box(g, "Wall_%s_top" % k, center + Vector3(0, 1.6 + (size.y - 3.2) * 0.5 - size.y * 0.5 + 1.6, 0), along * 2.4 + thick + Vector3(0, size.y - 3.2, 0), c)
		if not vests.has(k):
			continue
		# A small vestibule behind the door, so the body has room to step through.
		var out := center + d * 1.0 + Vector3(0, -size.y * 0.5, 0)
		_box(g, "Vest_%s_floor" % k, out + Vector3(0, -0.25, 0), along * 3.4 + Vector3(absf(d.x), 0, absf(d.z)) * 1.5 + Vector3(0, 0.5, 0), c.darkened(0.3))
		_box(g, "Vest_%s_back" % k, out + d * 1.0 + Vector3(0, 1.75, 0), along * 3.4 + thick + Vector3(0, 3.5, 0), Color(0, 0, 0))


func _portal(parent: Node, nm: String, pos: Vector3, yaw: float, size := Vector2(2.4, 3.2)) -> Portal:
	var p := Portal.new()
	_own(parent, p, nm)
	p.position = pos
	p.rotation = Vector3(0, yaw, 0)
	p.size = size
	return p


# Portals in a hub door and an area door, facing into their rooms. Door positions are at floor level.
func _pair(a: Node3D, a_pos: Vector3, a_yaw: float, b: Node3D, b_pos: Vector3, b_yaw: float, nm: String, size := Vector2(2.4, 3.2)) -> void:
	var pa := _portal(a, "Door" + nm, a_pos + Vector3(0, size.y * 0.5, 0), a_yaw, size)
	var pb := _portal(b, "Door" + nm, b_pos + Vector3(0, size.y * 0.5, 0), b_yaw, size)
	pa.target = pb
	pb.target = pa


func _shape(area: Area3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	_own(area, cs, "Shape")


func _cyl_shape(area: Area3D, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	_own(area, cs, "Shape")


func _light(parent: Node, pos: Vector3, c: Color, rng: float) -> void:
	var l := OmniLight3D.new()
	_own(parent, l, "Light%d" % parent.get_child_count())
	l.position = pos
	l.light_color = c
	l.omni_range = rng
	l.light_energy = 1.4


func _label(parent: Node, text: String, pos: Vector3, yaw: float) -> void:
	var l := Label3D.new()
	_own(parent, l, "Sign")
	l.text = text
	l.position = pos
	l.rotation = Vector3(0, yaw, 0)
	l.pixel_size = 0.006


func _env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.48, 0.45)
	e.ambient_light_energy = 0.25
	we.environment = e
	_own(root, we, "WorldEnvironment")


func _save() -> void:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, OUT)
	print("make_space_lab: ", "saved " + OUT if err == OK else "FAILED %d" % err)
	get_tree().quit(0 if err == OK else 1)
