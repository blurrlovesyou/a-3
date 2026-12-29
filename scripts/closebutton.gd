extends Control

signal closed

@export var closable := true
@export var free_on_close := true

@onready var close_button: TextureButton = $Frame/TitleBar/CloseButton

func _ready() -> void:
	close_button.visible = closable
	close_button.pressed.connect(_on_close_pressed)

func _on_close_pressed() -> void:
	closed.emit()

	if free_on_close: 
		queue_free()
	else:
		hide()

func set_content(node: Node) -> void:
	%Content.add_child(node)

func set_title(text: String) -> void:
	%Title.text = text

func close() -> void:
	_on_close_pressed()
