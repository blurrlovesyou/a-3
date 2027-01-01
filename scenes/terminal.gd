extends Control

signal kill_requested

@export var event_manager: Node
@export var wire_game: Control

@onready var output: RichTextLabel = $Padding/VBox/Output
@onready var command_input: LineEdit = $Padding/VBox/InputRow/CommandInput
@onready var prompt: Label = $Padding/VBox/InputRow/Prompt
@onready var terminal_window: Control = $"../../../.."

const PROMPT_TEXT := "PS C:\\Users\\24237>"

const COLOR_TEXT := Color("#E6E6E6")
const COLOR_PROMPT := Color("#9BC8DF")
const COLOR_SUCCESS := Color("#89D59A")
const COLOR_ERROR := Color("#F17D7D")

var portal: PortalInfo = preload("res://data/portalinfo.tres")
var wire_completed := false
var _news_shown := false
var _killing := false
var _connecting := false
var _wire_window: Control


func _ready() -> void:
	prompt.text = PROMPT_TEXT

	# bottom right of the desktop (1024 x 768), above the taskbar
	terminal_window.position = Vector2(1024, 730) - terminal_window.size - Vector2(10, 6)

	_setup_terminal_style()

	command_input.text_submitted.connect(_on_command)

	if wire_game:
		wire_game.connect("finished", _on_wire_finished)

	_log("PowerShell 1.03")
	_log("Copyright (C) Nexus Corporation. All rights reserved.")
	_log("")

	# the desktop icon opens this window
	for explorer in get_tree().get_nodes_in_group("desktop_explorer"):
		explorer.connect("icon_opened", _on_icon_opened)
	visibility_changed.connect(_show_news)
	_wire_window = _find_window_of(wire_game)
	if _wire_window:
		_wire_window.set("free_on_close", false)     # closing the wire window only hides it
		_wire_window.visibility_changed.connect(_on_wire_window_visibility)


func _find_window_of(node: Node) -> Control:
	# the window is the child of 'games' that holds the node (same parent as the terminal window)
	var games := terminal_window.get_parent()
	var current := node
	while current != null and current.get_parent() != games:
		current = current.get_parent()
	return current as Control


func _on_icon_opened(id: String) -> void:
	if id != "terminal":
		return
	if wire_game and wire_game.get("running") == true:
		return                                   # the wire game is on screen, leave it alone
	terminal_window.show()
	WindowLayers.raise(terminal_window)
	get_tree().call_group("ip_note", "bring_to_front")
	_focus_command_input()


# the "what's new" message: shown once when the window opens after clippy gave the ip
func _show_news() -> void:
	if not is_visible_in_tree() or _news_shown:
		return
	if not InternetState.server_ip_found:
		return
	_news_shown = true
	_log("[ UPDATE ] new intel received", COLOR_PROMPT)
	_log("  server ip:  " + portal.server_ip, COLOR_SUCCESS)
	_log("  this grants access to servers 005, 004, 003, 002 and 001.")
	_log("  type  connect " + portal.server_ip + "  to start.")
	_log("")
	get_tree().call_group("desktop_explorer", "set_badge", "terminal", false)


# ---------------- COMMANDS ----------------

func _on_command(raw: String) -> void:
	var command := raw.strip_edges()
	command_input.clear()

	if command.is_empty():
		return

	_log(PROMPT_TEXT + " " + command)

	var parts := command.replace("\t", " ").split(" ", false)

	match parts[0].to_lower():

		"help":
			_show_help()

		"clear":
			output.clear()

		"status":
			if wire_completed:
				_log("WIRE LINK: CONNECTED", COLOR_SUCCESS)
			else:
				_log("WIRE LINK: DISCONNECTED")

		"connect":
			if parts.size() != 2:
				_log("Usage: connect <IP>")
				return

			if _norm_ip(parts[1]) != portal.server_ip:
				_log("ERROR: Invalid IP address.", COLOR_ERROR)
				return

			_connect_server()

		"/kill":
			if wire_completed:
				_deploy_trojan()
			else:
				_log("ERROR: No server connection.", COLOR_ERROR)

		_:
			if _norm_ip(parts[0]) == portal.server_ip:       # typing just the ip works too
				_connect_server()
				return
			_log("Command not recognized.", COLOR_ERROR)
			_log("Type 'help' for available commands.")


# dots or dashes both work (172.16.40.12 = 172-16-40-12)
func _norm_ip(text: String) -> String:
	return text.replace(".", "-")


# ---------------- HELP ----------------

func _show_help() -> void:
	_log("Available commands:")

	_help_line("help", "Show available commands")
	_help_line("status", "Check connection status")
	_help_line("clear", "Clear the screen")
	_help_line("connect <IP>", "Connect to server")

	_log("")


