extends Node
# Lays out the story levels once, as ordinary scenes made of kit pieces (scripts/kit). From then on
# they are edited in the editor: running this again OVERWRITES the level you name.
#   godot --headless --path . res://tools/make_story_levels.tscn -- cellar hooks corridor ...

const DIR := "res://scenes/story/"
const NEXT := {
	"cellar": "hooks", "hooks": "corridor", "corridor": "rooms", "rooms": "lights_out", "lights_out": "abattoir", "abattoir": "mansion",
	"mansion": "breach", "breach": "blind_spot", "blind_spot": "other_house", "other_house": "stairway", "stairway": "plaza",
}
const TRIM := true            # rooms get skirting, cornices, door frames (KitTrim); false = bare boxes
const N := 0.0               # yaw of something facing +Z, -Z, +X, -X
const FACE_N := PI
const FACE_E := PI * 0.5
const FACE_W := -PI * 0.5

var root: StoryLevel


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_make_grade()
	for id in OS.get_cmdline_user_args():
		if has_method("_" + id):
			call("_" + id)
			_save(id)
	get_tree().quit()


# ── The levels ───────────────────────────────────────────────────────────────

func _cellar() -> void:
	_level("THE CELLAR", ["Nobody leaves Hell. They rebuilt the place to make sure of it.", "So make them open it."], 0,
		Vector3(0, 1, 1), Color(0.5, 0.4, 0.36), 1.1, Color(0.05, 0.025, 0.02), 0.02)
	var f := 0.35
	# The first room: stairs up behind you, the cellar ahead.
	var a := _group("FirstRoom")
	_room(a, Vector3(0, 0, 0), Vector3(10, 3.6, 12), "brick", "slabs", "ceiling", {"n": [0, 2.4, 2.8], "s": [0, 2.4, 3.6]}, f)
	for s in [-1, 1]:
		_prop(a, "torch", Vector3(s * 4.95, 2.4, -1), FACE_E if s < 0 else FACE_W, {"light_energy": 4.5})
		_prop(a, "barrel", Vector3(s * 4.2, 0, -4.8))
	_prop(a, "barrel", Vector3(3.1, 0, -5.2))
	_prop(a, "sack", Vector3(-3.2, 0, -5.0))
	_prop(a, "bottle_rack", Vector3(-4.6, 0, 3.2), FACE_E)
	_gaze(a, "Jars", Vector3(-4.6, 1.2, 3.2), ["Jars, and a date on every one. The day each of them died.", "One has no date. They have been saving it for you."], 0.9, 4.0)
	# Up the stairs, through the door, and back into the cellar.
	_stairs(a, Vector3(0, 0, 6.4), FACE_N, 5.6, 3.0, 2.4)
	for s in [-1, 1]:
		_block(a, "StairWall%d" % s, Vector3(s * 1.4, 3.0, 10.4), Vector3(0.4, 7.0, 8.0), "brick", f)
	_block(a, "Landing", Vector3(0, 2.75, 13.2), Vector3(2.4, 0.5, 2.4), "slabs")
	_block(a, "StairCeiling", Vector3(0, 6.5, 10.4), Vector3(3.2, 0.4, 8.0), "ceiling")
	_block(a, "StairHead", Vector3(0, 5.0, 6.2), Vector3(3.2, 3.0, 0.4), "brick", f)
	_block(a, "StairBack", Vector3(0, 4.5, 14.6), Vector3(3.2, 4.0, 0.4), "black")
	_lamp(a, Vector3(0, 5.2, 11.6), Color(0.6, 0.72, 1.0), 1.6, 7.0)
	var up := _portal(a, "UpstairsDoor", Vector3(0, 3.0, 13.0), FACE_N, Vector2(2.4, 3.0))

	# Aisles of shelves.
	var b := _group("Shelves")
	_room(b, Vector3(0, 0, -15.8), Vector3(16, 3.6, 18), "brick", "slabs", "ceiling", {"s": [0, 2.4, 2.8], "n": [5, 2.4, 2.8], "w": [-4, 2.4, 3.0]}, f, 0.2)
	for x in [-4.2, 0.0, 4.2]:
		for z in [-12.4, -15.6, -20.6]:
			_prop(b, "bottle_rack", Vector3(x, 0, z), FACE_E)
	_prop(b, "arch", Vector3(0, 2.6, -10.2), N, {"length": 3.6})
	_prop(b, "arch", Vector3(0, 2.6, -18.0), N, {"length": 3.6})
	for p in [[-7.95, -10.0, FACE_E], [7.95, -13.0, FACE_W], [7.95, -21.0, FACE_W], [-7.95, -15.0, FACE_E]]:
		_prop(b, "torch", Vector3(p[0], 2.4, p[1]), p[2], {"light_energy": 4.5})
	for p in [Vector3(-7.2, 0, -8), Vector3(7.2, 0, -8.2), Vector3(6.2, 0, -8), Vector3(-7.2, 0, -24)]:
		_prop(b, "barrel", p)
	_niche(b, Vector3(-8.4, 0, -19.8), FACE_E, Vector2(2.4, 3.0))
	var cup := _portal(b, "CupboardDoor", Vector3(-8.1, 0, -19.8), FACE_E, Vector2(2.4, 3.0))
	_pair(up, cup)
	_say(b, "BackAgain", Vector3(-6.6, 1.5, -19.8), Vector3(1.0, 3, 2.4), ["You climbed the stairs. This is still the cellar.", "They have moved the way out. The only road left goes down."])
	var to_table := _door(b, "TableDoor", Vector3(5, 1.4, -25.2), Vector3(2.4, 2.8, 0.3))
	_fight(b, "FirstBelievers", ["believer", "believer", "believer", "frenzied"], [Vector3(-2, 0, -23), Vector3(2, 0, -23), Vector3(-6.5, 0, -13), Vector3(6.5, 0, -17)],
		Vector3(0, 1.5, -9.2), Vector3(15, 3, 2), [], [to_table], 1)

	# The table laid for three.
	var c := _group("Table")
	_room(c, Vector3(5, 0, -32.6), Vector3(12, 3.6, 14), "brick", "slabs", "ceiling", {"s": [0, 2.4, 2.8], "n": [0, 3.0, 3.0], "e": [1.6, 2.0, 2.4]}, 0.6, 0.4)
	_prop(c, "table", Vector3(5, 0, -32))
	for p in [[Vector3(3.2, 0, -32), FACE_E], [Vector3(6.8, 0, -32), FACE_W], [Vector3(5, 0, -33.3), N]]:
		_prop(c, "chair", p[0], p[1])
	for x in [4.2, 5.0, 5.8]:
		_block(c, "Plate", Vector3(x, 0.88, -32), Vector3(0.3, 0.03, 0.3), "bone", 0, 0, false)
	_prop(c, "candle", Vector3(5, 0.86, -31.7), 0, {"light_energy": 1.8, "light_range": 7.0})
	_gaze(c, "Plates", Vector3(5, 0.95, -32), ["They eat here, while they dig toward your house.", "They were close."], 0.8, 3.6)
	for s in [-1, 1]:
		_prop(c, "torch", Vector3(5 + s * 5.95, 2.4, -36), FACE_E if s < 0 else FACE_W, {"light_energy": 4.5})
		_prop(c, "barrel", Vector3(5 + s * 5.2, 0, -26.6))
	_prop(c, "figure", Vector3(1.2, 3.6, -28.0), 0.4, {"length": 0.7})
	var down := _door(c, "DarkDoor", Vector3(5, 1.5, -40.0), Vector3(3.0, 3.0, 0.3))
	_fight(c, "Guests", ["believer", "fast", "believer", "fast", "believer"], [Vector3(1, 0, -38), Vector3(9, 0, -38), Vector3(10, 0, -29)],
		Vector3(5, 1.5, -29.2), Vector3(11, 3, 1.5), [to_table], [down], 1)

	_cellar_dig()

	# Down. Three times past the same lamp before the dark lets you through.
	var d := _group("Down")
	var run := 6.0
	var drop := 3.4
	var tilt := atan2(drop, run)
	var mid := Vector3(5, -drop * 2.5, -40.4 - run * 2.5)
	for i in 5:
		_stairs(d, Vector3(5, -drop * (i + 1), -40.4 - run * (i + 1)), FACE_N, run, drop, 3.0)
		_lamp(d, Vector3(5, -drop * (i + 0.5) + 2.7, -40.4 - run * (i + 0.5)), Color(1.0, 0.55, 0.3), 2.6, 6.5)
	for s in [-1, 1]:
		_block(d, "SideWall%d" % s, mid + Vector3(s * 1.7, 1.8, 0), Vector3(0.4, drop * 5 + 6.0, run * 5 + 0.2), "dark_brick")
	var roof := _block(d, "Roof", mid + Vector3(0, 3.6, 0), Vector3(3.4, 0.4, run * 5 / cos(tilt) + 0.4), "ceiling")
	roof.rotation.x = -tilt
	# Two invisible portals, as wide and tall as the stairwell, two flights apart: going down
	# through the lower one comes out of the upper one, and each sees the other, so the stairs below
	# go on and on. After three times round the lower one is gone and the real bottom is there.
	var size := Vector2(3.2, 4.4)
	var loop := _portal(d, "Loop", Vector3(5, -drop * 3 - 0.4, -40.4 - run * 3), 0.0, size)
	var back := _portal(d, "LoopBack", Vector3(5, -drop - 0.4, -40.4 - run), FACE_N, size)   # two flights up
	_pair(loop, back)
	loop.recursive = true
	back.recursive = true
	loop.max_crossings = 3
	loop.lines = PackedStringArray(["The same step, worn in the same place.", "You could go back up and hide. You have tried hiding.", "Keep going. The Wheel is at the far end of this."])
	var e := _group("Bottom")
	var by := -drop * 5
	var bz := -40.4 - run * 5
	_room(e, Vector3(5, by, bz - 4.4), Vector3(6, 3.4, 8), "brick", "slabs", "ceiling", {"s": [0, 3.0, 3.4], "n": [0, 2.0, 2.6]}, 1.0, 0.8)
	_block(e, "Dark", Vector3(5, by + 1.3, bz - 10.2), Vector3(2.4, 2.8, 0.3), "black")
	_block(e, "Sill", Vector3(5, by - 0.25, bz - 9.6), Vector3(2.4, 0.5, 1.6), "tiles")
	_prop(e, "figure", Vector3(3.2, by + 3.4, bz - 6.5), 0.3, {"length": 0.6})
	_lamp(e, Vector3(5, by + 2.6, bz - 7.2), Color(1.0, 0.25, 0.15), 2.5, 8.0)
	_exit(e, Vector3(5, by + 1.3, bz - 9.4), Vector3(2, 2.6, 0.8), "cellar", ["The believers get one promise: bring him back, and you can go.", "It is a lie. They will still shoot."])


# Off the table room: the tunnel they were digging toward his house. However far you walk, the end
# gets no nearer; at the end there is a crack, and wallpaper on the other side.
func _cellar_dig() -> void:
	var t := _group("Dig")
	var z := -31.0
	var x0 := 11.2
	var x1 := 35.0
	var mid := (x0 + x1) * 0.5
	var long := x1 - x0
	_block(t, "Floor", Vector3(mid, -0.25, z), Vector3(long, 0.5, 2.6), "slabs", 0.3, 0.2)
	_block(t, "Roof", Vector3(mid, 2.6, z), Vector3(long, 0.4, 2.6), "dark_brick", 0.3)
	for s in [-1, 1]:
		_block(t, "Side", Vector3(mid, 1.2, z + s * 1.3), Vector3(long, 2.4, 0.4), "dark_brick", 0.3, 0.2)
	# Shoring, every three metres, worse the further it goes.
	for i in 7:
		var x := x0 + 1.5 + i * 3.2
		for s in [-1, 1]:
			var post := _block(t, "Post", Vector3(x, 1.1, z + s * 0.95), Vector3(0.18, 2.2, 0.18), "wood", 0, 0, false)
			post.rotation.x = s * i * 0.02
		_block(t, "Beam", Vector3(x, 2.3, z), Vector3(0.2, 0.2, 2.2), "wood", 0, 0, false).rotation.x = i * 0.03
	_lamp(t, Vector3(x0 + 4, 2.0, z), Color(1.0, 0.6, 0.3), 1.6, 7.0)
	_lamp(t, Vector3(x1 - 3, 1.8, z), Color(1.0, 0.55, 0.3), 1.2, 6.0)
	_prop(t, "sack", Vector3(x0 + 7, 0, z + 0.8))
	_prop(t, "barrel", Vector3(x0 + 13, 0, z - 0.8))
	_lying(t, Vector3(x1 - 6, 0.1, z + 0.6))
	# A pick, worn down, left where the digging stopped.
	var pick := Node3D.new()
	pick.position = Vector3(x1 - 1.6, 0.06, z - 0.5)
	pick.rotation.y = 0.5
	_own(t, pick, "Pick")
	_block(pick, "Handle", Vector3(0, 0.04, 0), Vector3(0.9, 0.06, 0.06), "wood", 0, 0, false)
	_block(pick, "Head", Vector3(0.45, 0.06, 0), Vector3(0.08, 0.08, 0.5), "steel", 0, 0, false)
	# The end, and the crack in it. Behind: the wallpaper of the House.
	_sheet(t, "End", Transform3D(Basis(Vector3.UP, FACE_W), Vector3(x1 + 0.2, 1.2, z)), Vector2(2.6, 2.4), [Rect2(-0.12, -0.35, 0.24, 1.0)], "dark_brick")
	_block(t, "Paper", Vector3(x1 + 0.9, 1.3, z), Vector3(0.1, 2.0, 1.4), "plaster", 0, 0, false)
	_lamp(t, Vector3(x1 + 0.6, 1.6, z), Color(1.0, 0.85, 0.6), 0.8, 1.5)
	var crack := Marker3D.new()
	crack.position = Vector3(x1 + 0.2, 1.3, z)
	_own(t, crack, "Crack")
	_dolly(t, "NoNearer", Vector3(mid + 2, 1.2, z), Vector3(long - 6, 2.4, 2.2), crack, 0.6)
	_gaze(t, "Wallpaper", crack.position, ["Through the crack: wallpaper, and a lamp left on. Your hideout.", "They were one wall away from you."], 0.35, 3.0)
	_say(t, "Dug", Vector3(x0 + 1.5, 1.2, z), Vector3(1, 2.4, 2.2), ["A tunnel. They have been digging this for a long time."])


func _hooks() -> void:
	_level("THE HALL OF HOOKS", ["The ones who tried to follow you."], 1,
		Vector3(0, 1, 6), Color(0.5, 0.38, 0.34), 0.8, Color(0.05, 0.02, 0.018), 0.012)
	# A butcher's back room, cut in two by a wall with a larder in it. The larder is two metres deep.
	var a := _group("BackRoom")
	_room(a, Vector3(0, 0, 0), Vector3(12, 4, 18), "tiles", "tiles", "ceiling", {"n": [0, 2.4, 2.8]}, 0.4, 0.4)
	for s in [-1, 1]:
		_block(a, "Divider%d" % s, Vector3(s * 3.7, 2, -1), Vector3(4.6, 4, 3.4), "tiles")
	_block(a, "DividerTop", Vector3(0, 3.5, -1), Vector3(2.8, 1.0, 3.4), "tiles")
	for z in [0.75, -2.75]:
		for s in [-1, 1]:
			_block(a, "Frame", Vector3(s * 1.35, 1.5, z), Vector3(0.2, 3.0, 0.2), "wood")
		_block(a, "FrameTop", Vector3(0, 3.05, z), Vector3(2.9, 0.2, 0.2), "wood")
	var front := _portal(a, "LarderFront", Vector3(0, 0, 0.6), N, Vector2(2.5, 3.0))
	var back := _portal(a, "LarderBack", Vector3(0, 0, -2.6), FACE_N, Vector2(2.5, 3.0))
	_prop(a, "lamp", Vector3(0, 4, 4.5), 0, {"length": 0.6, "light_energy": 3.0, "light_range": 10.0})
	_prop(a, "lamp", Vector3(0, 4, -6), 0, {"length": 0.6, "light_energy": 2.4, "light_range": 9.0})
	for x in [-4.5, -3.0, 3.0, 4.5]:
		_prop(a, "side" if absf(x) > 4 else "hog", Vector3(x, 4, 3.0), x, {"length": 0.8})
	_prop(a, "table", Vector3(-4.2, 0, 6.5), FACE_E)
	_gaze(a, "Block", Vector3(-4.2, 0.9, 6.5), ["A shovel. A rope. A copy of your map.", "They got further than most."], 0.6, 3.5)
	_gaze(a, "Larder", Vector3(0, 1.5, 0.4), ["A larder. Two steps deep. You can hear it echo."], 1.0, 4.5)
	_say(a, "Smaller", Vector3(0, 1.5, -4.2), Vector3(4, 3, 1.0), ["All of that was inside a cupboard.", "They can put anything inside anything. It is how they hide the doors."])
	_block(a, "Dark", Vector3(0, 1.4, -11.2), Vector3(2.8, 3.0, 0.3), "black")
	_block(a, "Sill", Vector3(0, -0.25, -10.2), Vector3(2.8, 0.5, 1.8), "wood")
	_exit(a, Vector3(0, 1.4, -10.2), Vector3(2.2, 2.8, 0.8), "hooks", ["They never stopped writing to you. All of it is through that door."])

	# Inside it.
	var h := _group("GreatHall")
	var ox := 60.0
	_room(h, Vector3(ox, 0, 0), Vector3(26, 13, 60), "concrete", "tiles", "ceiling", {"s": [0, 2.5, 3.0], "n": [0, 2.5, 3.0], "w": [10, 3.0, 3.2], "e": [-10, 3.0, 3.2]}, 1.0, 1.0)
	_niche(h, Vector3(ox, 0, 30.4), FACE_N, Vector2(2.5, 3.0))
	_niche(h, Vector3(ox, 0, -30.4), N, Vector2(2.5, 3.0))
	_pair(front, _portal(h, "HallSouth", Vector3(ox, 0, 30.1), FACE_N, Vector2(2.5, 3.0)))
	_pair(back, _portal(h, "HallNorth", Vector3(ox, 0, -30.1), N, Vector2(2.5, 3.0)))
	# The second ambush drops off the hooks: its markers are made with the carcasses below.
	var f2 := _fight(h, "Ambush2", ["fast", "fast", "ranged", "believer", "fast"], [], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	f2.lines = PackedStringArray(["The hooks are moving. They were not all empty."])
	for i in 5:
		var z := 22.0 - i * 11.0
		for s in [-1, 1]:
			_prop(h, "column", Vector3(ox + s * 9, 0, z), 0, {"length": 13.0})
			if i % 2 == 0:
				_prop(h, "brazier", Vector3(ox + s * 6.8, 0, z), 0, {"light_energy": 4.0, "light_range": 15.0})
		_block(h, "Rail%d" % i, Vector3(ox, 9.0, z - 4), Vector3(26, 0.25, 0.25), "rust", 0, 0, false)
		for k in 5:
			if (i * 3 + k) % 4 != 1:
				var hung := Vector3(ox - 8 + k * 4, 9.0, z - 4)
				var length := 3.0 + (i * 2 + k) % 3
				var under: Node = h
				if HOOK_DROPS.has(Vector2i(i, k)):     # one of them comes down in the second ambush
					under = _marker(f2, hung - Vector3(0, length + 1.2, 0))
					hung = Vector3(0, length + 1.2, 0)
				_prop(under, ["hog", "side", "figure", "side", "hog"][(i + k) % 5], hung, k * 1.3, {"length": length})
	_lamp(h, Vector3(ox, 8, -20), Color(1.0, 0.4, 0.25), 3.0, 22.0)
	_hooks_hall_dress(h, ox)
	var out := _door(h, "WayOut", Vector3(ox, 1.5, -29.6), Vector3(2.8, 3.0, 0.3))
	var f1 := _fight(h, "Ambush1", ["believer", "believer", "fast", "believer"], [Vector3(ox - 10, 0, 12), Vector3(ox + 10, 0, 12), Vector3(ox, 0, 4)],
		Vector3(ox, 1.5, 19), Vector3(26, 3, 2), [], [], 0)
	f1.first_delay = 0.2
	f1.lines = PackedStringArray(["Two levers hold the far door: one down their tunnel, one under what is left of them."])
	var f3 := _fight(h, "Ambush3", ["bound", "frenzied", "frenzied", "ranged", "ranged", "believer"], [Vector3(ox, 0, -26), Vector3(ox - 8, 0, -27), Vector3(ox + 8, 0, -27), Vector3(ox - 12.4, 6.15, -16), Vector3(ox + 12.4, 6.15, -16)],
		Vector3.ZERO, Vector3.ZERO, [], [], 2)
	_checkpoint(h, Vector3(ox, 1.5, 26), Vector3(26, 3, 2))
	_gaze(h, "HungOne", Vector3(ox, 5.0, 18), ["Four words cut into every one of them.", "NOT THE ONE WHO LEFT."], 1.4, 14.0)
	# The staircase, scratched into the wall by someone who remembered it.
	for i in 9:
		_block(h, "Tread", Vector3(ox + 12.93, 0.5 + i * 0.5, 20.0 - i * 1.0), Vector3(0.05, 0.1, 1.0), "bone", 0, 0, false)
		_block(h, "Riser", Vector3(ox + 12.93, 0.25 + i * 0.5, 20.5 - i * 1.0), Vector3(0.05, 0.5, 0.1), "bone", 0, 0, false)
	_gaze(h, "Drawn", Vector3(ox + 12.9, 2.5, 16), ["Stairs, scratched into the wall step by step.", "Somebody here remembered the way up. They scratched it in so they would not forget."], 1.4, 8.0)
	var tumble := _hooks_tunnel(f2)
	var heap := _hooks_heap(f3)
	var br := Breaker.new()
	_own(h, br, "Breaker")
	br.switches.assign([tumble, heap])
	br.opens.assign([out])
	br.left_lines = PackedStringArray(["One lever left."])
	br.lines = PackedStringArray(["Somewhere at the far end, a door lifts."])


# The great hall above head height: arches from column to column, a gallery round the long walls
# with dark windows over it, iron across the ceiling, a gutter down the floor. Nothing solid.
# The carcasses (row, place on the rail) that come down in the hall's second ambush.
const HOOK_DROPS := [Vector2i(2, 0), Vector2i(2, 2), Vector2i(2, 4), Vector2i(3, 1), Vector2i(3, 3)]


func _hooks_hall_dress(h: Node, ox: float) -> void:
	var d := Node3D.new()
	_own(h, d, "Dressing")
	var zs := [22.0, 11.0, 0.0, -11.0, -22.0]
	for s in [-1, 1]:
		var x: float = ox + s * 9
		for i in zs.size() - 1:
			_prop(d, "vault", Vector3(x, 8.6, (zs[i] + zs[i + 1]) * 0.5), FACE_E, {"length": 4.6})
		for z in zs:                          # and across, from each column to its wall
			_prop(d, "vault", Vector3(x + s * 2.4, 9.6, z), N, {"length": 1.7})
		# The gallery: a ledge on corbels, a balustrade along it.
		var wx: float = ox + s * 12.4
		_block(d, "Gallery", Vector3(wx, 6.0, 0), Vector3(1.2, 0.3, 59.8), "concrete", 0.2, 0.3)     # the third ambush shoots from it
		_block(d, "GalleryRail", Vector3(wx - s * 0.55, 7.0, 0), Vector3(0.12, 0.1, 59.8), "rust", 0, 0, false)
		for k in 30:
			var z := -29.0 + k * 2.0
			_block(d, "Baluster", Vector3(wx - s * 0.55, 6.5, z), Vector3(0.08, 0.9, 0.08), "rust", 0, 0, false)
			if k % 2 == 0:
				_block(d, "Corbel", Vector3(wx + s * 0.2, 5.55, z), Vector3(0.8, 0.6, 0.4), "concrete", 0.2, 0, false)
		# Windows into nothing, between the columns, over the gallery.
		for i in zs.size() - 1:
			var z: float = (zs[i] + zs[i + 1]) * 0.5
			_block(d, "Window", Vector3(ox + s * 12.97, 9.4, z), Vector3(0.06, 3.6, 1.6), "black", 0, 0, false)
			_block(d, "WindowSill", Vector3(ox + s * 12.85, 7.5, z), Vector3(0.3, 0.16, 2.0), "concrete", 0, 0, false)
			_prop(d, "arch", Vector3(ox + s * 12.9, 11.2, z), FACE_E, {"length": 0.8})
	# Iron across the ceiling.
	for k in 11:
		_block(d, "Girder", Vector3(ox, 12.6, -27.5 + k * 5.5), Vector3(26, 0.5, 0.35), "rust", 0, 0.2, false)
	for s in [-1, 1]:
		_block(d, "Purlin", Vector3(ox + s * 5, 12.25, 0), Vector3(0.3, 0.3, 60), "rust", 0, 0, false)
	# The gutter: where all of it runs.
	_block(d, "Gutter", Vector3(ox, 0.02, -1), Vector3(0.7, 0.04, 56), "blood", 0, 0, false)
	for s in [-1, 1]:
		_block(d, "GutterLip", Vector3(ox + s * 0.42, 0.04, -1), Vector3(0.12, 0.08, 56), "steel", 0, 0, false)


# West: the tunnel the followers dug after you. It will not stay the right way up.
func _hooks_tunnel(fight: Encounter) -> PowerSwitch:
	var t := _group("Tunnel")
	var z := 10.0
	_block(t, "Floor", Vector3(29.55, -0.25, z), Vector3(34.1, 0.5, 5), "dark_brick", 0.2, 0.6)
	_block(t, "Roof", Vector3(29.55, 4.25, z), Vector3(34.1, 0.5, 5), "dark_brick", 0.2, 0.6)
	for s in [-1, 1]:
		_block(t, "Side", Vector3(29.55, 2, z + s * 2.25), Vector3(34.1, 4, 0.5), "dark_brick", 0.2, 0.6)
	_block(t, "End", Vector3(12.25, 2, z), Vector3(0.5, 4, 4), "dark_brick", 0.6, 0.6)
	var roll := _gravity(t, "Roll", Vector3(27.0, 2, z), Vector3(28, 4, 4), Vector3.ZERO)
	roll.spin_axis = Vector3(1, 0, 0)
	roll.turn_every = 3.5
	roll.turn_step = 90.0
	roll.turn_jolt = 0.3
	for x in [16.0, 24.0, 32.0, 40.0]:
		_lamp(t, Vector3(x, 2, z), Color(1.0, 0.5, 0.3), 2.0, 6.0)
	# What they left on every side of it: it was the floor for each of them in turn.
	for k in 4:
		var n := Node3D.new()
		n.position = Vector3(20.0 + k * 5.5, 2, z)
		n.rotation.x = k * PI * 0.5
		_own(t, n, "Face")
		_prop(n, ["sack", "barrel", "sack", "barrel"][k], Vector3(0, -2, 1.1), k)
		_lying(n, Vector3(-1.0, -1.9, -1.3))
	_say(t, "Dug", Vector3(44.5, 1.5, z), Vector3(1, 3, 3), ["They dug this to follow you. Then it turned over, with them in it."])
	_gaze(t, "Shovel", Vector3(31.0, 0.3, z - 1.0), ["A shovel worn down to the handle. Your map, folded small, in a dead hand."], 0.6, 4.0)
	return _switch(t, "TunnelSwitch", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(12.52, 2.0, z)), fight)


