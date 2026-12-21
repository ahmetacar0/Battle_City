@tool
extends Node2D

# Player / tank tuning dashboard.
# Edit everything about the player here: appearance (client) and gameplay
# values (server). Use the Inspector buttons to persist your choices.

const PREVIEW_SCALE := 5.0
const SERVER_CFG_REL := "battle-city-server/src/game/player-config.json"

@export var config: PlayerConfig:
	set(v):
		config = v
		_rebuild_preview()
@export_enum("green", "yellow", "red", "blue") var preview_color: String = "green":
	set(v):
		preview_color = v
		_rebuild_preview()

@export_tool_button("Refresh Preview") var _refresh_btn: Callable = _rebuild_preview
@export_tool_button("Save Appearance (client)") var _save_visual_btn: Callable = _save_visual_config
@export_tool_button("Save to Server (gameplay)") var _save_server_btn: Callable = _export_to_server

func _ready() -> void:
	_rebuild_preview()

# ---------------------------------------------------------------- preview ----
func _rebuild_preview() -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("Preview")
	if old:
		old.free()
	var root := Node2D.new()
	root.name = "Preview"
	root.scale = Vector2.ONE * PREVIEW_SCALE
	add_child(root)
	# NOTE: no owner set -> preview is not serialized into the scene file.

	var cfg: PlayerConfig = config if config != null else PlayerConfig.new()
	_bg(root)
	_build_tank(root, cfg)
	_build_hud(root, cfg)

func _bg(root: Node2D) -> void:
	var half := 30.0
	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	bg.color = Color(0.10, 0.11, 0.15, 1.0)
	root.add_child(bg)

func _build_tank(root: Node2D, cfg: PlayerConfig) -> void:
	var col: Color = GameConstants.COLORS.get(preview_color, Color.WHITE)
	var tex: Texture2D = cfg.custom_texture
	if tex == null:
		var p := "res://assets/tank_%s.svg" % preview_color
		if ResourceLoader.exists(p):
			tex = load(p)
	if not cfg.use_polygon and tex != null:
		var s := Sprite2D.new()
		s.texture = tex
		var tw: float = float(tex.get_width())
		if tw > 0:
			s.scale = Vector2.ONE * (float(GameConstants.TANK_SIZE) * cfg.tank_scale / tw)
		root.add_child(s)
	else:
		_polygon_tank(root, col, cfg.tank_scale)

func _polygon_tank(root: Node2D, col: Color, scale_mult: float) -> void:
	var half := float(GameConstants.TANK_SIZE) / 2.0 * scale_mult
	var hull := Polygon2D.new()
	hull.polygon = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half),
	])
	hull.color = col
	root.add_child(hull)
	var barrel := Polygon2D.new()
	barrel.polygon = PackedVector2Array([
		Vector2(-3, -half - 8), Vector2(3, -half - 8),
		Vector2(3, 0), Vector2(-3, 0),
	])
	barrel.color = col.darkened(0.25)
	root.add_child(barrel)

func _build_hud(root: Node2D, cfg: PlayerConfig) -> void:
	if cfg.show_name:
		var lbl := Label.new()
		lbl.text = "Player"
		lbl.add_theme_font_size_override("font_size", cfg.name_font_size)
		lbl.add_theme_color_override("font_color", Color(0.96, 0.72, 0.12))
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-40, -34)
		lbl.custom_minimum_size = Vector2(80, 0)
		lbl.size = Vector2(80, 14)
		root.add_child(lbl)
	for i in range(cfg.max_hp):
		var pip := ColorRect.new()
		pip.size = Vector2(7, 4)
		pip.position = Vector2(-(cfg.max_hp * 8) / 2.0 + i * 8, -20)
		pip.color = cfg.hp_pip_color
		root.add_child(pip)

# ------------------------------------------------------------------ save ----
func _save_visual_config() -> void:
	if config == null:
		push_error("config atanmadi. Inspector'dan player_config.tres'i ata.")
		return
	var path := config.resource_path
	if path.is_empty():
		path = "res://player_config.tres"
	var err := ResourceSaver.save(config, path)
	if err == OK:
		print("[player] Gorunum ayari kaydedildi -> ", path)
	else:
		push_error("Gorunum ayari kaydedilemedi (hata %d)" % err)

func _export_to_server() -> void:
	if config == null:
		push_error("config atanmadi. Inspector'dan player_config.tres'i ata.")
		return
	var proj := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var root := proj.get_base_dir()
	var path := root.path_join(SERVER_CFG_REL)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Sunucu dosyasi acilamadi: %s" % path)
		return
	f.store_string(JSON.stringify(config.to_server_dict(), "  "))
	f.close()
	print("[player] Oyun degerleri sunucuya kaydedildi -> ", path, "  (sunucuyu yeniden baslat)")
