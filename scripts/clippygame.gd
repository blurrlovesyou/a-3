extends Control
# the "ask clippy" minigame (in the event manager's minigame list).
# the player talks to clippy in a little chat. every answer has a suspicion number:
# human sounding answers fill the 'human detection' meter, ai sounding answers don't.
# meter full -> the player is caught -> signal failed (the manager plays the fail screen).
# the last round of the dialogue gives the server ip -> the player presses Close -> signal finished.
#
# the dialogue itself lives in scripts/clippydialogue.gd, the ip in data/portalinfo.tres.

signal finished
signal failed

const DIALOGUE := preload("res://scripts/clippydialogue.gd")

@export var window_scene: PackedScene                 # scenes/window.tscn
@export var portal: PortalInfo                        # empty = data/portalinfo.tres
@export var avatar_frames: SpriteFrames               # isla's clippy animations 
@export var window_title := "Clippy"
@export var window_size := Vector2(480, 520)          # room inside for the chat: 447 x 432
@export var window_position := Vector2(520, 120)
@export var background_color := Color(0.78, 0.8, 0.8)
@export var page_color := Color(0.09, 0.1, 0.13)
@export var text_color := Color(0.78, 0.83, 0.83)
@export var clippy_color := Color(0.96, 0.86, 0.5)
@export var player_color := Color(0.45, 0.65, 1.0)
@export var font: Font                                # empty = PixeloidSans
@export var font_size := 12

@export_group("detection meter")
@export var max_suspicion := 6                        # this much suspicion = caught
@export var warning_at := 0.6                         # clippy warns once the meter is this full (0 to 1)
@export_multiline var warning_line := "{suspicious} Your input contains irregular patterns. Please remain consistent."
@export_multiline var caught_line := "{angry} Anomaly detected. Human behaviour confirmed. Notifying security."
@export var caught_delay := 2.2                       # pause before the fail screen

@export_group("typing")
@export var typing_speed := 45.0                      # letters per second
@export var line_pause := 0.35                        # pause between clippy lines
@export var type_sound: AudioStream                   # little bli (add later)
@export var type_volume_db := -14.0
@export var msgsfx: AudioStream
var _sfx := AudioStreamPlayer.new()

var _window: Control
var _avatar: Control
var _meter: ProgressBar
var _meter_fill: StyleBoxFlat
var _meter_label: Label
var _log: VBoxContainer
var _scroll: ScrollContainer
var _options_box: VBoxContainer
var _audio: AudioStreamPlayer

var _rounds: Array = []
var _round_index := 0
var _suspicion := 0
var _begun := false
var _warned := false
var _done := false
var _run_id := 0
var _skip_typing := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if portal == null:
		portal = load("res://data/portalinfo.tres")
	if window_scene == null:
		window_scene = load("res://scenes/window.tscn")
	_parse(DIALOGUE.TEXT)

	_window = window_scene.instantiate()
	add_child(_window)
	_window.free_on_close = false
	_add_background()
	_window.position = window_position
	_window.size = window_size
	_window.set_title(window_title)
	_window.set_content(_build_content())

	_audio = AudioStreamPlayer.new()
	_audio.stream = type_sound
	_audio.volume_db = type_volume_db
	add_child(_audio)
	_sfx.stream = msgsfx
	_sfx.volume_db = -14.0
	add_child(_sfx)
	hide()


# ---------- the manager calls these ----------

func start() -> void:
	_window.show()
	_window.move_to_front()
	if _begun:
		return
	_begun = true
	_run_id += 1
	_enter_round(0, _run_id)


func stop() -> void:
	_run_id += 1                  # a line that is still being typed stops here


# playtesting: counts as won, the player already 'has' the ip
func skip() -> void:
	InternetState.server_ip_found = true
	get_tree().call_group("desktop_explorer", "on_ip_found", portal.server_ip)
	finished.emit()


# ---------- reading the dialogue ----------

