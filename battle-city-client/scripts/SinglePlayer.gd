extends Control

# Fully client-side single-player Battle City.
# The player defends a base (eagle) against waves of enemy tanks.
#   Win  : destroy KILLS_TO_WIN enemy tanks.
#   Lose : the base is hit, OR the player dies PLAYER_LIVES times.
# Enemy spawn points are the Marker2D children of Arena/EnemySpawns (editable
# from the scene). Three enemy types: fast, tanky (2 hits), heavy (2 damage).

const TILE := 32
const GRID := 20
const WORLD := 640.0
const TANK_SIZE := 26
const HALF := 13.0            # tank half extent
const BASE_HALF := 26.0       # eagle base hit box half extent
const BULLET_SPEED := 450.0
const BULLET_LIFE := 3.0
const DIR_VEC := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]

const KILLS_TO_WIN := 15
const MAX_ENEMIES := 5 
const SPAWN_INTERVAL := 5 
const PLAYER_LIVES := 3
const RESPAWN_DELAY := 2.0

class SimTank:
	var visual: TankVisual
	var pos: Vector2
	var dir: int = 0
	var alive: bool = true
	var hp: int = 1
	var max_hp: int = 1
	var speed: float = 120.0
	var fire_cd: float = 0.5
	var fire_timer: float = 0.0
	var is_enemy: bool = false
	var etype: int = 0
	var damage: int = 1
	var repick: float = 0.0
	var stuck: float = 0.0

class SimBullet:
	var node: Node2D
	var pos: Vector2
	var dir: int = 0
	var from_enemy: bool = false
	var damage: int = 1
	var owner: SimTank
	var life: float = 3.0
	var dead: bool = false

@onready var _arena: Arena = %Arena
@onready var _joystick: Joystick = %Joystick as Joystick
@onready var _fire_btn: Button = %FireBtn
@onready var _overlay: Label = %Overlay
@onready var _hud: Label = %Hud
@onready var _result_layer: Control = %ResultLayer
@onready var _result_title: Label = %ResultTitle
@onready var _result_info: Label = %ResultInfo
@onready var _kill_fast: Label = %KillFast
@onready var _kill_tanky: Label = %KillTanky
@onready var _kill_heavy: Label = %KillHeavy

var _state := "countdown"    # "countdown" | "playing" | "over"
var _countdown := 3.0
var _player: SimTank
var _enemies: Array = []
var _bullets: Array = []
var _bullet_tex: Texture2D
var _rng := RandomNumberGenerator.new()

var _kills := 0
var _kills_by_type := [0, 0, 0]   # [fast, tanky, heavy]
var _lives := PLAYER_LIVES
var _to_spawn := KILLS_TO_WIN
var _spawn_timer := 1.0
var _respawn_timer := 0.0

var _base_alive := true
var _base_pos := Vector2.ZERO
var _player_spawn := Vector2.ZERO
var _enemy_spawns: Array = []
var _firing := false
var _designed_grid: Array = []

func _enter_tree() -> void:
	# Capture the map painted on the Arena/Tiles layer BEFORE Arena._ready()
	# clears it. This lets the map be designed from the scene editor (and saved
	# to the server via the MapDesignLayer inspector buttons) and used at runtime.
	var tiles := get_node_or_null("Arena/Tiles") as TileMapLayer
	if tiles == null:
		return
	var g: Array = []
	var any := false
	for y in range(GRID):
		var row: Array = []
		for x in range(GRID):
			var sid := tiles.get_cell_source_id(Vector2i(x, y))
			var val := 0
			if sid == 0:
				val = 1
			elif sid == 1:
				val = 2
			if val != 0:
				any = true
			row.append(val)
		g.append(row)
	if any:
		_designed_grid = g

func _ready() -> void:
	_rng.randomize()
	if ResourceLoader.exists("res://assets/bullet.svg"):
		_bullet_tex = load("res://assets/bullet.svg")

	_read_scene_points()
	_layout_arena()
	_arena.set_map(_map_dict())

	_spawn_player()
	_update_hud()
	_update_kill_panel()
	_overlay.text = "3"

	%BackBtn.pressed.connect(_to_menu)
	%MenuBtn.pressed.connect(_to_menu)
	%RetryBtn.pressed.connect(func(): get_tree().reload_current_scene())
	_fire_btn.button_down.connect(func(): _firing = true)
	_fire_btn.button_up.connect(func(): _firing = false)

