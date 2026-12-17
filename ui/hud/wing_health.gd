extends Control

# The one-winged butterfly. It reads the player's health every frame and reacts:
# flaps when you move, tears when you're hit, knits back when you heal, trembles when dying.

const SCALE := 0.82                      # overall size
const ART_POS := Vector2(14, -490)      # from the bottom-left corner of the screen
const HINGE := Vector2(360, 280)         # the point (in art pixels) the wing flaps around
const CELL := 46                         # size of a torn-off piece
# Each damage stage gets its own tone on top of the art (index 0 = stage 1, almost gone),
# so a stage change is readable even where two frames look alike.
const STAGE_TONE := [
	Color(1.0, 0.5, 0.45), Color(1.0, 0.66, 0.6), Color(1.0, 0.8, 0.76),
	Color(1.0, 0.92, 0.89), Color(1.0, 1.0, 1.0),
]
const GHOST := Color(0.55, 0.03, 0.03, 0.55)   # the part of the wing you've lost, drawn as a dark red ghost

var player: Node
var frames: Array = []                   # index 0 = stage 1 (almost gone)
var pieces := {}                         # stage -> cells that stage loses on the way down

var stage := 5
var tone := Color.WHITE
var drop := 0.0                          # 1 right after a stage is lost, fades out
var hp := -1.0
var t := 0.0
var shake := 0.0
var hurt := 0.0
var heal_glow := 0.0
var flap := 0.0
var sway := Vector2.ZERO
var beat := 0.0
var shards: Array = []
var last_yaw := 0.0
var was_on_floor := true


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	material = load("res://ui/hud/occult_ui.gd").art_material()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	for i in range(1, 6):
		frames.append(load("res://ui/hud/wing_%d.png" % i))
	for i in range(2, 6):
		var tex: Texture2D = load("res://ui/hud/wing_lost_%d.png" % i)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var list: Array = []
		for y in range(0, img.get_height(), CELL):
			for x in range(0, img.get_width(), CELL):
				var r := Rect2i(x, y, CELL, CELL).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
				if not img.get_region(r).is_invisible():
					list.append({"tex": tex, "rect": Rect2(r)})
		pieces[i] = list


func _stage_for(ratio: float) -> int:
	return clampi(ceili(ratio * 5.0), 1, 5)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	t += delta
	var now: float = clampf(player.current_health / player.max_health, 0.0, 1.0)
	if hp < 0.0:
		hp = now
		stage = _stage_for(now)
	if now < hp - 0.001:
		_on_hurt(hp - now, _stage_for(now))
	elif now > hp + 0.001:
		_on_heal(_stage_for(now))
	hp = now

	# Movement: looking around drags the wing, jumping and dashing make it flap.
	var yaw: float = player.global_rotation.y
	var turn := wrapf(yaw - last_yaw, -PI, PI)
	last_yaw = yaw
	var vel: Vector3 = player.get("velocity")
	var speed := Vector2(vel.x, vel.z).length()
	var on_floor: bool = player.is_on_floor()
	if on_floor != was_on_floor or speed > 18.0:
		flap = 1.0
	was_on_floor = on_floor
	var target := Vector2(clampf(turn * 700.0, -30.0, 30.0), clampf(vel.y * 3.0, -28.0, 28.0))
	if speed > 1.0 and on_floor:
		target.y += sin(t * 11.0) * 6.0      # bob with your steps
	sway = sway.lerp(target, minf(delta * 8.0, 1.0))

	beat += delta * lerpf(9.0, 2.0, hp)      # heartbeat speeds up as you weaken
	shake = move_toward(shake, 0.0, delta * 45.0)
	hurt = move_toward(hurt, 0.0, delta * 3.0)
	drop = move_toward(drop, 0.0, delta * 1.6)
	tone = tone.lerp(STAGE_TONE[stage - 1], minf(delta * 6.0, 1.0))
	heal_glow = move_toward(heal_glow, 0.0, delta * 1.5)
	flap = move_toward(flap, 0.0, delta * 2.5)

	for s in shards:
		s.age += delta
		if s.falling:
			s.vel.y += 900.0 * delta
			s.off += s.vel * delta
			s.rot += s.spin * delta
		else:
			s.off = s.off.lerp(Vector2.ZERO, minf(delta * 9.0, 1.0))
			s.rot = lerpf(s.rot, 0.0, minf(delta * 9.0, 1.0))
	shards = shards.filter(func(s): return s.age < (1.1 if s.falling else 0.45))
	queue_redraw()


