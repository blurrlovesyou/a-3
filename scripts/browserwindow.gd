extends Control
# the internet explorer app
# double click the browser icon -> this window opens
#   not connected yet -> "Internet Explorer unavailable, not connected to the internet"
#   connected         -> home page, with an address bar. known addresses open a page, everything else says "web page not found".
#
# known pages: www.catpix.com (only cats) and the company portal (address comes from data/portalinfo.tres).
# other scripts can add pages with add_page("www.something.com", some_callable) and the callable has to return a Control

signal page_opened(url: String)          # the normalised address of every page that opened
signal portal_opened                     # the company portal address was typed in correctly
signal portal_logged_in                  # right login + the captcha is passed

@export var window_scene: PackedScene               # scenes/window.tscn
@export var portal: PortalInfo                      # empty = data/portalinfo.tres
@export var window_title := "Internet Explorer"
@export var window_size := Vector2(640, 500)        # room inside for the page: 607 x 412
@export var window_position := Vector2(170, 90)
@export var load_time := 0.7                        # how long "Opening page..." shows
@export var background_color := Color(0.78, 0.8, 0.8)
@export var text_color := Color(0.08, 0.08, 0.12)
@export var link_color := Color(0.1, 0.2, 0.75)
@export var dark_mode := true                       # true = dark page with light text (no glow), false = light grey page (has a lot of glow but is maybe more aesthetic?)
@export var dark_page_color := Color(0.09, 0.1, 0.13)
@export var dark_text_color := Color(0.78, 0.83, 0.83)
@export var dark_link_color := Color(0.45, 0.65, 1.0)
@export var light_page_color := Color(0.72, 0.74, 0.75)   # used when dark mode is off
@export var font: Font                              
@export var font_size := 12
@export var cat_images: Array[Texture2D] = []       # cat pictures for www.catpix.com 
@export var cat_columns := 3
@export var cat_scale := 2                          # small pics are shown this many times bigger
@export var clippy_game_name := "clippygame"        # name of the clippy game node in the event manager's list
@export var portal_sections: Array[String] = ["Announcements", "Quarterly report", "Employee directory", "Facility access log", "Server maintenance", "Policy updates"]
@export var captcha_game_name := "captcha"          # name of the captcha game node in the event manager's list
@export var login_load_time := 3.5                  # the loading screen after a correct login
@export var portal_loading_lines: Array[String] = ["Verifying credentials...", "Contacting server...", "Loading your workspace..."]
@export var back_delay := 1.0                       # pause after the captcha is passed, before the browser comes back
@export var bookmarks: Array[String] = ["www.catpix.com"]   # the links on the home page

var _window: Control
var _address: LineEdit
var _go: Button
var _back: Button
var _home: Button
var _page_holder: PanelContainer
var _status: Label
var _pages := {}                    # normalised address -> Callable that returns a Control
var _history: Array[String] = []    # addresses ("" = home page)
var _history_index := -1
var _showing_unavailable := false
var _loading := false
var _page_fill: Color
var _field_fill: Color
var _page_text: Color
var _page_link: Color
var _page_error: Color
var _manager: Node
var _captcha: CanvasItem
var _clippy: CanvasItem
var _portal_busy := false           # login loading screen running: the address bar is locked
var _awaiting_captcha := false
var _user_field: LineEdit
var _pass_field: LineEdit
var _login_error: Label
var _load_bar: ProgressBar
var _load_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	InternetState.logged_in = false
	_apply_palette()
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

	add_page("www.catpix.com", _page_catpix)
	add_page(normalise(portal.url), _page_portal)

	_hook_up.call_deferred()


func _apply_palette() -> void:
	if dark_mode:
		_page_fill = dark_page_color
		_field_fill = dark_page_color.lightened(0.08)
		_page_text = dark_text_color
		_page_link = dark_link_color
		_page_error = Color(1.0, 0.45, 0.45)
	else:
		_page_fill = light_page_color
		_field_fill = light_page_color.lightened(0.12)
		_page_text = text_color
		_page_link = link_color
		_page_error = Color(0.7, 0.1, 0.1)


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
		push_warning("browserwindow: no desktop explorer found")

	_manager = get_tree().get_first_node_in_group("event_manager")
	if _manager:
		for game in _manager.minigames:
			if game.name == captcha_game_name:
				_captcha = game
		for game in _manager.minigames:
			if game.name == clippy_game_name:
				_clippy = game
		if _clippy == null:
			push_warning("browserwindow: no minigame called '%s' in the event manager" % clippy_game_name)
		if _captcha:
			_captcha.connect("finished", _on_captcha_finished)
		else:
			push_warning("browserwindow: no minigame called '%s' in the event manager" % captcha_game_name)
	else:
		push_warning("browserwindow: no event manager found")


func _on_icon_opened(id: String) -> void:
	if id == "browser":
		open()


