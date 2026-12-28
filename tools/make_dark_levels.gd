extends "res://tools/make_story_levels.gd"
# Lays out the two levels that are played with your eyes shut: LIGHTS OUT and THE OTHER HOUSE. The same
# rules as make_story_levels.gd: running it again OVERWRITES the level you name.
#   godot --headless --path . res://tools/make_dark_levels.tscn -- lights_out other_house

const COLD := Color(0.55, 0.72, 1.0)
const WARM := Color(1.0, 0.76, 0.46)


# ── Pieces ───────────────────────────────────────────────────────────────────

func _figure(g: Node, pose: String, at: Vector3, yaw := 0.0, more := {}) -> AfterFigure:
	var f := AfterFigure.new()
	f.who = more.get("who", "lodger")
	f.pose = pose
	for k in more:
		f.set(k, PackedStringArray(more[k]) if k == "lines" else more[k])
	f.position = at
	f.rotation.y = yaw
	_own(g, f, "Figure")
	return f


func _safe(g: Node, at: Vector3, more := {}) -> SafeLight:
	var l := SafeLight.new()
	for k in more:
		l.set(k, PackedStringArray(more[k]) if k == "lines" else more[k])
	l.position = at
	_own(g, l, "SafeLight")
	return l


func _lodger(g: Node, at: Vector3, yaw: float, wakes: Area3D, ends: Area3D, lines: Array, end_lines := []) -> Lodger:
	var l := Lodger.new()
	l.position = at
	l.rotation.y = yaw
	l.wakes = wakes
	l.ends = ends
	l.lines = PackedStringArray(lines)
	l.end_lines = PackedStringArray(end_lines)
	_own(g, l, "Lodger")
	return l


# A wall that is only there while you look: it is gone in the afterimage.
func _lid_wall(g: Node, at: Vector3, size: Vector3, surface: String, blood := 0.0) -> TwoWorlds:
	var w := TwoWorlds.new()
	w.position = at
	w.keep_clear = AABB(-size * 0.5, size)
	_own(g, w, "LidWall")
	_block(w, "Wall", Vector3.ZERO, size, surface, 0.0, blood)
	return w


func _liar(g: Node, at: Vector3, more := {}) -> Liar:
	var l := Liar.new()
	for k in more:
		l.set(k, PackedStringArray(more[k]) if k.ends_with("lines") else more[k])
	l.position = at
	_own(g, l, "Liar")
	return l


func _zone(g: Node, nm: String, at: Vector3, size: Vector3) -> Area3D:
	var a := _area(Area3D.new(), g, nm, at, size)
	a.monitorable = false
	return a


func _fall(g: Node, at: Vector3, size: Vector3, back: Vector3, yaw: float, lines := []) -> void:
	var x := _area(Abyss.new(), g, "Fall", at, size) as Abyss
	var m := Marker3D.new()
	m.position = back
	m.rotation.y = yaw
	_own(g, m, "FallBack")
	x.back_to = m
	x.lines = PackedStringArray(lines)


# ── LIGHTS OUT ───────────────────────────────────────────────────────────────

func _lights_out() -> void:
	_level("LIGHTS OUT", ["The ward. They put out their own eyes, so that the Wheel could not look out of them.", "It has no use for them in here. So nobody comes."], -1,
		Vector3(0, 1, 4), Color(0.4, 0.5, 0.6), 0.035, Color(0.0, 0.0, 0.0), 0.004)
	root.black = true
	_lights_admission()
	_lights_beds()
	_lights_day_room()
	_lights_roll_call()
	_lights_drop()
	_lights_walls()
	_lights_theatre()