func _read_scene_points() -> void:
	var base := _arena.get_node_or_null("Base") as Node2D
	if base:
		_base_pos = base.position
	var pspawn := _arena.get_node_or_null("PlayerSpawn") as Node2D
	if pspawn:
		_player_spawn = pspawn.position
	var ens := _arena.get_node_or_null("EnemySpawns")
	if ens:
		for m in ens.get_children():
			if m is Marker2D:
				_enemy_spawns.append(m.position)
	if _enemy_spawns.is_empty():
		_enemy_spawns = [Vector2(48, 48), Vector2(320, 48), Vector2(592, 48)]

func _layout_arena() -> void:
	var vp := get_viewport_rect().size
	var world := Vector2(WORLD, WORLD)
	var top := 64.0
	var avail_h := vp.y - top - 16.0
	var sc: float = min(vp.x / world.x, avail_h / world.y)
	var disp := world * sc
	_arena.scale = Vector2(sc, sc)
	_arena.position = Vector2((vp.x - disp.x) / 2.0, top + (avail_h - disp.y) / 2.0 + 8.0)

# ---------------- Map ----------------
# Uses the map painted from the scene editor (captured in _enter_tree) when the
# designer has drawn something; otherwise falls back to the built-in default.
func _map_dict() -> Dictionary:
	var g: Array = _designed_grid if not _designed_grid.is_empty() else _default_grid()
	var lines: PackedStringArray = []
	for y in range(GRID):
		var s := ""
		for x in range(GRID):
			s += str(int(g[y][x]))
		lines.append(s)
	return {"tile": TILE, "width": GRID, "height": GRID, "tiles": "\n".join(lines)}

func _default_grid() -> Array:
	var g: Array = []
	for y in range(GRID):
		var row: Array = []
		for x in range(GRID):
			row.append(0)
		g.append(row)

	# 2x2 steel blocks (indestructible cover)
	for c in [Vector2i(3, 3), Vector2i(15, 3), Vector2i(3, 14), Vector2i(15, 14), Vector2i(9, 9)]:
		_fill(g, c.x, c.y, 2, 2, 2)
	# 2x2 brick clusters
	for c in [Vector2i(6, 6), Vector2i(12, 6), Vector2i(6, 11), Vector2i(12, 11)]:
		_fill(g, c.x, c.y, 2, 2, 1)
	# base protection bricks (base tile is around col 10, row 18)
	for c in [Vector2i(9, 16), Vector2i(10, 16), Vector2i(11, 16), Vector2i(9, 17), Vector2i(11, 17)]:
		g[c.y][c.x] = 1
	return g

func _fill(g: Array, cx: int, cy: int, w: int, h: int, val: int) -> void:
	for j in range(h):
		for i in range(w):
			var x := cx + i
			var y := cy + j
			if x >= 0 and x < GRID and y >= 0 and y < GRID:
				g[y][x] = val

# ---------------- Spawning ----------------
func _spawn_player() -> void:
	var avatar := str(Session.user.get("avatar", "tank_green"))
	var color := avatar.trim_prefix("tank_") if avatar.begins_with("tank_") else "green"
	_player = SimTank.new()
	_player.pos = _player_spawn
	_player.dir = 0
	_player.hp = 3
	_player.max_hp = 3
	_player.speed = 120.0
	_player.fire_cd = 0.35
	_player.is_enemy = false
	_player.damage = 1
	_player.visual = _make_visual(color, true)
	_player.visual.position = _player.pos

func _enemy_stats(etype: int) -> Dictionary:
	match etype:
		0: # fast
			return {"color": "yellow", "speed": 80.0, "hp": 1, "dmg": 1, "fire": 0.9}
		1: # tanky - needs 2 hits
			return {"color": "blue", "speed": 60.0, "hp": 2, "dmg": 1, "fire": 1.2}
		_: # heavy hitter - 2 damage
			return {"color": "red", "speed": 70.0, "hp": 1, "dmg": 2, "fire": 1.0}

func _maybe_spawn(dt: float) -> void:
	if _to_spawn <= 0:
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	if _enemies.size() >= MAX_ENEMIES:
		return
	var spots := _enemy_spawns.duplicate()
	spots.shuffle()
	for sp in spots:
		if _can_place(sp, null):
			_spawn_enemy(sp)
			_spawn_timer = SPAWN_INTERVAL
			return

