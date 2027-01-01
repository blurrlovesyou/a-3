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


func _ready() -> void:
	prompt.text = PROMPT_TEXT

	_setup_terminal_style()

	command_input.text_submitted.connect(_on_command)

	if wire_game:
		wire_game.connect("finished", _on_wire_finished)

	_log("PowerShell 1.03")
	_log("Copyright (C) Nexus Corporation. All rights reserved.")
	_log("")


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

		"status":
			if wire_completed:
				_log("WIRE LINK: CONNECTED", COLOR_SUCCESS)
			else:
				_log("WIRE LINK: DISCONNECTED")

		"connect":
			if parts.size() != 2:
				_log("Usage: connect <IP>")
				return

			if parts[1] != portal.server_ip:
				_log("ERROR: Invalid IP address.", COLOR_ERROR)
				return

			_connect_server()

		"/kill":
			if wire_completed:
				_log("Deployment ready.", COLOR_SUCCESS)
				_log("Ending not connected yet.")
				kill_requested.emit()
			else:
				_log("ERROR: No server connection.", COLOR_ERROR)

		_:
			_log("Command not recognized.", COLOR_ERROR)
			_log("Type 'help' for available commands.")


# ---------------- HELP ----------------

func _show_help() -> void:
	_log("Available commands:")

	_help_line("help", "Show available commands")
	_help_line("status", "Check connection status")
	_help_line("connect <IP>", "Connect to server")
	_help_line("/kill", "Deploy payload")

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

	if event_manager == null or wire_game == null:
		_log("ERROR: Wire interface not configured.", COLOR_ERROR)
		return

	_log("Connecting to " + portal.server_ip + "...")

	terminal_window.hide()
	event_manager.call("launch", wire_game)


# ---------------- WIRE COMPLETED ----------------

func _on_wire_finished() -> void:
	wire_completed = true

	_log("CONNECTION ESTABLISHED.", COLOR_SUCCESS)
	_log("Type /kill to deploy the Trojan.")
	_log("")

	event_manager.call("close_game", wire_game)

	terminal_window.show()
	WindowLayers.raise(terminal_window)

	_focus_command_input()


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