func _lights_admission() -> void:
	var a := _group("Admission")
	var lamps := _group("Lamps")
	_room(a, Vector3.ZERO, Vector3(10, 3.6, 12), "tiles", "slabs", "ceiling", {"n": [0, 2.4, 2.8]}, 0.0, 0.35)
	_prop(a, "table", Vector3(-2.8, 0, -2.6), 0.2)
	_prop(a, "chair", Vector3(-2.8, 0, -3.7), 0.0)
	_prop(a, "slumped", Vector3(4.6, 0, 1.4), FACE_W)
	_prop(a, "slumped", Vector3(4.6, 0, -1.6), FACE_W)
	_prop(a, "bed", Vector3(-4.0, 0, 3.4), N)
	_gaze(a, "Desk", Vector3(-2.8, 0.9, -2.6), ["ADMISSIONS. One line in the book, over and over: DO NOT LET IT SEE OUT."], 0.6, 4.0)
	_gaze(a, "Sewn", Vector3(4.4, 0.7, 0.0), ["He sewed them shut himself. Neat work, for somebody who could not see the second one."], 1.2, 4.5)
	_lamp(lamps, Vector3(0, 3.2, 1), COLD, 1.7, 9.0)
	# Stalls down both sides. In the afterimage they are all occupied.
	var h := Vector3(0, 0, -17.8)
	_room(a, h, Vector3(8, 3.2, 22), "tiles", "slabs", "ceiling", {"s": [0, 2.4, 2.8], "n": [0, 2.0, 2.6]}, 0.0, 0.3)
	for i in 5:
		var z := -8.6 - i * 4.2
		for s in [-1, 1]:
			_block(a, "Stall", Vector3(s * 2.9, 1.2, z - 2.1), Vector3(2.2, 2.4, 0.16), "tiles", 0.0, 0.3)
			if i == 4 and s == 1:
				continue
			if (i + int(s > 0)) % 2 == 0:
				_prop(a, "chair", Vector3(s * 3.2, 0, z), -s * PI * 0.5)
				_figure(a, "sit", Vector3(s * 3.2, 0, z), s * PI * 0.5, {"who": "prisoner"})
			else:
				_figure(a, "slump", Vector3(s * 3.75, 0, z), -s * PI * 0.5, {"who": "prisoner"})
	for i in 3:
		_lamp(lamps, Vector3(0, 2.9, -9.5 - i * 7.4), COLD, 1.5, 7.5)
	var off := _area(LightsOut.new(), a, "LightsOut", Vector3(0, 1.5, -19.5), Vector3(7.8, 3, 1.0)) as LightsOut
	off.lamps = lamps
	off.lines = PackedStringArray(["Lights out.", "Shut your eyes. What is left on them is all the light there is."])
	var teach := _say(a, "Teach", Vector3(0, 1.5, -21.6), Vector3(7.8, 3, 1), [])
	teach.note = "HOLD  {blink}     THE LONGER YOU DO, THE LONGER YOU SEE"
	_gaze(a, "Coat", Vector3(3.1, 1.5, -25.4), ["A coat on a hook. A very long coat."], 0.6, 6.5)


func _lights_beds() -> void:
	var b := _group("Beds")
	var c := Vector3(0, 0, -43.6)                 # z -57.6 to -29.6
	_room(b, c, Vector3(24, 3.4, 28), "tiles", "slabs", "ceiling", {"s": [0, 2.0, 2.6], "n": [0, 2.0, 2.6]}, 0.0, 0.4)
	# Curtains from wall to wall, and the gaps in them.
	var row := func(z: float, gaps: Array) -> void:
		var from := -12.0
		for g in gaps + [100.0]:
			var to: float = minf(g - 1.1, 12.0)
			if to - from > 0.1:
				_block(b, "Curtain", Vector3((from + to) * 0.5, 1.25, z), Vector3(to - from, 2.5, 0.14), "cloth", 0.0, 0.35)
			from = g + 1.1
	row.call(-33.4, [-8.5, 9.0])
	row.call(-38.0, [-2.5, 5.5])
	row.call(-42.6, [-9.0, 1.5])
	row.call(-47.2, [-8.0, -3.0, 9.5])
	row.call(-52.0, [1.0, 8.5])
	for p in [[2.0, -35.7], [-6.0, -40.3], [4.0, -40.3], [-5.5, -44.9], [6.0, -44.9], [5.0, -49.6]]:
		_block(b, "Curtain", Vector3(p[0], 1.25, p[1]), Vector3(0.14, 2.5, 4.5), "cloth", 0.0, 0.35)
	for p in [[-10.6, -31.4, 0.0], [5.0, -30.6, 0.0], [0.9, -35.0, PI], [10.7, -36.0, 0.0], [-10.6, -39.6, 0.0], [3.0, -40.6, PI], [10.7, -45.2, 0.0],
			[-10.6, -46.0, PI], [-7.0, -49.4, 0.0], [10.7, -50.4, PI], [-8.0, -55.6, FACE_E], [8.0, -55.2, FACE_W]]:
		_prop(b, "bed", Vector3(p[0], 0, p[1]), p[2])
		if absf(p[0]) > 6.0:
			_figure(b, "lie", Vector3(p[0], 0.55, p[1] + 0.1), p[2], {"who": "prisoner"})
	var s1 := _switch(b, "East", _at(Vector3(11.98, 1.4, -40.2), Vector3.LEFT), null)
	s1.lines = PackedStringArray(["One."])
	var s2 := _switch(b, "West", _at(Vector3(-11.98, 1.4, -49.6), Vector3.RIGHT), null)
	s2.lines = PackedStringArray(["Another."])
	var door := _door(b, "WardDoor", Vector3(0, 1.3, -58.0), Vector3(2.0, 2.6, 0.3))
	var br := Breaker.new()
	br.switches.append(s1)
	br.switches.append(s2)
	br.opens.append(door)
	br.lines = PackedStringArray(["A door, somewhere ahead."])
	br.left_lines = PackedStringArray(["Two switches. One on each side of the ward."])
	_own(b, br, "WardPower")
	_safe(b, Vector3(1.5, 0, -44.9), {"radius": 2.3, "height": 3.4, "lines": ["It stopped at the edge. It does not walk into a light you are standing in."]})
	var wake := _zone(b, "Wake", Vector3(0, 1.5, -30.8), Vector3(23, 3, 1.0))
	var ends := _zone(b, "Ends", Vector3(0, 1.5, -61.4), Vector3(18, 3, 1.0))
	_lodger(b, Vector3(3.4, 0, -25.6), 0.0, wake, ends, ["That was not a coat.", "It only walks while your eyes are shut."], ["It will not come in here. They will not have it."])
	_liar(b, Vector3(10.4, 0, -33.0), {"bite_lines": ["It was pretending."]})
	_liar(b, Vector3(-10.8, 0, -44.6), {"found_lines": ["It was pretending. It is dead of being seen."]})
	_name(b, "THE NIGHT NURSE", Vector3(6.0, 1.6, -57.58), N)


