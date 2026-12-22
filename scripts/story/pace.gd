extends Node
# The two speeds of a story level. Exploring is DREAD: a walk, the gun lowered, the room darker,
# the HUD faded. A fight is FIGHT: full speed, gun up, the room floods red, the HUD back. When the
# last enemy falls there is a short AFTERMATH (still fast, breathing hard) before the dread returns.
#
# A fight is any Encounter running, any live enemy close by, the player being hurt, or any node in
# the group "fight" (the Hostess, the wheel). Added by StoryLevel when `dread` is on; does nothing
# while the player is calm (no weapons at all). The endless Hell arenas never have one.

enum State { DREAD, FIGHT, AFTERMATH }

const NEAR := 26.0                  # an enemy this close and alive means a fight
const HURT_HOLDS := 6.0             # seconds of fight after being hit
const AFTERMATH := 3.5
const DARKER := 0.72                # ambient light while exploring
const RED := Color(1.0, 0.2, 0.1)
const FLOOD := 0.4                  # how far the ambient light goes toward RED in a fight
const HUD_DIM := 0.3
const LAMPS_DARKER := 0.7           # lamp colour while exploring (dims them: colour scales the light)
const LAMPS_FLOOD := 0.55           # how far the lamps turn red in a fight
const BREATH := "res://assets/sounds/heavy breathing.mp3"

var state := State.DREAD
var level: Node
var player: CharacterBody3D

var _env: Environment
var _base_energy := 1.0
var _base_ambient := Color.WHITE
var _base_fog := Color.BLACK
var _hurt := 0.0
var _after := 0.0
var _last_health := 0.0
var _encounters: Array = []
var _lights := {}                   # Light3D -> its colour as the level made it
var _look: Tween
var _breath: AudioStreamPlayer
var _was_calm := false


func setup(lvl: Node, who: CharacterBody3D) -> void:
	level = lvl
	player = who
	for we: WorldEnvironment in lvl.find_children("*", "WorldEnvironment", true, false):
		_env = we.environment
	if _env:
		_base_energy = _env.ambient_light_energy
		_base_ambient = _env.ambient_light_color
		_base_fog = _env.fog_light_color
	_encounters = lvl.find_children("*", "Encounter", true, false)
	for l: Light3D in lvl.find_children("*", "Light3D", true, false):
		if _ours(l):
			_lights[l] = l.light_color
	_last_health = player.current_health
	_breath = AudioStreamPlayer.new()
	_breath.stream = load(BREATH)
	_breath.volume_db = -14.0
	add_child(_breath)
	state = State.AFTERMATH
	_enter(State.DREAD, true)


func _physics_process(delta: float) -> void:
	if player == null or player.is_dead:
		return
	if player.calm:                       # no weapons: leave everything as the level made it
		if not _was_calm:
			_was_calm = true
			_enter(State.FIGHT, true)
		return
	if _was_calm:                         # the end of a calm stretch: into the dread, no fuss
		_was_calm = false
		_enter(State.DREAD)
		return
	if player.current_health < _last_health:
		_hurt = HURT_HOLDS
	_last_health = player.current_health
	_hurt -= delta
	if _fighting():
		if state != State.FIGHT:
			_enter(State.FIGHT)
	elif state == State.FIGHT:
		_after = AFTERMATH
		_enter(State.AFTERMATH)
	elif state == State.AFTERMATH:
		_after -= delta
		if _after <= 0.0:
			_enter(State.DREAD)


func _fighting() -> bool:
	if _hurt > 0.0 or not get_tree().get_nodes_in_group("fight").is_empty():
		return true
	for e: Node in _encounters:
		if is_instance_valid(e) and e.running:
			return true
	var at := player.global_position
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and not e.get("is_dead") and e.is_visible_in_tree() \
				and (e as Node3D).global_position.distance_to(at) < NEAR:
			return true
	return false


func _enter(s: State, instant := false) -> void:
	var was := state
	state = s
	player.set_wary(s == State.DREAD and not player.calm)
	if s == State.AFTERMATH and was == State.FIGHT:
		_breath.play()
	var fast := s == State.FIGHT
	var energy := _base_energy
	var ambient := _base_ambient
	var fog := _base_fog
	var hud := 1.0
	var lamp := func(c: Color) -> Color: return c
	if s == State.DREAD and not player.calm:
		energy *= DARKER
		hud = HUD_DIM
		lamp = func(c: Color) -> Color: return c * LAMPS_DARKER
	elif s == State.FIGHT and not player.calm:
		ambient = _base_ambient.lerp(RED, FLOOD)
		fog = _base_fog.lerp(RED * 0.35, FLOOD * 0.6)
		energy *= 1.1
		lamp = func(c: Color) -> Color: return c.lerp(RED, LAMPS_FLOOD) * 1.15
	if _look:
		_look.kill()
	_look = create_tween().set_parallel(true)
	var t := 0.5 if fast else 2.5
	if instant:
		t = 0.01
	if _env:
		_look.tween_property(_env, "ambient_light_energy", energy, t)
		_look.tween_property(_env, "ambient_light_color", ambient, t)
		_look.tween_property(_env, "fog_light_color", fog, t)
	for l: Light3D in _lights:
		if is_instance_valid(l):
			var c: Color = lamp.call(_lights[l])
			c.a = 1.0
			_look.tween_property(l, "light_color", c, t)
	for c: CanvasItem in _hud_parts():       # leaves by self_modulate: the HUD sets their modulate itself
		_look.tween_property(c, "modulate:a" if c.get_child_count() > 0 else "self_modulate:a", hud, t)


# The level's lamps; not the sun, the player's own, or lights that keep their own colour.
func _ours(l: Light3D) -> bool:
	if l is DirectionalLight3D or player.is_ancestor_of(l):
		return false
	var p := l.get_parent()
	while p and p != level:
		var sc: Script = p.get_script()
		if sc and sc.resource_path.get_file() in ["ghost.gd", "power_switch.gd", "breaker.gd"]:
			return false
		p = p.get_parent()
	return true


# Everything on the HUD but the full-screen washes (vignettes, overlays, the death screen).
func _hud_parts() -> Array:
	var out := []
	var hud: Node = player.get("hud")
	if hud == null:
		hud = level.get_node_or_null("HUD")
	if hud == null or not hud.has_node("HUDRoot"):
		return out
	for c in hud.get_node("HUDRoot").get_children():
		if c is CanvasItem and not c is ColorRect:
			out.append(c)
	return out
