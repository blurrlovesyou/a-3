extends Control
# the "connect to the internet" app.
# double click the connect icon -> this window opens -> Connect -> "dialing..." -> Isla's dino game starts ->
# when the dino game is won we are back here and it says Connected.
#
# it builds its own window (window.tscn) and fills it in code, like the fail screen does.

signal connected

@export var window_scene: PackedScene              # scenes/window.tscn
@export var dino_game_name := "dinogame"           # name of the dino game node in the event manager's list
@export var window_title := "Connect to the Internet"
@export var window_size := Vector2(429, 366)         # room inside for the content: 388 x 270 (banner 194 x 49 shown at 2x = 388 x 98)
@export var window_position := Vector2(298, 150)
@export var background_color := Color(0.78, 0.8, 0.8)   # the grey behind everything in the window
@export var text_color := Color(0.08, 0.08, 0.12)
@export var font: Font                              
@export var font_size := 12
@export var banner: Texture2D                      # optional picture at the top (empty = a plain coloured strip)
@export var banner_frames := 0                     # 0 = automatic: the png is cut into frames of 'Banner Frame Width' pixels
@export var banner_frame_width := 194              # width of ONE frame in the png
@export var banner_scale := 2                        # banner is shown this many times bigger (crisp pixels)
@export var banner_fps := 4.0                      # frames per second
@export var animate_only_while_dialing := false    # true = still picture, it only moves while connecting
@export var dial_time := 2.0                       # how long "dialing" shows before the dino game starts
@export var back_delay := 1.0                      # pause after winning, before we return to this window

var _window: Control
var _action: Label
var _status: Label
var _button: Button
var _manager: Node
var _dino: CanvasItem
var _busy := false
var _atlas: AtlasTexture
var _frames := 1
var _banner_time := 0.0


func _ready() -> void:
	InternetState.connected = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if window_scene == null:
		window_scene = load("res://scenes/window.tscn")
	_window = window_scene.instantiate()
	add_child(_window)
	_window.free_on_close = false                  # closing only hides it, so it can be opened again
	_add_background()
	_window.position = window_position
	_window.size = window_size
	_window.set_title(window_title)
	_window.set_content(_build_content())
	_window.hide()

	_hook_up.call_deferred()


# the frame art has an empty middle, so a grey square goes behind it
func _add_background() -> void:
	var bg := ColorRect.new()
	bg.color = background_color
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(bg)
	_window.move_child(bg, 0)                       # behind the frame
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = 3.0
	bg.offset_top = 3.0
	bg.offset_right = -3.0
	bg.offset_bottom = -3.0


func _hook_up() -> void:
	_manager = get_tree().get_first_node_in_group("event_manager")
	if _manager:
		for game in _manager.minigames:
			if game.name == dino_game_name:
				_dino = game
		if _dino:
			_dino.connect("finished", _on_dino_finished)
		else:
			push_warning("connectwindow: no minigame called '%s' in the event manager" % dino_game_name)
	else:
		push_warning("connectwindow: no event manager found")

	var explorer := get_tree().get_first_node_in_group("desktop_explorer")
	if explorer:
		explorer.icon_opened.connect(_on_icon_opened)
	else:
		push_warning("connectwindow: no desktop explorer found")


func _process(delta: float) -> void:
	if _atlas == null or not _window.visible:
		return
	if animate_only_while_dialing and not _busy:
		return
	_banner_time += delta
	var frame := int(_banner_time * banner_fps) % _frames
	var frame_width := banner.get_width() / _frames
	_atlas.region = Rect2(frame * frame_width, 0, frame_width, banner.get_height())


func open() -> void:
	_window.show()
	WindowLayers.raise(self)


func _on_icon_opened(id: String) -> void:
	if id == "connect":
		open()


# ---------- the window content ----------

