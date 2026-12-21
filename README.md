# Battle City Online

Mobil odaklı, sunucu-otoritatif online 2D Battle City oyunu.

- **İstemci:** Godot 4.4.1 (mobil, ekran joystick + ateş butonu) — `battle-city-client/`
- **Sunucu:** Node.js (Express REST API + `ws` gerçek zamanlı oyun sunucusu) — `battle-city-server/`
- **Veritabanı:** PostgreSQL
- **Kimlik:** JWT + bcrypt, e-posta doğrulama (geliştirmede konsol, üretimde AWS SES)
- **Dağıtım:** AWS (EC2 + RDS + SES) — bkz. [docs/aws-deploy.md](docs/aws-deploy.md)

Tüm oyun mantığı (hareket, mermi, çarpışma, hasar, power-up) sunucuda çalışır; istemci
sadece girdi gönderir ve sunucudan gelen durumu interpolasyonla çizer. Bu, hile önleme ve
senkron için doğru yaklaşımdır.

## Özellikler

- Hesap oluşturma, e-posta doğrulama, giriş, parola sıfırlama
- Ana menü, profil sayfası (tank rengi seçimi, istatistikler)
- Arkadaşlık sistemi (istek gönder/kabul et/sil) ve oyuna davet
- Sunucu-otoritatif gerçek zamanlı çok oyunculu maçlar (matchmaking ile çoklu oda)
- Yıkılabilir tuğla / yıkılmaz çelik duvarlar, can power-up'ları
- Ses efektleri, tutarlı görsel tema, tamamen üretilmiş görseller (SVG)

## Hızlı Başlangıç (Local)

### 1. Sunucu

Varsayılan veritabanı **SQLite**'tır; hiçbir kurulum gerekmez.

```bash
cd battle-city-server
npm install
npm run seed                  # (opsiyonel) hazir test hesabi: test / 123456
npm run start                 # http://localhost:3000
```

Geliştirmede e-postalar gerçekten gönderilmez; doğrulama bağlantısı **sunucu konsoluna**
yazdırılır. Oradaki `/api/auth/verify?token=...` bağlantısını tarayıcıda açarak hesabı
doğrulayabilirsiniz (ya da `npm run seed` ile doğrulanmış hesap kullanın).

Üretimde PostgreSQL'e geçiş: `.env` içinde `DB_DRIVER=postgres` + `DATABASE_URL`. Detay:
[docs/aws-deploy.md](docs/aws-deploy.md).

### 2. İstemci

1. [Godot 4.4.1](https://godotengine.org/download) indirin.
2. Godot'ta `battle-city-client/project.godot` dosyasını açın (assetler otomatik import edilir).
3. Test için iki pencere: Godot'ta **Debug > Run Multiple Instances > 2** seçip oynatın;
   iki farklı hesapla giriş yapıp aynı arenada karşılaşabilirsiniz.

> Not: Gerçek telefonda test için `battle-city-client/scripts/ServerConfig.gd` içindeki
> adresi bilgisayarınızın LAN IP'sine çevirin (ör. `http://192.168.1.20:3000`).

## Proje Yapısı

```
battle-city-server/
  src/
    config.js            # ortam değişkenleri
    index.js             # HTTP + WS başlangıç
    db/                  # PostgreSQL şema + bağlantı
    auth/                # kayıt/giriş/doğrulama, JWT, bcrypt
    social/              # profil, arkadaşlık, davet, presence
    game/                # sunucu-otoritatif simülasyon (Room, entities, GameServer)
  scripts/               # geliştirme araçları (sim-smoke, gen-sfx)
  docker-compose.yml     # local PostgreSQL

battle-city-client/
  project.godot
  autoload/              # Session, Api (REST), Net (WS), Audio
  scripts/               # UI, Joystick, Arena, TankVisual, sabitler
  scenes/                # Boot, Login, Register, MainMenu, Profile, Friends, Game
  assets/                # tank/duvar/mermi SVG'leri + sfx WAV'ları

docs/
  aws-deploy.md          # AWS üretim dağıtımı
```

## Aşamalar

1. Çekirdek: hesap + tek maç (tamamlandı)
2. Hesap & sosyal: profil, arkadaşlık, davet (tamamlandı)
3. Cila: çoklu oda matchmaking, power-up, ses (tamamlandı)
4. AWS yayına alma: bkz. `docs/aws-deploy.md`