func _lights_day_room() -> void:
	var d := _group("DayRoom")
	var c := Vector3(0, 0, -70.4)                 # z -82.4 to -58.4
	_room(d, c, Vector3(24, 5.5, 24), "tiles", "slabs", "ceiling", {"s": [0, 2.0, 2.6], "n": [0, 2.0, 2.6]}, 0.2, 0.5)
	for x in [-6.5, 6.5]:
		for z in [-6.0, 6.0]:
			_prop(d, "column", c + Vector3(x, 0, z), 0, {"length": 5.5})
	for p in [Vector3(-7, 0, 0), Vector3(7, 0, 0)]:
		_prop(d, "brazier", c + p, 0, {"light_energy": 2.4, "light_range": 9.0})
	for p in [Vector3(0, 4.6, -7), Vector3(0, 4.6, 7)]:
		_lamp(d, c + p, COLD, 1.5, 11.0)
	for p in [[-10.5, -3.0, FACE_E], [-10.5, 3.0, FACE_E], [10.5, -3.0, FACE_W], [10.5, 3.0, FACE_W]]:
		_prop(d, "chair", c + Vector3(p[0], 0, p[1]), p[2])
	var gate := _door(d, "WayIn", c + Vector3(0, 1.3, 12.4), Vector3(2.0, 2.6, 0.3), true)
	var out := _door(d, "WayOut", c + Vector3(0, 1.3, -12.4), Vector3(2.0, 2.6, 0.3))
	var spots := [c + Vector3(-9, 0, -9), c + Vector3(9, 0, -9), c + Vector3(0, 0, -9.5), c + Vector3(-9.5, 0, 6), c + Vector3(9.5, 0, 6)]
	var one := _fight(d, "Patients", ["stitched_believer", "stitched_believer", "stitched_believer", "stitched_believer"], spots, c + Vector3(0, 1.5, 6), Vector3(22, 3, 1.5), [gate], [], 1)
	one.lines = PackedStringArray(["The patients. They sewed their eyes shut, and now nothing you do is real to them.", "Blink. While the picture lasts, it is."])
	one.checkpoint = false
	var two := _fight(d, "Relatives", ["twins", "stitched_fast", "stitched_fast", "stitched_ranged"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [out], 2)
	two.lines = PackedStringArray(["Five of one man. Only one of him leaves a mark on your eyes."])
	two.first_delay = 1.8
	one.cleared.connect(two.start, CONNECT_PERSIST)
	var q := _say(d, "Rule", c + Vector3(0, 1.5, 9), Vector3(22, 3, 1), [])
	q.note = "{blink}  THEN SHOOT     THEY ONLY FEEL IT IN THE AFTERIMAGE"


func _lights_roll_call() -> void:
	var r := _group("RollCall")
	var c := Vector3(0, 0, -91.2)                 # z -99.2 to -83.2
	_room(r, c, Vector3(16, 4, 16), "tiles", "slabs", "ceiling", {"s": [0, 2.0, 2.6], "n": [0, 2.0, 2.6]}, 0.0, 0.2)
	_safe(r, c, {"radius": 2.8, "height": 4.0, "energy": 5.0, "checkpoint": true})
	for p in [Vector3(-6, 3.0, -6), Vector3(6, 3.0, 6), Vector3(-6, 3.0, 6), Vector3(6, 3.0, -6)]:
		_lamp(r, c + p, COLD, 0.55, 6.5)
	var out := _door(r, "RollOut", c + Vector3(0, 1.3, -8.4), Vector3(2.0, 2.6, 0.3))
	var call_ := RollCall.new()
	call_.position = c
	call_.round_lines = PackedStringArray(["Him. He is not on your eyes at all.", "Him again. He moved while you were not looking. They all did.", "He got up."])
	call_.wrong_lines = PackedStringArray(["No. That one was always here.", "Look for the chair that is empty when you blink."])
	call_.opens.append(out)
	_own(r, call_, "RollCall")
	_say(r, "Nine", c + Vector3(0, 1.5, 6.6), Vector3(14, 3, 1.5), ["Nine patients. The book says eight.", "Shut your eyes, look again, and find the one who is not there."])


func _lights_drop() -> void:
	var d := _group("Drop")
	_block(d, "Edge", Vector3(0, -0.5, -101.8), Vector3(8, 1, 4.4), "slabs", 0.2)
	_safe(d, Vector3(0, 0, -101.4), {"radius": 1.9, "height": 3.6, "lines": ["The rest of the ward fell in. The beams held."]})
	var beam := func(a: Vector3, b: Vector3, wide := 1.25) -> void:
		var along := b - a
		var size := Vector3(absf(along.x) + wide, 0.5, wide) if absf(along.x) > absf(along.z) else Vector3(wide, 0.5, absf(along.z) + wide)
		_block(d, "Beam", (a + b) * 0.5 + Vector3(0, -0.25, 0), size, "rust")
	beam.call(Vector3(0, 0, -104.4), Vector3(0, 0, -112))
	beam.call(Vector3(0, 0, -112), Vector3(9, 0, -112))
	beam.call(Vector3(0, 0, -112), Vector3(-6, 0, -112))                 # goes nowhere
	beam.call(Vector3(9, 0, -112), Vector3(9, 0, -118))
	_block(d, "Island", Vector3(9, -0.5, -121.2), Vector3(5, 1, 5), "slabs", 0.2)
	_safe(d, Vector3(9, 0, -121.2), {"radius": 2.0, "height": 3.6})
	# One stretch has no beams at all, except on your eyes.
	for i in 5:
		_after(d, Vector3(5.4 - 2.1 * i, -0.15, -121.2), Vector3(2.0, 0.3, 2.2))
	_block(d, "Island2", Vector3(-5.6, -0.5, -121.2), Vector3(4, 1, 4), "slabs", 0.2)
	beam.call(Vector3(-5.6, 0, -123.4), Vector3(-5.6, 0, -130))
	beam.call(Vector3(-5.6, 0, -130), Vector3(-14, 0, -130))             # nor does this
	beam.call(Vector3(-5.6, 0, -130), Vector3(1.0, 0, -130))
	beam.call(Vector3(1.0, 0, -130), Vector3(1.0, 0, -137))
	_block(d, "FarEdge", Vector3(0, -0.5, -140.7), Vector3(8, 1, 5.8), "slabs", 0.2)
	_safe(d, Vector3(0, 0, -141.0), {"radius": 1.9, "height": 3.6})
	_figure(d, "stand", Vector3(-6.4, 0, -112), FACE_E, {"faces_you": true})
	_figure(d, "crouch", Vector3(-14.4, 0, -130), FACE_E, {"faces_you": true})
	_fall(d, Vector3(0, -9, -111), Vector3(70, 3, 17), Vector3(0, 1, -101.4), 0.0, ["You fall. Nobody saw it, so it did not happen."])
	_fall(d, Vector3(0, -9, -126), Vector3(70, 3, 13), Vector3(9, 1, -121.2), FACE_E)
	_fall(d, Vector3(0, -9, -138), Vector3(70, 3, 11), Vector3(-5.6, 1, -121.2), 0.0)
	var wake := _zone(d, "WakeAgain", Vector3(0, 1.5, -105.6), Vector3(3, 3, 0.8))
	var ends := _zone(d, "EndsHere", Vector3(0, 1.5, -174.0), Vector3(3, 3, 1.0))
	_lodger(d, Vector3(3.2, 0, -100.4), FACE_W, wake, ends, ["It is behind you. It goes where you went."], ["The door is iron. You hear it stop on the other side, and wait."])


# Walls that are only there while you look, and it is behind you.
func _lights_walls() -> void:
	var w := _group("Walls")
	var c := Vector3(0, 0, -159.2)                # z -174.4 to -144.0
	_room(w, c, Vector3(5, 3.2, 30.4), "tiles", "slabs", "ceiling", {"s": [0, 2.4, 2.8], "n": [0, 2.0, 2.6]}, 0.0, 0.5)
	for z in [-150.0, -156.6, -163.2]:
		_lid_wall(w, Vector3(0, 1.6, z), Vector3(5.0, 3.2, 0.5), "tiles", 0.5)
	_say(w, "WallSaid", Vector3(0, 1.5, -147.6), Vector3(4.8, 3, 1.2), ["A wall. It is only there because you are looking at it."])
	_say(w, "WallSaid2", Vector3(0, 1.5, -154.2), Vector3(4.8, 3, 1.2), ["Another. You will have to blink again. So will it be."])
	_safe(w, Vector3(0, 0, -169.6), {"radius": 2.1, "height": 3.2})
	_figure(w, "slump", Vector3(-2.3, 0, -153.0), FACE_E, {"who": "prisoner"})
	_figure(w, "slump", Vector3(2.3, 0, -160.0), FACE_W, {"who": "prisoner"})


func _lights_theatre() -> void:
	var t := _group("Theatre")
	var c := Vector3(0, 0, -189.2)                # z -203.2 to -175.2
	_room(t, c, Vector3(28, 7, 28), "tiles", "slabs", "ceiling", {"s": [0, 2.0, 2.6], "n": [0, 2.0, 2.6]}, 0.4, 0.6)
	for x in [-7.5, 7.5]:
		for z in [-7.0, 7.0]:
			_prop(t, "column", c + Vector3(x, 0, z), 0, {"length": 7.0})
	_prop(t, "table", c, 0.0)
	_lamp(t, c + Vector3(0, 5.0, 0), Color(0.8, 0.9, 1.0), 3.4, 16.0)
	for p in [Vector3(-12, 3.5, -12), Vector3(12, 3.5, -12), Vector3(-12, 3.5, 12), Vector3(12, 3.5, 12)]:
		_lamp(t, c + p, Color(1.0, 0.45, 0.3), 1.3, 9.0)
	for s in [-1, 1]:
		for i in 4:
			_figure(t, "sit", c + Vector3(s * 13.0, 0.0, -7.5 + i * 5.0), -s * PI * 0.5, {"who": "prisoner"})
			_prop(t, "chair", c + Vector3(s * 13.0, 0, -7.5 + i * 5.0), -s * PI * 0.5)
	var gate := _door(t, "TheatreIn", c + Vector3(0, 1.3, 14.4), Vector3(2.0, 2.6, 0.3), true)
	var out := _door(t, "TheatreOut", c + Vector3(0, 1.3, -14.4), Vector3(2.0, 2.6, 0.3))
	_liar(t, c + Vector3(-10.5, 0, 9.5))
	_liar(t, c + Vector3(10.5, 0, 9.5), {"honest": true})
	_liar(t, c + Vector3(-10.5, 0, -10.5), {"honest": true})
	_liar(t, c + Vector3(10.5, 0, -10.5))
	_checkpoint(t, c + Vector3(0, 1, 12.6), Vector3(4, 2, 1))
	var spots := [c + Vector3(-9, 0, -4), c + Vector3(9, 0, -4), c + Vector3(0, 0, -11), c + Vector3(-11, 0, 4), c + Vector3(11, 0, 4)]
	var one := _fight(t, "Surgeons", ["stitched_believer", "stitched_believer", "stitched_ranged", "unseen_fast", "unseen_fast"], spots, c + Vector3(0, 1.5, 9), Vector3(20, 3, 1.5), [gate], [], 1)
	one.lines = PackedStringArray(["The operating theatre. Full house. None of them can see you."])
	one.checkpoint = false
	var two := _fight(t, "TheTall", ["stitched_bound", "twins", "stitched_ranged", "stitched_ranged"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [], 2)
	two.checkpoint = false
	two.first_delay = 1.6
	var three := _fight(t, "Matinee", ["twins", "twins", "stitched_fast", "stitched_fast", "stitched_bound"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [out], 2)
	three.lines = PackedStringArray(["They want an encore."])
	three.first_delay = 1.6
	one.cleared.connect(two.start, CONNECT_PERSIST)
	two.cleared.connect(three.start, CONNECT_PERSIST)
	# The lift.
	var l := Vector3(0, 0, -206.6)                # z -209.2 to -204.0
	_room(t, l, Vector3(3.6, 3.0, 5.2), "steel", "plate", "steel", {"s": [0, 2.0, 2.6]})
	_safe(t, l, {"radius": 1.6, "height": 3.0, "checkpoint": false})
	_figure(t, "stand", l + Vector3(1.3, 0, -2.2), 0.0, {"faces_you": true, "lines": ["Do not look round."], "heard_at": 6.0})
	_exit(t, l + Vector3(0, 1.5, -1.4), Vector3(3.4, 3, 1.0), "lights_out", ["The Wheel blinked once, nine years ago. The doors shut, and you count who got out.", "Two."])


# ── THE OTHER HOUSE ──────────────────────────────────────────────────────────

func _other_house() -> void:
	_level("THE OTHER HOUSE", ["Your kitchen. The light is on.", "You turned it off when you left. You always do."], -1,
		Vector3(0, 1, 2.6), Color(0.6, 0.5, 0.42), 0.05, Color(0.0, 0.0, 0.0), 0.004)
	root.black = true
	_other_kitchen()
	_other_bedroom()
	_other_dining()
	_other_nine()
	_other_table()


func _other_kitchen() -> void:
	var k := _group("Kitchen")
	_room(k, Vector3.ZERO, Vector3(8, 3, 8), "plaster", "wood", "ceiling", {"n": [0, 1.6, 2.4]})
	_prop(k, "table", Vector3(0, 0, -0.6))
	_prop(k, "chair", Vector3(0, 0, 0.6), PI)
	_prop(k, "chair", Vector3(0, 0, -1.8), N)
	_figure(k, "sit", Vector3(0, 0, -1.75), N, {"lines": ["It was sitting there the whole time."], "heard_at": 6.0})
	_prop(k, "candle", Vector3(0.4, 0.8, -0.6), 0, {"light_energy": 0.8})
	_lamp(k, Vector3(0, 2.5, 0.4), WARM, 2.2, 8.0)
	_prop(k, "bottle_rack", Vector3(-3.6, 0, 1.0), FACE_E)
	_prop(k, "barrel", Vector3(3.4, 0, -3.3))
	_prop(k, "portrait", Vector3(3.97, 1.7, 0.6), FACE_W)
	_gaze(k, "Plates", Vector3(0, 0.95, -0.9), ["Two plates. You have only ever put out one."], 0.6, 4.0)
	# A hall with nothing in it but its two ends. There is a door halfway, for those who blink.
	var h := Vector3(0, 0, -12.0)                 # z -19.2 to -4.8
	_room(k, h, Vector3(3.2, 3, 14.4), "plaster", "wood", "ceiling", {"s": [0, 1.6, 2.4], "e": [3.0, 1.6, 2.4], "w": [-4.0, 1.6, 2.4]})
	_lamp(k, h + Vector3(0, 2.6, 4), WARM, 1.6, 6.5)
	_lamp(k, h + Vector3(0, 2.6, -4), WARM, 1.2, 6.5)
	_prop(k, "portrait", h + Vector3(0, 1.7, -7.17), N)
	_prop(k, "portrait", h + Vector3(-1.57, 1.7, 2.0), FACE_E)
	_lid_wall(k, Vector3(1.9, 1.2, -9.0), Vector3(0.62, 2.4, 1.6), "plaster")
	_lid_wall(k, Vector3(-1.9, 1.2, -16.0), Vector3(0.62, 2.4, 1.6), "plaster")
	_say(k, "NoDoors", Vector3(0, 1.5, -13.0), Vector3(3, 3, 1.2), ["Your hall. The bedroom was on the right.", "There is no door. You are looking too hard."])
	_figure(k, "walk", Vector3(0, 0, -18.0), N, {"faces_you": true, "shy": 5.0})
	# On the left: the cupboard, and somebody's bed in it.
	var u := Vector3(-4.2, 0, -16.0)
	_room(k, u, Vector3(3.6, 2.6, 3.6), "wood", "wood", "ceiling", {"e": [0, 1.6, 2.4]})
	_prop(k, "bed", u + Vector3(-1.0, 0, 0), N)
	_prop(k, "candle", u + Vector3(0.9, 0, -1.4), 0, {"light_energy": 0.9})
	_figure(k, "lie", u + Vector3(-1.0, 0.5, 0), N, {"who": "prisoner"})
	_gaze(k, "Nest", u + Vector3(-1.0, 0.6, 0), ["A room you did not know you had. Somebody has slept in it for nine years."], 0.9, 4.0)
	_liar(k, u + Vector3(1.0, 0, 1.1), {"honest": true})


func _other_bedroom() -> void:
	var b := _group("Bedroom")
	var c := Vector3(6.1, 0, -9.0)                # x 2.4 to 9.8, z -12.6 to -5.4
	_room(b, c, Vector3(7.4, 3, 7.2), "plaster", "wood", "ceiling", {"w": [0, 1.6, 2.4], "n": [1.4, 1.6, 2.4]})
	_prop(b, "bed", c + Vector3(1.6, 0, 1.6), PI)
	_prop(b, "chair", c + Vector3(0.1, 0, 1.4), FACE_E)
	_figure(b, "lean", c + Vector3(0.55, 0, 1.4), FACE_E, {"lines": ["Every night. That close."], "heard_at": 6.0})
	_lamp(b, c + Vector3(-1.5, 2.5, -1.5), WARM, 1.3, 7.0)
	_prop(b, "portrait", c + Vector3(3.67, 1.7, -1.4), FACE_W)
	_gaze(b, "Chair", c + Vector3(0.1, 0.7, 1.4), ["A chair, turned to face the bed. You do not own that chair."], 0.6, 4.5)
	_lid_wall(b, c + Vector3(1.4, 1.2, -4.0), Vector3(1.6, 2.4, 0.62), "plaster")
	# Inside the walls.
	var w := Vector3(7.5, 0, -20.0)               # z -26.6 to -13.4
	_room(b, w, Vector3(1.8, 3, 13.2), "wood", "wood", "wood", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]})
	_say(b, "InTheWalls", w + Vector3(0, 1.5, 4.5), Vector3(1.6, 3, 1), ["The space between your walls. It is worn smooth. Shoulder height, if you were taller."])
	_figure(b, "crouch", w + Vector3(0, 0, -3.5), N, {"faces_you": true, "shy": 2.6})
	_name(b, "THE LAST TENANT", w + Vector3(0.88, 1.6, 1.0), FACE_W)
	_checkpoint(b, w + Vector3(0, 1, -5.6), Vector3(1.6, 2, 0.8))


func _other_dining() -> void:
	var d := _group("Dining")
	var c := Vector3(7.5, 0, -36.4)               # z -45.4 to -27.4
	_room(d, c, Vector3(22, 4.5, 18), "plaster", "wood", "ceiling", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]}, 0.0, 0.2)
	for i in 3:
		_prop(d, "table", c + Vector3(-4.0 + i * 4.0, 0, 0))
		for s in [-1, 1]:
			_prop(d, "chair", c + Vector3(-4.0 + i * 4.0, 0, s * 1.3), N if s < 0 else PI)
			_figure(d, "sit", c + Vector3(-4.0 + i * 4.0, 0, s * 1.3), N if s < 0 else PI, {"who": "prisoner"})
	for p in [Vector3(-7, 3.8, -4), Vector3(7, 3.8, 4), Vector3(-7, 3.8, 4), Vector3(7, 3.8, -4)]:
		_lamp(d, c + p, WARM, 2.8, 12.0)
	var gate := _door(d, "DiningIn", c + Vector3(0, 1.2, 9.4), Vector3(1.6, 2.4, 0.3), true)
	var out := _door(d, "DiningOut", c + Vector3(0, 1.2, -9.4), Vector3(1.6, 2.4, 0.3))
	var spots := [c + Vector3(-8.5, 0, -5), c + Vector3(8.5, 0, -5), c + Vector3(0, 0, -6), c + Vector3(-8.5, 0, 4), c + Vector3(8.5, 0, 4)]
	var one := _fight(d, "Visitors", ["twins", "twins", "believer", "believer"], spots, c + Vector3(0, 1.5, 6.4), Vector3(20, 3, 1.4), [gate], [], 1)
	one.lines = PackedStringArray(["They came for you while you were out. They have been trying on your chairs."])
	one.checkpoint = false
	var two := _fight(d, "Overstayed", ["twins", "stitched_fast", "stitched_believer", "stitched_ranged", "unseen_believer", "unseen_believer"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [out], 2)
	two.lines = PackedStringArray(["Some of them you will have to look at twice."])
	two.first_delay = 1.6
	one.cleared.connect(two.start, CONNECT_PERSIST)
	# The pantry. Everything a man could want.
	var p := Vector3(7.5, 0, -51.0)               # z -55.8 to -46.2
	_room(d, p, Vector3(9, 3, 9.6), "wood", "wood", "ceiling", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]})
	_lamp(d, p + Vector3(0, 2.6, 0), WARM, 1.0, 7.0)
	for z in [-3.0, 0.0, 3.0]:
		_prop(d, "bottle_rack", p + Vector3(-4.2, 0, z), FACE_E)
		_prop(d, "bottle_rack", p + Vector3(4.2, 0, z), FACE_W)
	_say(d, "Pantry", p + Vector3(0, 1.5, 3.8), Vector3(8, 3, 1), ["The pantry. You never kept this much in it."])
	var ate := {"bite_lines": ["You never kept any of this in it."], "found_lines": ["One less mouth."]}
	_liar(d, p + Vector3(-2.6, 0, 1.6), ate)
	_liar(d, p + Vector3(2.4, 0, 0.6), ate)
	_liar(d, p + Vector3(-2.4, 0, -2.6))
	_liar(d, p + Vector3(2.8, 0, -3.0), {"honest": true})


