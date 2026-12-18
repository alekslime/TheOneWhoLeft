class_name Encounter
extends Node3D
# A placed fight. Put Marker3D children where the enemies should appear, list who they are, and
# give it the Area3D that starts it (or call start()). Doors in `lock` shut while it lasts.
# Chain fights by connecting one's `cleared` to the next one's start().

signal started
signal cleared

const Waves := preload("res://scripts/wave_spawner.gd")
const Variants := preload("res://scripts/enemy_variants.gd")
const PICKUP := preload("res://pickupable/HealthPickup.tscn")

## Who appears, one per marker in order (going round again if there are more enemies than
## markers): believer, fast, ranged, bound, frenzied, bloated, choirmaster, warden.
@export var enemies: PackedStringArray = ["believer"]
@export var trigger: Area3D
## Optional: this one waits until that fight is won.
@export var after: Encounter
@export var lock: Array[KitDoor] = []
## Doors that start shut and open for good once the fight is won.
@export var reward: Array[KitDoor] = []
@export var delay := 0.35                    # seconds between arrivals
@export var first_delay := 0.5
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
		_spawn(enemies[i], at)
		_left -= 1
		await get_tree().create_timer(delay, false).timeout


static func entry(id: String) -> Dictionary:
	for t in Waves.ENEMY_TYPES + [Waves.BOSS]:
		if t["name"] == id:
			return t
	return {}


func _spawn(id: String, at: Node3D) -> void:
	var t := entry(id)
	if t.is_empty():
		push_warning("Encounter %s: no enemy called '%s'" % [name, id])
		return
	var e: Node3D = (load(t["path"]) as PackedScene).instantiate()
	for far in ["chase_range", "activation_range"]:
		if far in e:
			e.set(far, 9999.0)
	get_parent().add_child(e)
	e.global_position = at.global_position + Vector3.UP
	if t.has("variant"):
		Variants.apply(e, t["variant"])
	e.set_meta("home", e.global_position)
	alive.append(e)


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
	if was[1]:
		start.call_deferred()
