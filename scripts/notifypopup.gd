extends Control

signal finished

@export var title_text := "new message"
@export var body_text := "incoming message - KnightOTheDark"
@export var button_text := "open"
@export var sound: AudioStream
@export var bg_color := Color(0.04, 0.06, 0.08)
@export var border_color := Color(0.4, 1.0, 0.5)
@export var text_color := Color(0.8, 0.85, 0.8)

var running := false
var _audio: AudioStreamPlayer
var _button: Button
var _fade_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_build_ui()
	_button.disabled = true
	hide()


# shows the popup (and plays the notification sound)
func start() -> void:
	if running:
		return

	running = true
	_button.disabled = false

	if _fade_tween:
		_fade_tween.kill()

	modulate.a = 0.0
	show()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, 0.2)

	if sound:
		_audio.volume_db = -3.0
		_audio.stream = sound
		_audio.play()


func stop() -> void:
	running = false
	_button.disabled = true
	_audio.stop()

	if _fade_tween:
		_fade_tween.kill()
		_fade_tween = null

	modulate.a = 1.0


func _on_open_pressed() -> void:
	if not running or not can_process():
		return

	running = false
	_button.disabled = true
	finished.emit()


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

	_button = Button.new()
	_button.text = button_text
	_button.focus_mode = Control.FOCUS_NONE
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.custom_minimum_size = Vector2(90, 0)
	_button.pressed.connect(_on_open_pressed)
	box.add_child(_button)
