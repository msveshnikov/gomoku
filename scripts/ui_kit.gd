class_name UiKit
extends RefCounted
## One theme for every screen: dark lacquer panels with a thin gold rim, ivory text, gold primary
## buttons, Playfair Display headings and Rubik body text (both cover Cyrillic).

const INK := Color(0.075, 0.055, 0.045, 0.86)
const GOLD := Color(0.88, 0.71, 0.42)
const GOLD_HI := Color(1.0, 0.86, 0.58)
const IVORY := Color(0.97, 0.94, 0.87)
const MUTED := Color(0.78, 0.72, 0.62)
const RED := Color(0.82, 0.24, 0.18)
const GREEN := Color(0.45, 0.85, 0.6)

static var _theme: Theme
static var head_font: Font
static var body_font: Font
static var bold_font: Font


static func theme() -> Theme:
	if _theme:
		return _theme
	var pf: FontFile = load("res://assets/fonts/PlayfairDisplay.ttf")
	var hv := FontVariation.new()
	hv.base_font = pf
	hv.variation_opentype = {"wght": 700}
	head_font = hv
	var rubik: FontFile = load("res://assets/fonts/Rubik.ttf")
	var fv := FontVariation.new()
	fv.base_font = rubik
	fv.variation_opentype = {"wght": 420}
	body_font = fv
	var bv := FontVariation.new()
	bv.base_font = rubik
	bv.variation_opentype = {"wght": 600}
	bold_font = bv
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 22
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", button_box(state, false))
	t.set_font("font", "Button", bold_font)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", IVORY)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", GOLD_HI)
	t.set_color("font_focus_color", "Button", IVORY)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.45))
	t.set_color("font_color", "Label", IVORY)
	t.set_color("font_outline_color", "Label", Color(0.03, 0.02, 0.01, 0.85))
	t.set_constant("outline_size", "Label", 5)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.03, 0.02, 0.015, 0.9)
	le.border_color = GOLD
	le.set_border_width_all(1)
	le.set_corner_radius_all(10)
	le.content_margin_left = 14
	le.content_margin_right = 14
	le.content_margin_top = 8
	le.content_margin_bottom = 8
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le)
	t.set_font_size("font_size", "LineEdit", 24)
	t.set_color("font_color", "LineEdit", IVORY)
	var grab := StyleBoxFlat.new()
	grab.bg_color = GOLD
	grab.set_corner_radius_all(8)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.25, 0.2, 0.15)
	sl.set_corner_radius_all(6)
	sl.content_margin_top = 5
	sl.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var gi := _circle_tex(28, GOLD_HI)
	t.set_icon("grabber", "HSlider", gi)
	t.set_icon("grabber_highlight", "HSlider", gi)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.5, 0.4, 0.3, 0.6)
	sc.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", sc)
	t.set_stylebox("grabber_highlight", "VScrollBar", sc)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	_theme = t
	return t


static func _circle_tex(size: int, col: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func panel_box(alpha := 0.86, radius := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(INK.r, INK.g, INK.b, alpha)
	s.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 16
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 20
	s.content_margin_bottom = 20
	return s


static func button_box(state: String, primary: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var base := GOLD if primary else Color(0.16, 0.12, 0.09, 0.92)
	var border := GOLD_HI if primary else Color(GOLD.r, GOLD.g, GOLD.b, 0.6)
	match state:
		"hover":
			base = base.lightened(0.12)
			border = GOLD_HI
		"pressed":
			base = base.darkened(0.18)
		"disabled":
			base = Color(0.18, 0.16, 0.14, 0.7)
			border = Color(0.35, 0.3, 0.25, 0.6)
		"focus":
			s.draw_center = false
			s.border_color = Color(1, 0.9, 0.7, 0.5)
			s.set_border_width_all(1)
			s.set_corner_radius_all(12)
			return s
	s.bg_color = base
	s.border_color = border
	s.set_border_width_all(1)
	s.border_width_bottom = 3
	s.set_corner_radius_all(12)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 10
	s.content_margin_bottom = 11
	return s


static func button(text: String, cb: Callable, primary := false, min_w := 260) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 54)
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		for state in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(state, button_box(state, true))
		b.add_theme_color_override("font_color", Color(0.12, 0.07, 0.03))
		b.add_theme_color_override("font_hover_color", Color(0.08, 0.04, 0.02))
		b.add_theme_color_override("font_pressed_color", Color(0.08, 0.04, 0.02))
	b.pressed.connect(func():
		Sfx.play("click", 0.7)
		cb.call())
	b.mouse_entered.connect(func(): Sfx.play("hover", 0.25))
	return b


static func icon_button(text: String, cb: Callable, size := 64) -> Button:
	var b := button(text, cb, false, size)
	b.custom_minimum_size = Vector2(size, size)
	b.add_theme_font_size_override("font_size", 26)
	for state in ["normal", "hover", "pressed"]:
		var sb := button_box(state, false)
		sb.set_corner_radius_all(size / 2)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		b.add_theme_stylebox_override(state, sb)
	return b


static func label(text: String, size := 22, color := IVORY, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func heading(text: String, size := 40, color := GOLD_HI) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", head_font if head_font else theme().default_font)
	l.add_theme_constant_override("outline_size", 8)
	return l


static func wrap_label(text: String, size := 20, color := MUTED) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l


static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	return p


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


## A row of mutually exclusive options; cb(value) on change.
static func segmented(options: Array, current: Variant, cb: Callable, min_w := 120) -> HBoxContainer:
	var row := hbox(6)
	var buttons: Array[Button] = []
	for opt in options:
		var value: Variant = opt[0]
		var b := Button.new()
		b.text = opt[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(min_w, 48)
		b.add_theme_font_size_override("font_size", 19)
		for state in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(state, button_box(state, false))
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, button_box("normal", true))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.06, 0.03))
		b.add_theme_color_override("font_hover_pressed_color", Color(0.1, 0.06, 0.03))
		b.button_pressed = value == current
		buttons.append(b)
		row.add_child(b)
		b.pressed.connect(func():
			Sfx.play("toggle", 0.6)
			for o in buttons:
				o.set_pressed_no_signal(o == b)
			cb.call(value))
	return row


static func slider(value: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(240, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(cb)
	return s


static func row(title: String, control: Control, title_w := 230) -> HBoxContainer:
	var r := hbox(16)
	var l := label(title, 21, MUTED)
	l.custom_minimum_size = Vector2(title_w, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	r.add_child(control)
	return r


## A small round swatch of a piece colour (for cards).
static func swatch(col: Color, ring := Color(0, 0, 0, 0.5), size := 26) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(size, size)
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(size / 2)
	s.border_color = ring
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 3
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
