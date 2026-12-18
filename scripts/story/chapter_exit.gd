extends Node
# Ends a level and leads on to the next one: once the WaveSpawner's boss has fallen
# `after_bosses` times and that wave is cleared, the screen goes black, `lines` are said,
# and `next_scene` loads. Leave `next_scene` empty to keep the old endless run.

const StoryUI := preload("res://scripts/story/story_ui.gd")

@export_file("*.tscn") var next_scene: String = ""
@export var after_bosses: int = 1
@export var lines: PackedStringArray = []
@export var spawner_path: NodePath = ^"../WaveSpawner"

var _bosses: int = 0
var _leaving: bool = false
var _spawner: Node


func _ready() -> void:
	if next_scene.is_empty():
		return
	_spawner = get_node_or_null(spawner_path)
	if _spawner == null:
		push_warning("ChapterExit: no WaveSpawner at %s" % spawner_path)
		return
	_spawner.boss_defeated.connect(_on_boss_defeated)
	_spawner.wave_cleared.connect(_on_wave_cleared)


func _on_boss_defeated(_wave: int) -> void:
	_bosses += 1


func _on_wave_cleared(_wave: int) -> void:
	if _bosses >= after_bosses and not _leaving:
		_leave()


func _leave() -> void:
	_leaving = true
	_spawner.set_process(false)             # no next wave
	await get_tree().create_timer(2.5).timeout
	var ui: Node = StoryUI.new()
	add_child(ui)
	ui.curtain(0.0, 0.0)
	await ui.curtain(1.0, 2.0).finished
	for line in lines:
		ui.say(line, 2.8)
	while ui.is_talking():
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	get_tree().change_scene_to_file(next_scene)
