extends Control

func _ready() -> void:
	await get_tree().create_timer(0.4).timeout
	await _route()

func _route() -> void:
	if Session.is_logged_in():
		var res: Dictionary = await Api.me()
		if res.ok:
			Session.update_user(res.data.get("user", {}))
			get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
			return
		Session.clear()
	get_tree().change_scene_to_file("res://scenes/Login.tscn")
