extends Node3D

var shots: Array = []
var mode := "breach"
var tag_prefix := ""
var out_dir := "user://shots"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var quality := 1
	var upgrade := true
	for a in args:
		if a == "cellar": mode = "cellar"
		if a == "hooks": mode = "hooks"
		if a == "abattoir": mode = "abattoir"
		if a == "q0": quality = 0
		if a == "old": upgrade = false
		if a.begins_with("out="): out_dir = a.trim_prefix("out=")

	DirAccess.make_dir_recursive_absolute(out_dir)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5867469, 0.42250174, 0.25357845)
	env.fog_light_color = Color(0.80616933, 0.50848466, 0.28089193)
	env.fog_height_density = 0.4485
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "DirectionalLight3D"
	sun.light_color = Color(1, 0.33333334, 0.18039216)
	sun.light_energy = 1.891
	sun.light_indirect_energy = 13.8
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	var layer := CanvasLayer.new()
	layer.name = "CanvasLayer"
	layer.layer = 0
	add_child(layer)
	var r1 := ColorRect.new()
	r1.name = "ColorRect"
	layer.add_child(r1)
	var r2 := ColorRect.new()
	r2.name = "ColorRect2"
	r2.set_anchors_preset(Control.PRESET_FULL_RECT)
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scenes/player/crt.gdshader")
	for kv in {"resolution_x": 793, "resolution_y": 484, "color_bit_depth": 5, "dither_strength": 0.0, "jitter_amount": 0.002, "jitter_speed": 0.11, "jitter_frequency": 13.41,
		"chromatic_aberration_strength": 0.0, "vignette_strength": 0.88, "vignette_radius": 0.8, "saturation": 0.2, "red_keep": 1.2, "exposure": 1.4, "black_crush": 0.05, "gamma": 1.2,
		"shadow_tint": Color(0.8, 0.87, 1, 1), "shadow_tint_hell": Color(1, 0.65, 0.65, 1), "highlight_tint": Color(1, 0.97, 0.92, 1), "hell": 0.0, "grain_amount": 0.035,
		"sharpen": 1.2, "scratch_amount": 0.0015, "speck_amount": 0.0005}.keys():
		pass
	var params := {"resolution_x": 793, "resolution_y": 484, "color_bit_depth": 5, "dither_strength": 0.0, "jitter_amount": 0.002, "jitter_speed": 0.11, "jitter_frequency": 13.41,
		"chromatic_aberration_strength": 0.0, "vignette_strength": 0.88, "vignette_radius": 0.8, "saturation": 0.2, "red_keep": 1.2, "exposure": 1.4, "black_crush": 0.05, "gamma": 1.2,
		"shadow_tint": Color(0.8, 0.87, 1, 1), "shadow_tint_hell": Color(1, 0.65, 0.65, 1), "highlight_tint": Color(1, 0.97, 0.92, 1), "hell": 0.0, "grain_amount": 0.035,
		"sharpen": 1.2, "scratch_amount": 0.0015, "speck_amount": 0.0005}
	for k in params:
		sm.set_shader_parameter(k, params[k])
	r2.material = sm
	layer.add_child(r2)

	# ground under the player
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(2000, 2, 2000)
	gs.shape = gb
	ground.add_child(gs)
	add_child(ground)
	ground.position = Vector3(0, -1, 0)

	var player := CharacterBody3D.new()
	player.name = "Player"
	player.add_to_group("player")
	var ps := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	ps.shape = cap
	player.add_child(ps)
	add_child(player)
	player.position = Vector3(0, 1.5, 0)

	var spawner := Node.new()
	spawner.name = "WaveSpawner"
	spawner.set_script(load("res://tools/stub_spawner.gd"))
	add_child(spawner)
	var builder := Node.new()
	builder.name = "ArenaBuilder"
	builder.set_script(load("res://scripts/arena_builder.gd"))
	builder.set("size", 100.0)
	builder.set("cover_count", 12)
	builder.set("sound", false)
	builder.set("layout_dir", Vector2(0, 1))
	builder.set("hell_upgrade", upgrade)
	if mode == "abattoir":
		builder.set("abattoir_upgrade", upgrade)
	builder.set("hell_quality", quality)
	spawner.add_child(builder)

	await get_tree().create_timer(2.0).timeout
	_run(builder, spawner, quality, upgrade)

func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)

