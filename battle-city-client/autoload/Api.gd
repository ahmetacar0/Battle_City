extends Node

# Thin async REST client for the Battle City backend.
# Usage:  var res := await Api.login(name, pass)
#         if res.ok: ...   else: push_error(res.data.get("message"))

const ServerConfigScript = preload("res://scripts/ServerConfig.gd")

func _headers(auth: bool) -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	if auth and Session.token != "":
		h.append("Authorization: Bearer " + Session.token)
	return h

func _request(method: int, path: String, body: Variant = null, auth: bool = true) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var url := ServerConfigScript.HTTP_BASE + path
	var payload := ""
	if body != null:
		payload = JSON.stringify(body)

	var err := http.request(url, _headers(auth), method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": {"error": "network", "message": "Sunucuya baglanilamadi."}}

	var result: Array = await http.request_completed
	http.queue_free()

	# result = [result, response_code, headers, body]
	var code: int = result[1]
	var raw: PackedByteArray = result[3]
	var text := raw.get_string_from_utf8()
	var data: Variant = {}
	if text != "":
		# Use a JSON instance (instead of JSON.parse_string) so non-JSON 
		# responses, e.g. an Express 404 HTML page, don't spam the console.
		var json := JSON.new()
		if json.parse(text) == OK:
			data = json.data
	if result[0] != HTTPRequest.RESULT_SUCCESS and code == 0:
		return {"ok": false, "code": 0, "data": {"error": "network", "message": "Sunucuya ulasilamadi."}}
	return {"ok": code >= 200 and code < 300, "code": code, "data": data}

# ---------- Auth ----------
func register(username: String, email: String, password: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/register",
		{"username": username, "email": email, "password": password}, false)

func login(login_id: String, password: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/login",
		{"login": login_id, "password": password}, false)

func verify_email(email: String, code: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/verify",
		{"email": email, "code": code}, false)

func resend_verification(email: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/resend-verification",
		{"email": email}, false)

func forgot_password(email: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/forgot-password",
		{"email": email}, false)

func verify_reset_code(email: String, code: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/verify-reset-code",
		{"email": email, "code": code}, false)

func reset_password(email: String, code: String, password: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/auth/reset-password",
		{"email": email, "code": code, "password": password}, false)

func me() -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/api/auth/me")

# ---------- Social ----------
func get_profile(username: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/api/social/profile/" + username)

func update_profile(avatar: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_PATCH, "/api/social/profile", {"avatar": avatar})

func search_users(q: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/api/social/users?q=" + q.uri_encode())

func get_leaderboard(sort_by: String = "wins", limit: int = 50) -> Dictionary:
	return await _request(HTTPClient.METHOD_GET,
		"/api/social/leaderboard?sort=" + sort_by.uri_encode() + "&limit=" + str(limit))

func list_friends() -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/api/social/friends")

func list_requests() -> Dictionary:
	return await _request(HTTPClient.METHOD_GET, "/api/social/friends/requests")

func send_friend_request(username: String) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/social/friends/request", {"username": username})

func respond_request(request_id: int, accept: bool) -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/social/friends/respond",
		{"requestId": request_id, "accept": accept})

func remove_friend(friend_id: int) -> Dictionary:
	return await _request(HTTPClient.METHOD_DELETE, "/api/social/friends/" + str(friend_id))

func invite_to_game(friend_id: int, map_id: String = "classic") -> Dictionary:
	return await _request(HTTPClient.METHOD_POST, "/api/social/invite", {"friendId": friend_id, "map": map_id})
