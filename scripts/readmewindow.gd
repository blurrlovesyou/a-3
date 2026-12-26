extends Control
# the readme.txt window: black background, a message we can edit in the Inspector,
# and the portal address + login under it (read (and edit) from data/portalinfo.tres)
# double click the readme icon -> this window opens

@export var window_scene: PackedScene               # scenes/window.tscn
@export var portal: PortalInfo                      # empty = data/portalinfo.tres
@export var window_title := "readme.txt"
@export_multiline var message := "When you're in, type /kill into the terminal to release the virus."
@export var show_credentials := true                # the url / username / password lines under the message
@export var window_size := Vector2(480, 290)        # room inside for the text: 447 x 202
@export var window_position := Vector2(330, 170)
@export var background_color := Color(0.78, 0.8, 0.8)   # grey behind the window frame
@export var paper_color := Color.BLACK              # the black text area
@export var text_color := Color(0.78, 0.92, 0.82)
@export var dim_color := Color(0.4, 0.55, 0.47)     # the "url / user / pass" words
@export var font: Font                              # empty = the taskbar font 
@export var font_size := 13

var _window: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if portal == null:
		portal = load("res://data/portalinfo.tres")
	if window_scene == null:
		window_scene = load("res://scenes/window.tscn")

	_window = window_scene.instantiate()
	add_child(_window)
	_window.free_on_close = false
	_add_background()
	_window.position = window_position
	_window.size = window_size
	_window.set_title(window_title)
	_window.set_content(_build_content())
	_window.hide()

	_hook_up.call_deferred()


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


func _hook_up() -> void:
	var explorer := get_tree().get_first_node_in_group("desktop_explorer")
	if explorer:
		explorer.icon_opened.connect(_on_icon_opened)
	else:
		push_warning("readmewindow: no desktop explorer found")


func _on_icon_opened(id: String) -> void:
	if id == "readme":
		open()


func open() -> void:
	_window.show()
	WindowLayers.raise(self)


func _build_content() -> Control:
	var paper := PanelContainer.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.offset_left = 4.0
	paper.offset_top = 4.0
	paper.offset_right = -4.0
	paper.offset_bottom = -4.0
	var style := StyleBoxFlat.new()
	style.bg_color = paper_color
	style.border_color = Color(0.35, 0.38, 0.4)
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	paper.add_theme_stylebox_override("panel", style)
	paper.theme = _make_theme()

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	paper.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	column.add_child(_text(message, text_color))

	if show_credentials:
		column.add_child(Control.new())                 # a little air
		column.add_child(_row("url", portal.url))
		column.add_child(_row("user", portal.username))
		column.add_child(_row("pass", portal.password))
	return paper


func _text(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", color)
	return label


func _row(key: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var k := _text(key, dim_color)
	k.custom_minimum_size = Vector2(50, 0)
	k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(k)
	row.add_child(_text(value, text_color))
	return row


func _make_theme() -> Theme:
	var theme := Theme.new()
	var f: Font = font
	if f == null and ResourceLoader.exists("res://texture/ui bullshit/fonts/PixeloidSans.otf"):
		f = load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
	if f != null:
		theme.default_font = f
	theme.default_font_size = font_size
	return theme
