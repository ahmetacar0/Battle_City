// Human-readable live logs for AWS terminal / pm2 logs.

function timestamp() {
  return new Date().toISOString().replace('T', ' ').slice(0, 19);
}

function write(category, message) {
  console.log(`[${timestamp()}] [${category}] ${message}`);
}

function playerNames(tanks) {
  return [...tanks.values()].map((t) => t.name);
}

export const gameLog = {
  lobbyConnected(username, netId) {
    write('LOBBY', `Player connected: "${username}" (${netId})`);
  },

  lobbyDisconnected(username, netId, wasInMatch) {
    const where = wasInMatch ? 'left match' : 'left lobby';
    write('LOBBY', `Player disconnected: "${username}" (${netId}) — ${where}`);
  },

  joinMatchmaking(username, netId, roomId) {
    write('MATCH', `"${username}" joined matchmaking queue -> room "${roomId}" (${netId})`);
  },

  leaveMatch(username, netId, roomId) {
    write('MATCH', `"${username}" left match in room "${roomId}" (${netId})`);
  },

  newRoom(roomId) {
    write('ROOM', `New room created: "${roomId}"`);
  },

  waiting(roomId, have, need, names) {
    write(
      'MATCH',
      `Room "${roomId}": waiting for opponent (${have}/${need}) — current: [${names.join(', ') || 'empty'}]`,
    );
  },

  playersMatched(roomId, names) {
    write('MATCH', `Room "${roomId}": players matched — ${names.join(' vs ')}`);
  },

  countdown(roomId, seconds, names) {
    write('MATCH', `Room "${roomId}": countdown ${seconds}s — ${names.join(' vs ')}`);
  },

  matchStarted(roomId, names, winKills) {
    write(
      'MATCH',
      `Room "${roomId}": GAME STARTED — ${names.join(' vs ')} (first to ${winKills} kills wins)`,
    );
  },

  kill(roomId, killerName, victimName, killerKills, winKills) {
    write(
      'COMBAT',
      `Room "${roomId}": "${killerName}" eliminated "${victimName}" (${killerKills}/${winKills} kills)`,
    );
  },

  matchEnded(roomId, winnerName, loserName, scores, { walkover = false } = {}) {
    const scoreLine = scores.map((s) => `${s.name}: ${s.kills}K/${s.deaths}D`).join(', ');
    if (walkover) {
      write(
        'RESULT',
        `Room "${roomId}": "${winnerName}" wins by walkover (opponent left) — ${scoreLine}`,
      );
      return;
    }
    write(
      'RESULT',
      `Room "${roomId}": "${winnerName}" defeated "${loserName}" — ${scoreLine}`,
    );
  },

  playerLeftMidMatch(roomId, name, remainingName) {
    if (remainingName) {
      write('MATCH', `Room "${roomId}": "${name}" left during match — "${remainingName}" stays`);
    } else {
      write('MATCH', `Room "${roomId}": "${name}" left — room now empty`);
    }
  },

  rematchOffer(roomId, fromName, toName) {
    write('REMATCH', `Room "${roomId}": "${fromName}" sent rematch invite to "${toName}"`);
  },

  rematchAccepted(roomId, names) {
    write('REMATCH', `Room "${roomId}": rematch accepted — ${names.join(' vs ')}`);
  },

  rematchDeclined(roomId, fromName, reason) {
    write('REMATCH', `Room "${roomId}": rematch declined by "${fromName}" (${reason})`);
  },

  write,

  playerNames,
};
