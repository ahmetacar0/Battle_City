// Battle City — load-test bot swarm + live radar dashboard.
//
// What it does:
//   1. Opens N WebSocket clients ("bots") against the real game server, exactly
//      like the Godot client would (connect with a JWT, {t:'join'}, then stream
//      {t:'input'}). The server's matchmaking auto-pairs them into 1v1 rooms, so
//      N bots => N/2 live matches.
//   2. Aggregates every room's state (each bot only sees its own room, but the
//      swarm sees them all) and serves a browser dashboard that draws all matches
//      live on one screen — no 60 game windows, no GPU load.
//
// It does NOT modify the server. Bots use minted JWTs (same secret as the server)
// so no database accounts are required.
//
// Usage (from battle-city-server/):
//   node scripts/loadtest/botswarm.js                 # 60 bots vs localhost
//   node scripts/loadtest/botswarm.js --bots 100
//   node scripts/loadtest/botswarm.js --url ws://18.196.130.248:8080/game
//   node scripts/loadtest/botswarm.js --map deathmatch --dash-port 8090
//
// Then open the dashboard URL it prints (default http://localhost:8090).

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocket, WebSocketServer } from 'ws';
import jwt from 'jsonwebtoken';
import { config } from '../../src/config.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

// ---------------- CLI options ----------------
function opt(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback;
}

const BOTS = Number(opt('bots', 60));
const MAP = String(opt('map', 'classic'));
const URL = String(opt('url', `ws://localhost:${config.port}/game`));
const DASH_PORT = Number(opt('dash-port', 8090));
const INPUT_HZ = Number(opt('rate', 12)); // input messages per bot per second
const CONNECT_STAGGER_MS = Number(opt('stagger', 40)); // delay between bot connects
let MODE = String(opt('mode', 'random')); // 'random' | 'mirror'

// The bot tokens must be signed with the SAME secret the target server verifies
// with. Locally that's the local .env; for a remote AWS server pass --secret
// "<that server's JWT_SECRET>" (or set env JWT_SECRET before running).
const SECRET = String(opt('secret', config.jwt.secret));
const EXPIRES = config.jwt.expiresIn;

// ---------------- Shared world state (all rooms) ----------------
/** roomId -> { map, bases, tanks, bullets, state, updated } */
const roomState = new Map();
let mapsDirty = true;

// Global "master" input used in mirror mode (driven from the dashboard keyboard).
const master = { dir: -1, fire: false };

const metrics = {
  bots: BOTS,
  connected: 0,
  joined: 0,
  playingRooms: 0,
  stateMsgsPerSec: 0,
  kbPerSec: 0,
  avgPing: 0,
};
let stateMsgCounter = 0;
let byteCounter = 0;
const pingSamples = [];

// ---------------- Bots ----------------
class Bot {
  constructor(index) {
    this.index = index;
    this.name = `loadbot_${index}`;
    this.token = jwt.sign({ sub: this.name, username: this.name }, SECRET, { expiresIn: EXPIRES });
    this.netId = null;
    this.roomId = null;
    this.playing = false;
    this.dir = Math.floor(Math.random() * 4);
    this.nextRepick = 0;
    this.ws = null;
    this.connect();
  }

  connect() {
    const ws = new WebSocket(`${URL}?token=${encodeURIComponent(this.token)}`);
    this.ws = ws;
    ws.on('open', () => {
      metrics.connected++;
      this.send({ t: 'join', map: MAP });
      this.pingTimer = setInterval(() => this.send({ t: 'ping', ts: Date.now() }), 2000);
    });
    ws.on('message', (raw) => {
      byteCounter += raw.length;
      let msg;
      try {
        msg = JSON.parse(raw.toString());
      } catch {
        return;
      }
      this.onMessage(msg);
    });
    ws.on('close', () => {
      clearInterval(this.pingTimer);
      this.playing = false;
      // Reconnect after a short delay so the swarm self-heals during a long test.
      setTimeout(() => this.connect(), 1000 + Math.random() * 1000);
    });
    ws.on('error', () => {}); // 'close' handles recovery
  }

  onMessage(msg) {
    switch (msg.t) {
      case 'welcome':
        this.netId = msg.id;
        this.roomId = msg.room;
        this.joined = true;
        metrics.joined = countJoined();
        upsertRoom(this.roomId, { map: msg.map, bases: msg.bases });
        break;
      case 'map':
        if (this.roomId) upsertRoom(this.roomId, { map: msg.map, bases: msg.bases });
        break;
      case 'match_start':
        this.playing = true;
        break;
      case 'state':
        if (this.roomId) {
          const r = roomState.get(this.roomId);
          if (r) {
            r.tanks = msg.tanks;
            r.bullets = msg.bullets;
            r.bases = msg.bases;
            r.state = msg.state;
            r.updated = Date.now();
          }
          if (msg.state === 'playing') this.playing = true;
          stateMsgCounter++;
        }
        break;
      case 'gameover':
        // Requeue for another match so the load stays continuous.
        this.playing = false;
        this.requeue();
        break;
      case 'pong':
        if (typeof msg.ts === 'number') pingSamples.push(Date.now() - msg.ts);
        break;
    }
  }

