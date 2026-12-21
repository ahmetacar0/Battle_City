extends Node

# Realtime game connection over WebSocket. Also carries social push messages
# (friend requests / game invites) since the server tracks presence here.

const ServerConfigScript = preload("res://scripts/ServerConfig.gd")

signal connected_to_server()
signal welcomed(data: Dictionary)
signal map_updated(data: Dictionary)
signal state_received(data: Dictionary)
signal social_message(data: Dictionary)
signal connection_changed(connected: bool)
signal match_waiting(data: Dictionary)
signal match_countdown(data: Dictionary)
signal match_started(data: Dictionary)
signal match_over(data: Dictionary)
signal rematch_offer(data: Dictionary)
signal rematch_declined(data: Dictionary)
signal rematch_cancelled(data: Dictionary)

var _ws: WebSocketPeer = null
var _connected := false
var my_id: String = ""

# Latency to the server in milliseconds (-1 = unknown / not measured yet).
var ping_ms: int = -1
var _ping_timer := 0.0

func connect_to_game() -> void:
	if _ws != null:
		disconnect_from_game()
	_ws = WebSocketPeer.new()
	var url := ServerConfigScript.WS_URL + "?token=" + Session.token.uri_encode()
	var err := _ws.connect_to_url(url)
	if err != OK:
		push_error("WebSocket connect failed: %s" % err)
		_ws = null

func disconnect_from_game() -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	ping_ms = -1
	if _connected:
		_connected = false
		connection_changed.emit(false)

func is_game_connected() -> bool:
	return _connected

func join_match(map_id: String = "") -> void:
	var id := map_id if map_id != "" else MatchConfig.map_id()
	var msg := {"t": "join", "map": id}
	if MatchConfig.invite_room != "":
		msg["room"] = MatchConfig.invite_room
	_send(msg)

func leave_match() -> void:
	_send({"t": "leave"})

func request_rematch() -> void:
	_send({"t": "rematch"})

func accept_rematch() -> void:
	_send({"t": "rematch_accept"})

func decline_rematch() -> void:
	_send({"t": "rematch_decline"})

func send_input(dir: int, moving: bool, fire: bool) -> void:
	_send({"t": "input", "dir": dir, "moving": moving, "fire": fire})

func _send(msg: Dictionary) -> void:
	if _ws == null or not _connected:
		return
	_ws.send_text(JSON.stringify(msg))

func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var s := _ws.get_ready_state()
	match s:
		WebSocketPeer.STATE_OPEN:
			if not _connected:
				_connected = true
				_ping_timer = 999.0 # probe latency immediately on connect
				connection_changed.emit(true)
			_ping_timer += delta
			if _ping_timer >= 2.0:
				_ping_timer = 0.0
				_send({"t": "ping", "ts": Time.get_ticks_msec()})
			while _ws.get_available_packet_count() > 0:
				var packet := _ws.get_packet()
				_handle_text(packet.get_string_from_utf8())
		WebSocketPeer.STATE_CLOSED:
			var was := _connected
			_connected = false
			ping_ms = -1
			_ws = null
			if was:
				connection_changed.emit(false)

func _handle_text(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	match data.get("t", ""):
		"pong":
			var ts := int(data.get("ts", 0))
			if ts > 0:
				ping_ms = Time.get_ticks_msec() - ts
		"connected":
			my_id = data.get("id", "")
			connected_to_server.emit()
		"welcome":
			my_id = data.get("id", "")
			welcomed.emit(data)
		"map":
			map_updated.emit(data)
		"state":
			state_received.emit(data)
		"waiting":
			match_waiting.emit(data)
		"countdown":
			match_countdown.emit(data)
		"match_start":
			match_started.emit(data)
		"gameover":
			match_over.emit(data)
		"rematch_offer":
			rematch_offer.emit(data)
		"rematch_declined":
			rematch_declined.emit(data)
		"rematch_cancelled":
			rematch_cancelled.emit(data)
		"friend_request", "friend_accepted", "game_invite":
			social_message.emit(data)
