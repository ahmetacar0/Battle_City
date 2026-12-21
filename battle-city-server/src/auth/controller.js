import bcrypt from 'bcryptjs';
import { query } from '../db/pool.js';
import { config } from '../config.js';
import { signJwt, randomCode } from './tokens.js';
import { sendVerificationCodeEmail, sendPasswordResetCodeEmail } from '../mail/mailer.js';

const USERNAME_RE = /^[a-zA-Z0-9_]{3,24}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Create (and persist) a fresh 6-digit code for a user/purpose.
// Replaces any previous code of the same purpose and avoids the rare
// unique-collision on the token column by retrying with a new code.
async function createCode(userId, purpose, ttlMs) {
  await query(
    `DELETE FROM user_tokens WHERE user_id = $1 AND purpose = $2`,
    [userId, purpose],
  );
  const expires = new Date(Date.now() + ttlMs);
  for (let attempt = 0; attempt < 8; attempt++) {
    const code = randomCode();
    try {
      await query(
        `INSERT INTO user_tokens (user_id, token, purpose, expires_at)
         VALUES ($1, $2, $3, $4)`,
        [userId, code, purpose, expires],
      );
      return code;
    } catch (err) {
      // UNIQUE collision on token -> try another code.
      if (attempt === 7) throw err;
    }
  }
}

function createVerificationCode(userId) {
  return createCode(userId, 'email_verify', config.mail.codeTtlMinutes * 60 * 1000);
}

// Looks up a valid (non-expired) code row for the given email + purpose.
// Returns { user, row } or null when the email/code pair is invalid.
async function findValidCode(email, code, purpose) {
  const userResult = await query('SELECT * FROM users WHERE email = $1', [email]);
  const user = userResult.rows[0];
  if (!user) return null;
  const result = await query(
    `SELECT * FROM user_tokens WHERE user_id = $1 AND token = $2 AND purpose = $3`,
    [user.id, code, purpose],
  );
  const row = result.rows[0];
  if (!row || new Date(row.expires_at) < new Date()) return null;
  return { user, row };
}

function publicUser(row) {
  return {
    id: row.id,
    username: row.username,
    email: row.email,
    emailVerified: row.email_verified,
    avatar: row.avatar,
    wins: row.wins,
    losses: row.losses,
    kills: row.kills,
    deaths: row.deaths,
    createdAt: row.created_at,
  };
}

export async function register(req, res) {
  const { username, email, password } = req.body || {};

  if (!USERNAME_RE.test(username || '')) {
    return res.status(400).json({ error: 'invalid_username', message: 'Username must be 3-24 chars: letters, numbers, underscore.' });
  }
  if (!EMAIL_RE.test(email || '')) {
    return res.status(400).json({ error: 'invalid_email' });
  }
  if (!password || password.length < 6) {
    return res.status(400).json({ error: 'weak_password', message: 'Password must be at least 6 characters.' });
  }

  const exists = await query(
    'SELECT 1 FROM users WHERE username = $1 OR email = $2',
    [username, email.toLowerCase()],
  );
  if (exists.rowCount > 0) {
    return res.status(409).json({ error: 'user_exists', message: 'This username or email is already registered.' });
  }

  const passwordHash = await bcrypt.hash(password, 10);
  const inserted = await query(
    `INSERT INTO users (username, email, password_hash)
     VALUES ($1, $2, $3) RETURNING *`,
    [username, email.toLowerCase(), passwordHash],
  );
  const user = inserted.rows[0];

  let code;
  try {
    code = await createVerificationCode(user.id);
    await sendVerificationCodeEmail(user.email, user.username, code);
  } catch (err) {
    console.error('[auth] failed to send verification email', err.message);
  }

  return res.status(201).json({
    message: 'Registration successful. A verification code was sent to your email.',
    email: user.email,
    user: publicUser(user),
  });
}

// Code-based verification: the client sends { email, code }.
// On success the account is verified and the user is logged in immediately.
export async function verifyEmail(req, res) {
  const email = (req.body?.email || req.query.email || '').toLowerCase();
  const code = String(req.body?.code || req.query.code || '').trim();

  if (!email || !code) {
    return res.status(400).json({ error: 'missing_fields', message: 'Email and code are required.' });
  }

  const userResult = await query('SELECT * FROM users WHERE email = $1', [email]);
  const user = userResult.rows[0];
  if (!user) {
    return res.status(400).json({ error: 'invalid_code', message: 'The code is invalid or has expired.' });
  }

  if (user.email_verified) {
    const token = signJwt({ sub: user.id, username: user.username });
    return res.json({ message: 'Email already verified.', token, user: publicUser(user) });
  }

  const result = await query(
    `SELECT * FROM user_tokens WHERE user_id = $1 AND token = $2 AND purpose = 'email_verify'`,
    [user.id, code],
  );
  const row = result.rows[0];
  if (!row || new Date(row.expires_at) < new Date()) {
    return res.status(400).json({ error: 'invalid_code', message: 'The code is invalid or has expired.' });
  }

  await query('UPDATE users SET email_verified = TRUE WHERE id = $1', [user.id]);
  await query('DELETE FROM user_tokens WHERE id = $1', [row.id]);

  const verified = await query('SELECT * FROM users WHERE id = $1', [user.id]);
  const token = signJwt({ sub: user.id, username: user.username });
  return res.status(200).json({
    message: 'Email verified.',
    token,
    user: publicUser(verified.rows[0]),
  });
}

