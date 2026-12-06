extends Control

signal opened   # the player clicked "open"

@export var title_text := "new message"
@export var body_text := "incoming message - KnightOTheDark"
@export var button_text := "open"
@export var sound: AudioStream
@export var bg_color := Color(0.04, 0.06, 0.08)
@export var border_color := Color(0.4, 1.0, 0.5)
@export var text_color := Color(0.8, 0.85, 0.8)

var _audio: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_build_ui()
	hide()

# shows the popup (and plays the notification sound)
func popup() -> void:
	modulate.a = 0.0
	show()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	if sound:
		_audio.stream = sound
		_audio.play()


func dismiss() -> void:
	hide()


func _on_open_pressed() -> void:
	hide()
	opened.emit()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_border_width_all(2)
	style.border_color = border_color
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", border_color)
	box.add_child(title)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_color_override("font_color", text_color)
	box.add_child(body)

	var button := Button.new()
	button.text = button_text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.custom_minimum_size = Vector2(90, 0)
	button.pressed.connect(_on_open_pressed)
	box.add_child(button)

# TEMPORARY: press [ to show the popup
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BRACKETLEFT:
		popup()
