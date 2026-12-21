@tool
@warning_ignore("unused_variable")
extends TileMapLayer
# Edit-time map design surface. Paint bricks (source 0) / steel (source 1)
# right here in Game.tscn using Godot's TileMap tools, then use the Inspector
# buttons to sync the layout to the server's shared map file.
# At runtime Arena.gd repopulates this layer from the authoritative server map.

@export var server_map_id: String = "classic.txt"

@export_tool_button("Save to Server") var save_to_server_btn: Callable = _export_to_server
@export_tool_button("Load from Server") var load_from_server_btn: Callable = _load_from_server

func _server_map_path() -> String:
	var proj := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var root := proj.get_base_dir()
	return root.path_join("battle-city-server/src/game/maps/%s" % server_map_id)

func _to_ascii() -> String:
	var lines: PackedStringArray = []
	for y in range(GameConstants.GRID_H):
		var s := ""
		for x in range(GameConstants.GRID_W):
			var sid := get_cell_source_id(Vector2i(x, y))
			if sid == 0:
				s += "B"
			elif sid == 1:
				s += "S"
			else:
				s += "."
		lines.append(s)
	return "\n".join(lines) + "\n"

func _export_to_server() -> void:
	var path := _server_map_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Harita kaydedilemedi. Yol: %s" % path)
		return
	f.store_string(_to_ascii())
	f.close()
	print("[map] Harita sunucuya kaydedildi -> ", path, "  (sunucuyu yeniden baslat)")

func _load_from_server() -> void:
	var path := _server_map_path()
	if not FileAccess.file_exists(path):
		push_warning("Harita dosyasi bulunamadi: %s" % path)
		return
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var rows: PackedStringArray = text.replace("\r", "").split("\n")
	clear()
	for y in range(GameConstants.GRID_H):
		var row := rows[y] if y < rows.size() else ""
		for x in range(GameConstants.GRID_W):
			var c := row[x] if x < row.length() else "."
			if c == "B":
				set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			elif c == "S":
				set_cell(Vector2i(x, y), 1, Vector2i(0, 0))
	print("[map] Sunucu haritasi yuklendi <- ", path)
