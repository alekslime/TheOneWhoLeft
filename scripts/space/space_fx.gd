class_name SpaceFX
extends Node
# The screen going wrong. Space tricks call jolt() for a moment (crossing a portal, a room changing
# behind you) and hold()/release() for as long as you are somewhere wrong (WarpZone). This node
# mixes them and sets the uniforms of the retro screen (crt.gdshader: warp, swirl, pinch, split,
# negative), which cost nothing while they are 0.
#
# Everything is scaled by the SHAKE setting: a player who turned shake off gets a still picture.
# One of these exists per scene while it is needed (the first call adds it).

const GameSettings := preload("res://scripts/game_settings.gd")
const KEYS := ["warp", "swirl", "pinch", "split", "negative"]
const DECAY := 2.2                   # how fast a jolt dies away, per second

static var _one: SpaceFX = null

var _pulse := 0.0
var _turn := 1.0                     # which way a jolt swirls
var _held := {}                      # owner -> {key: value}
var _mats: Array[ShaderMaterial] = []
var _was_zero := true


# A moment of it: 1 is a hard knock, 0.3 a shiver.
static func jolt(from: Node, amount := 1.0) -> void:
	var fx := _fx_for(from)
	if fx:
		fx._pulse = maxf(fx._pulse, amount)
		fx._turn = -fx._turn


# For as long as `who` wants it, e.g. {"warp": 0.4, "swirl": 0.2}. Calling again replaces it.
static func hold(who: Object, values: Dictionary) -> void:
	var fx := _fx_for(who as Node)
	if fx:
		fx._held[who] = values


static func release(who: Object) -> void:
	if _one and is_instance_valid(_one):
		_one._held.erase(who)


static func _fx_for(from: Node) -> SpaceFX:
	if _one and is_instance_valid(_one) and not _one.is_queued_for_deletion():
		return _one                  # may still be on its way into the tree
	if from == null or not from.is_inside_tree():
		return null
	_one = SpaceFX.new()
	_one.name = "SpaceFX"
	var scene := from.get_tree().current_scene
	(scene if scene else from.get_tree().root).add_child.call_deferred(_one)
	return _one


func _ready() -> void:
	_find_screens()


func _exit_tree() -> void:
	_write({})
	if _one == self:
		_one = null


func _find_screens() -> void:
	_mats.clear()
	for n in get_tree().root.find_children("*", "CanvasItem", true, false):
		var mat := (n as CanvasItem).material as ShaderMaterial
		if mat and mat.shader and mat.shader.resource_path.ends_with("crt.gdshader"):
			_mats.append(mat)


func _process(delta: float) -> void:
	_pulse = maxf(_pulse - delta * DECAY * maxf(_pulse, 0.25), 0.0)
	var sum := {}
	for who in _held.keys():
		if not is_instance_valid(who):
			_held.erase(who)
			continue
		for k in _held[who]:
			sum[k] = sum.get(k, 0.0) + float(_held[who][k])
	if _pulse > 0.0:
		var p := _pulse * _pulse
		sum["warp"] = sum.get("warp", 0.0) + p * 1.6
		sum["swirl"] = sum.get("swirl", 0.0) + p * 0.9 * _turn
		sum["pinch"] = sum.get("pinch", 0.0) + p * 0.5
		sum["split"] = sum.get("split", 0.0) + p * 0.03
		sum["negative"] = sum.get("negative", 0.0) + clampf((_pulse - 0.75) * 4.0, 0.0, 1.0)
	var calm := clampf(float(GameSettings.values.get("shake", 1.0)), 0.0, 1.0)
	for k in sum:
		sum[k] = float(sum[k]) * calm
	_write(sum)


func _write(sum: Dictionary) -> void:
	var zero := sum.is_empty()
	if zero and _was_zero:
		return
	_was_zero = zero
	if _mats.is_empty() or not is_instance_valid(_mats[0]):
		_find_screens()
	for mat in _mats:
		if not is_instance_valid(mat):
			continue
		for k in KEYS:
			mat.set_shader_parameter(k, sum.get(k, 0.0))
