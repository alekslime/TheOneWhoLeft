extends SceneTree
# Lists every Encounter in the story levels: who comes, where from, how far from where it starts.
func _init() -> void:
	for f in DirAccess.get_files_at("res://scenes/story/"):
		if not f.ends_with(".tscn") or f == "grade.tscn":
			continue
		var s: Node = (load("res://scenes/story/" + f) as PackedScene).instantiate()
		var n := 0
		for e in s.find_children("*", "Encounter", true, false):
			n += e.enemies.size()
			var t: Vector3 = e.trigger.position + e.trigger.get_parent().position if e.trigger else Vector3.INF
			var ds := []
			for m in e.find_children("*", "Marker3D", false):
				ds.append("%.0f" % (Vector2(m.position.x + e.position.x - t.x, m.position.z + e.position.z - t.z).length()) if t != Vector3.INF else "?")
			print("%s | %s | %d: %s | markers %d dist %s | lock %d reward %d | after %s | parent %s" % [f, e.name, e.enemies.size(), ",".join(e.enemies), e.find_children("*", "Marker3D", false).size(), ",".join(ds), e.lock.size(), e.reward.size(), e.after.name if e.after else "-", e.get_parent().name])
		print("%s TOTAL %d enemies, calm=%s" % [f, n, s.get("calm")])
		s.free()
	quit()
