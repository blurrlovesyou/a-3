extends Area3D

@export_group("Camera Target")
@export var camera_target: Marker3D #positino for camera
@export var transition_time := 1.0
@export var camera_follow_amount := 0.20
@export var camera_follow_speed := 10.0

@export_group("UI References")
@export var computer_screen: Control
@export var interaction_label: Label
@export var screen_input: ScreenInput
@export var server: Server
@export var keysmousesfx: Node3D

var player: CharacterBody3D = null
var camera: Camera3D = null
var can_interact := false
var is_using_computer := false
var is_transitioning := false

var original_camera_transform: Transform3D #original locaiton of camera before entering


var _hint: Label
var _hint_shows := 0


func _ready():
	add_to_group("computer_area")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if computer_screen:
		computer_screen.hide()
	if interaction_label:
		interaction_label.hide()


func _unhandled_input(event):
	if is_using_computer:
		if not is_transitioning and (event.is_action_pressed("ui_cancel")):
			exit_computer()
		return

	if can_interact and event.is_action_pressed("interact"):
		enter_computer()


func _on_body_entered(body: Node3D):
	if body is CharacterBody3D:
		player = body
		camera = player.get_node_or_null("Camera3D") # Assumes camera is a child of the player
		if camera:
			can_interact = true
			if interaction_label:
				interaction_label.show()


func _on_body_exited(body: Node3D):
	if body == player:
		can_interact = false
		if interaction_label:
			interaction_label.hide()
		player = null
		camera = null


func enter_computer():
	is_using_computer = true
	is_transitioning = true
	get_tree().call_group("event_manager", "set_player_at_computer", true) #start event manager
	keysmousesfx.set_player_at_computer(true)

	#tell player scritp to freeze
	if "is_locked_in" in player:
		player.is_locked_in = true

	original_camera_transform = camera.global_transform
	
	camera.zoom_strength = camera.computer_zoom_strength

	if interaction_label:
		interaction_label.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


	var start_transform = camera.global_transform
	var target_transform = camera_target.global_transform
	var start_quat = start_transform.basis.get_rotation_quaternion()
	var target_quat = target_transform.basis.get_rotation_quaternion()

	var tween = create_tween()
	tween.tween_method(
		func(weight: float):
			camera.global_transform.origin = start_transform.origin.lerp(target_transform.origin, weight)
			var interpolated_quat = start_quat.slerp(target_quat, weight)
			camera.global_transform.basis = Basis(interpolated_quat),
		0.0,
		1.0,
		transition_time
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_callback(func():
		if computer_screen:
			computer_screen.show()
		if screen_input:
			screen_input.set_active(true)
		is_transitioning = false
		_show_hint()
	)
	
	if server.state == Server.State.OFF:
		server.set_state(Server.State.STABLE) #turn on serverlights


# used by the ending: stand the player up from the computer
func force_exit() -> void:
	if is_using_computer and not is_transitioning:
		exit_computer()


# short help line while sitting at the computer (the first 3 times)
func _show_hint() -> void:
	if _hint_shows >= 3 or interaction_label == null:
		return
	_hint_shows += 1
	if _hint == null:
		_hint = Label.new()
		_hint.label_settings = interaction_label.label_settings
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint.text = "[hold right click to zoom in]   [esc to get up]\n(mac trackpad: two-finger click)"
		interaction_label.get_parent().add_child(_hint)
		_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_hint.offset_left = -320.0
		_hint.offset_right = 320.0
		_hint.offset_top = -110.0
		_hint.offset_bottom = -50.0
	_hint.modulate.a = 0.0
	_hint.show()
	var tween := create_tween()
	tween.tween_property(_hint, "modulate:a", 1.0, 0.6)
	tween.tween_interval(6.0)
	tween.tween_property(_hint, "modulate:a", 0.0, 1.0)
	tween.tween_callback(_hint.hide)


func exit_computer():
	if not player or not camera:
		return
	
	keysmousesfx.set_player_at_computer(false)
	get_tree().call_group("event_manager", "set_player_at_computer", false) #i paused my game to be here
	if screen_input:
		screen_input.set_active(false)
		
	is_transitioning = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var start_transform = camera.global_transform
	var target_transform = original_camera_transform

	var start_quat = start_transform.basis.get_rotation_quaternion()
	var target_quat = target_transform.basis.get_rotation_quaternion()

	var tween = create_tween()
	tween.tween_method(
		func(weight: float):
			camera.global_transform.origin = start_transform.origin.lerp(target_transform.origin, weight)
			var interpolated_quat = start_quat.slerp(target_quat, weight)
			camera.global_transform.basis = Basis(interpolated_quat),
		0.0,
		1.0,
		transition_time
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_callback(func():
		if "is_locked_in" in player:
			player.is_locked_in = false
		is_using_computer = false
		is_transitioning = false
		camera.zoom_strength = 1.0
	)


func _process(delta):
	if not is_using_computer or is_transitioning or not computer_screen or not computer_screen.visible or not camera or not camera_target:
		return

	var viewport_size = get_viewport().get_visible_rect().size
	var mouse_position = get_viewport().get_mouse_position()
	var mouse_offset = (mouse_position / viewport_size) - Vector2(0.5, 0.5)

	var base_euler = camera_target.global_rotation

	var default_fov: float = camera.get("default_fov") if "default_fov" in camera else camera.fov
	var aspect: float = viewport_size.x / viewport_size.y
	var ndc := Vector2(mouse_offset.x * 2.0, -mouse_offset.y * 2.0) # -1..1, y up
	var t0 := tan(deg_to_rad(default_fov) * 0.5)
	var t1 := tan(deg_to_rad(camera.fov) * 0.5)
	var zoom_yaw := -(atan(ndc.x * aspect * t0) - atan(ndc.x * aspect * t1))
	var zoom_pitch := atan(ndc.y * t0) - atan(ndc.y * t1)

	var target_euler = base_euler + Vector3(
		-mouse_offset.y * camera_follow_amount + zoom_pitch,
		-mouse_offset.x * camera_follow_amount + zoom_yaw,
		0.0
)

	var target_quat = Basis.from_euler(target_euler).get_rotation_quaternion()
	var current_quat = camera.global_transform.basis.get_rotation_quaternion()

	camera.global_transform.basis = Basis(current_quat.slerp(target_quat, camera_follow_speed * delta))
