"""Copy v16 TileMapLayer data and node positions into Game.tscn."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
V16 = ROOT.parent / "battle_city_v16.0" / "Scenes" / "main.tscn"
GAME = ROOT / "battle-city-client" / "scenes" / "Game.tscn"

v16 = V16.read_text(encoding="utf-8")
game = GAME.read_text(encoding="utf-8")

marker = "tile_map_data = PackedByteArray(\""
start = v16.find(marker)
if start < 0:
    raise SystemExit("v16 tile_map_data not found")
end = v16.find('")', start)
if end < 0:
    raise SystemExit("v16 tile_map_data end not found")
tile_data = v16[start + len("tile_map_data = ") : end + 2]

game = re.sub(
    r'\[ext_resource type="TileSet"[^\n]+\n',
    '[ext_resource type="TileSet" path="res://theme/bc_v16_tileset.tres" id="4_tileset"]\n',
    game,
    count=1,
)

tiles_block = (
    '[node name="Tiles" type="TileMapLayer" parent="Arena"]\n'
    "position = Vector2(8, 0)\n"
    f"tile_map_data = {tile_data}\n"
    'tile_set = ExtResource("4_tileset")\n'
    'script = ExtResource("5_mapdesign")\n\n'
)
game = re.sub(
    r'\[node name="Tiles" type="TileMapLayer" parent="Arena"\][^\[]*',
    tiles_block,
    game,
    count=1,
)

camera_block = (
    '[node name="GameCamera" type="Camera2D" parent="Arena"]\n'
    "unique_name_in_owner = true\n"
    "zoom = Vector2(2.7, 2.7)\n"
    'script = ExtResource("9_cam")\n\n'
)
game = re.sub(
    r'\[node name="GameCamera" type="Camera2D" parent="Arena"\][^\[]*',
    camera_block,
    game,
    count=1,
)

game = game.replace("position = Vector2(100, 12)", "position = Vector2(0, -95)")
game = game.replace("position = Vector2(100, 196)", "position = Vector2(0, 97)")

game = re.sub(
    r'\[node name="SpawnP1" parent="Arena" instance=ExtResource\("8_spawn"\)\]\nposition = Vector2\([^\)]+\)',
    '[node name="SpawnP1" parent="Arena" instance=ExtResource("8_spawn")]\nposition = Vector2(-90, -98)',
    game,
)
game = re.sub(
    r'\[node name="SpawnP2" parent="Arena" instance=ExtResource\("8_spawn"\)\]\nposition = Vector2\([^\)]+\)',
    '[node name="SpawnP2" parent="Arena" instance=ExtResource("8_spawn")]\nposition = Vector2(90, 98)',
    game,
)

GAME.write_text(game, encoding="utf-8")
print("patched", GAME)