# East: the ones who followed you, heaped up until the heap pulled like a world. Drop onto it; the
# lever is underneath, and a drain there spits you back out.
func _hooks_heap(fight: Encounter) -> PowerSwitch:
	var g := _group("Heap")
	var z := -10.0
	_block(g, "Floor", Vector3(83.3, -0.25, z), Vector3(20.6, 0.5, 3.4), "wood")
	_block(g, "Roof", Vector3(76.7, 3.4, z), Vector3(7.4, 0.4, 3.4), "concrete")
	for s in [-1, 1]:
		_block(g, "Side", Vector3(76.7, 1.6, z + s * 1.7), Vector3(7.4, 3.2, 0.4), "concrete", 0.5, 0.5)
	_room(g, Vector3(97, -30, z), Vector3(34, 50, 30), "dark_brick", "slabs", "ceiling", {"w": [0, 3.0, 3.2, 30.0]}, 1.0, 0.8)
	var c := Vector3(95, -9, z)
	var r := 6.0
	var ball := KitBall.new()
	ball.radius = r
	ball.position = c
	_own(g, ball, "Heap")
	var zone := _gravity(g, "Pull", c, Vector3(17, 17, 17), Vector3.ZERO)
	zone.mode = GravityZone.Mode.SPHERE
	zone.inward = false                  # stand on the outside of it, like a small world
	_lamp(g, c + Vector3(-4, 8, 0), Color(1.0, 0.55, 0.35), 6.0, 20.0)
	_lamp(g, c + Vector3(0, -10, 0), Color(1.0, 0.15, 0.08), 3.0, 14.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 10:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if n.y > 0.85 or n.y < -0.8:
			continue                      # keep the top (where you land) and the lever clear
		var out := n.cross(Vector3.UP).normalized() if absf(n.y) < 0.95 else Vector3.RIGHT
		var on := Node3D.new()
		on.transform = _at(c + n * r, out, n)
		_own(g, on, "OnHeap")
		if k % 3 == 0:
			_prop(on, "barrel", Vector3(0, -0.05, 0))
		else:
			_lying(on, Vector3(0, 0.05, -0.8))
	for k in 6:
		var a := k * TAU / 6.0
		_prop(g, "figure", Vector3(c.x + cos(a) * 10, 20, c.z + sin(a) * 10), a, {"length": 9.0 + k % 3})
	_say(g, "Edge", Vector3(84, 1.5, z), Vector3(1, 3, 3), ["Everyone who came after you. They kept them all in one place."])
	_gaze(g, "Heavy", c + Vector3(0, r, 0), ["It got heavy enough to pull. Step off the edge."], 2.0, 14.0)
	# The drain, part way round the underside: in, and out by the door you came in at.
	var n2 := Vector3(0, -cos(deg_to_rad(40.0)), sin(deg_to_rad(40.0)))
	var mark := Node3D.new()
	mark.transform = _at(c + n2 * r, Vector3.RIGHT, n2)
	_own(g, mark, "Drain")
	_block(mark, "Hole", Vector3(0, 0.03, 0), Vector3(1.8, 0.06, 1.8), "black", 0, 0, false)
	var drain := _area(LoopTrigger.new(), g, "DrainOut", Vector3.ZERO, Vector3(1.6, 1.4, 1.6)) as LoopTrigger
	drain.transform = _at(c + n2 * (r + 0.7), Vector3.RIGHT, n2)
	var back := Marker3D.new()
	back.transform = _at(Vector3(81, 0.7, z), Vector3.LEFT)
	_own(g, back, "DrainTarget")
	drain.target = back
	drain.jolt = 0.6
	drain.arrive_up = Vector3.UP
	drain.lines = PackedStringArray(["Out through the drain, the way they throw the rest away."])
	var up := Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0))   # on the very bottom
	return _switch(g, "HeapSwitch", Transform3D(up, c + Vector3(0, -r, 0)), fight)


# The Corridor: the letters they sent him. One hallway with no end is the hub, and a different door
# in it is open each time you come back to it: the mail room, the archive, his old cell, the
# canteen. Four pieces of one torn letter tell you how to get out. Then the same hallway, upside down.
func _corridor() -> void:
	_level("", ["Every letter they ever wrote you."], -1,
		Vector3(0, 1, -3), Color(0.55, 0.48, 0.4), 1.2, Color(0.02, 0.015, 0.014), 0.04)
	root.calm = true
	var c := _group("Corridor")
	var doors := {"Mail": [-1, -16.0], "Archive": [1, -21.0], "Cell": [-1, -27.0], "Canteen": [1, -31.0]}
	_hallway(c, doors.values())
	_block(c, "WayBack", Vector3(0, 1.6, 4.2), Vector3(4, 3.2, 0.4), "plaster")
	_block(c, "WayBackDoor", Vector3(0, 1.3, 3.97), Vector3(1.2, 2.6, 0.06), "black", 0, 0, false)
	_warp(c, "Wrong", Vector3(0, 1.6, -27.5), Vector3(4, 3.2, 75), 0.1, 0.0, 0.003, 0.08)
	_loop(c, "HallLoop", Vector3(0, 1.6, -33), Vector3(0, 1.6, -13), Vector3(4, 3.2, 0.3), -1, [
		"\"Every night they count us. Every night the count stops where you used to stand.\"",
		"\"One short. Nine years, one short. Come back and it comes out even.\"",
		"\"We found your house. You should have burned the map.\"",
		"\"Your cell is just as you left it. We dust it.\""])
	var hall := _area(Area3D.new(), c, "InTheHall", Vector3(0, 1.6, -22.5), Vector3(3.6, 3.2, 21))
	hall.monitorable = false
	var swaps := {}
	for id in doors:
		var side: int = doors[id][0]
		var z: float = doors[id][1]
		var states: Array = {"Mail": ["Open", "Shut"], "Archive": ["Shut", "Open", "Shut2"], "Cell": ["Shut", "Open", "Shut2"], "Canteen": ["Shut", "Open"]}[id]
		var sw := _swap(c, id + "Door", Vector3(side * 2.2, 0, z), states)
		for st in states:
			if st.begins_with("Shut"):
				var v: Node = sw.get_node(st)
				_block(v, "Plug", Vector3(0, 1.4, 0), Vector3(0.4, 2.8, 2.4), "plaster")
				_block(v, "Leaf", Vector3(-side * 0.23, 1.3, 0), Vector3(0.06, 2.6, 1.1), "wood", 0, 0, false)
		sw.armed_by = hall
		swaps[id] = sw
	var piece1 := _corridor_mail()
	var piece2 := _corridor_archive()
	var piece3 := _corridor_cell()
	_corridor_canteen()
	(swaps["Mail"] as UnseenSwap).needs_seen.assign([piece1])
	(swaps["Archive"] as UnseenSwap).needs_seen.assign([piece1, piece2])
	(swaps["Cell"] as UnseenSwap).needs_seen.assign([piece2, piece3])
	(swaps["Canteen"] as UnseenSwap).needs_seen.assign([piece3])
	_corridor_upside()


# The hallway: five metres, fourteen times, with holes for doors ([side, z] each, 2.4 wide).
func _hallway(c: Node, holes: Array) -> void:
	var mid := -27.5
	_block(c, "Floor", Vector3(0, -0.25, mid), Vector3(4, 0.5, 75), "wood")
	_block(c, "Runner", Vector3(0, 0.01, mid), Vector3(1.6, 0.04, 75), "carpet", 0, 0, false)
	_block(c, "Ceiling", Vector3(0, 3.45, mid), Vector3(4, 0.5, 75), "wood")
	for s in [-1, 1]:
		var cuts: Array = []
		for hl in holes:
			if hl[0] == s:
				cuts.append(hl[1])
		cuts.sort()
		var z0 := mid - 37.5
		for z in cuts + [mid + 37.5 + 1.2]:
			var a: float = z0
			var b: float = z - 1.2
			if b - a > 0.01:
				_block(c, "Wall%d" % s, Vector3(s * 2.2, 1.6, (a + b) * 0.5), Vector3(0.4, 3.2, b - a), "plaster")
			if z < mid + 37.5:
				_block(c, "Lintel%d" % s, Vector3(s * 2.2, 3.0, z), Vector3(0.4, 0.4, 2.4), "plaster")
				for e in [-1, 1]:
					_block(c, "Frame", Vector3(s * 1.97, 1.45, z + e * 1.25), Vector3(0.08, 2.9, 0.12), "wood", 0, 0, false)
			z0 = z + 1.2
	_block(c, "FarEnd", Vector3(0, 1.6, -65), Vector3(4, 3.2, 0.4), "black")
	var near := func(side: int, z: float) -> bool:
		for hl in holes:
			if hl[0] == side and absf(hl[1] - z) < 1.9:
				return true
		return false
	for i in 14:
		var z := 5.0 - i * 5.0
		_block(c, "Beam%d" % i, Vector3(0, 3.05, z), Vector3(4, 0.3, 0.25), "wood", 0, 0, false)
		if not near.call(-1, z - 2.5):
			_prop(c, "portrait", Vector3(-1.97, 1.6, z - 2.5), FACE_E)
		if not near.call(1, z - 2.15):
			for k in 3:
				_block(c, "Letter", Vector3(1.98, 1.25 + k * 0.32, z - 1.6 - k * 0.55), Vector3(0.02, 0.22, 0.32), "paper", 0, 0, false)
		if i % 2 == 0 and not near.call(1, z - 4.0):
			_prop(c, "candle", Vector3(1.75, 1.0, z - 4.0), 0, {"light_energy": 2.4, "light_range": 7.5})
			_block(c, "Shelf", Vector3(1.85, 0.97, z - 4.0), Vector3(0.3, 0.05, 0.3), "wood", 0, 0, false)


func _piece(g: Node, nm: String, at: Vector3, lines: Array) -> GazePoint:
	_block(g, nm + "Paper", at, Vector3(0.22, 0.02, 0.16), "paper", 0, 0, false)
	return _gaze(g, nm, at + Vector3(0, 0.05, 0), lines, 0.35, 3.0)


# The mail room: every letter they wrote, and more each time you look away.
func _corridor_mail() -> GazePoint:
	var m := _group("MailRoom")
	_room(m, Vector3(-8.4, 0, -16), Vector3(11.2, 3.2, 9), "plaster", "wood", "ceiling", {"e": [0, 2.4, 2.8]})
	for z in [-20.2, -11.8]:
		_block(m, "Pigeonholes", Vector3(-8.4, 1.4, z), Vector3(10, 2.8, 0.5), "wood")
		for k in 18:
			_block(m, "Letters", Vector3(-12.9 + k * 0.53, 0.5 + (k % 4) * 0.6, z + (0.26 if z < -16 else -0.26)), Vector3(0.36, 0.04, 0.05), "paper", 0, 0, false)
	var piles := _swap(m, "Piles", Vector3.ZERO, ["Few", "More", "Too many"])
	for v in 3:
		var n: Node = piles.get_node(["Few", "More", "Too many"][v])
		for k in 4 + v * 4:                # by the door: behind you while you read at the desk
			var x := -3.6 - (k % 4) * 0.9
			var z := (-19.2 + (k / 4) * 0.7) if k % 2 == 0 else (-12.8 - (k / 4) * 0.7)
			var high := 0.4 + v * 0.7 + (k % 3) * 0.25
			_block(n, "Pile", Vector3(x, high * 0.5, z), Vector3(0.7, high, 0.6), "paper")
	piles.armed_by = _area(Area3D.new(), m, "InMail", Vector3(-8.4, 1.6, -16), Vector3(10, 3, 8))
	piles.armed_by.monitorable = false
	piles.once_per_visit = false
	for p in [Vector3(-5, 0, -17.5), Vector3(-6.2, 0, -14.4), Vector3(-10.5, 0, -18.4)]:
		_prop(m, "sack", p, p.x)
	_prop(m, "table", Vector3(-12.6, 0, -16), FACE_E)
	_prop(m, "chair", Vector3(-11.4, 0, -16), FACE_W)
	_prop(m, "candle", Vector3(-12.6, 0.86, -16.6), 0, {"light_energy": 2.4, "light_range": 8.0})
	_prop(m, "lamp", Vector3(-7, 3.2, -16), 0, {"length": 0.6, "light_energy": 2.0, "light_range": 8.0})
	var desk := Marker3D.new()
	desk.position = Vector3(-12.6, 1.0, -16)
	_own(m, desk, "Desk")
	_dolly(m, "Rush", Vector3(-7.5, 1.6, -16), Vector3(7, 3.2, 3), desk, -0.5)
	_gaze(m, "Sacks", Vector3(-6.2, 0.5, -14.4), ["Sacks of letters. All to one farmhouse. None of them sent.", "They never needed to send them. They knew where you were."], 0.5, 3.5)
	return _piece(m, "Piece1", Vector3(-12.6, 0.88, -15.8), ["A torn piece of a letter, not like the others: IF YOU EVER."])


# The archive: the count, and an aisle that never ends. Walk out of one end and in at the other.
func _corridor_archive() -> GazePoint:
	var r := _group("Archive")
	_room(r, Vector3(8.4, 0, -18), Vector3(11.2, 3.2, 13), "plaster", "wood", "ceiling", {"w": [-3, 2.4, 2.8], "e": [0, 2.4, 2.8]})
	for z in [-23.6, -12.4]:
		_block(r, "Cabinets", Vector3(8.4, 0.9, z), Vector3(10, 1.8, 0.8), "rust")
	_prop(r, "table", Vector3(8, 0, -18), N)
	_block(r, "Ledger", Vector3(8, 0.88, -18), Vector3(0.9, 0.08, 0.6), "carpet", 0, 0, false)
	_prop(r, "candle", Vector3(8.7, 0.86, -18.3), 0, {"light_energy": 2.2, "light_range": 8.0})
	_gaze(r, "Count", Vector3(8, 0.95, -18), ["The count. A line for every soul down here, checked every night.", "One line is struck through. Next to it, in red: LEFT.", "Nine years of nights. The same red word on every page."], 0.6, 3.5)
	# The aisle, x 14.4 to 17.4, z -9 to -27; its ends are one portal pair.
	var ax := 15.9
	_block(r, "AisleFloor", Vector3(ax, -0.25, -18), Vector3(3.4, 0.5, 18), "wood")
	_block(r, "AisleRoof", Vector3(ax, 3.45, -18), Vector3(3.4, 0.5, 18), "ceiling")
	_block(r, "AisleEast", Vector3(17.6, 1.6, -18), Vector3(0.4, 3.2, 18), "plaster")
	for z in [[-10.05, 2.1], [-25.95, 2.1]]:
		_block(r, "AisleWest", Vector3(14.2, 1.6, z[0]), Vector3(0.4, 3.2, z[1]), "plaster")
	for s in [[14.6, [[-12.8, 7.6], [-23.2, 7.6]]], [17.2, [[-18.0, 18.0]]]]:
		for part in s[1]:
			_block(r, "Files", Vector3(s[0], 1.5, part[0]), Vector3(0.4, 3.0, part[1]), "wood")
			for k in int(part[1] / 0.45):
				_block(r, "File", Vector3(s[0] + (0.21 if s[0] < 16 else -0.21), 0.6 + (k % 3) * 0.9, part[0] - part[1] * 0.5 + 0.22 + k * 0.45), Vector3(0.02, 0.5, 0.3), "paper", 0, 0, false)
	for z in [-12.0, -18.0, -24.0]:
		_prop(r, "lamp", Vector3(ax, 3.2, z), 0, {"length": 0.5, "light_energy": 2.2, "light_range": 7.0})
	var size := Vector2(3.0, 3.2)
	var south := _at(Vector3(ax, 0, -9.0), Vector3.FORWARD)
	var north := _at(Vector3(ax, 0, -27.0), Vector3.BACK)
	_pocket(r, south, size, "wood")
	_pocket(r, north, size, "wood")
	var a := _door_at(r, "AisleSouth", south, size)
	var b := _door_at(r, "AisleNorth", north, size)
	_pair(a, b)
	a.recursive = true
	b.recursive = true
	b.lines = PackedStringArray(["The aisle starts again. So do you."])
	return _piece(r, "Piece2", Vector3(16.95, 1.21, -22), ["Another piece, filed with the rest: COME BACK."])


