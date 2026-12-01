class_name MusicManager
extends AudioStreamPlayer

@export_group("Music Settings")
@export var enable_music: bool = true
@export var music_track: AudioStream


@export_range(0.0, 100.0, 1.0) var volume_percent: float = 70.0:
	set(val):
		volume_percent = val
		apply_normalized_volume()

func _ready() -> void:
	finished.connect(_on_music_finished)

	if not enable_music:
		stop()
		return

	if music_track != null:
		stream = music_track
		apply_normalized_volume()
		play()

func apply_normalized_volume() -> void:
	
	if volume_percent <= 0.0:
		volume_db = -80.0 
	else:
		volume_db = linear_to_db(volume_percent / 100.0)

func _on_music_finished() -> void:
	if enable_music:
		play()

func set_music_enabled(is_enabled: bool) -> void:
	enable_music = is_enabled
	if enable_music:
		if not playing and music_track != null:
			apply_normalized_volume()
			play()
	else:
		stop()
