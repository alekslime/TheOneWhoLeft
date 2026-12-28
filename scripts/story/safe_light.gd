@tool
class_name SafeLight
extends Node3D
# A lamp on a chain with a pool of light under it. The Lodger does not walk into a light you are
# standing in, and you get your breath back there. Origin on the floor, in the middle of the pool.
# With `burns` above 0 it goes out that many seconds after you first step into it.

@export var radius := 2.6
@export var height := 3.2
@export var tint := Color(1.0, 0.72, 0.42)
@export var energy := 3.4
@export var burns := 0.0
@export var lines: PackedStringArray = []
@export var checkpoint := true

const HEAL := 9.0

var out := false
var _light: SpotLight3D
var _bulb: StandardMaterial3D
var _hum: AudioStreamPlayer3D
var _in := false
var _met := false
var _burnt := 0.0


func _ready() -> void:
	add_to_group(&"safe_light")
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.03)
	_part(0.012, 0.012, 0.42, height - 0.21, dark)            # the cord, the shade, the bulb
	_part(0.05, 0.3, 0.2, height - 0.5, dark)
	_bulb = StandardMaterial3D.new()
	_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulb.albedo_color = tint
	_part(0.05, 0.07, 0.12, height - 0.62, _bulb)
	_light = SpotLight3D.new()
	_light.light_color = tint
	_light.spot_range = height + 2.5
	_light.spot_angle = rad_to_deg(atan(radius / (height - 0.6))) + 9.0
	_light.spot_angle_attenuation = 0.7
	_light.position.y = height - 0.55
	_light.rotation.x = -PI * 0.5
	add_child(_light, false, INTERNAL_MODE_FRONT)
	# A little of it comes back off the floor.
	var bounce := OmniLight3D.new()
	bounce.name = "Bounce"
	bounce.light_color = tint
	bounce.omni_range = radius * 2.1
	bounce.position.y = 0.9
	add_child(bounce, false, INTERNAL_MODE_FRONT)
	if Engine.is_editor_hint():
		_shine(1.0)
		return
	_hum = AudioStreamPlayer3D.new()
	var s: AudioStreamOggVorbis = load("res://assets/sounds/made/bulb.ogg").duplicate()
	s.loop = true
	_hum.stream = s
	_hum.unit_size = 2.0
	_hum.max_distance = 14.0
	_hum.position.y = height - 0.6
	add_child(_hum)
	_hum.play()


func _part(top: float, bottom: float, h: float, y: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 10
	mi.mesh = c
	mi.material_override = m
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi, false, INTERNAL_MODE_FRONT)


func holds(at: Vector3) -> bool:
	var d := at - global_position
	return not out and Vector2(d.x, d.z).length() < radius and absf(d.y) < height


func _shine(k: float) -> void:
	_bulb.albedo_color = tint * lerpf(0.03, 1.5, k)
	_light.light_energy = energy * k
	(get_node("Bounce") as OmniLight3D).light_energy = energy * 0.16 * k


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or out:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	var t := Time.get_ticks_msec() * 0.001 + global_position.x
	var k := 0.94 + 0.04 * sin(t * 11.0) + 0.02 * sin(t * 37.0)
	var here := holds(player.global_position)
	if here and not player.is_dead and player.current_health < player.max_health:
		player.current_health = minf(player.current_health + HEAL * delta, player.max_health)
		if player.hud:
			player.hud.update_health(player.current_health, player.max_health)
	if here and not _in and not _met:
		_met = true
		var level := StoryLevel.of(self)
		if level:
			level.say(lines)
			if checkpoint:
				level.save_checkpoint()
	_in = here
	if burns > 0.0 and _met:
		_burnt += delta
		if _burnt > burns - 3.0:
			k *= 0.35 + 0.65 * float(sin(t * 31.0) * sin(t * 13.0) > -0.2)
		if _burnt > burns:
			die()
			return
	_shine(k)


func die() -> void:
	out = true
	_shine(0.0)
	_hum.stream = load("res://assets/sounds/made/lights_out.ogg")
	_hum.unit_size = 8.0
	_hum.play()


func checkpoint_state() -> Variant:
	return [out, _met]


func restore_checkpoint(was: Variant) -> void:
	_met = was[1]
	if was[0]:
		out = true
		_shine(0.0)
		_hum.stop()
