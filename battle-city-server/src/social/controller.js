import { query } from '../db/pool.js';
import { isOnline, sendToUser } from './presence.js';
import { normalizeMapId } from '../game/maps.js';

const AVATARS = ['tank_green', 'tank_yellow', 'tank_red', 'tank_blue'];

function publicProfile(row) {
  return {
    id: row.id,
    username: row.username,
    avatar: row.avatar,
    wins: row.wins,
    losses: row.losses,
    kills: row.kills,
    deaths: row.deaths,
    createdAt: row.created_at,
  };
}

export async function getProfile(req, res) {
  const { username } = req.params;
  const result = await query('SELECT * FROM users WHERE username = $1', [username]);
  const user = result.rows[0];
  if (!user) return res.status(404).json({ error: 'not_found' });
  return res.json({ profile: { ...publicProfile(user), online: isOnline(user.id) } });
}

export async function updateProfile(req, res) {
  const { avatar } = req.body || {};
  if (avatar && !AVATARS.includes(avatar)) {
    return res.status(400).json({ error: 'invalid_avatar' });
  }
  const result = await query(
    'UPDATE users SET avatar = COALESCE($1, avatar) WHERE id = $2 RETURNING *',
    [avatar || null, req.user.id],
  );
  return res.json({ profile: publicProfile(result.rows[0]) });
}

export async function searchUsers(req, res) {
  const q = (req.query.q || '').trim();
  if (q.length < 2) return res.json({ users: [] });
  const result = await query(
    `SELECT id, username, avatar FROM users
     WHERE username ILIKE $1 AND id <> $2
     ORDER BY username LIMIT 20`,
    [`%${q}%`, req.user.id],
  );
  const users = result.rows.map((r) => ({ ...r, online: isOnline(r.id) }));
  return res.json({ users });
}

// Whitelist of columns players may sort the leaderboard by (prevents SQL
// injection since the column name can't be a bound parameter).
const LEADERBOARD_SORTS = { wins: 'wins', kills: 'kills', losses: 'losses', deaths: 'deaths' };

export async function getLeaderboard(req, res) {
  const requested = String(req.query.sort || 'wins');
  const col = LEADERBOARD_SORTS[requested] || 'wins';
  let limit = Math.floor(Number(req.query.limit) || 50);
  limit = Math.max(1, Math.min(100, limit));
  const result = await query(
    `SELECT id, username, avatar, wins, losses, kills, deaths
     FROM users
     ORDER BY ${col} DESC, wins DESC, kills DESC, username ASC
     LIMIT ${limit}`,
  );
  const players = result.rows.map((r) => ({
    id: r.id,
    username: r.username,
    avatar: r.avatar,
    wins: r.wins,
    losses: r.losses,
    kills: r.kills,
    deaths: r.deaths,
    online: isOnline(r.id),
  }));
  return res.json({ players, sort: col });
}

export async function listFriends(req, res) {
  const result = await query(
    `SELECT u.id, u.username, u.avatar, u.wins, u.kills
     FROM friendships f JOIN users u ON u.id = f.friend_id
     WHERE f.user_id = $1 ORDER BY u.username`,
    [req.user.id],
  );
  const friends = result.rows.map((r) => ({ ...r, online: isOnline(r.id) }));
  return res.json({ friends });
}

export async function listRequests(req, res) {
  const incoming = await query(
    `SELECT fr.id, u.id AS user_id, u.username, u.avatar
     FROM friend_requests fr JOIN users u ON u.id = fr.from_user_id
     WHERE fr.to_user_id = $1 AND fr.status = 'pending'`,
    [req.user.id],
  );
  const outgoing = await query(
    `SELECT fr.id, u.id AS user_id, u.username, u.avatar
     FROM friend_requests fr JOIN users u ON u.id = fr.to_user_id
     WHERE fr.from_user_id = $1 AND fr.status = 'pending'`,
    [req.user.id],
  );
  return res.json({ incoming: incoming.rows, outgoing: outgoing.rows });
}

export async function sendRequest(req, res) {
  const { username } = req.body || {};
  if (!username) return res.status(400).json({ error: 'missing_username' });

  const target = await query('SELECT id FROM users WHERE username = $1', [username]);
  const to = target.rows[0];
  if (!to) return res.status(404).json({ error: 'user_not_found' });
  if (to.id === req.user.id) return res.status(400).json({ error: 'cannot_add_self' });

  const already = await query(
    'SELECT 1 FROM friendships WHERE user_id = $1 AND friend_id = $2',
    [req.user.id, to.id],
  );
  if (already.rowCount > 0) return res.status(409).json({ error: 'already_friends' });

  await query(
    `INSERT INTO friend_requests (from_user_id, to_user_id, status)
     VALUES ($1, $2, 'pending')
     ON CONFLICT (from_user_id, to_user_id)
     DO UPDATE SET status = 'pending', created_at = NOW()`,
    [req.user.id, to.id],
  );

  sendToUser(to.id, { t: 'friend_request', from: req.user.username });
  return res.status(201).json({ message: 'Arkadaslik istegi gonderildi.' });
}

export async function respondRequest(req, res) {
  const { requestId, accept } = req.body || {};
  const result = await query(
    `SELECT * FROM friend_requests WHERE id = $1 AND to_user_id = $2 AND status = 'pending'`,
    [requestId, req.user.id],
  );
  const request = result.rows[0];
  if (!request) return res.status(404).json({ error: 'request_not_found' });

  if (accept) {
    await query(`UPDATE friend_requests SET status = 'accepted' WHERE id = $1`, [requestId]);
    await query(
      `INSERT INTO friendships (user_id, friend_id) VALUES ($1, $2), ($2, $1)
       ON CONFLICT DO NOTHING`,
      [request.from_user_id, request.to_user_id],
    );
    sendToUser(request.from_user_id, { t: 'friend_accepted', by: req.user.username });
    return res.json({ message: 'Arkadaslik kabul edildi.' });
  }

  await query(`UPDATE friend_requests SET status = 'rejected' WHERE id = $1`, [requestId]);
  return res.json({ message: 'Istek reddedildi.' });
}

export async function removeFriend(req, res) {
  const friendId = Number(req.params.friendId);
  await query(
    'DELETE FROM friendships WHERE (user_id = $1 AND friend_id = $2) OR (user_id = $2 AND friend_id = $1)',
    [req.user.id, friendId],
  );
  await query(
    'DELETE FROM friend_requests WHERE (from_user_id = $1 AND to_user_id = $2) OR (from_user_id = $2 AND to_user_id = $1)',
    [req.user.id, friendId],
  );
  return res.json({ message: 'Arkadas silindi.' });
}

export async function inviteToGame(req, res) {
  const friendId = Number(req.body?.friendId);
  if (!friendId) return res.status(400).json({ error: 'missing_friend' });

  // must actually be friends
  const rel = await query(
    'SELECT 1 FROM friendships WHERE user_id = $1 AND friend_id = $2',
    [req.user.id, friendId],
  );
  if (rel.rowCount === 0) return res.status(403).json({ error: 'not_friends' });

  // Both players join this shared private room in the chosen mode.
  const map = normalizeMapId(req.body?.map);
  const room = `inv-${req.user.id}-${friendId}-${Date.now()}`;
  const delivered = sendToUser(friendId, {
    t: 'game_invite',
    from: req.user.username,
    map,
    room,
  });
  if (!delivered) return res.status(409).json({ error: 'friend_offline' });
  return res.json({ message: 'Davet gonderildi.', room, map });
}