func _on_hurt(amount: float, new_stage: int) -> void:
	shake = clampf(8.0 + amount * 80.0, 8.0, 30.0)
	hurt = 1.0
	flap = 1.0
	shards = shards.filter(func(s): return s.falling)
	for st in range(stage, new_stage, -1):
		for p in pieces.get(st, []):
			_add_shard(p, true)
	# Small hits that don't reach the next stage still knock a few flakes off.
	if new_stage == stage:
		var list: Array = pieces.get(stage, [])
		for i in mini(3, list.size()):
			_add_shard(list.pick_random(), true)
	if new_stage < stage:
		drop = 1.0                         # a whole stage gone: bigger shake and a swell
		shake = maxf(shake, 24.0)
	stage = mini(stage, new_stage)


func _on_heal(new_stage: int) -> void:
	heal_glow = 1.0
	flap = 1.0
	for st in range(stage + 1, new_stage + 1):
		for p in pieces.get(st, []):
			_add_shard(p, false)
	stage = maxi(stage, new_stage)


func _add_shard(p: Dictionary, falling: bool) -> void:
	var dir := Vector2(randf_range(0.2, 1.0), randf_range(-0.8, 0.4))
	shards.append({
		"tex": p.tex, "rect": p.rect, "falling": falling, "age": 0.0,
		"vel": dir * randf_range(120.0, 340.0),
		"off": Vector2.ZERO if falling else dir * randf_range(90.0, 220.0),
		"rot": 0.0 if falling else randf_range(-1.5, 1.5),
		"spin": randf_range(-7.0, 7.0),
	})


func _draw() -> void:
	if hp < 0.0:
		return
	var low := clampf((0.4 - hp) / 0.4, 0.0, 1.0)
	var pulse := pow(maxf(sin(beat), 0.0), 8.0)
	var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (shake + low * 3.0)
	# A slow breath, plus a harder fold when something happens.
	var fold := 1.0 - (0.5 + 0.5 * sin(t * 2.2)) * 0.035 - absf(sin(flap * PI * 3.0)) * flap * 0.22
	var size_now := SCALE * (1.0 + pulse * 0.025 * (0.4 + low) + drop * 0.1)
	var origin := ART_POS + HINGE * SCALE + sway + jitter
	var base := Transform2D(sin(t * 1.3) * 0.012 + sway.x * 0.0015, origin)
	base = base * Transform2D(0.0, Vector2(size_now * fold, size_now), 0.0, Vector2.ZERO)

	var tint := tone.lerp(Color(1.0, 0.35, 0.3), low * (0.35 + 0.65 * pulse))
	tint = tint.lerp(Color(1.0, 0.08, 0.05), hurt)
	tint = tint.lerp(Color(0.75, 1.0, 0.6), heal_glow)

	draw_set_transform_matrix(base)
	var shown := stage
	if shards.any(func(s): return not s.falling):
		shown = 1 if stage <= 1 else stage - 1   # regrowing: pieces are still flying in
	if hp > 0.0:
		if shown < 5:
			var g := GHOST
			g.a *= 0.75 + 0.25 * pulse
			draw_texture(frames[4], -HINGE, g)      # silhouette of the whole wing under what's left
		draw_texture(frames[shown - 1], -HINGE, tint)

	for s in shards:
		var half: Vector2 = s.rect.size * 0.5
		var centre: Vector2 = s.rect.position + half - HINGE
		draw_set_transform_matrix(base * Transform2D(s.rot, centre + s.off / SCALE))
		var c := tint
		c.a = 1.0 - clampf((s.age - 0.6) / 0.5, 0.0, 1.0)
		draw_texture_rect_region(s.tex, Rect2(-half, s.rect.size), s.rect, c)


# Debug builds only: [ takes a stage off the wing, ] puts one back, so all five stages can be checked in a minute.
func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or player == null or not is_instance_valid(player):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_BRACKETLEFT:
			player.current_health = maxf(player.current_health - player.max_health * 0.2, 1.0)
		elif event.keycode == KEY_BRACKETRIGHT:
			player.current_health = minf(player.current_health + player.max_health * 0.2, player.max_health)
