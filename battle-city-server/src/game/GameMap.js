import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import {
  GRID_W,
  GRID_H,
  TILE,
  TANK_SIZE,
  TILE_EMPTY,
  TILE_BRICK,
  TILE_STEEL,
} from './constants.js';
import { mapFileFor, normalizeMapId, getMapConfig } from './maps.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const MAPS_DIR = join(__dirname, 'maps');
const TANK_HALF = TANK_SIZE / 2;

const DEFAULT_LAYOUTS = {
  classic: [
    '....................',
    '.BB..BB....BB..BB...',
    '.BB..BB....BB..BB...',
    '....................',
    '..SS....BBBB....SS..',
    '..SS....BBBB....SS..',
    '....BB........BB....',
    '....BB........BB....',
    '....BB...SS...BB....',
    '.........SS.........',
    '.........SS.........',
    '....BB...SS...BB....',
    '....BB........BB....',
    '....BB........BB....',
    '..SS....BBBB....SS..',
    '..SS....BBBB....SS..',
    '....................',
    '.BB..BB....BB..BB...',
    '.BB..BB....BB..BB...',
    '....................',
  ],
  deathmatch: [
    '....................',
    '.SS..............SS.',
    '.S................S.',
    '....................',
    '....BBBB....BBBB....',
    '....BBBB....BBBB....',
    '....................',
    '..BB..............BB',
    '..BB..............BB',
    '....................',
    '....................',
    '..BB..............BB',
    '..BB..............BB',
    '....................',
    '....BBBB....BBBB....',
    '....BBBB....BBBB....',
    '....................',
    '.S................S.',
    '.SS..............SS.',
    '....................',
  ],
  modematch: [
    '....................',
    '.BBBB..........BBBB.',
    '.B..B..........B..B.',
    '.B..B..........B..B.',
    '....B..........B....',
    '.SSSB..........BSSS.',
    '....B..........B....',
    '.BBBB..SSSS..BBBB...',
    '.B......BB......B...',
    '.B......BB......B...',
    '.B......BB......B...',
    '.BBBBB..SS..BBBBB...',
    '....B..........B....',
    '.SSSB..........BSSS.',
    '....B..........B....',
    '.B..B..........B..B.',
    '.B..B..........B..B.',
    '.BBBB..........BBBB.',
    '....................',
    '....................',
  ],
};

function loadLayout(mapId) {
  const id = normalizeMapId(mapId);
  const file = join(MAPS_DIR, mapFileFor(id));
  try {
    const text = readFileSync(file, 'utf8');
    const rows = text.replace(/\r/g, '').split('\n').filter((line) => line.length > 0);
    if (rows.length >= GRID_H) return rows.slice(0, GRID_H);
  } catch {
    // fall through to embedded default
  }
  return DEFAULT_LAYOUTS[id] || DEFAULT_LAYOUTS.classic;
}

// Optional per-map spawn overrides saved from the Godot editor
// (maps/<id>.spawns.json = [{x, y}, ...] in world pixels).
function loadSpawns(mapId) {
  const id = normalizeMapId(mapId);
  const file = join(MAPS_DIR, `${id}.spawns.json`);
  try {
    const arr = JSON.parse(readFileSync(file, 'utf8'));
    if (Array.isArray(arr) && arr.length) {
      const pts = arr
        .map((s) => ({ x: Number(s.x), y: Number(s.y) }))
        .filter((s) => Number.isFinite(s.x) && Number.isFinite(s.y));
      if (pts.length) return pts;
    }
  } catch {
    // no saved spawns; fall back to config/generic
  }
  return null;
}

export class GameMap {
  constructor(mapId = 'classic') {
    this.mapId = normalizeMapId(mapId);
    this.width = GRID_W;
    this.height = GRID_H;
    this.tiles = this.#parse(loadLayout(this.mapId));
    // Editor-saved spawns take priority, then maps.js config, then generic.
    this.spawnOverrides = loadSpawns(this.mapId) || getMapConfig(this.mapId).spawns || null;
  }

