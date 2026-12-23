extends Node
# Frame-time benchmark. Opens a level with its autoloads, stops the waves, optionally jumps to a
# Hell stage, warms up, then records frame times and prints one RESULT line.
#   godot --path . --gpu-index 0 --disable-vsync --resolution 1920x1080 res://tools/bench.tscn -- \
#     scene=res://scenes/player/test_level.tscn stage=3 warm=4 secs=10 [shot=/tmp/b.png] [set=key:value]
# set= changes a GameSettings value before the level loads (repeatable, comma separated).

const GameSettings := preload("res://scripts/game_settings.gd")

var _args := {"scene": "", "stage": "-1", "warm": "4", "secs": "10", "shot": "", "set": "", "tag": "", "exp": ""}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 0
	GameSettings.load_all()
	GameSettings.values["fullscreen"] = false
	for pair in _args["set"].split(",", false):
		var kv: PackedStringArray = pair.split(":")
		var v: Variant = str_to_var(kv[1])
		GameSettings.values[kv[0]] = v
	var scene: Node = load(_args["scene"]).instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	await get_tree().process_frame
	await get_tree().process_frame
	_freeze_input(scene)
	var spawner: Node = scene.get_node_or_null("WaveSpawner")
	if spawner != null:
		spawner.set_process(false)
	var stage := int(_args["stage"])
	if stage >= 0 and spawner != null:
		await get_tree().create_timer(0.5).timeout
		_jump(spawner, stage)

	if _args["exp"] != "":
		await get_tree().create_timer(1.0).timeout
		for e in _args["exp"].split(",", false):
			_experiment(scene, e)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await get_tree().create_timer(float(_args["warm"])).timeout
	_freeze_input(scene)
	var gpu := 0.0
	var cpu := 0.0
	var times: PackedFloat32Array = []
	var draws := 0.0
	var prims := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var limit := int(float(_args["secs"]) * 1000000.0)
	while Time.get_ticks_usec() - t0 < limit:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	times.remove_at(0)
	var n := times.size()
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in times:
		total += t
	var avg := total / n
	var p99: float = sorted[mini(n - 1, int(n * 0.99))]
	print("RESULT %s stage=%s frames=%d avg_ms=%.2f fps=%.1f p99_ms=%.2f gpu_ms=%.2f cpu_ms=%.2f draws=%d prims=%dk vram=%dMB" % [
		_args["tag"] if _args["tag"] != "" else _args["scene"].get_file(), _args["stage"], n, avg, 1000.0 / avg, p99, gpu / n, cpu / n,
		int(draws / n), int(prims / n / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
	var lights := {"omni": 0, "spot": 0, "dir": 0, "shadowed": 0}
	for light: Light3D in scene.find_children("*", "Light3D", true, false):
		if light.is_visible_in_tree():
			var kind := "omni" if light is OmniLight3D else ("spot" if light is SpotLight3D else "dir")
			lights[kind] += 1
			if light.shadow_enabled:
				lights["shadowed"] += 1
	print("LIGHTS ", lights)
	if _args["shot"] != "":
		get_viewport().get_texture().get_image().save_png(_args["shot"])
	get_tree().quit()


# Hell only: enter hall `k` and stand in the middle of it, looking down the hall.
func _jump(spawner: Node, k: int) -> void:
	var builder: Node = spawner.get_node_or_null("ArenaBuilder")
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if builder == null or player == null:
		push_warning("bench: no ArenaBuilder or player to jump with")
		return
	var chambers: Array = builder.get("_chambers")
	k = clampi(k, 0, chambers.size() - 1)
	if k > 0:
		builder.call("_enter_stage", k)
	var c: Dictionary = chambers[k]
	var root: Node3D = builder.get("arena_root")
	var at := root.to_global(Vector3(0.0, 1.2, lerpf(float(c["v0"]), float(c["v1"]), 0.3)))
	player.global_position = at
	player.look_at(at + root.global_basis.z, Vector3.UP)
	player.rotation.x = 0.0
	player.rotation.z = 0.0


# Switches one suspect off, to see what it costs. Not used by the game.
func _experiment(scene: Node, e: String) -> void:
	var all := scene.find_children("*", "", true, false)
	if e.begins_with("crt:"):       # crt:name=value sets a screen shader parameter (repeatable)
		var kv := e.substr(4).split("=")
		for n in all:
			if n is CanvasItem and n.material is ShaderMaterial and str(n.material.shader.resource_path).ends_with("crt.gdshader"):
				n.material.set_shader_parameter(kv[0], str_to_var(kv[1]))
		return
	match e:
		"half2d":      # the 2D layer (screen shader, HUD) at half size; the 3D keeps its pixel count
			var root := get_tree().root
			var s3 := root.scaling_3d_scale
			root.content_scale_size = Vector2i(960, 540)
			root.scaling_3d_scale = minf(s3 * 2.0, 1.0)
		"nocrt":
			for n in all:
				if n is ColorRect and n.material is ShaderMaterial:
					n.visible = false
		"noshadow":
			for n in all:
				if n is Light3D:
					n.shadow_enabled = false
		"noomni":
			for n in all:
				if n is OmniLight3D or n is SpotLight3D:
					n.visible = false
		"nosun":
			for n in all:
				if n is DirectionalLight3D:
					n.visible = false
		"noparticles":
			for n in all:
				if n is CPUParticles3D or n is GPUParticles3D:
					n.visible = false
		"nofog", "nosky", "noglow", "nossr", "noenv":
			var we: WorldEnvironment = scene.find_children("*", "WorldEnvironment", true, false)[0]
			var env := we.environment
			if e == "nofog": env.fog_enabled = false
			if e == "nosky": env.background_mode = Environment.BG_COLOR
			if e == "noglow": env.glow_enabled = false
			if e == "nossr": env.ssr_enabled = false
			if e == "noenv": we.environment = null
		"nograin":
			var g := scene.get_node_or_null("CanvasLayer/ColorRect")
			if g != null:
				g.visible = false
		"nohud":
			for n in all:
				if n is CanvasLayer:
					n.visible = false
		"nomesh":
			for n in all:
				if n is GeometryInstance3D and not n is Light3D:
					n.visible = false
		_:
			if e.begins_with("scale:"):
				get_viewport().scaling_3d_scale = float(e.split(":")[1])
			else:
				push_warning("bench: unknown experiment " + e)


# The window would otherwise take real mouse and keyboard input: same view every run.
func _freeze_input(scene: Node) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	for n in scene.find_children("*", "", true, false):
		n.set_process_input(false)
		n.set_process_unhandled_input(false)
		n.set_process_unhandled_key_input(false)
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if player != null:
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation.x = 0.0
		var cam: Node3D = player.get_node_or_null("Head/Camera3D")
		if cam != null:
			cam.rotation.x = 0.0