# A year every few steps, and every year it stood a little nearer.
func _other_nine() -> void:
	var y := _group("NineYears")
	var c := Vector3(7.5, 0, -75.6)               # z -94.6 to -56.6
	_room(y, c, Vector3(4.4, 3, 38), "plaster", "wood", "ceiling", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]})
	var poses := ["stand", "stand", "walk", "stand", "walk", "lean", "walk", "reach", "reach"]
	for i in 9:
		var s := -1.0 if i % 2 else 1.0
		_figure(y, poses[i], c + Vector3(s * (1.7 - i * 0.06), 0, 15.5 - i * 3.9), -s * PI * 0.5, {"faces_you": true})
	_lamp(y, c + Vector3(0, 2.6, 17.5), WARM, 1.2, 6.0)
	_safe(y, c + Vector3(0, 0, 3.0), {"radius": 1.9, "height": 3.0, "burns": 14.0, "lines": ["This bulb has been going for nine years. It has had enough."]})
	_lid_wall(y, c + Vector3(0, 1.5, 9.5), Vector3(4.4, 3.0, 0.5), "plaster")
	_lid_wall(y, c + Vector3(0, 1.5, -5.0), Vector3(4.4, 3.0, 0.5), "plaster")
	_lid_wall(y, c + Vector3(0, 1.5, -12.0), Vector3(4.4, 3.0, 0.5), "plaster")
	_say(y, "First", c + Vector3(0, 1.5, 16.0), Vector3(4, 3, 1), ["The hall again. It is longer than your house."])
	_say(y, "Half", c + Vector3(0, 1.5, 6.5), Vector3(4, 3, 1), ["You were never hiding alone."])
	_say(y, "Late", c + Vector3(0, 1.5, -8.0), Vector3(4, 3, 1), ["Nine years, and it never once touched you. Ask yourself why."])
	var wake := _zone(y, "WakeHere", c + Vector3(0, 1.5, 13.2), Vector3(4.2, 3, 1.0))
	var ends := _zone(y, "EndsThere", c + Vector3(0, 1.5, -18.0), Vector3(4.2, 3, 1.0))
	_lodger(y, c + Vector3(3.5, 0, 20.6), -0.9, wake, ends, ["It is up."], ["It stopped. It is letting them have you first."])
	# Those who followed it here.
	var r := Vector3(7.5, 0, -106.4)              # z -117.4 to -95.4
	_room(y, r, Vector3(24, 5.5, 22), "dark_brick", "slabs", "ceiling", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]}, 0.4, 0.4)
	for x in [-7.0, 7.0]:
		for z in [-5.5, 5.5]:
			_prop(y, "column", r + Vector3(x, 0, z), 0, {"length": 5.5})
	_prop(y, "brazier", r + Vector3(-3.5, 0, 0), 0, {"light_energy": 2.6, "light_range": 10.0})
	_prop(y, "brazier", r + Vector3(3.5, 0, 0), 0, {"light_energy": 2.6, "light_range": 10.0})
	for p in [Vector3(-10, 3.8, -8), Vector3(10, 3.8, 8), Vector3(10, 3.8, -8), Vector3(-10, 3.8, 8)]:
		_lamp(y, r + p, COLD, 1.8, 11.0)
	_checkpoint(y, r + Vector3(0, 1, 9.6), Vector3(4, 2, 1))
	var gate := _door(y, "CellarIn", r + Vector3(0, 1.2, 11.4), Vector3(1.6, 2.4, 0.3), true)
	var out := _door(y, "CellarOut", r + Vector3(0, 1.2, -11.4), Vector3(1.6, 2.4, 0.3))
	var spots := [r + Vector3(-9, 0, -7), r + Vector3(9, 0, -7), r + Vector3(0, 0, -8), r + Vector3(-9.5, 0, 3), r + Vector3(9.5, 0, 3)]
	var one := _fight(y, "Guards", ["unseen_believer", "stitched_believer", "unseen_fast", "stitched_fast", "unseen_ranged"], spots, r + Vector3(0, 1.5, 7), Vector3(22, 3, 1.4), [gate], [], 1)
	one.lines = PackedStringArray(["The Wheel sent them for you. Nobody told them there were two."])
	one.checkpoint = false
	var two := _fight(y, "Everybody", ["twins", "stitched_bound", "unseen_bound", "twins", "stitched_ranged", "unseen_fast"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [out], 2)
	two.first_delay = 1.6
	two.lines = PackedStringArray(["Your cellar was never this full."])
	one.cleared.connect(two.start, CONNECT_PERSIST)


func _other_table() -> void:
	var t := _group("Table")
	var c := Vector3(7.5, 0, -122.6)              # z -127.0 to -118.2
	_room(t, c, Vector3(8, 3, 8.8), "plaster", "wood", "ceiling", {"s": [0, 1.6, 2.4], "n": [0, 1.6, 2.4]}, 0.3, 0.2)
	_prop(t, "table", c)
	_prop(t, "chair", c + Vector3(0, 0, 1.2), PI)
	_prop(t, "chair", c + Vector3(0, 0, -1.25), N)
	_prop(t, "candle", c + Vector3(0.4, 0.8, 0), 0, {"light_energy": 0.7})
	_prop(t, "bottle_rack", c + Vector3(-3.6, 0, 1.0), FACE_E)
	_prop(t, "portrait", c + Vector3(3.97, 1.7, 0.6), FACE_W)
	var bulb := _lamp(t, c + Vector3(0, 2.4, 0), WARM, 1.5, 6.0)
	bulb.name = "OverTheTable"
	var out := _door(t, "KitchenOut", c + Vector3(0, 1.2, -4.8), Vector3(1.6, 2.4, 0.3))
	var pact := Pact.new()
	pact.position = c
	pact.lines = PackedStringArray(["Your kitchen. It is in its own chair. It has been waiting for you to sit down.", "It has had nine years to hurt you. Shut your eyes, and keep them shut."])
	pact.hold_lines = PackedStringArray(["It got up. Again.", "It is next to you. Once more. All the way."])
	pact.flinch_lines = PackedStringArray(["Not yet. Until they open by themselves.", "You keep looking. It cannot tell you anything while you look."])
	pact.last_lines = PackedStringArray(["\"I only walk when an eye is shut,\" it says, in your ear. \"There is one that never shuts.\"", "\"Make it blink.\""])
	pact.opens.append(out)
	_own(t, pact, "Pact")
	var q := _say(t, "Hold", c + Vector3(0, 1.5, 2.8), Vector3(7, 3, 1), [])
	q.note = "HOLD  {blink}     UNTIL THEY OPEN BY THEMSELVES"
	_checkpoint(t, c + Vector3(0, 1, 3.8), Vector3(3, 2, 0.8))
	# The yard, and a field that is not there.
	_block(t, "Yard", c + Vector3(0, -0.25, -13.0), Vector3(5, 0.5, 17.2), "slabs", 0.1)
	_lamp(t, c + Vector3(0, 2.6, -7.0), WARM, 1.2, 6.0)
	_figure(t, "stand", c + Vector3(0, 0, -19.6), PI, {})
	_fall(t, c + Vector3(0, -9, -13), Vector3(60, 3, 30), c + Vector3(0, 1, -7), 0.0)
	_exit(t, c + Vector3(0, 1.5, -17.0), Vector3(5, 3, 1.0), "other_house", ["It is already walking. Up, like you.", "Every time the kid on the stairs blinks, it is one step nearer."])
