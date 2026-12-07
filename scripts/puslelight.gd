extends OmniLight3D

@export var min_energy: float = 0.5
@export var max_energy: float = 2.0
@export var pulse_speed: float = 1.5

var _time: float = 0.0

func _process(delta: float) -> void:
	_time += delta * pulse_speed
	var weight: float = (sin(_time) + 1.0) * 0.5
	light_energy = lerp(min_energy, max_energy, weight)
