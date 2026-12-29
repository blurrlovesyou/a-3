extends Control

const INK := Color("152832")
const FONT_PATH := "res://texture/ui bullshit/fonts/PixeloidSans.otf"
const BANDS := [50, 100, 160, 240, 350, 500, 700, 1000, 1450, 2100, 3000, 4300, 6200, 9000, 14000]

@export var window_scene: PackedScene
@export var icon_id := "music"
@export var window_position := Vector2(280, 180)
@export var font: Font

var win: Variant
var music: Variant
var play := Button.new()
var volume := HSlider.new()
var display := ColorRect.new()
var levels := PackedFloat32Array()


#the music and the helper fucntions to control it are in headphones.gd
func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not window_scene:
		window_scene = load("res://scenes/window.tscn")
	win = window_scene.instantiate()
	add_child(win)
	win.free_on_close = false
	win.hide()
	win.position = window_position
	win.size = Vector2(408, 244)
	win.set_title("Music Player")
	var bg := ColorRect.new()
	bg.color = Color("c8cbd0")
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	win.add_child(bg)
	win.move_child(bg, 0)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
	win.set_content(_content())
	win.visibility_changed.connect(_visibility)
	set_process(false)
	_hook.call_deferred()

func _hook() -> void:
	var explorer := get_tree().get_first_node_in_group("desktop_explorer")
	for icon in get_tree().get_nodes_in_group("desktop_icon"):
		if icon.get("icon_id") == icon_id and icon.has_signal("opened"):
			icon.connect("opened", _on_icon)
			return
	if explorer and explorer.has_signal("icon_opened"):
		explorer.connect("icon_opened", _on_icon)

func _on_icon(id: String) -> void:
	if id == icon_id:
		open()

func open() -> void:
	show()
	win.show()
	var layers := get_node_or_null("/root/WindowLayers")
	if layers:
		layers.call("raise", self)
	else:
		move_to_front()

func _content() -> Control:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	root.add_theme_constant_override("separation", 6)
	root.theme = Theme.new()
	if not font and ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	if font:
		root.theme.default_font = font
	root.theme.default_font_size = 15
	root.theme.set_color("font_color", "Label", INK)
	var title := Label.new()
	title.text = "headphonestheme.mp3"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	display.color = INK
	display.size_flags_vertical = SIZE_EXPAND_FILL
	display.custom_minimum_size.y = 48
	root.add_child(display)
	levels.resize(BANDS.size() - 1)
	display.draw.connect(_draw_bars)
	var colors := {"normal": "6bc1e1", "hover": "9ce1fa", "pressed": "479bbd", "disabled": "b9bdc2"}
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(row)
	for caption in ["|<<", "Pause", ">>|"]:
		var button := play if caption == "Pause" else Button.new()
		button.text = caption
		button.disabled = button != play
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(100 if button == play else 64, 32)
		button.add_theme_color_override("font_disabled_color", Color("82868d"))
		for state in colors:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(colors[state])
			box.border_color = Color("8c929a") if state == "disabled" else INK
			box.set_border_width_all(2)
			button.add_theme_stylebox_override(state, box)
		for key in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(key, INK)
		row.add_child(button)
	play.pressed.connect(_toggle)
	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	var label := Label.new()
	label.text = "Volume"
	bottom.add_child(label)
	volume.size_flags_horizontal = SIZE_EXPAND_FILL
	volume.focus_mode = FOCUS_NONE
	volume.max_value = 100.0
	volume.step = 1.0
	volume.value_changed.connect(_volume_changed)
	bottom.add_child(volume)
	return root

func _visibility() -> void:
	levels.fill(0.0)
	set_process(win.is_visible_in_tree())
	if not win.is_visible_in_tree():
		return
	music = get_tree().get_first_node_in_group("music_headphones")
	play.disabled = not is_instance_valid(music) or music.song == null
	volume.editable = not play.disabled
	if not play.disabled:
		volume.set_value_no_signal(music.music_volume * 100.0)

func _toggle() -> void:
	if is_instance_valid(music):
		music.toggle_music()

func _volume_changed(value: float) -> void:
	if is_instance_valid(music):
		music.set_music_volume(value / 100.0)

func _process(delta: float) -> void:
	var playing: bool = is_instance_valid(music) and music.music_playing()
	play.text = "Pause" if playing else "Play"
	for i in levels.size():
		levels[i] = maxf(0.0, levels[i] - delta * 2.4)
	if playing and music.spectrum != null:
		var spectrum: AudioEffectSpectrumAnalyzerInstance = music.spectrum
		for i in levels.size():
			var peak := spectrum.get_magnitude_for_frequency_range(BANDS[i], BANDS[i + 1]).length()
			var db := linear_to_db(maxf(peak, 0.00001))
			levels[i] = maxf(levels[i], clampf((db + 74.0) / 62.0, 0, 1))
	display.queue_redraw()

func _draw_bars() -> void:
	var step := floorf((display.size.x - 12) / levels.size())
	var left := floorf((display.size.x - step * levels.size()) / 2)
	var rows := maxi(1, floori((display.size.y - 8) / 5))
	for i in levels.size():
		for j in rows:
			var color := Color("253f4c")
			if j < roundi(levels[i] * rows):
				color = Color("fe7a6f") if j >= rows - 2 else Color("75e3dd")
			display.draw_rect(Rect2(left + i * step + 2, display.size.y - 8 - j * 5, step - 4, 3), color)
