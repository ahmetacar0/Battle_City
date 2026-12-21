# Battle City Server

Sunucu-otoritatif backend: REST API (kimlik + sosyal) ve gerçek zamanlı WebSocket oyun sunucusu.

## Çalıştırma

Varsayılan olarak **SQLite** kullanılır; kurulum gerekmez, veritabanı `data/battlecity.db`
dosyasında otomatik oluşur.

```bash
npm install
npm run seed             # (opsiyonel) hazir bir test hesabi olusturur
npm run start            # veya: npm run dev  (dosya degisince yeniden baslar)
```

Test hesabi (seed sonrasi):  kullanici `test`  /  parola `123456`  (dogrulanmis).
Farkli hesap:  `node scripts/seed.js kullanici eposta@mail.com parola`

Uretimde PostgreSQL'e gecis: `.env` icinde `DB_DRIVER=postgres` yapip `DATABASE_URL`'i ayarla
(gerekirse `docker compose up -d` ile yerel PostgreSQL). Detay: `../docs/aws-deploy.md`.

- REST API: `http://localhost:3000`
- Oyun WS: `ws://localhost:3000/game?token=<JWT>`
- Sağlık kontrolü: `GET /health`

## Ortam Değişkenleri

Tüm ayarlar `.env` üzerinden (`.env.example`'a bakın): `PORT`, `JWT_SECRET`,
`DATABASE_URL`, `DB_SSL`, `MAIL_TRANSPORT` (`console` | `ses`), SMTP bilgileri, `TICK_RATE`.

## REST Uçları

Kimlik (`/api/auth`):
- `POST /register` `{ username, email, password }`
- `GET  /verify?token=...`  (e-posta bağlantısı)
- `POST /resend-verification` `{ email }`
- `POST /login` `{ login, password }` -> `{ token, user }`
- `GET  /me` (Bearer)
- `POST /forgot-password` `{ email }`
- `POST /reset-password` `{ token, password }`

Sosyal (`/api/social`, tümü Bearer):
- `GET /profile/:username`, `PATCH /profile` `{ avatar }`
- `GET /users?q=...` (arama)
- `GET /friends`, `GET /friends/requests`
- `POST /friends/request` `{ username }`, `POST /friends/respond` `{ requestId, accept }`
- `DELETE /friends/:friendId`
- `POST /invite` `{ friendId }`

## WebSocket Protokolü

İstemci bağlanır: `ws://host/game?token=<JWT>`.

İstemci -> Sunucu:
- `{ t: "join" }` — maça katıl (matchmaking ile odaya yerleşir)
- `{ t: "leave" }` — maçtan çık (bağlantı/presence korunur)
- `{ t: "input", dir, moving, fire }` — `dir`: 0=yukarı 1=sağ 2=aşağı 3=sol, -1=yok

Sunucu -> İstemci:
- `{ t: "connected", id }` — lobiye bağlanıldı
- `{ t: "welcome", id, room, map, tickRate, you }` — maça girildi
- `{ t: "state", tick, tanks[], bullets[], pickups[], events[] }` — her tick
- `{ t: "friend_request" | "friend_accepted" | "game_invite", ... }` — sosyal bildirim

## Geliştirme Araçları

- `node scripts/sim-smoke.js` — ağ/DB olmadan oyun simülasyonu smoke testi
- `node scripts/gen-sfx.js` — istemci için prosedürel WAV ses efektleri üretir
