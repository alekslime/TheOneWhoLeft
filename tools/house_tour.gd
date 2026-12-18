extends Node
# Pictures of the House after somebody has been in it.
#   godot --path . res://tools/house_tour.tscn -- out=/some/dir

const VIEWS := {           # [camera, looking at, the red light]
	"hall": [Vector3(0.45, 1.6, -6.3), Vector3(-0.35, 1.35, -2.5), 0.0],
	"wanted": [Vector3(-0.3, 1.55, -4.0), Vector3(-1.27, 1.5, -4.15), 0.0],
	"map": [Vector3(3.2, 1.6, -3.5), Vector3(3.05, 1.45, -4.68), 0.0],
	"marks": [Vector3(2.5, 1.3, -2.6), Vector3(1.55, 0.95, -2.68), 0.0],
	"coat": [Vector3(-0.5, 1.5, -1.6), Vector3(1.2, 1.1, -0.8), 0.0],
	"table": [Vector3(-2.3, 1.7, -1.3), Vector3(-3.9, 0.8, -3.4), 0.0],
	"bed": [Vector3(0.9, 1.75, -8.3), Vector3(-0.1, 0.8, -11.0), 0.0],
	"eyes": [Vector3(1.7, 1.6, -8.3), Vector3(-1.2, 1.15, -11.6), 1.0],
}


func _ready() -> void:
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var house: Node3D = load("res://scenes/levels/house.tscn").instantiate()
	add_child(house)
	house.set_process(false)
	house._player.set_physics_process(false)
	for hud in get_tree().get_nodes_in_group("hud"):
		hud.hide()
	await get_tree().create_timer(1.0).timeout
	house._ui.hide()
	var rooms: Node3D = house._rooms
	rooms.bedroom_door.rotation.y = deg_to_rad(96.0)
	rooms.set_candles("bed_spill", 1.0, 0.1)
	house._field.set_wither(1.0)
	var cam := Camera3D.new()
	cam.fov = 75
	add_child(cam)
	cam.make_current()
	for id in VIEWS:
		var v: Array = VIEWS[id]
		rooms.day = 0.1
		rooms.door_light = 0.0
		rooms.red = v[2]
		rooms._wall_eyes.set_shader_parameter("open", v[2])
		house._set_grade(0.35)
		cam.look_at_from_position(v[0], v[1])
		for k in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, id])
	get_tree().quit()
