extends Control

@onready var _info: Label = %ResultInfo
@onready var _rematch_status: Label = %RematchStatus

func _ready() -> void:
	_setup_result_text()
	%MenuBtn.pressed.connect(_on_menu)
	%RematchBtn.pressed.connect(_on_rematch)
	%FindBtn.pressed.connect(_on_find_new)
	%QuitBtn.pressed.connect(func(): get_tree().quit())

	%AcceptBtn.pressed.connect(_on_accept_rematch)
	%DeclineBtn.pressed.connect(_on_decline_rematch)

	Net.rematch_offer.connect(_on_rematch_offer)
	Net.rematch_declined.connect(_on_rematch_declined)
	Net.rematch_cancelled.connect(_on_rematch_cancelled)
	Net.match_countdown.connect(_on_return_to_game)

func _exit_tree() -> void:
	if Net.rematch_offer.is_connected(_on_rematch_offer):
		Net.rematch_offer.disconnect(_on_rematch_offer)
	if Net.rematch_declined.is_connected(_on_rematch_declined):
		Net.rematch_declined.disconnect(_on_rematch_declined)
	if Net.rematch_cancelled.is_connected(_on_rematch_cancelled):
		Net.rematch_cancelled.disconnect(_on_rematch_cancelled)
	if Net.match_countdown.is_connected(_on_return_to_game):
		Net.match_countdown.disconnect(_on_return_to_game)

func _match_result() -> MatchResultStore:
	return get_node("/root/MatchResult") as MatchResultStore

func _setup_result_text() -> void:
	var mr := _match_result()
	if mr == null:
		return
	var data := mr.data
	if bool(data.get("walkover", false)) and mr.won():
		_info.text = "Opponent left the game."
	else:
		_info.text = _score_text(data.get("scores", []))

func _score_text(scores: Array) -> String:
	var parts: Array[String] = []
	for s in scores:
		parts.append("%s: %d kills" % [str(s.get("name", "?")), int(s.get("kills", 0))])
	return "   ".join(parts)

func _on_menu() -> void:
	Net.leave_match()
	var mr := _match_result()
	if mr:
		mr.clear()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_find_new() -> void:
	Net.leave_match()
	var mr := _match_result()
	if mr:
		mr.clear()
	get_tree().change_scene_to_file(MatchConfig.scene_path())

func _on_rematch() -> void:
	Net.request_rematch()
	%RematchBtn.disabled = true
	_rematch_status.text = "Waiting for opponent's reply..."

func _on_rematch_offer(data: Dictionary) -> void:
	%OfferText.text = "%s wants a rematch" % str(data.get("from", "Opponent"))
	%RematchOfferLayer.visible = true

func _on_accept_rematch() -> void:
	Net.accept_rematch()
	%RematchOfferLayer.visible = false

func _on_decline_rematch() -> void:
	Net.decline_rematch()
	%RematchOfferLayer.visible = false

func _on_rematch_declined(data: Dictionary) -> void:
	%RematchOfferLayer.visible = false
	%RematchBtn.disabled = false
	if str(data.get("reason", "")) == "left":
		_rematch_status.text = "Opponent left the game."
	else:
		_rematch_status.text = "Opponent declined the rematch."

func _on_rematch_cancelled(_data: Dictionary) -> void:
	%RematchOfferLayer.visible = false

func _on_return_to_game(_data: Dictionary) -> void:
	var mr := _match_result()
	if mr:
		mr.clear()
	get_tree().change_scene_to_file(MatchConfig.scene_path())
