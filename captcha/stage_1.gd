extends Node2D

signal stage_cleared
@warning_ignore("unused_signal")
signal stage_failed

@export var success_label: CanvasItem
@export var success_animation: AnimationPlayer
@export var success_animation_name: StringName = &"pop"

@onready var slider: Area2D = $Slider
@onready var end_zone: Area2D = $EndZone

var completed: bool = false


func _ready() -> void:
	if not end_zone.area_entered.is_connected(_on_end_zone_area_entered):
		end_zone.area_entered.connect(_on_end_zone_area_entered)
	_hide_success()


func _on_end_zone_area_entered(area: Area2D) -> void:
	if completed or area != slider or not is_visible_in_tree():
		return

	completed = true
	slider.lock_slider()
	_show_success()
	stage_cleared.emit()


func reset_stage() -> void:
	completed = false
	slider.reset_slider()
	_hide_success()


func lock_stage() -> void:
	completed = true
	slider.lock_slider()


func set_input_suspended(suspended: bool) -> void:
	slider.set_input_suspended(suspended)


func _show_success() -> void:
	if success_label != null:
		success_label.show()
	if success_animation != null and success_animation.has_animation(success_animation_name):
		success_animation.stop()
		success_animation.play(success_animation_name)
		success_animation.advance(0.0)


func _hide_success() -> void:
	if success_animation != null:
		success_animation.stop()
	if success_label != null:
		success_label.hide()
