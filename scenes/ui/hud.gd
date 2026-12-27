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
var dash_shards: Control = null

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

	for rect in [heal_vignette, fire_vignette, crit_flash_rect, desat_overlay, rage_vignette]:
		_tint(rect, rect.color)

	_build_dash_icons(parent)
	_build_reactive_hud(parent)
	_connect_ammo.call_deferred()     # the player may enter the tree after the HUD

	# Nothing on the HUD is clickable; without this its full-screen tints block the pause menu.
	for control in [parent] + parent.find_children("*", "Control", true, false):
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE

# The butterfly wing (health) and the eye (rage) replace the old bars.
func _build_reactive_hud(parent: Control) -> void:
	health_bar.visible = false
	health_label.visible = false
	rage_bar_root.visible = false
	for path in ["res://ui/hud/wing_health.gd", "res://ui/hud/rage_eye.gd", "res://ui/hud/blink_eye.gd"]:
		var widget: Control = load(path).new()
		parent.add_child(widget)
		parent.move_child(widget, death_screen.get_index())   # stays under the death screen

func _build_dash_icons(parent: Control) -> void:
	dash_shards = load("res://ui/hud/dash_shards.gd").new()
	parent.add_child(dash_shards)
	parent.move_child(dash_shards, death_screen.get_index())

func _process(delta: float) -> void:
	# Low health desaturation
	var player_node = get_tree().get_first_node_in_group("player")
	if player_node and desat_overlay:
		var hp_ratio = player_node.current_health / player_node.max_health
		var desat_alpha = clamp(1.0 - (hp_ratio / 0.35), 0.0, 0.55)
		_tint(desat_overlay, Color(0.05, 0.0, 0.0, desat_alpha * (1.0 - hp_ratio)))

	vignette_alpha = lerp(vignette_alpha, 0.0, minf(delta * 4.0, 1.0))
	_tint(damage_vignette, Color(0.6, 0, 0, vignette_alpha))

	if heal_vignette:
		heal_alpha = lerp(heal_alpha, 0.0, minf(delta * 4.0, 1.0))
		_tint(heal_vignette, Color(0.0, 0.6, 0.2, heal_alpha))

	if fire_vignette:
		fire_alpha = lerp(fire_alpha, 0.0, minf(delta * 2.0, 1.0))
		_tint(fire_vignette, Color(1.0, 0.75, 0.0, fire_alpha))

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
	if dash_shards:
		dash_shards.set_charges(charges, recharge_timers, recharge_time)

func flash_damage() -> void:
	vignette_alpha = 0.7

func flash_heal() -> void:
	heal_alpha = 0.45

func flash_fire_regen() -> void:
	fire_alpha = 0.85

func flash_crit() -> void:
	if not crit_flash_rect:
		return
	_tint(crit_flash_rect, Color(1.0, 1.0, 1.0, 0.18))
	var tween = create_tween()
	tween.tween_method(
		func(v): _tint(crit_flash_rect, Color(1.0, 1.0, 1.0, v)),
		0.18, 0.0, 0.12
	)

func pulse_health_bar(amount: float) -> void:
	health_bar.modulate = Color(1.0, lerp(1.0, 0.85, amount), lerp(1.0, 0.0, amount))

func update_health(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current

func _connect_ammo() -> void:
	var player_node = get_tree().get_first_node_in_group("player")
	var wm = player_node.get("weapon_manager") if player_node else null
	if wm == null:
		return
	wm.weapon_switched.connect(func(w, _i): update_ammo(w.current_ammo, w.magazine_size, false))
	for w in wm.weapons:
		w.on_fire.connect($HUDRoot/Crosshair.trigger_shoot)
		w.ammo_changed.connect(func(current, maximum):
			if w == wm.current_weapon:
				update_ammo(current, maximum, false))
	if wm.current_weapon:
		update_ammo(wm.current_weapon.current_ammo, wm.current_weapon.magazine_size, false)

func update_ammo(current: int, maximum: int, infinite: bool) -> void:
	if infinite:
		ammo_label.text = "∞"
	else:
		ammo_label.text = str(current) + " / " + str(maximum)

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

# Full-screen tints: a transparent one still costs a full-screen blend on the GPU every
# frame, so each is hidden while it would show nothing.
func _tint(rect: ColorRect, c: Color) -> void:
	rect.color = c
	rect.visible = c.a > 0.001


func set_rage_vignette(alpha: float) -> void:
	_tint(rage_vignette, Color(0.8, 0, 0, alpha))