func _spawn_enemy(pos: Vector2) -> void:
	var etype := _rng.randi() % 3
	var st := _enemy_stats(etype)
	var e := SimTank.new()
	e.is_enemy = true
	e.etype = etype
	e.pos = pos
	e.dir = 2
	e.speed = float(st["speed"])
	e.hp = int(st["hp"])
	e.max_hp = int(st["hp"])
	e.damage = int(st["dmg"])
	e.fire_cd = float(st["fire"])
	e.fire_timer = _rng.randf_range(0.3, 1.0)
	e.repick = _rng.randf_range(0.3, 1.0)
	e.visual = _make_visual(str(st["color"]), false)
	e.visual.position = pos
	_enemies.append(e)
	_to_spawn -= 1

func _make_visual(color_name: String, mine: bool) -> TankVisual:
	var v := TankVisual.new()
	v.setup(color_name, "", mine, false)
	_arena.add_child(v)
	return v

# ---------------- Simulation ----------------
func _physics_process(dt: float) -> void:
	match _state:
		"countdown":
			_countdown -= dt
			var whole := int(ceil(_countdown))
			_overlay.text = str(whole) if whole > 0 else ""
			if _countdown <= 0.0:
				_state = "playing"
				_overlay.text = ""
		"playing":
			_update_player(dt)
			for e in _enemies:
				_update_enemy(e, dt)
			_update_bullets(dt)
			if _state == "playing":
				_maybe_spawn(dt)
				if not _player.alive and _lives > 0:
					_respawn_timer -= dt
					if _respawn_timer <= 0.0:
						_respawn_player()
			_update_visuals()

func _update_player(dt: float) -> void:
	if not _player.alive:
		return
	_player.fire_timer = maxf(0.0, _player.fire_timer - dt)
	var dir := _input_dir()
	if dir >= 0:
		_player.dir = dir
		_move_tank(_player, dt)
	if _input_fire() and _player.fire_timer <= 0.0 and not _has_owner_bullet(_player):
		_player.fire_timer = _player.fire_cd
		_spawn_bullet(_player)

func _update_enemy(e: SimTank, dt: float) -> void:
	if not e.alive:
		return
	e.fire_timer = maxf(0.0, e.fire_timer - dt)
	e.repick -= dt
	var before: Vector2 = e.pos
	var moved := _move_tank(e, dt)
	# Track how long the tank has failed to make progress so it never gets
	# permanently wedged against a wall / another tank.
	if before.distance_to(e.pos) < 0.5:
		e.stuck += dt
	else:
		e.stuck = 0.0
	if e.repick <= 0.0 or not moved or e.stuck > 0.3:
		e.dir = _enemy_pick_dir(e)
		e.repick = _rng.randf_range(0.4, 1.0)
		e.stuck = 0.0
	if e.fire_timer <= 0.0 and not _has_owner_bullet(e) and _enemy_should_fire(e):
		e.fire_timer = e.fire_cd
		_spawn_bullet(e)

func _enemy_target(e: SimTank) -> Vector2:
	# Chase the player when reasonably close, otherwise push toward the base.
	if _player.alive:
		var dp := e.pos.distance_to(_player.pos)
		var db := e.pos.distance_to(_base_pos)
		if dp <= db * 1.15 or _rng.randf() < 0.4:
			return _player.pos
	return _base_pos

func _enemy_pick_dir(e: SimTank) -> int:
	# 12% of the time wander for unpredictability (but still pick an open dir).
	if _rng.randf() < 0.12:
		var opts := [0, 1, 2, 3]
		opts.shuffle()
		for d in opts:
			if _dir_is_open(e, d):
				return d
		return e.dir
	var tgt := _enemy_target(e)
	var dx := tgt.x - e.pos.x
	var dy := tgt.y - e.pos.y
	var horiz := 1 if dx > 0 else 3
	var vert := 2 if dy > 0 else 0
	# Prefer the dominant axis toward the target, then the other axis, then
	# the reverses. Skip directions that are blocked so tanks route around walls.
	var prefs: Array
	if absf(dx) > absf(dy):
		prefs = [horiz, vert, _opp(vert), _opp(horiz)]
	else:
		prefs = [vert, horiz, _opp(horiz), _opp(vert)]
	for d in prefs:
		if d != _opp(e.dir) and _dir_is_open(e, d):
			return d
	# Everything toward the target is blocked; take any open direction.
	for d in prefs:
		if _dir_is_open(e, d):
			return d
	return prefs[0]

func _opp(d: int) -> int:
	return (d + 2) % 4

func _dir_is_open(e: SimTank, d: int) -> bool:
	# Can the tank advance a small step in direction d without being blocked?
	var step: Vector2 = e.pos + DIR_VEC[d] * (HALF + 6.0)
	return _can_place(step, e)

