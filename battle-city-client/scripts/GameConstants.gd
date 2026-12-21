class_name GameConstants
extends RefCounted

# Mirror of battle-city-server/src/game/constants.js
const TILE := 32
const GRID_W := 20
const GRID_H := 20
const WORLD_W := TILE * GRID_W # 640
const WORLD_H := TILE * GRID_H # 640

const TANK_SIZE := 26
const BULLET_SIZE := 8

const CAMERA_ZOOM := 2.7

const TILE_EMPTY := 0
const TILE_BRICK := 1
const TILE_STEEL := 2

enum Dir { UP, RIGHT, DOWN, LEFT }

# radians for each direction (0 = up)
const DIR_ANGLE := [0.0, PI / 2.0, PI, -PI / 2.0]

const COLORS := {
	"green": Color(0.30, 0.80, 0.35),
	"yellow": Color(0.95, 0.80, 0.20),
	"red": Color(0.85, 0.25, 0.25),
	"blue": Color(0.30, 0.55, 0.90),
}