func _parse(text: String) -> void:
	_rounds.clear()
	var current: Dictionary = {}
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("@round"):
			current = {"id": line.trim_prefix("@round").strip_edges(), "lines": [], "options": [], "win": false}
			_rounds.append(current)
		elif current.is_empty():
			push_warning("clippygame: a line before the first @round was ignored: " + line)
		elif line.begins_with("clippy:"):
			current["lines"].append(line.trim_prefix("clippy:").strip_edges())
		elif line.begins_with(">"):
			var parts := line.trim_prefix(">").split("|")
			var option := {"text": parts[0].strip_edges(), "suspicion": 0, "reply": "", "goto": ""}
			if parts.size() > 1:
				option["suspicion"] = int(parts[1].strip_edges())
			if parts.size() > 2:
				option["reply"] = parts[2].strip_edges()
			if parts.size() > 3:
				option["goto"] = parts[3].strip_edges()
			current["options"].append(option)
		elif line == "win":
			current["win"] = true
		else:
			push_warning("clippygame: could not read this line: " + line)


# ---------- the conversation ----------

func _enter_round(index: int, run_id: int) -> void:
	if index >= _rounds.size():
		return
	_round_index = index
	var round_data: Dictionary = _rounds[index]
	for line in round_data["lines"]:
		await _say(line, run_id)
		if run_id != _run_id:
			return
	if round_data["win"]:
		_win()
	elif round_data["options"].is_empty():
		_enter_round(index + 1, run_id)
	else:
		_show_options(round_data["options"])


func _on_option_chosen(option: Dictionary) -> void:
	for child in _options_box.get_children():
		child.queue_free()
	var run_id := _run_id
	_add_log_line("You", option["text"], player_color)
	_suspicion = clampi(_suspicion + int(option["suspicion"]), 0, max_suspicion)
	_update_meter()

	if _suspicion >= max_suspicion:
		await _caught(run_id)
		return

	if option["reply"] != "":
		await _say(option["reply"], run_id)
		if run_id != _run_id:
			return
	if not _warned and warning_line != "" and float(_suspicion) / float(max_suspicion) >= warning_at:
		_warned = true
		await _say(warning_line, run_id)
		if run_id != _run_id:
			return

	var next := _round_index + 1
	if option["goto"] != "":
		next = _find_round(option["goto"], next)
	_enter_round(next, run_id)


func _find_round(id: String, fallback: int) -> int:
	for i in _rounds.size():
		if _rounds[i]["id"] == id:
			return i
	push_warning("clippygame: no round called '%s'" % id)
	return fallback


func _caught(run_id: int) -> void:
	_done = true
	await _say(caught_line, run_id)
	if run_id != _run_id:
		return
	await get_tree().create_timer(caught_delay).timeout
	if run_id != _run_id:
		return
	failed.emit()


func _win() -> void:
	_done = true
	InternetState.server_ip_found = true
	_add_log_line("", "[ server ip saved: %s ]" % portal.server_ip, player_color)
	get_tree().call_group("desktop_explorer", "on_ip_found", portal.server_ip)
	var button := _make_button("Close")
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size = Vector2(120, 30)
	button.pressed.connect(_on_close_pressed)
	_options_box.add_child(button)


func _on_close_pressed() -> void:
	finished.emit()
	var manager := get_tree().get_first_node_in_group("event_manager")
	if manager != null and manager.has_method("close_game"):
		manager.close_game(self)
	else:
		_window.hide()


# clippy says one line: typed out letter by letter
func _say(raw: String, run_id: int) -> void:
	var text := raw.replace("{ip}", portal.server_ip)
	var expression := "idle"
	if text.begins_with("{") and text.find("}") > 0:
		expression = text.substr(1, text.find("}") - 1)
		text = text.substr(text.find("}") + 1).strip_edges()
	_avatar.set_expression(expression)
	_sfx.play()
	var label := _add_log_line("Clippy", text, clippy_color)
	label.visible_characters = 0
	_skip_typing = false
	var shown := 0.0
	var total := label.get_total_character_count()
	var last_blip := 0
	while label.visible_characters < total:
		await get_tree().process_frame
		if run_id != _run_id:
			label.visible_characters = -1
			return
		if _skip_typing:
			break
		shown += typing_speed * get_process_delta_time()
		label.visible_characters = int(shown)
		if _audio.stream != null and int(shown) - last_blip >= 2:
			last_blip = int(shown)
			_audio.play()
		_scroll_down()
	label.visible_characters = -1
	_scroll_down()
	await get_tree().create_timer(line_pause).timeout