# ---------- public ----------

func open() -> void:
	if _awaiting_captcha:
		return                            # the captcha is on screen
	_window.show()
	WindowLayers.raise(self)
	if not InternetState.connected:
		_show_unavailable()
	elif _showing_unavailable or _history.is_empty():
		_history.clear()
		_history_index = -1
		navigate("")                      # first time online: the home page


func add_page(address: String, builder: Callable) -> void:
	_pages[normalise(address)] = builder


# "HTTPS://www.Nexus-Corp.net/" -> "www.nexus-corp.net"
func normalise(address: String) -> String:
	var s := address.strip_edges().to_lower()
	for scheme in ["https://", "http://"]:
		if s.begins_with(scheme):
			s = s.trim_prefix(scheme)
	return s.rstrip("/")


# "" = the home page
func navigate(address: String, remember := true) -> void:
	if _loading or _portal_busy:
		return
	if not InternetState.connected:
		_show_unavailable()
		return
	var key := normalise(address)
	if remember:
		_history.resize(_history_index + 1)          # going somewhere new throws away the "forward" pages
		_history.append(key)
		_history_index = _history.size() - 1
	_address.text = key
	_update_buttons()
	_loading = true
	_status.text = "Opening page..."
	if load_time > 0.0:
		_set_page(_page_blank())
		await get_tree().create_timer(load_time).timeout
	_loading = false
	if not InternetState.connected or not _window.is_inside_tree():
		return
	_show_key(key)


# ---------- showing pages ----------

func _show_key(key: String) -> void:
	_showing_unavailable = false
	if key == "":
		_set_page(_page_home())
	elif _pages.has(key):
		_set_page(_pages[key].call())
	else:
		_set_page(_page_not_found(key))
		_status.text = "Done"
		page_opened.emit(key)
		return
	_status.text = "Done"
	page_opened.emit(key)
	if key == normalise(portal.url):
		portal_opened.emit()


func _show_unavailable() -> void:
	_showing_unavailable = true
	_address.text = ""
	_address.editable = false
	_go.disabled = true
	_back.disabled = true
	_home.disabled = true
	_status.text = "Offline"
	_set_page(_page_unavailable())


func _set_page(page: Control) -> void:
	for child in _page_holder.get_children():
		child.queue_free()
	_address.editable = InternetState.connected
	_go.disabled = not InternetState.connected
	_home.disabled = not InternetState.connected
	_page_holder.add_child(page)


func _update_buttons() -> void:
	_back.disabled = _history_index <= 0
	_home.disabled = false
	_go.disabled = false
	_address.editable = true


# ---------- the window content ----------

func _build_content() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 4.0
	root.offset_top = 4.0
	root.offset_right = -4.0
	root.offset_bottom = -4.0
	root.theme = _make_theme()

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	root.add_child(bar)

	_back = _make_button("Back")
	_back.pressed.connect(_on_back)
	bar.add_child(_back)
	_home = _make_button("Home")
	_home.pressed.connect(func() -> void: navigate(""))
	bar.add_child(_home)

	_address = LineEdit.new()
	_address.placeholder_text = "Address"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.custom_minimum_size = Vector2(0, 26)
	_address.select_all_on_focus = true
	_address.add_theme_stylebox_override("normal", _flat(_field_fill, Color(0.35, 0.38, 0.4), 1, 6, 3))
	_address.add_theme_stylebox_override("focus", _flat(_field_fill.lightened(0.1), Color(0.12, 0.12, 0.18), 2, 5, 2))
	_address.add_theme_stylebox_override("read_only", _flat(Color(0.82, 0.84, 0.84), Color(0.5, 0.52, 0.55), 1, 6, 3))
	_address.add_theme_color_override("font_color", _page_text)
	_address.add_theme_color_override("font_uneditable_color", Color(0.45, 0.47, 0.5))
	_address.add_theme_color_override("font_placeholder_color", Color(0.5, 0.52, 0.55))
	_address.add_theme_color_override("caret_color", _page_text)
	_address.text_submitted.connect(func(text: String) -> void: navigate(text))
	bar.add_child(_address)

	_go = _make_button("Go")
	_go.pressed.connect(func() -> void: navigate(_address.text))
	bar.add_child(_go)

	_page_holder = PanelContainer.new()
	_page_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_holder.clip_contents = true
	_page_holder.add_theme_stylebox_override("panel", _flat(_page_fill, Color(0.35, 0.38, 0.4), 1, 0, 0))
	root.add_child(_page_holder)

	_status = Label.new()
	_status.text = "Offline"
	_status.add_theme_color_override("font_color", text_color)
	root.add_child(_status)
	return root


func _on_back() -> void:
	if _history_index > 0:
		_history_index -= 1
		navigate(_history[_history_index], false)


