import crypto from 'node:crypto';
import jwt from 'jsonwebtoken';
import { config } from '../config.js';

export function signJwt(payload) {
  return jwt.sign(payload, config.jwt.secret, { expiresIn: config.jwt.expiresIn });
}

export function verifyJwt(token) {
  return jwt.verify(token, config.jwt.secret);
}

export function randomToken(bytes = 32) {
  return crypto.randomBytes(bytes).toString('hex');
}

// 6-digit numeric verification code (e.g. "042917"), cryptographically random.
export function randomCode() {
  const n = crypto.randomInt(0, 1000000);
  return String(n).padStart(6, '0');
}
