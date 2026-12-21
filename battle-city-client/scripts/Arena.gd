class_name Arena
extends Node2D

# Renders the static map (bricks + steel). Tanks/bullets are child nodes
# managed by Game.gd for smooth interpolation.

const TILE_EMPTY := 0
const TILE_BRICK := 1
const TILE_STEEL := 2

var tile := 32
var grid_w := 0
var grid_h := 0
var tiles: Array = [] # tiles[y][x]

@onready var _tilemap: TileMapLayer = get_node_or_null("Tiles")

func _ready() -> void:
	# Start from a clean layer; the authoritative map arrives from the server.
	if _tilemap:
		_tilemap.clear()

func set_map(m: Dictionary) -> void:
	tile = int(m.get("tile", 32))
	grid_w = int(m.get("width", 20))
	grid_h = int(m.get("height", 20))
	tiles.clear()
	var rows: PackedStringArray = str(m.get("tiles", "")).split("\n")
	for y in range(grid_h):
		var line := rows[y] if y < rows.size() else ""
		var row: Array = []
		for x in range(grid_w):
			var ch := line[x] if x < line.length() else "0"
			row.append(int(ch))
		tiles.append(row)
	_populate_tilemap()
	queue_redraw()

func _populate_tilemap() -> void:
	if _tilemap == null:
		return
	_tilemap.clear()
	for y in range(tiles.size()):
		for x in range(tiles[y].size()):
			var t: int = tiles[y][x]
			if t == TILE_BRICK:
				_tilemap.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
			elif t == TILE_STEEL:
				_tilemap.set_cell(Vector2i(x, y), 1, Vector2i(0, 0))

func world_size() -> Vector2:
	return Vector2(grid_w * tile, grid_h * tile)

func remove_brick_world(x: float, y: float) -> void:
	if tiles.is_empty():
		return
	var gx := int(x / tile)
	var gy := int(y / tile)
	if gy < 0 or gy >= tiles.size() or gx < 0 or gx >= tiles[gy].size():
		return
	if tiles[gy][gx] == TILE_BRICK:
		tiles[gy][gx] = TILE_EMPTY
		if _tilemap:
			_tilemap.erase_cell(Vector2i(gx, gy))

func _draw() -> void:
	var ws := world_size()
	# floor
	draw_rect(Rect2(Vector2.ZERO, ws), Color(0.09, 0.10, 0.13), true)
	# subtle grid
	for gx in range(grid_w + 1):
		draw_line(Vector2(gx * tile, 0), Vector2(gx * tile, ws.y), Color(1, 1, 1, 0.03), 1.0)
	for gy in range(grid_h + 1):
		draw_line(Vector2(0, gy * tile), Vector2(ws.x, gy * tile), Color(1, 1, 1, 0.03), 1.0)

	# Bricks / steel are rendered by the "Tiles" TileMapLayer child.
	# border
	draw_rect(Rect2(Vector2.ZERO, ws), Color(UI.ACCENT.r, UI.ACCENT.g, UI.ACCENT.b, 0.5), false, 2.0)
