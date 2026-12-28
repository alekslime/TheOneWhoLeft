class_name Liar
extends Node3D
# It looks like something you need. In the afterimage it is what it is: somebody folded up on the floor
# with his mouth open. Come close to it unseen and it bites, and gets up. Look at it in the afterimage
# and it is found out: it dies of it, and leaves what it was pretending to be.

const PICKUP := preload("res://pickupable/HealthPickup.tscn")
const LodgerBody := preload("res://scripts/story/lodger_body.gd")
const BITE := 22.0
const NEAR := 1.7
const SEEN_FROM := 11.0
const HOLD := 0.35

## Gets up when it has bitten. Empty: it only bites.
@export var becomes: Encounter
## An honest one: exactly what it looks like. Somebody has to be.
@export var honest := false
@export var bite_lines: PackedStringArray = []
@export var found_lines: PackedStringArray = []

var done := false
var _lure: Node3D
var _jar: MeshInstance3D
var _light: OmniLight3D
var _thing: MeshInstance3D
var _mat: ShaderMaterial
var _look := 0.0
var _snd: AudioStreamPlayer3D
var _t := 0.0


func _ready() -> void:
	_lure = Node3D.new()
	add_child(_lure)
	_jar = MeshInstance3D.new()                 # as HealthPickup.tscn looks, medium
	var c := CylinderMesh.new()
	c.top_radius = 0.14
	c.bottom_radius = 0.14
	c.height = 0.16
	_jar.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.5, 0.1)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.5, 0.1)
	m.emission_energy_multiplier = 1.6
	_jar.material_override = m
	_jar.position.y = 0.55
	_lure.add_child(_jar)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.9, 0.5, 0.1)
	_light.omni_range = 2.6
	_light.light_energy = 1.1
	_light.position.y = 0.6
	_lure.add_child(_light)
	_mat = AfterImage.material(Color(1.0, 0.75, 0.35))
	_thing = MeshInstance3D.new()
	_thing.mesh = LodgerBody.make("crouch")
	_thing.scale = Vector3.ONE * 0.62
	_thing.material_override = _mat
	_thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thing.layers = AfterImage.BIT
	_thing.visible = not honest
	add_child(_thing)
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 9.0
	add_child(_snd)
	_t = global_position.x


func _physics_process(delta: float) -> void:
	if done:
		return
	_t += delta
	_jar.position.y = 0.55 + sin(_t * 2.0) * 0.07
	_jar.rotation.y = _t * 1.6
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null or player.is_dead:
		return
	var to := player.global_position - global_position
	if honest:
		if to.length() < NEAR and player.current_health < player.max_health:
			_leave_it(player.global_position)
		return
	var there := AfterImage.there()
	_lure.visible = not there
	AfterImage.show_on(_thing, _mat)
	if there:
		_thing.rotation.y = atan2(to.x, to.z)
		var cam: Camera3D = player.camera
		var at := global_position + Vector3.UP * 0.4 - cam.global_position
		var looking := not Blink.shut and at.length() < SEEN_FROM and (-cam.global_basis.z).dot(at.normalized()) > 0.96
		_look = _look + delta if looking else 0.0
		if _look > HOLD:
			_found_out()
	elif to.length() < NEAR:
		_bite(player)


func _bite(player: CharacterBody3D) -> void:
	done = true
	_lure.visible = false
	_play("liar_bite")
	player.take_damage(BITE, global_position, true)
	player.shake(0.2)
	_say(bite_lines)
	if becomes:
		becomes.start()
	queue_free_soon()


func _found_out() -> void:
	done = true
	_play("liar_found")
	_say(found_lines)
	_leave_it(global_position + Vector3.UP * 0.9)
	var t := create_tween()
	t.tween_property(_thing, "scale", Vector3(0.62, 0.02, 0.62), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): _thing.visible = false)
	queue_free_soon()


func _leave_it(at: Vector3) -> void:
	done = true
	_lure.visible = false
	var p = PICKUP.instantiate()
	p.setup(1, at)
	get_parent().add_child(p)


func _say(lines: PackedStringArray) -> void:
	var level := StoryLevel.of(self)
	if level and not lines.is_empty():
		level.say(lines)


func _play(file: String) -> void:
	_snd.stream = load("res://assets/sounds/made/%s.ogg" % file)
	_snd.play()


func queue_free_soon() -> void:
	set_physics_process(false)


func checkpoint_state() -> Variant:
	return done


func restore_checkpoint(was: Variant) -> void:
	done = was
	if done:
		_lure.visible = false
		_thing.visible = false
