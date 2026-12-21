import {
  DIR,
  DIR_VEC,
  TANK_SIZE,
  TANK_SPEED,
  TANK_MAX_HP,
  BULLET_SPEED,
  BULLET_LIFETIME,
  FIRE_COOLDOWN,
} from './constants.js';

let bulletSeq = 1;

export class Tank {
  constructor({ id, userId, name, color, x, y, spawnSlot = 0 }) {
    this.id = id; // network id (string)
    this.userId = userId; // db user id
    this.name = name;
    this.color = color;
    this.x = x;
    this.y = y;
    this.spawnSlot = spawnSlot;
    this.dir = DIR.UP;
    this.hp = TANK_MAX_HP;
    this.alive = true;
    this.kills = 0;
    this.deaths = 0;
    this.fireTimer = 0; // seconds until can fire again
    this.respawnTimer = 0;

    // current input
    this.input = { dir: -1, moving: false, fire: false };
  }

  setInput(dir, moving, fire) {
    this.input.dir = dir;
    this.input.moving = moving;
    this.input.fire = fire;
  }

  serialize() {
    return {
      id: this.id,
      name: this.name,
      color: this.color,
      x: Math.round(this.x * 100) / 100,
      y: Math.round(this.y * 100) / 100,
      dir: this.dir,
      hp: this.hp,
      alive: this.alive,
      kills: this.kills,
      deaths: this.deaths,
    };
  }
}

export function tankHalf() {
  return TANK_SIZE / 2;
}

export class Bullet {
  constructor({ ownerId, x, y, dir }) {
    this.id = `b${bulletSeq++}`;
    this.ownerId = ownerId;
    this.x = x;
    this.y = y;
    this.dir = dir;
    this.life = BULLET_LIFETIME;
    this.dead = false;
  }

  serialize() {
    return {
      id: this.id,
      owner: this.ownerId,
      x: Math.round(this.x * 100) / 100,
      y: Math.round(this.y * 100) / 100,
      dir: this.dir,
    };
  }
}

export function spawnBullet(tank) {
  const v = DIR_VEC[tank.dir];
  // Emerge right at the barrel tip (front edge of the hull), not ahead of it.
  const offset = TANK_SIZE / 2 + 1;
  return new Bullet({
    ownerId: tank.id,
    x: tank.x + v.x * offset,
    y: tank.y + v.y * offset,
    dir: tank.dir,
  });
}

export { TANK_SPEED, BULLET_SPEED, FIRE_COOLDOWN, BULLET_LIFETIME };
