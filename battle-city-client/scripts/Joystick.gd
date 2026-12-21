@tool
class_name Joystick
extends Control

# Virtual on-screen joystick. Reports a normalized Vector2 in `output`.
# Touch/drag anywhere inside the control's rect to steer.
# Fully skinnable from the Inspector (Joystick.tscn): drop in your own base /
# knob textures, or tweak the procedural colors/sizes.

@export_group("Skin")
## Base ring texture. If empty, a procedural ring is drawn.
@export var base_texture: Texture2D: set = _set_base_texture
## Knob texture. If empty, a procedural knob circle is drawn.
@export var knob_texture: Texture2D: set = _set_knob_texture
## Base texture size relative to the control diameter.
@export_range(0.2, 2.0, 0.05) var base_scale := 1.0: set = _set_base_scale
## Knob size relative to the ring radius.
@export_range(0.15, 1.0, 0.05) var knob_size_ratio := 0.45: set = _set_knob_ratio
@export var base_modulate := Color(1, 1, 1, 1): set = _set_base_modulate
@export var knob_modulate := Color(1, 1, 1, 1): set = _set_knob_modulate

@export_group("Procedural colors")
@export var ring_fill_color := Color(1, 1, 1, 0.06): set = _set_ring_fill
@export var ring_color := Color(1, 1, 1, 0.18): set = _set_ring_color
@export var knob_color := Color(0.97, 0.74, 0.16, 0.85): set = _set_knob_color

@export_group("Behavior")
@export_range(0.0, 0.9, 0.05) var dead_zone := 0.2

var output := Vector2.ZERO

var _radius := 70.0
var _knob := Vector2.ZERO
var _active := false
var _touch_index := -1
var _base_center := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(190, 190)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var c := size / 2.0 if not _active else _base_center
	_radius = min(size.x, size.y) / 2.0 - 12.0

	# base ring
	if base_texture:
		var d := _radius * 2.0 * base_scale
		draw_texture_rect(base_texture, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false, base_modulate)
	else:
		draw_circle(c, _radius, ring_fill_color)
		draw_arc(c, _radius, 0, TAU, 48, ring_color, 3.0, true)

	# knob
	var knob_pos := c + _knob
	if knob_texture:
		var kd := _radius * 2.0 * knob_size_ratio
		draw_texture_rect(knob_texture, Rect2(knob_pos - Vector2(kd, kd) / 2.0, Vector2(kd, kd)), false, knob_modulate)
	else:
		draw_circle(knob_pos, _radius * knob_size_ratio, knob_color)

func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_start(event.position, event.index)
		elif event.index == _touch_index:
			_end()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_move(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_start(event.position, -2)
			elif _touch_index == -2:
				_end()
	elif event is InputEventMouseMotion and _touch_index == -2:
		_move(event.position)

func _start(pos: Vector2, index: int) -> void:
	_active = true
	_touch_index = index
	_base_center = pos
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	queue_redraw()

func _move(pos: Vector2) -> void:
	if not _active:
		return
	var delta := pos - _base_center
	if delta.length() > _radius:
		delta = delta.normalized() * _radius
	_knob = delta
	var v := delta / _radius
	output = v if v.length() >= dead_zone else Vector2.ZERO
	queue_redraw()

func _end() -> void:
	_active = false
	_touch_index = -1
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	queue_redraw()

# Returns a 4-way direction index (0 up,1 right,2 down,3 left) or -1 when idle.
func direction_index() -> int:
	if output.length() < dead_zone:
		return -1
	if abs(output.x) > abs(output.y):
		return 1 if output.x > 0 else 3
	return 2 if output.y > 0 else 0

func is_moving() -> bool:
	return output.length() >= dead_zone

# --- Inspector setters keep the editor preview in sync ---
func _set_base_texture(v): base_texture = v; queue_redraw()
func _set_knob_texture(v): knob_texture = v; queue_redraw()
func _set_base_scale(v): base_scale = v; queue_redraw()
func _set_knob_ratio(v): knob_size_ratio = v; queue_redraw()
func _set_base_modulate(v): base_modulate = v; queue_redraw()
func _set_knob_modulate(v): knob_modulate = v; queue_redraw()
func _set_ring_fill(v): ring_fill_color = v; queue_redraw()
func _set_ring_color(v): ring_color = v; queue_redraw()
func _set_knob_color(v): knob_color = v; queue_redraw()
