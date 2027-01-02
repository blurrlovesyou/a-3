extends Control

signal finished
@export var input: LineEdit
@export var status_label: Label

var running := false

func _ready() -> void:
	var font: Font = load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
	input.add_theme_font_override("font", font)
	input.add_theme_font_size_override("font_size", 20)
	input.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.55, 0.55))
	input.keep_editing_on_text_submit = true
	input.text_submitted.connect(_on_submitted)

func start() -> void:
	running = true
	input.clear()
	input.edit()
	status_label.text = "Enter password."

func stop() -> void:
	running = false

func _on_submitted(text: String) -> void:
	if not running:
		return
	if text == "8008135":
		running = false
		status_label.text = "Correct, loading enviroment..."
		finished.emit()
	else:
		status_label.text = "Wrong password. Try again."
		input.clear()