func _help_line(command: String, description: String) -> void:
	output.push_color(COLOR_PROMPT)
	output.add_text("  " + command.rpad(16))
	output.pop()

	output.push_color(COLOR_TEXT)
	output.add_text(description + "\n")
	output.pop()


# ---------------- SERVER CONNECTION ----------------

func _connect_server() -> void:
	if not InternetState.server_ip_found:
		_log("ERROR: Server IP not acquired.", COLOR_ERROR)
		return

	if wire_completed:
		_log("Already connected.", COLOR_SUCCESS)
		return

	if event_manager == null or not is_instance_valid(wire_game):
		_log("ERROR: Wire interface not configured.", COLOR_ERROR)
		return

	if event_manager.get("_challenge") != null:
		_log("ERROR: Network busy. Try again in a moment.", COLOR_ERROR)
		return

	_log("Connecting to " + portal.server_ip + "...")
	await get_tree().create_timer(0.8).timeout

	_connecting = true
	terminal_window.hide()
	event_manager.call("launch", wire_game)
	if _wire_window:
		_wire_window.show()
		WindowLayers.raise(_wire_window)


# the player closed the wire window with the x: bring the terminal back, they can type connect again
func _on_wire_window_visibility() -> void:
	if not _connecting or _wire_window.visible or wire_completed or terminal_window.visible:
		return
	_connecting = false
	_log("CONNECTION LOST.", COLOR_ERROR)
	_log("Type connect " + portal.server_ip + " to try again.")
	_log("")
	terminal_window.show()
	WindowLayers.raise(terminal_window)
	_focus_command_input()


# ---------------- /kill ----------------

func _deploy_trojan() -> void:
	if _killing:
		return
	_killing = true
	command_input.editable = false
	kill_requested.emit()
	_log("Uploading trojan.zip to primary server...")
	await get_tree().create_timer(1.2).timeout
	_log("[##########..........] 50%")
	await get_tree().create_timer(1.2).timeout
	_log("[####################] 100%", COLOR_SUCCESS)
	await get_tree().create_timer(0.8).timeout
	_log("Payload installed. Executing...", COLOR_SUCCESS)
	await get_tree().create_timer(1.6).timeout
	get_tree().call_group("ending_sequence", "begin_from_computer")


# ---------------- WIRE COMPLETED ----------------

func _on_wire_finished() -> void:
	wire_completed = true
	_connecting = false

	_log("CONNECTION ESTABLISHED.", COLOR_SUCCESS)
	_log("You are in the PRIMARY SERVER (001).", COLOR_SUCCESS)
	_log("")

	event_manager.call("close_game", wire_game)

	terminal_window.show()
	WindowLayers.raise(terminal_window)

	_focus_command_input()

	# the player remembers the readme (instead of the terminal telling them how to destroy the company)
	await get_tree().create_timer(1.0).timeout
	var dialogue := get_tree().root.find_child("dialogue", true, false)
	if dialogue and dialogue.has_method("play"):
		dialogue.call("play", "killhint")


# ---------------- TERMINAL STYLE ----------------

func _setup_terminal_style() -> void:
	var empty_style := StyleBoxEmpty.new()

	command_input.add_theme_stylebox_override("normal", empty_style)
	command_input.add_theme_stylebox_override("focus", empty_style)
	command_input.add_theme_stylebox_override("read_only", empty_style)

	command_input.add_theme_color_override("font_color", COLOR_TEXT)
	command_input.add_theme_color_override("caret_color", COLOR_TEXT)
	command_input.add_theme_constant_override("caret_width", 3)

	command_input.caret_blink = true
	command_input.caret_blink_interval = 0.55
	command_input.clear_button_enabled = false

	prompt.add_theme_color_override("font_color", COLOR_PROMPT)

	output.add_theme_color_override("default_color", COLOR_TEXT)
	output.scroll_following = true

	visibility_changed.connect(_focus_command_input)
	_focus_command_input()


# ---------------- INPUT FOCUS ----------------

func _focus_command_input() -> void:
	if is_visible_in_tree():
		command_input.grab_focus.call_deferred()


# ---------------- OUTPUT ----------------

func _log(message: String, color: Color = COLOR_TEXT) -> void:
	if message.begins_with(PROMPT_TEXT):
		output.push_color(COLOR_PROMPT)
		output.add_text(PROMPT_TEXT)
		output.pop()

		output.push_color(COLOR_TEXT)
		output.add_text(message.substr(PROMPT_TEXT.length()) + "\n")
		output.pop()
		return

	output.push_color(color)
	output.add_text(message + "\n")
	output.pop()