  requeue() {
    this.send({ t: 'leave' });
    this.joined = false;
    setTimeout(() => this.send({ t: 'join', map: MAP }), 300 + Math.random() * 700);
  }

  tickInput(now) {
    if (!this.playing || !this.ws || this.ws.readyState !== WebSocket.OPEN) return;
    let dir;
    let fire;
    if (MODE === 'mirror') {
      dir = master.dir;
      fire = master.fire;
    } else {
      if (now >= this.nextRepick) {
        this.dir = Math.random() < 0.15 ? -1 : Math.floor(Math.random() * 4);
        this.nextRepick = now + 400 + Math.random() * 1200;
      }
      dir = this.dir;
      fire = Math.random() < 0.35;
    }
    this.send({ t: 'input', dir, moving: dir >= 0, fire });
  }

  send(obj) {
    if (this.ws && this.ws.readyState === WebSocket.OPEN) this.ws.send(JSON.stringify(obj));
  }
}

function countJoined() {
  let n = 0;
  for (const b of bots) if (b.joined) n++;
  return n;
}

function upsertRoom(roomId, patch) {
  const cur = roomState.get(roomId) || {
    map: null,
    bases: [],
    tanks: [],
    bullets: [],
    state: 'waiting',
    updated: 0,
  };
  Object.assign(cur, patch);
  roomState.set(roomId, cur);
  if (patch.map) mapsDirty = true;
}

// ---------------- Spawn the swarm ----------------
const bots = [];
console.log(`[loadtest] starting ${BOTS} bots -> ${URL} (map=${MAP}, mode=${MODE})`);
for (let i = 0; i < BOTS; i++) {
  setTimeout(() => bots.push(new Bot(i)), i * CONNECT_STAGGER_MS);
}

// Input loop for all bots.
setInterval(() => {
  const now = Date.now();
  for (const b of bots) b.tickInput(now);
}, 1000 / INPUT_HZ);

// Metrics aggregation once per second.
setInterval(() => {
  metrics.stateMsgsPerSec = stateMsgCounter;
  metrics.kbPerSec = Math.round(byteCounter / 1024);
  stateMsgCounter = 0;
  byteCounter = 0;
  metrics.joined = countJoined();
  let playing = 0;
  for (const r of roomState.values()) if (r.state === 'playing' || r.state === 'countdown') playing++;
  metrics.playingRooms = playing;
  if (pingSamples.length) {
    metrics.avgPing = Math.round(pingSamples.reduce((a, b) => a + b, 0) / pingSamples.length);
    pingSamples.length = 0;
  }
  console.log(
    `[loadtest] connected=${metrics.connected} joined=${metrics.joined} ` +
      `rooms(active)=${metrics.playingRooms} state/s=${metrics.stateMsgsPerSec} ` +
      `in=${metrics.kbPerSec}KB/s ping=${metrics.avgPing}ms mode=${MODE}`,
  );
}, 1000);

// ---------------- Dashboard (HTTP + WebSocket) ----------------
const html = fs.readFileSync(path.join(__dirname, 'dashboard.html'), 'utf8');
const server = http.createServer((req, res) => {
  if (req.url === '/' || req.url.startsWith('/index')) {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(html);
  } else {
    res.writeHead(404);
    res.end('not found');
  }
});

const dashWss = new WebSocketServer({ server, path: '/live' });
dashWss.on('connection', (ws) => {
  sendMaps(ws);
  ws.on('message', (raw) => {
    let m;
    try {
      m = JSON.parse(raw.toString());
    } catch {
      return;
    }
    if (m.cmd === 'input') {
      master.dir = Number.isInteger(m.dir) ? m.dir : -1;
      master.fire = !!m.fire;
    } else if (m.cmd === 'mode') {
      MODE = m.mode === 'mirror' ? 'mirror' : 'random';
    }
  });
});

function mapsPayload() {
  const maps = {};
  for (const [id, r] of roomState) if (r.map) maps[id] = r.map;
  return JSON.stringify({ type: 'maps', world: 640, maps });
}
function sendMaps(ws) {
  if (ws.readyState === WebSocket.OPEN) ws.send(mapsPayload());
}

// Push dynamic world (tanks/bullets) to browsers ~15x/sec.
setInterval(() => {
  if (dashWss.clients.size === 0) return;
  if (mapsDirty) {
    const mp = mapsPayload();
    for (const ws of dashWss.clients) if (ws.readyState === WebSocket.OPEN) ws.send(mp);
    mapsDirty = false;
  }
  const rooms = [];
  for (const [id, r] of roomState) {
    rooms.push({ id, state: r.state, tanks: r.tanks, bullets: r.bullets, bases: r.bases });
  }
  const payload = JSON.stringify({ type: 'world', rooms, metrics, mode: MODE });
  for (const ws of dashWss.clients) if (ws.readyState === WebSocket.OPEN) ws.send(payload);
}, 1000 / 15);

server.listen(DASH_PORT, () => {
  console.log(`[loadtest] dashboard ready  ->  http://localhost:${DASH_PORT}`);
  console.log('[loadtest] open it in a browser to watch all matches live.');
});

process.on('SIGINT', () => {
  console.log('\n[loadtest] shutting down...');
  for (const b of bots) if (b.ws) b.ws.close();
  server.close();
  process.exit(0);
});
