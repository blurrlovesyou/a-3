extends StaticBody3D

const SILENT_DB := -100.0
const START_VOLUME := 0.75

@export var target_mesh: MeshInstance3D
@export var song: AudioStream
@export_range(-60.0, 0.0) var room_volume_db := -18.0
@export_range(-60.0, 0.0) var head_volume_db := -10.0
@export_range(0.05, 2.0) var crossfade_seconds := 0.2
@export_range(0.1, 10.0) var room_unit_size := 1.0


#this script is for the interaction of the headphones, but it also controls the music played in the headphones
#the tab to pause it and adjust ovlume is in the musicplayerwindow in 2d, but the helper functions are in here
var clicked := false
var music_volume := START_VOLUME
var spectrum: AudioEffectSpectrumAnalyzerInstance
var _head_gain := AudioEffectAmplify.new()
var _meter_bus: StringName
var _paused := false
var _room := AudioStreamPlayer3D.new()
var _head := AudioStreamPlayer.new()
var _mix := 0.0
var _fade: Tween
var _initialized := false

func _ready() -> void:
	add_to_group("music_headphones")
	_update_outside()
	add_child(_room)
	if target_mesh:
		_room.global_position = target_mesh.global_position
	add_child(_head)
	_room.bus = &"musicroom"
	_setup_meter()
	_room.stream = song
	_head.stream = song
	_room.unit_size = room_unit_size
	_room.max_db = -6.0
	_room.max_distance = 3.0
	_room.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	_initialized = true
	_apply_mix(0.0)
	if song:
		_head.play()
		_room.play()

func _setup_meter() -> void:
	_meter_bus = StringName("HeadphoneMeter_%d" % get_instance_id())
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, _meter_bus)
	AudioServer.set_bus_send(bus, &"musichead")
	_head_gain.volume_db = SILENT_DB
	AudioServer.add_bus_effect(bus, AudioEffectSpectrumAnalyzer.new())
	AudioServer.add_bus_effect(bus, _head_gain)
	spectrum = AudioServer.get_bus_effect_instance(bus, 0) as AudioEffectSpectrumAnalyzerInstance
	_head.bus = _meter_bus

func _exit_tree() -> void:
	spectrum = null
	var bus := AudioServer.get_bus_index(_meter_bus)
	if bus > 0:
		AudioServer.remove_bus(bus)
	if clicked:
		clicked = false
		_update_outside()

func _update_outside() -> void:
	var bus := AudioServer.get_bus_index(&"outside")
	if bus >= 0:
		AudioServer.set_bus_bypass_effects(bus, not clicked)
	else:
		push_warning("Missing outside audio bus.")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		reset_headphones()

func _input_event(
	_camera: Camera3D, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int
) -> void:
	if clicked or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_set_worn(true)

func reset_headphones() -> void:
	_set_worn(false)

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_mix(_mix)

func music_playing() -> bool:
	return not _paused and _head.playing

func toggle_music() -> void:
	if not song:
		return
	if music_playing():
		if _fade and _fade.is_valid():
			_fade.kill()
		_paused = true
		_room.stream_paused = true
		_head.stream_paused = true
		return
	_room.stream_paused = false
	_head.stream_paused = false
	_paused = false
	if not _head.playing:
		_apply_mix(1.0 if clicked else 0.0)
		_head.play()
		if not clicked:
			_room.play()
	else:
		_crossfade()

func _set_worn(worn: bool) -> void:
	if clicked == worn:
		return
	clicked = worn
	if target_mesh:
		target_mesh.visible = not worn
	_update_outside()
	if _initialized and not _paused:
		_crossfade()

func _crossfade() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	if not clicked and not _room.playing and _head.playing:
		_room.play(_head.get_playback_position())
	_fade = create_tween()
	_fade.tween_method(_apply_mix, _mix, 1.0 if clicked else 0.0, crossfade_seconds)
	if clicked:
		_fade.tween_callback(_room.stop)

func _apply_mix(amount: float) -> void:
	_mix = amount
	var gain := music_volume / START_VOLUME
	var room := (1.0 - amount) * gain
	_room.volume_db = room_volume_db + linear_to_db(room) if room > 0 else SILENT_DB
	_head.volume_db = head_volume_db + linear_to_db(gain) if gain > 0 else SILENT_DB
	_head_gain.volume_db = linear_to_db(amount) if amount > 0 else SILENT_DB
