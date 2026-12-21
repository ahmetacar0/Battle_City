// Quick standalone smoke test of the game simulation (no DB / no network).
import { Room } from '../src/game/Room.js';
import { DIR } from '../src/game/constants.js';

const room = new Room('test', 'classic', { onStats: (s) => console.log('stat event', s) });
const a = room.addPlayer('pA', 1, 'Alice');
const b = room.addPlayer('pB', 2, 'Bob');

console.log('spawn A', a.x, a.y, 'spawn B', b.x, b.y);
console.log('state after 2 players:', room.state); // countdown

const dt = 1 / 30;

// Skip the pre-match countdown so the simulation runs.
let guard = 0;
while (room.state !== 'playing' && guard++ < 300) room.update(dt);
console.log('state after countdown:', room.state);

// Alice moves right and fires; Bob stays.
room.setInput('pA', DIR.RIGHT, true, true);
let fired = 0;
let bricksLeft0 = null;
for (let i = 0; i < 120; i++) {
  room.update(dt);
  for (const e of room.events) {
    if (e.e === 'fire') fired++;
    if (e.e === 'hit_wall') console.log('tick', room.tick, 'hit wall brick=', e.brick);
    if (e.e === 'kill') console.log('tick', room.tick, 'KILL', e);
  }
}

// force a pickup spawn + collection test
room.pickupTimer = 0;
room.update(dt);
console.log('pickups after spawn:', room.pickups.length);

const snap = room.snapshot();
console.log('after 120 ticks:');
console.log('  tank A pos', snap.tanks[0].x, snap.tanks[0].y);
console.log('  fire events', fired);
console.log('  bullets alive', snap.bullets.length);
console.log('  pickups in snapshot', snap.pickups.length);
console.log('  map serialize length', room.map.serialize().tiles.length);
console.log('SMOKE OK');
