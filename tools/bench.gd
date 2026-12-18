extends Node
# Frame-time benchmark. Opens a level with its autoloads, stops the waves, optionally jumps to a
# Hell stage, warms up, then records frame times and prints one RESULT line.
#   godot --path . --gpu-index 0 --disable-vsync --resolution 1920x1080 res://tools/bench.tscn -- \
#     scene=res://scenes/player/test_level.tscn stage=3 warm=4 secs=10 [shot=/tmp/b.png] [set=key:value]
# set= changes a GameSettings value before the level loads (repeatable, comma separated).

const GameSettings := preload("res://scripts/game_settings.gd")

var _args := {"scene": "", "stage": "-1", "warm": "4", "secs": "10", "shot": "", "set": "", "tag": ""}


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
	var spawner: Node = scene.get_node_or_null("WaveSpawner")
	if spawner != null:
		spawner.set_process(false)
	var stage := int(_args["stage"])
	if stage >= 0 and spawner != null:
		await get_tree().create_timer(0.5).timeout
		_jump(spawner, stage)

	await get_tree().create_timer(float(_args["warm"])).timeout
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
	times.remove_at(0)
	var n := times.size()
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in times:
		total += t
	var avg := total / n
	var p99: float = sorted[mini(n - 1, int(n * 0.99))]
	print("RESULT %s stage=%s frames=%d avg_ms=%.2f fps=%.1f p99_ms=%.2f draws=%d prims=%dk vram=%dMB" % [
		_args["tag"] if _args["tag"] != "" else _args["scene"].get_file(), _args["stage"], n, avg, 1000.0 / avg, p99,
		int(draws / n), int(prims / n / 1000.0),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)])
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
