// Creates (or updates) a ready-to-use, email-verified test account.
// Usage:
//   node scripts/seed.js                       -> default test account
//   node scripts/seed.js ahmet ahmet@mail.com sifre123
import bcrypt from 'bcryptjs';
import { pool } from '../src/db/pool.js';
import { initDb } from '../src/db/init.js';

const username = process.argv[2] || 'test';
const email = (process.argv[3] || 'test@test.com').toLowerCase();
const password = process.argv[4] || '123456';

async function main() {
  await initDb();
  const hash = await bcrypt.hash(password, 10);

  const result = await pool.query(
    `INSERT INTO users (username, email, password_hash, email_verified)
     VALUES ($1, $2, $3, TRUE)
     ON CONFLICT (username)
     DO UPDATE SET email = EXCLUDED.email,
                   password_hash = EXCLUDED.password_hash,
                   email_verified = TRUE
     RETURNING id, username, email, email_verified`,
    [username, email, hash],
  );

  const user = result.rows[0];
  console.log('\n=== Test hesabi hazir ===');
  console.log('  Kullanici adi :', user.username);
  console.log('  E-posta       :', user.email);
  console.log('  Parola        :', password);
  console.log('  Dogrulanmis   :', user.email_verified);
  console.log('=========================\n');
  console.log('Bu bilgilerle Godot uygulamasindan giris yapabilirsin.');
}

main()
  .then(() => pool.end())
  .catch((err) => {
    console.error('\n[seed] HATA:', err.message);
    if (err.code === 'ECONNREFUSED' || /connect/i.test(err.message)) {
      console.error('[seed] PostgreSQL calismiyor gibi. Once "docker compose up -d" ile veritabanini baslat.');
    }
    pool.end();
    process.exit(1);
  });
