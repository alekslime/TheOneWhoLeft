class_name StoryLevel
extends Node3D
# The root of a story level. Everything in it is placed in the editor; this only runs the parts they
# share: the curtain and spoken lines, looking at GazePoints, the hall's ambience, and a
# navigation mesh baked from the level's own walls when it loads.

const StoryUI := preload("res://scripts/story/story_ui.gd")
const Gaze := preload("res://scripts/story/gaze.gd")
const TheOne := preload("res://scripts/story/the_one.gd")
const ArenaAudio := preload("res://scripts/arena_audio.gd")

@export var title := ""
@export var opening: PackedStringArray = []
## Which hall's sounds: 0 cellar, 1 hooks, 2 abattoir, 3 breach, -1 corridor, -2 silence.
@export var ambience := 0
## No weapons, walking pace: for places with nothing to fight.
@export var calm := false
@export var bake_navigation := true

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
	gaze = Gaze.new()
	gaze.ui = ui
	gaze.camera = player.get_node("Head/Camera3D")
	add_child(gaze)
	for p: GazePoint in find_children("*", "GazePoint", true, false):
		var id := String(get_path_to(p))
		gaze.add(id, p.global_position, p.size, p.reach, p.hold, p.urgent)
		gaze.enable(id, p.active)
	gaze.seen.connect(_on_seen)
	if ambience > -2:
		audio = ArenaAudio.new()
		add_child(audio)
		audio.setup(self)
		audio.set_state(ambience)
	if calm:
		player.set_calm(true)
	if bake_navigation:
		_bake.call_deferred()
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


func _open() -> void:
	if title != "":
		ui.say(title, 1.6, true)
	say(opening)
	await get_tree().create_timer(1.2).timeout
	if not leaving:
		ui.curtain(0.0, 2.2)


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
