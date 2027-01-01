extends Control
# the brain of the desktop icons. the icons themselves are scenes you place by hand
# (scenes/desktopicons.tscn has them all, open it and drag them where you want).
#
# this script: selects/deselects icons, and makes trojan.zip + readme appear
# when the chat receives the attachment.

signal icon_opened(id: String)          # double click on an icon. the apps get hooked up on this

@export var reveal_sound: AudioStream
@export var debug_clicks := false         # temporary: prints every click that reaches the desktop (to find why icons don't react)

var _icons := {}                         # icon_id -> icon node
var _audio: AudioStreamPlayer


func _ready() -> void:
	add_to_group("desktop_explorer")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio = AudioStreamPlayer.new()
	add_child(_audio)

	for icon in get_tree().get_nodes_in_group("desktop_icon"):
		_icons[icon.icon_id] = icon
		icon.opened.connect(_on_icon_opened)
		icon.selected.connect(_on_icon_selected)

	var chat := _find_chat()
	if chat:
		chat.attachment_received.connect(_on_attachment_received)
	else:
		push_warning("desktopexplorer: no chat app found (nothing with an attachment_received signal)")

	if Playtest.SKIP_INTRO:                  # playtesting: trojan.zip and readme are already there
		for id in ["trojan", "readme"]:
			if _icons.has(id):
				_icons[id].show()
		InternetState.connected = true
		InternetState.logged_in = true
		InternetState.server_ip_found = true
		if _icons.has("terminal"):
			_icons["terminal"].show()


func _input(event: InputEvent) -> void:
	if debug_clicks and event is InputEventMouseButton and event.pressed:
		var hovered := get_viewport().gui_get_hovered_control()
		print("desktopexplorer: click at ", get_global_mouse_position(), " over: ", hovered.get_path() if hovered else "nothing")
	# a click on empty desktop un-selects everything
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos := get_global_mouse_position()
		for icon in _icons.values():
			if icon.visible and icon.get_global_rect().has_point(pos):
				return
		_deselect_all()


# ---------- public ----------

func reveal(id: String) -> void:
	if _icons.has(id):
		_icons[id].pop_in()
		if reveal_sound:
			_audio.stream = reveal_sound
			_audio.play()


func set_badge(id: String, on: bool) -> void:
	if _icons.has(id):
		_icons[id].set_badge(on)


# clippy calls this when the player got the server ip: the terminal icon appears and a note writes the ip down
func on_ip_found(ip: String) -> void:
	reveal("terminal")
	set_badge("terminal", true)
	# the note lives in the same container as the terminal window, so it can stay above it
	var manager := get_tree().get_first_node_in_group("event_manager")
	var container: Node = manager.get_node_or_null("games") if manager else null
	if container == null:
		container = get_parent()
	var note := IpNote.new()
	container.add_child(note)
	note.setup(ip)
	note.move_to_front()


func hide_icon(id: String) -> void:
	if _icons.has(id):
		_icons[id].hide()


# ---------- internals ----------

func _find_chat() -> Node:
	# the chat app is the node that has the attachment_received signal
	for node in get_tree().root.find_children("*", "Control", true, false):
		if node.has_signal("attachment_received"):
			return node
	return null


func _on_attachment_received(file_name: String) -> void:
	if file_name == "trojan.zip":
		reveal("trojan")
		await get_tree().create_timer(0.7).timeout
		reveal("readme")


func _on_icon_selected(icon: Control) -> void:
	_deselect_all()
	icon.set_selected(true)


func _on_icon_opened(id: String) -> void:
	icon_opened.emit(id)


func _deselect_all() -> void:
	for icon in _icons.values():
		icon.set_selected(false)
