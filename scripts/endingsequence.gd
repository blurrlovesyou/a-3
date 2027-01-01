extends Node

signal explosion_started
signal dialogue_line(text: String)
signal bed_unlocked
signal ending_finished

# the terminal's /kill calls begin_from_computer() (stands the player up, then start_sequence()).
# the test key (Playtest.END_KEY, F6) only works while Playtest.HAND_IN is false.
# after the bed + thank you screen, sami's ending report plays on the black screen (the plot twist).
@export var play_report_after := true
@export var sequence_player: AudioStreamPlayer3D
@export var ambience_bus: StringName = &"datacenter"
@export var main_theme: AudioStream
@export_range(-60, 6) var theme_db := -8.0

@export_group("Alarms")
@export var alarm_1: Light3D
@export_range(0.1, 10.0, 0.05) var alarm_1_hz := 0.8
@export var alarm_2: Light3D
@export_range(0.1, 10.0, 0.05) var alarm_2_hz := 1.25
@export var alarm_3: Light3D
@export_range(0.1, 10.0, 0.05) var alarm_3_hz := 2.0
@export var spark_1: Light3D
@export var spark_2: Light3D
@export var spark_3: Light3D
@export var spark_rates_hz := Vector3(0.46, 0.61, 0.73)
@export var spark_color := Color(1.0, 0.87, 0.56)

@export_group("Explosion")
@export var blast_light: OmniLight3D
@export var blast_visual: Node3D
@export var peak_energy := 100.0
@export_range(0, 1, 0.01) var screen_flash := 0.18
@export var camera: Camera3D
## Maximum horizontal and vertical displacement in world units. Zero disables shake.
@export_range(0, 1, 0.005) var shake_strength := 0.24

@export_group("Aftermath")
@export var player_body: PhysicsBody3D
@export var bed_shape: CollisionShape3D
## Optional Label, Label3D or other visible prompt with its own text.
@export var bed_prompt: Node
@export var dialogue: CanvasLayer
## Assign the root of your end screen, with its children and theme.
@export var thank_you_control: Control
@export var quit_on_finish := true

const GOODNIGHT := "goodnight"
const REACTION := "uh_oh"
const FIRST_ALARM := 0.5
const FLASH := 20.7
const IMPACT := 21.0
const STILL := 33.0

var _area: Area3D
var _ui: CanvasLayer
var _wash: ColorRect
var _black: ColorRect
var _reacted := false
var _music: AudioStreamPlayer
var _started := false
var _running := false
var _audio_done := false
var _exploded := false
var _can_sleep := false
var _time := 0.0
var _latency := 0.0
var _offset := Vector2.ZERO
var _bus_db := 0.0
var _bus_changed := false
var _noise := FastNoiseLite.new()


func _ready() -> void:
	add_to_group("ending_sequence")
	_ui = CanvasLayer.new()
	_ui.layer = 120
	add_child(_ui)
	_wash = _rect(Color(1.0, 0.9, 0.72))
	if not bed_prompt:
		bed_prompt = _label(0.9, 22)
		bed_prompt.set("text", "[E] Go to bed")
	if not (bed_prompt is CanvasItem or bed_prompt is Node3D):
		push_error("Choose a visible bed prompt such as Label or Label3D.")
		return
	bed_prompt.set("visible", false)
	_black = _rect(Color.BLACK)
	if thank_you_control:
		thank_you_control.hide()
	else:
		push_warning("No Thank You Control assigned. The ending will stay black.")
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.stream = main_theme
	_music.volume_db = theme_db
	if blast_light:
		blast_light.hide()
	if blast_visual:
		blast_visual.hide()
	for light in [spark_1, spark_2, spark_3]:
		if light:
			light.hide()
	if bed_shape:
		_area = bed_shape.get_parent() as Area3D
		bed_shape.set_deferred("disabled", true)
		if _area:
			_area.set_deferred("monitoring", true)
	if not _area or not player_body:
		push_error("Assign the player body and the bed Area3D's CollisionShape3D.")
	_noise.frequency = 1.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if Playtest.DEV_KEYS and event.keycode == Playtest.END_KEY:
			start_sequence()
		elif event.keycode == KEY_E and _in_range():
			get_viewport().set_input_as_handled()
			_sleep()


# called by the terminal when the player types /kill: leave the computer first, then the ending starts
func begin_from_computer() -> void:
	if _started:
		return
	get_tree().call_group("event_manager", "stop_run")
	_remove_headphones()
	get_tree().call_group("computer_area", "force_exit")
	await get_tree().create_timer(1.6).timeout
	start_sequence()


