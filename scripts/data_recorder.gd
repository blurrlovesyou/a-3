extends CanvasLayer

signal recorded(kind: StringName, total_for_kind: int)

@export var preview_stack := false

const COOLDOWN_TIME := 0.5
const MAX_LINES := 3
const LINE_SPACING := 25.0
const LINE_LIFETIME := 3.0
const OPACITY := [1.0, 0.6, 0.3]
const NOTICE_COLOR := Color("#FF3838")

var active := false
var counts: Dictionary = {}
var history: Array[Dictionary] = []

var manager: Node
var chat: Node
var clippy: Node
var dino: Node

var terminal_input: LineEdit
var terminal_output: RichTextLabel

var score := 0
var sends := 0
var running := false
var clippy_caught := false

var pending := 0
var start_time := 0

var lines: Array[Label] = []
var timestamps: Array[float] = []

@onready var cooldown: Timer = $Timer


func _ready() -> void:
	layer = 25
	add_to_group("a3_data_recorder")

	_setup_notices()
	_setup_timer()

	_setup_connections.call_deferred()
	_setup_terminal.call_deferred()


func _setup_notices() -> void:
	lines = [
		$Notice as Label,
		$Notice2 as Label,
		$Notice3 as Label
	]

	for i in range(MAX_LINES):
		var row := lines[i]

		row.text = "[data recorded]"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE

		row.set_anchors_and_offsets_preset(
			Control.PRESET_BOTTOM_RIGHT
		)

		row.offset_left = -350
		row.offset_right = -18

		row.offset_top = -70 - LINE_SPACING * i
		row.offset_bottom = row.offset_top + 24

		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

		row.add_theme_font_override(
			"font", load("res://texture/ui bullshit/fonts/PixeloidSans.otf")
		)

		row.add_theme_font_size_override(
			"font_size", 17
		)

		row.add_theme_color_override(
			"font_color", NOTICE_COLOR
		)

		row.add_theme_color_override(
			"font_outline_color", Color.BLACK
		)

		row.add_theme_constant_override(
			"outline_size", 3
		)

		row.modulate.a = OPACITY[i]
		row.hide()


func _setup_timer() -> void:
	cooldown.stop()
	cooldown.one_shot = true
	cooldown.wait_time = COOLDOWN_TIME
	cooldown.timeout.connect(_flush)


func _setup_connections() -> void:
	manager = get_node_or_null(
		"../Desktop/EVENTMANAGER"
	)

	if not manager:
		push_warning("DataRecorder: EVENTMANAGER not found.")
		return

	var games := manager.get_node_or_null("games")

	if not games:
		return

	var inner := "/SubViewportContainer/SubViewport/main"

	clippy = games.get_node_or_null("clippygame")

	dino = games.get_node_or_null(
		"dinogame" + inner
	)

	chat = games.get_node_or_null(
		"chatapp/Frame/Margin/Content/chatapp"
	)

	_listen(
		games.get_node_or_null("captcha" + inner),
		&"failed",
		record.bind(&"captcha_failed")
	)

	_listen(
		games.get_node_or_null(
			"wiregameholder/Frame/Margin/Content/wiregame"
		),
		&"game_over",
		record.bind(&"wire_failed")
	)

	_listen(
		clippy,
		&"failed",
		_on_clippy_failed
	)

	_listen(
		manager,
		&"challenge_ended",
		_challenge_ended
	)


func _listen(
	node: Node,
	event: StringName,
	callback: Callable
) -> void:

	if node and node.has_signal(event):
		if not node.is_connected(event, callback):
			node.connect(event, callback)
	else:
		push_warning(
			"DataRecorder: missing source for " + str(event)
		)


func _setup_terminal() -> void:
	var terminal := get_node_or_null(
		"../Desktop/EVENTMANAGER/games/TerminalWindow/Frame/Margin/Content/TerminalUI"
	)

	if not terminal:
		terminal = get_node_or_null(
			"../Desktop/TerminalWindow/Frame/Margin/Content/TerminalUI"
		)

	if not terminal:
		push_warning("DataRecorder: TerminalUI not found.")
		return

	terminal_input = terminal.get_node_or_null(
		"Padding/VBox/InputRow/CommandInput"
	) as LineEdit

	terminal_output = terminal.get_node_or_null(
		"Padding/VBox/Output"
	) as RichTextLabel

	if not terminal_input or not terminal_output:
		return

	terminal_input.text_submitted.connect(
		_on_terminal_submitted,
		CONNECT_DEFERRED
	)


