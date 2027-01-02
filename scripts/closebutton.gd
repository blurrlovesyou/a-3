extends Control

signal closed

@export var closable := true
@export var free_on_close := true

@onready var close_button: TextureButton = $Frame/TitleBar/CloseButton

func _ready() -> void:
	add_to_group("drag_windows")
	close_button.visible = closable
	close_button.pressed.connect(_on_close_pressed)

# ---- drag the window by its title bar ----
const TITLE_HEIGHT := 34.0
var _dragging := false
var _drag_offset := Vector2.ZERO


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var local := get_local_mouse_position()
			var on_title := local.x >= 0.0 and local.x <= size.x - 36.0 and local.y >= 0.0 and local.y <= TITLE_HEIGHT
			if on_title and not _dragging and not _covered():
				_dragging = true
				_drag_offset = position - get_parent_control_mouse()
				WindowLayers.raise(self)
				get_viewport().set_input_as_handled()
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var target := get_parent_control_mouse() + _drag_offset
		var area := Vector2(1024.0, 730.0)                      # desktop, above the taskbar
		position = Vector2(
			clampf(target.x, -size.x + 120.0, area.x - 120.0),
			clampf(target.y, 0.0, area.y - TITLE_HEIGHT))
		get_viewport().set_input_as_handled()


# true when another open window is drawn on top of this one at the mouse position
func _covered() -> bool:
	var mouse := get_global_mouse_position()
	for other in get_tree().get_nodes_in_group("drag_windows"):
		if other != self and other is Control and other.is_visible_in_tree():
			if other.get_global_rect().has_point(mouse) and other.is_greater_than(self):
				return true
	return false


func get_parent_control_mouse() -> Vector2:
	var parent := get_parent() as CanvasItem
	return parent.get_local_mouse_position() if parent else get_global_mouse_position()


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
