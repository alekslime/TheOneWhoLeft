class_name StoryLevel
extends Node3D
# The root of a story level. Everything in it is placed in the editor; this only runs the parts they
# share: the curtain and spoken lines, looking at GazePoints, the hall's ambience, and a
# navigation mesh baked from the level's own walls when it loads.
#
# CHECKPOINTS. save_checkpoint() writes down where the player is and asks every node that has
# checkpoint_state() what it wants remembered. Dying reloads the scene as always; the level then
# finds the checkpoint and gives each node its own answer back through restore_checkpoint().

const StoryUI := preload("res://scripts/story/story_ui.gd")
const Gaze := preload("res://scripts/story/gaze.gd")
const TheOne := preload("res://scripts/story/the_one.gd")
const ArenaAudio := preload("res://scripts/arena_audio.gd")
const Pace := preload("res://scripts/story/pace.gd")
const StoryHud := preload("res://scripts/story/story_hud.gd")
const StorySave := preload("res://scripts/story/story_save.gd")

@export var title := ""
@export var opening: PackedStringArray = []
## Which hall's sounds: 0 cellar, 1 hooks, 2 abattoir, 3 breach, -1 corridor, -2 silence.
@export var ambience := 0
## No weapons, walking pace: for places with nothing to fight.
@export var calm := false
@export var bake_navigation := true
## Exploring is a walk with the gun down and the light low; a fight brings back speed and red light
## (story/pace.gd). Off: full speed everywhere, as before.
@export var dread := true
## No light but the lamps, and the afterimage shows the room itself (space/dark_sight.gd). It lasts for
## as long as you dared to keep your eyes shut.
@export var black := false

# Outlives the scene. Empty = begin at the beginning.
static var checkpoint := {}

var ui: Node
var gaze: Node
var audio: Node
var player: CharacterBody3D
var leaving := false


static func of(n: Node) -> StoryLevel:
	while n and not n is StoryLevel:
		n = n.get_parent()
	return n as StoryLevel


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	player.add_child(TheOne.new())
	ui = StoryUI.new()
	add_child(ui)
	var hud := StoryHud.new()
	hud.name = "StoryHud"
	add_child(hud)
	gaze = Gaze.new()
	gaze.ui = ui
	gaze.camera = player.get_node("Head/Camera3D")
	add_child(gaze)
	for p: GazePoint in find_children("*", "GazePoint", true, false):
		var id := String(get_path_to(p))
		gaze.add(id, p.global_position, p.size, p.reach, p.hold, p.urgent)
		gaze.enable(id, p.active)
	gaze.seen.connect(_on_seen)
	if black:
		player.camera.add_child(DarkSight.new())
		player.blink.measured = true
		player.blink.rest = 2.6
	else:
		_add_dust()
	if dread:
		var pace := Pace.new()
		pace.name = "Pace"
		add_child(pace)
		pace.setup(self, player)
	if ambience > -2:
		audio = ArenaAudio.new()
		add_child(audio)
		audio.setup(self)
		audio.set_state(ambience)
	if calm:
		player.set_calm(true)
	if bake_navigation:
		_bake.call_deferred()
	if has_checkpoint():
		_restore()
		ui.curtain(0.0, 0.9)
	else:
		_record()
		_open()


func say(lines: PackedStringArray, god := false) -> void:
	for l in lines:
		ui.say(l, 2.2 if god else 1.4 + l.length() * 0.035, god)


# Let the player look at a GazePoint that was off.
func wake(p: GazePoint) -> void:
	gaze.enable(String(get_path_to(p)), true)


func leave(scene: String, lines: PackedStringArray = []) -> void:
	if leaving or player.is_dead:
		return
	leaving = true
	checkpoint = {}
	player.set_calm(true)
	ui.hush()
	ui.curtain(0.0, 0.0)
	await ui.curtain(1.0, 1.6).finished
	say(lines)
	while ui.is_talking():
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	if scene != "":
		get_tree().change_scene_to_file(scene)


