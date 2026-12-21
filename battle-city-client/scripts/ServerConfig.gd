class_name ServerConfig
extends RefCounted

# Change these to your server address.
# - Desktop / editor testing:      http://localhost:3000
# - Android emulator:              http://10.0.2.2:3000
# - Real device on same Wi-Fi:     http://<your-pc-lan-ip>:3000
# - Production (AWS EC2):          http://18.196.130.248:8080  /  ws://18.196.130.248:8080/game
# - Production (AWS + TLS/domain): https://your-domain.com  /  wss://your-domain.com/game
const HTTP_BASE := "http://18.196.130.248:8080"
const WS_URL := "ws://18.196.130.248:8080/game"
