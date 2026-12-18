class_name GazePoint
extends Marker3D
# Something to look at. Hold your eyes on it and `lines` are said (the StoryLevel finds these).

signal seen

@export var lines: PackedStringArray = []
@export var size := 0.5              # radius of the thing
@export var reach := 3.5             # how near you must be
@export var hold := 0.9              # seconds
@export var active := true
## Answers at once, even while something else is being said.
@export var urgent := false
## Spoken by the god: red and scrawled.
@export var god := false