func _show_options(options: Array) -> void:
	for option in options:
		var button := _make_button(option["text"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_on_option_chosen.bind(option))
		_options_box.add_child(button)
	_scroll_down()


# ---------- the meter ----------

func _update_meter() -> void:
	var ratio := float(_suspicion) / float(max_suspicion)
	var tween := create_tween()
	tween.tween_property(_meter, "value", ratio * 100.0, 0.4)
	_meter_fill.bg_color = Color(0.3, 0.8, 0.45).lerp(Color(0.95, 0.25, 0.25), ratio)
	_meter_label.text = "HUMAN DETECTION  %d%%" % int(round(ratio * 100.0))


# ---------- building the window ----------

func _add_background() -> void:
	var bg := ColorRect.new()
	bg.color = background_color
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(bg)
	_window.move_child(bg, 0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = 3.0
	bg.offset_top = 3.0
	bg.offset_right = -3.0
	bg.offset_bottom = -3.0


func _build_content() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 4.0
	root.offset_top = 4.0
	root.offset_right = -4.0
	root.offset_bottom = -4.0
	root.theme = _make_theme()

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	_avatar = load("res://scripts/clippyavatar.gd").new()
	_avatar.frames = avatar_frames
	header.add_child(_avatar)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 6)
	header.add_child(side)

	var title := Label.new()
	title.text = "Clippy, your Nexus assistant"
	title.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
	side.add_child(title)

	_meter_label = Label.new()
	_meter_label.text = "HUMAN DETECTION  0%"
	_meter_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
	side.add_child(_meter_label)

	_meter = ProgressBar.new()
	_meter.show_percentage = false
	_meter.max_value = 100.0
	_meter.custom_minimum_size = Vector2(0, 14)
	_meter.add_theme_stylebox_override("background", _flat(Color(0.2, 0.22, 0.27), Color(0.12, 0.12, 0.18), 1, 0, 0))
	_meter_fill = _flat(Color(0.3, 0.8, 0.45), Color(0.3, 0.8, 0.45), 0, 0, 0)
	_meter.add_theme_stylebox_override("fill", _meter_fill)
	side.add_child(_meter)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _flat(page_color, Color(0.35, 0.38, 0.4), 1, 0, 0))
	root.add_child(panel)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.gui_input.connect(_on_log_input)
	panel.add_child(_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side_name in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side_name, 10)
	_scroll.add_child(margin)

	_log = VBoxContainer.new()
	_log.add_theme_constant_override("separation", 8)
	margin.add_child(_log)

	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 4)
	root.add_child(_options_box)
	return root


func _on_log_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_skip_typing = true          # click the chat to show the whole line at once


func _add_log_line(who: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = (who + ": " + text) if who != "" else text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", color)
	_log.add_child(label)
	_scroll_down()
	return label


func _scroll_down() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _make_theme() -> Theme:
	var theme := Theme.new()
	var f: Font = font
	if f == null and ResourceLoader.exists("res://texture/ui bullshit/fonts/PixeloidSans.otf"):
		f = load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
	if f != null:
		theme.default_font = f
	theme.default_font_size = font_size
	return theme


func _flat(fill: Color, border: Color, border_width: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 30)
	var border := Color(0.5, 0.55, 0.6)
	button.add_theme_stylebox_override("normal", _flat(Color(0.2, 0.22, 0.27), border, 2, 8, 4))
	button.add_theme_stylebox_override("hover", _flat(Color(0.28, 0.3, 0.36), border, 2, 8, 4))
	button.add_theme_stylebox_override("pressed", _flat(Color(0.12, 0.13, 0.17), border, 2, 8, 4))
	button.add_theme_stylebox_override("disabled", _flat(Color(0.14, 0.15, 0.18), border, 2, 8, 4))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, text_color)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button
