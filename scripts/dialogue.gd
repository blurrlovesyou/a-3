
extends CanvasLayer

signal sequence_started(id: String)
signal line_started(id: String, index: int, text: String)   # hook voice lines or sounds in here later
signal line_finished(id: String, index: int, text: String)
signal sequence_finished(id: String)
signal all_finished                                         # the queue is empty

@export var autoplay_id := ""            # testing: type a sequence name here and it plays on start
@export var ui_theme: Theme              # change theme for diff font
@export var click_to_advance := false    # set to true to make click or space skip to the next line
@export var manual_advance := false      # blocks auto advance, set to click to continue
@export var min_line_time := 1.6
@export var time_per_char := 0.05
@export var gap_between_lines := 0.25
@export var text_color := Color(0.95, 0.95, 0.9)
@export var font_size := 20
@export var side_margin := 80
@export var bottom_margin := 40

# all spoken lines go here, grouped together by the sequence name so the event manager can play them
const SEQUENCES := {
	"awakening_cold": [
		"God, that thing's loud.",
		"Living in a place like this wasn't exactly my choice",
		"I've been using this old stack as a heater. Can't afford to turn the heat on.",
		"...Not exactly the brightest idea.",
		"This damn thing wakes me up every single day!"
	],
	"awakening_noise": [
		"Older than I am, yet sounds like a fucking GigaBrain QuantumAI RTX 9000.",
		"Wait. That's not normal.",
		"Maybe there's something running in there that shouldn't be.",
		"I should check the computer."
	],
	"connection": [
		"Great. Shitty connection...",
		"If I'm not the only one dealing with this, there'd better be riots in the streets.",
	],
	"ending": [
		"...Great.",
		"You disappear for months, send me a Trojan, ask me to save the world, and log off.",
		"Typical.",
	],
}

var _queue: Array[String] = []
var _playing := false
var _stopped := false
var _advance := false
var _panel: PanelContainer
var _label: Label
var _hint: Label


func _ready() -> void:
	layer = 10
	_build_ui()
	_panel.hide()
	if autoplay_id != "":
		play(autoplay_id)


# play a sequence by name. if one is already playing, it waits its turn.
func play(id: String) -> void:
	if not SEQUENCES.has(id):
		push_warning("dialogue: unknown sequence '%s'" % id)
		return
	_queue.append(id)
	if not _playing:
		_run_queue()


# cuts everything off and clears the queue
func stop() -> void:
	_queue.clear()
	_stopped = true
	_advance = true


func _run_queue() -> void:
	_playing = true
	while not _queue.is_empty():
		var id: String = _queue.pop_front()
		var lines: Array = SEQUENCES[id]
		sequence_started.emit(id)

		var aborted := false
		for i in lines.size():
			var text: String = lines[i]
			line_started.emit(id, i, text)
			await _show_line(text)
			if _stopped:
				aborted = true
				break
			line_finished.emit(id, i, text)
		if aborted:
			_stopped = false
			break
		sequence_finished.emit(id)

	_playing = false
	_panel.hide()
	all_finished.emit()


func _show_line(text: String) -> void:
	_label.text = text
	_hint.visible = manual_advance
	_panel.modulate.a = 0.0
	_panel.show()
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.12)

	var duration := maxf(min_line_time, text.length() * time_per_char)
	_advance = false
	var t := 0.0
	while (manual_advance or t < duration) and not _advance and not _stopped:
		await get_tree().process_frame
		t += get_process_delta_time()

	var fade := create_tween()
	fade.tween_property(_panel, "modulate:a", 0.0, gap_between_lines)
	await fade.finished


func _input(event: InputEvent) -> void:
	if not (click_to_advance or manual_advance) or not _playing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_advance = true


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.theme = ui_theme
	margin.add_theme_constant_override("margin_left", side_margin)
	margin.add_theme_constant_override("margin_right", side_margin)
	margin.add_theme_constant_override("margin_bottom", bottom_margin)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(0, 170)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	column.add_child(_panel)

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	_panel.add_child(content)

	var speaker := Label.new()
	speaker.text = "YOU"
	speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
	speaker.add_theme_font_size_override("font_size", 18)
	content.add_child(speaker)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", text_color)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_label)

	_hint = Label.new()
	_hint.text = "CLICK TO CONTINUE >"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	_hint.add_theme_font_size_override("font_size", 14)
	content.add_child(_hint)