func _build_content() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 4.0                         # a little space from the frame
	root.offset_top = 4.0
	root.offset_right = -4.0
	root.offset_bottom = -4.0
	root.theme = _make_theme()

	if banner != null:
		var pic := TextureRect.new()
		_frames = banner_frames
		if _frames <= 0:
			_frames = maxi(1, roundi(float(banner.get_width()) / float(banner_frame_width)))
		if _frames > 1:
			_atlas = AtlasTexture.new()                   # a window onto the strip, moved every frame
			_atlas.atlas = banner
			_atlas.region = Rect2(0, 0, banner.get_width() / _frames, banner.get_height())
			pic.texture = _atlas
		else:
			pic.texture = banner
		pic.custom_minimum_size = Vector2(0, banner.get_height() * banner_scale)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(pic)
	else:
		var strip := ColorRect.new()
		strip.color = Color(0.1, 0.45, 0.5)
		strip.custom_minimum_size = Vector2(0, 70)
		root.add_child(strip)

	var name_label := Label.new()
	name_label.text = "Connect to My Connection"
	name_label.add_theme_color_override("font_color", text_color)
	root.add_child(name_label)

	_action = _add_group(root, "Action", "Ready to dial.")
	_status = _add_group(root, "Status", "Not connected")

	_button = Button.new()
	_button.text = "Connect"
	_button.focus_mode = Control.FOCUS_NONE
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.custom_minimum_size = Vector2(110, 28)
	_button.pressed.connect(_on_button_pressed)
	_style_button(_button)
	root.add_child(_button)
	return root


# one theme for everything in the window: the game's pixel font
func _make_theme() -> Theme:
	var theme := Theme.new()
	var f: Font = font
	if f == null and ResourceLoader.exists("res://texture/ui bullshit/fonts/PixeloidSans.otf"):
		f = load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
	if f != null:
		theme.default_font = f
	theme.default_font_size = font_size
	return theme


# a title with a box under it (like the group boxes in the old dial-up window). returns the text label.
func _add_group(parent: Control, title: String, text: String) -> Label:
	var heading := Label.new()
	heading.text = title + ":"
	heading.add_theme_color_override("font_color", text_color)
	parent.add_child(heading)

	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _flat(Color(0.96, 0.97, 0.97), Color(0.35, 0.38, 0.4), 1, 6, 4))
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", text_color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	parent.add_child(box)
	return label


# square, flat boxes and buttons (no rounded corners)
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


func _style_button(button: Button) -> void:
	var dark := Color(0.12, 0.12, 0.18)
	button.add_theme_stylebox_override("normal", _flat(Color(0.86, 0.88, 0.88), dark, 2, 10, 4))
	button.add_theme_stylebox_override("hover", _flat(Color(0.93, 0.95, 0.95), dark, 2, 10, 4))
	button.add_theme_stylebox_override("pressed", _flat(Color(0.65, 0.68, 0.68), dark, 2, 10, 4))
	button.add_theme_stylebox_override("disabled", _flat(Color(0.74, 0.76, 0.76), Color(0.5, 0.52, 0.55), 2, 10, 4))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, text_color)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.5))


# ---------- the connecting ----------

func _on_button_pressed() -> void:
	if _busy:
		return
	if InternetState.connected:           # the button says "Close" once we are connected
		_window.hide()
		return
	_connect()


func _connect() -> void:
	_busy = true
	_button.disabled = true
	_action.text = "Dialing attempt 1 of 5."
	_status.text = "Dialing..."
	await get_tree().create_timer(dial_time).timeout

	_action.text = "Establishing connection, please wait."
	_status.text = "Authenticating..."
	await get_tree().create_timer(0.8).timeout

	if _manager and _dino:
		_window.hide()                      # the dino game window takes over the screen
		_manager.launch(_dino)
	else:
		_on_dino_finished()                 # no dino game found: just connect


func _on_dino_finished() -> void:
	if InternetState.connected:
		return
	await get_tree().create_timer(back_delay).timeout
	if _manager and _dino:
		_manager.close_game(_dino)

	InternetState.connected = true
	_action.text = "Connection established."
	_status.text = "Connected"
	_status.add_theme_color_override("font_color", Color(0.1, 0.6, 0.2))
	_button.text = "Close"
	_button.disabled = false
	_busy = false
	open()
	connected.emit()
