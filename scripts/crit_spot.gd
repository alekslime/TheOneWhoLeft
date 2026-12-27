class_name CritSpot
extends RefCounted
# Where it really hurts. Characters: the skull, wherever the animation has it. The Wheel's eyes: the
# pupil. Weapons ask with the point they hit and the way the shot was flying (base_weapon.gd).

const SKULL := 0.23                  # metres round the middle of the head, for a man-sized one


static func hit(target: Object, pos: Vector3, dir: Vector3) -> bool:
	if not (target is Node3D):
		return false
	if target.has_method("pupil"):
		return _passes(pos, dir, target.global_position, target.pupil())
	var at := head_of(target)
	if at == Vector3.INF:
		return false
	return _passes(pos, dir, at, SKULL * size_of(target))


# The nearest skull on the way from one point to another: [enemy, where it goes in], or empty. A head
# leans out of the capsule its body collides with, and a shot you see go through it has to count.
static func on_the_way(tree: SceneTree, from: Vector3, to: Vector3, skip: Array) -> Array:
	var dir := from.direction_to(to)
	var best := from.distance_to(to)
	var out: Array = []
	for e in tree.get_nodes_in_group("enemies"):
		if not (e is CharacterBody3D) or e.get("is_dead") == true or e.get_rid() in skip:
			continue
		if (e.global_position - from).cross(dir).length() > 4.0:
			continue
		var at := head_of(e)
		if at == Vector3.INF:
			continue
		var along := (at - from).dot(dir)
		var off := (at - from).cross(dir).length()
		var r := SKULL * size_of(e)
		if along <= 0.0 or off > r:
			continue
		var enters := along - sqrt(r * r - off * off)
		if enters < best:
			best = maxf(enters, 0.0)
			out = [e, from + dir * best]
	return out


static func _passes(pos: Vector3, dir: Vector3, centre: Vector3, radius: float) -> bool:
	return (centre - pos).cross(dir.normalized()).length() <= radius


# The middle of the head, or INF for something that has none.
static func head_of(body: Object) -> Vector3:
	var bone := _head_bone(body)
	if bone.is_empty():
		return Vector3.INF
	var skeleton: Skeleton3D = bone[0]
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(bone[1])
	var top := skeleton.global_transform * skeleton.get_bone_global_pose(bone[2])
	return pose.origin.lerp(top.origin, 0.5) if bone[1] != bone[2] else pose.origin + Vector3.UP * 0.1


static func size_of(body: Object) -> float:
	var model := (body as Node).get_node_or_null("Model") as Node3D
	if model == null or not body.has_meta("crit_scale"):
		return 1.0
	return maxf(model.scale.y / float(body.get_meta("crit_scale")), 0.5)


# [skeleton, head bone, bone at the top of the head], found once per enemy.
static func _head_bone(body: Object) -> Array:
	if body.has_meta("crit_bone"):
		return body.get_meta("crit_bone")
	var out: Array = []
	for s: Skeleton3D in (body as Node).find_children("*", "Skeleton3D", true, false):
		var head := -1
		var top := -1
		for i in s.get_bone_count():
			var n := s.get_bone_name(i).to_lower()
			if n.ends_with("headtop_end"):
				top = i
			elif n.ends_with("head"):
				head = i
		if head >= 0:
			out = [s, head, top if top >= 0 else head]
			break
	body.set_meta("crit_bone", out)
	return out
