extends Node
class_name MatchResultStore

# Autoload singleton name in project.godot: MatchResult
# Last match outcome passed from Game -> You_Win / Game_Over scenes.

var data: Dictionary = {}

func set_result(payload: Dictionary) -> void:
	data = payload.duplicate(true)

func clear() -> void:
	data = {}

func won() -> bool:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return false
	return str(data.get("winnerId", "")) == str(net.get("my_id"))