# takes the headphones off, stops the computer music and makes sure they can't be put back on
func _remove_headphones() -> void:
	for headphones in get_tree().get_nodes_in_group("music_headphones"):
		if headphones.has_method("reset_headphones"):
			headphones.call("reset_headphones")
		if headphones.has_method("music_playing") and headphones.call("music_playing"):
			headphones.call("toggle_music")
		if "input_ray_pickable" in headphones:
			headphones.set("input_ray_pickable", false)


# slowly turns the player's head towards the bed, so they know where to go
func _look_at_bed() -> void:
	if not player_body or not bed_shape:
		return
	var head := camera if camera else get_viewport().get_camera_3d()
	if head == null:
		return
	var direction := bed_shape.global_position - head.global_position
	var target_yaw := atan2(-direction.x, -direction.z)
	var flat := Vector2(direction.x, direction.z).length()
	var target_pitch := clampf(atan2(direction.y, flat), deg_to_rad(-40), deg_to_rad(40))
	var locked: bool = "is_locked_in" in player_body
	if locked:
		player_body.set("is_locked_in", true)
	var start_yaw := player_body.rotation.y
	var start_pitch := head.rotation.x
	var tween := create_tween()
	tween.tween_method(func(weight: float) -> void:
		player_body.rotation.y = lerp_angle(start_yaw, target_yaw, weight)
		head.rotation.x = lerpf(start_pitch, target_pitch, weight)
	, 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	if locked:
		player_body.set("is_locked_in", false)


func start_sequence() -> void:
	if _started:
		return
	if not dialogue or not dialogue.has_method("play") or not dialogue.has_signal("all_finished") or not dialogue.has_signal("line_started"):
		push_error("Assign the dialogue CanvasLayer to DatacenterEnding.")
		return
	var script: Script = dialogue.get_script()
	var sequences: Dictionary = script.get_script_constant_map().get("SEQUENCES", {})
	if not sequences.has(GOODNIGHT) or not sequences.has(REACTION):
		push_error("Add uh_oh and goodnight to the dialogue SEQUENCES dictionary.")
		return
	if not sequence_player or not sequence_player.stream:
		push_error("Assign an AudioStreamPlayer3D with a non-looping stream.")
		return
	if not _area or not player_body or not _black:
		push_error("Check the bed, prompt and player assignments.")
		return
	var index := AudioServer.get_bus_index(ambience_bus)
	if index <= 0 or sequence_player.bus == ambience_bus:
		push_error("Use a separate datacenter bus for ambience and Master for the sequence.")
		return
	if not camera:
		camera = get_viewport().get_camera_3d()
	_bus_db = AudioServer.get_bus_volume_db(index)
	dialogue.connect("line_started", _forward_line)
	_started = true
	_running = true
	_latency = AudioServer.get_output_latency()
	sequence_player.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	sequence_player.play(0.0)


func _on_finished() -> void:
	_audio_done = true


func _process(delta: float) -> void:
	if _can_sleep:
		bed_prompt.set("visible", _in_range())
	if not _running:
		return
	# Keep moving through the shake tail even if the recording ends early.
	if _audio_done or not sequence_player.playing:
		_audio_done = true
		_time += delta
	elif not sequence_player.stream_paused:
		var position := sequence_player.get_playback_position()
		position += AudioServer.get_time_since_last_mix() - _latency
		_time = maxf(_time, position)
	_ambience(_time)
	_lights(_time)
	if not _reacted and _time >= FIRST_ALARM:
		_reacted = true
		dialogue.call("play", REACTION)
	_shake(_time)
	if _audio_done and _time >= STILL:
		_running = false
		_aftermath()


func _ambience(t: float) -> void:
	if t < 18.0:
		return
	var index := AudioServer.get_bus_index(ambience_bus)
	if index > 0:
		_bus_changed = true
		var gain := 1.0 - smoothstep(18.0, 18.5, t)
		AudioServer.set_bus_volume_db(index, _bus_db + linear_to_db(maxf(gain, 0.00001)))


func _blink(light: Light3D, age: float, hz: float, color: Color, duty: float) -> void:
	if light and age >= 0.0:
		light.light_color = color
		light.visible = fposmod(age * hz, 1.0) < duty


func _lights(t: float) -> void:
	if t < FLASH:
		_blink(alarm_1, t - FIRST_ALARM, alarm_1_hz, Color.RED, 0.5)
		_blink(alarm_2, t - 8.0, alarm_2_hz, Color.RED, 0.5)
		_blink(alarm_3, t - 11.5, alarm_3_hz, Color.RED, 0.5)
		_blink(spark_1, t - 11.5, spark_rates_hz.x, spark_color, 0.13)
		_blink(spark_2, t - 11.5, spark_rates_hz.y, spark_color, 0.19)
		_blink(spark_3, t - 11.5, spark_rates_hz.z, spark_color, 0.09)
		return
	if not _exploded:
		_exploded = true
		for light in [alarm_1, alarm_2, alarm_3, spark_1, spark_2, spark_3]:
			if light:
				light.hide()
		if blast_visual:
			blast_visual.show()
			if blast_visual is GPUParticles3D or blast_visual is CPUParticles3D:
				blast_visual.call("restart")
		explosion_started.emit()
	var age := t - FLASH
	var intensity := (
		0.85 * (1.0 - smoothstep(1.0, 3.0, age))
		+ 0.15 * (1.0 - smoothstep(3.0, 15.0, age))
	)
	if blast_light:
		blast_light.visible = intensity > 0.0
		blast_light.light_color = Color.WHITE.lerp(
			Color(1.0, 0.2, 0.03),
			smoothstep(0.3, 2.0, age)
		)
		blast_light.light_energy = peak_energy * intensity
	if blast_visual and age >= 3.0:
		blast_visual.hide()
	_wash.modulate.a = screen_flash * (1.0 - smoothstep(0.35, 2.5, age))


func _strength(t: float) -> float:
	if t < 0.5:
		return 0.0
	if t < 11.5:
		return lerpf(0.025, 0.21, smoothstep(0.5, 11.5, t))
	if t < IMPACT:
		return 0.48 * (1.0 - smoothstep(18.0, 18.6, t))
	return 1.0 - smoothstep(26.0, STILL, t)


func _shake(t: float) -> void:
	if not camera:
		return
	var amount := shake_strength * _strength(t)
	var next_offset := Vector2(
		_noise.get_noise_2d(t * 19.0, 17.0),
		_noise.get_noise_2d(t * 23.0, 61.0)
	) * amount
	camera.h_offset += next_offset.x - _offset.x
	camera.v_offset += next_offset.y - _offset.y
	_offset = next_offset


func _aftermath() -> void:
	if _music.stream:
		_music.play()
	# Wait through any earlier queued lines and respect manual advance.
	dialogue.connect("all_finished", _unlock_bed, CONNECT_ONE_SHOT)
	dialogue.call("play", GOODNIGHT)


func _forward_line(id: String, _index: int, text: String) -> void:
	if id == GOODNIGHT or id == REACTION:
		dialogue_line.emit(text)


func _unlock_bed() -> void:
	# An explicit dialogue.stop() also empties the queue, avoiding a soft lock.
	dialogue.disconnect("line_started", _forward_line)
	_look_at_bed()
	bed_shape.set_deferred("disabled", false)
	_can_sleep = true
	bed_unlocked.emit()


func _in_range() -> bool:
	return _can_sleep and _area.overlaps_body(player_body)


func _sleep() -> void:
	_can_sleep = false
	bed_prompt.set("visible", false)
	bed_shape.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(_black, "modulate:a", 1.0, 5.0)
	if thank_you_control:
		tween.tween_callback(_show_end_screen)
		tween.tween_property(thank_you_control, "modulate:a", 1.0, 1.0)
	else:
		tween.tween_interval(1.0)
	tween.tween_interval(3.0)
	if thank_you_control:
		tween.tween_property(thank_you_control, "modulate:a", 0.0, 5.0)
	else:
		tween.tween_interval(5.0)
	tween.parallel().tween_method(_fade_music, 1.0, 0.0, 5.0)
	await tween.finished
	if thank_you_control:
		thank_you_control.hide()
	_music.stop()
	ending_finished.emit()
	if play_report_after:
		# the calm is over: no music, a few seconds of nothing, then the report types in on the black screen
		await get_tree().create_timer(3.5).timeout
		var report := get_tree().get_first_node_in_group("ending_report")
		if report and report.has_method("start_report"):
			report.call("start_report")
			return          # the report quits the game itself when the player presses space
	if quit_on_finish:
		get_tree().quit()


func _show_end_screen() -> void:
	# Draw above the blackout even if the original HUD is on a lower layer.
	var layer := thank_you_control.get_canvas_layer_node()
	if not layer or layer.layer <= _ui.layer:
		thank_you_control.reparent(_ui, false)
		thank_you_control.z_index = 1
	thank_you_control.modulate.a = 0.0
	thank_you_control.show()


func _fade_music(gain: float) -> void:
	_music.volume_db = theme_db + linear_to_db(maxf(gain, 0.00001))


func _rect(tint: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = tint
	rect.modulate.a = 0.0
	_ui.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


func _label(y: float, size_px: int) -> Label:
	var label := Label.new()
	_ui.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.anchor_left = 0.05
	label.anchor_right = 0.95
	label.anchor_top = y - 0.06
	label.anchor_bottom = y + 0.06
	return label


func _exit_tree() -> void:
	if is_instance_valid(camera):
		camera.h_offset -= _offset.x
		camera.v_offset -= _offset.y
	if _bus_changed:
		var index := AudioServer.get_bus_index(ambience_bus)
		if index > 0:
			AudioServer.set_bus_volume_db(index, _bus_db)
