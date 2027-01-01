@tool
extends Control
# one desktop icon: picture + name underneath. click = select, double click = open.
# it is a scene (scenes/desktopicon.tscn), so you can drag it around in the editor yourself.
# change the name, picture and id in the Inspector.

signal opened(id: String)
signal selected(icon: Control)

const DEFAULT_FONT := "res://texture/ui bullshit/fonts/PixeloidSans.otf"   # same font as the taskbar

@export var icon_id := ""                       # the code uses this to find the icon (browser, connect, trojan, readme)
@export var label_text := "icon":
	set(value):
		label_text = value
		_refresh()
@export var picture: Texture2D:                 # empty = a coloured filler
	set(value):
		picture = value
		_refresh()
@export var accent := Color(0.4, 0.6, 0.9):     # colour of the filler
	set(value):
		accent = value
		_refresh()
@export var icon_size := 64.0:                  # drawn at 32x32, shown at 2x
	set(value):
		icon_size = value
		_refresh()
@export var font: Font:                         # empty = the taskbar font (PixeloidSans)
	set(value):
		font = value
		_refresh()
@export var font_size := 10:
	set(value):
		font_size = value
		_refresh()
@export var start_hidden := false               # hidden when the game starts (in the editor you still see it)
@export var highlight_margin_x := 12.0         # the blue square is this much narrower on each side
@export var double_click_time := 0.45

var _last_click := -10.0
var _highlight: ColorRect
var _picture: TextureRect
var _label: Label
var _badge: ColorRect                           # little red square: something is waiting in this app


func _ready() -> void:
	add_to_group("desktop_icon")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	if font == null and ResourceLoader.exists(DEFAULT_FONT):
		font = load(DEFAULT_FONT)
	resized.connect(_refresh)
	_refresh()
	_refresh.call_deferred()      # again once the text has been laid out
	if start_hidden and not Engine.is_editor_hint():
		hide()


# the parts are internal children: they show up in the game and in the editor view,
# but never in the scene tree or the saved scene
func _build() -> void:
	_highlight = ColorRect.new()
	_highlight.color = Color(0.2, 0.35, 0.85, 0.45)
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.visible = false
	add_child(_highlight, false, Node.INTERNAL_MODE_FRONT)

	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture, false, Node.INTERNAL_MODE_FRONT)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_label, false, Node.INTERNAL_MODE_FRONT)

	_badge = ColorRect.new()
	_badge.color = Color.BLACK
	_badge.size = Vector2(14, 14)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	var dot := ColorRect.new()
	dot.color = Color(1.0, 0.2, 0.2)
	dot.position = Vector2(2, 2)
	dot.size = Vector2(10, 10)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(dot)
	add_child(_badge, false, Node.INTERNAL_MODE_FRONT)


func _refresh() -> void:
	if _picture == null:
		return
	_picture.texture = picture if picture != null else _make_filler(accent)
	_picture.size = Vector2(icon_size, icon_size)
	_picture.position = Vector2((size.x - icon_size) / 2.0, 4.0)
	_badge.position = Vector2((size.x + icon_size) / 2.0 - 8.0, 0.0)

	_label.text = label_text
	if font != null:
		_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", font_size)
	_label.size = Vector2(size.x, maxf(size.y - icon_size - 6.0, 12.0))
	_label.position = Vector2(0.0, icon_size + 6.0)

	# the blue square only covers the picture and the text, not the whole cell
	var text_height := float(maxi(_label.get_line_count(), 1)) * float(_label.get_line_height() + _label.get_theme_constant("line_spacing"))
	var bottom := minf(icon_size + 6.0 + text_height + 4.0, size.y)
	_highlight.position = Vector2(highlight_margin_x, 0.0)
	_highlight.size = Vector2(maxf(size.x - highlight_margin_x * 2.0, 4.0), bottom)


# a plain little 32x32 page with a coloured stripe, until there is real art
func _make_filler(color: Color) -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.05, 0.05, 0.1)
	for x in range(6, 26):
		for y in range(3, 29):
			var edge := x == 6 or x == 25 or y == 3 or y == 28
			img.set_pixel(x, y, outline if edge else Color(0.95, 0.95, 0.9))
	for x in range(7, 25):
		for y in range(4, 11):
			img.set_pixel(x, y, color)
	for y in [15, 19, 23]:
		for x in range(9, 23):
			img.set_pixel(x, y, Color(0.5, 0.5, 0.55))
	return ImageTexture.create_from_image(img)


# red dot on the icon (e.g. a new message while the app is closed)
func set_badge(value: bool) -> void:
	if _badge:
		_badge.visible = value


func set_selected(value: bool) -> void:
	_highlight.visible = value


# little pop-in, used when an icon appears during the game (like trojan.zip)
func pop_in() -> void:
	show()
	pivot_offset = size / 2.0
	modulate.a = 0.0
	scale = Vector2(0.6, 0.6)
	var t := create_tween().set_parallel(true)
	t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE, 0.35)
	t.tween_property(self, "modulate:a", 1.0, 0.25)


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_click <= double_click_time:
		_last_click = -10.0
		opened.emit(icon_id)
	else:
		_last_click = now
		selected.emit(self)
	accept_event()
