extends Control

const FILTER := preload("res://scripts/booth.gdshader")
const LOOKS := ["Original", "Love Letter", "Stardust", "Bubble", "Twins", "Twirl", "8-bit", "Pop Art", "Silver"]
const FONT_PATH := "res://texture/ui bullshit/fonts/PixeloidSans.otf"
const ALBUM := "user://PhotoBooth"
const INK := Color("152832ff")
const PAPER := Color("f0faffff")
const PINK := Color("6bc1e1ff")
const PLUM := Color("2a3d62ff")
const LIMIT := 10

#simple cute photobooth thingy, the effects are in booth.gdshader 
#it also can store images to the players drive!!!!
@export var window_scene: PackedScene
@export var shutter_sound: AudioStream
@export var window_title := "Photo Booth"
@export var window_size := Vector2(554, 606)
@export var window_position := Vector2(220, 42)
@export var icon_id := "photobooth"
@export var font: Font
@export var font_size := 15

var shutter_player := AudioStreamPlayer.new()
var win: Variant
var extension: Variant
var feed: Variant
var screen := SubViewport.new()
var source := TextureRect.new()
var fx := ShaderMaterial.new()
var preview := TextureRect.new()
var grid := GridContainer.new()
var notice := Label.new()
var number := Label.new()
var flash := ColorRect.new()
var bar := HBoxContainer.new()
var roll := HBoxContainer.new()
var strip := ScrollContainer.new()
var empty := Label.new()
var selected: TextureRect
var busy := false
var opening := false
var session := 0

func _ready() -> void:
	add_child(shutter_player)
	mouse_filter = MOUSE_FILTER_IGNORE
	if not window_scene:
		window_scene = load("res://scenes/window.tscn")
	win = window_scene.instantiate()
	add_child(win)
	win.free_on_close = false
	win.hide()
	win.size = window_size
	win.position = window_position
	win.set_title(window_title)
	var bg := ColorRect.new()
	bg.color = Color("c8cbd0")
	_cover(win, bg)
	win.move_child(bg, 0)
	win.set_content(_content())
	win.visibility_changed.connect(_visibility)
	tree_exiting.connect(_release)
	_connect_icons.call_deferred()

func _connect_icons() -> void:
	var explorer := get_tree().get_first_node_in_group("desktop_explorer")
	for item in get_tree().get_nodes_in_group("desktop_icon"):
		if item.get("icon_id") == icon_id and item.has_signal("opened"):
			item.connect("opened", _icon)
			explorer = null
	if explorer and explorer.has_signal("icon_opened"):
		explorer.connect("icon_opened", _icon)
	if get_tree().current_scene == self:
		open()

func _icon(id: String) -> void:
	if id == icon_id:
		open()

func open() -> void:
	show()
	win.show()
	var area := size if size.x > 0 and size.y > 0 else get_viewport_rect().size
	var limit := (area - window_size - Vector2(0, 40)).max(Vector2.ZERO)
	win.position = win.position.clamp(Vector2.ZERO, limit)
	var layers := get_node_or_null("/root/WindowLayers")
	if layers:
		layers.call("raise", self)
	else:
		move_to_front()