func _enemy_should_fire(e: SimTank) -> bool:
	# Fire eagerly when lined up with the base or the player; otherwise shoot
	# occasionally so tanks don't waste every shot into walls.
	if _aligned_fire(e, _base_pos):
		return true
	if _player.alive and _aligned_fire(e, _player.pos):
		return true
	return _rng.randf() < 0.25

func _aligned_fire(e: SimTank, t: Vector2) -> bool:
	var dv: Vector2 = DIR_VEC[e.dir]
	if dv.x != 0.0:
		return absf(t.y - e.pos.y) < TILE and signf(t.x - e.pos.x) == dv.x
	return absf(t.x - e.pos.x) < TILE and signf(t.y - e.pos.y) == dv.y

func _move_tank(t: SimTank, dt: float) -> bool:
	var v: Vector2 = DIR_VEC[t.dir]
	var np: Vector2 = t.pos + v * t.speed * dt
	if _can_place(np, t):
		t.pos = np
		return true
	var nx := Vector2(np.x, t.pos.y)
	if _can_place(nx, t):
		t.pos = nx
		return true
	var ny := Vector2(t.pos.x, np.y)
	if _can_place(ny, t):
		t.pos = ny
		return true
	return false

func _can_place(p: Vector2, exclude: SimTank) -> bool:
	if p.x - HALF < 0.0 or p.y - HALF < 0.0 or p.x + HALF > WORLD or p.y + HALF > WORLD:
		return false
	if _box_hits_solid(p.x, p.y, HALF):
		return false
	if _player != null and _player != exclude and _player.alive:
		if absf(_player.pos.x - p.x) < TANK_SIZE and absf(_player.pos.y - p.y) < TANK_SIZE:
			return false
	for e in _enemies:
		if e == exclude or not e.alive:
			continue
		if absf(e.pos.x - p.x) < TANK_SIZE and absf(e.pos.y - p.y) < TANK_SIZE:
			return false
	return true

func _tile_at(gx: int, gy: int) -> int:
	if gy < 0 or gy >= _arena.tiles.size():
		return 0
	var row: Array = _arena.tiles[gy]
	if gx < 0 or gx >= row.size():
		return 0
	return int(row[gx])

func _box_hits_solid(x: float, y: float, half: float) -> bool:
	var minx := int((x - half) / TILE)
	var maxx := int((x + half - 0.001) / TILE)
	var miny := int((y - half) / TILE)
	var maxy := int((y + half - 0.001) / TILE)
	for gy in range(miny, maxy + 1):
		for gx in range(minx, maxx + 1):
			var t := _tile_at(gx, gy)
			if t == 1 or t == 2:
				return true
	return false

# ---------------- Bullets ----------------
func _spawn_bullet(t: SimTank) -> void:
	var b := SimBullet.new()
	b.dir = t.dir
	b.from_enemy = t.is_enemy
	b.damage = t.damage if t.is_enemy else 1
	b.owner = t
	b.life = BULLET_LIFE
	b.pos = t.pos + DIR_VEC[t.dir] * (HALF + 4.0)
	b.node = _make_bullet()
	b.node.position = b.pos
	_arena.add_child(b.node)
	_bullets.append(b)
	Audio.play("shoot", -6.0)
	if not t.is_enemy:
		UI.vibrate()

func _has_owner_bullet(t: SimTank) -> bool:
	for b in _bullets:
		if b.owner == t and not b.dead:
			return true
	return false

func _update_bullets(dt: float) -> void:
	for b in _bullets:
		if b.dead:
			continue
		var v: Vector2 = DIR_VEC[b.dir]
		var steps := 2
		for s in range(steps):
			if b.dead:
				break
			b.pos += v * BULLET_SPEED * dt / float(steps)
			if b.pos.x < 0.0 or b.pos.y < 0.0 or b.pos.x > WORLD or b.pos.y > WORLD:
				b.dead = true
				break
			if _bullet_hit_tile(b.pos):
				b.dead = true
				break
			if _base_alive and absf(_base_pos.x - b.pos.x) < BASE_HALF and absf(_base_pos.y - b.pos.y) < BASE_HALF:
				_destroy_base()
				b.dead = true
				break
			if _bullet_hit_tank(b):
				b.dead = true
				break
		b.life -= dt
		if b.life <= 0.0:
			b.dead = true
		if not b.dead:
			b.node.position = b.pos
	var live: Array = []
	for b in _bullets:
		if b.dead:
			b.node.queue_free()
		else:
			live.append(b)
	_bullets = live