# His old cell, kept. Look away and it is not the only one.
func _corridor_cell() -> GazePoint:
	var e := _group("Cell")
	_room(e, Vector3(-14.4, 0, -27), Vector3(23.2, 3.2, 5), "brick", "slabs", "ceiling", {"e": [0, 2.4, 2.8]}, 0.2, 0.3)
	for k in 6:
		var x := -4.6 - k * 3.6
		if k > 0:
			for b in 5:
				_block(e, "Bar", Vector3(x + 1.8, 1.6, -28.9 + b * 0.5), Vector3(0.06, 3.2, 0.06), "steel")
		if k == 0:
			continue
		_prop(e, "bed", Vector3(x, 0, -28.4), N)
		_lying(e, Vector3(x, 0.72, -29.25))
		if k % 2 == 1:
			_prop(e, "candle", Vector3(x + 1.2, 0, -29.1), 0, {"light_energy": 1.6, "light_range": 6.0})
	var cell := _swap(e, "CellWall", Vector3.ZERO, ["Small", "Many"])
	_block(cell.get_node("Small"), "Back", Vector3(-6.2, 1.6, -27), Vector3(0.4, 3.2, 5), "brick", 0.2, 0.3)
	_prop(cell.get_node("Small"), "bed", Vector3(-4.6, 0, -28.4), N)
	_prop(cell.get_node("Many"), "bed", Vector3(-4.6, 0, -28.4), N)
	_lying(cell.get_node("Many"), Vector3(-4.6, 0.72, -29.25))
	cell.armed_by = _area(Area3D.new(), e, "InCell", Vector3(-4.4, 1.6, -27), Vector3(2.8, 3, 4.6))
	cell.armed_by.monitorable = false
	cell.not_while_inside = false        # the bed changes right beside you; nothing can shut you in
	for k in 9:
		_block(e, "Mark", Vector3(-3.4 - k * 0.12, 1.5, -29.47), Vector3(0.03, 0.42, 0.04), "black", 0, 0, false)
	_lamp(e, Vector3(-4.5, 2.8, -27), Color(1.0, 0.75, 0.5), 1.8, 6.0)
	_gaze(e, "Bed", Vector3(-4.6, 0.7, -28.0), ["Your cell. Nine years, and the bed is still made."], 0.7, 3.0)
	_gaze(e, "Marks", Vector3(-3.9, 1.5, -29.4), ["Nine marks, scratched the way you scratch them at home."], 0.4, 2.5)
	_gaze(e, "Sleepers", Vector3(-11.8, 0.8, -28.4), ["Somebody in every bed. Every one of them lies the way you sleep.", "They are keeping your place warm."], 0.7, 4.0)
	return _piece(e, "Piece3", Vector3(-22.6, 0.7, -27.5), ["Under the last pillow, a third piece: DON'T LOOK AHEAD."])


# Someone lying on a bed: a hanging figure, laid down.
# Somebody dead on their back, head at `at`, feet toward +Z (along a bed laid that way).
func _lying(g: Node, at: Vector3) -> void:
	var p := _prop(g, "body", at + Vector3(0, -0.06, 0.85), (fmod(absf(at.x * 2.3 + at.z * 1.7), 1.0) - 0.5) * 0.3)
	p.name = "Lying"


# The canteen: the end of the quiet. They were told you were coming.
func _corridor_canteen() -> void:
	var k := _group("Canteen")
	_room(k, Vector3(12, 0, -40), Vector3(18.4, 3.6, 20), "tiles", "tiles", "ceiling", {"w": [9, 2.4, 2.8], "e": [-5, 2.4, 2.8]}, 0.3, 0.7)
	for z in [-35.0, -39.0, -43.0, -47.0]:
		_block(k, "Table", Vector3(12.5, 0.45, z), Vector3(9, 0.9, 1.2), "wood")
		for s in [-1, 1]:
			_block(k, "Bench", Vector3(12.5, 0.23, z + s * 1.0), Vector3(9, 0.45, 0.4), "wood")
		for p in 5:
			_block(k, "Plate", Vector3(9 + p * 1.7, 0.92, z + 0.25), Vector3(0.3, 0.03, 0.3), "bone", 0, 0, false)
	_block(k, "Counter", Vector3(19.6, 0.55, -36), Vector3(1.0, 1.1, 8), "steel")
	for p in [Vector3(7, 3.6, -37), Vector3(17, 3.6, -37), Vector3(7, 3.6, -45), Vector3(17, 3.6, -45)]:
		_prop(k, "lamp", p, 0, {"length": 0.6, "light_energy": 3.5, "light_range": 11.0})
	var arms := _say(k, "Armed", Vector3(4.2, 1.5, -31), Vector3(2, 3, 2.4), ["Your gun is back in your hand. They are waiting for you in here."])
	arms.arms = true
	var spots := [Vector3(9, 0, -37), Vector3(16, 0, -41), Vector3(11, 0, -45), Vector3(18, 0, -49), Vector3(6, 0, -49), Vector3(18, 0, -33)]
	var kitchen := _door(k, "KitchenDoor", Vector3(21.4, 1.4, -45), Vector3(0.3, 2.8, 2.4))
	var f1 := _fight(k, "Supper", ["believer", "believer", "believer", "fast", "believer", "frenzied"], spots,
		Vector3(6.5, 1.5, -40), Vector3(1.5, 3, 20), [], [], 0)
	f1.lines = PackedStringArray(["Plates for a thousand. They eat standing up here, and they have stopped eating."])
	f1.first_delay = 0.2
	var f2 := _fight(k, "Seconds", ["fast", "fast", "ranged", "bloated", "frenzied", "ranged"], spots, Vector3.ZERO, Vector3.ZERO, [], [kitchen], 1)
	f2.after = f1
	f2.first_delay = 1.2
	f1.cleared.connect(f2.start, CONNECT_PERSIST)
	# The kitchen: the last piece, and a door into the hallway the other way up.
	var ki := _group("Kitchen")
	_room(ki, Vector3(25.8, 0, -45), Vector3(8, 3.2, 6), "tiles", "tiles", "ceiling", {"w": [0, 2.4, 2.8], "n": [0, 2.4, 2.8]}, 0.5, 0.9)
	_block(ki, "Stove", Vector3(28.9, 0.5, -45), Vector3(1.4, 1.0, 2.4), "rust")
	_prop(ki, "brazier", Vector3(28.9, 1.0, -45), 0, {"light_energy": 2.5, "light_range": 8.0})
	_gaze(ki, "Piece4", Vector3(29.7, 1.6, -45), ["The last piece, pinned over the stove: TURN AROUND.",
		"IF YOU EVER COME BACK, DON'T LOOK AHEAD. TURN AROUND.", "Somebody down here wanted you out. Somebody small, from the handwriting."], 0.4, 4.0)
	_block(ki, "Piece4Paper", Vector3(29.75, 1.6, -45), Vector3(0.02, 0.2, 0.28), "paper", 0, 0, false)
	var xf := _at(Vector3(25.8, 0, -48.1), Vector3.BACK)
	_pocket(ki, xf, Vector2(2.4, 2.8), "wood")
	var d := _door_at(ki, "Pantry", xf, Vector2(2.4, 2.8))
	d.name = "Pantry"
	_lamp(ki, Vector3(25.8, 2.6, -45), Color(1.0, 0.7, 0.45), 2.0, 7.0)


# The same hallway, and you on its ceiling. The way out is behind you.
func _corridor_upside() -> void:
	var u := _group("Upside")
	u.position = Vector3(200, 0, 0)
	_hallway(u, [])
	_sheet(u, "End", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.6, 6.0)), Vector2(4, 3.2), [Rect2(-1.2, -1.2, 2.4, 2.8)], "plaster")
	var xf := _at(Vector3(0, 3.2, 5.8), Vector3.FORWARD, Vector3.DOWN)
	_pocket(u, xf, Vector2(2.4, 2.8), "wood")
	var arrive := _door_at(u, "Arrive", xf, Vector2(2.4, 2.8))
	arrive.lines = PackedStringArray(["The same hall. You are walking on its ceiling."])
	_pair(root.get_node("Kitchen/Pantry"), arrive)
	var loop := _loop(u, "Loop", Vector3(0, 1.6, -33), Vector3(0, 1.6, -13), Vector3(4, 3.2, 0.3), -1, [
		"This hall has no end. They built it for a man who never looks back.",
		"So look back.",
		"Turn around."])
	var b := BehindYou.new()
	_own(u, b, "BehindYou")
	b.position = Vector3(0, 0, -80)
	b.nearest_z = 3.0
	b.loop = loop
	# Built the other way up: for someone on the ceiling, the door stands on the floor.
	for s in [-1, 1]:
		_block(b, "Side%d" % s, Vector3(s * 1.5, 1.6, 0), Vector3(1.0, 3.2, 0.3), "plaster")
	_block(b, "Top", Vector3(0, 0.3, 0), Vector3(2.0, 0.6, 0.3), "plaster")
	_block(b, "Glow", Vector3(0, 1.9, 0.5), Vector3(2.0, 2.6, 0.05), "light")
	_lamp(b, Vector3(0, 1.6, -0.6), Color(1.0, 0.9, 0.7), 2.5, 7.0)
	_exit(b, Vector3(0, 1.9, 0.1), Vector3(1.8, 2.6, 0.5), "corridor", ["A door that is only there when you turn around. That is how you got out the first time."])


# The Abattoir in eight rooms (the owner's plan of 2026-12-19): the intake, the killing floor as the
# hub, the cold store, the boiler and the sorting room off it (a switch in each), the workshop the
# power opens, the hub again with the line running, and the way you came in, walked on its ceiling.
func _abattoir() -> void:
	_level("THE ABATTOIR", ["Prisoners go in. Guards come out."], 2,
		Vector3(0, 1, 53), Color(0.5, 0.36, 0.32), 1.3, Color(0.07, 0.02, 0.016), 0.012)
	var h := 14.0
	var hub := _abattoir_hub(h)
	var intake: Encounter = _abattoir_intake(hub["intake_door"])
	var cold := _abattoir_cold()
	var boiler := _abattoir_boiler()
	var sort := _abattoir_sorting()
	var work := _abattoir_workshop(hub["work_door"])
	var floor_fight: Encounter = hub["fight"]
	for d in [hub["cold_door"], hub["boiler_door"], hub["sort_door"]]:
		floor_fight.reward.append(d)
	floor_fight.after = intake
	var br := Breaker.new()
	_own(root.get_node("KillingFloor"), br, "Breaker")
	br.switches.assign([cold, boiler, sort])
	br.opens.assign([hub["work_door"]])
	br.wakes.assign([hub["line"]])
	br.left_lines = PackedStringArray(["One left.", "Two left."])
	br.lines = PackedStringArray(["The line is running. The workshop is open.", "Go and see where guards come from."])
	for z: GravityZone in hub["zones"]:
		z.after = work
	(hub["invite"] as StoryTrigger).after = work
	_abattoir_upside(h, work)


func _abattoir_hub(h: float) -> Dictionary:
	var g := _group("KillingFloor")
	var shell := Node3D.new()
	_own(g, shell, "Shell")
	_room(shell, Vector3.ZERO, Vector3(26, h, 40), "plate", "floor", "plate", {"w": [-6, 3.0, 3.2], "e": [-6, 3.0, 3.2]}, 0.6, 1.0)
	shell.get_node("WallN").free()
	shell.get_node("WallS").free()
	# North: the sorting room and the workshop. South: the intake below, and up at the top the door
	# only someone upside down can use.
	_sheet(g, "WallN", Transform3D(Basis(), Vector3(0, h * 0.5, -20)), Vector2(26.8, h),
		[Rect2(-9.5, -h * 0.5, 3, 3.2), Rect2(6.5, -h * 0.5, 3, 3.2)], "plate")
	_sheet(g, "WallS", Transform3D(Basis(Vector3.UP, PI), Vector3(0, h * 0.5, 20)), Vector2(26.8, h),
		[Rect2(-1.5, -h * 0.5, 3, 3.2), Rect2(-1.7, h * 0.5 - 3.0, 3.4, 3.0)], "plate")
	for side in ["WallN", "WallS"]:
		for b: KitBlock in g.get_node(side).get_children():
			b.flesh = 0.6
			b.blood = 1.0
	for p in [Vector3(-7, 0, 6), Vector3(7, 0, 2), Vector3(-6, 0, -6), Vector3(8, 0, -9), Vector3(0, 0, -1)]:
		_block(g, "Machine", p + Vector3(0, 1.0, 0), Vector3(3.2, 2.0, 1.8), "rust", 0.3, 1.0)
		_block(g, "Roller", p + Vector3(0, 2.2, 0), Vector3(3.6, 0.35, 0.8), "steel")
	for s in [-1, 1]:
		_block(g, "Catwalk%d" % s, Vector3(s * 11.4, 4.2, 2), Vector3(3.0, 0.25, 24), "plate")
		for z in [-9.0, 2.0, 13.0]:
			_block(g, "Post", Vector3(s * 10.1, 2.1, z), Vector3(0.25, 4.2, 0.25), "steel")
	for p in [Vector3(-6, h, 10), Vector3(6, h, 10), Vector3(-6, h, -4), Vector3(6, h, -4)]:
		_prop(g, "lamp", p, 0, {"length": 6.0, "light_energy": 8.0, "light_range": 18.0})
	# The line: up the far wall and over the ceiling. Meat rides it once the power is on; so do you.
	_block(g, "BeltFloor", Vector3(0, 0.02, -17), Vector3(5, 0.06, 6), "flesh", 0, 0, false)
	_block(g, "BeltWall", Vector3(0, h * 0.5, -19.97), Vector3(5, h, 0.06), "flesh", 0, 0, false)
	_block(g, "BeltCeiling", Vector3(0, h - 0.03, 0), Vector3(5, 0.06, 40), "flesh", 0, 0, false)
	var line := MeatLine.new()
	line.position = Vector3(0, h, 0)
	line.rotation.y = PI                 # rides toward the door on the ceiling
	line.length = 40.0
	_own(g, line, "MeatLine")
	for i in 10:
		_prop(line, ["hog", "side"][i % 2], Vector3(1.4 if i % 2 else -1.4, 0, -18.0 + i * 4.0), i * 0.7, {"length": 2.4})
	_lamp(g, Vector3(0, 9, -17), Color(1.0, 0.25, 0.12), 3.5, 11.0)
	_lamp(g, Vector3(0, h - 1.6, 18.6), Color(1.0, 0.85, 0.6), 3.0, 8.0)
	# The staircase again, on the ceiling. It leads to a door that is not there.
	var up := Node3D.new()
	up.transform = Transform3D(Basis(Vector3.BACK, PI), Vector3(8, h, 10))
	_own(g, up, "CeilingStairs")
	_stairs(up, Vector3.ZERO, 0.0, 5.6, 2.8, 2.4, "plate")
	_block(up, "Landing", Vector3(0, 2.55, -6.8), Vector3(2.4, 0.5, 2.4), "plate")
	_block(up, "NoDoor", Vector3(0, 4.3, -7.9), Vector3(1.4, 3.0, 0.2), "black")
	_gaze(g, "Stairs", Vector3(8, h - 2, 6), ["Stairs, on the ceiling. You have seen them before."], 1.4, 16.0)

	var doors := {
		"intake_door": _door(g, "IntakeDoor", Vector3(0, 1.6, 20.2), Vector3(3, 3.2, 0.3)),
		"cold_door": _door(g, "ColdDoor", Vector3(-13.2, 1.6, -6), Vector3(0.3, 3.2, 3)),
		"boiler_door": _door(g, "BoilerDoor", Vector3(13.2, 1.6, -6), Vector3(0.3, 3.2, 3)),
		"sort_door": _door(g, "SortDoor", Vector3(-8, 1.6, -20.2), Vector3(3, 3.2, 0.3)),
		"work_door": _door(g, "WorkDoor", Vector3(8, 1.6, -20.2), Vector3(3, 3.2, 0.3)),
	}
	var fight := _fight(g, "FloorFight", ["believer", "bloated", "fast", "ranged", "believer", "bloated", "frenzied", "fast"],
		[Vector3(-10, 0, -14), Vector3(10, 0, -14), Vector3(0, 0, -10), Vector3(-10, 0, 0), Vector3(10, 0, -3)],
		Vector3(0, 1.5, 12), Vector3(26, 3, 2), [], [], 2)
	fight.lines = PackedStringArray(["Three switches. Then the line runs."])
	var zones := [
		_gravity(g, "UpTheWall", Vector3(0, h * 0.5, -18.9), Vector3(6, 2.2, h), Vector3(PI * 0.5, 0, 0)),
		_gravity(g, "OverTheCeiling", Vector3(0, h - 1.3, 0), Vector3(26, 2.6, 40), Vector3(0, 0, PI)),
	]
	var invite := _say(g, "Invite", Vector3(0, 1.5, -15), Vector3(8, 3, 2), ["The line runs up the wall.", "Follow the meat. The way out is on the ceiling."])
	invite.once = true
	var below := _fight(g, "FromBelow", ["ranged", "ranged", "choirmaster", "ranged"],
		[Vector3(-8, 0, 12), Vector3(8, 0, 12), Vector3(0, 0, 4), Vector3(-9, 0, -8)],
		Vector3(0, h - 1.3, -13), Vector3(26, 2.4, 2), [], [], 1)
	below.first_delay = 0.2
	_say(g, "Upside", Vector3(0, h - 1.3, -10), Vector3(26, 2.4, 1), ["Now they are the ones hanging upside down."])
	doors.merge({"fight": fight, "line": line, "zones": zones, "invite": invite})
	return doors


# 1. A queue for the killing floor. The door at the end never gets closer, and the one behind you
# is gone when you look.
func _abattoir_intake(hub_door: KitDoor) -> Encounter:
	var a := _group("Intake")
	var mid := Vector3(0, 0, 38.2)
	var run := 35.6
	_block(a, "Floor", mid + Vector3(0, -0.25, 0), Vector3(4.8, 0.5, run), "floor", 0, 0.6)
	for s in [-1, 1]:
		_block(a, "Wall", mid + Vector3(s * 2.2, 2.0, 0), Vector3(0.4, 4.0, run), "plate", 0.3, 0.8)
		_block(a, "Rail", mid + Vector3(s * 1.45, 1.0, 1.0), Vector3(0.07, 0.07, 30), "steel", 0, 0, false)
		for z in range(24, 55, 4):
			_block(a, "Post", Vector3(s * 1.45, 0.5, z), Vector3(0.07, 1.0, 0.07), "steel", 0, 0, false)
	# The ceiling has a hole in it: a lit room up there. You will be back, the other way up.
	_block(a, "Ceiling", Vector3(0, 4.2, 32.2), Vector3(4.8, 0.4, 23.6), "plate")
	_block(a, "Ceiling", Vector3(0, 4.2, 51.5), Vector3(4.8, 0.4, 9.0), "plate")
	for s in [-1, 1]:
		_block(a, "Ceiling", Vector3(s * 1.8, 4.2, 45.5), Vector3(1.2, 0.4, 3.0), "plate")
		_block(a, "Shaft", Vector3(s * 1.4, 4.95, 45.5), Vector3(0.4, 1.1, 3.0), "dark_brick")
	for z in [43.8, 47.2]:
		_block(a, "Shaft", Vector3(0, 4.95, z), Vector3(3.2, 1.1, 0.4), "dark_brick")
	_gaze(a, "Hole", Vector3(0, 4.4, 45.5), ["A lit room up there. Nobody in it."], 1.2, 5.0)
	for z in [50.0, 41.0, 33.0, 25.0]:
		_prop(a, "lamp", Vector3(0, 4, z), 0, {"length": 0.6, "light_energy": 3.0, "light_range": 8.0})
	for p in [Vector3(1.3, 4, 48), Vector3(-1.3, 4, 38), Vector3(1.3, 4, 29)]:
		_prop(a, "figure", p, p.z, {"length": 0.5})
	# The way in heals over behind you.
	var past := _area(Area3D.new(), a, "PastTheDoor", Vector3(0, 1.5, 47), Vector3(4, 3, 1))
	past.monitorable = false
	var back := _swap(a, "WayIn", Vector3(0, 0, 56), ["Door", "Healed"])
	_block(back.get_node("Door"), "Wall", Vector3(0, 2, 0.2), Vector3(4.8, 4, 0.4), "plate", 0.3, 0.8)
	_block(back.get_node("Door"), "Door", Vector3(0, 1.4, -0.03), Vector3(1.6, 2.8, 0.08), "rust", 0, 0, false)
	_block(back.get_node("Healed"), "Wall", Vector3(0, 2, 0.2), Vector3(4.8, 4, 0.4), "flesh", 1.6, 1.0)
	back.armed_by = past
	back.jolt = 0.2
	back.lines = PackedStringArray(["Don't bother turning round."])
	var focus := Marker3D.new()
	focus.position = Vector3(0, 1.6, 20)
	_own(a, focus, "FarDoor")
	_dolly(a, "Stretch", Vector3(0, 2, 42), Vector3(4, 4, 16), focus, 0.85)
	_warp(a, "Queue", Vector3(0, 2, 38), Vector3(4, 4, 35), 0.12, 0.0, 0.004, 0.15)
	return _fight(a, "IntakeFight", ["believer", "believer", "frenzied"], [Vector3(-1, 0, 24), Vector3(1, 0, 25.5), Vector3(0, 0, 27)],
		Vector3(0, 1.5, 32.5), Vector3(4, 3, 1.5), [], [hub_door], 0)


# 2. The cold store. Every time you look away, the far wall is further off.
func _abattoir_cold() -> PowerSwitch:
	var c := _group("ColdStore")
	_block(c, "Floor", Vector3(-15.2, -0.25, -6), Vector3(3.6, 0.5, 3.8), "floor")
	_block(c, "Roof", Vector3(-15.2, 3.4, -6), Vector3(3.6, 0.4, 3.8), "plate")
	for s in [-1, 1]:
		_block(c, "Side", Vector3(-15.2, 1.6, -6 + s * 1.7), Vector3(3.6, 3.2, 0.4), "plate")
	_room(c, Vector3(-39, 0, -6), Vector3(44, 5, 12), "plate", "floor", "plate", {"e": [0, 3.0, 3.2]}, 0.3, 0.5)
	var walls := [-27.0, -35.0, -43.0, -51.0]
	var far := _swap(c, "FarWall", Vector3.ZERO, ["V0", "V1", "V2", "V3", "Gone"])
	for i in walls.size():
		_block(far.get_node("V%d" % i), "Wall", Vector3(walls[i], 2.5, -6), Vector3(0.4, 5, 12), "plate", 0.8, 0.5)
	far.armed_by = _area(Area3D.new(), c, "ColdIn", Vector3(-19, 1.5, -6), Vector3(2, 3, 12))
	far.armed_by.monitorable = false
	far.once_per_visit = false
	far.jolt = 0.12
	far.lines = PackedStringArray(["It was shorter a moment ago.", "", "Further every time you look away."])
	var k := 0
	for x in range(-195, -600, -25):
		var at := x * 0.1
		if walls.any(func(w): return absf(w - at) < 0.9):
			continue
		for z in [-9.5, -2.5]:
			_prop(c, ["hog", "side", "hog", "figure"][k % 4], Vector3(at, 5, z), k * 1.3, {"length": 1.0})
			k += 1
	for x in [-21.0, -31.0, -39.0, -47.0, -55.0]:
		_lamp(c, Vector3(x, 4.4, -6), Color(0.55, 0.7, 1.0), 2.4, 9.0)
	_say(c, "Breath", Vector3(-21, 1.5, -6), Vector3(1, 3, 12), ["Something is breathing behind you."])
	var fight := _fight(c, "ColdFight", ["frenzied", "believer", "frenzied", "believer", "fast"],
		[Vector3(-50, 0, -6), Vector3(-41, 0, -4), Vector3(-33, 0, -8), Vector3(-25, 0, -6), Vector3(-45, 0, -8)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	fight.lines = PackedStringArray(["Some of the meat was still standing."])
	return _switch(c, "ColdSwitch", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-60.98, 1.3, -6)), fight)