func _cover(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.mouse_filter = MOUSE_FILTER_IGNORE
	child.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _style(color: Color, edge := INK) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_content_margin_all(4)
	return box

func _button(title: String, action: Callable, tint := PAPER, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(86, 36)
	b.add_theme_stylebox_override("normal", _style(tint))
	b.add_theme_stylebox_override("hover", _style(tint.lightened(0.3), PLUM))
	b.add_theme_stylebox_override("pressed", _style(tint.darkened(0.15)))
	b.pressed.connect(action)
	if not parent:
		parent = bar
	parent.add_child(b)
	return b

func _content() -> Control:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.theme = Theme.new()
	if not font and ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	if font:
		root.theme.default_font = font
	root.theme.default_font_size = maxi(15, font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		root.theme.set_color(key, "Button", INK)
	root.theme.set_constant("icon_max_width", "Button", 26)
	screen.size = Vector2i(800, 600)
	screen.disable_3d = true
	add_child(screen)
	screen.add_child(source)
	source.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	source.size = Vector2(800, 600)
	fx.shader = FILTER
	fx.set_shader_parameter("mirrored", true)
	source.material = fx
	var aspect := AspectRatioContainer.new()
	aspect.ratio = 4.0 / 3.0
	aspect.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(aspect)
	var stage := ColorRect.new()
	stage.color = INK
	aspect.add_child(stage)
	_cover(stage, preview)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover(stage, grid)
	grid.columns = 3
	for axis in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(axis, 0)
	for i in LOOKS.size():
		var tile := _button("", _choose.bind(i), Color.TRANSPARENT, grid)
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		for state in ["hover", "pressed"]:
			tile.add_theme_stylebox_override(state, _style(Color.TRANSPARENT, PINK))
		var badge := Label.new()
		badge.text = LOOKS[i]
		badge.add_theme_stylebox_override("normal", _style(INK))
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		tile.add_child(badge)
		badge.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
		badge.grow_horizontal = GROW_DIRECTION_BOTH
		badge.grow_vertical = GROW_DIRECTION_BEGIN
	for label in [notice, number, empty]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", PAPER)
	_cover(stage, notice)
	_cover(stage, number)
	number.add_theme_font_size_override("font_size", 80)
	number.add_theme_constant_override("outline_size", 10)
	_cover(stage, flash)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(bar)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _style(PLUM))
	root.add_child(tray)
	tray.add_child(strip)
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.custom_minimum_size.y = 66
	strip.add_child(roll)
	roll.size_flags_vertical = SIZE_SHRINK_CENTER
	empty.text = "Your snapshots will appear here"
	empty.mouse_filter = MOUSE_FILTER_IGNORE
	empty.add_theme_color_override("font_color", Color("cbe5f5"))
	tray.add_child(empty)
	return root

func _release() -> void:
	session += 1
	if is_instance_valid(feed):
		feed.feed_is_active = false
	feed = null
	if not is_instance_valid(source):
		return
	source.texture = null
	fx.set_shader_parameter("chroma", null)
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _visibility() -> void:
	_release()
	if not win.is_visible_in_tree():
		return
	_reset(true)
	CameraServer.monitoring_feeds = true
	var windows := OS.get_name() == "Windows"
	if windows and CameraServer.feeds().is_empty() and not extension:
		if not ClassDB.class_exists("CameraServerExtension"):
			_error("Windows camera extension missing")
			return
		extension = ClassDB.instantiate("CameraServerExtension")
	if extension and not extension.permission_granted():
		extension.request_permission()
	var token := session
	for attempt in 80:
		await get_tree().create_timer(0.1).timeout
		if token != session:
			return
		if not feed:
			var feeds := CameraServer.feeds()
			if feeds.is_empty() or (extension and not extension.permission_granted()):
				continue
			var camera: Variant = feeds[0]
			if not camera or camera.feed_is_active:
				_error("Camera unavailable or busy")
				return
			if windows and not _format(camera):
				_error("Unsupported camera format")
				return
			feed = camera
			feed.feed_is_active = true
			source.texture = _texture(CameraServer.FEED_RGBA_IMAGE)
		var mode: int = feed.get_datatype()
		var dims := source.texture.get_size()
		if mode in [CameraFeed.FEED_NOIMAGE, CameraFeed.FEED_EXTERNAL] or dims.x < 4 or dims.y < 4:
			continue
		var enc := 0
		if mode == CameraFeed.FEED_YCBCR_SEP:
			enc = 3
			fx.set_shader_parameter("chroma", _texture(CameraServer.FEED_CBCR_IMAGE))
		elif mode == CameraFeed.FEED_YCBCR:
			enc = 2
		fx.set_shader_parameter("encoding", enc)
		var ratio := dims.aspect() * 0.75
		fx.set_shader_parameter("crop", Vector2(minf(1, 1 / ratio), minf(1, ratio)))
		opening = false
		notice.text = ""
		_view(selected)
		return
	_error("No image. Check camera access.")

func _texture(plane: CameraServer.FeedImage) -> CameraTexture:
	var tex := CameraTexture.new()
	tex.camera_feed_id = feed.get_id()
	tex.which_feed = plane
	return tex

func _format(camera: Variant) -> bool:
	var formats: Array = camera.get_formats()
	var scores: Array[int] = []
	for fmt in formats:
		scores.append(absi(int(fmt.get("width", 800)) - 800) + absi(int(fmt.get("height", 600)) - 600))
	var order := range(formats.size())
	order.sort_custom(func(a, b): return scores[a] < scores[b])
	for i in order:
		if camera.set_format(i, {}):
			return true
	return formats.is_empty()

func _error(reason: String) -> void:
	_release()
	notice.text = reason
	_reset()

func _process(_delta: float) -> void:
	if not opening and source.texture and (not is_instance_valid(feed) or not feed.feed_is_active):
		_error("Camera disconnected")


func _view(photo: TextureRect = null, effects := false) -> void:
	if busy and photo:
		return
	selected = photo
	var live := not opening and source.texture != null
	grid.visible = effects
	fx.set_shader_parameter("grid", effects)
	notice.visible = not photo and not live
	preview.texture = photo.texture if photo else screen.get_texture()
	preview.visible = not notice.visible
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live and not photo else SubViewport.UPDATE_DISABLED
	for b in bar.get_children():
		bar.remove_child(b)
		b.queue_free()
	empty.visible = roll.get_child_count() == 0
	if photo:
		_button("Back", _view)
		var save := _button("Save", _save, PINK)
		if photo.has_meta("saved"):
			save.text = "Saved"
			save.disabled = true
		_button("Folder", _folder)
		_button("Remove", _remove)
	elif effects:
		_button("Back", _view, PINK)
	elif busy:
		_button("Cancel", _reset)
	elif live:
		var shutter := _button("Take photo", _shoot, Color("e95f60ff"))
		if roll.get_child_count() >= LIMIT:
			shutter.text = "Roll full"
			shutter.disabled = true
		_button("Effects", _view.bind(null, true), PINK)
	elif not opening:
		_button("Retry", _visibility)

func _choose(index: int) -> void:
	fx.set_shader_parameter("effect", index)
	_view()

func _reset(starting := false) -> void:
	opening = starting
	if starting:
		notice.text = "Opening camera..."
	session += 1
	busy = false
	flash.hide()
	number.text = ""
	_view()

func _shoot() -> void:
	busy = true
	_view()
	var token := session
	for n in [3, 2, 1]:
		number.text = str(n)
		await get_tree().create_timer(1.0).timeout
		if token != session:
			return
	number.text = ""
	await RenderingServer.frame_post_draw
	if token != session:
		return
	var img := screen.get_texture().get_image()
	if img == null or img.is_empty():
		_error("Couldn't capture a photo")
		return
	img.convert(Image.FORMAT_RGBA8)
	flash.show()
	if shutter_sound:
		shutter_player.stream = shutter_sound
		shutter_player.play()
	await get_tree().create_timer(0.1).timeout
	if token != session:
		return
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = ImageTexture.create_from_image(img)
	var thumb := _button("", _view.bind(pic), PAPER, roll)
	thumb.custom_minimum_size = Vector2(64, 50)
	_cover(thumb, pic)
	pic.offset_left = 4
	pic.offset_top = 4
	pic.offset_right = -4
	pic.offset_bottom = -4
	roll.move_child(thumb, 0)
	strip.scroll_horizontal = 0
	_reset()

func _remove() -> void:
	var b := bar.get_child(-1) as Button
	if b.text != "Confirm":
		b.text = "Confirm"
		return
	var thumb := selected.get_parent()
	roll.remove_child(thumb)
	thumb.queue_free()
	_view()

func _folder() -> void:
	var path := ProjectSettings.globalize_path(ALBUM)
	DirAccess.make_dir_recursive_absolute(path)
	OS.shell_open(path)

func _save() -> void:
	var path := ProjectSettings.globalize_path(ALBUM)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var file := path.path_join("Booth-" + stamp + ".png")
	var i := 0
	while FileAccess.file_exists(file):
		i += 1
		file = path.path_join("Booth-%s-%d.png" % [stamp, i])
	if DirAccess.make_dir_recursive_absolute(path) != OK or selected.texture.get_image().save_png(file) != OK:
		bar.get_child(1).set("text", "Retry save")
		return
	selected.set_meta("saved", true)
	_view(selected)
