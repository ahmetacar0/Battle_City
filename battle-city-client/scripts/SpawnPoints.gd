@tool
extends Node2D
# Edit-time player spawn markers. Drag the "Spawn*" Marker2D children to set
# where each player (by slot order) spawns, then use the Inspector buttons to
# save them to the server. Marker positions are in arena/world pixels (0..640).
# At runtime the server is authoritative and reads the saved spawns file.

@export var server_map_id: String = "classic"

@export_tool_button("Save Spawns to Server") var save_btn: Callable = _save_to_server
@export_tool_button("Load Spawns from Server") var load_btn: Callable = _load_from_server

func _spawns_path() -> String:
	var proj := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var root := proj.get_base_dir()
	return root.path_join("battle-city-server/src/game/maps/%s.spawns.json" % server_map_id)

# Markers sorted by name so slot 0 = "Spawn0", slot 1 = "Spawn1", ...
func _markers() -> Array:
	var arr: Array = []
	for c in get_children():
		if c is Marker2D:
			arr.append(c)
	arr.sort_custom(func(a, b): return String(a.name) < String(b.name))
	return arr

func _save_to_server() -> void:
	var data: Array = []
	for m in _markers():
		data.append({"x": m.position.x, "y": m.position.y})
	var path := _spawns_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Spawn kaydedilemedi. Yol: %s" % path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	print("[spawn] Spawn noktalari kaydedildi -> ", path, "  (sunucuyu yeniden baslat)")

func _load_from_server() -> void:
	var path := _spawns_path()
	if not FileAccess.file_exists(path):
		push_warning("Spawn dosyasi bulunamadi: %s" % path)
		return
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_ARRAY:
		return
	var markers := _markers()
	for i in range(min(markers.size(), data.size())):
		var s = data[i]
		markers[i].position = Vector2(float(s.get("x", 0)), float(s.get("y", 0)))
	print("[spawn] Spawn noktalari yuklendi <- ", path)