export async function resendVerification(req, res) {
  const { email } = req.body || {};
  const result = await query('SELECT * FROM users WHERE email = $1', [(email || '').toLowerCase()]);
  const user = result.rows[0];
  // Always respond ok to avoid leaking which emails exist.
  if (!user || user.email_verified) {
    return res.json({ message: 'If the account exists, a verification email was sent.' });
  }
  try {
    const code = await createVerificationCode(user.id);
    await sendVerificationCodeEmail(user.email, user.username, code);
  } catch (err) {
    console.error('[auth] resend verification failed', err.message);
  }
  return res.json({ message: 'Verification email sent.' });
}

export async function login(req, res) {
  const { login: identifier, password } = req.body || {};
  if (!identifier || !password) {
    return res.status(400).json({ error: 'missing_credentials' });
  }

  const result = await query(
    'SELECT * FROM users WHERE username = $1 OR email = $2',
    [identifier, identifier.toLowerCase()],
  );
  const user = result.rows[0];

  if (!user) {
    return res.status(401).json({ error: 'invalid_credentials', message: 'Wrong username or password.' });
  }

  const ok = await bcrypt.compare(password, user.password_hash);
  if (!ok) {
    return res.status(401).json({ error: 'invalid_credentials', message: 'Wrong username or password.' });
  }

  if (!user.email_verified) {
    return res.status(403).json({ error: 'email_not_verified', message: 'You need to verify your email first.' });
  }

  const token = signJwt({ sub: user.id, username: user.username });
  return res.json({ token, user: publicUser(user) });
}

export async function me(req, res) {
  const result = await query('SELECT * FROM users WHERE id = $1', [req.user.id]);
  const user = result.rows[0];
  if (!user) return res.status(404).json({ error: 'not_found' });
  return res.json({ user: publicUser(user) });
}

// Step 1: send a 6-digit password-reset code to the user's email.
export async function requestPasswordReset(req, res) {
  const { email } = req.body || {};
  const result = await query('SELECT * FROM users WHERE email = $1', [(email || '').toLowerCase()]);
  const user = result.rows[0];
  if (user) {
    try {
      const code = await createCode(user.id, 'password_reset', 60 * 60 * 1000);
      await sendPasswordResetCodeEmail(user.email, user.username, code);
    } catch (err) {
      console.error('[auth] reset mail failed', err.message);
    }
  }
  // Always respond ok to avoid leaking which emails exist.
  return res.json({ message: 'If the account exists, a reset code was sent.' });
}

// Step 2: check the code is valid (does NOT consume it) so the client can
// open the "new password" form.
export async function verifyResetCode(req, res) {
  const email = (req.body?.email || '').toLowerCase();
  const code = String(req.body?.code || '').trim();
  if (!email || !code) {
    return res.status(400).json({ error: 'missing_fields', message: 'Email and code are required.' });
  }
  const found = await findValidCode(email, code, 'password_reset');
  if (!found) {
    return res.status(400).json({ error: 'invalid_code', message: 'Kod geçersiz veya süresi dolmuş.' });
  }
  return res.json({ ok: true, message: 'Code valid.' });
}

// Step 3: set the new password using email + code, then consume the code.
export async function resetPassword(req, res) {
  const email = (req.body?.email || '').toLowerCase();
  const code = String(req.body?.code || '').trim();
  const password = req.body?.password;
  if (!email || !code || !password || password.length < 6) {
    return res.status(400).json({ error: 'invalid_request', message: 'Şifre en az 6 karakter olmalı.' });
  }
  const found = await findValidCode(email, code, 'password_reset');
  if (!found) {
    return res.status(400).json({ error: 'invalid_code', message: 'Kod geçersiz veya süresi dolmuş.' });
  }
  const passwordHash = await bcrypt.hash(password, 10);
  await query('UPDATE users SET password_hash = $1 WHERE id = $2', [passwordHash, found.user.id]);
  await query('DELETE FROM user_tokens WHERE id = $1', [found.row.id]);
  return res.json({ message: 'Şifre güncellendi.' });
}
