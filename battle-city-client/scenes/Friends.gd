extends Control

@onready var _add_edit: LineEdit = %AddEdit
@onready var _requests_box: VBoxContainer = %RequestsBox
@onready var _friends_box: VBoxContainer = %FriendsBox

func _ready() -> void:
	%BackBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
	%AddBtn.pressed.connect(_on_send_request)
	Net.social_message.connect(_on_social)
	_refresh()

func _exit_tree() -> void:
	if Net.social_message.is_connected(_on_social):
		Net.social_message.disconnect(_on_social)

func _refresh() -> void:
	var reqs: Dictionary = await Api.list_requests()
	_render_requests(reqs.data if reqs.ok else {})
	var friends: Dictionary = await Api.list_friends()
	_render_friends(friends.data.get("friends", []) if friends.ok else [])

func _clear(box: Node) -> void:
	for c in box.get_children():
		c.queue_free()

func _render_requests(data: Dictionary) -> void:
	_clear(_requests_box)
	var incoming: Array = data.get("incoming", [])
	if incoming.is_empty():
		_requests_box.add_child(_dim_label("No pending requests."))
		return
	for r in incoming:
		var card := UI.panel()
		_requests_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var nm := Label.new()
		nm.text = str(r.get("username", "?"))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nm)
		var acc := UI.button("Accept")
		acc.custom_minimum_size = Vector2(90, 44)
		acc.pressed.connect(_on_respond.bind(int(r.get("id", 0)), true))
		row.add_child(acc)
		var rej := UI.button("Decline")
		rej.custom_minimum_size = Vector2(90, 44)
		rej.pressed.connect(_on_respond.bind(int(r.get("id", 0)), false))
		row.add_child(rej)

func _render_friends(friends: Array) -> void:
	_clear(_friends_box)
	if friends.is_empty():
		_friends_box.add_child(_dim_label("You have no friends yet."))
		return
	for f in friends:
		var card := UI.panel()
		_friends_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.color = UI.OK if bool(f.get("online", false)) else UI.TEXT_DIM
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)

		var nm := Label.new()
		nm.text = str(f.get("username", "?"))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nm)

		var invite := UI.button("Invite")
		invite.custom_minimum_size = Vector2(90, 44)
		invite.disabled = not bool(f.get("online", false))
		invite.pressed.connect(_on_invite.bind(int(f.get("id", 0))))
		row.add_child(invite)

		var del := UI.button("Remove")
		del.custom_minimum_size = Vector2(70, 44)
		del.pressed.connect(_on_remove.bind(int(f.get("id", 0))))
		row.add_child(del)

func _dim_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UI.TEXT_DIM)
	l.add_theme_font_size_override("font_size", 14)
	return l

func _on_send_request() -> void:
	var uname := _add_edit.text.strip_edges()
	if uname == "":
		return
	var res: Dictionary = await Api.send_friend_request(uname)
	if res.ok:
		UI.toast(self, "Request sent.", UI.OK)
		_add_edit.text = ""
	else:
		var msg := "Could not send."
		if res.data is Dictionary:
			var err := str(res.data.get("error", ""))
			if err == "user_not_found": msg = "User not found."
			elif err == "already_friends": msg = "You are already friends."
			elif err == "cannot_add_self": msg = "You can't add yourself."
		UI.toast(self, msg, UI.DANGER)

func _on_respond(request_id: int, accept: bool) -> void:
	await Api.respond_request(request_id, accept)
	_refresh()

func _on_remove(friend_id: int) -> void:
	await Api.remove_friend(friend_id)
	_refresh()

func _on_invite(friend_id: int) -> void:
	_show_mode_picker(friend_id)

func _show_mode_picker(friend_id: int) -> void:
	var pop := PopupPanel.new()
	add_child(pop)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pop.add_child(vb)
	var title := Label.new()
	title.text = "Select match mode"
	title.add_theme_color_override("font_color", UI.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	for id in MatchConfig.MODES.keys():
		var b := UI.button(str(MatchConfig.MODES[id].get("label", id)))
		b.custom_minimum_size = Vector2(240, 46)
		b.pressed.connect(_on_mode_chosen.bind(pop, friend_id, id))
		vb.add_child(b)
	var cancel := UI.button("Cancel")
	cancel.custom_minimum_size = Vector2(240, 40)
	cancel.pressed.connect(pop.queue_free)
	vb.add_child(cancel)
	pop.popup_centered()

func _on_mode_chosen(pop: Node, friend_id: int, mode_id: String) -> void:
	pop.queue_free()
	var res: Dictionary = await Api.invite_to_game(friend_id, mode_id)
	if res.ok:
		var room := ""
		var map := mode_id
		if res.data is Dictionary:
			room = str(res.data.get("room", ""))
			map = str(res.data.get("map", mode_id))
		MatchConfig.set_invite(map, room)
		UI.toast(self, "Invite sent. Waiting for opponent...", UI.OK)
		get_tree().change_scene_to_file(MatchConfig.scene_path())
	else:
		UI.toast(self, "Friend is offline.", UI.DANGER)

func _on_social(data: Dictionary) -> void:
	match data.get("t", ""):
		"friend_request":
			UI.toast(self, "%s sent a request." % data.get("from", ""), UI.ACCENT)
			_refresh()
		"friend_accepted":
			UI.toast(self, "%s accepted." % data.get("by", ""), UI.OK)
			_refresh()
		"game_invite":
			_show_incoming_invite(data)

func _show_incoming_invite(data: Dictionary) -> void:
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