# 3. The boiler: a drum you walk all the way round the inside of, a fire hanging in the middle.
func _abattoir_boiler() -> PowerSwitch:
	var bo := _group("Boiler")
	_block(bo, "Floor", Vector3(19.7, -0.25, -6), Vector3(12.6, 0.5, 3.8), "floor")
	_block(bo, "Roof", Vector3(19.7, 3.4, -6), Vector3(12.6, 0.4, 3.8), "plate")
	for s in [-1, 1]:
		_block(bo, "Side", Vector3(19.7, 1.6, -6 + s * 1.7), Vector3(12.6, 3.2, 0.4), "plate", 0.2, 0.5)
		_block(bo, "Pipe", Vector3(19.7, 2.9, -6 + s * 1.2), Vector3(12.6, 0.22, 0.22), "steel", 0, 0, false)
	var c := Vector3(33, 7, -6)
	var r := 7.0
	for k in 24:
		var a := k * TAU / 24.0
		var d := Vector3(0, -cos(a), sin(a))
		_block(bo, "Ring", c + d * (r + 0.2), Vector3(14, 0.4, 1.95), "plate" if k % 2 else "rust", 0.2, 0.4).rotation.x = -a
	for k in 4:
		var a := (k + 0.5) * TAU / 4.0
		_block(bo, "Pipe", c + Vector3(0, -cos(a), sin(a)) * (r - 0.2), Vector3(14, 0.3, 0.3), "steel", 0, 0, false).rotation.x = -a
	_sheet(bo, "WestCap", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(26, 7, -6)), Vector2(15.4, 15.4), [Rect2(-1.5, -7, 3, 3.2)], "rust")
	_block(bo, "EastCap", Vector3(40.2, 7, -6), Vector3(0.4, 15.4, 15.4), "rust")
	for p in [[60.0, 28.5], [120.0, 37.5], [180.0, 29.0], [240.0, 36.0], [300.0, 30.5]]:
		var a := deg_to_rad(p[0])
		var n := Node3D.new()
		n.position = Vector3(p[1], c.y, c.z) + Vector3(0, -cos(a), sin(a)) * r
		n.rotation.x = -a
		_own(bo, n, "Stand")
		_prop(n, "barrel", Vector3.ZERO)
	_block(bo, "Heart", c, Vector3(1.2, 1.2, 1.2), "hellfire", 0, 0, false)
	_lamp(bo, c, Color(1.0, 0.4, 0.2), 4.0, 14.0)
	var drum := _gravity(bo, "Drum", c, Vector3(14, 13.6, 14), Vector3(0, 0, -PI * 0.5))
	drum.mode = GravityZone.Mode.CYLINDER
	_warp(bo, "Heat", c, Vector3(14, 14, 14), 0.3, 0.0, 0.006, 0.0, 9.0)
	_say(bo, "Round", Vector3(27.5, 1.5, -6), Vector3(1, 3, 3), ["The floor goes all the way round."])
	var fight := _fight(bo, "BoilerFight", ["fast", "fast", "bloated", "believer"],
		[Vector3(16, 0, -6), Vector3(19, 0, -6), Vector3(22, 0, -6), Vector3(24.5, 0, -6)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	fight.lines = PackedStringArray(["They heard that."])
	var up := Basis(Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(-1, 0, 0))     # on the end wall, for someone upside down
	return _switch(bo, "BoilerSwitch", Transform3D(up, Vector3(39.98, 12.7, -6)), fight)


# 4. The sorting room: the switch is high on the far wall. The floor will not take you there; the
# near wall and the ceiling will.
func _abattoir_sorting() -> PowerSwitch:
	var so := _group("Sorting")
	_block(so, "Floor", Vector3(-8, -0.25, -21.6), Vector3(3.8, 0.5, 2.4), "floor")
	_block(so, "Roof", Vector3(-8, 3.4, -21.6), Vector3(3.8, 0.4, 2.4), "plate")
	for s in [-1, 1]:
		_block(so, "Side", Vector3(-8 + s * 1.7, 1.6, -21.6), Vector3(0.4, 3.2, 2.4), "plate")
	var cz := -28.8
	_room(so, Vector3(-8, 0, cz), Vector3(12, 16, 12), "plate", "floor", "plate", {"s": [0, 3.0, 3.2]}, 0.5, 0.6)
	_gzone(so, "OnFloor", Vector3(-8, 1.3, cz), Vector3(12, 2.6, 12), Vector3.ZERO)
	_gzone(so, "OnWest", Vector3(-12.7, 8, cz), Vector3(2.6, 16, 12), Vector3(0, 0, -PI * 0.5))
	_gzone(so, "OnCeiling", Vector3(-8, 14.7, cz), Vector3(12, 2.6, 12), Vector3(0, 0, PI))
	_gzone(so, "OnEast", Vector3(-3.3, 11, cz), Vector3(2.6, 10, 12), Vector3(0, 0, PI * 0.5))
	# A trail of meat the long way round.
	_block(so, "Trail", Vector3(-11, 0.02, cz), Vector3(6, 0.06, 1.6), "flesh", 0, 0, false)
	_block(so, "Trail", Vector3(-13.97, 8, cz), Vector3(0.06, 16, 1.6), "flesh", 0, 0, false)
	_block(so, "Trail", Vector3(-8, 15.97, cz), Vector3(12, 0.06, 1.6), "flesh", 0, 0, false)
	_block(so, "Trail", Vector3(-2.03, 12.5, cz), Vector3(0.06, 7, 1.6), "flesh", 0, 0, false)
	for p in [Vector3(-11.5, 5, -34.77), Vector3(-5, 9, -34.77), Vector3(-10, 12.5, -34.77), Vector3(-4, 3.5, -34.77)]:
		_block(so, "Chute", p, Vector3(1.6, 1.6, 0.06), "black", 0, 0, false)
	_eyes(so, Vector3(-8, 9, -34.7), 0.0, Vector2(10, 12), 28, 0.25, 3)
	_lamp(so, Vector3(-8, 4, cz), Color(1.0, 0.6, 0.4), 3.0, 11.0)
	_lamp(so, Vector3(-8, 12, cz), Color(1.0, 0.6, 0.4), 3.0, 11.0)
	_say(so, "LongWay", Vector3(-8, 1.5, -23.6), Vector3(3, 3, 1), ["The switch is on the far wall. Go the long way round."])
	var fight := _fight(so, "SortFight", ["ranged", "ranged", "fast", "believer"],
		[Vector3(-11.4, 4.33, 6), Vector3(11.4, 4.33, -2), Vector3(0, 0, 8), Vector3(-6, 0, 10)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	fight.lines = PackedStringArray(["Something came in after you."])
	return _switch(so, "SortSwitch", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-2.02, 9, cz)), fight)


# 5. The workshop, where guards are made: the big fight, with a window that shows it from above.
func _abattoir_workshop(door: KitDoor) -> Encounter:
	var w := _group("Workshop")
	_block(w, "Floor", Vector3(8, -0.25, -21.8), Vector3(3.8, 0.5, 2.8), "floor")
	_block(w, "Roof", Vector3(8, 3.4, -21.8), Vector3(3.8, 0.4, 2.8), "plate")
	for s in [-1, 1]:
		_block(w, "Side", Vector3(8 + s * 1.7, 1.6, -21.8), Vector3(0.4, 3.2, 2.8), "plate")
	_room(w, Vector3(16, 0, -35.2), Vector3(28, 9, 24), "plate", "floor", "plate", {"s": [-8, 3.0, 3.2]}, 0.2, 0.8)
	for p in [Vector3(8, 0, -30), Vector3(24, 0, -30), Vector3(10, 0, -40), Vector3(22, 0, -40), Vector3(16, 0, -35)]:
		_block(w, "Bench", p + Vector3(0, 0.5, 0), Vector3(3.2, 1.0, 1.2), "steel")
		_block(w, "Top", p + Vector3(0, 1.04, 0), Vector3(3.4, 0.08, 1.4), "rust", 0, 1.0)
	for p in [Vector3(5, 0, -44), Vector3(27, 0, -44), Vector3(5, 0, -27), Vector3(27, 0, -27)]:
		_block(w, "Machine", p + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 2.4), "rust", 0.3, 1.0)
	for p in [Vector3(12, 9, -33), Vector3(20, 9, -37), Vector3(16, 9, -28), Vector3(9, 9, -36), Vector3(23, 9, -34)]:
		_prop(w, "figure", p, p.x, {"length": 1.2})
	for p in [Vector3(9, 9, -29), Vector3(23, 9, -29), Vector3(9, 9, -41), Vector3(23, 9, -41)]:
		_prop(w, "lamp", p, 0, {"length": 1.0, "light_energy": 6.0, "light_range": 14.0})
	# The window: the workshop seen from above, live, you in it.
	_block(w, "FrameTop", Vector3(16, 7.7, -47.1), Vector3(12.8, 0.4, 0.2), "steel")
	_block(w, "FrameFoot", Vector3(16, 1.3, -47.1), Vector3(12.8, 0.4, 0.2), "steel")
	for s in [-1, 1]:
		_block(w, "FrameSide", Vector3(16 + s * 6.2, 4.5, -47.1), Vector3(0.4, 6.8, 0.2), "steel")
	var eye := Marker3D.new()
	eye.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)) * Basis.from_scale(Vector3.ONE * 2.8), Vector3(16, 8.6, -35.2))
	_own(w, eye, "MonitorEye")
	var screen := _portal(w, "Monitor", Vector3(16, 1.5, -47.15), 0.0, Vector2(12, 6))
	screen.traversable = false
	screen.target = eye
	_gaze(w, "Watching", Vector3(16, 4.5, -47), ["It watches you here too."], 3.0, 30.0)
	var spots := [Vector3(6, 0, -45), Vector3(26, 0, -45), Vector3(16, 0, -46), Vector3(4, 0, -34), Vector3(28, 0, -34), Vector3(16, 0, -38)]
	var w1 := _fight(w, "Work1", ["believer", "fast", "ranged", "frenzied", "believer", "bloated"], spots,
		Vector3(16, 1.5, -26), Vector3(28, 3, 2), [door], [], 0)
	w1.lines = PackedStringArray(["This is where they make guards."])
	var w2 := _fight(w, "Work2", ["fast", "fast", "ranged", "bound", "frenzied", "ranged"], spots, Vector3.ZERO, Vector3.ZERO, [door], [], 1)
	var w3 := _fight(w, "Work3", ["choirmaster", "bloated", "ranged", "frenzied", "fast", "believer", "bound"], spots, Vector3.ZERO, Vector3.ZERO, [door], [], 2)
	w3.lines = PackedStringArray(["The last of the shift."])
	for pair in [[w1, w2], [w2, w3]]:
		pair[1].after = pair[0]
		pair[1].first_delay = 1.5
		pair[0].cleared.connect(pair[1].start, CONNECT_PERSIST)
	return w3


# 6. Back over the intake, upside down: you walk its ceiling, and the guards' barracks hang over you.
func _abattoir_upside(h: float, after: Encounter) -> void:
	var u := _group("Upside")
	_block(u, "Ground", Vector3(0, 5.75, 32.2), Vector3(10.8, 0.5, 23.6), "floor")
	_block(u, "Ground", Vector3(0, 5.75, 51.7), Vector3(10.8, 0.5, 9.4), "floor")
	for s in [-1, 1]:
		_block(u, "Ground", Vector3(s * 3.3, 5.75, 45.5), Vector3(4.2, 0.5, 3.0), "floor")
		_block(u, "Wall", Vector3(s * 5.2, 9.95, 38.4), Vector3(0.4, 8.9, 36), "plate", 0.4, 0.6)
	_block(u, "Top", Vector3(0, h + 0.2, 38.4), Vector3(10.8, 0.4, 36), "plate", 0.2, 0.4)
	_block(u, "End", Vector3(0, 9.95, 56.2), Vector3(10.8, 8.9, 0.4), "plate", 0.4, 0.6)
	_block(u, "ExitDark", Vector3(0, h - 1.5, 55.95), Vector3(2.4, 3.0, 0.1), "black", 0, 0, false)
	for s in [-1, 1]:
		_block(u, "ExitSide", Vector3(s * 1.35, h - 1.5, 55.9), Vector3(0.3, 3.0, 0.2), "wood")
	_block(u, "ExitHead", Vector3(0, h - 3.1, 55.9), Vector3(3.0, 0.3, 0.2), "wood")
	for z in [24.0, 28.0, 32.0, 36.0, 40.0, 50.0, 54.0]:
		_prop(u, "bed", Vector3(-4, 6, z), FACE_E)
		_prop(u, "bed", Vector3(4, 6, z), FACE_W)
	for z in [30.0, 52.0]:
		_prop(u, "table", Vector3(0, 6, z))
		_prop(u, "chair", Vector3(-1.2, 6, z), FACE_E)
		_prop(u, "chair", Vector3(1.2, 6, z), FACE_W)
		_prop(u, "candle", Vector3(0, 6.86, z), 0, {"light_energy": 2.0, "light_range": 7.0})
	for z in [26.0, 38.0, 50.0]:
		_prop(u, "lamp", Vector3(0, h, z), 0, {"length": 1.4, "light_energy": 3.0, "light_range": 10.0})
	var zone := _gzone(u, "UpsideDown", Vector3(0, h - 1.3, 38.2), Vector3(10, 2.6, 36), Vector3(0, 0, PI))
	zone.after = after
	var focus := Marker3D.new()
	focus.position = Vector3(0, h - 1.4, 56)
	_own(u, focus, "ExitSpot")
	_dolly(u, "Rush", Vector3(0, h - 1.3, 40), Vector3(10, 2.6, 28), focus, -0.6)
	_warp(u, "Sick", Vector3(0, 12, 38), Vector3(10, 4, 36), 0.25, 0.15, 0.01, 0.12)
	_gaze(u, "WayIn", Vector3(0, 6, 45.5), ["That is where you came in. Nobody ever looks up."], 1.2, 9.0)
	var fight := _fight(u, "Barracks", ["ranged", "ranged", "ranged", "choirmaster"],
		[Vector3(-2, 6, 38), Vector3(2.5, 6, 49), Vector3(-2.5, 6, 42), Vector3(1.5, 6, 34)],
		Vector3(0, h - 1.3, 26), Vector3(10, 2.6, 1.5), [], [], 1)
	fight.lines = PackedStringArray(["Back over the way you came in."])
	var x := _exit(u, Vector3(0, h - 1.4, 55.3), Vector3(2.8, 2.6, 1.0), "abattoir", ["Above the slaughterhouse there is a house. Clean windows. A fire in the grate.", "You are expected."])
	x.after = fight


