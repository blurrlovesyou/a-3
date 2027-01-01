class_name IpNote
extends Control
# a little Notepad window in the bottom right corner, just above the taskbar.
# the player "types" the server ip into it after clippy gave it (so the player writes it down).
# built in code, the desktop explorer adds it when the ip is found. click the x to close it.

const FONT := "res://texture/ui bullshit/fonts/PixeloidSans.otf"
const FONT_BOLD := "res://texture/ui bullshit/fonts/PixeloidSans-Bold.otf"
const NOTE_SIZE := Vector2(300, 175)
const TYPE_SPEED := 0.045

var _text: RichTextLabel


func setup(ip: String) -> void:
	name = "ipnote"
	add_to_group("ip_note")
	size = NOTE_SIZE
	custom_minimum_size = NOTE_SIZE
	position = Vector2(1024, 730) - NOTE_SIZE - Vector2(10, 6)     # bottom right, above the taskbar
	mouse_filter = Control.MOUSE_FILTER_STOP

	var font: Font = load(FONT)
	var bold: Font = load(FONT_BOLD)

	# window frame (dark grey, never white: the camera bloom makes white glow)
	var frame := Panel.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.22, 0.24, 0.28)
	frame_style.border_color = Color(0.5, 0.53, 0.58)
	frame_style.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := Label.new()
	title.text = "Untitled - Notepad"
	title.add_theme_font_override("font", bold)
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.9, 0.9, 0.88))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	title.position = Vector2(8, 4)

	var close := Button.new()
	close.text = "x"
	close.custom_minimum_size = Vector2(22, 20)
	close.size = Vector2(22, 20)
	close.add_theme_font_override("font", bold)
	close.pressed.connect(queue_free)
	add_child(close)
	close.position = Vector2(NOTE_SIZE.x - 28, 4)

	# the text area
	var paper := ColorRect.new()
	paper.color = Color(0.09, 0.1, 0.12)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.position = Vector2(5, 28)
	paper.size = NOTE_SIZE - Vector2(10, 33)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = false
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_override("normal_font", font)
	_text.add_theme_font_size_override("normal_font_size", 17)
	_text.add_theme_color_override("default_color", Color(0.85, 0.92, 0.85))
	paper.add_child(_text)
	_text.position = Vector2(6, 4)
	_text.size = paper.size - Vector2(12, 8)
	_text.text = "server ip: %s\n\nin the terminal type:\nconnect %s" % [ip, ip]
	_text.visible_characters = 0

	_type()


# typed out one letter at a time, like the player is writing it down
func _type() -> void:
	var total := _text.get_total_character_count()
	await get_tree().create_timer(0.6).timeout
	for i in total + 1:
		if not is_inside_tree():
			return
		_text.visible_characters = i
		await get_tree().create_timer(TYPE_SPEED).timeout
	_text.visible_characters = -1


# keeps the note on top of the terminal (the ip must stay readable while typing)
func bring_to_front() -> void:
	move_to_front()
