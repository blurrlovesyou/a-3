extends Area2D

signal released_early
signal slider_moved(from_pos: Vector2, to_pos: Vector2)

@export var horizontal_only: bool = true
@export var fail_on_release: bool = false
@export var travel_distance: float = 405.0
@export var max_speed: float = 400.0
@export var poll_release_safety: bool = true

@onready var slider_art: Sprite2D = $SliderArt

var start_position: Vector2 = Vector2.ZERO
var dragging: bool = false
var locked: bool = false
var input_suspended: bool = false
var grab_offset: Vector2 = Vector2.ZERO
var _mouse_viewport_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	start_position = position


func _input(event: InputEvent) -> void:
	var mouse_event := event as InputEventMouse
	if mouse_event == null:
		return
	_mouse_viewport_pos = mouse_event.position

	if locked or input_suspended or not is_visible_in_tree():
		return

	var mouse_button := event as InputEventMouseButton
	if mouse_button == null or mouse_button.button_index != MOUSE_BUTTON_LEFT:
		return

	if mouse_button.pressed:
		if not dragging and _is_mouse_over_slider():
			dragging = true
			grab_offset = position - _get_mouse_in_parent()
	elif dragging:
		_release()


func _process(delta: float) -> void:
	if not dragging:
		return

	if locked or input_suspended or not is_visible_in_tree():
		dragging = false
		return

	if poll_release_safety and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_release()
		return

	var target: Vector2 = _get_mouse_in_parent() + grab_offset

	if horizontal_only:
		target.x = clampf(target.x, start_position.x, start_position.x + travel_distance)
		target.y = start_position.y

	var old_global: Vector2 = global_position
	position = position.move_toward(target, max_speed * delta)

	if not global_position.is_equal_approx(old_global):
		slider_moved.emit(old_global, global_position)


func _release() -> void:
	dragging = false
	if fail_on_release:
		released_early.emit()


func _get_mouse_in_parent() -> Vector2:
	var parent_item := get_parent() as CanvasItem
	if parent_item != null:
		return parent_item.get_global_transform_with_canvas().affine_inverse() * _mouse_viewport_pos
	return get_global_transform_with_canvas().affine_inverse() * _mouse_viewport_pos


func _is_mouse_over_slider() -> bool:
	if slider_art == null or slider_art.texture == null:
		return false
	var mouse_on_sprite: Vector2 = slider_art.get_global_transform_with_canvas().affine_inverse() * _mouse_viewport_pos
	return slider_art.get_rect().has_point(mouse_on_sprite)


func lock_slider() -> void:
	dragging = false
	locked = true


func reset_slider() -> void:
	dragging = false
	locked = false
	input_suspended = false
	grab_offset = Vector2.ZERO
	position = start_position


func cancel_drag() -> void:
	dragging = false


func set_input_suspended(suspended: bool) -> void:
	input_suspended = suspended
	if suspended:
		cancel_drag()
