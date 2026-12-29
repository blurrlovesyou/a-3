extends Camera3D

@export var game_scene: PackedScene
@export var datacenter_bus: StringName = &"datacenter"
@export var player_camera_path := NodePath("3dWorld/Player/Camera3D")
@export_range(0.0, 90.0) var sweep_degrees := 16.0
@export_range(1.0, 120.0) var seconds_per_sweep := 15.0
@export_range(0.1, 15.0) var title_fade_in := 2.0
@export_range(0.1, 15.0) var fade_to_black := 5.0
@export_range(0.1, 15.0) var game_fade_in := 5.0

@export_group("Pixel Filter")
@export var pixel_effect: ColorRect
# Angular speeds in radians per second. The default pan peaks at 0.0585.
@export var rotation_start_speed := 0.005
@export var rotation_max_speed := 0.08
@export_range(0.1, 50.0) var rotation_smoothing := 8.0

@export_group("Title Music")
@export var title_music: AudioStream
@export_range(-80.0, 0.0) var music_volume_db := -10.0

var _previous_rotation: Quaternion
var _rotation_amount := 0.0
var _shader: ShaderMaterial
var _reveal: Tween
var _black := ColorRect.new()
var _center: float
var _elapsed := 0.0
var _starting := false
var _transition := SceneTransition.new()


func _enter_tree() -> void:
	# Set levels before child audio players start.
	_transition.prepare(datacenter_bus)


func _ready() -> void:
	add_child(_transition)
	_transition.layer = 128
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition.add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_center = rotation.y
	_pan(0.0)
	make_current()
	var music := AudioStreamPlayer.new()
	music.stream = title_music
	music.volume_db = music_volume_db
	music.bus = &"Master"
	add_child(music)
	music.play()
	_previous_rotation = global_basis.orthonormalized().get_rotation_quaternion()
	if pixel_effect != null and pixel_effect.material is ShaderMaterial:
		_shader = pixel_effect.material.duplicate() as ShaderMaterial
		pixel_effect.material = _shader
		_shader.set_shader_parameter("rotation_amount", 0.0)
	else:
		push_warning("Assign a Pixel Effect ColorRect with a ShaderMaterial.")
	_reveal = create_tween()
	_reveal.tween_property(_black, "color:a", 0.0, title_fade_in)
	_transition.fade(_transition.normal_gain, title_fade_in)
	var scene := get_tree().current_scene
	if game_scene == null or (scene != null and game_scene.resource_path == scene.scene_file_path):
		push_error("Assign the gameplay scene on the title camera.")
		set_process_input(false)


func _process(delta: float) -> void:
	_elapsed += delta
	_pan(_elapsed)
	if current and _shader != null:
		_update_pixel_effect(delta)


func _update_pixel_effect(delta: float) -> void:
	var orientation := global_basis.orthonormalized().get_rotation_quaternion()
	var change := _previous_rotation.inverse() * orientation
	_previous_rotation = orientation
	# atan2 preserves tiny per-frame angles during slow pans at high frame rates.
	var vector_length := Vector3(change.x, change.y, change.z).length()
	var angle := 2.0 * atan2(vector_length, absf(change.w))
	var speed := angle / maxf(delta, 0.0001)
	var span := maxf(rotation_max_speed - rotation_start_speed, 0.0001)
	var target := clampf((speed - rotation_start_speed) / span, 0.0, 1.0)
	_rotation_amount = lerpf(_rotation_amount, target, 1.0 - exp(-rotation_smoothing * delta))
	_shader.set_shader_parameter("rotation_amount", _rotation_amount)


func _pan(seconds: float) -> void:
	var angle := deg_to_rad(sweep_degrees) * cos(PI * seconds / seconds_per_sweep)
	rotation.y = _center + angle


func _input(event: InputEvent) -> void:
	if _starting or not event is InputEventKey:
		return
	if event.pressed and not event.echo and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_start_game()


func _start_game() -> void:
	_starting = true
	if _reveal.is_valid():
		_reveal.kill()
	_transition.fade(0.0, fade_to_black)
	var cover := create_tween()
	cover.tween_property(_black, "color:a", 1.0, fade_to_black)
	await cover.finished
	_transition.set_gain(0.0)
	# Keep the blackout and audio alive across the scene change.
	var tree := get_tree()
	_transition.reparent(tree.root)
	var result := tree.change_scene_to_packed(game_scene)
	if result != OK:
		_transition.reparent(self)
		_transition.fade(_transition.normal_gain, title_fade_in)
		_black.color.a = 0.0
		_starting = false
		push_error("Cannot open gameplay scene. " + error_string(result))
		return
	_transition.enter_game(game_fade_in, player_camera_path)


class SceneTransition extends CanvasLayer:
	var normal_gain: float
	var _bus := -1
	var _tween: Tween

	func prepare(bus_name: StringName) -> void:
		normal_gain = db_to_linear(AudioServer.get_bus_volume_db(0))
		_bus = AudioServer.get_bus_index(bus_name)
		if _bus > 0:
			AudioServer.set_bus_mute(_bus, true)
		else:
			push_warning("Check the datacenter bus name and capitalization.")
		set_gain(0.0)

	func set_gain(gain: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(gain, 0.00001)))

	func fade(target: float, seconds: float) -> Tween:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		var current := db_to_linear(AudioServer.get_bus_volume_db(0))
		_tween = create_tween()
		_tween.tween_method(set_gain, current, target, seconds)
		return _tween

	func enter_game(seconds: float, camera_path: NodePath) -> void:
		if _bus > 0:
			AudioServer.set_bus_mute(_bus, false)
		var tree := get_tree()
		await tree.process_frame
		while tree.current_scene == null:
			await tree.process_frame
		var camera := tree.current_scene.get_node_or_null(camera_path) as Camera3D
		if camera != null:
			camera.make_current()
		else:
			push_warning("Check Player Camera Path on the title scene.")
		# Keep the viewport covered through the first gameplay frame.
		await RenderingServer.frame_post_draw
		hide()
		await fade(normal_gain, seconds).finished
		queue_free()
