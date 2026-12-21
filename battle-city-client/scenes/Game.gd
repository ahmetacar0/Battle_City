extends Control

const INPUT_HZ := 30.0

@onready var _arena: Arena = %Arena
@onready var _joystick: Joystick = %Joystick as Joystick 
@onready var _fire_btn: Button = %FireBtn
@onready var _status_label: Label = %StatusLabel
@onready var _scoreboard: VBoxContainer = %Scoreboard
@onready var _overlay: Label = %Overlay

var _firing := false
var _tank_nodes := {}
var _bullet_nodes := {}
var _pickup_nodes := {}
var _bullet_tex: Texture2D
var _pickup_tex: Texture2D
var _input_accum := 0.0
var _joined := false
var _match_state := "" # "", "waiting", "countdown", "playing", "finished"
var _show_hp := true # health pips shown above tanks

func _ready() -> void:
	_show_hp = true
	if ResourceLoader.exists("res://assets/bullet.svg"):
		_bullet_tex = load("res://assets/bullet.svg")
	if ResourceLoader.exists("res://assets/heart.svg"):
		_pickup_tex = load("res://assets/heart.svg")

	_layout_arena()

	%BackBtn.pressed.connect(_on_back)
	_fire_btn.button_down.connect(func(): _firing = true)
	_fire_btn.button_up.connect(func(): _firing = false)

	_setup_settings_panel()

	Net.welcomed.connect(_on_welcome)
	Net.map_updated.connect(_on_map_updated)
	Net.state_received.connect(_on_state)
	Net.connection_changed.connect(_on_conn_changed)
	Net.match_waiting.connect(_on_match_waiting)
	Net.match_countdown.connect(_on_match_countdown)
	Net.match_started.connect(_on_match_started)
	Net.match_over.connect(_on_match_over)

	if Net.is_game_connected():
		Net.join_match(MatchConfig.map_id())
	else:
		Net.connect_to_game()
		Net.connected_to_server.connect(func(): Net.join_match(MatchConfig.map_id()), CONNECT_ONE_SHOT)

func _exit_tree() -> void:
	if Net.welcomed.is_connected(_on_welcome):
		Net.welcomed.disconnect(_on_welcome)
	if Net.map_updated.is_connected(_on_map_updated):
		Net.map_updated.disconnect(_on_map_updated)
	if Net.state_received.is_connected(_on_state):
		Net.state_received.disconnect(_on_state)
	if Net.connection_changed.is_connected(_on_conn_changed):
		Net.connection_changed.disconnect(_on_conn_changed)
	if Net.match_waiting.is_connected(_on_match_waiting):
		Net.match_waiting.disconnect(_on_match_waiting)
	if Net.match_countdown.is_connected(_on_match_countdown):
		Net.match_countdown.disconnect(_on_match_countdown)
	if Net.match_started.is_connected(_on_match_started):
		Net.match_started.disconnect(_on_match_started)
	if Net.match_over.is_connected(_on_match_over):
		Net.match_over.disconnect(_on_match_over)

func _layout_arena() -> void:
	var vp := get_viewport_rect().size
	var world := Vector2(GameConstants.WORLD_W, GameConstants.WORLD_H)
	var top := 64.0
	var avail_h := vp.y - top - 16.0
	var sc: float = min(vp.x / world.x, avail_h / world.y)
	var disp := world * sc
	_arena.scale = Vector2(sc, sc)
	_arena.position = Vector2((vp.x - disp.x) / 2.0, top + (avail_h - disp.y) / 2.0 + 8.0)

# ---------------- Net callbacks ----------------
func _on_welcome(data: Dictionary) -> void:
	_joined = true
	_match_state = "waiting"
	_clear_entities()
	_arena.set_map(data.get("map", {}))
	_status_label.text = "%s — %s" % [MatchConfig.label(), str(data.get("room", "main"))]
	_overlay.text = "Searching for opponent..."

func _on_map_updated(data: Dictionary) -> void:
	# Server resets the map at the start of every match (bricks come back).
	_clear_entities()
	_arena.set_map(data.get("map", {}))

func _on_conn_changed(connected: bool) -> void:
	if not connected:
		_status_label.text = "Connection lost"
		_overlay.text = "Reconnecting..."

func _on_match_waiting(data: Dictionary) -> void:
	_match_state = "waiting"
	var have := int(data.get("have", 1))
	var need := int(data.get("need", 2))
	_overlay.text = "Waiting for opponent... (%d/%d)" % [have, need]

