extends Node
# Lays out the story levels once, as ordinary scenes made of kit pieces (scripts/kit). From then on
# they are edited in the editor: running this again OVERWRITES the level you name.
#   godot --headless --path . res://tools/make_story_levels.tscn -- cellar hooks corridor ...

const DIR := "res://scenes/story/"
const NEXT := {
	"cellar": "hooks", "hooks": "corridor", "corridor": "abattoir", "abattoir": "mansion",
	"mansion": "breach", "breach": "stairway", "stairway": "plaza",
}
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
	_level("THE CELLAR", ["The floor of your study was never very thick.", "Home. It was never empty."], 0,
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
	_gaze(a, "Jars", Vector3(-4.6, 1.2, 3.2), ["She labelled every jar. Plums, the first autumn. Plums, the second.", "The last label only says: for when he is back."], 0.9, 4.0)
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
	_say(b, "BackAgain", Vector3(-6.6, 1.5, -19.8), Vector3(1.0, 3, 2.4), ["You climbed the stairs. This is still the cellar.", "Up has never been the way out of anything."])
	var to_table := _door(b, "TableDoor", Vector3(5, 1.4, -25.2), Vector3(2.4, 2.8, 0.3))
	_fight(b, "FirstBelievers", ["believer", "believer", "believer", "frenzied"], [Vector3(-2, 0, -23), Vector3(2, 0, -23), Vector3(-6.5, 0, -13), Vector3(6.5, 0, -17)],
		Vector3(0, 1.5, -9.2), Vector3(15, 3, 2), [], [to_table], 1)

	# The table laid for three.
	var c := _group("Table")
	_room(c, Vector3(5, 0, -32.6), Vector3(12, 3.6, 14), "brick", "slabs", "ceiling", {"s": [0, 2.4, 2.8], "n": [0, 3.0, 3.0]}, 0.6, 0.4)
	_prop(c, "table", Vector3(5, 0, -32))
	for p in [[Vector3(3.2, 0, -32), FACE_E], [Vector3(6.8, 0, -32), FACE_W], [Vector3(5, 0, -33.3), N]]:
		_prop(c, "chair", p[0], p[1])
	for x in [4.2, 5.0, 5.8]:
		_block(c, "Plate", Vector3(x, 0.88, -32), Vector3(0.3, 0.03, 0.3), "bone", 0, 0, false)
	_prop(c, "candle", Vector3(5, 0.86, -31.7), 0, {"light_energy": 1.8, "light_range": 7.0})
	_gaze(c, "Plates", Vector3(5, 0.95, -32), ["Three plates, down here too.", "Someone has been eating from yours."], 0.8, 3.6)
	for s in [-1, 1]:
		_prop(c, "torch", Vector3(5 + s * 5.95, 2.4, -36), FACE_E if s < 0 else FACE_W, {"light_energy": 4.5})
		_prop(c, "barrel", Vector3(5 + s * 5.2, 0, -26.6))
	_prop(c, "figure", Vector3(1.2, 3.6, -28.0), 0.4, {"length": 0.7})
	var down := _door(c, "DarkDoor", Vector3(5, 1.5, -40.0), Vector3(3.0, 3.0, 0.3))
	_fight(c, "Guests", ["believer", "fast", "believer", "fast", "believer"], [Vector3(1, 0, -38), Vector3(9, 0, -38), Vector3(10, 0, -29)],
		Vector3(5, 1.5, -29.2), Vector3(11, 3, 1.5), [to_table], [down], 1)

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
	var loop := _loop(d, "Loop", Vector3(5, -drop * 3 + 1.2, -40.4 - run * 3), Vector3(5, -drop + 1.2, -40.4 - run), Vector3(3, 6, 0.3), 3,
		["The same step, worn in the same place.", "You could go back up. You know where up goes.", "Keep going. You have walked away from worse."])
	loop.max_loops = 3
	var e := _group("Bottom")
	var by := -drop * 5
	var bz := -40.4 - run * 5
	_room(e, Vector3(5, by, bz - 4.4), Vector3(6, 3.4, 8), "brick", "slabs", "ceiling", {"s": [0, 3.0, 3.4], "n": [0, 2.0, 2.6]}, 1.0, 0.8)
	_block(e, "Dark", Vector3(5, by + 1.3, bz - 10.2), Vector3(2.4, 2.8, 0.3), "black")
	_block(e, "Sill", Vector3(5, by - 0.25, bz - 9.6), Vector3(2.4, 0.5, 1.6), "tiles")
	_prop(e, "figure", Vector3(3.2, by + 3.4, bz - 6.5), 0.3, {"length": 0.6})
	_lamp(e, Vector3(5, by + 2.6, bz - 7.2), Color(1.0, 0.25, 0.15), 2.5, 8.0)
	_exit(e, Vector3(5, by + 1.3, bz - 9.4), Vector3(2, 2.6, 0.8), "cellar", ["Below the cellar there is another house.", "This one knew you were coming."])


func _hooks() -> void:
	_level("THE HALL OF HOOKS", ["They hung their offerings here."], 1,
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
	_gaze(a, "Block", Vector3(-4.2, 0.9, 6.5), ["A child's shoe, weighed and labelled.", "They gave up what they had. You were not there to say no."], 0.6, 3.5)
	_gaze(a, "Larder", Vector3(0, 1.5, 0.4), ["A larder. Two steps deep. You can hear it echo."], 1.0, 4.5)
	_say(a, "Smaller", Vector3(0, 1.5, -4.2), Vector3(4, 3, 1.0), ["All of that was inside the cupboard.", "That is where she kept it. Where else."])
	_block(a, "Dark", Vector3(0, 1.4, -11.2), Vector3(2.8, 3.0, 0.3), "black")
	_block(a, "Sill", Vector3(0, -0.25, -10.2), Vector3(2.8, 0.5, 1.8), "wood")
	_exit(a, Vector3(0, 1.4, -10.2), Vector3(2.2, 2.8, 0.8), "hooks", ["All the letters you sent back had to go somewhere."])

	# Inside it.
	var h := _group("GreatHall")
	var ox := 60.0
	_room(h, Vector3(ox, 0, 0), Vector3(26, 13, 60), "concrete", "tiles", "ceiling", {"s": [0, 2.5, 3.0], "n": [0, 2.5, 3.0]}, 1.0, 1.0)
	_niche(h, Vector3(ox, 0, 30.4), FACE_N, Vector2(2.5, 3.0))
	_niche(h, Vector3(ox, 0, -30.4), N, Vector2(2.5, 3.0))
	_pair(front, _portal(h, "HallSouth", Vector3(ox, 0, 30.1), FACE_N, Vector2(2.5, 3.0)))
	_pair(back, _portal(h, "HallNorth", Vector3(ox, 0, -30.1), N, Vector2(2.5, 3.0)))
	for i in 5:
		var z := 22.0 - i * 11.0
		for s in [-1, 1]:
			_prop(h, "column", Vector3(ox + s * 9, 0, z), 0, {"length": 13.0})
			if i % 2 == 0:
				_prop(h, "brazier", Vector3(ox + s * 6.8, 0, z), 0, {"light_energy": 4.0, "light_range": 15.0})
		_block(h, "Rail%d" % i, Vector3(ox, 9.0, z - 4), Vector3(26, 0.25, 0.25), "rust", 0, 0, false)
		for k in 5:
			if (i * 3 + k) % 4 != 1:
				_prop(h, ["hog", "side", "figure", "side", "hog"][(i + k) % 5], Vector3(ox - 8 + k * 4, 9.0, z - 4), k * 1.3, {"length": 3.0 + (i * 2 + k) % 3})
	_lamp(h, Vector3(ox, 8, -20), Color(1.0, 0.4, 0.25), 3.0, 22.0)
	var out := _door(h, "WayOut", Vector3(ox, 1.5, -29.6), Vector3(2.8, 3.0, 0.3))
	var f1 := _fight(h, "Ambush1", ["believer", "believer", "fast", "believer"], [Vector3(ox - 10, 0, 12), Vector3(ox + 10, 0, 12), Vector3(ox, 0, 4)],
		Vector3(ox, 1.5, 19), Vector3(26, 3, 2), [], [], 0)
	_fight(h, "Ambush2", ["fast", "fast", "ranged", "believer", "fast"], [Vector3(ox - 11, 0, -4), Vector3(ox + 11, 0, -4), Vector3(ox, 0, -14)],
		Vector3(ox, 1.5, 2), Vector3(26, 3, 2), [], [], 1)
	_fight(h, "Ambush3", ["bound", "frenzied", "frenzied", "ranged", "ranged", "believer"], [Vector3(ox, 0, -26), Vector3(ox - 8, 0, -27), Vector3(ox + 8, 0, -27)],
		Vector3(ox, 1.5, -13), Vector3(26, 3, 2), [], [out], 2)
	f1.first_delay = 0.2
	_gaze(h, "HungOne", Vector3(ox, 5.0, 18), ["Each of them has a name sewn into the collar.", "They were proud to be asked."], 1.4, 14.0)


func _corridor() -> void:
	_level("", ["Every letter she wrote you."], -1,
		Vector3(0, 1, -3), Color(0.55, 0.48, 0.4), 1.2, Color(0.02, 0.015, 0.014), 0.04)
	root.calm = true
	root.bake_navigation = false
	var c := _group("Corridor")
	var mid := -27.5
	_block(c, "Floor", Vector3(0, -0.25, mid), Vector3(4, 0.5, 75), "wood")
	_block(c, "Runner", Vector3(0, 0.01, mid), Vector3(1.6, 0.04, 75), "carpet", 0, 0, false)
	_block(c, "Ceiling", Vector3(0, 3.45, mid), Vector3(4, 0.5, 75), "wood")
	for s in [-1, 1]:
		_block(c, "Wall%d" % s, Vector3(s * 2.2, 1.6, mid), Vector3(0.4, 3.2, 75), "plaster")
	_block(c, "FarEnd", Vector3(0, 1.6, -65), Vector3(4, 3.2, 0.4), "black")
	# The same five metres, fourteen times.
	for i in 14:
		var z := 5.0 - i * 5.0
		_block(c, "Beam%d" % i, Vector3(0, 3.05, z), Vector3(4, 0.3, 0.25), "wood", 0, 0, false)
		_prop(c, "portrait", Vector3(-1.97, 1.6, z - 2.5), FACE_E)
		for k in 3:
			_block(c, "Letter", Vector3(1.98, 1.25 + k * 0.32, z - 1.6 - k * 0.55), Vector3(0.02, 0.22, 0.32), "paper", 0, 0, false)
		if i % 2 == 0:
			_prop(c, "candle", Vector3(1.75, 1.0, z - 4.0), 0, {"light_energy": 2.4, "light_range": 7.5})
			_block(c, "Shelf", Vector3(1.85, 0.97, z - 4.0), Vector3(0.3, 0.05, 0.3), "wood", 0, 0, false)
	var loop := _loop(c, "Loop", Vector3(0, 1.6, -33), Vector3(0, 1.6, -13), Vector3(4, 3.2, 0.3), -1, [
		"\"The plums are in. She asks when you are home.\"",
		"\"You need not write much. Only that you are well.\"",
		"\"I heard the gate. It was not you.\"",
		"You are good at this. Walking away.",
		"She is calling you. From behind. She always was.",
		"Turn around."])
	var b := BehindYou.new()
	_own(root, b, "BehindYou")
	b.position = Vector3(0, 0, 3)
	b.nearest_z = 3.0
	b.loop = loop
	for s in [-1, 1]:
		_block(b, "Side%d" % s, Vector3(s * 1.5, 1.6, 0), Vector3(1.0, 3.2, 0.3), "plaster")
	_block(b, "Top", Vector3(0, 2.9, 0), Vector3(2.0, 0.6, 0.3), "plaster")
	_block(b, "Glow", Vector3(0, 1.3, 0.5), Vector3(2.0, 2.6, 0.05), "light")
	_lamp(b, Vector3(0, 1.6, -0.6), Color(1.0, 0.9, 0.7), 2.5, 7.0)
	_exit(b, Vector3(0, 1.3, 0.1), Vector3(1.8, 2.6, 0.5), "corridor", ["It was one step behind you the whole way."])


func _abattoir() -> void:
	_level("THE ABATTOIR", ["Salvation through suffering."], 2,
		Vector3(0, 1, 17), Color(0.5, 0.36, 0.32), 1.3, Color(0.07, 0.02, 0.016), 0.012)
	var g := _group("KillingFloor")
	var h := 14.0
	_room(g, Vector3.ZERO, Vector3(26, h, 40), "plate", "floor", "plate", {"s": [0, 3.0, 3.0, h - 3.0]}, 0.6, 1.0)
	for p in [Vector3(-7, 0, 6), Vector3(7, 0, 2), Vector3(-6, 0, -6), Vector3(8, 0, -9), Vector3(0, 0, -1)]:
		_block(g, "Machine", p + Vector3(0, 1.0, 0), Vector3(3.2, 2.0, 1.8), "rust", 0.3, 1.0)
		_block(g, "Roller", p + Vector3(0, 2.2, 0), Vector3(3.6, 0.35, 0.8), "steel")
	for s in [-1, 1]:
		_block(g, "Catwalk%d" % s, Vector3(s * 11.4, 4.2, 2), Vector3(3.0, 0.25, 24), "plate")
		for z in [-9.0, 2.0, 13.0]:
			_block(g, "Post", Vector3(s * 10.1, 2.1, z), Vector3(0.25, 4.2, 0.25), "steel")
	for p in [Vector3(-6, h, 10), Vector3(6, h, 10), Vector3(-6, h, -4), Vector3(6, h, -4)]:
		_prop(g, "lamp", p, 0, {"length": 6.0, "light_energy": 8.0, "light_range": 18.0})
	# The line: up the far wall and over the ceiling. Meat rides it; so do you.
	_block(g, "BeltFloor", Vector3(0, 0.02, -17), Vector3(5, 0.06, 6), "flesh", 0, 0, false)
	_block(g, "BeltWall", Vector3(0, h * 0.5, -19.97), Vector3(5, h, 0.06), "flesh", 0, 0, false)
	_block(g, "BeltCeiling", Vector3(0, h - 0.03, 0), Vector3(5, 0.06, 40), "flesh", 0, 0, false)
	for z in [-12.0, -5.0, 3.0, 10.0]:
		for s in [-1, 1]:
			_prop(g, "side" if s > 0 else "hog", Vector3(s * 4.2, h, z), z, {"length": 2.4})
	_lamp(g, Vector3(0, 9, -17), Color(1.0, 0.25, 0.12), 3.5, 11.0)
	var floor_fight := _fight(g, "FloorFight", ["believer", "bloated", "fast", "ranged", "believer", "bloated", "frenzied", "fast"],
		[Vector3(-10, 0, -14), Vector3(10, 0, -14), Vector3(0, 0, -10), Vector3(-10, 0, 0), Vector3(10, 0, -3)],
		Vector3(0, 1.5, 12), Vector3(26, 3, 2), [], [], 2)
	var wall := _gravity(g, "UpTheWall", Vector3(0, h * 0.5, -18.9), Vector3(6, 2.2, h), Vector3(PI * 0.5, 0, 0))
	var ceiling := _gravity(g, "OverTheCeiling", Vector3(0, h - 1.3, 0), Vector3(26, 2.6, 40), Vector3(0, 0, PI))
	wall.after = floor_fight
	ceiling.after = floor_fight
	_say(g, "Invite", Vector3(0, 1.5, -15), Vector3(8, 3, 2), ["The line runs up the wall.", "Nobody who rode it complained about the direction."])
	var below := _fight(g, "FromBelow", ["ranged", "ranged", "choirmaster", "ranged"],
		[Vector3(-8, 0, 12), Vector3(8, 0, 12), Vector3(0, 0, 4), Vector3(-9, 0, -8)],
		Vector3(0, h - 1.3, -13), Vector3(26, 2.4, 2), [], [], 1)
	below.first_delay = 0.2
	_say(g, "Upside", Vector3(0, h - 1.3, -10), Vector3(26, 2.4, 1), ["From up here it looks like they are the ones hanging."])
	# The door only someone upside down can use.
	_block(g, "DoorFloor", Vector3(0, h + 0.25, 21.2), Vector3(3.4, 0.5, 2.6), "wood")
	_block(g, "DoorDark", Vector3(0, h - 1.5, 22.3), Vector3(3.4, 3.4, 0.3), "black")
	for s in [-1, 1]:
		_block(g, "DoorSide%d" % s, Vector3(s * 1.7, h - 1.5, 21.3), Vector3(0.4, 3.4, 1.8), "wood")
	_lamp(g, Vector3(0, h - 1.6, 19.2), Color(1.0, 0.85, 0.6), 3.0, 8.0)
	var up_zone := _gravity(g, "DoorCeiling", Vector3(0, h - 1.3, 21.0), Vector3(3, 2.6, 2.4), Vector3(0, 0, PI))
	up_zone.after = floor_fight
	_exit(g, Vector3(0, h - 1.4, 21.4), Vector3(2.8, 2.6, 0.8), "abattoir", ["The floor was a ceiling. The house above it has been aired and dusted.", "You are expected."])


func _mansion() -> void:
	_level("THE GUEST HOUSE", ["Candles in every window. Beds turned down."], -1,
		Vector3(0, 1, 11), Color(0.62, 0.5, 0.4), 0.7, Color(0.04, 0.025, 0.02), 0.012)
	# Gallery: portraits, and two mirrors that have been looking at each other for years.
	var a := _group("Gallery")
	_room(a, Vector3(0, 0, 0), Vector3(7, 4.6, 26), "plaster", "wood", "ceiling", {"n": [0, 2.6, 3.2], "e": [7, 1.6, 2.6]})
	_block(a, "Runner", Vector3(0, 0.01, 0), Vector3(2.4, 0.04, 26), "carpet", 0, 0, false)
	for z in [9.5, 3.5, -8.5]:
		_prop(a, "portrait", Vector3(-3.46, 2.0, z), FACE_E)
		_prop(a, "portrait", Vector3(3.46, 2.0, z - 1.0), FACE_W)
	for z in [10.5, 1.0, -10.5]:
		for s in [-1, 1]:
			_block(a, "Stand", Vector3(s * 3.1, 0.5, z), Vector3(0.4, 1.0, 0.4), "gold")
			_prop(a, "candle", Vector3(s * 3.1, 1.0, z), 0, {"light_energy": 1.5, "light_range": 7.5})
	var m1 := _portal(a, "MirrorWest", Vector3(-3.44, 0.5, -4), FACE_E, Vector2(1.8, 2.8))
	var m2 := _portal(a, "MirrorEast", Vector3(3.44, 0.5, -4), FACE_W, Vector2(1.8, 2.8))
	_pair(m1, m2)
	for m in [m1, m2]:
		m.recursive = true
		m.traversable = false
		m.render_distance = 14.0
		var sx: float = signf(m.position.x)
		for s in [-1, 1]:
			_block(a, "MirrorFrame", Vector3(sx * 3.42, 1.9, -4 + s * 0.98), Vector3(0.16, 3.0, 0.16), "gold", 0, 0, false)
		for y in [0.42, 3.38]:
			_block(a, "MirrorFrame", Vector3(sx * 3.42, y, -4), Vector3(0.16, 0.16, 2.1), "gold", 0, 0, false)
	_gaze(a, "Faceless", Vector3(-3.4, 2.0, 3.5), ["A family. The painter gave up on the father."], 0.6, 4.0)
	_gaze(a, "Mirror", Vector3(-3.4, 1.9, -4), ["You, and you, and you. None of them turns round."], 0.9, 4.5)
	# Nursery: the dollhouse shows the room she is standing in.
	var b := _group("Nursery")
	_room(b, Vector3(8.4, 0, 7), Vector3(9, 3.6, 9), "plaster", "wood", "ceiling", {"w": [0, 1.6, 2.6]})
	_prop(b, "bed", Vector3(11.4, 0, 4.2))
	_prop(b, "chair", Vector3(6.2, 0, 10.4), FACE_N)
	_prop(b, "table", Vector3(10.4, 0, 8.6), FACE_E)
	for s in [-1, 1]:
		_block(b, "DollSide", Vector3(10.4, 1.36, 8.6 + s * 0.72), Vector3(0.7, 1.0, 0.06), "wood")
	_block(b, "DollBack", Vector3(10.72, 1.36, 8.6), Vector3(0.06, 1.0, 1.5), "wood")
	_block(b, "DollRoof", Vector3(10.4, 1.9, 8.6), Vector3(0.9, 0.08, 1.7), "carpet")
	var doll := _portal(b, "Dollhouse", Vector3(10.1, 0.88, 8.6), FACE_W, Vector2(1.38, 0.96))
	doll.traversable = false
	doll.render_distance = 9.0
	var view := Marker3D.new()
	_own(root, view, "DollhouseView")
	view.position = Vector3(0, 3.4, -18.5)
	view.scale = Vector3.ONE * 9.0
	doll.target = view
	_prop(b, "candle", Vector3(9.9, 0.86, 7.7), 0, {"light_energy": 1.8, "light_range": 8.0})
	_gaze(b, "DollhousePoint", Vector3(10.1, 1.36, 8.6), ["A doll's house. You built it, the winter before.", "There is someone standing in the big room."], 0.7, 3.0)
	_gaze(b, "Bed", Vector3(11.4, 0.7, 4.2), ["Her bed. It is made. It has been made for a long time."], 0.8, 3.0)
	# The ballroom, laid for guests who never came, until you did.
	var c := _group("Ballroom")
	_room(c, Vector3(0, 0, -30), Vector3(28, 8, 32.4), "plaster", "marble", "ceiling", {"s": [0, 2.6, 3.2], "n": [0, 2.8, 3.2]})
	for x in [-10, 10]:
		for z in [-20, -30, -40]:
			_prop(c, "column", Vector3(x, 0, z), 0, {"length": 8.0})
			_block(c, "Stand", Vector3(x * 0.82, 0.5, z), Vector3(0.4, 1.0, 0.4), "gold")
			_prop(c, "candle", Vector3(x * 0.82, 1.0, z), 0, {"light_energy": 2.6, "light_range": 12.0})
	for p in [Vector3(-12, 0, -25), Vector3(12, 0, -25), Vector3(-12, 0, -36), Vector3(12, 0, -36)]:
		_prop(c, "table", p, FACE_E)
	_block(c, "Carpet", Vector3(0, 0.01, -30), Vector3(9, 0.04, 22), "carpet", 0, 0, false)
	var out := _door(c, "WayOut", Vector3(0, 1.6, -46.4), Vector3(2.8, 3.2, 0.3))
	var way_in := _door(c, "WayIn", Vector3(0, 1.6, -13.6), Vector3(2.6, 3.2, 0.3), true)
	var w := WifeScene.new()
	_own(root, w, "WifeScene")
	w.position = Vector3(0, 0, -32)
	var ghost := Ghost.new()
	_own(w, ghost, "Wife")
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
	var start := _say(c, "SheTurns", Vector3(0, 1.5, -20), Vector3(20, 3, 2), ["She is not here. She is not gone either.", "Do not look away from her."])
	start.entered.connect(w.start, CONNECT_PERSIST)
	_block(c, "Dark", Vector3(0, 1.6, -48.4), Vector3(3.2, 3.4, 0.3), "hellfire")
	_block(c, "Sill", Vector3(0, -0.25, -47.5), Vector3(3.2, 0.5, 1.8), "marble")
	_exit(c, Vector3(0, 1.6, -47.4), Vector3(2.6, 3, 0.8), "mansion", ["Behind the last door the house stops pretending."])


func _breach() -> void:
	_level("THE BREACH", ["It was watching the whole time."], 3,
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
	var boss := _fight(g, "Warden", ["warden", "frenzied", "frenzied", "choirmaster"],
		[Vector3(0, 0, -20), Vector3(-12, 0, -18), Vector3(12, 0, -18), Vector3(0, 0, -28)],
		Vector3.ZERO, Vector3.ZERO, [], [], 2)
	boss.first_delay = 3.0
	first.cleared.connect(boss.start, CONNECT_PERSIST)
	_gaze(g, "Watching", Vector3(0, 6, -31), ["All those eyes, and not one of them is closed."], 4.0, 40.0)
	# The way up, once he is dead.
	var beam := _group("Beam")
	beam.position = Vector3(0, 0, -26)
	_block(beam, "Step", Vector3(0, 0.03, 0), Vector3(5, 0.06, 5), "marble", 0, 0, false)
	var l := _lamp(beam, Vector3(0, 4, 0), Color(0.85, 0.9, 1.0), 4.0, 18.0)
	l.name = "BeamLight"
	for i in 5:
		_block(beam, "Stair%d" % i, Vector3(0, 0.3 + i * 0.2, -0.6 - i * 0.5), Vector3(3.4, 0.2, 0.5), "marble", 0, 0, false)
	var ex := _exit(beam, Vector3(0, 1.5, -1.0), Vector3(3.6, 3, 2.5), "breach", ["He kept the others in.", "There was never a lock on your side."])
	ex.after = boss


func _stairway() -> void:
	_level("THE STAIRWAY", ["A place that should not exist. It goes up."], -1,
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
	_exit(top, Vector3(5.25, 1.5, -3.9), Vector3(3.2, 3, 1.0), "stairway", ["Nobody is at the gate. You hold it open behind you, out of habit."])

	# Past the third turn you are put back on the second, until you look down and see her.
	var loop := _loop(root, "Loop", Vector3(5.25, turn * 3 + 2.2, 1.0), Vector3(5.25, turn * 2 + 2.2, 1.0), Vector3(3.5, 4.0, 0.3), -1,
		["Another turn. The same turn.", "The eyes are not on you. They are looking past you, down.", "Look down.", "Look down the middle. She is right there."])
	var kid := Ghost.new()
	_own(root, kid, "Daughter")
	kid.height = 1.1
	kid.solid = 1.0
	kid.position = Vector3(0, turn + 0.2, 0)
	_block(root, "HerStone", Vector3(0, turn - 0.05, 0), Vector3(1.6, 0.3, 1.6), "carpet")
	var p := _gaze(root, "Her", Vector3(0, turn + 1.0, 0), [], 1.3, 24.0)
	p.hold = 1.6
	p.urgent = true
	var s := DaughterStairs.new()
	_own(root, s, "DaughterStairs")
	s.loop = loop
	s.ghost = kid
	s.point = p


func _plaza() -> void:
	_level("HEAVEN", ["There was no gate. Nobody came to meet you."], -1,
		Vector3(0, 1, 24), Color(0.8, 0.74, 0.7), 0.42, Color(0.86, 0.82, 0.76), 0.004, true)
	var Arena := preload("res://scripts/heaven_arena.gd")
	var sun: DirectionalLight3D = root.get_node("Sun")
	sun.light_color = Color(1, 0.93, 0.84)
	sun.light_energy = 0.9
	sun.rotation = Vector3(-0.35, 0.5, 0)
	var sky := (root.get_node("WorldEnvironment") as WorldEnvironment).environment.sky.sky_material as ShaderMaterial
	sky.shader = preload("res://scripts/arena_noise.gd").make_shader(Arena.SKY_SHADER)
	sky.set_shader_parameter("sun_dir", Basis.from_euler(sun.rotation) * Vector3.BACK)

	# One avenue. The arch at its far end is the arch at its near end.
	var g := _group("Avenue")
	_block(g, "Floor", Vector3(0, -0.5, 0), Vector3(34, 1, 68), "marble")
	for s in [-1, 1]:
		for i in 7:
			var z := 27.0 - i * 9.0
			_prop(g, "column", Vector3(s * 8.5, 0, z), 0, {"length": 9.0})
		_block(g, "Lintel%d" % s, Vector3(s * 8.5, 9.4, 0), Vector3(2.0, 0.8, 58), "marble")
		if s > 0:
			_block(g, "ParapetR", Vector3(16.6, 0.6, 0), Vector3(0.8, 1.2, 68), "marble")
		else:
			_block(g, "ParapetL1", Vector3(-16.6, 0.6, 18.5), Vector3(0.8, 1.2, 31), "marble")
			_block(g, "ParapetL2", Vector3(-16.6, 0.6, -18.5), Vector3(0.8, 1.2, 31), "marble")
		_block(g, "Bound%d" % s, Vector3(s * 16.6, 12, 0), Vector3(0.8, 24, 68), "black").visible = false
		for end in [-1, 1]:
			_block(g, "ArchPier", Vector3(s * 10.0, 5.5, end * 31.0), Vector3(14, 11, 2.0), "marble")
			_eyes(g, Vector3(s * 9.0, 5.5, end * 29.95), N if end < 0 else FACE_N, Vector2(10, 8), 18, 0.9, 10 + s + end * 2)
	for end in [-1, 1]:
		_block(g, "ArchTop", Vector3(0, 8.5, end * 31.0), Vector3(6, 5, 2.0), "marble")
	var far := _portal(g, "FarArch", Vector3(0, 0, -30.2), N, Vector2(5.9, 6))
	var near := _portal(g, "NearArch", Vector3(0, 0, 30.2), FACE_N, Vector2(5.9, 6))
	_pair(far, near)
	for p in [far, near]:
		p.recursive = true
		p.render_distance = 80.0
	for p in [Vector3(-4, 0, 8), Vector3(5, 0, -1), Vector3(-5, 0, -10), Vector3(4, 0, -19)]:
		_block(g, "Fallen", p + Vector3(0, 0.6, 0), Vector3(4.5, 1.2, 1.4), "marble").rotation.y = p.z * 0.3
	var f1 := _fight(g, "Choir", ["ranged", "believer", "ranged", "believer", "fast"],
		[Vector3(-6, 0, -12), Vector3(6, 0, -12), Vector3(0, 0, -20)], Vector3(0, 1.5, 12), Vector3(32, 3, 2), [], [], 1)
	_say(g, "SameAvenue", Vector3(0, 1.5, -27), Vector3(16, 3, 1.5), ["The avenue goes on. It is the same avenue."])
	var f2 := _fight(g, "ChoirAgain", ["choirmaster", "ranged", "bound", "fast", "fast", "ranged", "frenzied"],
		[Vector3(0, 0, -8), Vector3(-6, 0, -3), Vector3(6, 0, -3), Vector3(-12, 0, -14), Vector3(12, 0, -14)], Vector3(0, 1.5, 22), Vector3(32, 3, 2), [], [], 2)
	f2.after = f1
	# The shrine at the edge: four steps across, from the outside.
	var h := _group("Shrine")
	var shut := _door(h, "ShrineDoor", Vector3(-13.6, 1.9, 0), Vector3(0.3, 3.8, 3.0))
	f2.reward.append(shut)
	for s in [-1, 1]:
		_block(h, "Side%d" % s, Vector3(-15.6, 2.5, s * 2.1), Vector3(4.0, 5.0, 1.0), "marble")
	_block(h, "Roof", Vector3(-15.6, 4.6, 0), Vector3(4.4, 1.6, 5.6), "marble")
	_block(h, "Back", Vector3(-17.5, 2.5, 0), Vector3(0.4, 5, 4), "marble")
	_gaze(h, "ShrineSign", Vector3(-13.5, 4.4, 0), ["A shrine with room for one. Something very large is breathing in it."], 1.0, 9.0)
	var small := _portal(h, "ShrinePortal", Vector3(-14.2, 0, 0), FACE_E, Vector2(3.0, 3.8))
	# The rotunda inside it.
	var r := _group("Rotunda")
	var c := Vector3(200, 0, 0)
	var radius := 30.0
	_block(r, "Floor", c + Vector3(0, -0.5, 0), Vector3(64, 1, 64), "marble")
	_block(r, "Dome", c + Vector3(0, 24.5, 0), Vector3(64, 1, 64), "marble")
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var width := 2.0 * radius * tan(PI / 16.0) + 0.5
		if i == 4 or i == 12:           # the way in (+X side) and the way on (-X side)
			for s in [-1, 1]:
				var w := (width - 3.0) * 0.5
				var b := _block(r, "Wall%d%d" % [i, s], c + d * radius + Vector3(0, 12, s * (1.5 + w * 0.5)), Vector3(w, 24, 1), "marble")
				b.rotation.y = a
			_block(r, "WallTop%d" % i, c + d * radius + Vector3(0, 13.9, 0), Vector3(3.0, 20.2, 1), "marble").rotation.y = a
		else:
			_block(r, "Wall%d" % i, c + d * radius + Vector3(0, 12, 0), Vector3(width, 24, 1), "marble").rotation.y = a
			_eyes(r, c + d * (radius - 0.55) + Vector3(0, 9, 0), a + PI, Vector2(width - 1, 14), 9, 1.5, i)
		if i % 2 == 1:
			_prop(r, "column", c + d * 24.0, a, {"length": 24.0})
	for p in [Vector3(9, 0, 9), Vector3(-9, 0, 9), Vector3(9, 0, -9), Vector3(-9, 0, -9)]:
		_block(r, "Cover", c + p + Vector3(0, 1.1, 0), Vector3(3.6, 2.2, 1.6), "marble").rotation.y = p.x * p.z * 0.01
	_lamp(r, c + Vector3(0, 17, 0), Color(1.0, 0.94, 0.84), 6.0, 34.0)
	_niche(r, c + Vector3(30.5, 0, 0), FACE_W, Vector2(3.0, 3.8))
	var inside := _portal(r, "RotundaDoor", c + Vector3(30.1, 0, 0), FACE_W, Vector2(3.0, 3.8))
	_pair(small, inside)
	var gate_in := _door(r, "GateIn", c + Vector3(29.2, 1.9, 0), Vector3(0.3, 3.8, 3.4), true)
	var gate_on := _door(r, "GateOn", c + Vector3(-29.8, 1.9, 0), Vector3(0.4, 3.8, 3.2))
	var w := WheelFight.new()
	_own(root, w, "WheelFight")
	w.position = c
	w.lock.append(gate_in)
	w.reward.append(gate_on)
	var t := _area(Area3D.new(), w, "Trigger", Vector3(20, 1.5, 0), Vector3(3, 3, 30))
	t.monitorable = false
	w.trigger = t
	for i in 2:
		_fight(w, "Called%d" % (i + 1), [["ranged", "believer", "ranged"], ["fast", "frenzied", "fast", "ranged"]][i],
			[Vector3(-14, 0, -12), Vector3(-14, 0, 12), Vector3(-18, 0, 0)], Vector3.ZERO, Vector3.ZERO, [], [], 1)
	# Behind it, the two of them, and the light.
	var e := _group("TheWayOn")
	_block(e, "Floor", c + Vector3(-36, -0.25, 0), Vector3(12, 0.5, 5), "marble")
	for s in [-1, 1]:
		_block(e, "Wall%d" % s, c + Vector3(-36, 2.5, s * 2.7), Vector3(12, 5, 0.4), "marble")
	_block(e, "Roof", c + Vector3(-36, 5.2, 0), Vector3(12, 0.4, 5.8), "marble")
	_block(e, "Light", c + Vector3(-42.1, 2.5, 0), Vector3(0.2, 5, 5), "light")
	_lamp(e, c + Vector3(-40, 3, 0), Color(1, 0.95, 0.85), 2.5, 9.0)
	for who in [["Wife", 1.65, 0.75], ["Daughter", 1.1, -0.6]]:
		var ghost := Ghost.new()
		_own(e, ghost, who[0])
		ghost.height = who[1]
		ghost.solid = 0.8
		ghost.position = c + Vector3(-38.8, 0, who[2])
	_gaze(e, "Them", c + Vector3(-38.8, 1.2, 0.1), ["They are not angry. That is the worst of it.", "They kept a place."], 0.9, 8.0)
	_exit(e, c + Vector3(-40.6, 1.6, 0), Vector3(1.5, 3, 4.6), "", ["You look at them for as long as it takes."]).next_scene = "res://scenes/levels/ending.tscn"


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
				_block(g, nm, base + along * (u0 + u1) * 0.5 + Vector3(0, (y0 + y1) * 0.5, 0),
					along * (u1 - u0) + Vector3(0, y1 - y0, 0) + (Vector3(0, 0, t) if ns else Vector3(t, 0, 0)), wall, flesh, blood)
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


func _exit(g: Node, at: Vector3, size: Vector3, from: String, lines: Array) -> LevelExit:
	var x := _area(LevelExit.new(), g, "Exit", at, size) as LevelExit
	x.lines = PackedStringArray(lines)
	if NEXT.has(from):
		x.next_scene = DIR + NEXT[from] + ".tscn"
	return x


func _marker(g: Node, at: Vector3) -> void:
	var m := Marker3D.new()
	m.position = at
	_own(g, m, "Spot")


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


func _save(id: String) -> void:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, DIR + id + ".tscn")
	print("%s: %s" % [id, "saved" if err == OK else "FAILED %d" % err])
	root.free()
