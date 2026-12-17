extends RefCounted
# The player's options: loaded once, saved to user:// on every change, applied to the running game.

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"sensitivity": 0.0012,
	"volume": 1.0,          # 0..1
	"fov": 90.0,
	"resolution": 0.5,      # 3D render scale; the CRT effect hides most of the difference
	"shake": 1.0,           # 0..1
	"fullscreen": true,
}

static var values: Dictionary = {}


static func load_all() -> void:
	if not values.is_empty():
		return
	values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in DEFAULTS:
		var v = cfg.get_value("settings", key, DEFAULTS[key])
		if typeof(v) == typeof(DEFAULTS[key]):     # ignore a damaged or hand-edited file
			values[key] = v


static func change(key: String, value: Variant, tree: SceneTree) -> void:
	values[key] = value
	apply(key, tree)


static func save() -> void:
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value("settings", key, values[key])
	if cfg.save(PATH) != OK:
		push_warning("GameSettings: could not save %s" % PATH)


static func apply_all(tree: SceneTree) -> void:
	for key in values:
		# Leave the window alone unless the player asked for something else.
		if key == "fullscreen" and values[key] == DEFAULTS[key]:
			continue
		apply(key, tree)


static func apply(key: String, tree: SceneTree) -> void:
	var v = values[key]
	var player = tree.get_first_node_in_group("player")
	match key:
		"volume":
			var master := AudioServer.get_bus_index("Master")
			AudioServer.set_bus_volume_db(master, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(master, v <= 0.0)
		"resolution":
			tree.root.scaling_3d_scale = clampf(v, 0.25, 1.0)
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_MAXIMIZED)
		"sensitivity":
			if player:
				player.MOUSE_SENSITIVITY = v
		"fov":
			if player:
				player.base_fov = v
		"shake":
			if player:
				player.shake_scale = v
