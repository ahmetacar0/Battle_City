class_name TankVisual
extends Node2D

var body: Node2D
var name_label: Label
var hp_pips: Array[ColorRect] = []
var target_pos: Vector2
var target_angle: float = 0.0
var is_me := false
var max_hp := 3
var show_hp := true

const CONFIG_PATH := "res://player_config.tres"
static var _cfg: PlayerConfig

static func config() -> PlayerConfig:
	if _cfg == null:
		if ResourceLoader.exists(CONFIG_PATH):
			_cfg = load(CONFIG_PATH)
		else:
			_cfg = PlayerConfig.new()
	return _cfg

func setup(color_name: String, display_name: String, mine: bool, hp_visible: bool = true) -> void:
	is_me = mine
	show_hp = hp_visible
	var cfg := config()
	max_hp = cfg.max_hp
	var col: Color = GameConstants.COLORS.get(color_name, Color.WHITE)

	var tex: Texture2D = cfg.custom_texture
	if tex == null:
		var tex_path := "res://assets/tank_%s.svg" % color_name
		if ResourceLoader.exists(tex_path):
			tex = load(tex_path)
	if not cfg.use_polygon and tex != null:
		var s := Sprite2D.new()
		s.texture = tex
		var tw: float = float(tex.get_width())
		if tw > 0:
			s.scale = Vector2.ONE * (float(GameConstants.TANK_SIZE) * cfg.tank_scale / tw)
		body = s
	else:
		body = _polygon_tank(col)
	add_child(body)

	# name
	name_label = Label.new()
	name_label.text = display_name
	name_label.visible = cfg.show_name
	name_label.add_theme_font_size_override("font_size", cfg.name_font_size)
	name_label.add_theme_color_override("font_color", UI.ACCENT if is_me else UI.TEXT)
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(-40, -34)
	name_label.custom_minimum_size = Vector2(80, 0)
	name_label.size = Vector2(80, 14)
	add_child(name_label)

	# hp pips (only in Mode Match)
	if show_hp:
		for i in range(max_hp):
			var pip := ColorRect.new()
			pip.size = Vector2(7, 4)
			pip.position = Vector2(-11 + i * 8, -20)
			pip.color = cfg.hp_pip_color
			add_child(pip)
			hp_pips.append(pip)

func _polygon_tank(col: Color) -> Node2D:
	var root := Node2D.new()
	var half := float(GameConstants.TANK_SIZE) / 2.0
	var hull := Polygon2D.new()
	hull.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half)
	])
	hull.color = col
	root.add_child(hull)
	# barrel pointing up
	var barrel := Polygon2D.new()
	barrel.polygon = PackedVector2Array([
		Vector2(-3, -half - 8), Vector2(3, -half - 8),
		Vector2(3, 0), Vector2(-3, 0)
	])
	barrel.color = col.darkened(0.25)
	root.add_child(barrel)
	return root

func apply(t: Dictionary) -> void:
	target_pos = Vector2(float(t.get("x", 0.0)), float(t.get("y", 0.0)))
	var dir := int(t.get("dir", 0))
	target_angle = GameConstants.DIR_ANGLE[dir]
	var alive: bool = bool(t.get("alive", true))
	visible = alive
	var hp := int(t.get("hp", max_hp))
	for i in range(hp_pips.size()):
		hp_pips[i].visible = i < hp

func interp(dt: float) -> void:
	position = position.lerp(target_pos, clampf(dt * 22.0, 0.0, 1.0))
	# Snap turning like the classic game: crisp 90-degree turns, no lag.
	var diff := absf(wrapf(target_angle - body.rotation, -PI, PI))
	if diff < 0.02:
		body.rotation = target_angle
	else:
		body.rotation = lerp_angle(body.rotation, target_angle, clampf(dt * 45.0, 0.0, 1.0))

func snap_to(pos: Vector2) -> void:
	position = pos
	target_pos = pos
