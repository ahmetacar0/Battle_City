extends Camera2D

# battle_city_v16.0 main.tscn: Camera2D at origin, fixed zoom 2.7
@export var zoom_level: float = GameConstants.CAMERA_ZOOM

func _ready() -> void:
	position = Vector2.ZERO
	zoom = Vector2(zoom_level, zoom_level)
	make_current()
