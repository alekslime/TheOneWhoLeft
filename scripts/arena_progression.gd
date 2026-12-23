extends RefCounted
# The Hell arena as a run: which hall you are in, the door that opens when its last wave is
# cleared, the way back sealed behind you, and the hall's look, lights, sound and title. Made by
# scripts/arena_builder.gd, whose halls, doors and spawner it works through `b`.

var b: Node                      # the ArenaBuilder
var stage: int = 0               # the hall the fight is in
var gate_open: bool = false      # its exit door is open and the next hall's waves are held
var audio: Node                  # scripts/arena_audio.gd, null when sound is off


func _init(builder: Node) -> void:
	b = builder


func start() -> void:
	if b._spawner.has_signal("wave_cleared"):
		b._spawner.wave_cleared.connect(_on_wave_cleared)
	var c: Dictionary = b._chambers[0]
	b._spawner.set("arena_rect", c["rect"])
	b._spawner.set("full_clear_wave", int(c["st"]["last_wave"]))
	if b.sound:
		audio = preload("res://scripts/arena_audio.gd").new()
		audio.name = "ArenaAudio"
		b.add_child(audio)
		audio.setup(b.arena_root)
		audio.set_state(0)
	b._refresh_lights()
	announce(String(c["st"]["name"]), String(c["st"].get("sub", "")))


# The last wave of a hall was cleared: open the way on and hold the next wave until you get there.
func _on_wave_cleared(wave: int) -> void:
	if stage >= b._chambers.size() - 1 or gate_open:
		return
	if wave < int(b._chambers[stage]["st"]["last_wave"]):
		return
	gate_open = true
	if b._cathedral != null and stage + 1 == b._chambers.size() - 1:
		b._cathedral.set_active(true)      # the Breach shows up through the open door
	b._spawner.set("hold_waves", true)
	b._spawner.set("hold_message", "THE WAY FORWARD IS OPEN")
	b._set_door(b._chambers[stage]["exit_door"], true)
	if audio != null:
		audio.door_open(b._chambers[stage]["exit_door"])
	b._refresh_lights()
	announce("THE DOOR OPENS")


# You walked into the next hall: seal the way back, start its waves.
func enter_stage(k: int) -> void:
	stage = k
	gate_open = false
	if b._cathedral != null:
		b._cathedral.set_active(k >= b._chambers.size() - 1)
	if b._hooks != null and k >= 2:
		b._hooks.visible = false          # left behind: stop drawing it
		b._hooks.set_process(false)
	if b._cellar != null and k >= 1:
		b._cellar.visible = false         # the way back is sealed: stop drawing the cellar
		b._cellar.set_process(false)
	var c: Dictionary = b._chambers[k]
	b._set_door(c["entry_door"], false)
	if audio != null:
		audio.door_seal(c["entry_door"])
	b._spawner.set("arena_rect", c["rect"])
	b._spawner.set("hold_waves", false)
	b._spawner.set("hold_message", "")
	b._spawner.set("time_left", 3.5)
	b._spawner.set("full_clear_wave", int(c["st"]["last_wave"]))
	b._apply_look(k, false)
	b._refresh_lights()
	announce(String(c["st"]["name"]), String(c["st"].get("sub", "")))


func track_player(delta: float) -> void:
	if b._player == null or not is_instance_valid(b._player):
		return
	var lp: Vector3 = b.arena_root.to_local(b._player.global_position)

	# Haze on the skyline is measured from the player.
	var ctr := Vector3(b._player.global_position.x, b.ground_y, b._player.global_position.z)
	for m in b._backdrop_mats:
		(m as ShaderMaterial).set_shader_parameter("arena_center", ctr)

	if gate_open and stage + 1 < b._chambers.size():
		var nxt: Dictionary = b._chambers[stage + 1]
		if lp.z > float(nxt["v0"]) + 3.0 and absf(lp.x) < float(nxt["w"]) / 2.0:
			enter_stage(stage + 1)

	if audio != null:
		audio.set_state(hall_at(lp.z))

	# The sun has no shadows, so it would shine straight through roofs: fade it out indoors.
	if b._sun != null:
		var target: float = 0.0 if is_enclosed(lp.z) else b._sun_base
		b._sun.light_energy = move_toward(b._sun.light_energy, target, delta * 1.5)


# Index of the hall at this distance along the chain, or -1 (the audio's CORRIDOR) between halls.
func hall_at(v: float) -> int:
	for c in b._chambers:
		if v >= float(c["v0"]) and v <= float(c["v1"]):
			return int(c["i"])
	return -1


func is_enclosed(v: float) -> bool:
	for c in b._chambers:
		if v >= float(c["v0"]) and v <= float(c["v1"]):
			return float(c["st"]["ceiling"]) > 0.0
	return true     # in a corridor (or a doorway)


func announce(text: String, sub: String = "") -> void:
	var hud: Node = b._spawner.get_node_or_null("WaveHUD")
	if hud != null and hud.has_method("announce"):
		hud.announce(text, sub)
