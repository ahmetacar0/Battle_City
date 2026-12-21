@tool
class_name Eagle
extends Node2D

## Place on the arena at the center of the 2-tile eagle base opening.

@export var facing: String = "up": # "up" for top base, "down" for bottom base
	set(value):
		facing = value
		_apply_visual()

@export var display_size: float = 16.0 ## Target size in pixels (2 tiles on 8px grid).

@onready var _sprite: Sprite2D = $Sprite2D


func _enter_tree() -> void:
	_apply_visual()


func _ready() -> void:
	_apply_visual()


func _apply_visual() -> void:
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	var h := float(sprite.texture.get_height())
	if h > 0.0:
		sprite.scale = Vector2.ONE * (display_size / h)
	sprite.flip_v = facing == "down"
	sprite.z_index = 2
	sprite.centered = true
