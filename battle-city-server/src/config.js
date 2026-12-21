import dotenv from 'dotenv';

dotenv.config();

function bool(value, fallback = false) {
  if (value === undefined) return fallback;
  return String(value).toLowerCase() === 'true';
}

export const config = {
  env: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT || 3000),

  jwt: {
    secret: process.env.JWT_SECRET || 'super-secret-change-me',
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  },

  publicBaseUrl: process.env.PUBLIC_BASE_URL || 'http://localhost:3000',

  db: {
    // 'sqlite' (zero-setup, local dev) or 'postgres' (production / AWS RDS)
    driver: process.env.DB_DRIVER || 'sqlite',
    sqlitePath: process.env.SQLITE_PATH || './data/battlecity.db',
    connectionString:
      process.env.DATABASE_URL ||
      'postgres://battlecity:battlecity@localhost:5432/battlecity',
    ssl: bool(process.env.DB_SSL, false),
  },

  mail: {
    // 'console' (logs only), 'gmail' (Gmail SMTP), or 'smtp'/'ses' (custom SMTP)
    transport: process.env.MAIL_TRANSPORT || 'console',
    from: process.env.MAIL_FROM || 'Battle City <no-reply@battlecity.local>',
    // Minutes a verification code stays valid.
    codeTtlMinutes: Number(process.env.MAIL_CODE_TTL_MIN || 24 * 60),
    gmail: {
      user: process.env.GMAIL_USER || '',
      pass: process.env.GMAIL_PASS || '',
    },
    smtp: {
      host: process.env.SMTP_HOST || '',
      port: Number(process.env.SMTP_PORT || 587),
      user: process.env.SMTP_USER || '',
      pass: process.env.SMTP_PASS || '',
    },
  },

  game: {
    tickRate: Number(process.env.TICK_RATE || 30),
  },
};

export const isProd = config.env === 'production';
