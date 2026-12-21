@tool
class_name PlayerConfig
extends Resource

# Central place for all player/tank settings.
# Visual fields are used live by the client (TankVisual).
# Gameplay fields are exported to the server (player-config.json) since the
# simulation is server-authoritative.

@export_group("Appearance (Client)")
## If left empty, tank_<color>.svg is used based on team color.
@export var custom_texture: Texture2D
## Tank size multiplier (on top of TANK_SIZE = 26).
@export_range(0.5, 3.0, 0.05) var tank_scale: float = 1.15
## Draw a simple polygon tank instead of the SVG.
@export var use_polygon: bool = false
## Show the player name above the tank.
@export var show_name: bool = true
@export_range(8, 24, 1) var name_font_size: int = 11
## Health indicator (pip) color.
@export var hp_pip_color: Color = Color(0.3, 0.85, 0.4)

@export_group("Gameplay (Server)")
## Tank speed (px/s). Restart the server after saving.
@export_range(40, 400, 5) var speed: float = 120.0
## Delay between shots (s).
@export_range(0.05, 2.0, 0.05) var fire_cooldown: float = 0.35
## Bullet speed (px/s).
@export_range(100, 800, 10) var bullet_speed: float = 300.0
## Maximum health.
@export_range(1, 9, 1) var max_hp: int = 3
## Bullet lifetime (s).
@export_range(0.5, 8.0, 0.5) var bullet_lifetime: float = 3.0
## Respawn time (s).
@export_range(0.5, 10.0, 0.5) var respawn_time: float = 3.0

func to_server_dict() -> Dictionary:
	return {
		"speed": speed,
		"fireCooldown": fire_cooldown,
		"bulletSpeed": bullet_speed,
		"maxHp": max_hp,
		"bulletLifetime": bullet_lifetime,
		"respawnTime": respawn_time,
	}
