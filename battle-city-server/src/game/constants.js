// Shared gameplay constants. The Godot client mirrors these values.

import { readFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));

// Player tuning is edited in the Godot Player.tscn scene and exported here.
// Restart the server after saving to apply changes.
function loadPlayerConfig() {
  const file = join(__dirname, 'player-config.json');
  try {
    if (existsSync(file)) return JSON.parse(readFileSync(file, 'utf8'));
  } catch (err) {
    console.warn('[constants] player-config.json okunamadi:', err.message);
  }
  return {};
}
const PC = loadPlayerConfig();

export const TILE = 32; // pixel size of one map tile
export const GRID_W = 20; // tiles
export const GRID_H = 20; // tiles
export const WORLD_W = TILE * GRID_W; // 640
export const WORLD_H = TILE * GRID_H; // 640   

export const TANK_SIZE = 26; // collision box (square)
export const TANK_SPEED = PC.speed ?? 120; // pixels per second
export const BULLET_SIZE = 8;
export const BULLET_SPEED = PC.bulletSpeed ?? 300; // pixels per second
export const FIRE_COOLDOWN = PC.fireCooldown ?? 0.35; // seconds between shots
export const BULLET_LIFETIME = PC.bulletLifetime ?? 3.0; // seconds
export const TANK_MAX_HP = PC.maxHp ?? 3;
export const RESPAWN_TIME = PC.respawnTime ?? 3.0; // seconds

export const DIR = {
  UP: 0,
  RIGHT: 1,
  DOWN: 2,
  LEFT: 3,
};

// dx/dy unit vectors indexed by direction
export const DIR_VEC = [
  { x: 0, y: -1 }, // up
  { x: 1, y: 0 }, // right
  { x: 0, y: 1 }, // down
  { x: -1, y: 0 }, // left
];

// Tile types
export const TILE_EMPTY = 0;
export const TILE_BRICK = 1; // destructible
export const TILE_STEEL = 2; // indestructible

export const TEAM_COLORS = ['green', 'yellow', 'red', 'blue'];

// Power-ups
export const PICKUP_INTERVAL = 8.0; // seconds between spawns
export const PICKUP_MAX = 3; // simultaneous pickups on the field

// Match rules
export const MATCH_SIZE = 2; // players required to start a match
export const WIN_KILLS = 3; // first player to reach this many kills wins
export const COUNTDOWN_SECS = 3; // countdown before a match starts
export const ROOM_CAPACITY = MATCH_SIZE; // a match room is full at MATCH_SIZE players