  #parse(layout) {
    const tiles = [];
    for (let y = 0; y < GRID_H; y++) {
      const row = layout[y] || '';
      const line = [];
      for (let x = 0; x < GRID_W; x++) {
        const c = row[x] || '.';
        if (c === 'B') line.push(TILE_BRICK);
        else if (c === 'S') line.push(TILE_STEEL);
        else line.push(TILE_EMPTY);
      }
      tiles.push(line);
    }
    return tiles;
  }

  tileAt(gx, gy) {
    if (gx < 0 || gy < 0 || gx >= this.width || gy >= this.height) return TILE_STEEL;
    return this.tiles[gy][gx];
  }

  isBlocked(gx, gy) {
    return this.tileAt(gx, gy) !== TILE_EMPTY;
  }

  boxHitsSolid(x, y, halfSize) {
    const minGx = Math.floor((x - halfSize) / TILE);
    const maxGx = Math.floor((x + halfSize) / TILE);
    const minGy = Math.floor((y - halfSize) / TILE);
    const maxGy = Math.floor((y + halfSize) / TILE);
    for (let gy = minGy; gy <= maxGy; gy++) {
      for (let gx = minGx; gx <= maxGx; gx++) {
        if (this.isBlocked(gx, gy)) return true;
      }
    }
    return false;
  }

  damageAt(x, y) {
    const gx = Math.floor(x / TILE);
    const gy = Math.floor(y / TILE);
    if (gx < 0 || gy < 0 || gx >= this.width || gy >= this.height) return false;
    if (this.tiles[gy][gx] === TILE_BRICK) {
      this.tiles[gy][gx] = TILE_EMPTY;
      return true;
    }
    return false;
  }

  bulletHit(x, y) {
    const gx = Math.floor(x / TILE);
    const gy = Math.floor(y / TILE);
    const t = this.tileAt(gx, gy);
    if (t === TILE_EMPTY) return null;
    let destroyed = false;
    if (t === TILE_BRICK && gx >= 0 && gy >= 0 && gx < this.width && gy < this.height) {
      this.tiles[gy][gx] = TILE_EMPTY;
      destroyed = true;
    }
    return {
      gx,
      gy,
      destroyed,
      x: gx * TILE + TILE / 2,
      y: gy * TILE + TILE / 2,
    };
  }

  serialize() {
    return {
      mapId: this.mapId,
      width: this.width,
      height: this.height,
      tile: TILE,
      tiles: this.tiles.map((row) => row.join('')).join('\n'),
    };
  }

  spawnPoints() {
    const candidates = [
      { gx: 2, gy: 3 },
      { gx: GRID_W - 3, gy: 3 },
      { gx: 2, gy: GRID_H - 4 },
      { gx: GRID_W - 3, gy: GRID_H - 4 },
      { gx: Math.floor(GRID_W / 2) - 1, gy: 0 },
      { gx: Math.floor(GRID_W / 2), gy: GRID_H - 1 },
      { gx: 0, gy: 3 },
      { gx: GRID_W - 1, gy: GRID_H - 4 },
    ];
    return candidates.map((c) => ({
      x: c.gx * TILE + TILE / 2,
      y: c.gy * TILE + TILE / 2,
    }));
  }

  spawnForSlot(slot) {
    // Fixed per-map spawns take priority (e.g. classic base defense).
    if (this.spawnOverrides && this.spawnOverrides[slot]) {
      const s = this.spawnOverrides[slot];
      if (!this.boxHitsSolid(s.x, s.y, TANK_HALF)) return { x: s.x, y: s.y };
    }
    const points = this.spawnPoints();
    const start = slot % points.length;
    const ordered = [points[start], ...points.slice(0, start), ...points.slice(start + 1)];
    for (const p of ordered) {
      if (!this.boxHitsSolid(p.x, p.y, TANK_HALF)) return { x: p.x, y: p.y };
    }
    for (let gy = 0; gy < GRID_H; gy++) {
      for (let gx = 0; gx < GRID_W; gx++) {
        const x = gx * TILE + TILE / 2;
        const y = gy * TILE + TILE / 2;
        if (!this.boxHitsSolid(x, y, TANK_HALF)) return { x, y };
      }
    }
    return points[0] || { x: TILE * 2, y: TILE * 2 };
  }
}
