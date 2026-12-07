extends MeshInstance3D

@export var turn_on_player: AudioStreamPlayer3D

var _mat: StandardMaterial3D


func _ready() -> void:
	_mat = get_active_material(0).duplicate()
	set_surface_override_material(0, _mat)
	_mat.emission_enabled = true
	_set_light(false)


func _set_light(on: bool) -> void:
	_mat.emission_energy_multiplier = 1.0 if on else 0.01
	if on:
		turn_on_player.play()


func _on_webcamevent_webcam_ended() -> void:
	_set_light(false)


func _on_webcamevent_webcam_started() -> void:
	_set_light(true)
