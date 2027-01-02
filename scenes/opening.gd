# Controls only the awakening scene and the monologue
extends CanvasLayer

signal opening_finished
signal notification_cue          # fires when the notification sound plays (hook the computer lighting up on this)

@export var char_delay: float = 0.08
@export var notification_sound: AudioStream     # use the same sound as the chat notification
@export var yawn_volume_db := -16.0             # lower = quieter (0 = full volume, -20 = very quiet)
@export var yawn_sound: AudioStream             # plays at the first blink

@export_group("Camera Timing")
@export var sit_up_duration: float = 5.0       # slow: runs together with the fade-in
@export var sit_up_start_pitch: float = 0.60    # radians the camera starts tilted up
@export var sit_up_start_drop: float = 2.5    # metres the camera starts lower than eye height
@export var blink_count: int = 3
@export var window_turn_duration: float = 1.4
@export var window_zoom_fov: float = 55.0
@export var server_turn_duration: float = 1.2
@export var computer_turn_duration: float = 1.0
@export var computer_zoom_fov: float = 45.0
@export var computer_hold_duration: float = 0.8
@export var fov_restore_duration: float = 0.5

@onready var player = get_parent().get_node_or_null("3dWorld/Player")
@onready var camera: Camera3D = get_parent().get_node_or_null("3dWorld/Player/Camera3D")
@onready var dialogue_node = get_parent().get_node_or_null("dialogue")
@onready var server_target: Marker3D = get_parent().get_node_or_null("3dWorld/WakeLookTarget") as Marker3D   # the old server in the corner
@onready var computer_target: Marker3D = get_parent().get_node_or_null("3dWorld/IntroLookTarget") as Marker3D
@onready var window_target: Marker3D = get_parent().get_node_or_null("3dWorld/WindowLookTarget") as Marker3D  # new: add this in the 3d scene
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var date_label: Label = $BlackScreen/DateLabel

var player_process_mode: int
var normal_fov: float
var _blink_rect: ColorRect
var _audio: AudioStreamPlayer
var _sit_tween: Tween


func _ready() -> void:
	if Playtest.SKIP_INTRO:
		hide()
		return
	if player == null or camera == null or dialogue_node == null:
		push_error("Opening: Player, Camera3D or dialogue not found.")
		return
	if server_target == null or computer_target == null:
		push_error("Opening: WakeLookTarget or IntroLookTarget not found.")
		return
	if window_target == null:
		push_warning("Opening: no 3dWorld/WindowLookTarget found, skipping the window shot.")

	# Lock movement and mouse look until the final computer shot.
	player.is_locked_in = true
	player_process_mode = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED

	normal_fov = camera.fov
	camera.rotation.z = 0.0

	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_build_blink_layer()

	animation_player.animation_finished.connect(_on_fade_finished)
	_start_sit_up()      # camera rises while the black screen fades out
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
	dialogue_node.manual_advance = true          # click to continue
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 1. wake up: sit up with a few blinks
	await _blinks()
	await _play_sequence("wake")

	# 2. look out of the window and zoom in a little
	if window_target != null:
		await _turn_to(window_target, window_turn_duration, window_zoom_fov).finished
	await _play_sequence("window")

	# 3. look at the server in the corner
	await _turn_to(server_target, server_turn_duration, normal_fov).finished
	await _play_sequence("server")

	# 4. notification: sound, then pan to the computer and zoom in
	if notification_sound != null:
		_audio.volume_db = -12.0
		_audio.stream = notification_sound
		_audio.play()
	notification_cue.emit()
	await get_tree().create_timer(0.6).timeout
	await _turn_to(computer_target, computer_turn_duration, computer_zoom_fov).finished
	await _play_sequence("notification")

	dialogue_node.manual_advance = true          # all dialogue stays click to continue
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().create_timer(computer_hold_duration).timeout

	# give control back, facing the computer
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


# camera starts low and tilted up (lying in bed) and slowly rises to eye height.
# this starts in _ready, so it runs together with the fade-out and doesn't jump
func _start_sit_up() -> void:
	var end_y: float = camera.position.y
	camera.position.y = end_y - sit_up_start_drop
	camera.rotation.x = sit_up_start_pitch

	_sit_tween = create_tween().set_parallel(true)
	_sit_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sit_tween.tween_property(camera, "position:y", end_y, sit_up_duration)
	_sit_tween.tween_property(camera, "rotation:x", 0.0, sit_up_duration)


# a few blinks (and a yawn) once the fade is done
func _blinks() -> void:
	if yawn_sound != null:
		_audio.volume_db = yawn_volume_db
		_audio.stream = yawn_sound
		_audio.play()
	for i in blink_count:
		await get_tree().create_timer(0.25 + 0.15 * i).timeout
		await _blink()
	if _sit_tween != null and _sit_tween.is_running():
		await _sit_tween.finished


func _blink() -> void:
	_blink_rect.color.a = 0.0
	var t := create_tween()
	t.tween_property(_blink_rect, "color:a", 1.0, 0.09)
	t.tween_interval(0.05)
	t.tween_property(_blink_rect, "color:a", 0.0, 0.14)
	await t.finished


func _build_blink_layer() -> void:
	# its own layer (below the dialogue at layer 10), so it still shows after this node hides
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	_blink_rect = ColorRect.new()
	_blink_rect.color = Color(0, 0, 0, 0)
	_blink_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_blink_rect)
	_blink_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _turn_to(target: Marker3D, duration: float, target_fov: float = -1.0) -> Tween:
	# turns the player's body around Y, and tilts the camera up or down to face the target
	var direction: Vector3 = target.global_position - player.global_position
	var start_yaw: float = player.rotation.y
	var end_yaw: float = atan2(-direction.x, -direction.z)
	var end_pitch: float = 0.0    # keep it level, like before (change this if the window is far above eye height)

	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_apply_yaw.bind(start_yaw, end_yaw), 0.0, 1.0, duration)
	tween.tween_property(camera, "rotation:x", end_pitch, duration)
	if target_fov > 0.0:
		tween.tween_property(camera, "fov", target_fov, duration)
	return tween


func _apply_yaw(weight: float, start_yaw: float, end_yaw: float) -> void:
	player.rotation.y = lerp_angle(start_yaw, end_yaw, weight)
