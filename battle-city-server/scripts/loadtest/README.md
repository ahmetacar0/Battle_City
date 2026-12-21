# Yük Testi — Bot Sürüsü + Canlı Radar

Sunucuya **hiç dokunmadan**, gerçek istemci gibi davranan N adet hafif WebSocket
botu bağlar. Sunucunun matchmaking'i onları 2'şerli eşleştirir (N bot ⇒ N/2 oda),
botlar birbiriyle oynar ve tüm maçları tarayıcıda tek ekranda canlı izlersin.

Botlar sahte JWT ile bağlanır (sunucuyla aynı `JWT_SECRET`), yani **DB'ye hesap
açmaya gerek yoktur**.

## Çalıştırma

Önce oyun sunucusu ayakta olmalı (`npm start`). Sonra ayrı bir terminalde:

```bash
# 60 bot, yerel sunucu (.env PORT'unu kullanır)
npm run loadtest

# Daha fazla bot
node scripts/loadtest/botswarm.js --bots 120

# AWS sunucusuna karşı test
node scripts/loadtest/botswarm.js --url ws://18.196.130.248:8080/game --bots 100

# Farklı mod / dashboard portu
node scripts/loadtest/botswarm.js --map deathmatch --dash-port 8090
```

Script açılınca panel adresini yazar (varsayılan http://localhost:8090).
Tarayıcıda aç → 30 mini-arenayı canlı görürsün.

## Panel kontrolleri

- **W A S D** / **ok tuşları**: hareket
- **Space**: ateş
- **M**: mod değiştir — `random` (her bot bağımsız gezer) ↔ `mirror` (hepsi senin
  input'unu yansıtır; "hepsi sola" efekti)

Üst şeritte: bağlı bot, katılan, aktif oda, saniyedeki state mesajı, gelen KB/sn ve
ortalama ping.

## Parametreler

| Bayrak | Varsayılan | Açıklama |
|--------|-----------|----------|
| `--bots` | 60 | Bot sayısı |
| `--url` | `ws://localhost:<PORT>/game` | Hedef sunucu |
| `--map` | classic | Harita modu |
| `--dash-port` | 8090 | Panel HTTP portu |
| `--rate` | 12 | Her botun saniyedeki input mesajı |
| `--stagger` | 40 | Botlar arası bağlanma gecikmesi (ms) |
| `--mode` | random | Başlangıç modu (`random`/`mirror`) |

## Sunucunun sınırını nasıl anlarım?

Terminal her saniye özet basar. Sunucu tarafında tick süresi 33 ms'i (30Hz) aşmaya,
ping fırlamaya veya CPU %100'e dayanmaya başladığında tavana yaklaşıyorsun demektir.
Bot sayısını kademeli artır (60 → 120 → 200 …) ve bu metriklerin nerede bozulduğuna bak.
