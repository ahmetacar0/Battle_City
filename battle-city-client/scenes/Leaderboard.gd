extends Control

# Global leaderboard: shows every player's stats (wins / losses / kills / deaths)
# pulled from the server, sortable by wins or kills. The current player's row is
# highlighted.

const RANK_W := 46
const STAT_W := 66
# Data rows sit inside UI.panel() which adds 14px of left/right inner padding.
# We give the header the same padding so its columns line up with the numbers.
# Lower HEADER_PAD_RIGHT to nudge W/L/K/D further right; raise it to move left.
const HEADER_PAD_LEFT := 14
const HEADER_PAD_RIGHT := 14

@onready var _box: VBoxContainer = %LeaderboardBox
@onready var _status: Label = %StatusLabel

var _sort := "wins"

func _ready() -> void:
	%BackBtn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
	%WinsBtn.pressed.connect(func(): _set_sort("wins"))
	%KillsBtn.pressed.connect(func(): _set_sort("kills"))
	_refresh()

func _set_sort(s: String) -> void:
	if s == _sort:
		return
	_sort = s
	_refresh()

func _refresh() -> void:
	_update_sort_buttons()
	_clear()
	_status.text = "Loading..."
	var res: Dictionary = await Api.get_leaderboard(_sort, 50)
	if not res.ok:
		_status.text = "Could not load leaderboard."
		return
	var players: Array = res.data.get("players", []) if res.data is Dictionary else []
	_render(players)

func _update_sort_buttons() -> void:
	%WinsBtn.disabled = _sort == "wins"
	%KillsBtn.disabled = _sort == "kills"

func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()

func _render(players: Array) -> void:
	_clear()
	if players.is_empty():
		_status.text = "No players yet."
		return
	_status.text = ""
	_box.add_child(_header_row())
	var my_id := int(Session.user.get("id", -1))
	var rank := 0
	for p in players:
		rank += 1
		_box.add_child(_player_row(rank, p, int(p.get("id", -2)) == my_id))

func _header_row() -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", HEADER_PAD_LEFT)
	margin.add_theme_constant_override("margin_right", HEADER_PAD_RIGHT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	row.add_child(_cell("#", RANK_W, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(12, 0)
	row.add_child(spacer)
	var nm := _cell("Player", 0, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nm)
	row.add_child(_cell("W", STAT_W, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell("L", STAT_W, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell("K", STAT_W, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell("D", STAT_W, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	return margin

func _player_row(rank: int, p: Dictionary, is_me: bool) -> Control:
	var card := UI.panel(UI.PANEL_HI if is_me else UI.PANEL)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var rank_color := UI.ACCENT if rank == 1 else UI.TEXT
	row.add_child(_cell(str(rank), RANK_W, rank_color, HORIZONTAL_ALIGNMENT_CENTER))

	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.color = UI.OK if bool(p.get("online", false)) else UI.TEXT_DIM
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)

	var display_name := str(p.get("username", "?"))
	if is_me:
		display_name += "  (You)"
	var nm := _cell(display_name, 0, UI.ACCENT if is_me else UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nm)

	row.add_child(_cell(str(int(p.get("wins", 0))), STAT_W, UI.OK, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell(str(int(p.get("losses", 0))), STAT_W, UI.DANGER, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell(str(int(p.get("kills", 0))), STAT_W, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(_cell(str(int(p.get("deaths", 0))), STAT_W, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	return card

func _cell(text: String, min_w: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if min_w > 0:
		l.custom_minimum_size = Vector2(min_w, 0)
	return l
