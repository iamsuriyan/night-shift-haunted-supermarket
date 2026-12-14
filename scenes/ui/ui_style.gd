class_name UIStyle
extends RefCounted
## Single source of truth for the game's look: palette, fonts, theme and widget builders.
## Visual language: sodium-green VHS readouts, receipt paper, handwritten notes, no grey boxes.

const INK := Color(0.04, 0.045, 0.04)
const PHOSPHOR := Color(0.62, 0.92, 0.64) # security-monitor green
const PHOSPHOR_DIM := Color(0.62, 0.92, 0.64, 0.45)
const PAPER := Color(0.89, 0.86, 0.77)
const BONE := Color(0.91, 0.9, 0.86)
const BLOOD := Color(0.62, 0.04, 0.04)
const FADED := Color(0.91, 0.9, 0.86, 0.55)
const PENCIL := Color(0.16, 0.15, 0.17)

static var _fonts := {}


static func font(name: String) -> Font:
	if _fonts.has(name):
		return _fonts[name]
	var f: Font
	match name:
		"vhs": f = load("res://assets/fonts/VT323-Regular.ttf")
		"type": f = load("res://assets/fonts/SpecialElite-Regular.ttf")
		"hand": f = load("res://assets/fonts/HomemadeApple-Regular.ttf")
		"scrawl": f = load("res://assets/fonts/ReenieBeanie.ttf")
		"title", "ui":
			var v := FontVariation.new()
			v.base_font = load("res://assets/fonts/Oswald.ttf")
			var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
			v.variation_opentype = {wght: 600 if name == "title" else 400}
			v.spacing_glyph = 4 if name == "title" else 1
			f = v
	_fonts[name] = f
	return f


## Anchor `c` to a preset corner/edge and place it by offsets relative to that anchor.
## (Never use .position on anchored controls: it is relative to the parent's top-left.)
static func pin(c: Control, preset: int, offset: Vector2, size: Vector2) -> Control:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y
	return c


static func label(text: String, font_name := "ui", size := 26, color := BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(font_name))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Phosphor glow for VHS readouts: soft shadow in the same hue.
static func glow(l: Label, color := PHOSPHOR) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(color, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 10)
	return l


static func shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


## Round, translucent icon button: no box, thin bone ring, darkens when pressed.
static func icon_button(icon_path: String, diameter := 112.0) -> Button:
	var b := Button.new()
	b.icon = load(icon_path)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.focus_mode = Control.FOCUS_NONE
	var pad := diameter * 0.24
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(diameter))
		sb.bg_color = Color(0, 0, 0, 0.55 if state == "pressed" else 0.28)
		sb.border_color = Color(BONE, 0.7 if state == "pressed" else 0.28)
		sb.set_border_width_all(2)
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		sb.content_margin_top = pad
		sb.content_margin_bottom = pad
		if state == "focus":
			sb.draw_center = false
			sb.border_color = Color(0, 0, 0, 0)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("icon_normal_color", Color(BONE, 0.85))
	b.add_theme_color_override("icon_pressed_color", PHOSPHOR)
	b.add_theme_color_override("icon_hover_color", BONE)
	return b


## Text-only menu item ("> CLOCK IN"): no box, phosphor on press.
static func menu_button(text: String, size := 38) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("title"))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(BONE, 0.75))
	b.add_theme_color_override("font_hover_color", BONE)
	b.add_theme_color_override("font_pressed_color", PHOSPHOR)
	b.add_theme_color_override("font_disabled_color", Color(BONE, 0.25))
	var empty := StyleBoxEmpty.new()
	empty.content_margin_top = 6
	empty.content_margin_bottom = 6
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	return b


static func paper_rect(seed := 3.0, stain := 1.0, tear := 1.0) -> ColorRect:
	var r := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/paper.gdshader")
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("stain", stain)
	m.set_shader_parameter("tear", tear)
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func screen_fx() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/screen_fx.gdshader")
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func dark_band(alpha := 0.6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, alpha)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	return sb
