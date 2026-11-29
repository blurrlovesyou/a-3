class_name Server
extends Node3D

enum State {OFF, STABLE, ERROR}

@export var material: BaseMaterial3D
@export var state: State = State.STABLE:
	set(value):
		state = value
		_on_state_changed()

@export var off_textures: Array[Texture2D] = []
@export var red_texture: Texture2D
@export var stable_textures: Array[Texture2D] = []

@export var stable_interval: float = 0.06
@export var error_blink_interval: float = 0.08

var _timer: float = 0.0
var _error_red_on: bool = true

func _ready() -> void:
	_on_state_changed()

func _process(delta: float) -> void:
	if material == null:
		return

	match state:
		State.OFF:
			_timer += delta
			if _timer >= error_blink_interval:
				_timer = 0.0
				material.emission_texture = off_textures.pick_random()
		State.STABLE:
			_timer += delta
			if _timer >= stable_interval:
				_timer = 0.0
				material.emission_texture = stable_textures.pick_random()
		State.ERROR:
			_timer += delta
			if _timer >= error_blink_interval:
				_timer = 0.0
				_error_red_on = !_error_red_on
				material.emission_texture = red_texture if _error_red_on else off_textures[0]

func _on_state_changed() -> void:
	_timer = 0.0
	if material == null:
		return

	match state:
		State.OFF:
			if not off_textures.is_empty():
				material.emission_texture = off_textures.pick_random()
		State.STABLE:
			if not stable_textures.is_empty():
				material.emission_texture = stable_textures.pick_random()
		State.ERROR:
			_error_red_on = true
			material.emission_texture = red_texture

func set_state(new_state: State) -> void:
	state = new_state
