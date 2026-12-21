extends Node

# Global top-right PING readout, drawn on its own CanvasLayer so it shows on
# every scene. It only appears while the realtime connection is live (which
# happens after login, from the Main Menu onward), so it stays hidden on the
# Boot / Login / Register screens.

var _label: Label

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -132.0
	_label.offset_top = 6.0
	_label.offset_right = -14.0
	_label.offset_bottom = 32.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	layer.add_child(_label)

func _process(_dt: float) -> void:
	if not Net.is_game_connected():
		if _label.visible:
			_label.visible = false
		return
	_label.visible = true
	var p := Net.ping_ms
	if p < 0:
		_label.text = "PING --"
		_label.add_theme_color_override("font_color", UI.TEXT_DIM)
	else:
		_label.text = "PING %d ms" % p
		var col: Color = UI.OK
		if p >= 160:
			col = UI.DANGER
		elif p >= 80:
			col = UI.ACCENT
		_label.add_theme_color_override("font_color", col)
