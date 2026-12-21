extends Control

@onready var _avatar: TextureRect = %Avatar
@onready var _name_label: Label = %NameLabel
@onready var _stats_label: Label = %StatsLabel
@onready var _online_dot: ColorRect = %OnlineDot
@onready var _online_label: Label = %OnlineLabel

func _ready() -> void:
	MatchConfig.clear_invite() # start clean; invites arrive after this
	_render_user()

	%PlayBtn.pressed.connect(_on_play)
	%SinglePlayBtn.pressed.connect(_on_single_play)
	%MultiPlayBtn.pressed.connect(_on_multi_play)
	%ChoiceCancelBtn.pressed.connect(_hide_mode_choice)
	%ClassicBtn.pressed.connect(func(): _start_mode("classic"))
	%DeathMatchBtn.pressed.connect(func(): _start_mode("deathmatch"))
	%ModeMatchBtn.pressed.connect(func(): _start_mode("modematch"))
	%MapCancelBtn.pressed.connect(_hide_map_select)
	%ProfileBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Profile.tscn"))
	%FriendsBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Friends.tscn"))
	%LeaderboardBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Leaderboard.tscn"))
	%SettingsBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Settings.tscn"))
	%LogoutBtn.pressed.connect(_on_logout)

	Net.social_message.connect(_on_social)
	Net.connection_changed.connect(_on_conn_changed)
	if Net.is_game_connected():
		_on_conn_changed(true)
	else:
		Net.connect_to_game()

func _exit_tree() -> void:
	if Net.social_message.is_connected(_on_social):
		Net.social_message.disconnect(_on_social)
	if Net.connection_changed.is_connected(_on_conn_changed):
		Net.connection_changed.disconnect(_on_conn_changed)

func _render_user() -> void:
	_avatar.texture = _avatar_texture()
	_name_label.text = str(Session.user.get("username", "Player"))
	var w := int(Session.user.get("wins", 0))
	var k := int(Session.user.get("kills", 0))
	var d := int(Session.user.get("deaths", 0))
	_stats_label.text = "Wins: %d   Kills: %d   Deaths: %d" % [w, k, d]

func _avatar_texture() -> Texture2D:
	var avatar_name := str(Session.user.get("avatar", "tank_green"))
	var path := "res://assets/%s.svg" % avatar_name
	if ResourceLoader.exists(path):
		return load(path)
	return load("res://assets/tank_green.svg")

func _on_conn_changed(connected: bool) -> void:
	_online_dot.color = UI.OK if connected else UI.DANGER
	_online_label.text = "Online" if connected else "Offline"

func _on_play() -> void:
	%ModeChoiceLayer.visible = true

func _hide_mode_choice() -> void:
	%ModeChoiceLayer.visible = false

func _on_single_play() -> void:
	_hide_mode_choice()
	get_tree().change_scene_to_file("res://scenes/GameSingle.tscn")

func _on_multi_play() -> void:
	_hide_mode_choice()
	_show_map_select()

func _show_map_select() -> void:
	%MapSelectLayer.visible = true

func _hide_map_select() -> void:
	%MapSelectLayer.visible = false

func _start_mode(mode_id: String) -> void:
	MatchConfig.select_mode(mode_id)
	MatchConfig.clear_invite() # quick match, not an invite
	_hide_map_select()
	get_tree().change_scene_to_file(MatchConfig.scene_path())

func _on_logout() -> void:
	Net.disconnect_from_game()
	Session.clear()
	get_tree().change_scene_to_file("res://scenes/Login.tscn")

func _on_social(data: Dictionary) -> void:
	match data.get("t", ""):
		"game_invite":
			_show_invite(data)
		"friend_request":
			UI.toast(self, "%s sent you a friend request." % data.get("from", ""), UI.ACCENT)
		"friend_accepted":
			UI.toast(self, "%s accepted your friend request." % data.get("by", ""), UI.OK)

func _show_invite(data: Dictionary) -> void:
	var from_name := str(data.get("from", "A player"))
	var mode_id := str(data.get("map", "classic"))
	var room := str(data.get("room", ""))
	var mode_label := str(MatchConfig.MODES.get(mode_id, {}).get("label", mode_id))
	var dlg := ConfirmationDialog.new()
	dlg.title = "Game Invite"
	dlg.dialog_text = "%s invited you to a %s. Do you want to join?" % [from_name, mode_label]
	dlg.ok_button_text = "Join"
	dlg.cancel_button_text = "Decline"
	add_child(dlg)
	dlg.confirmed.connect(func():   
		MatchConfig.set_invite(mode_id, room)
		get_tree().change_scene_to_file(MatchConfig.scene_path()))
	dlg.close_requested.connect(dlg.queue_free)
	dlg.popup_centered()
