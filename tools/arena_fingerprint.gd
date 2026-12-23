extends Node
# Writes a fingerprint of the procedural Hell level: every node under the Arena with its class,
# transform, mesh bounds and shader hash, with processing frozen so animation does not leak in.
# Take one before and one after a refactor of the builder; identical files = identical level.
#   godot --headless --path . res://tools/arena_fingerprint.tscn -- /tmp/before.txt
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var scene: Node = load("res://scenes/player/test_level.tscn").instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	scene.process_mode = Node.PROCESS_MODE_DISABLED   # no animation: the same frame every run
	for i in 3:
		await get_tree().process_frame
	var b: Node = scene.get_node("WaveSpawner/ArenaBuilder")
	var lines: PackedStringArray = []
	for n in b.arena_root.find_children("*", "", true, false):
		var l := "%s %s" % [b.arena_root.get_path_to(n), n.get_class()]
		if n is Node3D:
			l += " " + str(n.global_transform).replace(" ", "")
		if n is MeshInstance3D and n.mesh:
			l += " aabb=" + str(n.mesh.get_aabb())
			var m = n.material_override if n.material_override else n.mesh.surface_get_material(0)
			if m is ShaderMaterial and m.shader:
				l += " sh=" + str(m.shader.code.hash()) + " p=" + str(_params(m).hash())
			elif m is BaseMaterial3D:
				l += " std=" + str(str([m.albedo_color, m.emission, m.roughness, m.metallic]).hash())
		if n is MultiMeshInstance3D and n.multimesh:
			l += " mm=%d" % n.multimesh.instance_count
		if n is Light3D:
			l += " e=%.3f r=%s" % [n.light_energy, str(n.get("omni_range"))]
		lines.append(l)
	var env: Environment = b._env
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		lines.append("sky=" + str(env.sky.sky_material.shader.code.hash()) + " p=" + _params(env.sky.sky_material))
	if env:
		var e := []
		for prop in ["background_mode", "ambient_light_source", "ambient_light_color", "ambient_light_energy", "fog_enabled",
				"fog_light_color", "fog_density", "fog_sky_affect", "fog_height", "fog_height_density", "ssr_enabled",
				"ssr_max_steps", "glow_enabled", "glow_hdr_threshold", "glow_intensity", "glow_strength", "glow_bloom", "glow_blend_mode"]:
			e.append("%s=%s" % [prop, env.get(prop)])
		lines.append("env " + ",".join(e))
	var sun := scene.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun:
		lines.append("sun %s %s e=%.3f sky=%d" % [sun.light_color, sun.rotation_degrees, sun.light_energy, sun.sky_mode])
	var crt := scene.get_node_or_null("CanvasLayer/ColorRect2") as ColorRect
	if crt and crt.material is ShaderMaterial:
		lines.append("grade " + _params(crt.material))
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("DUMPED ", lines.size())
	get_tree().quit()


# Every uniform's value (a texture by its path), so a change in what a material is given shows up.
static func _params(m: ShaderMaterial) -> String:
	var out := []
	for u in m.shader.get_shader_uniform_list():
		var v = m.get_shader_parameter(u["name"])
		out.append("%s=%s" % [u["name"], v.resource_path if v is Resource else str(v)])
	return ",".join(out)