func has_checkpoint() -> bool:
	return checkpoint.get("scene", "") == scene_file_path and scene_file_path != ""


func save_checkpoint() -> void:
	if leaving or player.is_dead or calm:
		return
	# Never in mid-air or halfway through turning over: wait until they stand on something.
	var waited := 0
	while not player.is_on_floor() or player.grav_frame.y.angle_to(player.gravity_up()) > 0.05:
		await get_tree().physics_frame
		waited += 1
		if waited > 600 or leaving or player.is_dead or not is_inside_tree():
			return
	var nodes := {}
	for n in find_children("*", "", true, false):
		if n.has_method("checkpoint_state"):
			nodes[get_path_to(n)] = n.checkpoint_state()
	var looks := {}
	for p: GazePoint in find_children("*", "GazePoint", true, false):
		var id := String(get_path_to(p))
		looks[id] = gaze.is_on(id)
	checkpoint = {
		"scene": scene_file_path,
		"nodes": nodes,
		"looks": looks,
		"at": player.global_transform,
		"grav_frame": player.grav_frame,
		"default_up": player.default_up,
		"pitch": player.pitch,
		"weapon": player.weapon_manager.current_index,
	}
	_record()
	ui.note("CHECKPOINT")


# On disk, for CONTINUE after the game is closed: this level, and its checkpoint if it has one.
# Only for the level being played, not one a test or a tour has loaded.
func _record() -> void:
	if get_tree().current_scene == self:
		StorySave.write(scene_file_path, checkpoint if has_checkpoint() else {})


# Health and ammunition are not kept: you come back with all of both.
func _restore() -> void:
	for path: NodePath in checkpoint["nodes"]:
		var n := get_node_or_null(path)
		if n:
			n.restore_checkpoint(checkpoint["nodes"][path])
	for id in checkpoint["looks"]:
		if has_node(id):
			gaze.enable(id, checkpoint["looks"][id])
	player.global_transform = checkpoint["at"]
	player.grav_frame = checkpoint["grav_frame"]
	player.default_up = checkpoint["default_up"]
	player.pitch = checkpoint["pitch"]
	player.head.rotation.x = player.pitch
	player.weapon_manager._equip(checkpoint["weapon"])
	player.reset_physics_interpolation()
	_enter_zones_now()


# The gravity zones the player was put back into. An Area only notices a body a frame later, and
# by then someone saved standing on a wall would already have begun to turn back and fall off it.
func _enter_zones_now() -> void:
	var shape: CollisionShape3D = player.get("body_shape")
	if shape == null or shape.shape == null:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = shape.global_transform
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var zones: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 32):
		if hit["collider"] is GravityZone and hit["collider"].monitoring:
			zones.append(hit["collider"])
	# The one that matches the way up that was saved goes last, so it wins.
	var up: Vector3 = player.grav_frame.y
	zones.sort_custom(func(a, b): return a.up_at(player.global_position).dot(up) < b.up_at(player.global_position).dot(up))
	for z in zones:
		player.enter_gravity_zone(z)


func _open() -> void:
	if title != "":
		ui.say(title, 1.6, true)
	say(opening)
	await get_tree().create_timer(1.2).timeout
	if not leaving:
		ui.curtain(0.0, 2.2)


# Dust in the air, the colour of the level's light.
func _add_dust() -> void:
	var dust := DustMotes.new()
	for we: WorldEnvironment in find_children("*", "WorldEnvironment", true, false):
		if we.environment:
			var c := we.environment.ambient_light_color.lerp(Color.WHITE, 0.35)
			dust.tint = Color(c.r, c.g, c.b) * 0.9
	add_child(dust)


func _on_seen(id: String) -> void:
	var p: GazePoint = get_node(id)
	say(p.lines, p.god)
	p.seen.emit()


func _bake() -> void:
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"story_geometry"
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	region.navigation_mesh = mesh
	add_to_group(&"story_geometry")
	add_child(region)
	region.bake_navigation_mesh()