# Nothing to fight. Every room is wrong in its own way.
func _rooms() -> void:
	_level("THE ROOMS", ["They rebuilt this part so that no road leads out."], -1,
		Vector3(0, 1, 5), Color(0.62, 0.52, 0.42), 0.9, Color(0.03, 0.02, 0.017), 0.012)
	root.bake_navigation = false
	var door := Vector2(2.4, 2.9)

	# 1. Four rooms in the space of one. Walk round the pillar and you are in the next.
	var sheets: Array = []
	for i in 4:
		var g := _group("Round%d" % i)
		var c := Vector3(i * 60, 0, 0)
		_room(g, c, Vector3(14, 4.5, 14), "plaster", "wood", "ceiling", {"n": [0, door.x, door.y]} if i == 2 else {})
		_block(g, "Pillar", c + Vector3(0, 2.25, 0), Vector3(4, 4.5, 4), "plaster")
		for p in [Vector3(-4.5, 4.5, 0), Vector3(4.5, 4.5, 4.5), Vector3(4.5, 4.5, -4.5)]:
			_prop(g, "lamp", c + p, 0, {"length": 0.8, "light_energy": 2.6, "light_range": 9.0})
		_prop(g, "table", c + Vector3(-5.4, 0, 0), FACE_E)
		for k in 3 - mini(i, 3):              # one plate fewer each time round
			_block(g, "Plate", c + Vector3(-5.4, 0.88, -0.7 + k * 0.7), Vector3(0.3, 0.03, 0.3), "bone", 0, 0, false)
			_prop(g, "chair", c + Vector3(-4.2, 0, -0.7 + k * 0.7), FACE_W)
		for k in 2:
			_prop(g, "portrait", c + Vector3(-2.5 + k * 5.0, 1.9, 6.96), FACE_N)
		sheets.append([_portal(g, "SheetA", c + Vector3(4.5, 0, 0), N, Vector2(5, 4.5)), _portal(g, "SheetB", c + Vector3(4.5, 0, 0), FACE_N, Vector2(5, 4.5))])
	for i in 4:
		_pair(sheets[i][0], sheets[(i + 1) % 4][1])
	sheets[0][0].lines = PackedStringArray(["There was no door.", "It only looks like the same room. Count the plates."])
	_gaze(root.get_node("Round0"), "Plates0", Vector3(-5.4, 0.95, 0), ["Three plates."], 0.9, 4.0)
	_gaze(root.get_node("Round1"), "Plates1", Vector3(54.6, 0.95, 0), ["Two plates."], 0.9, 4.0)
	_gaze(root.get_node("Round2"), "Plates2", Vector3(114.6, 0.95, 0), ["One. You are getting somewhere."], 0.9, 4.0)
	_gaze(root.get_node("Round3"), "Plates3", Vector3(174.6, 0.95, 0), ["None. This one was built for you."], 0.9, 4.0)
	var r2: Node = root.get_node("Round2")
	_pocket(r2, _at(Vector3(120, 0, -7.1), Vector3.BACK), door, "wood")
	var out1 := _door_at(r2, "NorthDoor", _at(Vector3(120, 0, -7.1), Vector3.BACK), door)

	# 2. Two tunnels through one wall. The long one is short and the short one is long.
	var t := _group("Tunnels")
	var tc := Vector3(0, 0, 200)
	_room(t, tc, Vector3(22, 5, 24), "plaster", "wood", "ceiling", {"s": [0, door.x, door.y], "n": [0, door.x, door.y]})
	_sheet(t, "Divide", Transform3D(Basis(), tc + Vector3(0, 2.5, 0.2)), Vector2(22, 5), [Rect2(-6.2, -2.5, 2.4, 2.8), Rect2(3.8, -2.5, 2.4, 2.8)], "plaster")
	for k in [[-5.0, 12.0, 2.0, "Long"], [5.0, 3.6, 28.0, "Short"]]:
		var out_len: float = k[1]
		var in_len: float = k[2]
		var m := tc + Vector3(k[0], 0, 0)
		for s in [-1, 1]:
			_block(t, k[3] + "Side", m + Vector3(s * 1.35, 1.6, 0), Vector3(0.3, 3.2, out_len), "dark_brick")
		_block(t, k[3] + "Roof", m + Vector3(0, 3.0, 0), Vector3(3.0, 0.4, out_len), "dark_brick")
		var far := tc + Vector3(70 + k[0] * 3, 0, 0)
		var full := in_len + 4.0
		_block(t, "In" + k[3] + "Floor", far + Vector3(0, -0.25, 0), Vector3(3, 0.5, full), "wood")
		_block(t, "In" + k[3] + "Roof", far + Vector3(0, 3.0, 0), Vector3(3, 0.4, full), "dark_brick")
		for s in [-1, 1]:
			_block(t, "In" + k[3] + "Side", far + Vector3(s * 1.35, 1.6, 0), Vector3(0.3, 3.2, full), "dark_brick")
		for z in range(int(in_len / 7.0)):
			_lamp(t, far + Vector3(0, 2.4, in_len * 0.5 - 3.5 - z * 7.0), Color(1.0, 0.6, 0.35), 1.6, 5.5)
		for s in [1, -1]:
			var mouth := _door_at(t, k[3] + "Mouth%d" % s, _at(m + Vector3(0, 0, s * (out_len * 0.5 - 0.1)), Vector3(0, 0, s)), Vector2(2.4, 2.8))
			var inner := _door_at(t, k[3] + "Inner%d" % s, _at(far + Vector3(0, 0, s * in_len * 0.5), Vector3(0, 0, -s)), Vector2(2.4, 2.8))
			_pair(mouth, inner)
	for p in [Vector3(-9, 5, 8), Vector3(9, 5, 8), Vector3(0, 5, 5), Vector3(-9, 5, -8), Vector3(9, 5, -8)]:
		_prop(t, "lamp", tc + p, 0, {"length": 0.8, "light_energy": 2.8, "light_range": 11.0})
	_gaze(t, "LongSays", tc + Vector3(-5, 1.6, 5.9), ["Twelve steps long from the outside. Trust nothing down here that you can measure."], 1.2, 7.0)
	_gaze(t, "ShortSays", tc + Vector3(5, 1.6, 1.8), ["A wall you could reach across."], 1.2, 7.0)
	_pocket(t, _at(tc + Vector3(0, 0, 12.1), Vector3.FORWARD), door, "wood")
	_pocket(t, _at(tc + Vector3(0, 0, -12.1), Vector3.BACK), door, "wood")
	_pair(out1, _door_at(t, "SouthDoor", _at(tc + Vector3(0, 0, 12.1), Vector3.FORWARD), door))
	var out2 := _door_at(t, "NorthDoor", _at(tc + Vector3(0, 0, -12.1), Vector3.BACK), door)

	# 3. One cube, three floors: the floor, then the west wall, then the ceiling.
	var q := _group("Cube")
	var cc := Vector3(0, 5, -200)
	q.position = cc
	var dw := door.x
	var dh := door.y
	_sheet(q, "Floor", Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, -5, 0)), Vector2(10.8, 10.8), [], "wood")
	_sheet(q, "Ceiling", Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), Vector3(0, 5, 0)), Vector2(10.8, 10.8), [], "wood")
	_sheet(q, "West", Transform3D(Basis(Vector3.UP, FACE_E), Vector3(-5, 0, 0)), Vector2(10, 10), [], "wood")
	_sheet(q, "East", Transform3D(Basis(Vector3.UP, FACE_W), Vector3(5, 0, 0)), Vector2(10, 10), [Rect2(-dw * 0.5, 5 - dh, dw, dh)], "plaster")
	_sheet(q, "North", Transform3D(Basis(), Vector3(0, 0, -5)), Vector2(10, 10),
		[Rect2(-dw * 0.5, -5, dw, dh), Rect2(-5, -dw * 0.5, dh, dw), Rect2(1.8, 5 - dh, dw, dh)], "plaster")
	_sheet(q, "South", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 5)), Vector2(10, 10),
		[Rect2(-3.2, -5, dw, dh), Rect2(5 - dh, -dw * 0.5, dh, dw)], "plaster")
	var cube := {
		"In": _at(Vector3(2, -5, 5.1), Vector3.FORWARD),
		"OnFloor": _at(Vector3(0, -5, -5.1), Vector3.BACK),
		"ToWall": _at(Vector3(-5, 0, 5.1), Vector3.FORWARD, Vector3.RIGHT),
		"OnWall": _at(Vector3(-5, 0, -5.1), Vector3.BACK, Vector3.RIGHT),
		"ToCeiling": _at(Vector3(5.1, 5, 0), Vector3.LEFT, Vector3.DOWN),
		"Out": _at(Vector3(3, 5, -5.1), Vector3.BACK, Vector3.DOWN),
	}
	var doors := {}
	for id in cube:
		_pocket(q, cube[id], door, "wood")
		doors[id] = _door_at(q, id, cube[id], door)
	_pair(out2, doors["In"])
	_pair(doors["OnFloor"], doors["ToWall"])
	_pair(doors["OnWall"], doors["ToCeiling"])
	doors["OnFloor"].lines = PackedStringArray(["The table is on the wall. So are you."])
	doors["OnWall"].lines = PackedStringArray(["Every floor is a wall to somebody. Keep walking."])
	for f in [_at(Vector3(0, -5, 0), Vector3.BACK), _at(Vector3(-5, 0, 0), Vector3.BACK, Vector3.RIGHT), _at(Vector3(0, 5, 0), Vector3.BACK, Vector3.DOWN)]:
		var h := Node3D.new()
		h.transform = f
		_own(q, h, "Set")
		_prop(h, "table", Vector3(-2.6, 0, 0), FACE_E)
		_prop(h, "chair", Vector3(-1.3, 0, 0.4), FACE_W)
		_prop(h, "candle", Vector3(-2.6, 0.86, 0), 0, {"light_energy": 2.4, "light_range": 9.0})
		_prop(h, "barrel", Vector3(4.2, 0, 4.2))

	# 4. A room with a box in it. The room is in the box.
	var b := _group("BoxRoom")
	var bc := Vector3(0, 0, -400)
	_room(b, bc, Vector3(10, 5, 10), "plaster", "wood", "ceiling", {"s": [0, door.x, door.y], "n": [0, door.x, door.y]})
	b.get_node("Ceiling").free()
	_pocket(b, _at(bc + Vector3(0, 0, 5.1), Vector3.FORWARD), door, "wood")
	_pocket(b, _at(bc + Vector3(0, 0, -5.1), Vector3.BACK), door, "wood")
	_pair(doors["Out"], _door_at(b, "SouthDoor", _at(bc + Vector3(0, 0, 5.1), Vector3.FORWARD), door))
	var out4 := _door_at(b, "NorthDoor", _at(bc + Vector3(0, 0, -5.1), Vector3.BACK), door)
	var face_up := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var face_down := Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN)
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3.BACK
		_block(b, "BoxSide%d" % k, bc + d * 1.03 + Vector3(0, 0.5, 0), Vector3(2.12, 1.0, 0.06), "wood").rotation.y = k * PI * 0.5
	_block(b, "BoxFill", bc + Vector3(0, 0.49, 0), Vector3(1.96, 0.98, 1.96), "black").visible = false
	for w in [["IntoTheBox", 1.0, face_up, 2.0, 5.0, 5.0], ["OutOfTheBox", 5.0, face_down, 10.0, 1.0, 0.2]]:
		var view := Marker3D.new()
		view.transform = Transform3D(w[2] * Basis.from_scale(Vector3.ONE * w[5]), bc + Vector3(0, w[4], 0))
		_own(b, view, w[0] + "View")
		var p := _portal(b, w[0], Vector3.ZERO, 0.0, Vector2(w[3], w[3]))
		p.transform = Transform3D(w[2], bc + Vector3(0, w[1], 0))
		p.traversable = false
		p.recursive = true
		p.target = view
	for s in [-1, 1]:
		_prop(b, "candle", bc + Vector3(s * 4.2, 0.0, -4.2), 0, {"light_energy": 2.6, "light_range": 9.0})
		_prop(b, "chair", bc + Vector3(s * 3.6, 0, 2.6), 0.6 * s)
	_prop(b, "bed", bc + Vector3(-3.8, 0, -1.5))
	_gaze(b, "BoxSays", bc + Vector3(0, 1.0, 0), ["A cell inside a cell inside a cell.", "Do not look up."], 1.1, 3.0)

	# 5. The floor gives way, and goes on giving way.
	var e := _group("Well")
	var ec := Vector3(0, 0, -600)
	_room(e, ec, Vector3(10, 6, 10), "plaster", "wood", "ceiling", {"s": [0, door.x, door.y]})
	e.get_node("Floor").free()
	e.get_node("Ceiling").free()
	var hole := Rect2(-2, -2, 4, 4)
	_sheet(e, "Floor", Transform3D(face_up, ec), Vector2(10.8, 10.8), [hole], "wood")
	_sheet(e, "Ceiling", Transform3D(face_down, ec + Vector3(0, 6, 0)), Vector2(10.8, 10.8), [hole], "ceiling")
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3.BACK
		_block(e, "Shaft%d" % k, ec + d * 2.2 + Vector3(0, -15.4, 0), Vector3(4.8, 30, 0.4), "dark_brick").rotation.y = k * PI * 0.5
		_block(e, "Above%d" % k, ec + d * 2.2 + Vector3(0, 7.9, 0), Vector3(4.8, 3, 0.4), "black").rotation.y = k * PI * 0.5
	_block(e, "AboveCap", ec + Vector3(0, 9.5, 0), Vector3(5, 0.2, 5), "black")
	_block(e, "Bottom", ec + Vector3(0, -30.5, 0), Vector3(5, 0.5, 5), "black")
	_pocket(e, _at(ec + Vector3(0, 0, 5.1), Vector3.FORWARD), door, "wood")
	_pair(out4, _door_at(e, "SouthDoor", _at(ec + Vector3(0, 0, 5.1), Vector3.FORWARD), door))
	var down := _portal(e, "Down", Vector3.ZERO, 0.0, Vector2(4, 4))
	down.transform = Transform3D(face_up, ec)
	var above := _portal(e, "Above", Vector3.ZERO, 0.0, Vector2(4, 4))
	above.transform = Transform3D(face_down, ec + Vector3(0, 6, 0))
	_pair(down, above)
	down.recursive = true
	above.recursive = true
	down.max_crossings = 14
	down.jolt = 0.12
	# Falling turns the world round you.
	_warp(e, "Spin", ec + Vector3(0, 3, 0), Vector3(4, 10, 4), 0.35, 0.8, 0.012, 0.0)
	down.lines = PackedStringArray(["It was meant to hold you forever.", "", "", "", "Forever has a bottom. You have found it before."])
	for s in [-1, 1]:
		_prop(e, "candle", ec + Vector3(s * 3.4, 0, 3.4), 0, {"light_energy": 2.6, "light_range": 10.0})
		_prop(e, "portrait", ec + Vector3(s * 4.96, 2.2, 0), FACE_W if s > 0 else FACE_E)
		_prop(e, "chair", ec + Vector3(s * 3.6, 0, -3.4), FACE_N)
	_gaze(e, "WellSays", ec + Vector3(0, 0.1, 0), ["That is your hat, down there."], 2.0, 6.0)
	_exit(e, ec + Vector3(0, -16, 0), Vector3(4.4, 4, 4.4), "rooms", ["You land on tiles, in front of something with its sleeves rolled up."])


# The nursery, at its own size or as it looks to something the size of a doll.
func _nursery(g: Node, at: Vector3, k: float, doors: Dictionary) -> void:
	var big := k > 1.0
	_room(g, at, Vector3(9, 3.6, 9) * k, "giant_paper" if big else "plaster", "giant_wood" if big else "wood", "ceiling", doors)
	for p in [["bed", Vector3(3.2, 0, -2.6), N], ["chair", Vector3(-2.6, 0, 3.4), FACE_N], ["table", Vector3(0.3, 0, 3.7), N], ["barrel", Vector3(3.8, 0, 3.8), N], ["candle", Vector3(0.3, 0.86, 3.7), N], ["candle", Vector3(3.9, 0, -4.1), N]]:
		var more := {"light_energy": 3.4, "light_range": 46.0} if big else {"light_energy": 2.0, "light_range": 8.0}
		_prop(g, p[0], at + p[1] * k, p[2], more).scale = Vector3.ONE * k
	for s in [-1, 1]:
		_block(g, "DollSide", at + Vector3(2.75, 0.5, 1.6 + s * 0.72) * k, Vector3(0.7, 1.0, 0.06) * k, "giant_wood" if big else "wood")
	_block(g, "DollBack", at + Vector3(3.07, 0.5, 1.6) * k, Vector3(0.06, 1.0, 1.5) * k, "giant_wood" if big else "wood")
	_block(g, "DollRoof", at + Vector3(2.72, 1.0, 1.6) * k, Vector3(0.84, 0.08, 1.64) * k, "carpet")
	for s in [-1, 1]:                # the wardrobe's doors
		_block(g, "Leaf", at + Vector3(-2.5 + s * 0.95, 1.15, -4.2) * k, Vector3(0.6, 2.3, 0.06) * k, "giant_wood" if big else "wood").rotation.y = -s * 0.9
	_block(g, "WardrobeTop", at + Vector3(-2.5, 2.35, -4.3) * k, Vector3(1.6, 0.14, 0.4) * k, "giant_wood" if big else "wood")


func _mansion() -> void:
	_level("THE GUEST HOUSE", ["The Guest House. Nobody who sits down here ever gets up again."], -1,
		Vector3(0, 1, 9), Color(0.62, 0.5, 0.4), 0.7, Color(0.04, 0.025, 0.02), 0.012)
	var doll := Vector2(1.38, 0.96)          # the front of the dollhouse
	# Gallery: it has no ends. That is you, down there.
	var a := _group("Gallery")
	_room(a, Vector3(0, 0, 0), Vector3(7, 4.6, 32), "plaster", "wood", "ceiling", {"e": [7, 1.6, 2.6], "w": [-1.3, 1.6, 2.2, 0.35]})
	_block(a, "Runner", Vector3(0, 0.01, 0), Vector3(2.4, 0.04, 32), "carpet", 0, 0, false)
	for z in [9.5, 3.5, -8.5]:
		_prop(a, "portrait", Vector3(-3.46, 2.0, z), FACE_E)
		_prop(a, "portrait", Vector3(3.46, 2.0, z - 1.0), FACE_W)
	for z in [10.5, 1.0, -10.5]:
		for s in [-1, 1]:
			_block(a, "Stand", Vector3(s * 3.1, 0.5, z), Vector3(0.4, 1.0, 0.4), "gold")
			_prop(a, "candle", Vector3(s * 3.1, 1.0, z), 0, {"light_energy": 1.5, "light_range": 7.5})
	var far := _portal(a, "NorthEnd", Vector3(0, 0, -13), N, Vector2(7, 4.6))
	var near := _portal(a, "SouthEnd", Vector3(0, 0, 13), FACE_N, Vector2(7, 4.6))
	_pair(far, near)
	far.recursive = true
	near.recursive = true
	far.lines = PackedStringArray(["The hall goes on. It is the same hall.", "Somebody is walking in front of you. They stop when you stop.", "There is only one door in here. It is behind the last candle."])
	var m1 := _portal(a, "MirrorWest", Vector3(-3.44, 0.5, -4), FACE_E, Vector2(1.8, 2.8))
	var m2 := _portal(a, "MirrorEast", Vector3(3.44, 0.5, -4), FACE_W, Vector2(1.8, 2.8))
	_pair(m1, m2)
	for m in [m1, m2]:
		m.recursive = true
		m.traversable = false
		m.render_distance = 12.0
		var sx: float = signf(m.position.x)
		for s in [-1, 1]:
			_block(a, "MirrorFrame", Vector3(sx * 3.42, 1.9, -4 + s * 0.98), Vector3(0.16, 3.0, 0.16), "gold", 0, 0, false)
		for y in [0.42, 3.38]:
			_block(a, "MirrorFrame", Vector3(sx * 3.42, y, -4), Vector3(0.16, 0.16, 2.1), "gold", 0, 0, false)
	_gaze(a, "Faceless", Vector3(-3.4, 2.0, 3.5), ["A family. They left a space in the middle for you."], 0.6, 4.0)
	_gaze(a, "Mirror", Vector3(-3.4, 1.9, -4), ["Even the mirrors are only guessing at your face."], 0.9, 4.5)
	_mansion_studio(a)
	# The nursery, and the nursery from inside the wardrobe.
	var b := _group("Nursery")
	var bc := Vector3(8.82, 0, 7)
	var wardrobe := Vector2(1.2, 2.2)
	_nursery(b, bc, 1.0, {"w": [0, 1.6, 2.6], "n": [-2.5, wardrobe.x, wardrobe.y]})
	var small := _portal(b, "Dollhouse", bc + Vector3(2.45, 0.0, 1.6), FACE_W, doll)
	small.traversable = false
	small.render_distance = 10.0
	var g := _group("GiantNursery")
	var k := 6.0
	var gc := Vector3(300, 0, 0)
	_nursery(g, gc, k, {"n": [6, wardrobe.x, wardrobe.y]})
	_block(g, "DoorDark", gc + Vector3(-26.9, 8, 0), Vector3(0.2, 16, 9.6), "black")
	_eyes(g, gc + Vector3(-26.7, 9, 0), FACE_E, Vector2(0.1, 0.1), 1, 8.0, 3)
	var sill_b := _at(bc + Vector3(-2.5, 0, -4.6), Vector3.BACK)
	var sill_g := _at(gc + Vector3(6, 0, -27.1), Vector3.BACK)
	_pocket(b, sill_b, wardrobe, "wood")
	_pocket(g, sill_g, wardrobe, "wood")
	var go_small := _door_at(b, "Wardrobe", sill_b, wardrobe)
	_pair(go_small, _door_at(g, "MouseHole", sill_g, wardrobe))
	go_small.lines = PackedStringArray(["That was the trap. You are about as tall as a candle now."])
	for x in [-13, 13]:
		_lamp(g, gc + Vector3(x, 12, 0), Color(1.0, 0.7, 0.42), 4.0, 42.0)
	_lamp(b, bc + Vector3(-2.5, 1.8, -3.6), Color(0.7, 0.8, 1.0), 1.6, 4.0)
	_gaze(b, "DollhousePoint", bc + Vector3(2.5, 0.5, 1.6), ["A doll's house. Her guests are kept in it.", "That is her, standing in the big room."], 0.8, 3.6)
	_gaze(b, "Bed", bc + Vector3(3.2, 0.7, -2.6), ["The bed is made. There is a name on the pillow: the one who left."], 0.8, 3.0)
	_gaze(b, "WardrobeSays", bc + Vector3(-2.5, 1.2, -4.5), ["There is a draught coming out of the wardrobe."], 0.7, 3.5)
	_gaze(g, "EyeSays", gc + Vector3(-26.7, 9, 0), ["The Wheel. It has found you. It does not blink any more."], 4.0, 60.0)
	# The ballroom, laid for guests who never came, until you did.
	var c := _group("Ballroom")
	c.position.z = -30
	_room(c, Vector3(0, 0, -30), Vector3(28, 8, 32.4), "plaster", "marble", "ceiling", {"s": [0, doll.x * k, doll.y * k], "n": [0, 2.8, 3.2]})
	for x in [-10, 10]:
		for z in [-20, -30, -40]:
			_prop(c, "column", Vector3(x, 0, z), 0, {"length": 8.0})
			_block(c, "Stand", Vector3(x * 0.82, 0.5, z), Vector3(0.4, 1.0, 0.4), "gold")
			_prop(c, "candle", Vector3(x * 0.82, 1.0, z), 0, {"light_energy": 2.6, "light_range": 12.0})
	for p in [Vector3(-12, 0, -25), Vector3(12, 0, -25), Vector3(-12, 0, -36), Vector3(12, 0, -36)]:
		_prop(c, "table", p, FACE_E)
	_block(c, "Carpet", Vector3(0, 0.01, -30), Vector3(9, 0.04, 22), "carpet", 0, 0, false)
	var out := _door(c, "WayOut", Vector3(0, 1.6, -46.4), Vector3(2.8, 3.2, 0.3))
	var way_in := _door(c, "WayIn", Vector3(0, doll.y * k * 0.5, -14.4), Vector3(doll.x * k + 0.4, doll.y * k, 0.3), true)
	# Its front wall is the open front of the dollhouse.
	_pocket(c, _at(Vector3(0, 0, -13.9), Vector3.FORWARD), doll * k, "marble", 2.4)
	var front := _door_at(c, "DollFront", _at(Vector3(0, 0, -13.9), Vector3.FORWARD), doll * k)
	_pair(front, _door_at(g, "GiantDollhouse", _at(gc + Vector3(2.45, 0, 1.6) * k, Vector3.LEFT), doll * k))
	front.lines = PackedStringArray(["", "The Hostess. She has never lost a guest."])
	var view := Marker3D.new()
	view.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(0, doll.y * k * 0.5, -13.9))
	_own(c, view, "DollhouseView")
	small.target = view
	var w := HostessScene.new()
	_own(root, w, "HostessScene")
	w.position = Vector3(0, 0, -62)
	var ghost := Ghost.new()
	_own(w, ghost, "Hostess")
	w.ghost = ghost
	for p in [Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-7, 0, 6), Vector3(7, 0, 6), Vector3(0, 0, -10), Vector3(0, 0, 0)]:
		_marker(w, p)
	var rounds := [["believer", "believer"], ["believer", "fast", "believer", "frenzied"], ["ranged", "fast", "believer", "fast", "bound"]]
	for i in 3:
		var e := _fight(w, "Guests%d" % (i + 1), rounds[i], [Vector3(-11, 0, -12), Vector3(11, 0, -12), Vector3(11, 0, 9), Vector3(-11, 0, 9)],
			Vector3.ZERO, Vector3.ZERO, [way_in] if i == 0 else [], [], 1)
		e.first_delay = 2.0
	w.reward.append(out)
	w.reward.append(way_in)
	_checkpoint(c, Vector3(0, 1.5, -16.6), Vector3(26, 3, 1.4))
	var start := _say(c, "SheTurns", Vector3(0, 1.5, -20), Vector3(20, 3, 2), ["She cannot be shot, and she only moves when you look away.", "So do not look away."])
	start.entered.connect(w.start, CONNECT_PERSIST)
	_mansion_vestibule(c)
	_mansion_dining(c)


# Behind the ballroom: where the guests leave their coats, and sign the book.
# A painting in the gallery that is a doorway (space/painting.gd over a portal): her studio, where
# every guest sat for her before she kept them. The way back hangs in the studio as a painting too.
func _mansion_studio(a: Node) -> void:
	var size := Vector2(1.6, 2.2)
	var sill := 0.35                       # it hangs on the wall: two steps up into it
	_niche(a, Vector3(-3.9, sill, -1.3), FACE_E, size)
	var into := _portal(a, "IntoThePainting", Vector3(-3.6, sill, -1.3), FACE_E, size)
	into.lines = PackedStringArray(["You step into the paint. It is still wet."])
	_frame(a, Vector3(-3.42, sill, -1.3), FACE_E, size)
	_lamp(a, Vector3(-3.1, sill + size.y + 0.35, -1.3), Color(1.0, 0.8, 0.55), 1.6, 3.5)
	_stairs(a, Vector3(-2.7, 0, -1.3), PI * 0.5, 0.8, sill, size.x, "wood")
	_gaze(a, "PaintingSays", Vector3(-3.4, 1.5, -1.3), ["A painting of a studio. The candles in it are burning."], 0.9, 5.0)
	var s := _group("Studio")
	var c := Vector3(600, 0, 0)
	_room(s, c, Vector3(8, 3.6, 8), "plaster", "wood", "ceiling", {"e": [0, size.x, size.y, sill]})
	_niche(s, c + Vector3(4.4, sill, 0), FACE_W, size)
	var back := _portal(s, "OutOfThePainting", c + Vector3(4.1, sill, 0), FACE_W, size)
	_frame(s, c + Vector3(3.92, sill, 0), FACE_W, size)
	_lamp(s, c + Vector3(3.6, sill + size.y + 0.35, 0), Color(1.0, 0.8, 0.55), 1.2, 3.0)
	_stairs(s, c + Vector3(3.2, 0, 0), -PI * 0.5, 0.8, sill, size.x, "wood")
	_pair(into, back)
	for p in [into, back]:
		p.render_distance = 14.0
		var paint := Painting.new()
		paint.size = size
		paint.transform = p.transform
		_own(p.get_parent(), paint, p.name + "Paint")
	for x in [-2.4, 0.0, 2.4]:
		_prop(s, "portrait", c + Vector3(x, 2.1, -3.96), N)
		_prop(s, "portrait", c + Vector3(-3.96, 2.1, x), FACE_E)
	_prop(s, "table", c + Vector3(0.5, 0, 1.6))
	_prop(s, "candle", c + Vector3(0.2, 0.86, 1.6), 0, {"light_energy": 1.6, "light_range": 6.0})
	_prop(s, "candle", c + Vector3(0.9, 0.86, 1.4), 0, {"light_energy": 1.2, "light_range": 5.0})
	_prop(s, "chair", c + Vector3(-2.0, 0, -0.4), FACE_E)
	_prop(s, "sitter", c + Vector3(-2.0, 0, -0.4), FACE_E)
	# The easel, and on it the one she has not finished.
	for sx in [-0.35, 0.35]:
		_block(s, "EaselLeg", c + Vector3(0.6, 0.85, -0.6 + sx), Vector3(0.06, 1.7, 0.06), "wood", 0, 0, false).rotation.z = 0.12
	_block(s, "Canvas", c + Vector3(0.52, 1.35, -0.6), Vector3(0.04, 1.0, 0.8), "paper", 0, 0, false).rotation.z = 0.12
	_gaze(s, "Unfinished", c + Vector3(0.52, 1.35, -0.6), ["This one is you. She began it nine years ago.", "The face is still empty."], 0.6, 3.5)
	for i in 3:
		var ghost := Ghost.new()
		_own(s, ghost, "Sitting%d" % i)
		ghost.height = 1.55 + 0.08 * i
		ghost.solid = 0.4
		ghost.position = c + Vector3(-1.6 + i * 1.6, 0, -3.0)
	_gaze(s, "Posed", c + Vector3(0, 1.4, -3.0), ["Her guests. They are still sitting for her.", "They are not allowed to move."], 1.2, 5.0)
	_lamp(s, c + Vector3(0, 3.0, 0), Color(1.0, 0.75, 0.5), 2.0, 9.0)


