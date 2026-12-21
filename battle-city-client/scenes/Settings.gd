extends Control

func _ready() -> void:
	var sfx: HSlider = %SfxSlider
	var music: HSlider = %MusicSlider
	var mute: CheckButton = %MuteToggle

	sfx.value = Settings.sfx_volume
	music.value = Settings.music_volume
	mute.button_pressed = Settings.muted
	_update_labels()

	sfx.value_changed.connect(_on_sfx_changed)
	music.value_changed.connect(_on_music_changed)
	mute.toggled.connect(_on_mute_toggled)
	%BackBtn.pressed.connect(_on_back)

func _on_sfx_changed(v: float) -> void:
	Settings.set_sfx_volume(v)
	_update_labels()

func _on_music_changed(v: float) -> void:
	Settings.set_music_volume(v)
	_update_labels()

func _on_mute_toggled(on: bool) -> void:
	Settings.set_muted(on)
	_update_labels()

func _on_back() -> void:
	Audio.play("click", -4.0)
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _update_labels() -> void:
	%SfxLabel.text = "Sound Effects   %d%%" % int(round(Settings.sfx_volume * 100.0))
	%MusicLabel.text = "Music   %d%%" % int(round(Settings.music_volume * 100.0))
