@tool
class_name PlayerSpawnPoint
extends Marker2D

## Fixed spawn slot. Player 0 uses slot 0, player 1 uses slot 1.
@export var slot: int = 0

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_circle(Vector2.ZERO, 7.0, Color(0.25, 0.95, 0.35, 0.85))
	draw_line(Vector2(-12, 0), Vector2(12, 0), Color(1, 1, 1, 0.9), 1.5)
	draw_line(Vector2(0, -12), Vector2(0, 12), Color(1, 1, 1, 0.9), 1.5)