func _on_match_countdown(data: Dictionary) -> void:
	_match_state = "countdown"
	_firing = false
	_overlay.text = str(int(data.get("secs", 0)))

func _on_match_started(_data: Dictionary) -> void:
	_match_state = "playing"
	_clear_entities()
	_overlay.text = ""

func _on_match_over(data: Dictionary) -> void:
	_match_state = "finished"
	_firing = false
	_overlay.text = ""
	_clear_entities()
	var mr := get_node("/root/MatchResult") as MatchResultStore
	if mr:
		mr.set_result(data)
	var scene := "res://scenes/You_Win.tscn" if str(data.get("winnerId", "")) == Net.my_id else "res://scenes/Game_Over.tscn"
	get_tree().change_scene_to_file(scene)

func _on_state(data: Dictionary) -> void:
	# Safety net: if the server says the match is live but we missed the
	# match_start message, transition anyway.
	var srv_state := str(data.get("state", ""))
	if srv_state == "playing" and _match_state != "playing":
		_match_state = "playing"
		_overlay.text = ""
	_sync_tanks(data.get("tanks", []))
	_sync_bullets(data.get("bullets", []))
	_sync_pickups(data.get("pickups", []))
	_process_events(data.get("events", []))
	_update_scoreboard(data.get("tanks", []))

func _sync_tanks(tanks: Array) -> void:
	var seen := {}
	var my_alive := true
	for t in tanks:
		var id := str(t.get("id", ""))
		seen[id] = true
		var node: TankVisual = _tank_nodes.get(id)
		if node == null:
			node = TankVisual.new()
			node.setup(str(t.get("color", "green")), str(t.get("name", "?")), id == Net.my_id, _show_hp)
			node.snap_to(Vector2(float(t.get("x", 0)), float(t.get("y", 0))))
			_arena.add_child(node)
			_tank_nodes[id] = node
		node.apply(t)
		if id == Net.my_id:
			my_alive = bool(t.get("alive", true))
	for id in _tank_nodes.keys():
		if not seen.has(id):
			_tank_nodes[id].queue_free()
			_tank_nodes.erase(id)
	if _match_state == "playing":
		_overlay.text = "You were hit! Respawning..." if not my_alive else ""

func _sync_bullets(bullets: Array) -> void:
	var seen := {}
	for b in bullets:
		var id := str(b.get("id", ""))
		seen[id] = true
		var node: Node2D = _bullet_nodes.get(id)
		var pos := Vector2(float(b.get("x", 0)), float(b.get("y", 0)))
		if node == null:
			node = _make_bullet()
			node.position = pos
			_arena.add_child(node)
			_bullet_nodes[id] = node
		node.set_meta("target", pos)
	for id in _bullet_nodes.keys():
		if not seen.has(id):
			_bullet_nodes[id].queue_free()
			_bullet_nodes.erase(id)

func _make_bullet() -> Node2D:
	if _bullet_tex:
		var s := Sprite2D.new()
		s.texture = _bullet_tex
		var w: float = float(s.texture.get_width())
		if w > 0:
			s.scale = Vector2.ONE * (float(GameConstants.BULLET_SIZE) * 1.4 / w)
		return s
	var n := Node2D.new()
	var p := Polygon2D.new()
	var r := float(GameConstants.BULLET_SIZE) / 2.0
	p.polygon = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
	p.color = UI.ACCENT
	n.add_child(p)
	return n

func _sync_pickups(pickups: Array) -> void:
	var seen := {}
	for p in pickups:
		var id := str(p.get("id", ""))
		seen[id] = true
		if not _pickup_nodes.has(id):
			var node := _make_pickup()
			node.position = Vector2(float(p.get("x", 0)), float(p.get("y", 0)))
			_arena.add_child(node)
			_pickup_nodes[id] = node
	for id in _pickup_nodes.keys():
		if not seen.has(id):
			_pickup_nodes[id].queue_free()
			_pickup_nodes.erase(id)

func _make_pickup() -> Node2D:
	if _pickup_tex:
		var s := Sprite2D.new()
		s.texture = _pickup_tex
		var w: float = float(s.texture.get_width())
		if w > 0:
			s.scale = Vector2.ONE * (22.0 / w)
		return s
	var n := Node2D.new()
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(-8, 0), Vector2(0, -8), Vector2(8, 0), Vector2(0, 8)])
	p.color = UI.DANGER
	n.add_child(p)
	return n

