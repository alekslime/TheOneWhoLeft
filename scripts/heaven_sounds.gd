extends RefCounted
# The wheel's voice: real recordings (see assets/sounds/CREDITS.txt), loaded the first time
# they are needed.
#   groan   an elephant's growl        charge  a singing bowl swelling
#   beam    a tesla coil               shatter breaking glass
#   heart   a heartbeat

const DIR := "res://assets/sounds/heaven/"

static var _made: Dictionary = {}


static func get_sound(kind: String) -> AudioStream:
	if not _made.has(kind):
		var path := DIR + kind + ".ogg"
		_made[kind] = load(path) if ResourceLoader.exists(path) else null
	return _made[kind]
