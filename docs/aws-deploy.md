# AWS Üretim Dağıtımı

Bu doküman, Battle City sunucusunu AWS üzerinde yayına almayı ve Godot istemcisini
mobil için export etmeyi anlatır. Mimari: **EC2** (Node + PM2 + Nginx/TLS) + **RDS**
(PostgreSQL) + **SES** (e-posta).

```
[Mobil Godot] --HTTPS/WSS--> [Nginx (TLS) on EC2] --> [Node.js :3000] --> [RDS PostgreSQL]
                                                              |
                                                              +--> [AWS SES] (doğrulama e-postaları)
```

## 1. RDS PostgreSQL

1. RDS > Create database > **PostgreSQL** > Free tier / db.t4g.micro.
2. DB adı: `battlecity`, master kullanıcı/parola belirleyin.
3. Public access: geliştirme için "Yes" (üretimde EC2 ile aynı VPC + private önerilir).
4. Security group: 5432 portunu **yalnızca EC2'nin security group'una** açın.
5. Bağlantı dizesini not alın:
   `postgres://<user>:<pass>@<endpoint>:5432/battlecity`

## 2. AWS SES (E-posta Doğrulama)

1. SES > Verified identities > alan adınızı (veya tek bir gönderen e-postayı) doğrulayın.
2. Üretimde "sandbox"tan çıkmak için **production access** talep edin.
3. SES > SMTP settings > **Create SMTP credentials** — kullanıcı adı/parolayı alın.
4. SMTP endpoint'i not alın (ör. `email-smtp.eu-central-1.amazonaws.com`, port 587).

## 3. EC2 (Ubuntu 22.04+)

1. EC2 > Launch instance > Ubuntu, t3.small (veya t3.micro).
2. Security group: 22 (SSH, kendi IP'niz), 80 ve 443 (herkese).
3. Elastic IP atayın; alan adınızı (A kaydı) bu IP'ye yönlendirin.

SSH ile bağlanıp kurulum:

```bash
# Node.js 20 LTS
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs git nginx

# Kod
git clone <repo-url> battle-city
cd battle-city/battle-city-server
npm ci --omit=dev

# Ortam
cp .env.example .env
nano .env
```

`.env` (üretim) örneği:

```env
NODE_ENV=production
PORT=3000
JWT_SECRET=<uzun-rastgele-bir-deger>
PUBLIC_BASE_URL=https://oyun.alanadiniz.com
DATABASE_URL=postgres://<user>:<pass>@<rds-endpoint>:5432/battlecity
DB_SSL=true
MAIL_TRANSPORT=ses
MAIL_FROM="Battle City <no-reply@alanadiniz.com>"
SMTP_HOST=email-smtp.eu-central-1.amazonaws.com
SMTP_PORT=587
SMTP_USER=<ses-smtp-user>
SMTP_PASS=<ses-smtp-pass>
TICK_RATE=30
```

Şemayı oluşturun ve PM2 ile çalıştırın:

```bash
npm run db:init          # tabloları oluşturur (uygulama başlangıçta da oluşturur)
sudo npm i -g pm2
pm2 start src/index.js --name battlecity
pm2 save
pm2 startup             # çıktısındaki komutu çalıştırın (boot'ta otomatik başlatma)
```

## 4. Nginx + TLS (HTTPS/WSS)

`/etc/nginx/sites-available/battlecity`:

```nginx
server {
    server_name oyun.alanadiniz.com;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;      # WebSocket
        proxy_set_header Connection "upgrade";       # WebSocket
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_read_timeout 3600s;
    }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/battlecity /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx

# Ücretsiz TLS sertifikası
sudo apt-get install -y certbot python3-certbot-nginx
sudo certbot --nginx -d oyun.alanadiniz.com
```

Artık:
- REST API: `https://oyun.alanadiniz.com`
- Oyun WS: `wss://oyun.alanadiniz.com/game`

## 5. İstemciyi Üretime Bağlama

`battle-city-client/scripts/ServerConfig.gd`:

```gdscript
const HTTP_BASE := "https://oyun.alanadiniz.com"
const WS_URL := "wss://oyun.alanadiniz.com/game"
```

## 6. Godot Mobil Export (Android)

1. Godot > Editor > Manage Export Templates > indir.
2. Android için: Android SDK + JDK 17 kurun, Godot > Editor Settings > Export > Android
   yollarını (adb, keystore) ayarlayın. Debug keystore oluşturun:
   ```bash
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
     -keystore debug.keystore -storepass android -dname "CN=Android Debug" -validity 9999
   ```
3. Project > Export > Add > Android. `export_presets.cfg` bu repoda hazır bulunur.
4. "Export Project" ile `.apk` üretin ve cihaza yükleyin (`adb install`), ya da mağaza için
   `.aab` (Play Store) alın.

> iOS için: macOS + Xcode gerekir; Godot > Export > iOS preset ekleyip aynı `ServerConfig`
> ile derleyebilirsiniz. Ağ mimarisi aynıdır.

## 7. İzleme / Bakım

```bash
pm2 logs battlecity      # canlı loglar
pm2 restart battlecity   # yeniden başlat
pm2 monit                # kaynak izleme
```

Güncelleme:

```bash
cd battle-city && git pull
cd battle-city-server && npm ci --omit=dev && pm2 restart battlecity
```
