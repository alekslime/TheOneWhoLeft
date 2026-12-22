@tool
class_name KitProp
extends Node3D
# Furniture, lights and worse, picked by `kind`. Origin on the floor, except the hanging ones (origin
# at the ceiling hook) and the wall torch (origin on the wall, 2.6 m up, pointing out along +Z).

const Materials := preload("res://scripts/kit/kit_materials.gd")
const Cellar := preload("res://scripts/cellar_arena.gd")
const Hooks := preload("res://scripts/hooks_arena.gd")
const Hell := preload("res://scripts/hell_arena.gd")
const People := preload("res://scripts/kit/kit_people.gd")
const ArenaNoise := preload("res://scripts/arena_noise.gd")
const GameSettings := preload("res://scripts/game_settings.gd")

@export_enum("barrel", "sack", "bottle_rack", "table", "chair", "bed", "portrait", "torch", "lamp", "candle",
		"brazier", "hog", "side", "figure", "column", "arch", "vault", "sitter", "body", "slumped") var kind := "barrel":
	set(v):
		kind = v
		_rebuild()
@export var light_energy := 2.0:
	set(v):
		light_energy = v
		_rebuild()
@export var light_range := 9.0:
	set(v):
		light_range = v
		_rebuild()
## Chain length of hanging things, height of columns, half width of arches and vaults.
@export var length := 1.2:
	set(v):
		length = v
		_rebuild()

static var _meshes: Dictionary = {}

var _light: OmniLight3D
var _swing: Node3D
var _energy := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = fmod(absf(global_position.x * 3.7 + global_position.z * 1.3), TAU)
	_rebuild()


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase
	if _light:
		_light.light_energy = _energy * (0.9 + 0.07 * sin(t * 9.0) + 0.05 * sin(t * 23.0))
	if _swing:
		_swing.rotation = Vector3(sin(t * 0.9) * 0.05, 0.0, sin(t * 0.7 + 1.0) * 0.06)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children(true):
		if c.has_meta("kit"):
			c.free()
	_light = null
	_swing = null
	match kind:
		"barrel":
			_mesh(_shared("barrel", Cellar._make_barrel), "wood")
			_solid(Vector3(0.95, 1.1, 0.95), Vector3(0, 0.55, 0))
		"sack":
			var s := SphereMesh.new()
			s.radius = 0.42
			s.height = 0.62
			s.radial_segments = 10
			s.rings = 6
			_mesh(s, "sack", Vector3(0, 0.26, 0))
		"bottle_rack":
			for y in [0.1, 0.72, 1.34, 1.96]:
				_box(Vector3(3.0, 0.06, 0.45), Vector3(0, y, 0), "wood")
			for x in [-1.5, 0.0, 1.5]:
				_box(Vector3(0.08, 2.0, 0.45), Vector3(x, 1.0, 0), "wood")
			var bottles: Array = []
			for row in 3:
				for k in 12:
					if hash(Vector2i(row, k) + Vector2i(int(_phase * 100.0), 0)) % 6 > 0:
						bottles.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.35 + k * 0.24, 0.2 + row * 0.62, -0.18)))
			_many(_shared("bottle", Cellar._make_bottle), bottles, "glass")
			_solid(Vector3(3.0, 2.0, 0.5), Vector3(0, 1.0, 0))
		"table":
			_box(Vector3(2.4, 0.08, 1.2), Vector3(0, 0.82, 0), "wood")
			for x in [-1.05, 1.05]:
				for z in [-0.45, 0.45]:
					_box(Vector3(0.1, 0.8, 0.1), Vector3(x, 0.4, z), "wood")
			_solid(Vector3(2.4, 0.9, 1.2), Vector3(0, 0.45, 0))
		"chair":
			_box(Vector3(0.48, 0.06, 0.48), Vector3(0, 0.46, 0), "wood")
			_box(Vector3(0.48, 0.65, 0.05), Vector3(0, 0.8, -0.22), "wood")
			for x in [-0.2, 0.2]:
				for z in [-0.2, 0.2]:
					_box(Vector3(0.05, 0.46, 0.05), Vector3(x, 0.23, z), "wood")
			_solid(Vector3(0.5, 0.9, 0.5), Vector3(0, 0.45, 0))
		"bed":
			_box(Vector3(1.6, 0.3, 2.1), Vector3(0, 0.3, 0), "wood")
			_box(Vector3(1.5, 0.22, 2.0), Vector3(0, 0.55, 0), "cloth")
			_box(Vector3(1.6, 1.2, 0.1), Vector3(0, 0.6, -1.05), "wood")
			_box(Vector3(1.2, 0.14, 0.4), Vector3(0, 0.72, -0.75), "paper")
			_solid(Vector3(1.6, 0.7, 2.1), Vector3(0, 0.35, 0))
		"portrait":         # faces +Z, hangs on a wall. Nobody in it has a face.
			_box(Vector3(1.0, 1.3, 0.06), Vector3.ZERO, "gold")
			_box(Vector3(0.82, 1.12, 0.02), Vector3(0, 0, 0.035), "black")
			_box(Vector3(0.4, 0.34, 0.02), Vector3(0, -0.36, 0.045), "carpet")
			var face := SphereMesh.new()
			face.radius = 0.14
			face.height = 0.36
			face.radial_segments = 10
			face.rings = 6
			_mesh(face, "paper", Vector3(0, 0.02, 0.045)).scale.z = 0.1
		"torch":
			var stick := _cyl(0.045, 0.045, 0.7, "wood", Vector3(0, 0, 0.32))
			stick.rotation.x = 0.4
			_box(Vector3(0.3, 0.2, 0.2), Vector3(0, -0.2, 0.1), "steel")
			_cyl(0.0, 0.17, 0.45, "fire", Vector3(0, 0.45, 0.48))
			_lamp(Vector3(0, 0.6, 0.8), Color(1.0, 0.58, 0.32))
		"lamp":
			_cyl(0.02, 0.02, length, "steel", Vector3(0, -length * 0.5, 0))
			_cyl(0.06, 0.38, 0.3, "steel", Vector3(0, -length - 0.1, 0))
			var bulb := SphereMesh.new()
			bulb.radius = 0.13
			bulb.height = 0.26
			_mesh(bulb, "bulb", Vector3(0, -length - 0.26, 0))
			_lamp(Vector3(0, -length - 0.6, 0), Color(1.0, 0.36, 0.2))
			_shaft(Vector3(0, -length - 0.3, 0), Color(1.0, 0.42, 0.25))
		"candle":
			_cyl(0.035, 0.04, 0.22, "paper", Vector3(0, 0.11, 0))
			_cyl(0.0, 0.02, 0.09, "light", Vector3(0, 0.27, 0))
			_lamp(Vector3(0, 0.45, 0), Color(1.0, 0.72, 0.42))
		"brazier":
			_cyl(0.07, 0.1, 0.85, "steel", Vector3(0, 0.42, 0))
			_cyl(0.5, 0.28, 0.38, "steel", Vector3(0, 1.02, 0))
			_cyl(0.0, 0.3, 0.75, "hellfire", Vector3(0, 1.55, 0))
			_lamp(Vector3(0, 1.9, 0), Color(1.0, 0.3, 0.15))
			_solid(Vector3(0.8, 1.2, 0.8), Vector3(0, 0.6, 0))
		"hog", "side", "figure":
			_swing = Node3D.new()
			_add(_swing)
			_into(_swing, _cyl(0.025, 0.025, length, "steel", Vector3(0, -length * 0.5, 0)))
			var made: Callable = {"hog": Hooks._make_hog, "side": Hooks._make_side, "figure": Hooks._make_figure}[kind]
			_into(_swing, _mesh(_shared(kind, made), "flesh", Vector3(0, -length, 0)))
		"sitter", "body", "slumped":
			# A guest at her table (suit, a sack over the head); the dead are left bare.
			var pose: String = {"sitter": "sit", "body": "lie", "slumped": "slump"}[kind]
			var parts: Array = _shared_pair(pose)
			_mesh(parts[0], "suit" if kind == "sitter" else "flesh")
			_mesh(parts[1], "sack" if kind == "sitter" else "flesh")
		"column":
			_mesh(Hooks._make_column(maxf(length, 2.0)), "marble")
			_solid(Vector3(1.5, maxf(length, 2.0), 1.5), Vector3(0, maxf(length, 2.0) * 0.5, 0))
		"arch":
			_mesh(Cellar._flat_arch(length, 0.9, 0.35, 0.6), "dark_brick")
		"vault":                         # a tall arch for a tall hall: rises half its span
			_mesh(Cellar._flat_arch(length, length * 0.5, 0.5, 0.9), "concrete")
	set_process(_light != null or _swing != null)


