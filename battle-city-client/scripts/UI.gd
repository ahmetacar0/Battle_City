class_name UI
extends RefCounted

# Shared visual language for the whole app.
const BG := Color(0.06, 0.06, 0.09)
const PANEL := Color(0.12, 0.13, 0.18)
const PANEL_HI := Color(0.17, 0.18, 0.24)
const ACCENT := Color(0.96, 0.72, 0.12) # tank yellow
const ACCENT_DK := Color(0.75, 0.55, 0.05)
const TEXT := Color(0.92, 0.93, 0.96)
const TEXT_DIM := Color(0.62, 0.64, 0.72)
const DANGER := Color(0.86, 0.30, 0.30)
const OK := Color(0.35, 0.78, 0.42)

static func _box(color: Color, radius: int = 10, border := 0, border_color := Color.BLACK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	if border > 0:
		sb.border_width_left = border
		sb.border_width_right = border
		sb.border_width_top = border
		sb.border_width_bottom = border
		sb.border_color = border_color
	return sb

static func title(text: String, size := 40) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func label(text: String, size := 18, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, primary := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 54)
	b.add_theme_font_size_override("font_size", 20)
	var base := ACCENT if primary else PANEL_HI
	var hover := ACCENT_DK if primary else PANEL
	var fg := Color(0.09, 0.08, 0.05) if primary else TEXT
	b.add_theme_stylebox_override("normal", _box(base, 12))
	b.add_theme_stylebox_override("hover", _box(hover, 12))
	b.add_theme_stylebox_override("pressed", _box(hover, 12))
	b.add_theme_stylebox_override("focus", _box(base, 12))
	b.add_theme_stylebox_override("disabled", _box(PANEL, 12))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.pressed.connect(func(): Audio.play("click", -4.0))
	return b

static func line_edit(placeholder: String, secret := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 50)
	e.add_theme_font_size_override("font_size", 18)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", TEXT_DIM)
	e.add_theme_stylebox_override("normal", _box(PANEL, 10, 2, PANEL_HI))
	e.add_theme_stylebox_override("focus", _box(PANEL, 10, 2, ACCENT))
	return e

static func panel(color := PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(color, 14))
	return p

static func fill_bg(control: Control, color := BG) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_child(rect)
	control.move_child(rect, 0)
	return rect

# Small transient toast at the bottom of the given canvas layer / control.
static func toast(host: Node, message: String, color := TEXT) -> void:
	var l := Label.new()
	l.text = message
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.82), 12))
	box.add_child(l)
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-140, -140)
	box.custom_minimum_size = Vector2(280, 0)
	host.add_child(box)
	var tw := box.create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(box.queue_free)

# Duration (ms) of the haptic pulse when the local player fires a shot.
# Kept short so rapid fire feels like distinct taps instead of one long buzz.
const FIRE_VIBRATE_MS := 150

# Handheld vibration (Android / iOS). No-op on desktop platforms.
static func vibrate(ms := FIRE_VIBRATE_MS) -> void:
	var os_name := OS.get_name()
	if os_name == "Android" or os_name == "iOS":
		Input.vibrate_handheld(ms)
