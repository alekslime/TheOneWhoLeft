extends Node
# Looking is the only verb in the story: hold your eyes on a thing and it answers.

signal seen(id: String)
signal looked_away(id: String)

const FORGET := 0.8                  # how fast a look you broke off fades, per second

var camera: Camera3D
var ui: Node

var _things: Dictionary = {}         # id -> {at, size, reach, hold, look, on}
var _current: String = ""


# `size` is roughly the radius of the thing, `reach` how near you must be, `hold` how long it takes.
# An `urgent` thing doesn't wait for the text on the screen.
func add(id: String, at: Vector3, size: float, reach: float, hold: float = 0.9, urgent: bool = false) -> void:
	_things[id] = {"at": at, "size": size, "reach": reach, "hold": hold, "look": 0.0, "on": true, "urgent": urgent}


func enable(id: String, on: bool) -> void:
	_things[id]["on"] = on
	_things[id]["look"] = 0.0


func is_on(id: String) -> bool:
	return _things[id]["on"]


# 0..1: how much of `id` you have taken in.
func progress(id: String) -> float:
	return _things[id]["look"] / _things[id]["hold"]


func current() -> String:
	return _current


func _physics_process(delta: float) -> void:
	var best := ""
	var best_angle := INF
	for id in _things:
		var t: Dictionary = _things[id]
		if not t["on"] or Blink.shut:
			continue
		var to: Vector3 = t["at"] - camera.global_position
		var far := to.length()
		var angle := (-camera.global_basis.z).angle_to(to)
		if far < t["reach"] and angle < atan2(t["size"], far) + 0.05 and angle < best_angle and _can_see(t):
			best = id
			best_angle = angle
	if _current != best and _current != "" and _things[_current]["on"] and _things[_current]["look"] > 0.5:
		looked_away.emit(_current)
	_current = best

	for id in _things:
		var t: Dictionary = _things[id]
		if not t["on"]:
			continue
		if id != best:
			t["look"] = maxf(t["look"] - delta * FORGET, 0.0)
			continue
		t["look"] += delta
		# One thing at a time: what was said before is finished first.
		if ui.is_talking() and not t["urgent"]:
			t["look"] = minf(t["look"], t["hold"] * 0.95)
		if t["look"] >= t["hold"]:
			t["on"] = false
			seen.emit(id)
	ui.gaze = progress(best) if best != "" and _things[best]["on"] else 0.0


func _can_see(t: Dictionary) -> bool:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, t["at"], 1)
	query.exclude = [(get_tree().get_first_node_in_group("player") as CollisionObject3D).get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(t["at"]) < float(t["size"]) + 0.35
