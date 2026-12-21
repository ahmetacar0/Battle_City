// Tracks which users are currently connected to the game websocket,
// so we can deliver invites and show online status.

const online = new Map(); // userId -> Set<ws>

export function addPresence(userId, ws) {
  if (!online.has(userId)) online.set(userId, new Set());
  online.get(userId).add(ws);
}

export function removePresence(userId, ws) {
  const set = online.get(userId);
  if (!set) return;
  set.delete(ws);
  if (set.size === 0) online.delete(userId);
}

export function isOnline(userId) {
  return online.has(userId);
}

export function sendToUser(userId, payload) {
  const set = online.get(userId);
  if (!set) return false;
  const data = JSON.stringify(payload);
  let sent = false;
  for (const ws of set) {
    if (ws.readyState === 1) {
      ws.send(data);
      sent = true;
    }
  }
  return sent;
}
