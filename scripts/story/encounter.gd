class_name Encounter
extends Node3D
# A placed fight. Put Marker3D children where the enemies should appear, list who they are, and
# give it the Area3D that starts it (or call start()). Doors in `lock` shut while it lasts.
# Chain fights by connecting one's `cleared` to the next one's start().
#
# Each arrival is announced: a tear of ash and sparks opens at the marker (and a wet sound), and the
# enemy steps out of it `warn` seconds later, so the player sees where a fight comes from. Anything
# placed under a marker (a carcass on a hook, say) is hidden the moment its enemy arrives.

signal started
signal cleared

const Waves := preload("res://scripts/wave_spawner.gd")
const Variants := preload("res://scripts/enemy_variants.gd")
const PICKUP := preload("res://pickupable/HealthPickup.tscn")
const Twin := preload("res://scripts/story/twin.gd")
const DustMotes := preload("res://scripts/kit/dust_motes.gd")
const ARRIVE_SOUND := "res://assets/sounds/arena/wet.ogg"

## Who appears, one per marker in order (going round again if there are more enemies than
## markers): believer, fast, ranged, bound, frenzied, bloated, choirmaster, warden; and
## unseen_believer, unseen_fast, unseen_ranged, unseen_bound (never been seen); stitched_ the same
## (hurt only in the afterimage); twins (five of one man, and only one of them is there).
@export var enemies: PackedStringArray = ["believer"]
@export var trigger: Area3D
## Optional: this one waits until that fight is won.
@export var after: Encounter
@export var lock: Array[KitDoor] = []
## Doors that start shut and open for good once the fight is won.
@export var reward: Array[KitDoor] = []
@export var delay := 0.35                    # seconds between arrivals
@export var first_delay := 0.5
## Seconds between the tear opening and the enemy stepping out. 0: they simply appear.
@export var warn := 0.8
## Winning it is a checkpoint. Off for the waves inside a boss fight.
@export var checkpoint := true
## Said when it begins.
@export var lines: PackedStringArray = []
@export_enum("none:-1", "small:0", "medium:1", "large:2") var health_drop := 1

var running := false
var done := false
var alive: Array[Node3D] = []

var _left := 0                               # still to arrive
var _last_at := Vector3.ZERO


func _ready() -> void:
	add_to_group("encounters")               # the music asks (music_manager.gd)
	set_physics_process(false)
	if trigger:
		trigger.body_entered.connect(func(body): if body.is_in_group("player"): start())


func start() -> void:
	if running or done or (after and not after.done):
		return
	running = true
	_left = enemies.size()
	started.emit()
	var level := StoryLevel.of(self)
	if level and not lines.is_empty():
		level.say(lines)
	for d in lock:
		d.close()
	set_physics_process(true)
	await get_tree().create_timer(first_delay, false).timeout
	var markers := find_children("*", "Marker3D", false)
	for i in enemies.size():
		if not is_inside_tree():
			return
		var at: Node3D = markers[i % markers.size()] if not markers.is_empty() else self
		_arrive(enemies[i], at)
		await get_tree().create_timer(delay, false).timeout


func _arrive(id: String, at: Node3D) -> void:
	if warn > 0.0:
		_tear(at)
		await get_tree().create_timer(warn, false).timeout
		if not is_inside_tree():
			return
	_spawn(id, at)
	for c in at.get_children():
		if c is Node3D:
			c.visible = false
	_left -= 1


# Where the next one comes from: dark ash rising, a few sparks. Frees itself.
func _tear(at: Node3D) -> void:
	var fx := Node3D.new()
	get_parent().add_child(fx)
	fx.global_transform = Transform3D(at.global_basis.orthonormalized(), at.global_position)
	fx.add_child(_puff(28, 0.7, Color(0.03, 0.01, 0.01, 0.85), Vector2(0.8, 2.2), false))
	fx.add_child(_puff(18, 0.07, Color(1.0, 0.35, 0.12), Vector2(2.0, 4.5), true))
	var snd := AudioStreamPlayer3D.new()
	snd.stream = load(ARRIVE_SOUND)
	snd.unit_size = 6.0
	snd.volume_db = -4.0
	snd.pitch_scale = randf_range(0.8, 1.05)
	if AudioServer.get_bus_index("ArenaSFX") >= 0:
		snd.bus = "ArenaSFX"
	fx.add_child(snd)
	snd.play()
	get_tree().create_timer(warn + 2.0, false).timeout.connect(fx.queue_free)


