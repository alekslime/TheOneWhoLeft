@tool
class_name UnseenSwap
extends Node3D
# A place that changes while you are not looking at it. Each child is one version of it; only
# child number `state` exists (the others are hidden and take no part in physics). Once armed,
# the moment the player has looked away from `bounds` for `delay` seconds it moves on to the next
# version. Turn around: the door you came through is a wall, the corridor is longer, the chair has
# moved, the room has one more door than before.
#
# "Looking" is the player's own camera only. Something seen through a Portal still counts as
# unseen, so keep the box out of portal views or accept that it may change in plain sight there.
# In the editor, set `state` to see and edit each version.

signal swapped(state: int)

@export var state := 0:
	set(v):
		state = v
		if is_inside_tree():
			_show()
## The part of the world that must be out of sight, around this node. Size zero = whatever the
## version showing now and the next one take up, worked out from their meshes.
@export var bounds := AABB(Vector3(-4, 0, -4), Vector3(8, 4, 8))
## Arms it when the player walks in. Without one, it is armed from the start (or by `after`).
@export var armed_by: Area3D
## Arms it once this fight is won.
@export var after: Encounter
## Change number n waits until the n-th of these has been looked at (a clue found, a letter read).
## Shorter than the number of changes: the rest wait for nothing.
@export var needs_seen: Array[GazePoint] = []
## Seconds out of sight before it changes.
@export var delay := 0.35
## Stop at the last version, or go round to the first again.
@export var wrap := false
## Never change while the player stands inside `bounds`.
@export var not_while_inside := true
## Each change disarms it until `armed_by` is entered again (one change per visit).
@export var once_per_visit := true
## A shiver on the screen when it changes, felt rather than seen (0 = none).
@export_range(0.0, 1.0) var jolt := 0.0
## Said after the first change, the second, and so on.
@export var lines: PackedStringArray = []
## Once ready, change after this many seconds even if it is still in view (0 = never). For a change
## the level cannot go on without: a player who never looks away must not be stuck.
@export var force_after := 0.0
## A fight that begins when the last version comes in.
@export var last_starts: Encounter
## One change for each time you look away, however long you do.
@export var one_per_look := false
## Only your eyes being shut counts, not looking the other way: for a room you stand in.
@export var blink_only := false
## Kept by checkpoints. Off for one that only dresses the place and keeps changing (wrap).
@export var remember := true

var armed := false
var count := 0
var _unseen := 0.0
var _looked := 0                     # how many of needs_seen have been looked at
var _since_seen := true              # a wrapping one changes once per look away, not on and on
var _waiting := 0.0                  # seconds armed and ready, for force_after


func _ready() -> void:
	_show()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	armed = armed_by == null and after == null
	if armed_by:
		armed_by.body_entered.connect(_on_armer)
	if after:
		after.cleared.connect(func(): armed = armed_by == null and _ready_for_next())
	for g in needs_seen:
		if g:
			g.seen.connect(func(): _looked += 1; if armed_by == null: armed = _ready_for_next())
	if armed and not _ready_for_next():
		armed = false


func _ready_for_next() -> bool:
	if after and not after.done:
		return false
	return count >= needs_seen.size() or _looked > count


func _on_armer(body: Node3D) -> void:
	if body.is_in_group("player") and _ready_for_next():
		armed = true
		_unseen = 0.0


func _show() -> void:
	var i := 0
	for c in get_children():
		if not c is Node3D:
			continue
		var on := i == state
		(c as Node3D).visible = on
		if not Engine.is_editor_hint():
			c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		i += 1


func _versions() -> int:
	var n := 0
	for c in get_children():
		if c is Node3D:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if not armed:
		return
	if not wrap and state >= _versions() - 1:
		armed = false
		return
	_waiting += delta
	if force_after > 0.0 and _waiting >= force_after:
		advance()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _seen(cam):
		_unseen = 0.0
		_since_seen = true
		return
	if (wrap or one_per_look) and not _since_seen:
		return
	_unseen += delta
	if _unseen >= delay:
		advance()


# Moves on now, seen or not (a level can call it from a fight or a trigger).
func advance() -> void:
	_unseen = 0.0
	_waiting = 0.0
	_since_seen = false
	state = (state + 1) % _versions() if wrap else mini(state + 1, _versions() - 1)
	count += 1
	if once_per_visit and armed_by:
		armed = false
	if not _ready_for_next():          # the next change waits for its own thing to be looked at
		armed = false
	if jolt > 0.0:
		SpaceFX.jolt(self, jolt)
	var level := StoryLevel.of(self)
	if level and count <= lines.size() and lines[count - 1] != "":
		level.say([lines[count - 1]])
	if last_starts and state == _versions() - 1:
		last_starts.start()
	swapped.emit(state)


func _seen(cam: Camera3D) -> bool:
	if Blink.shut:                       # nothing is seen with your eyes shut, not even where you stand
		return not_while_inside and _holds(cam)
	if blink_only:
		return true
	var box := bounds if bounds.size != Vector3.ZERO else _box()
	var xf := global_transform
	var eye := xf.affine_inverse() * cam.global_position
	if not_while_inside and box.grow(0.3).has_point(eye):
		return true
	if cam.is_position_in_frustum(xf * box.get_center()):
		return true
	for k in 8:
		if cam.is_position_in_frustum(xf * box.get_endpoint(k)):
			return true
	# A box bigger than the view can be in sight with no corner in it: test along the look line.
	var fwd := -cam.global_basis.z
	for d in [2.0, 5.0, 10.0, 20.0, 40.0]:
		if box.has_point(xf.affine_inverse() * (cam.global_position + fwd * d)):
			return true
	return false


func _holds(cam: Camera3D) -> bool:
	var box := bounds if bounds.size != Vector3.ZERO else _box()
	return box.grow(0.3).has_point(global_transform.affine_inverse() * cam.global_position)


# What the version showing now and the next one take up, in this node's space (meshes only:
# a light's reach is not where it is).
func _box() -> AABB:
	var out := AABB()
	var first := true
	var i := 0
	var next := (state + 1) % maxi(_versions(), 1)
	var inv := global_transform.affine_inverse()
	for c in get_children():
		if not c is Node3D:
			continue
		if i == state or i == next:
			for v: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
				var b := inv * v.global_transform * v.get_aabb()
				out = b if first else out.merge(b)
				first = false
		i += 1
	return out.grow(0.2)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return [state, armed, count, _looked] if remember else null


func restore_checkpoint(was: Variant) -> void:
	if not was is Array:
		return
	state = was[0]
	armed = was[1]
	count = was[2]
	if was.size() > 3:
		_looked = was[3]