# ── parts ────────────────────────────────────────────────────────────────────

func _add(n: Node3D) -> void:
	n.set_meta("kit", true)
	add_child(n, false, INTERNAL_MODE_FRONT)


func _into(parent: Node3D, n: Node3D) -> void:
	n.get_parent().remove_child(n)
	parent.add_child(n)


static func _shared(id: String, make: Callable) -> Mesh:
	if not _meshes.has(id):
		_meshes[id] = make.call()
	return _meshes[id]


static func _shared_pair(pose: String) -> Array:
	if not _meshes.has("person_" + pose):
		_meshes["person_" + pose] = People.make(pose)
	return _meshes["person_" + pose]


func _mesh(m: Mesh, surface: String, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Materials.surface(surface)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi)
	return mi


func _many(m: Mesh, places: Array, surface: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Materials.surface(surface)
	_add(mi)


func _box(size: Vector3, at: Vector3, surface: String) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, surface, at)


func _cyl(top: float, bottom: float, high: float, surface: String, at: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = high
	c.radial_segments = 8
	c.rings = 1
	return _mesh(c, surface, at)


func _lamp(at: Vector3, c: Color) -> void:
	if light_energy <= 0.0:
		return
	_light = OmniLight3D.new()
	_light.light_color = c
	_light.omni_range = light_range
	_light.light_energy = light_energy
	_light.position = at
	_energy = light_energy
	_add(_light)


# A cone of lit air under a lamp: faint, added on top, fading toward the floor and close to the eye.
# Hidden with LOW GRAPHICS (group "atmosphere", game_settings.gd).
func _shaft(top: Vector3, c: Color) -> void:
	if light_energy <= 0.0:
		return
	var high := 4.2
	var cone := CylinderMesh.new()
	cone.top_radius = 0.3
	cone.bottom_radius = 1.9
	cone.height = high
	cone.radial_segments = 10
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var key := "shaft_%s" % c.to_html()
	if not _meshes.has(key):
		var m := ShaderMaterial.new()
		m.shader = ArenaNoise.make_shader(Cellar.SHAFT_SHADER)
		m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("strength", 0.06)
		m.set_shader_parameter("len", high)
		_meshes[key] = m
	var mi := _mesh(cone, "black", top - Vector3(0, high * 0.5, 0))
	mi.material_override = _meshes[key]
	mi.add_to_group("atmosphere")
	mi.visible = not GameSettings.values.get("low_graphics", false)


func _solid(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	_add(body)