func _puff(n: int, size: float, c: Color, speed: Vector2, glow: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = warn + 0.6
	p.one_shot = true
	p.explosiveness = 0.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.position = Vector3.UP * 0.2
	p.direction = Vector3.UP
	p.spread = 25.0 if glow else 15.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.albedo_texture = DustMotes._dot()
	quad.material = m
	p.mesh = quad
	p.emitting = true
	return p


static func entry(id: String) -> Dictionary:
	for t in Waves.ENEMY_TYPES + [Waves.BOSS]:
		if t["name"] == id:
			return t
	if id == "twins":
		return entry("believer")
	for kind in ["unseen", "stitched"]:       # any of the plain ones, made so (enemy_variants.gd)
		if not id.begins_with(kind + "_"):
			continue
		var t := entry(id.trim_prefix(kind + "_"))
		if not t.is_empty() and not t.has("variant"):
			t = t.duplicate()
			t["variant"] = kind
			return t
	return {}


func _spawn(id: String, at: Node3D) -> void:
	if id == "twins":
		_spawn_twins(at)
		return
	_spawn_one(id, at.global_position)


func _spawn_twins(at: Node3D) -> void:
	var pack: Array = []
	var real := randi() % Twin.COUNT
	for i in Twin.COUNT:
		var out := Vector3(cos(i * TAU / Twin.COUNT), 0, sin(i * TAU / Twin.COUNT)) * 1.3
		var t := Twin.new()
		t.pack = pack
		t.real = i == real
		pack.append(t)
		_spawn_one("believer", at.global_position + out).add_child(t)


func _spawn_one(id: String, at: Vector3) -> Node3D:
	var t := entry(id)
	if t.is_empty():
		push_warning("Encounter %s: no enemy called '%s'" % [name, id])
		return null
	var e: Node3D = (load(t["path"]) as PackedScene).instantiate()
	for far in ["chase_range", "activation_range"]:
		if far in e:
			e.set(far, 9999.0)
	get_parent().add_child(e)
	e.global_position = at + Vector3.UP
	if t.has("variant"):
		Variants.apply(e, t["variant"])
	e.set_meta("home", e.global_position)
	alive.append(e)
	return e


func _physics_process(_delta: float) -> void:
	var still: Array[Node3D] = []
	for e in alive:
		if not is_instance_valid(e):
			continue
		_last_at = e.global_position
		if e.get("is_dead"):
			continue
		if e.global_position.y < global_position.y - 12.0:      # fell out of the world: start over
			e.global_position = e.get_meta("home")
			if e is CharacterBody3D:
				e.velocity = Vector3.ZERO
		still.append(e)
	alive = still
	if _left <= 0 and alive.is_empty():
		_finish()


func _finish() -> void:
	running = false
	done = true
	set_physics_process(false)
	for d in lock + reward:
		d.open()
	if health_drop >= 0 and _last_at != Vector3.ZERO:
		var p = PICKUP.instantiate()
		p.setup(health_drop, _last_at)
		get_parent().add_child(p)
	cleared.emit()
	var level := StoryLevel.of(self)
	if level and checkpoint:
		level.save_checkpoint.call_deferred()      # after whatever `cleared` has started


# For checkpoints (story_level.gd). A fight that was going on begins again.
func checkpoint_state() -> Variant:
	return [done, running]


func restore_checkpoint(was: Variant) -> void:
	done = was[0]
	if done:                                  # what they came out of stays gone
		for m in find_children("*", "Marker3D", false):
			for c in m.get_children():
				if c is Node3D:
					c.visible = false
	if was[1]:
		start.call_deferred()