# A gilt frame on a wall around a doorway `size` big. `at`: middle of the sill on the wall's face.
func _frame(g: Node, at: Vector3, yaw: float, size: Vector2) -> void:
	var b := Basis(Vector3.UP, yaw)
	for sx in [-1, 1]:
		_block(g, "Frame", at + b * Vector3(sx * (size.x * 0.5 + 0.09), size.y * 0.5, 0), Vector3(0.18, size.y + 0.36, 0.14), "gold", 0, 0, false).rotation.y = yaw
	_block(g, "Frame", at + b * Vector3(0, size.y + 0.09, 0), Vector3(size.x + 0.36, 0.18, 0.14), "gold", 0, 0, false).rotation.y = yaw
	_block(g, "Frame", at + b * Vector3(0, 0.02, 0), Vector3(size.x + 0.36, 0.04, 0.14), "gold", 0, 0, false).rotation.y = yaw


func _mansion_vestibule(c: Node) -> void:
	var v := _group("Vestibule")
	v.position = c.position
	_room(v, Vector3(0, 0, -50.6), Vector3(6, 4, 8), "plaster", "wood", "ceiling", {"s": [0, 2.8, 3.2], "n": [0, 2.4, 3.0]})
	_block(v, "Runner", Vector3(0, 0.01, -50.6), Vector3(1.6, 0.04, 8), "carpet", 0, 0, false)
	for i in 6:
		var z := -47.6 - i * 1.15
		_block(v, "Peg", Vector3(-2.9, 1.9, z), Vector3(0.2, 0.06, 0.06), "gold", 0, 0, false)
		if i != 3:
			_block(v, "Coat", Vector3(-2.82, 1.35, z), Vector3(0.14, 1.1, 0.5), "cloth", 0, 0.3, false)
	_block(v, "Lectern", Vector3(2.4, 0.55, -51), Vector3(0.6, 1.1, 0.8), "wood")
	_block(v, "Book", Vector3(2.4, 1.13, -51), Vector3(0.45, 0.06, 0.6), "paper", 0, 0, false)
	_prop(v, "candle", Vector3(2.45, 1.16, -51.45), 0, {"light_energy": 1.8, "light_range": 6.0})
	_gaze(v, "GuestBook", Vector3(2.4, 1.15, -51), ["The guest book. Hundreds of names signed in. Not one signed out.",
		"One line is scratched through so hard the pen went through the page. Yours."], 0.5, 3.0)
	_gaze(v, "Coats", Vector3(-2.8, 1.4, -50), ["A coat on every peg. Their owners never needed them again.", "One peg is empty. It was yours."], 0.8, 3.5)


# The dining room. She lays a place for everyone she keeps, and they sit down whenever you look
# at something else. When the last of them is seated, supper starts.
func _mansion_dining(c: Node) -> void:
	var d := _group("Dining")
	d.position = c.position
	var cz := -70.6
	_room(d, Vector3(0, 0, cz), Vector3(12, 5, 32), "plaster", "wood", "ceiling", {"s": [0, 2.4, 3.0], "n": [0, 2.8, 3.2]})
	_block(d, "Table", Vector3(0, 0.78, cz - 1), Vector3(2.2, 0.08, 24), "wood", 0, 0.3)
	_block(d, "TableFoot", Vector3(0, 0.37, cz - 1), Vector3(1.2, 0.74, 23), "wood")
	_block(d, "Cloth", Vector3(0, 0.83, cz - 1), Vector3(1.0, 0.02, 24), "cloth", 0, 0.6, false)
	for z in [cz + 8, cz, cz - 8]:
		_prop(d, "candle", Vector3(0, 0.84, z), 0, {"light_energy": 2.2, "light_range": 9.0})
	var place := []
	for i in 8:
		for s in [-1, 1]:
			place.append(Vector3(s * 1.5, 0, cz + 10 - i * 3.0))
	var head := Vector3(0, 0, cz - 13.8)
	for p in place:
		_prop(d, "chair", p, -signf(p.x) * PI * 0.5)
	_prop(d, "chair", head, 0.0)
	# The portraits: look at one, and while you do, more of them sit down.
	var looks: Array[GazePoint] = []
	var walls := [[6, -1, ["The Hostess, younger, smiling at a guest who is still here."]],
		[-6, 1, ["A supper, painted. Every guest has a sack over their head. So she never has to see them leave."]],
		[-2, -1, ["An empty chair at the head of a table, painted with great care."]]]
	for w in walls:
		var x: float = w[1] * -5.96
		var z: float = cz + w[0]
		_prop(d, "portrait", Vector3(x, 2.2, z), FACE_E if x < 0 else FACE_W)
		looks.append(_gaze(d, "Portrait", Vector3(x, 2.2, z), w[2], 0.8, 7.0))
	var sw := _swap(d, "Guests", Vector3.ZERO, ["Empty", "Some", "Most", "All"])
	sw.needs_seen.assign(looks)
	sw.force_after = 4.0               # looked at the portrait, table still in view: they sit anyway
	sw.jolt = 0.15
	sw.lines = PackedStringArray(["Somebody sat down behind you.", "", "Every place is taken but one."])
	var counts := [0, 5, 10, 16]
	for k in 4:
		var ver: Node = sw.get_node(["Empty", "Some", "Most", "All"][k])
		for i in counts[k]:
			var p: Vector3 = place[(i * 7) % 16]
			_sitter(ver, p, -signf(p.x) * PI * 0.5, i)
	var fight := _fight(d, "Supper", ["believer", "believer", "frenzied", "fast", "believer", "ranged"],
		[Vector3(-4, 0, cz + 6), Vector3(4, 0, cz + 6), Vector3(-4, 0, cz - 8), Vector3(4, 0, cz - 8)], Vector3.ZERO, Vector3.ZERO, [], [], 2)
	fight.lines = PackedStringArray(["They are getting up. Nobody leaves the table."])
	sw.last_starts = fight
	var back := _door(d, "BackDoor", Vector3(0, 1.6, cz - 16.2), Vector3(2.8, 3.2, 0.3))
	fight.reward.append(back)
	_gaze(d, "HeadChair", head + Vector3(0, 1.0, 0), ["The head of the table. There is a name carved in the back of the chair: the one who left.", "Supper waits until every guest is seated. Her pictures will bring them."], 0.5, 4.0)
	_say(d, "Dine", Vector3(0, 1.5, cz + 14.5), Vector3(10, 3, 1.4), ["The dining room. Sixteen places laid, and one at the head.", "Her pictures hang on the walls. Look at them. Her guests are shy."])
	_block(d, "Dark", Vector3(0, 1.6, cz - 18.4), Vector3(3.2, 3.4, 0.3), "hellfire")
	_block(d, "Sill", Vector3(0, -0.25, cz - 17.5), Vector3(3.2, 0.5, 1.8), "wood")
	var ex := _exit(d, Vector3(0, 1.6, cz - 17.4), Vector3(2.6, 3, 0.8), "mansion", ["Past the back door there is only the yard. The Warden is in it."])
	ex.after = fight


# Somebody sitting on a chair at `at`, facing the way the chair does.
func _sitter(g: Node, at: Vector3, yaw: float, n: int) -> void:
	var p := _prop(g, "sitter", at, yaw)
	p.name = "Guest"
	p.rotation.z = (n % 3 - 1) * 0.04            # nobody sits quite straight


func _breach() -> void:
	_level("THE BREACH", ["The yard. You crossed it once, on the one night nobody was looking."], 3,
		Vector3(0, 1, 27), Color(0.42, 0.1, 0.1), 0.9, Color(0.2, 0.022, 0.022), 0.0065, true)
	var g := _group("Breach")
	_block(g, "Floor", Vector3(0, -0.5, 0), Vector3(50, 1, 64), "floor", 1.8, 1.0)
	# What is left of a cathedral: broken walls, columns, arches with nothing over them.
	var tops := [7.0, 4.5, 9.0, 5.5, 11.0, 6.0, 8.0, 4.0]
	for i in 8:
		var z := 28.0 - i * 8.0
		for s in [-1, 1]:
			var top: float = tops[(i + (3 if s > 0 else 0)) % 8]
			_block(g, "Wall%d%s" % [i, "L" if s < 0 else "R"], Vector3(s * 25, top * 0.5, z), Vector3(1.2, top, 8), "dark_brick", 2.0, 1.0)
			if i % 2 == 1:
				_prop(g, "column", Vector3(s * 15, 0, z), 0, {"length": 5.0 + top * 0.5})
			elif i > 0:
				_prop(g, "brazier", Vector3(s * 16, 0, z), 0, {"light_energy": 4.5, "light_range": 16.0})
	for s in [-1, 1]:
		_block(g, "EndWall%d" % s, Vector3(0, 5 - s, s * 32.5), Vector3(51, 10 - s * 2, 1.2), "dark_brick", 2.0, 1.0)
		# Nothing to see, but nobody walks off the edge either.
		_block(g, "Bound%d" % s, Vector3(s * 25.2, 15, 0), Vector3(0.5, 30, 66), "black").visible = false
		_block(g, "BoundEnd%d" % s, Vector3(0, 20, s * 32.6), Vector3(51, 24, 0.5), "black").visible = false
	for p in [Vector3(-7, 0, 10), Vector3(8, 0, 4), Vector3(-9, 0, -6), Vector3(7, 0, -12)]:
		_block(g, "Rubble", p + Vector3(0, 0.9, 0), Vector3(4.0, 1.8, 1.6), "brick", 1.0, 1.0).rotation.y = p.x * 0.4
	_eyes(g, Vector3(0, 6.0, -31.8), N, Vector2(40, 7), 60, 1.6, 5)
	var first := _fight(g, "Keepers", ["believer", "frenzied", "ranged", "fast", "believer", "ranged"],
		[Vector3(-16, 0, 2), Vector3(16, 0, 2), Vector3(-12, 0, -8), Vector3(12, 0, -8)],
		Vector3(0, 1.5, 18), Vector3(50, 3, 2), [], [], 2)
	first.lines = PackedStringArray(["Two keys to the Warden: one in his watch room, one at the top of the broken stairs."])
	var boss := _fight(g, "Warden", ["warden", "frenzied", "frenzied", "choirmaster"],
		[Vector3(0, 0, -20), Vector3(-12, 0, -18), Vector3(12, 0, -18), Vector3(0, 0, -28)],
		Vector3.ZERO, Vector3.ZERO, [], [], 2)
	boss.first_delay = 3.0
	boss.lines = PackedStringArray(["You cost me everything. Get back in your cell."])
	_breach_tower(g)
	var eye := _breach_eye(g)
	var stairs := _breach_stairs(g)
	var br := Breaker.new()
	_own(g, br, "Breaker")
	br.switches.assign([eye, stairs])
	br.starts.assign([boss])
	br.left_lines = PackedStringArray(["One key left."])
	br.lines = PackedStringArray(["Both keys. Somewhere in the yard, something that was punished for nine years gets up."])
	_gaze(g, "Watching", Vector3(0, 6, -31), ["The Wheel blinked once. You got out. It has not closed an eye since."], 4.0, 40.0)
	# The way up, once he is dead.
	var beam := _group("Beam")
	beam.position = Vector3(0, 0, -26)
	_block(beam, "Step", Vector3(0, 0.03, 0), Vector3(5, 0.06, 5), "marble", 0, 0, false)
	var l := _lamp(beam, Vector3(0, 4, 0), Color(0.85, 0.9, 1.0), 4.0, 18.0)
	l.name = "BeamLight"
	for i in 5:
		_block(beam, "Stair%d" % i, Vector3(0, 0.3 + i * 0.2, -0.6 - i * 0.5), Vector3(3.4, 0.2, 0.5), "marble", 0, 0, false)
	var ex := _exit(beam, Vector3(0, 1.5, -1.0), Vector3(3.6, 3, 2.5), "breach", ["Nine years he was punished for you. It is over now.", "Hell has no warden. Between here and the way up is the place the Wheel missed."])
	ex.after = boss


# By the gate: the Warden's tower, now a stump. Look away and it is that night again.
func _breach_tower(g: Node) -> void:
	var at := Vector3(-14, 0, 22)
	var t := _swap(g, "Tower", at, ["Now", "ThatNight"])
	t.wrap = true
	t.once_per_visit = false
	t.remember = false
	_block(t.get_node("Now"), "Stump", Vector3(0, 1.25, 0), Vector3(3, 2.5, 3), "dark_brick", 1.0, 0.8)
	var n: Node = t.get_node("ThatNight")
	_block(n, "Tower", Vector3(0, 4.5, 0), Vector3(3, 9, 3), "dark_brick")
	_block(n, "Post", Vector3(0, 9.15, 0), Vector3(4.5, 0.3, 4.5), "wood")
	_block(n, "Hut", Vector3(0, 10.6, 0), Vector3(3.4, 2.6, 3.4), "wood")
	_block(n, "Window", Vector3(0, 10.8, 1.72), Vector3(2.2, 1.0, 0.04), "light", 0, 0, false)
	_lamp(n, Vector3(0, 10.8, 2.6), Color(1.0, 0.85, 0.55), 4.0, 16.0)
	_gaze(g, "TowerSays", at + Vector3(0, 4, 0), ["The Warden's tower. Each time you look away it is that night again: the lamp lit, nobody at the window."], 2.0, 22.0)


# The watch room: a door standing on its own in the yard. Through it, the inside of an eye.
func _breach_eye(g: Node) -> PowerSwitch:
	var door := Vector2(2.4, 3.0)
	var frame := func(parent: Node, xf: Transform3D) -> void:
		var f := Node3D.new()
		f.transform = xf
		_own(parent, f, "Frame")
		for s in [-1, 1]:
			_block(f, "Post", Vector3(s * 1.35, 1.55, 0), Vector3(0.3, 3.3, 0.3), "dark_brick", 0.5, 0.5)
		_block(f, "Lintel", Vector3(0, 3.15, 0), Vector3(3.0, 0.3, 0.3), "dark_brick", 0.5, 0.5)
	var yard_xf := _at(Vector3(16, 0, 14), Vector3.BACK)
	frame.call(g, yard_xf)
	var yard := _door_at(g, "WatchDoor", yard_xf, door)
	_gaze(g, "Freestanding", Vector3(16, 1.6, 14), ["A door, standing on its own in the yard. There is a room behind it that is not behind it."], 1.2, 12.0)
	var e := _group("WatchRoom")
	var c := Vector3(300, 10, 0)
	var r := 10.0
	var shell := KitBall.new()
	shell.radius = r
	shell.hollow = true
	shell.surface = "flesh"
	shell.flesh = 1.4
	shell.position = c
	_own(e, shell, "Eye")
	var pull := _gravity(e, "Pull", c, Vector3(20.4, 20.4, 20.4), Vector3.ZERO)
	pull.mode = GravityZone.Mode.SPHERE
	_lamp(e, c, Color(1.0, 0.7, 0.55), 4.0, 15.0)
	var in_xf := _at(c + Vector3(0, -r, 0), Vector3.FORWARD)
	frame.call(e, in_xf)
	var inner := _door_at(e, "WayBack", in_xf, door)
	_pair(yard, inner)
	yard.lines = PackedStringArray(["The watch room, built in the shape of what it serves."])
	# The watchmen's tables, on every side of it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var k := 0
	while k < 9:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if n.y < -0.75 or n.y > 0.8:
			continue                      # keep the door and the pupil clear
		var spot := Node3D.new()
		var out := n.cross(Vector3.UP).normalized()
		spot.transform = _at(c + n * r * 0.985, out, -n)
		_own(e, spot, "Desk")
		_prop(spot, "table", Vector3.ZERO)
		_prop(spot, "chair", Vector3(0, 0, 1.1), PI)
		if k % 3 == 0:
			_prop(spot, "candle", Vector3(0, 0.86, 0), 0, {"light_energy": 1.6, "light_range": 6.0})
		k += 1
	# The pupil: a window onto the yard from above, the way the Wheel sees it.
	var look := Marker3D.new()
	look.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)) * Basis.from_scale(Vector3.ONE * 6.0), Vector3(0, 30, 0))
	_own(e, look, "PupilView")
	var pupil := _portal(e, "Pupil", Vector3.ZERO, 0.0, Vector2(4, 4))
	pupil.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), c + Vector3(0, r - 0.5, 0))
	pupil.traversable = false
	pupil.target = look
	# Rounded off by a black rim, then the iris round that.
	for i in 8:
		var ang := i * TAU / 8.0 + TAU / 16.0
		var rim := _block(e, "Rim", c + Vector3(cos(ang) * 2.25, r - 0.62, sin(ang) * 2.25), Vector3(0.9, 0.3, 1.9), "black", 0, 0, false)
		rim.rotation.y = -ang
		var d := 4.0
		var iris := _block(e, "Iris", c + Vector3(cos(ang) * d, sqrt(r * r - d * d) - 0.2, sin(ang) * d), Vector3(2.0, 0.3, 3.4), "blood", 0.5, 0.5, false)
		iris.rotation.y = -ang
		iris.rotate_object_local(Vector3.BACK, -asin(d / r))
	_gaze(e, "Below", c + Vector3(0, r - 0.6, 0), ["The yard, the way the Wheel sees it. Somebody small is crossing it. You."], 1.8, 20.0)
	var fight := _fight(g, "EyeFight", ["fast", "fast", "ranged", "believer", "frenzied"],
		[Vector3(10, 0, 8), Vector3(-10, 0, 8), Vector3(0, 0, -4), Vector3(18, 0, -10)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	fight.lines = PackedStringArray(["Down in the yard, the cells are emptying."])
	var p := c + Vector3(sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0)), 0) * r
	var inward := (c - p).normalized()
	var along := Vector3(0, 0, 1)
	return _switch(e, "EyeSwitch", Transform3D(Basis(along.cross(inward), along, inward), p), fight)


