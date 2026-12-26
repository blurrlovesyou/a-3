extends Control

signal succeeded
signal failed

@export var server: Server
@export var camera: Camera3D
@export var vent: Node3D
@export var vent_material: BaseMaterial3D
@export var tab: Control
@export var ui_theme: Theme
@export var temperature_label: Label
@export var popup_sfx: AudioStream
@export var blow_sfx: Array[AudioStream] = []
@export var gasp_sfx: AudioStream
@export var reach := 2.2
@export var start_temp := 86.0
@export var safe_temp := 45.0
@export var max_temp := 110.0
@export var heat_per_second := 1.6
@export var cooling_per_blow := 7.0
@export var breath_cost := 20.0
@export var recovery_per_second := 25.0
@export var gasp_duration := 3.0

var _manager: Node
var _active := false
var _temp := 0.0:
	set(value):
		_temp = value
		if vent_material:
			vent_material.emission_energy_multiplier = 1.2 * clampf(inverse_lerp(safe_temp, max_temp, value), 0.0, 1.0)
var _breath := 100.0
var _gasp := 0.0
var _refresh := 0.0
var _bus := -1
var _effect := -1
var _was_enabled := false
var _previous_state: Server.State = Server.State.STABLE
var _hud := CanvasLayer.new()
var _prompt := Label.new()
var _heat := ProgressBar.new()
var _lungs := ProgressBar.new()

func _ready() -> void:
	_temp = safe_temp
	add_to_group("room_challenge")
	_build_hud()
	if tab:
		tab.hide()
	get_tree().root.window_input.connect(_on_input)

func start() -> void:
	if _active:
		return
	_manager = get_tree().get_first_node_in_group("event_manager")
	if not server or not camera or not tab or not _manager:
		push_error("Server challenge needs a server, camera, tab and EventManager.")
		succeeded.emit()
		return
	_active = true
	_temp = start_temp
	_breath = 100.0
	_gasp = 0.0
	_refresh = 0.0
	_previous_state = server.state
	server.set_state(Server.State.ERROR)
	_enable_distortion()
	tab.show()
	tab.move_to_front()
	_update_display()
	_play(popup_sfx)

func stop() -> void:
	if not _active:
		return
	_active = false
	_temp = safe_temp
	_hud.hide()
	if is_instance_valid(tab):
		tab.hide()
	if is_instance_valid(server):
		server.set_state(_previous_state)
	if _effect >= 0:
		AudioServer.set_bus_effect_enabled(_bus, _effect, _was_enabled)
		_effect = -1

func _exit_tree() -> void:
	stop()
	if is_instance_valid(_hud):
		_hud.queue_free()

func _enable_distortion() -> void:
	_bus = AudioServer.get_bus_index(&"homeserver")
	if _bus >= 0:
		for i in AudioServer.get_bus_effect_count(_bus):
			if AudioServer.get_bus_effect(_bus, i) is AudioEffectDistortion:
				_effect = i
				_was_enabled = AudioServer.is_bus_effect_enabled(_bus, i)
				AudioServer.set_bus_effect_enabled(_bus, i, true)
				return
	push_warning("No AudioEffectDistortion found on homeserver.")

func _process(delta: float) -> void:
	if not _active:
		return
	_temp += heat_per_second * delta
	if _temp >= max_temp:
		stop()
		failed.emit()
		return
	if _gasp > 0.0:
		_gasp = maxf(0.0, _gasp - delta)
		_breath = 100.0 * (1.0 - _gasp / gasp_duration)
	else:
		_breath = minf(100.0, _breath + recovery_per_second * delta)
	_refresh -= delta
	_update_display()

func _in_range() -> bool:
	var target := vent.global_position if vent else server.global_position
	var offset := target - camera.global_position
	return offset.length() <= reach and -camera.global_basis.z.dot(offset.normalized()) >= 0.85

func _on_input(event: InputEvent) -> void:
	if not _active or not can_process() or not event is InputEventKey:
		return
	if not event.pressed or event.echo or event.keycode != KEY_B:
		return
	if _manager.get("_at_computer") or not _in_range():
		return
	get_tree().root.set_input_as_handled()
	if _gasp > 0.0:
		return
	if _breath < breath_cost:
		_breath = 0.0
		_gasp = gasp_duration
		_play(gasp_sfx)
	else:
		_breath -= breath_cost
		_temp -= cooling_per_blow
		_puff()
		if not blow_sfx.is_empty():
			_play(blow_sfx.pick_random())
		if _temp <= safe_temp:
			stop()
			succeeded.emit()
			return
	_refresh = 0.0
	_update_display()

func _play(clip: AudioStream) -> void:
	if not clip:
		return
	var audio := AudioStreamPlayer.new()
	audio.bus = &"globalsfx"
	audio.stream = clip
	camera.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func _update_display() -> void:
	if temperature_label and _refresh <= 0.0:
		var reading := clampf(_temp + randf_range(-0.6, 0.6), safe_temp, max_temp - 0.1)
		temperature_label.text = "%.1f °C" % reading
		_refresh = 0.18
	_hud.visible = not _manager.get("_at_computer")
	if not _hud.visible:
		return
	_heat.value = _temp
	_lungs.value = _breath
	var action := "Approach and face the server"
	if _gasp > 0.0:
		action = "Catching breath…"
	elif _in_range():
		action = "[B] Blow" if _breath >= breath_cost else "Take a breath"
	_prompt.text = "%.1f °C   •   %s" % [_temp, action]

func _build_hud() -> void:
	_hud.layer = 21
	_hud.hide()
	get_tree().root.add_child.call_deferred(_hud)
	var margin := MarginContainer.new()
	margin.theme = ui_theme
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	_hud.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 370
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_END
	margin.add_child(column)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_prompt)
	_heat.min_value = safe_temp
	_heat.max_value = max_temp
	_add_bar(column, "HEAT", _heat, Color("ff583e"))
	_add_bar(column, "LUNGS", _lungs, Color.WHITE)

func _add_bar(column: VBoxContainer, title: String, bar: ProgressBar, tint: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 72
	row.add_child(label)
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.6)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = tint
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)

func _puff() -> void:
	var air := CPUParticles3D.new()
	air.emitting = false
	air.one_shot = true
	air.amount = 22
	air.lifetime = 0.38
	air.explosiveness = 0.93
	air.direction = Vector3(0, 0.12, -1)
	air.gravity = Vector3.ZERO
	air.spread = 9.0
	air.initial_velocity_min = 2.5
	air.initial_velocity_max = 4.5
	air.position = Vector3(0, -0.13, -0.18)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.004, 0.004, 0.055)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.94, 1.0, 0.4)
	streak.material = mat
	air.mesh = streak
	camera.add_child(air)
	air.finished.connect(air.queue_free)
	air.emitting = true
