// End-to-end realtime path test WITHOUT a database.
// Boots the GameServer on a random port, connects a real ws client,
// joins the match, sends input and verifies welcome/state frames.
import http from 'node:http';
import { WebSocket } from 'ws';
import { GameServer } from '../src/game/GameServer.js';
import { signJwt } from '../src/auth/tokens.js';

const server = http.createServer();
const game = new GameServer(server);

server.listen(0, async () => {
  const port = server.address().port;
  const token = signJwt({ sub: 1, username: 'Tester' });
  const ws = new WebSocket(`ws://localhost:${port}/game?token=${token}`);

  const seen = { connected: false, welcome: false, state: 0 };

  ws.on('open', () => ws.send(JSON.stringify({ t: 'join' })));
  ws.on('message', (raw) => {
    const msg = JSON.parse(raw.toString());
    if (msg.t === 'connected') seen.connected = true;
    if (msg.t === 'welcome') {
      seen.welcome = true;
      if (!msg.map || !msg.map.tiles) fail('welcome missing map');
      ws.send(JSON.stringify({ t: 'input', dir: 1, moving: true, fire: true }));
    }
    if (msg.t === 'state') {
      seen.state++;
      if (seen.state >= 10) finish();
    }
  });
  ws.on('error', (e) => fail('ws error ' + e.message));

  function finish() {
    ws.close();
    game.stop();
    server.close();
    console.log('connected:', seen.connected, 'welcome:', seen.welcome, 'state frames:', seen.state);
    if (seen.connected && seen.welcome && seen.state >= 10) {
      console.log('NET SMOKE OK');
      process.exit(0);
    }
    fail('missing expected frames');
  }

  function fail(reason) {
    console.error('NET SMOKE FAIL:', reason);
    try { ws.close(); } catch {}
    game.stop();
    server.close();
    process.exit(1);
  }

  setTimeout(() => fail('timeout'), 5000);
});
