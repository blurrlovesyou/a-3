# if wish to call screen shake at anypoint through out the game, use  ScreenShake.shake(duration, intensity)
# for example, ScreenShake.shake(2.0, 0.1)

extends Node

var _camera: Camera3D
var _remaining: float = 0.0
var _duration: float = 0.0
var _strength: float = 0.0
var _original_h: float = 0.0
var _original_v: float = 0.0


func _ready() -> void:
	set_process(false)


func shake(duration: float = 0.5, strength: float = 0.1) -> void:
	print("ScreenShake.shake() CALLED!")
	if duration <= 0.0 or strength <= 0.0:
		return

	var active_camera := get_viewport().get_camera_3d()
	if active_camera == null:
		push_warning("ScreenShake: No active Camera3D.")
		return

	# Reset an existing shake before starting another.
	if is_instance_valid(_camera) and _remaining > 0.0:
		_camera.h_offset = _original_h
		_camera.v_offset = _original_v

	_camera = active_camera
	_original_h = _camera.h_offset
	_original_v = _camera.v_offset

	_duration = duration
	_remaining = duration
	_strength = strength
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		set_process(false)
		return

	_remaining = maxf(_remaining - delta, 0.0)

	if _remaining <= 0.0:
		_camera.h_offset = _original_h
		_camera.v_offset = _original_v
		set_process(false)
		return

	var intensity: float = _strength * (_remaining / _duration)

	_camera.h_offset = _original_h + randf_range(-intensity, intensity)
	_camera.v_offset = _original_v + randf_range(-intensity, intensity)
