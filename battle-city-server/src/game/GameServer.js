import { WebSocketServer } from 'ws';
import { verifyJwt } from '../auth/tokens.js';
import { query } from '../db/pool.js';
import { Room } from './Room.js';
import { config } from '../config.js';
import { addPresence, removePresence } from '../social/presence.js';
import { gameLog } from './gameLog.js';
import { normalizeMapId } from './maps.js';

let netSeq = 1;

export class GameServer {
  constructor(httpServer) {
    this.wss = new WebSocketServer({ server: httpServer, path: '/game' });
    this.rooms = new Map();
    this.tickRate = config.game.tickRate;
    this.#getRoom('main', 'classic'); // ensure at least one room exists

    this.wss.on('connection', (ws, req) => this.#onConnection(ws, req));
    this.#startLoop();
    console.log(`[game] websocket server ready at /game (tick ${this.tickRate}Hz)`);
  }

  #getRoom(id, mapId = 'classic') {
    if (!this.rooms.has(id)) {
      this.rooms.set(
        id,
        new Room(id, normalizeMapId(mapId), {
          onStats: (stats) => this.#persistStats(stats),
          onResult: (r) => this.#persistResult(r),
        }),
      );
    }
    return this.rooms.get(id);
  }

  // Quick-match: waiting room for the same map mode, otherwise create a new one.
  #assignRoom(mapId = 'classic') {
    const id = normalizeMapId(mapId);
    for (const room of this.rooms.values()) {
      if (room.isJoinable && room.mapId === id) return room;
    }
    const roomId = `${id}-${this.rooms.size + 1}`;
    gameLog.newRoom(roomId);
    return this.#getRoom(roomId, id);
  }

  async #persistStats({ killerId, victimId }) {
    try {
      if (killerId) await query('UPDATE users SET kills = kills + 1 WHERE id = $1', [killerId]);
      if (victimId) await query('UPDATE users SET deaths = deaths + 1 WHERE id = $1', [victimId]);
    } catch (err) {
      console.error('[game] stat persist failed', err.message);
    }
  }

  async #persistResult({ userId, won }) {
    if (!userId) return;
    try {
      if (won) await query('UPDATE users SET wins = wins + 1 WHERE id = $1', [userId]);
      else await query('UPDATE users SET losses = losses + 1 WHERE id = $1', [userId]);
    } catch (err) {
      console.error('[game] result persist failed', err.message);
    }
  }

  #onConnection(ws, req) {
    // Authenticate via token query param: ws://host/game?token=JWT
    let user;
    try {
      const url = new URL(req.url, 'http://localhost');
      const token = url.searchParams.get('token');
      const payload = verifyJwt(token);
      user = { id: payload.sub, username: payload.username };
    } catch {
      ws.close(4001, 'unauthorized');
      return;
    }

    const netId = `p${netSeq++}`;
    ws.netId = netId;
    ws.roomId = null; // assigned on join (matchmaking)
    ws.userId = user.id;
    ws.username = user.username;
    ws.joined = false;
    ws.isAlive = true;

    // Connection alone = lobby presence (can receive invites / friend requests).
    // The player only spawns into the arena after sending {t:'join'}.
    addPresence(user.id, ws);
    ws.send(JSON.stringify({ t: 'connected', id: netId }));
    gameLog.lobbyConnected(user.username, netId);

    ws.on('message', (raw) => this.#onMessage(ws, raw));
    ws.on('pong', () => (ws.isAlive = true));
    ws.on('close', () => {
      const r = this.rooms.get(ws.roomId);
      if (r && ws.joined) r.removePlayer(netId);
      removePresence(ws.userId, ws);
      gameLog.lobbyDisconnected(ws.username, netId, ws.joined);
    });
    ws.on('error', () => {});
  }

  // Player's chosen tank color comes from their profile avatar (e.g. tank_red).
  async #colorForUser(userId) {
    try {
      const r = await query('SELECT avatar FROM users WHERE id = $1', [userId]);
      const avatar = r.rows[0]?.avatar;
      if (avatar && avatar.startsWith('tank_')) return avatar.slice(5);
    } catch {
      // fall back to slot color
    }
    return null;
  }

  async #onMessage(ws, raw) {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      return;
    }

    switch (msg.t) {
      case 'ping': {
        // Latency probe: echo the client's timestamp straight back.
        if (ws.readyState === 1) ws.send(JSON.stringify({ t: 'pong', ts: msg.ts }));
        break;
      }
      case 'join': {
        if (ws.joined) {
          const room = this.rooms.get(ws.roomId);
          if (room) {
            for (const payload of room.resyncMessages(ws.netId, this.tickRate)) {
              ws.send(JSON.stringify(payload));
            }
          }
          break;
        }
        const mapId = normalizeMapId(msg.map || 'classic');
        let room;
        if (typeof msg.room === 'string' && msg.room) {
          // Private invite room: both invited players share this id.
          room = this.#getRoom(msg.room, mapId);
          if (!room.isJoinable && !room.tanks.has(ws.netId)) {
            room = this.#assignRoom(mapId);
          }
        } else {
          room = this.#assignRoom(mapId);
        }
        ws.roomId = room.id;
        const color = await this.#colorForUser(ws.userId);
        const tank = room.addPlayer(ws.netId, ws.userId, ws.username, color);
        ws.joined = true;
        gameLog.joinMatchmaking(ws.username, ws.netId, room.id);
        ws.send(
          JSON.stringify({
            t: 'welcome',
            id: ws.netId,
            room: room.id,
            mapId: room.mapId,
            tickRate: this.tickRate,
            map: room.map.serialize(),
            bases: room.serializeBases(),
            you: tank.serialize(),
          }),
        );
        break;
      }
      case 'leave': {
        if (!ws.joined) break;
        const room = this.rooms.get(ws.roomId);
        if (room) {
          gameLog.leaveMatch(ws.username, ws.netId, room.id);
          room.removePlayer(ws.netId);
        }
        ws.joined = false;
        ws.roomId = null;
        break;
      }
      case 'rematch': {
        if (!ws.joined) break;
        const room = this.rooms.get(ws.roomId);
        if (room) room.requestRematch(ws.netId);
        break;
      }
      case 'rematch_accept': {
        if (!ws.joined) break;
        const room = this.rooms.get(ws.roomId);
        if (room) room.acceptRematch(ws.netId);
        break;
      }
      case 'rematch_decline': {
        if (!ws.joined) break;
        const room = this.rooms.get(ws.roomId);
        if (room) room.declineRematch(ws.netId);
        break;
      }
      case 'input': {
        if (!ws.joined) break;
        const room = this.rooms.get(ws.roomId);
        if (!room) break;
        const dir = Number.isInteger(msg.dir) ? msg.dir : -1;
        room.setInput(ws.netId, dir, !!msg.moving, !!msg.fire);
        break;
      }
    }
  }

  #sendToRoom(roomId, payload) {
    for (const client of this.wss.clients) {
      if (client.readyState === 1 && client.roomId === roomId && client.joined) {
        client.send(payload);
      }
    }
  }

  #sendToNet(roomId, netId, payload) {
    for (const client of this.wss.clients) {
      if (client.readyState === 1 && client.roomId === roomId && client.joined && client.netId === netId) {
        client.send(payload);
      }
    }
  }

  #broadcast(room) {
    // Flush queued lifecycle messages. A `to` field targets a single player.
    if (room.outbox.length) {
      for (const m of room.outbox) {
        const to = m.to;
        if (to !== undefined) delete m.to;
        const payload = JSON.stringify(m);
        if (to !== undefined) this.#sendToNet(room.id, to, payload);
        else this.#sendToRoom(room.id, payload);
      }
      room.outbox = [];
    }
    if (room.playerCount === 0 || !room.broadcastsState) return;
    this.#sendToRoom(room.id, JSON.stringify(room.snapshot()));
  }

  #startLoop() {
    const dt = 1 / this.tickRate;
    let last = process.hrtime.bigint();

    this.loop = setInterval(() => {
      const now = process.hrtime.bigint();
      const elapsed = Number(now - last) / 1e9;
      last = now;
      const step = Math.min(elapsed, 0.1); // clamp to avoid spiral of death

      for (const room of this.rooms.values()) {
        room.update(step || dt);
        this.#broadcast(room);
      }
      // reclaim empty spill rooms
      for (const [id, room] of this.rooms) {
        if (id !== 'main' && room.playerCount === 0) this.rooms.delete(id);
      }
    }, 1000 / this.tickRate);

    // Heartbeat to drop dead sockets
    this.heartbeat = setInterval(() => {
      for (const client of this.wss.clients) {
        if (client.isAlive === false) {
          client.terminate();
          continue;
        }
        client.isAlive = false;
        try {
          client.ping();
        } catch {}
      }
    }, 15000);
  }

  stop() {
    clearInterval(this.loop);
    clearInterval(this.heartbeat);
    this.wss.close();
  }
}
