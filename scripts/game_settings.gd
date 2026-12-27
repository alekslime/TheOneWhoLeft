extends RefCounted
# The player's options: loaded once, saved to user:// on every change, applied to the running game.

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"sensitivity": 0.0012,
	"volume": 1.0,          # 0..1
	"music": 0.8,           # 0..1, on top of the volume
	"difficulty": 1.0,      # 0 merciful, 1 as it was meant, 2 watched (DAMAGE_TAKEN)
	"fov": 90.0,
	"resolution": 0.5,      # 3D render scale; the CRT effect hides most of the difference
	"shake": 1.0,           # 0..1
	"fullscreen": true,
	"low_graphics": false,  # cheaper look for integrated GPUs (see _apply_low_graphics)
}

const DAMAGE_TAKEN := [0.55, 1.0, 1.6]
const DIFFICULTY := ["MERCY", "HELL", "NO MERCY"]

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
		"music":
			var music := AudioServer.get_bus_index("Music")
			if music >= 0:
				AudioServer.set_bus_volume_db(music, linear_to_db(maxf(v, 0.0001)) - 3.0)
				AudioServer.set_bus_mute(music, v <= 0.0)
		"difficulty":
			GameManager.damage_taken = DAMAGE_TAKEN[clampi(roundi(v), 0, 2)]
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
		"low_graphics":
			_apply_low_graphics(tree, v)


# LOW GRAPHICS, for integrated GPUs. Each change remembers the original value, so switching
# back restores the level exactly. Measured on an Intel HD 530 (see tools/bench.gd).
#  - omni/spot lights fade out beyond ~25 m instead of all lighting every pixel
#  - the screen shader skips its sharpen pass (four extra full-screen reads)
#  - the Breach's bloom stays off
#  - particle systems emit half as much
#  - the endless Breach is built lean (arena_builder.gd reads this when it builds)
# Where the rest of the time goes: docs/design/performance.md.
const LOW_LIGHT_FADE_BEGIN := 22.0
const LOW_LIGHT_FADE_LENGTH := 6.0


static func _apply_low_graphics(tree: SceneTree, low: bool) -> void:
	var level: Node = tree.current_scene
	if level == null:
		return
	for node in tree.get_nodes_in_group("atmosphere"):     # light shafts (kit lamps)
		node.visible = not low
	for node in level.find_children("*", "", true, false):
		if node is OmniLight3D or node is SpotLight3D:
			_swap(node, "distance_fade_enabled", true, low)
			_swap(node, "distance_fade_begin", LOW_LIGHT_FADE_BEGIN, low)
			_swap(node, "distance_fade_length", LOW_LIGHT_FADE_LENGTH, low)
		elif node is CPUParticles3D or node is GPUParticles3D:
			_swap(node, "amount_ratio", 0.5, low)
		elif node is CanvasItem and node.material is ShaderMaterial \
				and (node.material as ShaderMaterial).shader != null \
				and (node.material as ShaderMaterial).shader.resource_path.ends_with("crt.gdshader"):
			var mat := node.material as ShaderMaterial
			var key := "_low_sharpen"
			if low and not mat.has_meta(key):
				mat.set_meta(key, mat.get_shader_parameter("sharpen"))
				mat.set_shader_parameter("sharpen", 0.0)
			elif not low and mat.has_meta(key):
				mat.set_shader_parameter("sharpen", mat.get_meta(key))
				mat.remove_meta(key)
		elif node.get("hell_glow") != null and node.has_method("_apply_look"):
			_swap(node, "hell_glow", false, low)
			var env: Environment = node.get("_env")
			if env != null:      # the same rule as the builder's _apply_look
				env.glow_enabled = node.get("hell_glow") and node.get("_cathedral") != null and float(node.get("_hell")) >= 0.99


# Sets `prop` to `value` while `on`, and puts the original back when not.
static func _swap(node: Object, prop: String, value: Variant, on: bool) -> void:
	var key := "_low_" + prop
	if on and not node.has_meta(key):
		node.set_meta(key, node.get(prop))
		node.set(prop, value)
	elif not on and node.has_meta(key):
		node.set(prop, node.get_meta(key))
		node.remove_meta(key)
