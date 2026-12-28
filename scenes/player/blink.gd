class_name Blink
extends Node
# THE BLINK. The Wheel shut its eyes once, and one man was gone when it opened them. He took that
# with him: while his own eyes are shut, nothing in Hell can see him.
#
# Hold the key and they stay shut (MIN_SHUT to MAX_SHUT seconds).
#  - Shut: nothing can hurt you, shots pass through where you stand, and every enemy loses you, until
#    LOST seconds after you look again.
#  - Held past SAFE you see more: the afterimage lasts up to twice as long. But you are not hidden any
#    longer, and whatever walks behind your eyes (story/lodger.gd) has had all that time to walk.
#  - You are not looking either. Whatever only changes behind your back changes now (UnseenSwap,
#    OnlyUnseen), and the Hostess is free to move.
#  - Open again: the next shot that lands within SURE seconds cannot miss what matters (a crit), and
#    for AFTER seconds the afterimage shows what was hidden (HiddenName, the enemies called unseen).
#
# Added to the player by player.gd. Everything else asks the statics.

signal shut_eyes
signal opened_eyes

const MIN_SHUT := 0.42               # longer than UnseenSwap needs, so a tap is enough
const SAFE := 1.5
const MAX_SHUT := 3.2
const LOST := 0.9
const SURE := 2.2
const AFTER := 4.0                   # and up to twice this, the longer they were shut
const COOLDOWN := 5.0
const KILL_REFUND := 1.0             # each kill gives back this much of the cooldown
const CLOSE_TIME := 0.07
const OPEN_TIME := 0.2

# Read by everybody.
static var shut := false             # eyes closed right now
static var hidden := false           # ... and nothing can touch you
static var shut_for := 0.0           # seconds, while they are
static var lost := false             # nothing knows where the player is
static var last_seen := Vector3.ZERO # where they think the player still is
static var after := 0.0              # the afterimage: 1 just after opening, 0 when it has faded

const SHADER := preload("res://scenes/player/blink.gdshader")

var player: CharacterBody3D
var cooldown := 0.0
var enabled := true                  # the House: he does not know yet
var measured := false                # in total darkness: you see for as long as you have held (dark_sight.gd)
var rest := COOLDOWN
var sure := 0.0                      # seconds left in which the next hit is a crit
var _fade := AFTER                   # how long this afterimage lasts
var _lost_for := 0.0
var _sure_frame := -1
var _was_ready := true
var _lids := 0.0                     # 0 open, 1 closed
var _screen: ColorRect
var _mat: ShaderMaterial
var _frozen: SubViewport             # the last thing you saw, once, small
var _eye: Camera3D
var _heart: AudioStreamPlayer
var _close_snd: AudioStreamPlayer
var _open_snd: AudioStreamPlayer


func _ready() -> void:
	_reset()
	player = get_parent()
	player.camera.cull_mask &= ~AfterImage.BIT
	var layer := CanvasLayer.new()
	layer.layer = -1                     # under the retro screen, so the lids go through it too
	add_child(layer)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_screen = ColorRect.new()
	_screen.material = _mat
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.visible = false
	layer.add_child(_screen)

	_frozen = SubViewport.new()
	_frozen.size = Vector2i(480, 270)
	_frozen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_frozen.positional_shadow_atlas_size = 0
	add_child(_frozen)
	_eye = Camera3D.new()
	_frozen.add_child(_eye)
	_mat.set_shader_parameter("seen", _frozen.get_texture())

	_close_snd = _sound("blink_shut", -5.0)
	_open_snd = _sound("blink_open", -6.0)
	_heart = _sound("blink_heart", -4.0)
	for p in [_close_snd, _open_snd, _heart]:
		p.bus = "Under"                      # these are in your head, not in the water
	GameManager.kill_event.connect(func(_i): cooldown = maxf(cooldown - KILL_REFUND, 0.0))


func _exit_tree() -> void:
	_reset()


static func _reset() -> void:
	shut = false
	hidden = false
	lost = false
	after = 0.0
	shut_for = 0.0


func _sound(file: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var path := "res://assets/sounds/made/%s.ogg" % file
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = db
	add_child(p)
	return p


# Where an enemy should go or aim: the player, or where the player was before they were lost.
static func spot(who: Node3D) -> Vector3:
	return last_seen if lost else who.global_position


func ready_in() -> float:            # 1 = can blink, 0 = just did
	return 1.0 - clampf(cooldown / rest, 0.0, 1.0)


func can_blink() -> bool:
	return enabled and not shut and cooldown <= 0.0 and not player.is_dead


func close_eyes() -> void:
	if not can_blink():
		return
	shut = true
	hidden = true
	lost = true
	last_seen = player.global_position
	shut_for = 0.0
	_eye.global_transform = player.camera.global_transform
	_eye.fov = player.camera.fov
	_eye.cull_mask = player.camera.cull_mask | AfterImage.BIT
	_frozen.render_target_update_mode = SubViewport.UPDATE_ONCE
	_close_snd.play()
	_heart.play()
	shut_eyes.emit()


func open_eyes() -> void:
	if not shut:
		return
	shut = false
	hidden = false
	after = 1.0
	_fade = AFTER * (1.0 + clampf((shut_for - SAFE) / (MAX_SHUT - SAFE), 0.0, 1.0))
	if measured:
		_fade = 1.2 + 2.5 * shut_for
	sure = SURE
	cooldown = rest
	_lost_for = LOST if shut_for <= SAFE else 0.0      # held too long, they never lost you
	_heart.stop()
	_open_snd.play()
	if player.has_method("shake"):
		player.fov_kick += 5.0
	opened_eyes.emit()


# A weapon asks this for each hit: true once after a blink.
func take_sure_shot() -> bool:
	if _sure_frame == Engine.get_process_frames():
		return true                      # the other pellets of the same blast
	if sure <= 0.0:
		return false
	sure = 0.0
	_sure_frame = Engine.get_process_frames()
	GameManager.last_unseen_time = Time.get_ticks_msec() / 1000.0
	return true


# In real seconds, so that rage's slow motion does not make a blink last.
func _physics_process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	if player.is_dead:
		if shut:
			open_eyes()
		lost = false
	elif shut:
		shut_for += real
		if shut_for > SAFE and hidden:       # they have found you standing there
			hidden = false
			lost = false
		if shut_for >= MAX_SHUT or (shut_for >= MIN_SHUT and not Input.is_action_pressed("blink")):
			open_eyes()
	else:
		cooldown = maxf(cooldown - real, 0.0)
		if cooldown <= 0.0 and not _was_ready and not player.calm and GameManager.juice:
			GameManager.juice.play("ready", -4.0, 1.0, 0.0)
		_was_ready = cooldown <= 0.0
		sure = maxf(sure - real, 0.0)
		after = maxf(after - real / _fade, 0.0)
		_lost_for -= real
		lost = _lost_for > 0.0
		if Input.is_action_just_pressed("blink"):
			close_eyes()
	_lids = move_toward(_lids, 1.0 if shut else 0.0, real / (CLOSE_TIME if shut else OPEN_TIME))
	_screen.visible = _lids > 0.0 or after > 0.0
	if _screen.visible:
		_mat.set_shader_parameter("lids", _lids)
		_mat.set_shader_parameter("ghost", 1.0 if shut else after)
		_mat.set_shader_parameter("dark", clampf(shut_for / 0.9, 0.0, 1.0))
