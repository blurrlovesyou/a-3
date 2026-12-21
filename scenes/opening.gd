# Controls only awakening scene and monologue 
	
extends CanvasLayer
	
signal opening_finished
	
@export var char_delay: float = 0.08
	
@export_group("Camera Timing")
@export var old_stack_turn_duration: float = 1.4
@export var computer_turn_duration: float = 1.0
@export var computer_zoom_fov: float = 45.0
@export var computer_hold_duration: float = 1.2
@export var fov_restore_duration: float = 0.5
	
@onready var player = get_parent().get_node_or_null("3dWorld/Player")
@onready var camera: Camera3D = get_parent().get_node_or_null("3dWorld/Player/Camera3D")
@onready var dialogue_node = get_parent().get_node_or_null("dialogue")
@onready var wake_target: Marker3D = get_parent().get_node_or_null("3dWorld/WakeLookTarget") as Marker3D
@onready var computer_target: Marker3D = get_parent().get_node_or_null("3dWorld/IntroLookTarget") as Marker3D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var date_label: Label = $BlackScreen/DateLabel
	
var player_process_mode: int
var normal_fov: float
var old_stack_turn_started := false
var old_stack_tween: Tween
	
	
func _ready() -> void:
	if player == null or camera == null or dialogue_node == null:
		push_error("Opening: Player, Camera3D or dialogue not found.")
		return
	if wake_target == null or computer_target == null:
		push_error("Opening: WakeLookTarget or IntroLookTarget not found.")
		return
	if not dialogue_node.has_signal("line_finished"):
		push_error("Opening: Main/dialogue must use dialogue.gd with line_finished.")
		return
	
	# Lock movement and mouse look until the final computer shot.
	player.is_locked_in = true
	player_process_mode = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED
	
	# Keep the original eye height; level the view without looking at the ceiling.
	normal_fov = camera.fov
	camera.rotation.x = 0.0
	camera.rotation.z = 0.0
	
	dialogue_node.line_finished.connect(_on_line_finished)
	dialogue_node.line_started.connect(_on_line_started)
	animation_player.animation_finished.connect(_on_fade_finished)
	
	date_label.visible_characters = 0
	animation_player.play("Screen Fading")
	_type_date()
	
	
func _type_date() -> void:
	for i in range(date_label.get_total_character_count()):
		await get_tree().create_timer(char_delay).timeout
		date_label.visible_characters = i + 1
	
	
func _on_fade_finished(animation_name: StringName) -> void:
	if animation_name != &"Screen Fading":
		return
	
	hide()
	await _run_monologue()
	
	
func _run_monologue() -> void:
	dialogue_node.manual_advance = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	await _play_sequence("awakening_cold")
	await _play_sequence("awakening_noise")
	
	dialogue_node.manual_advance = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	if old_stack_tween != null and old_stack_tween.is_running():
		await old_stack_tween.finished
	
	# Turn toward the screen and zoom, without changing camera height or tilt.
	var computer_turn: Tween = _turn_to(computer_target, computer_turn_duration, computer_zoom_fov)
	await computer_turn.finished
	await get_tree().create_timer(computer_hold_duration).timeout
	
	# Restore gameplay FOV but keep facing the computer.
	var restore := create_tween()
	restore.tween_property(camera, "fov", normal_fov, fov_restore_duration)
	await restore.finished
	
	player.process_mode = player_process_mode
	player.is_locked_in = false
	opening_finished.emit()
	
	
func _play_sequence(id: String) -> void:
	dialogue_node.play(id)
	while true:
		var finished_id: String = await dialogue_node.sequence_finished
		if finished_id == id:
			return
	
	
func _on_line_finished(id: String, _index: int, text: String) -> void:
	if id != "awakening_cold" or old_stack_turn_started:
		return
	if not text.contains("old stack as a heater"):
		return
	
	old_stack_turn_started = true
	old_stack_tween = _turn_to(wake_target, old_stack_turn_duration)
	
	
func _turn_to(target: Marker3D, duration: float, target_fov: float = -1.0) -> Tween:
	# Only turn the player's body around Y; no camera pitch, roll or height change.
	var direction: Vector3 = target.global_position - player.global_position
	direction.y = 0.0
	var start_yaw: float = player.rotation.y
	var end_yaw: float = atan2(-direction.x, -direction.z)
	
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_apply_yaw.bind(start_yaw, end_yaw), 0.0, 1.0, duration)
	if target_fov > 0.0:
		tween.tween_property(camera, "fov", target_fov, duration)
	return tween
	
	
func _apply_yaw(weight: float, start_yaw: float, end_yaw: float) -> void:
	player.rotation.y = lerp_angle(start_yaw, end_yaw, weight)
	
	

func _on_line_started(id: String, index: int, _text: String) -> void:
	if id == "awakening_noise" and index == 1:
		print("SCREEN SHAKE TRIGGERED!")
		ScreenShake.shake(0.7, 0.5)          # ScreenShake.shake(duration, intensity)
