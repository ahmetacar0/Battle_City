extends Node

# SFX + background music manager. Call Audio.play("shoot") or Audio.start_music().

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
const POOL := 8

var _music_player: AudioStreamPlayer
var _music_stream: AudioStream

func _ready() -> void:
	for sfx_name in ["shoot", "hit", "explosion", "pickup", "click"]:
		var path := "res://assets/sfx/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)
	for i in range(POOL):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	# music
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)
	var mpath := "res://assets/sfx/music.wav"
	if ResourceLoader.exists(mpath):
		_music_stream = load(mpath)
		if _music_stream is AudioStreamWAV:
			var w: AudioStreamWAV = _music_stream
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)

	if Settings.changed.is_connected(_apply_settings) == false:
		Settings.changed.connect(_apply_settings)
	start_music()

func play(sfx_name: String, volume_db := 0.0) -> void:
	if Settings.muted or Settings.sfx_volume <= 0.001:
		return
	if not _streams.has(sfx_name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db + Settings.sfx_db()
	p.play()

func start_music() -> void:
	if _music_stream == null or _music_player == null:
		return
	_music_player.stream = _music_stream
	_music_player.volume_db = Settings.music_db()
	if not _music_player.playing:
		_music_player.play()

func _apply_settings() -> void:
	if _music_player:
		_music_player.volume_db = Settings.music_db()