func _on_terminal_submitted(raw: String) -> void:
	if not active:
		return

	var command := raw.strip_edges()

	if command.is_empty():
		return

	if not is_instance_valid(terminal_output):
		return

	var output_text := terminal_output.get_parsed_text()

	var output_lines := output_text.strip_edges().split("\n")

	if output_lines.is_empty():
		return

	var response := output_lines[-1].strip_edges().to_lower()

	if response.ends_with("> " + command.to_lower()):
		return

	var error_keywords := [
		"unknown command",
		"invalid command",
		"invalid ip",
		"invalid address",
		"invalid syntax",
		"not recognized",
		"command not found",
		"incorrect ip",
		"incorrect address",
		"connection failed",
		"connection refused",
		"no server connection",
		"access denied",
		"server not found",
		"ip not acquired",
		"usage:",
		"error:"
	]

	for keyword in error_keywords:
		if response.contains(keyword):
			record(&"terminal_error")
			return


func _process(_delta: float) -> void:
	_update_notices()

	if not active:
		if not is_instance_valid(manager):
			return

		if not manager.get("_at_computer"):
			return

		activate()

	if is_instance_valid(chat):
		var now := int(chat.get("_sends_done"))

		if now > sends:
			for i in range(now - sends):
				record(&"chat_sent")

		sends = now

	if is_instance_valid(clippy):
		_check_reply(
			int(clippy.get("_suspicion")),
			int(clippy.get("max_suspicion"))
		)

	if is_instance_valid(dino):
		_check_dino(
			bool(dino.get("game_running")),
			bool(dino.get("game_won")),
			bool(dino.get("_active"))
		)


func activate() -> void:
	if active:
		return

	active = true
	start_time = Time.get_ticks_msec()

	if is_instance_valid(chat):
		sends = int(chat.get("_sends_done"))

	if is_instance_valid(clippy):
		score = int(clippy.get("_suspicion"))

	record(&"first_seated")

	if preview_stack and OS.is_debug_build():
		pending += 2


func _check_reply(value: int, limit: int) -> void:
	if value > score:
		if limit > 0 and value >= limit:
			if not clippy_caught:
				record(&"clippy_failed")
				clippy_caught = true
		else:
			record(&"human_reply")

	if value < limit:
		clippy_caught = false

	score = value


func _on_clippy_failed() -> void:
	if clippy_caught:
		return

	clippy_caught = true

	if is_instance_valid(clippy):
		score = int(clippy.get("_suspicion"))

	record(&"clippy_failed")


func _check_dino(
	now: bool,
	won: bool,
	playing: bool
) -> void:

	if running and not now and playing and not won:
		record(&"dino_failed")

	running = now and playing


func _challenge_ended(
	challenge: CanvasItem,
	success: bool
) -> void:

	var challenge_name := str(challenge.name).to_lower()

	if challenge_name.contains("webcam"):
		if success:
			record(&"webcam_completed")
		else:
			record(&"webcam_failed")

	elif not success:
		record(
			StringName(
				"challenge_" + challenge_name + "_failed"
			)
		)


func record(kind: StringName) -> void:
	if not active:
		return

	# Store every event, independently of UI cooldown.
	counts[kind] = int(counts.get(kind, 0)) + 1

	history.append({
		"event": str(kind),
		"time": float(
			Time.get_ticks_msec() - start_time
		) / 1000.0
	})

	recorded.emit(kind, counts[kind])

	# Limit visual notifications only.
	pending = mini(MAX_LINES, pending + 1)

	if cooldown.is_stopped():
		_flush()


func _flush() -> void:
	if pending <= 0:
		return

	pending -= 1

	var now := Time.get_ticks_msec() / 1000.0

	timestamps.push_front(now)

	if timestamps.size() > MAX_LINES:
		timestamps.pop_back()

	_update_notices()

	cooldown.start()


func _update_notices() -> void:
	var now := Time.get_ticks_msec() / 1000.0

	# Remove expired records instantly.
	for i in range(timestamps.size() - 1, -1, -1):
		if now - timestamps[i] >= LINE_LIFETIME:
			timestamps.remove_at(i)

	# No tweening or fading.
	for i in range(MAX_LINES):
		var row := lines[i]

		if i < timestamps.size():
			row.modulate.a = OPACITY[i]
			row.show()
		else:
			row.hide()


func snapshot() -> Dictionary:
	return counts.duplicate(true)


func get_history() -> Array[Dictionary]:
	return history.duplicate(true)


func get_total_records() -> int:
	return history.size()