# The broken staircase. The Warden had the last steps torn out; some of them are still there
# while nobody looks at them.
func _breach_stairs(g: Node) -> PowerSwitch:
	var s := _group("BrokenStairs")
	_stairs(s, Vector3(-20, 0, 0), N, 14.0, 7.0, 2.4, "dark_brick")
	var gap := OnlyUnseen.new()
	_own(s, gap, "MissingSteps")
	for i in 4:
		_block(gap, "Step", Vector3(-20, 6.85, -14.5 - i * 1.0), Vector3(2.4, 0.3, 1.0), "dark_brick", 0.5, 0.5)
	_block(s, "Landing", Vector3(-20, 3.5, -21), Vector3(3, 7, 6), "dark_brick", 1.0, 0.8)
	_block(s, "Back", Vector3(-20, 8.5, -24.2), Vector3(3, 3, 0.4), "dark_brick", 1.0, 0.8)
	_prop(s, "brazier", Vector3(-21, 7, -22.5), 0, {"light_energy": 3.0, "light_range": 10.0})
	_say(s, "Backwards", Vector3(-20, 8, -13.2), Vector3(2.4, 3, 1), ["The steps end here. Some are still there while nobody looks at them.", "Go up backwards."])
	_gaze(s, "Gap", Vector3(-20, 6.8, -16), ["Nothing. Four steps of nothing."], 1.2, 8.0)
	var fight := _fight(g, "StairFight", ["ranged", "ranged", "choirmaster", "believer"],
		[Vector3(-8, 0, -14), Vector3(6, 0, -20), Vector3(-14, 0, 6), Vector3(10, 0, 0)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	fight.lines = PackedStringArray(["They saw you up there."])
	return _switch(s, "StairSwitch", Transform3D(Basis(), Vector3(-20, 8.3, -23.98)), fight)


# What the Wheel missed the one time it blinked: scraps of Hell adrift in the dark. Its floors, its
# guards and the man who ran through it are only there in the afterimage (scripts/space/after_image.gd).
func _blind_spot() -> void:
	_level("THE BLIND SPOT", ["The Wheel blinked once. This is what it did not see.", "No eyes on the walls. The first time in nine years."], -1,
		Vector3(0, 1, 3.5), Color(0.42, 0.5, 0.62), 0.75, Color(0.006, 0.008, 0.014), 0.012)
	var cold := Color(0.55, 0.72, 1.0)
	var a := _group("FirstDark")
	_block(a, "Yard", Vector3(0, -0.5, 0), Vector3(10, 1, 12), "slabs", 0.4)
	_block(a, "YardWall", Vector3(-4.6, 1.6, 1.5), Vector3(0.5, 3.2, 7), "dark_brick", 0.6, 0.4)
	_block(a, "YardWall2", Vector3(1.4, 1.2, 5.8), Vector3(7, 2.4, 0.5), "dark_brick", 0.6, 0.4)
	_prop(a, "brazier", Vector3(3.6, 0, 3.2), 0, {"light_energy": 2.6, "light_range": 9.0})
	_prop(a, "slumped", Vector3(-4.2, 0, 2.6), FACE_E)
	_lamp(a, Vector3(0, 4.5, -3), cold, 1.6, 12.0)
	_gaze(a, "Slumped", Vector3(-4.1, 0.6, 2.6), ["He was on the wall that night. It blinked, and he was here. Nobody came to look for him."], 0.7, 5.0)
	var q := _say(a, "ShutThem", Vector3(0, 1.5, -3.6), Vector3(10, 3, 1.5), ["Nothing. Now shut your eyes, and look at what is left."])
	q.note = "HOLD  {blink}     SHUT YOUR EYES"
	for i in 5:
		_after(a, Vector3(0, -0.15, -7.15 - 2.3 * i), Vector3(2.6, 0.3, 2.2))
	_block(a, "Landing", Vector3(0, -0.5, -22), Vector3(10, 1, 9), "marble")
	_block(a, "Scrap", Vector3(3.0, 1.7, -23.6), Vector3(3.2, 3.4, 0.4), "tiles", 0.0, 0.4)
	_prop(a, "torch", Vector3(-0.6, 2.2, -26.2), N, {"light_energy": 3.0})
	_block(a, "TorchWall", Vector3(-0.6, 1.8, -26.45), Vector3(2.0, 3.6, 0.4), "brick", 0.3)
	_prop(a, "chair", Vector3(2.6, 0, -20.2), 2.4)
	_name(a, "NOBODY'S SON", Vector3(3.0, 1.7, -23.88), FACE_N)
	_checkpoint(a, Vector3(0, 1, -20.5), Vector3(9, 2, 2))
	_say(a, "Him", Vector3(0, 1.5, -19.5), Vector3(9, 3, 1.5), ["A man in a long coat, running. You know the coat."])
	for i in 3:
		_after(a, Vector3(-6.15 - 2.3 * i, -0.15, -22), Vector3(2.2, 0.3, 2.6))
	_block(a, "Stone", Vector3(-13.4, -0.5, -22), Vector3(3.2, 1, 3.2), "slabs", 0.3)
	for i in 2:
		_after(a, Vector3(-13.4, -0.15, -24.6 - 2.05 * i), Vector3(2.6, 0.3, 1.95))
	var run := Runner.new()
	run.route = PackedVector3Array([Vector3(0, 0, 2), Vector3(0, 0, -22), Vector3(-13.4, 0, -22), Vector3(-13.4, 0, -33)])
	_own(a, run, "You")
	var fall := func(nm: String, at: Vector3, size: Vector3, back: Vector3, yaw: float, lines: Array) -> void:
		var x := _area(Abyss.new(), a, nm, at, size) as Abyss
		var m := Marker3D.new()
		m.position = back
		m.rotation.y = yaw
		_own(a, m, nm + "Back")
		x.back_to = m
		x.lines = PackedStringArray(lines)
	fall.call("Fall", Vector3(0, -9, -2), Vector3(60, 3, 31), Vector3(0, 1, -4.6), 0.0, ["You fall for a while. Then you have not fallen."])
	fall.call("Fall2", Vector3(0, -9, -47.5), Vector3(60, 3, 60), Vector3(-3.6, 1, -22), FACE_E, ["There is no bottom. It was never looked at, so nobody built one."])

	# Three doors, and two of them come back.
	var b := _group("ThreeDoors")
	var c := Vector3(-13.4, 0, -40)
	_room(b, c, Vector3(13, 4.4, 14), "plaster", "slabs", "ceiling", {"n": [0, 2.4, 3.0], "s": [0, 2.4, 3.0], "e": [0, 2.4, 3.0], "w": [0, 2.4, 3.0]}, 0.3, 0.3)
	_lamp(b, c + Vector3(0, 3.6, 0), Color(1.0, 0.86, 0.66), 2.2, 12.0)
	_prop(b, "lamp", c + Vector3(0, 4.4, 0), 0, {"light_energy": 0.0})
	for p in [[-5, -5, 0.6], [5.2, -4.8, -0.7], [-5.1, 5.0, 2.3], [4.9, 5.2, -2.6]]:
		_prop(b, "chair", c + Vector3(p[0], 0, p[1]), p[2])
	for s in [-1, 1]:
		_prop(b, "portrait", c + Vector3(s * 3.6, 2.0, -6.97), N)
	var tunnel := func(g: Node, from: Vector3, yaw: float, deep: float, shut: bool) -> void:
		var t := Node3D.new()
		t.position = from
		t.rotation.y = yaw
		_own(g, t, "Tunnel")
		_block(t, "Floor", Vector3(0, -0.25, -deep * 0.5), Vector3(2.8, 0.5, deep), "black")
		_block(t, "Roof", Vector3(0, 3.1, -deep * 0.5), Vector3(2.8, 0.2, deep), "black")
		for s in [-1, 1]:
			_block(t, "Side", Vector3(s * 1.3, 1.5, -deep * 0.5), Vector3(0.2, 3.0, deep), "black")
		if shut:
			_block(t, "Back", Vector3(0, 1.5, -deep - 0.1), Vector3(2.8, 3.2, 0.2), "black")
	tunnel.call(b, c + Vector3(0, 0, 12.4), N, 5.0, false)
	var back := Marker3D.new()
	back.position = c + Vector3(0, 1.5, 10.0)
	_own(b, back, "BackIn")
	var logic := FollowHim.new()
	logic.position = c
	_own(b, logic, "FollowHim")
	var him := Runner.new()
	_own(logic, him, "Him")
	him.ahead = 0.3
	for d in [["West", Vector3(-6.9, 0, 0), FACE_E], ["North", Vector3(0, 0, -7.4), N], ["East", Vector3(6.9, 0, 0), FACE_W]]:
		tunnel.call(b, c + d[1], d[2], 6.0, true)
		var out := Basis(Vector3.UP, d[2]) * Vector3.FORWARD
		var l := _area(LoopTrigger.new(), b, d[0], c + d[1] + out * 3.6 + Vector3(0, 1.5, 0), Vector3(2.4, 3, 0.4)) as LoopTrigger
		l.rotation.y = d[2]
		logic.doors.append(l)
	logic.back_in = back
	logic.runner = him
	logic.start = Vector3(0, 0, 3.0)
	logic.right_lines = PackedStringArray(["Again.", "Once more. He never looked back, so you do not either.", "Out."])
	logic.wrong_lines = PackedStringArray(["Not that way. Watch where he goes.", "Two of them come back here. He knows which.", "Shut your eyes first. Then follow him."])
	_say(b, "Doors", c + Vector3(0, 1.5, 4.5), Vector3(6, 3, 1.5), ["Three doors. He took one of them."])

	# The guards who were in the way when it blinked.
	var e := _group("TheMissed")
	var h := Vector3(60, 0, -60)
	_room(e, h, Vector3(24, 6.5, 24), "concrete", "slabs", "ceiling", {"n": [0, 2.4, 3.0], "s": [0, 2.4, 3.0]}, 0.5, 0.4)
	tunnel.call(e, h + Vector3(0, 0, 17.4), N, 5.0, false)
	_block(e, "TunnelEnd", h + Vector3(0, 1.5, 17.5), Vector3(2.8, 3.2, 0.2), "black")
	var on := Marker3D.new()
	on.position = h + Vector3(0, 1.5, 15.2)
	_own(e, on, "Onward")
	logic.onward = on
	_checkpoint(e, h + Vector3(0, 1, 13.6), Vector3(2.4, 2, 1))
	for x in [-6.0, 6.0]:
		for z in [-6.0, 0.0, 6.0]:
			_prop(e, "column", h + Vector3(x, 0, z), 0, {"length": 6.5})
	for p in [Vector3(-11, 3.6, -10), Vector3(11, 3.6, 10), Vector3(11, 3.6, -10), Vector3(-11, 3.6, 10)]:
		_lamp(e, h + p, cold, 0.8, 9.0)
	_prop(e, "brazier", h, 0, {"light_energy": 2.0, "light_range": 9.0})
	for p in [Vector3(-2.4, 0, -2.2), Vector3(2.6, 0, 1.9), Vector3(-9.5, 0, 9.4)]:
		_prop(e, "slumped", h + p, p.x)
	var gate := _door(e, "WayIn", h + Vector3(0, 1.5, 12.2), Vector3(2.4, 3.0, 0.3), true)
	var out_door := _door(e, "WayOut", h + Vector3(0, 1.5, -12.2), Vector3(2.4, 3.0, 0.3))
	var spots := [h + Vector3(-9, 0, -9), h + Vector3(9, 0, -9), h + Vector3(0, 0, -10), h + Vector3(-9.5, 0, 3), h + Vector3(9.5, 0, 3)]
	var one := _fight(e, "Missed", ["unseen_believer", "unseen_believer", "unseen_believer", "unseen_fast", "unseen_believer"], spots,
		h + Vector3(0, 1.5, 7), Vector3(22, 3, 2), [gate], [], 0)
	one.lines = PackedStringArray(["Guards. It blinked, and nobody has ever seen them since.", "Shut your eyes and you will."])
	one.delay = 0.7
	one.checkpoint = false
	var two := _fight(e, "MissedMore", ["unseen_bound", "unseen_fast", "unseen_ranged", "unseen_fast", "unseen_ranged"], spots, Vector3.ZERO, Vector3.ZERO, [gate], [out_door], 2)
	two.lines = PackedStringArray(["The big one did not even notice."])
	two.first_delay = 1.6
	two.delay = 0.8
	one.cleared.connect(two.start, CONNECT_PERSIST)

	# Nine years in a room. Each blink is some of them.
	var y := _group("NineYears")
	var r := h + Vector3(0, 0, -20.5)
	_room(y, r, Vector3(7, 3.2, 7), "plaster", "slabs", "ceiling", {"n": [0, 1.6, 2.6], "s": [0, 2.4, 3.0]}, 0.1)
	tunnel.call(y, h + Vector3(0, 0, -12.4), N, 4.2, false)
	var years := _swap(y, "Years", r, ["Now", "First", "Third", "Sixth", "Ninth"])
	years.bounds = AABB(Vector3(-3.6, 0, -4.2), Vector3(7.2, 3.2, 7.8))
	years.not_while_inside = false
	years.blink_only = true
	years.one_per_look = true
	years.once_per_visit = false
	years.jolt = 0.3
	years.lines = PackedStringArray(["The first year, you slept under the bed.", "The third, you stopped counting the doors.", "The sixth, you thought it had forgotten.", "The ninth, it knocked."])
	var inside := _area(Area3D.new(), y, "InTheRoom", r + Vector3(0, 1.5, 0), Vector3(6.6, 3, 6.6))
	inside.monitorable = false
	years.armed_by = inside
	for v in ["Now", "First", "Third", "Sixth"]:
		_block(years.get_node(v), "Plug", Vector3(0, 1.3, -3.7), Vector3(1.6, 2.6, 0.38), "plaster", 0.1)
	_lamp(years.get_node("Now"), Vector3(0, 2.6, 0), cold, 0.8, 7.0)
	_prop(years.get_node("Now"), "chair", Vector3(0, 0, -1.6), 0.0)
	_lamp(years.get_node("First"), Vector3(1.8, 1.4, -2.0), Color(1.0, 0.7, 0.4), 1.4, 7.0)
	_prop(years.get_node("First"), "bed", Vector3(-1.9, 0, -1.6))
	_prop(years.get_node("First"), "candle", Vector3(1.8, 0, -2.6), 0, {"light_energy": 1.0})
	_lamp(years.get_node("Third"), Vector3(0, 2.6, 0), Color(1.0, 0.82, 0.55), 1.7, 8.0)
	_prop(years.get_node("Third"), "bed", Vector3(-1.9, 0, -1.6))
	_prop(years.get_node("Third"), "table", Vector3(1.6, 0, -1.8))
	_prop(years.get_node("Third"), "chair", Vector3(1.6, 0, -0.7), PI)
	_lamp(years.get_node("Sixth"), Vector3(0, 2.6, 0), Color(1.0, 0.92, 0.74), 2.6, 9.0)
	_prop(years.get_node("Sixth"), "bed", Vector3(-1.9, 0, -1.6))
	_prop(years.get_node("Sixth"), "table", Vector3(1.6, 0, -1.8))
	_prop(years.get_node("Sixth"), "chair", Vector3(1.6, 0, -0.7), PI)
	_prop(years.get_node("Sixth"), "portrait", Vector3(3.47, 1.8, 0.4), FACE_W)
	_prop(years.get_node("Sixth"), "bottle_rack", Vector3(-3.1, 0, 1.8), FACE_E)
	_lamp(years.get_node("Ninth"), Vector3(0, 2.4, 1.0), Color(0.95, 0.16, 0.08), 2.4, 9.0)
	_prop(years.get_node("Ninth"), "bed", Vector3(-1.9, 0, -1.6))
	_prop(years.get_node("Ninth"), "table", Vector3(2.4, 0, 1.4), 0.7)
	_prop(years.get_node("Ninth"), "chair", Vector3(1.0, 0, 2.2), 2.0)
	_say(y, "Walled", r + Vector3(0, 1.5, 1.5), Vector3(6, 3, 1), ["A room with no way on. You have waited in one of those before."])

	# The inside of its eyelid.
	var z := _group("Eyelid")
	var o := h + Vector3(0, 0, -34)
	_block(z, "Floor", o + Vector3(0, -0.5, -1.5), Vector3(14, 1, 17), "slabs", 0.6)
	for s in [-1, 1]:
		_prop(z, "brazier", o + Vector3(s * 5.6, 0, -2.0), 0, {"light_energy": 3.0, "light_range": 10.0})
		_prop(z, "column", o + Vector3(s * 5.6, 0, 3.0), 0, {"length": 5.0})
	_lamp(z, o + Vector3(0, 4.0, -4.5), Color(1.0, 0.5, 0.35), 2.6, 12.0)
	_checkpoint(z, o + Vector3(0, 1, 4.5), Vector3(8, 2, 1.5))
	var eye := BlindDoor.new()
	eye.position = o + Vector3(0, BlindDoor.FLOOR, -10.6)
	eye.lines = PackedStringArray(["It opens when yours are shut. It always did."])
	_own(z, eye, "Eye")
	_say(z, "Lids", o + Vector3(0, 1.5, 2.0), Vector3(12, 3, 1.5), ["The inside of its eyelid. It is asleep in here, and only in here."])
	_block(z, "WayFloor", o + Vector3(0, -0.25, -13.5), Vector3(2.8, 0.5, 7.4), "black")
	_block(z, "WayRoof", o + Vector3(0, 3.1, -14.0), Vector3(2.8, 0.2, 6.4), "black")
	_block(z, "WayBack", o + Vector3(0, 1.5, -17.2), Vector3(2.8, 3.4, 0.2), "black")
	for s in [-1, 1]:
		_block(z, "WaySide", o + Vector3(s * 1.4, 1.5, -14.0), Vector3(0.2, 3.4, 6.4), "black")
	_exit(z, o + Vector3(0, 1.5, -14.5), Vector3(2.6, 3, 1.0), "blind_spot", ["It only ever blinked once. You were looking right at it, and you blinked first."])
	fall.call("Fall3", o + Vector3(0, -9, -4), Vector3(60, 3, 40), o + Vector3(0, 1, 4), 0.0, [])

	# Scraps, adrift.
	var drift := _group("Adrift")
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var made := ["brick", "marble", "tiles", "plaster", "wood", "dark_brick", "rust", "concrete"]
	for i in 34:
		var near: Vector3 = [Vector3(0, 0, -11), Vector3(-9, 0, -20), o + Vector3(0, 0, -2)][i % 3]
		var ang := rng.randf() * TAU
		var spot: Vector3 = near + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(13, 30) + Vector3.UP * rng.randf_range(-7, 11)
		if spot.x < -14 and spot.y > -1.5 or spot.z < -26 and spot.x < 40 or spot.distance_to(h) < 24 or absf(spot.x - h.x) < 9 and spot.z > -90 and spot.x > 40:
			continue
		var size := Vector3(rng.randf_range(1, 4.5), rng.randf_range(0.3, 3.4), rng.randf_range(0.4, 3))
		var s := _block(drift, "Scrap", spot, size, made[i % made.size()], rng.randf() * 0.6, rng.randf() * 0.5, false)
		s.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	# From the middle of the Stone, looking west, some of it is a house.
	var home := Anamorph.new()
	home.position = Vector3(-13.4 - 17.0, 4.6, -22)
	home.rotation.y = FACE_E
	home.eye = Vector3(0, 1.55 - 4.6, 16.8)      # his eyes, standing there
	_own(drift, home, "Home")
	_gaze(drift, "HomeSeen", Vector3(-13.4 - 17.0, 4.0, -22), ["From right here, the wreckage is your house. Somebody left a light on.", "One step over, it is wreckage."], 1.1, 17.6)
	for p in [["chair", Vector3(6.5, 1.5, -11), 1.1], ["bed", Vector3(-8, 3.0, -12), 2.0], ["table", Vector3(8, -2.2, -16), 0.4], ["portrait", Vector3(-6.4, 0.8, -8), 1.0], ["chair", Vector3(-7.5, -1.8, -17), 2.7]]:
		var thing := _prop(drift, p[0], p[1], p[2])
		thing.rotation = Vector3(p[2], p[2] * 1.7, p[2] * 0.6)


func _after(g: Node, at: Vector3, size: Vector3) -> AfterBlock:
	var b := AfterBlock.new()
	b.size = size
	b.position = at
	_own(g, b, "After")
	return b


func _name(g: Node, who: String, at: Vector3, yaw: float) -> void:
	var n := HiddenName.new()
	n.who = who
	n.position = at
	n.rotation.y = yaw
	_own(g, n, "HiddenName")


func _stairway() -> void:
	_level("THE STAIRWAY", ["The stairs to the guard tower. This is as far as the kid got."], -1,
		Vector3(0, 1, 13), Color(0.6, 0.6, 0.68), 0.5, Color(0.03, 0.03, 0.045), 0.012)
	# A square well, 14 m across, with a stair round the inside: four flights, six metres a turn.
	var base := _group("Foot")
	_room(base, Vector3(0, 0, 12.2), Vector3(8, 5, 9.6), "marble", "marble", "marble", {"n": [0, 3.0, 4.0]})
	_eyes(base, Vector3(-3.95, 2.6, 12), FACE_E, Vector2(8, 4), 26, 0.7, 2)
	_eyes(base, Vector3(3.95, 2.6, 12), FACE_W, Vector2(8, 4), 26, 0.7, 3)
	_lamp(base, Vector3(0, 4, 12), Color(0.85, 0.88, 1.0), 2.2, 11.0)
	_block(base, "WellFloor", Vector3(0, -0.25, 0), Vector3(14, 0.5, 14), "marble")
	var turn := 6.0
	var turns := 5
	for t in turns:
		var y := t * turn
		var g := _group("Turn%d" % t)
		g.position.y = y
		# corners (landings) at 1.5, 3, 4.5 and 6 m; flights between them
		var corner := [Vector3(5.25, 0, 5.25), Vector3(5.25, 1.5, -5.25), Vector3(-5.25, 3.0, -5.25), Vector3(-5.25, 4.5, 5.25)]
		var yaw := [N, FACE_E, FACE_N, FACE_W]
		for k in 4:
			var at: Vector3 = corner[k]
			if t > 0 or k > 0:
				_block(g, "Landing%d" % k, at - Vector3(0, 0.2, 0), Vector3(3.5, 0.4, 3.5), "marble")
			_stairs(g, at + Basis(Vector3.UP, yaw[k]) * Vector3(0, 0, -1.75), yaw[k], 7.0, 1.5, 3.5, "marble")
		var last := t == turns - 1
		for k in 4:
			var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3.BACK       # s, e, n, w
			if k == 0 and t == 0:       # the way in
				_block(g, "WallS1", Vector3(-4.25, turn * 0.5, 7.2), Vector3(5.5, turn, 0.4), "marble")
				_block(g, "WallS2", Vector3(4.25, turn * 0.5, 7.2), Vector3(5.5, turn, 0.4), "marble")
				_block(g, "WallS3", Vector3(0, 5.0, 7.2), Vector3(3.0, 2.0, 0.4), "marble")
				continue
			var wall := _block(g, "Wall%d" % k, d * 7.2 + Vector3(0, turn * 0.5, 0), Vector3(14.8, turn, 0.4), "marble")
			wall.rotation.y = k * PI * 0.5
			_eyes(g, d * 6.97 + Vector3(0, turn * 0.5, 0), k * PI * 0.5 + PI, Vector2(12, 4.6), 22, 0.9, t * 4 + k if last else k + 4)
		_lamp(g, Vector3(0, 3.5, 0), Color(0.8, 0.85, 1.0), 2.4, 12.0)
	var top := _group("Top")
	var ty := turns * turn
	top.position.y = ty
	_block(top, "Landing", Vector3(5.25, -0.2, 5.25), Vector3(3.5, 0.4, 3.5), "marble")
	_block(top, "Bridge", Vector3(5.25, -0.2, -0.5), Vector3(3.5, 0.4, 8.0), "marble")
	_block(top, "Ceiling", Vector3(0, 5.2, 0), Vector3(15, 0.4, 15), "marble")
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3.BACK
		_block(top, "Wall%d" % k, d * 7.2 + Vector3(0, 2.5, 0), Vector3(14.8, 5, 0.4), "marble").rotation.y = k * PI * 0.5
	_block(top, "Door", Vector3(5.25, 1.6, -4.6), Vector3(3.5, 3.2, 0.2), "light")
	_lamp(top, Vector3(5.25, 2.6, -2.5), Color(1.0, 0.95, 0.82), 4.0, 12.0)
	_exit(top, Vector3(5.25, 1.5, -3.9), Vector3(3.2, 3, 1.0), "stairway", ["The kid stays on the stairs. She says she will hold the door this time."])

	# Past the third turn you are put back on the second, until you look down and see her.
	var loop := _loop(root, "Loop", Vector3(5.25, turn * 3 + 2.2, 1.0), Vector3(5.25, turn * 2 + 2.2, 1.0), Vector3(3.5, 4.0, 0.3), -1,
		["Another turn. The same turn.", "The eyes are not on you. They are looking past you, down.", "Look down.", "Look down the middle. She is right there."])
	var kid := Ghost.new()
	_own(root, kid, "Kid")
	kid.height = 1.1
	kid.solid = 1.0
	kid.position = Vector3(0, turn + 0.2, 0)
	_block(root, "HerStone", Vector3(0, turn - 0.05, 0), Vector3(1.6, 0.3, 1.6), "carpet")
	var p := _gaze(root, "Her", Vector3(0, turn + 1.0, 0), [], 1.3, 24.0)
	p.hold = 1.6
	p.urgent = true
	var s := KidStairs.new()
	_own(root, s, "KidStairs")
	s.loop = loop
	s.ghost = kid
	s.point = p


func _plaza() -> void:
	# The wave arena's Heaven (heaven_arena.gd), with the story's fights in it: two in the plaza,
	# then the gate, the rotunda and the Wheel, then everybody it kept. See story/heaven_story.gd.
	_level("HEAVEN", ["Heaven. There is nobody in it. There never was."], -2,
		Vector3(0, 1, 44), Color(0.8, 0.74, 0.7), 0.3, Color(0.93, 0.9, 0.85), 0.0035)
	var env := (root.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_sky_affect = 0.0
	# Heaven's own screen: the story grade is tuned for Hell.
	var hell_grade := root.get_node("CanvasLayer")
	root.remove_child(hell_grade)
	hell_grade.free()
	var heaven: Node = load("res://scenes/levels/heaven.tscn").instantiate()
	var layer := heaven.get_node("CanvasLayer")
	heaven.remove_child(layer)
	heaven.free()
	_own(root, layer, "CanvasLayer")
	for c in layer.get_children():
		c.owner = root
		c.material = c.material.duplicate()      # its own, not heaven.tscn's
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1, 0.93, 0.84)
	sun.light_energy = 0.8
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_own(root, sun, "Sun")
	var city := Node3D.new()
	city.set_script(preload("res://scripts/heaven_arena.gd"))
	city.set("story", true)
	_own(root, city, "Heaven")

	# The causeway does not end: two portals as big as the view, one stretch of it apart (the columns
	# repeat every 14 m), and recursive, so the gate is always at the far end. Through on the third time.
	var loop := _portal(root, "Causeway", Vector3(0, -20, 76.5), FACE_N, Vector2(60, 60))
	var back := _portal(root, "CausewayBack", Vector3(0, -20, 62.5), N, Vector2(60, 60))
	_pair(loop, back)
	for p in [loop, back]:
		p.recursive = true
		p.render_distance = 22.0      # not from the plaza, through the shut gate
	loop.max_crossings = 3
	loop.lines = PackedStringArray(["The gate is no closer.", "You have walked this stretch before. Just now.", "It lets you through. It wants you inside."])
	var tri := ImpossibleTriangle.new()
	_own(root, tri, "ImpossibleTriangle")

	# Enemies go in here, so the city gives them shadows and reflections.
	var e := _group("Enemies")
	var f1 := _fight(e, "Faithful", ["ranged", "believer", "ranged", "believer", "fast", "believer", "fast"],
		[Vector3(-8, 0, 8), Vector3(8, 0, 6), Vector3(0, 0, -4), Vector3(-16, 0, -6), Vector3(16, 0, -10)],
		Vector3(0, 1.5, 38), Vector3(60, 3, 2), [], [], 1)
	var f2 := _fight(e, "FaithfulAgain", ["choirmaster", "ranged", "bound", "fast", "fast", "ranged", "frenzied", "believer", "believer"],
		[Vector3(-6, 0, -20), Vector3(10, 0, -14), Vector3(-22, 0, 22), Vector3(22, 0, 24), Vector3(0, 0, -34)],
		Vector3.ZERO, Vector3.ZERO, [], [], 2)
	f2.after = f1
	var calls: Array[Encounter] = []
	for i in 2:
		calls.append(_fight(e, "Called%d" % (i + 1), [["ranged", "believer", "ranged"], ["fast", "frenzied", "fast", "ranged"]][i],
			[Vector3(-14, 0, 124), Vector3(14, 0, 124), Vector3(0, 0, 134)], Vector3.ZERO, Vector3.ZERO, [], [], 1))

	# Everybody who was ever kept here, with the kid in front, on the causeway behind the rotunda's gate.
	var t := _group("TheWayOn")
	var crowd: Array[Ghost] = []
	var who := [["Kid", 1.1, Vector3(0.1, 0, 78.4)]]
	for i in 11:
		who.append(["Freed%d" % i, 1.5 + 0.11 * float(i * 5 % 4), Vector3((-1.0 if i % 2 else 1.0) * (0.5 + 0.55 * float(i * 3 % 5)), 0, 77.2 - 0.45 * i)])
	for w in who:
		var ghost := Ghost.new()
		_own(t, ghost, w[0])
		ghost.height = w[1]
		ghost.solid = 0.8
		ghost.position = w[2]
		crowd.append(ghost)
	var them := _gaze(t, "Them", Vector3(0.1, 1.2, 78.0), ["They are coming up the stairs. All of them.", "The kid is in front."], 1.2, 16.0, false)
	var out := _exit(t, Vector3(0, 1.6, 80.6), Vector3(10, 3, 1.4), "", ["You hold the door."])
	out.next_scene = "res://scenes/levels/ending.tscn"

	var story := HeavenStory.new()
	_own(root, story, "HeavenStory")
	story.arena = city
	story.fights.assign([f1, f2])
	story.calls = calls
	story.crowd = crowd
	story.them = them
	story.exit = out
	story.triangle = tri


# ── Pieces ───────────────────────────────────────────────────────────────────

func _own(parent: Node, n: Node, nm: String) -> void:
	n.name = nm
	parent.add_child(n, true)
	n.owner = root


func _level(title: String, opening: Array, ambience: int, at: Vector3, ambient: Color, energy: float, fog: Color, density: float, sky := false) -> void:
	root = StoryLevel.new()
	root.name = "Level"
	root.title = title
	root.opening = PackedStringArray(opening)
	root.ambience = ambience
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	hud.set_script(load("res://scenes/ui/hud.gd"))
	_own(root, hud, "HUD")
	_own(root, load(DIR + "grade.tscn").instantiate(), "CanvasLayer")
	var pause: Node = load("res://menus/PauseMenu.tscn").instantiate()
	pause.visible = false
	_own(root, pause, "PauseMenu")
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = at
	_own(root, player, "Player")
	_own(root, load("res://assets/ui/DeathScreenOverlay.tscn").instantiate(), "DeathScreenOverlay")
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = fog
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient
	e.ambient_light_energy = energy
	e.fog_enabled = true
	e.fog_light_color = fog
	e.fog_density = density
	var we := WorldEnvironment.new()
	we.environment = e
	_own(root, we, "WorldEnvironment")
	if sky:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/arena_noise.gd").make_shader(preload("res://scripts/arena_shaders.gd").SKY_SHADER)
		m.set_shader_parameter("hell", 1.0)
		m.set_shader_parameter("sun_dir", Vector3(0.0, 0.42, -0.9))
		e.sky = Sky.new()
		e.sky.sky_material = m
		e.sky.radiance_size = Sky.RADIANCE_SIZE_32
		e.background_mode = Environment.BG_SKY
		e.fog_sky_affect = 0.0
		e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.42, 0.32)
		sun.light_energy = 0.7
		sun.rotation = Vector3(-0.6, PI, 0)
		_own(root, sun, "Sun")


# The retro screen, shared by every story level so it is tuned in one place.
func _make_grade() -> void:
	if ResourceLoader.exists(DIR + "grade.tscn"):
		return
	var heaven: Node = load("res://scenes/levels/heaven.tscn").instantiate()
	var layer := heaven.get_node("CanvasLayer")
	layer.owner = null
	heaven.remove_child(layer)
	for c in layer.get_children():
		c.owner = layer
		c.material = c.material.duplicate()
	var ps := PackedScene.new()
	ps.pack(layer)
	ResourceSaver.save(ps, DIR + "grade.tscn")


func _group(nm: String) -> Node3D:
	var g := Node3D.new()
	_own(root, g, nm)
	return g


func _block(parent: Node, nm: String, at: Vector3, size: Vector3, surface: String, flesh := 0.0, blood := 0.0, solid := true) -> KitBlock:
	var b := KitBlock.new()
	b.size = size
	b.surface = surface
	b.flesh = flesh
	b.blood = blood
	b.solid = solid
	b.position = at
	_own(parent, b, nm)
	return b


# `at` is the middle of the floor, `size` the space inside. doors: side -> [offset, width, height, sill].
func _room(g: Node, at: Vector3, size: Vector3, wall: String, ground: String, ceiling: String, doors := {}, flesh := 0.0, blood := 0.0) -> void:
	var t := 0.4
	_trim(g, at, size, wall, doors)
	_block(g, "Floor", at + Vector3(0, -0.25, 0), Vector3(size.x + t * 2, 0.5, size.z + t * 2), ground, 0.0, blood)
	_block(g, "Ceiling", at + Vector3(0, size.y + 0.2, 0), Vector3(size.x + t * 2, 0.4, size.z + t * 2), ceiling, flesh, blood)
	for side in ["n", "s", "e", "w"]:
		var ns: bool = side in ["n", "s"]
		var sgn := -1.0 if side in ["n", "w"] else 1.0
		var long: float = size.x + t * 2 if ns else size.z
		var base := at + (Vector3(0, 0, sgn * (size.z + t) * 0.5) if ns else Vector3(sgn * (size.x + t) * 0.5, 0, 0))
		var along := Vector3.RIGHT if ns else Vector3.BACK
		var put := func(nm: String, u0: float, u1: float, y0: float, y1: float) -> void:
			if u1 - u0 > 0.01 and y1 - y0 > 0.01:
				var b := _block(g, nm, base + along * (u0 + u1) * 0.5 + Vector3(0, (y0 + y1) * 0.5, 0),
					along * (u1 - u0) + Vector3(0, y1 - y0, 0) + (Vector3(0, 0, t) if ns else Vector3(t, 0, 0)), wall, flesh, blood)
				b.above_floor = y0
				b.wall_height = size.y
		var nm: String = "Wall" + side.to_upper()
		if not doors.has(side):
			put.call(nm, -long * 0.5, long * 0.5, 0.0, size.y)
			continue
		var d: Array = doors[side]
		var sill: float = d[3] if d.size() > 3 else 0.0
		put.call(nm + "a", -long * 0.5, d[0] - d[1] * 0.5, 0.0, size.y)
		put.call(nm + "b", d[0] + d[1] * 0.5, long * 0.5, 0.0, size.y)
		put.call(nm + "top", d[0] - d[1] * 0.5, d[0] + d[1] * 0.5, sill + d[2], size.y)
		put.call(nm + "sill", d[0] - d[1] * 0.5, d[0] + d[1] * 0.5, 0.0, sill)


# Skirting, cornice, door frames and beams for a room built by _room (see KitTrim).
const TRIM_STYLE := {"brick": "stone", "dark_brick": "stone", "concrete": "stone", "plaster": "wood", "giant_paper": "wood",
	"tiles": "tile", "rust": "steel", "plate": "steel", "steel": "steel", "marble": "marble"}
func _trim(g: Node, at: Vector3, size: Vector3, wall: String, doors: Dictionary) -> void:
	if not TRIM or not TRIM_STYLE.has(wall):
		return
	var k := KitTrim.new()
	k.position = at
	k.size = size
	k.doors = doors.duplicate(true)
	k.style = TRIM_STYLE[wall]
	_own(g, k, "Trim")


# Keeps each room's piers (KitTrim) off the stretches of wall that have something against them:
# a shelf, a portrait, a portal, a drawing scratched on it. Run on the finished level.
func _trim_busy() -> void:
	var trims := root.find_children("*", "KitTrim", true, false)
	if trims.is_empty():
		return
	var things: Array[AABB] = []
	for n in root.find_children("*", "Node3D", true, false):
		var box := _thing_box(n)
		if box.has_volume():
			things.append(_to_root(n) * box)
	for t: KitTrim in trims:
		var inv := _to_root(t).affine_inverse()
		var half := t.size * 0.5
		var busy := {}
		for b in things:
			var l: AABB = inv * b
			var c := l.get_center()
			if absf(c.x) > half.x + 0.05 or absf(c.z) > half.z + 0.05 or c.y < -0.1 or c.y > t.size.y + 0.1:
				continue                          # outside the room: its own walls, the next room
			var near := {"n": l.position.z < -half.z + 1.0, "s": l.end.z > half.z - 1.0,
				"w": l.position.x < -half.x + 1.0, "e": l.end.x > half.x - 1.0}
			for side in near:
				if near[side]:
					var span := [l.position.x, l.end.x] if side in ["n", "s"] else [l.position.z, l.end.z]
					busy[side] = busy.get(side, []) + [span]
		t.busy = busy


# What a placed piece takes up, in its own space (nothing for things you cannot see).
func _thing_box(n: Node) -> AABB:
	if n is KitTrim or n is Area3D:
		return AABB()
	if n is KitProp:
		var r := maxf(0.6, n.length * 0.5)
		var hgt := maxf(1.2, n.length)
		return AABB(Vector3(-r, -hgt, -r), Vector3(r, hgt, r) * 2.0)
	if n is Portal:
		return AABB(Vector3(-n.size.x * 0.5, -n.size.y, -0.3), Vector3(n.size.x, n.size.y * 2.0, 0.6))
	var sz = n.get("size")
	if sz is Vector3 and n.get_script() != null:
		return AABB(-sz * 0.5, sz)
	return AABB()


func _to_root(n: Node) -> Transform3D:
	var xf := Transform3D()
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


# The small dark space behind a portal, so your body has somewhere to be while you step through.
# `at` is the outer face of the wall, at the floor; `yaw` is the way the portal faces.
func _niche(g: Node, at: Vector3, yaw: float, size: Vector2) -> void:
	var n := Node3D.new()
	_own(g, n, "Niche")
	n.position = at
	n.rotation.y = yaw
	_block(n, "Floor", Vector3(0, -0.25, -0.8), Vector3(size.x + 0.4, 0.5, 1.6), "black")
	_block(n, "Back", Vector3(0, size.y * 0.5, -1.7), Vector3(size.x + 0.4, size.y, 0.2), "black")
	_block(n, "Roof", Vector3(0, size.y + 0.1, -0.8), Vector3(size.x + 0.4, 0.2, 1.6), "black")
	for s in [-1, 1]:
		_block(n, "Side", Vector3(s * (size.x * 0.5 + 0.1), size.y * 0.5, -0.8), Vector3(0.2, size.y, 1.6), "black")


# The same for a portal at any angle. `xf`: middle of the sill, +Y up for whoever walks out, +Z out.
func _pocket(g: Node, xf: Transform3D, size: Vector2, surface := "black", deep := 1.8) -> void:
	var n := Node3D.new()
	n.transform = xf
	_own(g, n, "Pocket")
	_block(n, "Floor", Vector3(0, -0.2, -deep * 0.5), Vector3(size.x + 0.4, 0.4, deep), surface)
	_block(n, "Back", Vector3(0, size.y * 0.5, -deep - 0.1), Vector3(size.x + 0.4, size.y, 0.2), "black")
	_block(n, "Roof", Vector3(0, size.y + 0.1, -deep * 0.5), Vector3(size.x + 0.4, 0.2, deep), "black")
	for s in [-1, 1]:
		_block(n, "Side", Vector3(s * (size.x * 0.5 + 0.1), size.y * 0.5, -deep * 0.5), Vector3(0.2, size.y, deep), "black")


# A flat wall, floor or ceiling `size` big with holes in it. `xf`: its middle, +Z into the room.
func _sheet(g: Node, nm: String, xf: Transform3D, size: Vector2, holes: Array, surface: String, thick := 0.4) -> void:
	var n := Node3D.new()
	n.transform = xf
	_own(g, n, nm)
	var ys: Array = [-size.y * 0.5, size.y * 0.5]
	for h: Rect2 in holes:
		ys.append_array([h.position.y, h.end.y])
	ys.sort()
	for i in ys.size() - 1:
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		if y1 - y0 < 0.01:
			continue
		var cut: Array = []
		for h: Rect2 in holes:
			if h.position.y < y1 - 0.005 and h.end.y > y0 + 0.005:
				cut.append(h)
		cut.sort_custom(func(a, b): return a.position.x < b.position.x)
		var x := -size.x * 0.5
		for h in cut + [Rect2(size.x * 0.5, 0, 1, 1)]:
			if h.position.x - x > 0.01:
				var b := _block(n, "Part", Vector3((x + h.position.x) * 0.5, (y0 + y1) * 0.5, -thick * 0.5), Vector3(h.position.x - x, y1 - y0, thick), surface)
				if absf(xf.basis.y.y) > 0.9:
					b.above_floor = y0 + size.y * 0.5
					b.wall_height = size.y
			x = h.end.x


# A portal at any angle; `xf` like _pocket's.
func _door_at(g: Node, nm: String, xf: Transform3D, size: Vector2) -> Portal:
	var p := _portal(g, nm, Vector3.ZERO, 0.0, size)
	p.transform = xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, 0))
	return p


