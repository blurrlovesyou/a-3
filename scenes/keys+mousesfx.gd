extends Node3D

@export var key_sounds: Array[AudioStream] = []
@export var mouse_sounds: Array[AudioStream] = []
@export var think_key_sound: AudioStream

@export_group("AudioStreamPlayer3D")
@export var bus: StringName = &"outside"
@export var volume_db := 0.0
@export var pitch_scale := 1.0
@export var attenuation_model := AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
@export var max_db := 3.0
@export var unit_size := 10.0
@export var max_distance := 0.0
var at_computer := false
var _player := AudioStreamPlayer3D.new()

func _ready() -> void:
	add_child(_player)
	_apply_player_settings()


func _apply_player_settings() -> void:
	_player.bus = "outside"
	_player.volume_db = volume_db
	_player.pitch_scale = pitch_scale
	_player.attenuation_model = attenuation_model
	_player.max_db = max_db
	_player.unit_size = unit_size
	_player.max_distance = max_distance


func set_player_at_computer(seated: bool) -> void:
	at_computer = seated


func _input(event: InputEvent) -> void:
	if not at_computer:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_play_random(mouse_sounds)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and think_key_sound:
			_play(think_key_sound)
		else:
			_play_random(key_sounds)


func _play_random(stream_list: Array[AudioStream]) -> void:
	if not stream_list.is_empty():
		_play(stream_list.pick_random())


func _play(stream: AudioStream) -> void:
	_apply_player_settings()
	_player.stream = stream
	_player.play()
