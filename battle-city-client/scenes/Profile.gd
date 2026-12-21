extends Control

const AVATARS := ["tank_green", "tank_yellow", "tank_red", "tank_blue"]

@onready var _avatar: TextureRect = %Avatar
@onready var _name_label: Label = %NameLabel
@onready var _picker: HBoxContainer = %Picker
@onready var _stats_box: VBoxContainer = %StatsBox

func _ready() -> void:
	%BackBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
	_name_label.text = str(Session.user.get("username", ""))
	_build_picker()
	_refresh()

func _build_picker() -> void:
	for a in AVATARS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 64)
		b.icon = load("res://assets/%s.svg" % a)
		b.expand_icon = true
		b.pressed.connect(_on_pick_avatar.bind(a))
		_picker.add_child(b)

func _refresh() -> void:
	var res: Dictionary = await Api.me()
	if res.ok:
		Session.update_user(res.data.get("user", {}))
	_render_stats()

func _render_stats() -> void:
	_avatar.texture = load("res://assets/%s.svg" % str(Session.user.get("avatar", "tank_green")))
	for c in _stats_box.get_children():
		c.queue_free()
	var u := Session.user
	var kills := int(u.get("kills", 0))
	var deaths := int(u.get("deaths", 0))
	var kd := "%.2f" % (float(kills) / max(1, deaths))
	var verified: bool = bool(u.get("emailVerified", false))
	_stats_box.add_child(_stat_row("Email", str(u.get("email", "-"))))
	_stats_box.add_child(_stat_row("Verification", "Verified" if verified else "Pending"))
	_stats_box.add_child(_stat_row("Wins", str(int(u.get("wins", 0)))))
	_stats_box.add_child(_stat_row("Losses", str(int(u.get("losses", 0)))))
	_stats_box.add_child(_stat_row("Total Kills", str(kills)))
	_stats_box.add_child(_stat_row("Total Deaths", str(deaths)))
	_stats_box.add_child(_stat_row("K/D Ratio", kd))

func _stat_row(key: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var k := Label.new()
	k.text = key
	k.add_theme_color_override("font_color", UI.TEXT_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	var v := Label.new()
	v.text = value
	row.add_child(v)
	return row

func _on_pick_avatar(avatar: String) -> void:
	var res: Dictionary = await Api.update_profile(avatar)
	if res.ok:
		var merged := Session.user.duplicate()
		var profile: Dictionary = res.data.get("profile", {})
		for k in profile.keys():
			merged[k] = profile[k]
		Session.update_user(merged)
		_render_stats()
		UI.toast(self, "Tank color updated.", UI.OK)
	else:
		UI.toast(self, "Update failed.", UI.DANGER)
