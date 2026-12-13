extends CanvasLayer

@onready var health_bar: ProgressBar = $HUDRoot/HealthBar
@onready var health_label: Label = $HUDRoot/HealthLabel
@onready var ammo_label: Label = $HUDRoot/AmmoLabel
@onready var damage_vignette: ColorRect = $HUDRoot/DamageVignette
@onready var death_screen: ColorRect = $HUDRoot/DeathScreen
@onready var rage_bar_root: Control = $HUDRoot/RageBarRoot
@onready var rage_fill: TextureRect = $HUDRoot/RageBarRoot/RageFill
@onready var rage_frame: TextureRect = $HUDRoot/RageBarRoot/RageFrame
@onready var rage_label: Label = $HUDRoot/RageBarRoot/RageLabel
@onready var rage_vignette: ColorRect = $HUDRoot/RageVignette

var vignette_alpha := 0.0
var heal_alpha := 0.0
var fire_alpha := 0.0
var desat_overlay: ColorRect = null

var heal_vignette: ColorRect = null
var fire_vignette: ColorRect = null
var crit_flash_rect: ColorRect = null

# --- DASH CHARGE ICONS ---
const DASH_ICON_SIZE = 14
const DASH_ICON_GAP = 6
const DASH_ICON_MARGIN = 16
const UI := preload("res://ui/hud/occult_ui.gd")
var ammo_number: Label = null
var dash_icons: Array = []
var dash_fill_bars: Array = []

# --- RAGE BAR EFFECTS ---
var rage_pulse_time := 0.0
var rage_full_timer := 0.0
var rage_is_full := false

func _ready() -> void:
	var parent = damage_vignette.get_parent()

	heal_vignette = ColorRect.new()
	heal_vignette.color = Color(0.0, 0.6, 0.2, 0.0)
	heal_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heal_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(heal_vignette)

	fire_vignette = ColorRect.new()
	fire_vignette.color = Color(1.0, 0.75, 0.0, 0.0)
	fire_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(fire_vignette)

	crit_flash_rect = ColorRect.new()
	crit_flash_rect.name = "CritFlash"
	crit_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	crit_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crit_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(crit_flash_rect)

	desat_overlay = ColorRect.new()
	desat_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desat_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desat_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	parent.add_child(desat_overlay)

	_build_dash_icons(parent)
	_build_reactive_hud(parent)
	_build_occult_frame(parent)

# The butterfly wing (health) and the eye (rage) replace the old bars.
func _build_reactive_hud(parent: Control) -> void:
	health_bar.visible = false
	health_label.visible = false
	rage_bar_root.visible = false
	for path in ["res://ui/hud/wing_health.gd", "res://ui/hud/rage_eye.gd"]:
		var widget: Control = load(path).new()
		parent.add_child(widget)
		parent.move_child(widget, death_screen.get_index())   # stays under the death screen

# Engraved divider at the bottom centre. Its three baked-in squares are the dash charges:
# a charged dash shows the bright square, a spent one is covered and refills from the bottom.
func _build_dash_icons(parent: Control) -> void:
	var bottom := UI.group(parent, 0.5, 1.0)
	UI.art(bottom, "plate_divider", Vector2(-335, -131), Vector2(665, 125))
	for i in range(3):
		var cover := ColorRect.new()
		cover.color = Color(0.04, 0.03, 0.03, 0.96)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.position = Vector2(-335 + 290 + i * 34, -131 + 53)
		cover.size = Vector2(23, 22)
		cover.visible = false
		bottom.add_child(cover)
		var fill := ColorRect.new()
		fill.color = Color(0.6, 0.55, 0.5, 0.75)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.size = Vector2(23, 0)
		cover.add_child(fill)
		dash_icons.append(cover)
		dash_fill_bars.append(fill)

# Ammo block (bottom right) and the blood along the screen edges.
func _build_occult_frame(parent: Control) -> void:
	# Blood along the right edge only, so it never covers the left side of the action.
	var edge_w := 54.0
	var right := UI.art(parent, "blood_border_right", Vector2.ZERO, Vector2(edge_w, 0), false, Color(1, 1, 1, 0.8))
	right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -edge_w
	right.offset_right = 0.0
	parent.move_child(right, 0)

	# On top of that band: an irregular blood mass with veins creeping farther inward (art from tools/gen_blood_creep.py).
	var creep_w := 300.0
	var creep := UI.art(parent, "blood_creep_right", Vector2.ZERO, Vector2(creep_w, 0), false, Color(1, 1, 1, 0.9))
	creep.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	creep.offset_left = -creep_w
	creep.offset_right = 0.0
	parent.move_child(creep, 0)       # under the band, still under everything else

	ammo_label.visible = false
	var br := UI.group(parent, 1.0, 1.0)
	UI.plate(br, Rect2(-290, -175, 205, 120))
	UI.art(br, "thorn_star_small", Vector2(-310, -196), Vector2(40, 46))
	UI.art(br, "bullet_icon", Vector2(-278, -150), Vector2(52, 65))
	UI.label(br, Rect2(-220, -172, 130, 36), 28).text = "AMMO"
	ammo_number = UI.label(br, Rect2(-225, -138, 135, 80), 72)
	ammo_number.text = "∞"