func _bullet_hit_tile(p: Vector2) -> bool:
	var gx := int(p.x / TILE)
	var gy := int(p.y / TILE)
	var t := _tile_at(gx, gy)
	if t == 1:
		_arena.remove_brick_world(p.x, p.y)
		Audio.play("hit")
		return true
	elif t == 2:
		return true
	return false

func _bullet_hit_tank(b: SimBullet) -> bool:
	if b.from_enemy:
		if _player.alive and absf(_player.pos.x - b.pos.x) < HALF and absf(_player.pos.y - b.pos.y) < HALF:
			_damage_player(b.damage)
			return true
		return false
	for e in _enemies:
		if not e.alive:
			continue
		if absf(e.pos.x - b.pos.x) < HALF and absf(e.pos.y - b.pos.y) < HALF:
			e.hp -= 1
			Audio.play("hit")
			if e.hp <= 0:
				_kill_enemy(e)
			return true
	return false

func _make_bullet() -> Node2D:
	if _bullet_tex:
		var s := Sprite2D.new()
		s.texture = _bullet_tex
		var w: float = float(s.texture.get_width())
		if w > 0.0:
			s.scale = Vector2.ONE * (8.0 * 1.4 / w)
		return s
	var n := Node2D.new()
	var p := Polygon2D.new()
	var r := 4.0
	p.polygon = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
	p.color = UI.ACCENT
	n.add_child(p)
	return n

# ---------------- Outcomes ----------------
func _kill_enemy(e: SimTank) -> void:
	e.alive = false
	Audio.play("explosion", -3.0)
	if e.visual:
		e.visual.queue_free()
	_enemies.erase(e)
	_kills += 1
	if e.etype >= 0 and e.etype < _kills_by_type.size():
		_kills_by_type[e.etype] += 1
	_update_hud()
	_update_kill_panel()
	if _kills >= KILLS_TO_WIN:
		_end_game(true)

func _damage_player(dmg: int) -> void:
	_player.hp -= dmg
	Audio.play("hit")
	if _player.hp > 0:
		_update_hud()
		return
	_player.alive = false
	if _player.visual:
		_player.visual.visible = false
	Audio.play("explosion", -2.0)
	_lives -= 1
	_update_hud()
	if _lives <= 0:
		_end_game(false)
	else:
		_respawn_timer = RESPAWN_DELAY

func _respawn_player() -> void:
	_player.pos = _player_spawn
	_player.hp = _player.max_hp
	_player.dir = 0
	_player.alive = true
	if _player.visual:
		_player.visual.visible = true
	_update_hud()

func _destroy_base() -> void:
	if not _base_alive:
		return
	_base_alive = false
	Audio.play("explosion", -1.0)
	var base_node := _arena.get_node_or_null("Base") as Node2D
	if base_node:
		base_node.visible = false
	_end_game(false)

func _end_game(won: bool) -> void:
	if _state == "over":
		return
	_state = "over"
	_firing = false
	_overlay.text = ""
	_result_layer.visible = true
	if won:
		_result_title.text = "KAZANDIN!"
		_result_info.text = "%d düşman tankını yok ettin." % KILLS_TO_WIN
	else:
		_result_title.text = "KAYBETTIN"
		_result_info.text = "Öldürme: %d / %d" % [_kills, KILLS_TO_WIN]

# ---------------- Visuals / HUD / input ----------------
func _update_visuals() -> void:
	if _player != null and _player.visual != null:
		_player.visual.position = _player.pos
		_player.visual.visible = _player.alive
		if _player.visual.body:
			_player.visual.body.rotation = GameConstants.DIR_ANGLE[_player.dir]
	for e in _enemies:
		if e.visual != null:
			e.visual.position = e.pos
			if e.visual.body:
				e.visual.body.rotation = GameConstants.DIR_ANGLE[e.dir]

func _update_hud() -> void:
	var hp := _player.hp if _player != null else 0
	_hud.text = "Kills: %d / %d    Lives: %d    HP: %d" % [_kills, KILLS_TO_WIN, _lives, maxi(0, hp)]

func _update_kill_panel() -> void:
	_kill_fast.text = "Yellow: %d" % _kills_by_type[0]
	_kill_tanky.text = "Blue: %d" % _kills_by_type[1]
	_kill_heavy.text = "Red: %d" % _kills_by_type[2]  

func _input_dir() -> int:
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		return 0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		return 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		return 2
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		return 3
	return _joystick.direction_index()

func _input_fire() -> bool:
	return _firing or Input.is_key_pressed(KEY_SPACE)

func _to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
