extends Node

# Persisted user preferences (audio, etc.). Applied globally via Audio.

const SAVE_PATH := "user://settings.cfg"

signal changed()

var sfx_volume: float = 0.8   # 0..1
var music_volume: float = 0.5 # 0..1
var muted: bool = false

func _ready() -> void:
	load_settings()

func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	save_settings()
	changed.emit()

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	save_settings()
	changed.emit()

func set_muted(m: bool) -> void:
	muted = m
	save_settings()
	changed.emit()

func sfx_db() -> float:
	if muted or sfx_volume <= 0.001:
		return -80.0
	return linear_to_db(sfx_volume)

func music_db() -> float:
	if muted or music_volume <= 0.001:
		return -80.0
	return linear_to_db(music_volume)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "muted", muted)
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	muted = bool(cfg.get_value("audio", "muted", muted))
