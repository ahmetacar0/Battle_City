import { GameMap } from './GameMap.js';
import {
  Tank,
  spawnBullet,
  TANK_SPEED,
  BULLET_SPEED,
} from './entities.js';
import {
  DIR_VEC,
  TANK_SIZE,
  FIRE_COOLDOWN,
  TILE,
  GRID_W,
  GRID_H,
  WORLD_W,
  WORLD_H,
  RESPAWN_TIME,
  TANK_MAX_HP,
  TEAM_COLORS,
  PICKUP_INTERVAL,
  PICKUP_MAX,
  MATCH_SIZE,
  WIN_KILLS,
  COUNTDOWN_SECS,
} from './constants.js';
import { gameLog } from './gameLog.js';
import { getMapConfig } from './maps.js';

const TANK_HALF = TANK_SIZE / 2;
const BASE_HALF = TILE; // eagle base collision box half-size (2 tiles wide)
let pickupSeq = 1;

// Room states
const WAITING = 'waiting';
const COUNTDOWN = 'countdown';
const PLAYING = 'playing';
const FINISHED = 'finished';

export class Room {
  constructor(id, mapId = 'classic', callbacks = {}) {
    this.id = id;
    this.mapId = mapId;
    this.map = new GameMap(mapId);
    this.bases = this.#buildBases();
    const cfg = getMapConfig(mapId);
    this.healthPickups = cfg.healthPickups !== false;
    this.maxHp = cfg.maxHp ?? TANK_MAX_HP;
    this.winKills = cfg.winKills ?? WIN_KILLS;
    this.tanks = new Map(); // netId -> Tank
    this.bullets = [];
    this.pickups = [];
    this.pickupTimer = PICKUP_INTERVAL;
    this.tick = 0;
    this.events = [];
    this.spawnIndex = 0;

    this.state = WAITING;
    this.countdown = 0;
    this.lastCountdownWhole = -1;
    this.rematchFrom = null; // netId of the player who offered a rematch
    this.outbox = []; // messages to broadcast to everyone in the room

    this.onStats = callbacks.onStats || (() => {});
    this.onResult = callbacks.onResult || (() => {});
  }

  get playerCount() {
    return this.tanks.size;
  }