func _make_theme() -> Theme:
	var theme := Theme.new()
	var f: Font = font
	if f == null and ResourceLoader.exists("res://texture/ui bullshit/fonts/PixeloidSans.otf"):
		f = load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
	if f != null:
		theme.default_font = f
	theme.default_font_size = font_size
	return theme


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


func _make_button(text: String, on_page := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 26)
	var dark := Color(0.12, 0.12, 0.18)
	var fill := Color(0.86, 0.88, 0.88)
	var hover := Color(0.93, 0.95, 0.95)
	var pressed := Color(0.65, 0.68, 0.68)
	var disabled := Color(0.74, 0.76, 0.76)
	var font_col := text_color
	if on_page and dark_mode:                       # buttons inside the page match the dark page
		dark = Color(0.5, 0.55, 0.6)
		fill = Color(0.2, 0.22, 0.27)
		hover = Color(0.28, 0.3, 0.36)
		pressed = Color(0.12, 0.13, 0.17)
		disabled = Color(0.14, 0.15, 0.18)
		font_col = _page_text
	button.add_theme_stylebox_override("normal", _flat(fill, dark, 2, 8, 3))
	button.add_theme_stylebox_override("hover", _flat(hover, dark, 2, 8, 3))
	button.add_theme_stylebox_override("pressed", _flat(pressed, dark, 2, 8, 3))
	button.add_theme_stylebox_override("disabled", _flat(disabled, Color(0.5, 0.52, 0.55), 2, 8, 3))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, font_col)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.5))
	return button


# ---------- page building blocks ----------

# every page: a scroll area with a column of stuff in it
func _page_base() -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	return [scroll, column]


func _label(text: String, size := 0, color := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", _page_text if color == Color.TRANSPARENT else color)
	if size > 0:
		label.add_theme_font_size_override("font_size", size)
	return label


func _link(text: String, address: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(color_name, _page_link)
	b.pressed.connect(func() -> void: navigate(address))
	return b


func _page_blank() -> Control:
	return Control.new()


func _page_unavailable() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label("Internet Explorer unavailable", 18, _page_error))
	column.add_child(_label("Not connected to the internet."))
	column.add_child(_label("Use \"Connect to the Internet\" on your desktop, then try again."))
	return parts[0]


func _page_home() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label("Welcome to Internet Explorer", 18))
	column.add_child(_label("Type an address in the bar above and press Enter."))
	if not bookmarks.is_empty():
		column.add_child(HSeparator.new())
		column.add_child(_label("Bookmarks"))
		for address in bookmarks:
			column.add_child(_link(address, address))
	return parts[0]


func _page_not_found(key: String) -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label("Web page not found", 18, _page_error))
	column.add_child(_label("The address \"%s\" does not lead anywhere." % key))
	column.add_child(_label("Check that you typed it correctly, or go back to the home page."))
	column.add_child(_link("Go to the home page", ""))
	return parts[0]


func _page_catpix() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label("CatPix", 18))
	column.add_child(_label("Welcome to catpix.com. The #1 website for cat pics."))
	var grid := GridContainer.new()
	grid.columns = cat_columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)

	var pics: Array[Texture2D] = cat_images.duplicate()
	for tex in pics:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(tex.get_size()) * cat_scale if cat_images.is_empty() else Vector2(170, 130)
		grid.add_child(pic)
	return parts[0]

func _page_portal() -> Control:
	if InternetState.logged_in:
		return _page_portal_home()
	return _page_portal_login()


func _page_portal_login() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label(portal.company, 20))
	column.add_child(_label("Employee Portal"))
	column.add_child(HSeparator.new())
	column.add_child(_label("Username"))
	_user_field = _make_field()
	column.add_child(_user_field)
	column.add_child(_label("Password"))
	_pass_field = _make_field()
	_pass_field.secret = true
	_pass_field.secret_character = "*"
	column.add_child(_pass_field)
	_login_error = _label("", 0, _page_error)
	_login_error.hide()
	column.add_child(_login_error)
	var button := _make_button("Log in", true)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size = Vector2(110, 28)
	button.pressed.connect(_on_login_pressed)
	column.add_child(button)
	_user_field.text_submitted.connect(func(_t: String) -> void: _pass_field.grab_focus())
	_pass_field.text_submitted.connect(func(_t: String) -> void: _on_login_pressed())
	_user_field.grab_focus.call_deferred()
	return parts[0]


func _page_portal_loading() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label(portal.company, 20))
	_load_label = _label(portal_loading_lines[0] if not portal_loading_lines.is_empty() else "Loading...")
	column.add_child(_load_label)
	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.max_value = 100.0
	_load_bar.value = 0.0
	_load_bar.custom_minimum_size = Vector2(0, 18)
	_load_bar.add_theme_stylebox_override("background", _flat(_field_fill, Color(0.35, 0.38, 0.4), 1, 0, 0))
	_load_bar.add_theme_stylebox_override("fill", _flat(_page_link, _page_link, 0, 0, 0))
	column.add_child(_load_bar)
	return parts[0]