func _run(builder: Node, spawner: Node, quality: int, upgrade: bool) -> void:
	var arena: Node3D = builder.get("arena_root")
	var chambers: Array = builder.get("_chambers")
	var bc: Dictionary = chambers[chambers.size() - 1]
	var vp: float = float(bc.get("vp", bc["v1"]))
	var v0: float = float(bc["v0"])
	var v1: float = float(bc["v1"])
	print("breach v0=", v0, " vp=", vp, " v1=", v1, " w=", bc["w"])
	var cath = builder.get("_cathedral")
	if mode != "breach":
		var ci: int = {"cellar": 0, "hooks": 1, "abattoir": 2}[mode]
		builder.call("_apply_look", ci, true)
		builder.set("_stage", ci)
		var c0: Dictionary = chambers[ci]
		v0 = float(c0["v0"]); v1 = float(c0["v1"]); vp = v1
	else:
		builder.call("_apply_look", 3, true)
		if cath != null:
			cath.set_active(true)
	builder.call("_refresh_lights")
	# put the player out of the way
	var player: Node3D = get_tree().get_first_node_in_group("player")
	player.global_position = arena.to_global(Vector3(0, 60, v0 + 5))

	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	var tag := "q%d%s" % [quality, "" if upgrade else "_old"]

	var views := [
		["01_hero_low", Vector3(0, 1.0, v0 + 6), Vector3(0, 24, v1), 58.0, false],
		["02_establishing", Vector3(-17, 8.5, v0 + 8), Vector3(5, 20, v1), 52.0, false],
		["03_halo_up", Vector3(0, 0.7, vp - 24), Vector3(0, 50, v1 - 2), 68.0, false],
		["04_flare", Vector3(0, 1.3, v0 + 14), Vector3(0, 26, v1), 55.0, true],
		["05_arcade", Vector3(-17, 1.5, v0 + 14), Vector3(16, 11, v0 + 46), 48.0, false],
		["06_portal_tight", Vector3(0, 1.7, vp - 1), Vector3(0, 13, v1), 38.0, false],
		["07_chains", Vector3(7, 2.0, vp - 14), Vector3(-5, 27, v1 - 4), 45.0, false],
		["08_looking_back", Vector3(0, 1.7, vp - 8), Vector3(0, 30, v0 - 12), 66.0, false],
	]
	if mode == "abattoir":
		var am := (v0 + v1) * 0.5
		views = [
			["a1_entry", Vector3(0, 1.7, v0 + 3), Vector3(0, 2.4, v1), 64.0, false],
			["a2_platform", Vector3(-6, 1.7, am - 6), Vector3(7, 3.0, am + 5), 55.0, false],
			["a3_top", Vector3(7, 4.2, am + 4.5), Vector3(-4, 3.0, v1 - 6), 62.0, false],
			["a4_wall", Vector3(-9, 1.6, am), Vector3(-18, 2.6, am + 8), 60.0, false],
			["a5_nest", Vector3(0, 1.5, v1 - 14), Vector3(10, 1.3, v1 - 5), 55.0, false],
		]
		tag = "abattoir_" + tag
	if mode == "hooks":
		var hm := (v0 + v1) * 0.5
		views = [
			["h1_down_hall", Vector3(0, 1.7, v0 + 3), Vector3(0, 2.6, v1), 62.0, false],
			["h2_diag", Vector3(-9, 1.6, v0 + 14), Vector3(5, 2.6, v1 - 8), 55.0, false],
			["h3_colonnade", Vector3(-12.5, 1.5, hm - 8), Vector3(-5, 3.2, hm + 14), 58.0, false],
			["h4_wall", Vector3(-3, 1.6, hm), Vector3(-14, 2.2, hm + 4), 60.0, false],
			["h5_rails_up", Vector3(0, 1.4, hm - 6), Vector3(3, 5.0, hm + 10), 65.0, false],
		]
		tag = "hooks_" + tag
	if mode == "cellar":
		var m := (v0 + v1) * 0.5
		views = [
			["c1_down_hall", Vector3(0, 1.7, v0 + 3), Vector3(0, 2.0, v1), 62.0, false],
			["c2_diag", Vector3(-10, 1.6, v0 + 12), Vector3(7, 1.6, v1 - 6), 55.0, false],
			["c3_stairs", Vector3(5, 1.5, v0 + 11), Vector3(-5.5, 2.6, v0 + 4.5), 52.0, false],
			["c4_table", Vector3(1, 1.7, m - 4), Vector3(8.6, 1.0, m + 3), 50.0, false],
			["c5_wall_low", Vector3(-4, 0.9, m), Vector3(-12, 2.0, m + 10), 60.0, false],
		]
		tag = "cellar_" + tag
	for v in views:
		var from: Vector3 = arena.to_global(v[1])
		var to: Vector3 = arena.to_global(v[2])
		cam.fov = float(v[3])
		cam.global_position = from
		cam.look_at(to, Vector3.UP)
		if bool(v[4]) and cath != null:
			cath.call("_on_wave_cleared", 10)
			cath.set("_flare", 1.0)
		await get_tree().create_timer(0.6).timeout
		if bool(v[4]) and cath != null:
			cath.set("_flare", 1.0)
		await _shot("%s_%s" % [tag, v[0]])
	get_tree().quit()
