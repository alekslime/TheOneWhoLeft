extends RefCounted
# The names scratched on the walls of Hell (hidden_name.gd), one to a level, and which of them the
# player has found. Kept in user://names.cfg, apart from the story's save: starting over keeps them.

const StorySave := preload("res://scripts/story/story_save.gd")
const PATH := "user://names.cfg"
const ALL := {                       # name -> the level it is in
	"MARTA": "cellar", "OLD JONAS": "hooks", "ILSE": "corridor", "THE TWINS": "rooms", "THE NIGHT NURSE": "lights_out", "TOBIAS": "abattoir",
	"MISS ADA": "mansion", "CORPORAL WREN": "breach", "NOBODY'S SON": "blind_spot", "THE LAST TENANT": "other_house", "PIP": "stairway",
}

static var _found: Array = []
static var _read := false


static func found() -> Array:
	if not _read:
		_read = true
		if StorySave.from_tools():             # tests start with none, and leave the player's alone
			return _found
		var cfg := ConfigFile.new()
		if cfg.load(PATH) == OK:
			var was = cfg.get_value("names", "found", [])
			if was is Array:
				_found = was.filter(func(n): return ALL.has(n))
	return _found


static func has(who: String) -> bool:
	return who in found()


static func count() -> int:
	return found().size()


static func add(who: String) -> void:
	if has(who) or not ALL.has(who):
		return
	_found.append(who)
	if StorySave.from_tools():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("names", "found", _found)
	if cfg.save(PATH) != OK:
		push_warning("StoryNames: could not save %s" % PATH)