  #buildBases() {
    const cfg = getMapConfig(this.mapId);
    return (cfg.bases || []).map((b) => ({ slot: b.slot, x: b.x, y: b.y, alive: true }));
  }

  serializeBases() {
    return this.bases.map((b) => ({ slot: b.slot, x: b.x, y: b.y, alive: b.alive }));
  }

  get isJoinable() {
    return this.state === WAITING && this.tanks.size < MATCH_SIZE;
  }

  // Client re-opened Game.tscn while still in this room (e.g. after rematch).
  // Replay map + current match phase so nothing is missed.
  resyncMessages(netId, tickRate) {
    const tank = this.tanks.get(netId);
    const messages = [
      {
        t: 'welcome',
        id: netId,
        room: this.id,
        mapId: this.mapId,
        tickRate,
        map: this.map.serialize(),
        bases: this.serializeBases(),
        you: tank ? tank.serialize() : {},
      },
    ];
    if (this.state === WAITING) {
      messages.push({ t: 'waiting', have: this.tanks.size, need: MATCH_SIZE });
    } else if (this.state === COUNTDOWN) {
      messages.push({ t: 'countdown', secs: Math.max(1, Math.ceil(this.countdown)) });
    } else if (this.state === PLAYING) {
      messages.push({ t: 'match_start', winKills: this.winKills });
    }
    return messages;
  }

  spawnForSlot(slot) {
    return this.map.spawnForSlot(slot);
  }

  addPlayer(netId, userId, name, preferredColor = null) {
    const slot = this.tanks.size;
    const spawn = this.spawnForSlot(slot);
    const color = preferredColor || TEAM_COLORS[slot % TEAM_COLORS.length];
    const tank = new Tank({ id: netId, userId, name, color, x: spawn.x, y: spawn.y, spawnSlot: slot });
    tank.hp = this.maxHp;
    this.tanks.set(netId, tank);
    this.#pushWaiting();
    gameLog.waiting(this.id, this.tanks.size, MATCH_SIZE, gameLog.playerNames(this.tanks));
    this.#maybeStart();
    return tank;
  }

  removePlayer(netId) {
    const wasRequester = this.rematchFrom === netId;
    const leaving = this.tanks.get(netId);
    const leavingName = leaving ? leaving.name : netId;
    this.tanks.delete(netId);
    this.bullets = this.bullets.filter((b) => b.ownerId !== netId);

    if (this.state === PLAYING || this.state === COUNTDOWN) {
      // opponent left -> remaining player wins by walkover
      if (this.tanks.size < MATCH_SIZE) {
        const remaining = [...this.tanks.values()][0];
        gameLog.playerLeftMidMatch(this.id, leavingName, remaining?.name);
        if (remaining) this.#endMatch(remaining, true);
        else this.state = WAITING;
      }
    } else if (this.state === FINISHED) {
      // A player left while a rematch offer was pending.
      if (this.rematchFrom) {
        this.rematchFrom = null;
        const remaining = [...this.tanks.keys()][0];
        if (remaining) {
          if (wasRequester) {
            // the inviter left -> close the offer on the invited player
            this.outbox.push({ t: 'rematch_cancelled', to: remaining });
          } else {
            // the invited player left -> tell the inviter it won't happen
            this.outbox.push({ t: 'rematch_declined', reason: 'left', to: remaining });
          }
        }
      }
      if (this.tanks.size === 0) this.state = WAITING;
    } else if (this.state === WAITING) {
      this.#pushWaiting();
      gameLog.waiting(this.id, this.tanks.size, MATCH_SIZE, gameLog.playerNames(this.tanks));
    }
  }

  setInput(netId, dir, moving, fire) {
    if (this.state !== PLAYING) return;
    const tank = this.tanks.get(netId);
    if (tank) tank.setInput(dir, moving, fire);
  }

  // Player pressed "Rematch": send an invite to the current opponent.
  requestRematch(netId) {
    if (this.state !== FINISHED) return;
    const opponentId = [...this.tanks.keys()].find((id) => id !== netId);
    if (!opponentId) {
      // opponent already left the room
      this.outbox.push({ t: 'rematch_declined', reason: 'left', to: netId });
      return;
    }
    this.rematchFrom = netId;
    const requester = this.tanks.get(netId);
    const opponent = this.tanks.get(opponentId);
    gameLog.rematchOffer(this.id, requester?.name || netId, opponent?.name || opponentId);
    this.outbox.push({
      t: 'rematch_offer',
      from: requester ? requester.name : 'Rakip',
      to: opponentId,
    });
  }

  // Invited player accepted the rematch invite -> start a fresh match.
  acceptRematch(netId) {
    if (this.state !== FINISHED || !this.rematchFrom) return;
    if (netId === this.rematchFrom) return;
    this.rematchFrom = null;
    gameLog.rematchAccepted(this.id, gameLog.playerNames(this.tanks));
    this.#maybeStart(true);
  }

  // Invited player declined -> notify the inviter, stay on the game-over screen.
  declineRematch(netId) {
    if (this.state !== FINISHED || !this.rematchFrom) return;
    if (netId === this.rematchFrom) return;
    const requester = this.rematchFrom;
    this.rematchFrom = null;
    const decliner = this.tanks.get(netId);
    gameLog.rematchDeclined(this.id, decliner?.name || netId, 'declined');
    this.outbox.push({ t: 'rematch_declined', reason: 'declined', to: requester });
  }

  #pushWaiting() {
    if (this.state === WAITING) {
      this.outbox.push({ t: 'waiting', have: this.tanks.size, need: MATCH_SIZE });
    }
  }

  #maybeStart(force = false) {
    if (this.tanks.size < MATCH_SIZE) return;
    if (!force && this.state !== WAITING) return;
    const names = gameLog.playerNames(this.tanks);
    gameLog.playersMatched(this.id, names);
    this.#resetForMatch();
    this.state = COUNTDOWN;
    this.countdown = COUNTDOWN_SECS;
    this.lastCountdownWhole = -1;
    this.rematchFrom = null;
    gameLog.countdown(this.id, COUNTDOWN_SECS, names);
  }

  #resetForMatch() {
    // Fresh map every match so destroyed bricks come back (and any newly
    // saved layout is picked up without a server restart).
    this.map = new GameMap(this.mapId);
    this.bases = this.#buildBases();
    this.outbox.push({ t: 'map', map: this.map.serialize(), bases: this.serializeBases() });
    this.bullets = [];
    this.pickups = [];
    this.pickupTimer = PICKUP_INTERVAL;
    this.spawnIndex = 0;
    for (const tank of this.tanks.values()) {
      const spawn = this.spawnForSlot(tank.spawnSlot);
      tank.x = spawn.x;
      tank.y = spawn.y;
      tank.dir = 0;
      tank.hp = this.maxHp;
      tank.alive = true;
      tank.kills = 0;
      tank.deaths = 0;
      tank.fireTimer = 0;
      tank.respawnTimer = 0;
      tank.setInput(-1, false, false);
    }
  }

  #startPlaying() {
    this.state = PLAYING;
    gameLog.matchStarted(this.id, gameLog.playerNames(this.tanks), this.winKills);
    this.outbox.push({ t: 'match_start', winKills: this.winKills });
  }

  #endMatch(winnerTank, walkover = false) {
    this.state = FINISHED;
    this.bullets = [];
    this.rematchFrom = null;
    const scores = [...this.tanks.values()].map((t) => ({
      id: t.id,
      name: t.name,
      kills: t.kills,
      deaths: t.deaths,
    }));
    this.outbox.push({
      t: 'gameover',
      winnerId: winnerTank ? winnerTank.id : null,
      winnerName: winnerTank ? winnerTank.name : '',
      walkover,
      scores,
    });
    const winnerName = winnerTank?.name || 'unknown';
    const loser = [...this.tanks.values()].find((t) => t.id !== winnerTank?.id);
    gameLog.matchEnded(this.id, winnerName, loser?.name || 'unknown', scores, { walkover });
    // persist wins/losses
    const winnerId = winnerTank ? winnerTank.id : null;
    for (const t of this.tanks.values()) {
      this.onResult({ userId: t.userId, won: t.id === winnerId });
    }
  }

  canPlaceTank(x, y, excludeId) {
    if (x - TANK_HALF < 0 || y - TANK_HALF < 0 || x + TANK_HALF > WORLD_W || y + TANK_HALF > WORLD_H) {
      return false;
    }
    if (this.map.boxHitsSolid(x, y, TANK_HALF)) return false;
    for (const [id, other] of this.tanks) {
      if (id === excludeId || !other.alive) continue;
      if (Math.abs(other.x - x) < TANK_SIZE && Math.abs(other.y - y) < TANK_SIZE) {
        return false;
      }
    }
    return true;
  }

  update(dt) {
    this.tick++;
    this.events = [];

    if (this.state === COUNTDOWN) {
      this.countdown -= dt;
      const whole = Math.ceil(this.countdown);
      if (whole !== this.lastCountdownWhole && whole > 0) {
        this.lastCountdownWhole = whole;
        gameLog.countdown(this.id, whole, gameLog.playerNames(this.tanks));
        this.outbox.push({ t: 'countdown', secs: whole });
      }
      if (this.countdown <= 0) this.#startPlaying();
      return;
    }

    if (this.state !== PLAYING) return;

    // Bullets fired this tick are added AFTER the bullet-move loop so their
    // first broadcast position is exactly at the muzzle (no head-start).
    const newBullets = [];

    // --- Tanks: movement + firing ---
    for (const tank of this.tanks.values()) {
      if (!tank.alive) {
        tank.respawnTimer -= dt;
        if (tank.respawnTimer <= 0) this.#respawn(tank);
        continue;
      }

      tank.fireTimer = Math.max(0, tank.fireTimer - dt);

      const { dir, moving, fire } = tank.input;
      if (dir >= 0) tank.dir = dir;

      if (moving && dir >= 0) {
        const v = DIR_VEC[dir];
        const nx = tank.x + v.x * TANK_SPEED * dt;
        const ny = tank.y + v.y * TANK_SPEED * dt;
        if (this.canPlaceTank(nx, ny, tank.id)) {
          tank.x = nx;
          tank.y = ny;
        } else {
          if (this.canPlaceTank(nx, tank.y, tank.id)) tank.x = nx;
          else if (this.canPlaceTank(tank.x, ny, tank.id)) tank.y = ny;
        }
      }

      // One bullet per tank + a short cooldown so point-blank shots at a wall
      // can't machine-gun through several bricks in a few ticks.
      if (fire && tank.fireTimer <= 0 && !this.bullets.some((b) => b.ownerId === tank.id)) {
        tank.fireTimer = FIRE_COOLDOWN;
        newBullets.push(spawnBullet(tank));
        this.events.push({ e: 'fire', id: tank.id, dir: tank.dir, x: tank.x, y: tank.y });
      }
    }

    // --- Bullets ---
    for (const b of this.bullets) {
      if (b.dead) continue;
      const v = DIR_VEC[b.dir];
      const steps = 2;
      for (let s = 0; s < steps && !b.dead; s++) {
        b.x += (v.x * BULLET_SPEED * dt) / steps;
        b.y += (v.y * BULLET_SPEED * dt) / steps; 

        if (b.x < 0 || b.y < 0 || b.x > WORLD_W || b.y > WORLD_H) {
          b.dead = true;
          break;
        }
        const hit = this.map.bulletHit(b.x, b.y);
        if (hit) {
          this.events.push({ e: 'hit_wall', x: hit.x, y: hit.y, brick: hit.destroyed });
          b.dead = true;
          break;
        }
        if (this.#checkBaseHit(b)) {
          b.dead = true;
          break;
        }
        for (const tank of this.tanks.values()) {
          if (!tank.alive || tank.id === b.ownerId) continue;
          if (Math.abs(tank.x - b.x) < TANK_HALF && Math.abs(tank.y - b.y) < TANK_HALF) {
            this.#damageTank(tank, b.ownerId);
            b.dead = true;
            break;
          }
        }
      }
      b.life -= dt;
      if (b.life <= 0) b.dead = true;
    }
    this.bullets = this.bullets.filter((b) => !b.dead);
    if (newBullets.length) this.bullets.push(...newBullets);

    this.#updatePickups(dt);
  }

  #updatePickups(dt) {
    if (!this.healthPickups) return;
    this.pickupTimer -= dt;
    if (this.pickupTimer <= 0) {
      this.pickupTimer = PICKUP_INTERVAL;
      if (this.pickups.length < PICKUP_MAX && this.tanks.size > 0) {
        const spot = this.#randomEmptyTile();
        if (spot) {
          this.pickups.push({ id: `h${pickupSeq++}`, x: spot.x, y: spot.y, type: 'health' });
        }
      }
    }
    for (const p of this.pickups) {
      for (const tank of this.tanks.values()) {
        if (!tank.alive) continue;
        if (Math.abs(tank.x - p.x) < TANK_HALF + 6 && Math.abs(tank.y - p.y) < TANK_HALF + 6) {
          if (tank.hp < this.maxHp) {
            tank.hp += 1;
            p.taken = true;
            this.events.push({ e: 'pickup', id: tank.id, x: p.x, y: p.y });
          }
        }
      }
    }
    this.pickups = this.pickups.filter((p) => !p.taken);
  }

  #randomEmptyTile() {
    for (let attempt = 0; attempt < 20; attempt++) {
      const gx = 1 + Math.floor(Math.random() * (GRID_W - 2));
      const gy = 1 + Math.floor(Math.random() * (GRID_H - 2));
      if (this.map.isBlocked(gx, gy)) continue;
      const x = gx * TILE + TILE / 2;
      const y = gy * TILE + TILE / 2;
      if (this.map.boxHitsSolid(x, y, TANK_HALF)) continue;
      return { x, y };
    }
    return null;
  }

  // Returns true if the bullet struck a live base (which ends the match).
  #checkBaseHit(b) {
    for (const base of this.bases) {
      if (!base.alive) continue;
      if (Math.abs(base.x - b.x) < BASE_HALF && Math.abs(base.y - b.y) < BASE_HALF) {
        base.alive = false;
        this.events.push({ e: 'base_destroyed', slot: base.slot, x: base.x, y: base.y });
        gameLog.write('BASE', `Room "${this.id}": base of slot ${base.slot} destroyed`);
        // The player who owns the destroyed base loses; the other one wins.
        const winner = [...this.tanks.values()].find((t) => t.spawnSlot !== base.slot);
        this.#endMatch(winner || null);
        return true;
      }
    }
    return false;
  }

  #damageTank(tank, attackerId) {
    tank.hp -= 1;
    this.events.push({ e: 'hit_tank', id: tank.id, x: tank.x, y: tank.y, hp: tank.hp });
    if (tank.hp <= 0) {
      tank.alive = false;
      tank.deaths += 1;
      tank.respawnTimer = RESPAWN_TIME;
      const killer = this.tanks.get(attackerId);
      if (killer && killer !== tank) killer.kills += 1;
      this.events.push({ e: 'kill', victim: tank.id, killer: attackerId });
      this.onStats({ killerId: killer?.userId, victimId: tank.userId });

      if (killer && killer !== tank) {
        gameLog.kill(this.id, killer.name, tank.name, killer.kills, this.winKills);
      }

      if (killer && killer.kills >= this.winKills) {
        this.#endMatch(killer);
      }
    }
  }

  #respawn(tank) {
    const spawn = this.spawnForSlot(tank.spawnSlot);
    tank.x = spawn.x;
    tank.y = spawn.y;
    tank.hp = this.maxHp;
    tank.alive = true;
    tank.fireTimer = 0;
    this.events.push({ e: 'respawn', id: tank.id, x: tank.x, y: tank.y });
  }

  // Should GameServer broadcast the live snapshot this tick?
  get broadcastsState() {
    return this.state === PLAYING || this.state === COUNTDOWN;
  }

  snapshot() {
    return {
      t: 'state',
      tick: this.tick,
      state: this.state,
      tanks: [...this.tanks.values()].map((t) => t.serialize()),
      bullets: this.bullets.map((b) => b.serialize()),
      pickups: this.pickups.map((p) => ({ id: p.id, x: p.x, y: p.y, type: p.type })),
      bases: this.serializeBases(),
      events: this.events,
    };
  }
}