func _process_events(events: Array) -> void:
	for e in events:
		match e.get("e", ""):
			"fire":
				Audio.play("shoot", -6.0)
				if str(e.get("id", "")) == Net.my_id:
					UI.vibrate()
			"hit_tank":
				Audio.play("hit")
			"hit_wall":
				if bool(e.get("brick", false)):
					_arena.remove_brick_world(float(e.get("x", 0)), float(e.get("y", 0)))
			"pickup":
				Audio.play("pickup")
			"base_destroyed":
				Audio.play("explosion", -2.0)
				var slot := int(e.get("slot", -1))
				var base_node := _arena.get_node_or_null("Base%d" % slot)
				if base_node:
					base_node.visible = false
			"kill":
				Audio.play("explosion", -3.0)
				var killer := _name_of(str(e.get("killer", "")))
				var victim := _name_of(str(e.get("victim", "")))
				UI.toast(self, "%s -> %s" % [killer, victim], UI.ACCENT)

func _name_of(id: String) -> String:
	var node: TankVisual = _tank_nodes.get(id)
	if node and node.name_label:
		return node.name_label.text
	return "?"

func _update_scoreboard(tanks: Array) -> void:
	for c in _scoreboard.get_children():
		c.queue_free()
	var sorted := tanks.duplicate()
	sorted.sort_custom(func(a, b): return int(a.get("kills", 0)) > int(b.get("kills", 0)))
	var header := Label.new()
	header.text = "SCORE"
	header.add_theme_color_override("font_color", UI.ACCENT)
	header.add_theme_font_size_override("font_size", 14)
	_scoreboard.add_child(header)
	for t in sorted:
		var mine := str(t.get("id", "")) == Net.my_id
		var line := Label.new()
		line.text = "%s  %d/%d" % [t.get("name", "?"), int(t.get("kills", 0)), int(t.get("deaths", 0))]
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", UI.ACCENT if mine else UI.TEXT)
		_scoreboard.add_child(line)

# ---------------- Loop ----------------
func _process(dt: float) -> void:
	for node in _tank_nodes.values():
		node.interp(dt)
	for node in _bullet_nodes.values():
		if node.has_meta("target"):
			node.position = node.position.lerp(node.get_meta("target"), clampf(dt * 30.0, 0.0, 1.0))

	_input_accum += dt
	if _input_accum >= 1.0 / INPUT_HZ:
		_input_accum = 0.0
		if _joined and _match_state == "playing" and _joystick != null:
			Net.send_input(_joystick.direction_index(), _joystick.is_moving(), _firing)

func _clear_entities() -> void:
	for node in _tank_nodes.values():
		node.queue_free()
	for node in _bullet_nodes.values():
		node.queue_free()
	for node in _pickup_nodes.values():
		node.queue_free()
	_tank_nodes.clear()
	_bullet_nodes.clear()
	_pickup_nodes.clear()

func _setup_settings_panel() -> void:
	%SettingsLayer.visible = false
	var sfx: HSlider = %SfxSlider
	var music: HSlider = %MusicSlider
	var mute: CheckButton = %MuteToggle
	sfx.value = Settings.sfx_volume
	music.value = Settings.music_volume
	mute.button_pressed = Settings.muted
	_update_audio_labels()

	%SettingsBtn.pressed.connect(_toggle_settings)
	%ResumeBtn.pressed.connect(_close_settings)
	%ToMenuBtn.pressed.connect(_on_back)
	sfx.value_changed.connect(_on_sfx_changed)
	music.value_changed.connect(_on_music_changed)
	mute.toggled.connect(_on_mute_toggled)

func _toggle_settings() -> void:
	%SettingsLayer.visible = not %SettingsLayer.visible

func _close_settings() -> void:
	%SettingsLayer.visible = false

func _on_sfx_changed(v: float) -> void:
	Settings.set_sfx_volume(v)
	_update_audio_labels()

func _on_music_changed(v: float) -> void:
	Settings.set_music_volume(v)
	_update_audio_labels()

func _on_mute_toggled(on: bool) -> void:
	Settings.set_muted(on)
	_update_audio_labels()

func _update_audio_labels() -> void:
	%SfxLabel.text = "Sound Effects   %d%%" % int(round(Settings.sfx_volume * 100.0))
	%MusicLabel.text = "Music   %d%%" % int(round(Settings.music_volume * 100.0))

func _on_back() -> void:
	Net.leave_match()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