func _page_portal_home() -> Control:
	var parts := _page_base()
	var column: VBoxContainer = parts[1]
	column.add_child(_label(portal.company, 20))
	column.add_child(_label("Employee Portal  |  Logged in as %s" % portal.username))
	column.add_child(HSeparator.new())

	# clippy, the assistant
	var assistant := HBoxContainer.new()
	assistant.add_theme_constant_override("separation", 14)
	var face: Control = load("res://scripts/clippyavatar.gd").new()
	if _clippy != null:
		face.frames = _clippy.avatar_frames
	assistant.add_child(face)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	side.add_child(_label("Need help? Our virtual assistant Clippy is here for you."))
	var ask := _make_button("Ask Clippy", true)
	ask.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ask.custom_minimum_size = Vector2(130, 28)
	ask.pressed.connect(_open_clippy)
	side.add_child(ask)
	assistant.add_child(side)
	column.add_child(assistant)
	column.add_child(HSeparator.new())

	# lots of information, most of it encrypted
	var dim := _page_text.darkened(0.35)
	var tags := ["[ENCRYPTED]", "[ACCESS DENIED]", "[DATA UNAVAILABLE]", "[ENCRYPTED]", "[CORRUPTED]"]
	var rng := RandomNumberGenerator.new()
	for title in portal_sections:
		rng.seed = hash(title)
		column.add_child(_label(title, 14))
		var noise := ""
		for row in 2:
			for group in 6:
				noise += "%04x " % rng.randi_range(0, 0xffff)
			noise = noise.strip_edges() + "\n"
		column.add_child(_label(noise.strip_edges(), 0, dim))
		column.add_child(_label(tags[rng.randi() % tags.size()], 0, _page_error))
	return parts[0]


func _open_clippy() -> void:
	if _manager == null or _clippy == null:
		push_warning("browserwindow: clippy is not available")
		return
	_manager.launch(_clippy)


func _make_field() -> LineEdit:
	var field := LineEdit.new()
	field.custom_minimum_size = Vector2(300, 28)
	field.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	field.add_theme_stylebox_override("normal", _flat(_field_fill, Color(0.35, 0.38, 0.4), 1, 6, 3))
	field.add_theme_stylebox_override("focus", _flat(_field_fill.lightened(0.1), Color(0.12, 0.12, 0.18), 2, 5, 2))
	field.add_theme_color_override("font_color", _page_text)
	field.add_theme_color_override("caret_color", _page_text)
	return field


# ---------- the portal login ----------

func _on_login_pressed() -> void:
	if _portal_busy or not is_instance_valid(_user_field):
		return
	var user_ok := _user_field.text.strip_edges().to_lower() == portal.username.to_lower()   # username: capitals don't matter
	var pass_ok := _pass_field.text == portal.password                                      # password: exact
	if not (user_ok and pass_ok):
		get_tree().call_group("a3_data_recorder", "record", &"login_failed")
		_login_error.text = "Incorrect username or password."
		_login_error.show()
		_pass_field.text = ""
		_pass_field.grab_focus()
		return
	_start_portal_login()


func _lock_bar(locked: bool) -> void:
	_address.editable = not locked
	_go.disabled = locked
	_home.disabled = locked
	_back.disabled = locked or _history_index <= 0


# correct login -> loading screen -> captcha (Sami's) -> logged in
func _start_portal_login() -> void:
	_portal_busy = true
	_set_page(_page_portal_loading())
	_lock_bar(true)
	_status.text = "Logging in..."

	var tween := create_tween()
	tween.tween_property(_load_bar, "value", 100.0, login_load_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var step := login_load_time / maxf(1.0, float(portal_loading_lines.size()))
	for line in portal_loading_lines:
		if is_instance_valid(_load_label):
			_load_label.text = line
		await get_tree().create_timer(step).timeout

	if _manager and _captcha:
		_awaiting_captcha = true
		_window.hide()                      # the captcha takes over the screen
		_manager.launch(_captcha)
	else:
		_finish_login()                     # no captcha found: just log in


func _on_captcha_finished() -> void:
	if not _awaiting_captcha:
		return
	_awaiting_captcha = false
	await get_tree().create_timer(back_delay).timeout
	if _manager and _captcha:
		_manager.close_game(_captcha)
	_finish_login()


func _finish_login() -> void:
	_portal_busy = false
	InternetState.logged_in = true
	_window.show()
	WindowLayers.raise(self)
	_set_page(_page_portal_home())
	_lock_bar(false)
	_address.text = normalise(portal.url)
	_status.text = "Done"
	portal_logged_in.emit()
