extends StaticBody3D

const SILENT_DB := -100.0

@export var target_mesh: MeshInstance3D

@export var song: AudioStream
@export_range(-60.0, 0.0) var room_volume_db := -18.0
@export_range(-60.0, 0.0) var head_volume_db := -10.0
@export_range(0.05, 2.0) var crossfade_seconds := 0.2
@export_range(0.1, 10.0) var room_unit_size := 1.0

var clicked := false
var _added_filter: AudioEffectHighPassFilter
var _room := AudioStreamPlayer3D.new()
var _head := AudioStreamPlayer.new()
var _mix := 0.0
var _fade: Tween
var _initialized := false

func _ready() -> void:
	_update_outside()
	add_child(_room)
	if target_mesh:
		_room.global_position = target_mesh.global_position
	add_child(_head)
	_room.bus = &"musicroom"
	_head.bus = &"musichead"
	_room.stream = song
	_head.stream = song
	_room.unit_size = room_unit_size
	_room.max_db = -6.0
	_room.max_distance = 3.0
	_room.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	_initialized = true
	_apply_mix(0.0)
	_room.play()

func _exit_tree() -> void:
	if clicked:
		clicked = false
		_update_outside()
	var bus := AudioServer.get_bus_index(&"musicroom")
	if bus >= 0 and _added_filter != null:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) == _added_filter:
				AudioServer.remove_bus_effect(bus, i)
				break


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


func _set_worn(worn: bool) -> void:
	if clicked == worn:
		return
	clicked = worn
	if target_mesh:
		target_mesh.visible = not worn
	_update_outside()
	if not _initialized:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	# During a quick reversal both players may already be running.
	if worn and not _head.playing and _room.playing:
		_head.play(_room.get_playback_position())
	elif not worn and not _room.playing and _head.playing:
		_room.play(_head.get_playback_position())
	var target := 1.0 if worn else 0.0
	_fade = create_tween()
	_fade.tween_method(_apply_mix, _mix, target, crossfade_seconds)
	_fade.tween_callback(_stop_unused_player)

func _apply_mix(amount: float) -> void:
	_mix = amount
	_room.volume_db = room_volume_db + linear_to_db(1.0 - amount) if amount < 1.0 else SILENT_DB
	_head.volume_db = head_volume_db + linear_to_db(amount) if amount > 0.0 else SILENT_DB

func _stop_unused_player() -> void:
	if clicked:
		_room.stop()
	else:
		_head.stop()