func _process(delta: float) -> void:
	# Low health desaturation
	var player_node = get_tree().get_first_node_in_group("player")
	if player_node and desat_overlay:
		var hp_ratio = player_node.current_health / player_node.max_health
		var desat_alpha = clamp(1.0 - (hp_ratio / 0.35), 0.0, 0.55)
		desat_overlay.color = Color(0.05, 0.0, 0.0, desat_alpha * (1.0 - hp_ratio))

	vignette_alpha = lerp(vignette_alpha, 0.0, delta * 4.0)
	damage_vignette.color = Color(0.6, 0, 0, vignette_alpha)

	if heal_vignette:
		heal_alpha = lerp(heal_alpha, 0.0, delta * 4.0)
		heal_vignette.color = Color(0.0, 0.6, 0.2, heal_alpha)

	if fire_vignette:
		fire_alpha = lerp(fire_alpha, 0.0, delta * 2.0)
		fire_vignette.color = Color(1.0, 0.75, 0.0, fire_alpha)

	# Rage pulse + flicker when full
	if rage_is_full:
		rage_full_timer += delta
		rage_pulse_time += delta
		var pulse = (sin(rage_pulse_time * 8.0) + 1.0) / 2.0
		var pulse_strength = lerp(0.7, 1.0, pulse)
		var flicker = 1.0
		if rage_full_timer > 2.0:
			flicker = randf_range(0.55, 1.0)
		rage_fill.modulate.a = pulse_strength * flicker
		var shake_amount = 0.8 if rage_full_timer < 2.0 else 1.5
		rage_bar_root.position.x = rage_bar_root.position.x + randf_range(-shake_amount, shake_amount)
		rage_bar_root.position.y = rage_bar_root.position.y + randf_range(-shake_amount, shake_amount)
	else:
		rage_bar_root.position = Vector2(rage_bar_root.position.x, rage_bar_root.position.y).lerp(
			Vector2(31, 575), 0.25)

func update_dash_charges(charges: int, recharge_timers: Array, recharge_time: float) -> void:
	for i in range(3):
		if i >= dash_fill_bars.size():
			break
		var cover: ColorRect = dash_icons[i]
		var fill: ColorRect = dash_fill_bars[i]
		if i < charges:
			cover.visible = false
		else:
			cover.visible = true
			var t = 1.0 - clamp(recharge_timers[i] / recharge_time, 0.0, 1.0)
			var h = cover.size.y * t
			fill.size = Vector2(cover.size.x, h)
			fill.position = Vector2(0, cover.size.y - h)

func flash_damage() -> void:
	vignette_alpha = 0.7

func flash_heal() -> void:
	heal_alpha = 0.45

func flash_fire_regen() -> void:
	fire_alpha = 0.85

func flash_crit() -> void:
	if not crit_flash_rect:
		return
	crit_flash_rect.color = Color(1.0, 1.0, 1.0, 0.18)
	var tween = create_tween()
	tween.tween_method(
		func(v): crit_flash_rect.color = Color(1.0, 1.0, 1.0, v),
		0.18, 0.0, 0.12
	)

func pulse_health_bar(amount: float) -> void:
	health_bar.modulate = Color(1.0, lerp(1.0, 0.85, amount), lerp(1.0, 0.0, amount))

func update_health(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current

func update_ammo(current: int, maximum: int, infinite: bool) -> void:
	if infinite:
		ammo_label.text = "∞"
	else:
		ammo_label.text = str(current) + " / " + str(maximum)
	if ammo_number:
		ammo_number.text = "∞" if infinite else "%02d" % current

func show_death_screen() -> void:
	death_screen.visible = false
	var overlay = get_tree().get_first_node_in_group("death_overlay")
	if overlay:
		overlay.show_death()

func update_rage(value: float) -> void:
	var t = clamp(value / 100.0, 0.0, 1.0)
	rage_fill.size.x = 400.0 * t
	var fill_color = Color(0.55, 0.05, 0.05).lerp(Color(0.94, 0.75, 0.03), t)
	rage_fill.modulate = fill_color
	if value >= 100.0:
		if not rage_is_full:
			rage_is_full = true
			rage_full_timer = 0.0
	else:
		rage_is_full = false
		rage_full_timer = 0.0
	if value >= 100.0:
		rage_label.text = "RAGE - PRESS G"
		rage_label.add_theme_color_override("font_color", Color(0.94, 0.75, 0.03))
	else:
		rage_label.text = "RAGE"
		rage_label.add_theme_color_override("font_color", Color(1, 1, 1))

func set_rage_vignette(alpha: float) -> void:
	rage_vignette.color = Color(0.8, 0, 0, alpha)
