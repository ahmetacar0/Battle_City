// Playable map modes. Client sends `map` id on join; rooms match by id.
// World is 640x640 (TILE 32 * GRID 20). Base/spawn positions are world pixels.

export const MAP_MODES = {
  classic: {
    file: 'classic.txt',
    label: 'Classic Match',
    // No extra health pickups spawn in classic base-defense mode.
    healthPickups: false,
    // Base defense: destroy the enemy eagle to win.
    bases: [
      { slot: 0, x: 320, y: 592 }, // bottom base (player 1 defends)
      { slot: 1, x: 320, y: 48 }, // top base (player 2 defends)
    ],
    // Each player starts in front of their own base.
    spawns: [
      { x: 320, y: 528 }, // slot 0 near bottom base
      { x: 320, y: 112 }, // slot 1 near top base
    ],
  },
  deathmatch: {
    file: 'deathmatch.txt',
    label: 'Death Match',
    // Single life, single round: one hit ends the match.
    healthPickups: false,
    maxHp: 1,
    winKills: 1,
    bases: [],
    spawns: null,
  },
  modematch: {
    file: 'modematch.txt',
    label: 'Mode Match',
    healthPickups: true,
    bases: [],
    spawns: null,
  },
};

export function normalizeMapId(id) {
  return MAP_MODES[id] ? id : 'classic';
}

export function getMapConfig(id) {
  return MAP_MODES[normalizeMapId(id)];
}

export function mapFileFor(id) {
  return getMapConfig(id).file;
}
