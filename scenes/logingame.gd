extends Control

signal finished
@export var input: LineEdit
@export var status_label: Label

var running := false

func _ready() -> void:
	input.keep_editing_on_text_submit = true
	input.text_submitted.connect(_on_submitted)

func start() -> void:
	running = true
	input.clear()
	input.edit()
	status_label.text = "Enter password. 
	I will make this pretty later 
	sorry lol - daniel"

func stop() -> void:
	running = false

func _on_submitted(text: String) -> void:
	if not running:
		return
	if text == "8008135":
		running = false
		status_label.text = "Access granted nerd. give it 3 sec"
		finished.emit()
	else:
		status_label.text = "Wrong password loser"
		input.clear()
