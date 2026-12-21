extends Node

# Holds the authenticated session (JWT + user info) and persists it locally.

const SAVE_PATH := "user://session.cfg"

var token: String = ""
var user: Dictionary = {}

func _ready() -> void:
	load_session()

func is_logged_in() -> bool:
	return token != ""

func set_session(new_token: String, new_user: Dictionary) -> void:
	token = new_token
	user = new_user
	save_session()

func update_user(new_user: Dictionary) -> void:
	user = new_user
	save_session()

func clear() -> void:
	token = ""
	user = {}
	var cfg := ConfigFile.new()
	cfg.save(SAVE_PATH)

func save_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "token", token)
	cfg.set_value("auth", "user", user)
	cfg.save(SAVE_PATH)

func load_session() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	token = cfg.get_value("auth", "token", "")
	user = cfg.get_value("auth", "user", {})
