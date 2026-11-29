extends StaticBody3D

@export var target_mesh: MeshInstance3D

var clicked := false


func _ready() -> void:
	AudioServer.set_bus_bypass_effects(AudioServer.get_bus_index("outside"), true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		reset_headphones()


func _input_event(_camera: Camera3D, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if not clicked and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked = true
		target_mesh.visible = false
		AudioServer.set_bus_bypass_effects(AudioServer.get_bus_index("outside"), false)


func reset_headphones() -> void:
	clicked = false
	target_mesh.visible = true
	AudioServer.set_bus_bypass_effects(AudioServer.get_bus_index("outside"), true)