# Where a door stands: middle of its sill, the way out of it, and up for whoever uses it.
func _at(pos: Vector3, out: Vector3, up := Vector3.UP) -> Transform3D:
	return Transform3D(Basis(up.cross(out), up, out), pos)


func _stairs(g: Node, at: Vector3, yaw: float, run: float, rise: float, width: float, surface := "dark_brick") -> KitStairs:
	var s := KitStairs.new()
	s.run = run
	s.rise = rise
	s.width = width
	s.surface = surface
	s.position = at
	s.rotation.y = yaw
	_own(g, s, "Stairs")
	return s


func _prop(g: Node, kind: String, at: Vector3, yaw := 0.0, more := {}) -> KitProp:
	var p := KitProp.new()
	p.kind = kind
	for k in more:
		p.set(k, more[k])
	p.position = at
	p.rotation.y = yaw
	_own(g, p, kind.to_pascal_case())
	return p


func _lamp(g: Node, at: Vector3, c: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	_own(g, l, "Light")
	return l


func _eyes(g: Node, at: Vector3, yaw: float, size: Vector2, count: int, eye: float, pattern: int) -> void:
	var e := EyeSwarm.new()
	e.size = size
	e.count = count
	e.eye_size = eye
	e.pattern = pattern
	e.position = at
	e.rotation.y = yaw
	_own(g, e, "Eyes")


func _door(g: Node, nm: String, at: Vector3, size: Vector3, start_open := false) -> KitDoor:
	var d := KitDoor.new()
	d.size = size
	d.surface = "rust"
	d.start_open = start_open
	d.position = at
	_own(g, d, nm)
	return d


# `at` is the middle of the sill.
func _portal(g: Node, nm: String, at: Vector3, yaw: float, size: Vector2) -> Portal:
	var p := Portal.new()
	p.size = size
	p.position = at + Vector3(0, size.y * 0.5, 0)
	p.rotation.y = yaw
	_own(g, p, nm)
	return p


func _pair(a: Portal, b: Portal) -> void:
	a.target = b
	b.target = a


func _area(a: Area3D, g: Node, nm: String, at: Vector3, size: Vector3) -> Area3D:
	a.position = at
	_own(g, a, nm)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	_own(a, c, "Shape")
	return a


func _loop(g: Node, nm: String, at: Vector3, to: Vector3, size: Vector3, times: int, lines: Array) -> LoopTrigger:
	var l := _area(LoopTrigger.new(), g, nm, at, size) as LoopTrigger
	l.max_loops = times
	l.lines = PackedStringArray(lines)
	var m := Marker3D.new()
	m.position = to
	_own(g, m, nm + "Target")
	l.target = m
	return l


func _gravity(g: Node, nm: String, at: Vector3, size: Vector3, turn: Vector3) -> GravityZone:
	var z := _area(GravityZone.new(), g, nm, at, size) as GravityZone
	z.rotation = turn
	return z


func _say(g: Node, nm: String, at: Vector3, size: Vector3, lines: Array) -> StoryTrigger:
	var t := _area(StoryTrigger.new(), g, nm, at, size) as StoryTrigger
	t.lines = PackedStringArray(lines)
	return t


func _checkpoint(g: Node, at: Vector3, size: Vector3) -> void:
	_area(Checkpoint.new(), g, "Checkpoint", at, size)


func _exit(g: Node, at: Vector3, size: Vector3, from: String, lines: Array) -> LevelExit:
	var x := _area(LevelExit.new(), g, "Exit", at, size) as LevelExit
	x.lines = PackedStringArray(lines)
	if NEXT.has(from):
		x.next_scene = DIR + NEXT[from] + ".tscn"
	return x


func _marker(g: Node, at: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.position = at
	_own(g, m, "Spot")
	return m


func _gaze(g: Node, nm: String, at: Vector3, lines: Array, size: float, reach: float, active := true) -> GazePoint:
	var p := GazePoint.new()
	p.lines = PackedStringArray(lines)
	p.size = size
	p.reach = reach
	p.active = active
	p.position = at
	_own(g, p, nm)
	return p


# No trigger when `area` is zero: something else calls start().
func _fight(g: Node, nm: String, who: Array, where: Array, at: Vector3, area: Vector3, lock: Array, reward: Array, drop: int) -> Encounter:
	var e := Encounter.new()
	e.enemies = PackedStringArray(who)
	e.health_drop = drop
	_own(g, e, nm)
	for d in lock:
		e.lock.append(d)
	for d in reward:
		e.reward.append(d)
	for p in where:
		_marker(e, p)
	if area != Vector3.ZERO:
		var a := _area(Area3D.new(), e, "Trigger", at, area)
		a.monitorable = false
		e.trigger = a
	return e


# A GravityZone given as a box in the world: `turn` makes its +Y the new up.
func _gzone(g: Node, nm: String, at: Vector3, world_size: Vector3, turn: Vector3) -> GravityZone:
	var b := Basis.from_euler(turn)
	var local := (b.inverse() * world_size).abs()
	return _gravity(g, nm, at, local, turn)


func _warp(g: Node, nm: String, at: Vector3, size: Vector3, warp: float, swirl: float, split: float, breathe: float, reach := 0.0) -> WarpZone:
	var z := _area(WarpZone.new(), g, nm, at, size) as WarpZone
	z.warp = warp
	z.swirl = swirl
	z.split = split
	z.breathe = breathe
	z.reach = reach
	return z


func _dolly(g: Node, nm: String, at: Vector3, size: Vector3, focus: Node3D, strength: float) -> DollyZone:
	var z := _area(DollyZone.new(), g, nm, at, size) as DollyZone
	z.focus = focus
	z.strength = strength
	return z


# An UnseenSwap with an empty Node3D for each version, to fill in.
func _swap(g: Node, nm: String, at: Vector3, versions: Array) -> UnseenSwap:
	var s := UnseenSwap.new()
	s.position = at
	s.bounds = AABB()
	_own(g, s, nm)
	for v in versions:
		_own(s, Node3D.new(), v)
	return s


func _switch(g: Node, nm: String, xf: Transform3D, starts: Encounter) -> PowerSwitch:
	var s := PowerSwitch.new()
	s.transform = xf
	s.starts = starts
	_own(g, s, nm)
	return s


func _save(id: String) -> void:
	_trim_busy()
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, DIR + id + ".tscn")
	print("%s: %s" % [id, "saved" if err == OK else "FAILED %d" % err])
	root.free()
