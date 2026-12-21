extends Node

# Selected play mode from MainMenu -> passed to Net.join and game scene.

const MODES := {
	"classic": {
		"id": "classic",
		"label": "Classic Match",
		"scene": "res://scenes/GameClassic.tscn",
		"map_file": "classic.txt",
	},
	"deathmatch": {
		"id": "deathmatch",
		"label": "Death Match",
		"scene": "res://scenes/GameDeathMatch.tscn",
		"map_file": "deathmatch.txt",
	},
	"modematch": {
		"id": "modematch",
		"label": "Mode Match",
		"scene": "res://scenes/GameModeMatch.tscn",
		"map_file": "modematch.txt",
	},
}

var selected_id: String = "classic"
# Set when joining via a friend invite so both players land in the same room.
var invite_room: String = ""

func select_mode(id: String) -> void:
	if MODES.has(id):
		selected_id = id

# Invite flow: play a specific mode together in a shared private room.
func set_invite(id: String, room: String) -> void:
	select_mode(id)
	invite_room = room

func clear_invite() -> void:
	invite_room = ""

func current() -> Dictionary:
	return MODES.get(selected_id, MODES["classic"])

func map_id() -> String:
	return str(current().get("id", "classic"))

func scene_path() -> String:
	return str(current().get("scene", "res://scenes/GameClassic.tscn"))

func label() -> String:
	return str(current().get("label", "Classic Match"))
