extends RefCounted

# Small helpers for the engraved HUD. Everything is laid out in "sheet" units
# (the 1672x941 mock-up) inside a group that is scaled to the real screen, so
# positions can be copied straight from the art sheet.

const S := 0.82                                   # sheet units -> screen pixels (1.148 would match the 1672px mock-up 1:1)
const BONE := Color(0.93, 0.86, 0.79, 1.0)
const BONE_DIM := Color(0.93, 0.86, 0.79, 0.55)
const INK := Color(0.035, 0.025, 0.025, 0.93)
const BLOOD := Color(0.72, 0.04, 0.04, 1.0)
const BLOOD_DARK := Color(0.38, 0.02, 0.02, 1.0)
const FONT_PATH := "res://assets/font/OldStandard-Bold.ttf"   # clean engraved serif (OFL)
const DIR := "res://ui/hud/occult/"

static var _font: Font = null
static var light := false            # Heaven: hollow white frames instead of inked plates. Set before the HUD builds.


static func tex(file: String) -> Texture2D:
	return load(DIR + file + ".png")


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


# In Heaven the engravings lose their black ink: white lines, with a faint grey where the ink was.
const LIGHT_ART := """
shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float line = smoothstep(0.15, 0.75, dot(t.rgb, vec3(0.3, 0.59, 0.11)));
	COLOR = vec4(mix(vec3(0.3, 0.26, 0.23), tint.rgb, line), t.a * tint.a * mix(0.22, 1.0, line));
}
"""
static var _light_art: ShaderMaterial = null


# The material for engraved HUD art: none in Hell, white line work in Heaven.
static func art_material() -> ShaderMaterial:
	if not light:
		return null
	if _light_art == null:
		_light_art = ShaderMaterial.new()
		_light_art.shader = Shader.new()
		_light_art.shader.code = LIGHT_ART
	return _light_art


static func outline() -> Color:
	return Color(0.27, 0.23, 0.2, 0.8) if light else Color(0, 0, 0, 0.95)


# A zero-size anchor point (ax, ay = 0..1 across the screen) that scales its children.
static func group(parent: Node, ax: float, ay: float) -> Control:
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.anchor_left = ax
	g.anchor_right = ax
	g.anchor_top = ay
	g.anchor_bottom = ay
	g.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.grow_vertical = Control.GROW_DIRECTION_BOTH
	g.scale = Vector2(S, S)
	parent.add_child(g)
	return g


static func art(parent: Node, file: String, pos: Vector2, size: Vector2, flip := false, tint := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture = tex(file)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.flip_h = flip
	t.position = pos
	t.size = size
	t.modulate = tint
	t.material = art_material()
	parent.add_child(t)
	return t


# Dark inked plate with a thin bone edge.
static func plate(parent: Node, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.3, 0.27, 0.25, 0.22) if light else INK
	sb.set_border_width_all(2)
	sb.border_color = Color.WHITE if light else BONE_DIM
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0.2, 0.17, 0.15, 0.25) if light else Color(0, 0, 0, 0.7)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.position = rect.position
	p.size = rect.size
	parent.add_child(p)
	return p


static func label(parent: Node, rect: Rect2, font_size: int, align := HORIZONTAL_ALIGNMENT_CENTER, color := BONE) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = false
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.WHITE if light and color == BONE else color)
	l.add_theme_color_override("font_outline_color", outline())
	l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	return l
