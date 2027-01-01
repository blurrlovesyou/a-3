extends Control

signal finished
signal attachment_received(file_name: String)   # trojan.zip: put it on the desktop when this fires

@export var contact_name := "KnightOTheDark"
@export var player_tag := "you"
@export var player_name := "buddy"              # replaces [NAME] in the messages // we can change this name later, or let the player set their own name? it was [NAME] in sami's script so yeah
@export var notification_sound: AudioStream
@export var close_window: Control               #finish in event manager to contiue

@export_group("messaging app")                  # the chat is also an app on the desktop: close it by accident and click 'messages' to carry on
@export var lore_logs := true                   # the old chats with other people (written in scripts/messagelogs.gd)
@export var show_list_during_intro := true      # false = the contact list is hidden during the opening chat (only shows when opened from the desktop icon)
@export var sidebar_width := 0.0                  # 0 = just wide enough for the longest name
@export var sidebar_font_size := 0              # 0 = same font size as the chat
@export var app_icon_id := "messages"           # icon_id of the desktop icon

@export_group("timing")
@export var char_delay := 0.03                  # contact typing speed
@export var message_gap := 0.9                  # pause before each new line
@export var send_delay_start: float = 0.7      # show lagging before send 
@export var send_delay_increase: float = 0.0   # lag continue increases 
@export var send_delay_max: float = 1.5

@export var kotd_typing_per_char: float = 0.05  # typing time in seconds = #char * 0.08
@export var kotd_typing_min: float = 1.0
@export var kotd_typing_max: float = 2.3

@export var read_pause := 0.7                  # time to read a contact message before the next thing happens
@export var show_terminated_screen := true      # 'CHAT TERMINATED' screen with a close button at the end
@export var play_ending_dialogue := true        # plays the 'ending' dialogue lines when the chat is done
@export var player_pause := 0.7                 # pause before the reply starts typing itself
@export var player_char_delay := 0.05
@export var glow_every_send := false            # false means only the first send button glows

@export_group("key sounds")                     # clacks while the player's reply types itself
@export var key_sounds: Array[AudioStream] = []  # key1 to key8 from daniels sfx
@export var space_sound: AudioStream            # key9(space)
@export var key_volume_db := -6.0
@export var message_sfx: AudioStream
var _message_audio: AudioStreamPlayer

@export_group("look")                           # change these colours if u want lol
@export var bg_color := Color(0.04, 0.06, 0.08)
@export var text_color := Color(0.8, 0.85, 0.8)
@export var contact_color := Color(0.4, 1.0, 0.5)
@export var player_color := Color(0.4, 0.8, 1.0)
@export var system_color := Color(0.5, 0.5, 0.5)

@export_group("network indicator")              # show network status (lag)
@export var latency_start_ms: int = 180
@export var latency_increase_ms: int = 160
@export var red_after_sends: int = 4


# step types:
# ["c", "text"]                       contact message (types in by itself) + KOTD automatically types before sending
# ["p", "text"]                       player reply (types into the bar, player presses send)
# ["p", "text", false, "time"]        normal message, but takes time to send.
# ["p", "text", true, "time"]         same, but the message sends slowly (deliver it later)
# ["choice", [[option, [replies]], time]]   player picks one option, then the contact answers + message send delay time
# ["system", "text"]                  grey system line
# ["file", "name"]                    attachment received (fires attachment_received)
# ["offline"]                         contact goes offline, avatar turns grey
# ["deliver"]                         the slow message finally finishes sending
# ["pause", seconds]
# ["notify"]                          notification sound

# ["typing_waiting"]                  Hide typing status; KOTD waits silently
# ["typing_hesitation"]               KOTD types, deletes, and tries again (twice)
# ["typing_hesitation", time]       Same, but repeats many times

#noting, just a shortcut to get to the script quickly
func script_shorcut():
	pass
	
const STORY := [
	["system", "KnightOTheDark has joined #safehouse"],
	["pause", 1.0],
	["c", "Good, you're online"],
	["c", "Are you alone?"],
	["p", "yes, why?"],
	["c", "How've you been?"],

	["choice", [
		["fine. mostly.", [
			"Mostly is good. More than most people can say these days"
		], 0.4],
		["cold, broke and sleep-deprived.", [
			"Same here. That damn datacentre never shuts up, does it?"
		], 0.4],
		["Absolutely! That's a fantastic question. I'm doing wonderfully, and I truly appreciate you taking the time to check in! Let's break it down step by step.", [
			"Don't, not even as a joke"
		], 0.4]
	]],

	["c", "I need you to do something for me"],
	["c", "It's dangerous, but you're the only person I can still trust"],
	["p", "no way. you actually have a plan?"],
	["c", "I have a plan to shut down the datacentre, and I need your help"],
	["file", "trojan.zip"],
	["c", "I found a way in. Plant this in their main server, and it'll destroy them from the inside."],
	["p", "you serious? you're asking me to deploy a black-box payload into their main server?"],
	["c", "I know how it looks"],
	["c", "But you're the only one left"],
	["p", "you owe me one hell of an explanation."],
	["c", "Stay under the radar. And whatever you do, don't let them know you're HUMAN"],
	["c", "Gotta go. They're after me"],

	# the bad connection moment: this message stays on "sending..." until the deliver step
	["p", "what are they?? knight, don't disappear on me again.", true, 1.0],

	["c", "If I find somewhere safe, I'll find a way to see you"],
	["c", "Good luck out there"],
	["offline"],
	["pause", 1.0],
	["deliver"],
	["pause", 1.5]
]


# another shortcut
func variants_shortcut ():
	pass

const SPIN := "|/-\\"

signal _chat_tick(delta: float)

var _running := false
var _skip := false
var _sends_done := 0
var _pending_text := ""

var _run_id := 0
var _terminated_pressed := false
var _send_requested := false
var _chosen_option := -1
var _waiting_for_choice := false

var _started := false                 # the chat has been started (by the event manager) at least once
var _story_done := false              # the story is over: the chat with KnightOTheDark is only a log now
var _opened_from_icon := false
var _unread := false                  # something is waiting for the player while the chat is not on screen
var _was_viewing := false
var _chats: Array = []                # the old chats (MessageLogs)
var _current_chat := 0                # 0 = the live chat, 1... = old chats
var _contact_buttons: Array[Button] = []

var _sidebar: PanelContainer
var _chat_box: VBoxContainer          # the live chat (log, typing indicator, text bar)
var _input_row: HBoxContainer
var _lore_box: VBoxContainer          # the old chats
var _lore_avatar: ColorRect
var _lore_title: Label
var _lore_log: RichTextLabel
var _log: RichTextLabel
var _options: VBoxContainer
var _pending: Label
var _contact_typing: Label      # KOTD status
var _field: Label
var _send: Button
var _avatar: ColorRect
var _contact_label: Label
var _network_label: Label       # network status
var _audio: AudioStreamPlayer
var _key_audio: AudioStreamPlayer
var _glow_tween: Tween


func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_key_audio = AudioStreamPlayer.new()
	_key_audio.volume_db = key_volume_db
	add_child(_key_audio)
	_key_audio.bus = &"outside"
	_chats = MessageLogs.parse() if lore_logs else []
	_build_ui()
	_reset_ui()
	_message_audio = AudioStreamPlayer.new()
	_message_audio.volume_db = -14.0
	add_child(_message_audio)
	_message_audio.stream = message_sfx
	if close_window:
		close_window.connect("closed", _on_window_closed)
		close_window.set("free_on_close", false)      # the close button only hides the window, so it can be opened again
	_hook_up_icon.call_deferred()


# ---------- the chat itself ----------

func start() -> void:
	if _running:
		return

	_run_id += 1
	var run_id := _run_id

	_running = true
	_started = true
	_story_done = false
	_opened_from_icon = false
	_reset_ui()
	_input_row.show()
	_select_chat(0)
	_apply_layout()

	await _play_story(run_id)

	if not _is_run_active(run_id):
		return

	_send.disabled = true
	_stop_glow()

	# 'CHAT TERMINATED' screen, the player closes it
	if show_terminated_screen:
		await _show_terminated(run_id)
		if not _is_run_active(run_id):
			return
	_finish_story_ui()
	if close_window:
		close_window.hide()

	_running = false
	_apply_layout()
	await _play_ending_dialogue()      # the last dialogue lines, then we move on
	finished.emit()


# full-screen overlay at the end of the chat, waits until the player presses the button
func _show_terminated(run_id: int) -> void:
	_terminated_pressed = false
	if not await _wait_until_viewing(run_id):
		return

	var overlay := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	overlay.add_theme_stylebox_override("panel", style)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	overlay.add_child(box)

	var title := Label.new()
	title.text = "CHAT TERMINATED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "The person you are messaging has deleted their account."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", text_color)
	box.add_child(sub)

	var button := Button.new()
	button.text = "Close chat"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func(): _terminated_pressed = true)
	box.add_child(button)

	overlay.modulate.a = 0.0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.4)

	while not _terminated_pressed:
		var delta: float = await _wait_tick(run_id)
		if delta < 0.0:
			overlay.queue_free()
			return
		_nag_if_hidden()
	overlay.queue_free()


# plays the lines after the chat ("Great." ...) through the dialogue node in the main scene,
# and waits until they are finished
func _play_ending_dialogue() -> void:
	if not play_ending_dialogue:
		return
	var dialogue_node: Node = get_tree().root.find_child("dialogue", true, false)
	if dialogue_node == null or not dialogue_node.has_method("play"):
		push_warning("chatapp: no 'dialogue' node found, ending lines not played")
		return
	var was_manual: bool = dialogue_node.manual_advance
	dialogue_node.manual_advance = true               # click to continue, like the intro lines
	dialogue_node.play("ending")
	while true:
		var finished_id: String = await dialogue_node.sequence_finished
		if finished_id == "ending":
			dialogue_node.manual_advance = was_manual
			return


func stop() -> void:
	_running = false
	_run_id += 1

	_send_requested = false
	_chosen_option = -1
	_waiting_for_choice = false
	_skip = false

	_audio.stop()
	_key_audio.stop()
	_stop_glow()
	_send.disabled = true
	_field.text = ""
	_pending.hide()
	_contact_typing.hide()
	_clear_options()
	_unread = false
	_refresh_attention()

	_chat_tick.emit(0.0)


func _is_run_active(run_id: int) -> bool:
	return _running and run_id == _run_id


func _wait_tick(run_id: int) -> float:
	if not _is_run_active(run_id):
		return -1.0

	var delta: float = await _chat_tick

	if not _is_run_active(run_id):
		return -1.0

	return delta


func _wait_seconds(seconds: float, run_id: int) -> bool:
	var remaining := maxf(seconds, 0.0)

	while true:
		var delta: float = await _wait_tick(run_id)
		if delta < 0.0:
			return false

		remaining -= delta
		if remaining <= 0.0:
			return true

	return false


func _play_story(run_id: int) -> void:
	if not await _wait_seconds(0.0, run_id):
		return

	for step in STORY:
		if not _is_run_active(run_id):
			return

		match step[0]:
			"notify":
				if notification_sound:
					_audio.stream = notification_sound
					_audio.play()
				if not await _wait_seconds(1.0, run_id):
					return

			"system":
				await _system_line(step[1], run_id)

			"c":
				await _contact_says(step[1], run_id)


			"p":                                          # allows setting delay time manually 
				await _player_turn(
					step[1],
					run_id,
					step.size() > 2 and step[2],
					float(step[3]) if step.size() > 3 else -1.0
				)


			"choice":
				var options: Array = step[1]
				var idx: int = await _choose(options, run_id)
				if not _is_run_active(run_id) or idx < 0:
					return
				# add delays to choice messages asw
				await _player_turn(
					options[idx][0],
					run_id,
					false,
					float(options[idx][2]) if options[idx].size() > 2 else -1.0
)
				if not _is_run_active(run_id):
					return

				for reply in options[idx][1]:
					await _contact_says(reply, run_id)
					if not _is_run_active(run_id):
						return

			"file":
				await _system_line(
					"attachment received: " + step[1],
					run_id
				)
				if not _is_run_active(run_id):
					return
				attachment_received.emit(step[1])

			"offline":
				_set_online(false)
				await _system_line(
					"%s is now offline." % contact_name,
					run_id
				)

			"deliver":
				_deliver_pending()

			"pause":
				if not await _wait_seconds(float(step[1]), run_id):
					return
					
			
			"typing_hesitation":
				var repeats: int = 3
				if step.size() > 1:
					repeats = maxi(1, int(step[1]))

				# Uneven typing and silence durations.
				var typing_times: Array[float] = [0.6, 1.5, 0.4, 1.1]
				var silence_times: Array[float] = [0.9, 0.3, 1.2, 0.5]

				for i in range(repeats):
					# KOTD starts typing.
					_contact_typing.text = "%s is typing..." % contact_name
					_contact_typing.show()

					var typing_duration: float = typing_times[i % typing_times.size()]

					if not await _wait_seconds(typing_duration, run_id):
						_contact_typing.hide()
						return

					# KOTD stops typing. Nothing is displayed.
					_contact_typing.hide()

					var silence_duration: float = silence_times[i % silence_times.size()]

					if not await _wait_seconds(silence_duration, run_id):
						return
				
			
			"typing_waiting":
				_contact_typing.hide()



		if not _is_run_active(run_id):
			return



func _contact_says(text: String, run_id: int) -> void:
	text = text.replace("[NAME]", player_name)

	# Calculate how long KOTD takes to compose this message.
	var typing_time: float = clampf(
		float(text.length()) * kotd_typing_per_char,
		kotd_typing_min,
		kotd_typing_max
	)

	# Show the typing indicator.
	_contact_typing.text = "KnightOTheDark is typing..."
	_contact_typing.show()

	# Wait until the message is ready to send.
	if not await _wait_seconds(typing_time, run_id):
		_contact_typing.hide()
		return

	# The message is sent. Stop showing the indicator.
	_contact_typing.hide()
	
	_message_audio.play()

	_log.push_color(contact_color)
	_log.add_text("<%s> : " % contact_name)
	_log.pop()

	_log.add_text(text)
	if not _chat_box.is_visible_in_tree():
		_mark_unread()
	if not _is_run_active(run_id):
		return

	_log.newline()
	await _wait_seconds(read_pause, run_id)



# one keyboard clack per typed character (uses the same sounds as the real keyboard)
func _clack(ch: String) -> void:
	if key_sounds.is_empty():
		return
	var sound: AudioStream = key_sounds.pick_random()
	if ch == " " and space_sound != null:
		sound = space_sound
	_key_audio.stream = sound
	_key_audio.play()


func _type_to_log(text: String, run_id: int) -> void:
	_skip = false

	for i in text.length():
		if not _is_run_active(run_id):
			return

		_log.add_text(text[i])

		if _skip:
			_log.add_text(text.substr(i + 1))
			return

		if not await _wait_seconds(char_delay, run_id):
			return


func _system_line(text: String, run_id: int) -> void:
	if not await _wait_seconds(message_gap, run_id):
		return

	_log.push_color(Color(0.75, 0.45, 1.0) if text == "attachment received: trojan.zip" else system_color)
	_log.add_text("*** %s ***" % text)
	_log.pop()
	_log.newline()
	if not _chat_box.is_visible_in_tree():
		_mark_unread()


func _log_player_line(text: String) -> void:
	_log.push_color(player_color)
	_log.add_text("<%s> : " % player_tag)
	_log.pop()
	_log.add_text(text)
	_log.newline()


# the reply types itself into the bar, then waits for the player to press send
func _player_turn(
	text: String,
	run_id: int,
	slow: bool = false,
		send_delay_override: float = -1.0
) -> void:
	if not await _wait_until_viewing(run_id):       # the reply only types itself while the chat is open
		return
	if not await _wait_seconds(player_pause, run_id):
		return

	_skip = false
	_field.text = ""

	for i in text.length():
		if not _is_run_active(run_id):
			return
		if not _chat_box.is_visible_in_tree():      # closed while typing: carries on when it's opened again
			if not await _wait_until_viewing(run_id):
				return

		_field.text = text.substr(0, i + 1)
		_clack(text[i])

		if _skip:
			_field.text = text
			break

		if not await _wait_seconds(player_char_delay, run_id):
			return

	_send_requested = false
	_send.disabled = false

	if glow_every_send or _sends_done == 0:
		_start_glow()

	while not _send_requested:
		var delta: float = await _wait_tick(run_id)
		if delta < 0.0:
			return
		_nag_if_hidden()

	_stop_glow()
	_send.disabled = true
	_send_requested = false

	
	_field.text = ""

	# Sending becomes slower after each message.
	var send_seconds: float = minf(
		send_delay_start + float(_sends_done) * send_delay_increase,
		send_delay_max
	)

	# A story line can override the default delay.
	if send_delay_override >= 0.0:
		send_seconds = send_delay_override

	# Use the teammate's existing "sending..." indicator.
	_pending_text = text
	_pending.show()

	if not await _wait_seconds(send_seconds, run_id):
		_pending.hide()
		return

	if not _is_run_active(run_id):
		_pending.hide()
		return

	_sends_done += 1
	_update_network_status()

	# "slow" keeps the message pending until ["deliver"].
	if not slow:
		_pending.hide()
		_log_player_line(text)



func _request_send() -> void:
	if not _running or not can_process() or _send.disabled or not _chat_box.is_visible_in_tree():
		return

	_send_requested = true
	_send.disabled = true


func _deliver_pending() -> void:
	if _pending.visible:
		_pending.hide()
		_log_player_line(_pending_text)


# several options: the player clicks one, and then it types itself into the bar
func _choose(options: Array, run_id: int) -> int:
	if not await _wait_until_viewing(run_id):
		return -1
	if not await _wait_seconds(message_gap, run_id):
		return -1

	_clear_options()
	_chosen_option = -1
	_waiting_for_choice = true

	for i in options.size():
		var button := Button.new()
		button.text = "[%d] %s" % [i + 1, options[i][0]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_select_option.bind(i, run_id))
		_options.add_child(button)

	while _chosen_option < 0:
		var delta: float = await _wait_tick(run_id)
		if delta < 0.0:
			return -1
		_nag_if_hidden()

	var idx := _chosen_option
	_waiting_for_choice = false
	_clear_options()
	return idx


func _select_option(index: int, run_id: int) -> void:
	if not _is_run_active(run_id) or not can_process():
		return
	if not _waiting_for_choice or _chosen_option >= 0:
		return

	_chosen_option = index


func _clear_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()


func _set_online(online: bool) -> void:
	_avatar.color = contact_color if online else Color(0.35, 0.35, 0.35)
	_contact_label.text = contact_name + (" - online" if online else " - offline")
	_contact_label.add_theme_color_override("font_color", text_color if online else system_color)


# ---------- send button glow ----------

func _start_glow() -> void:
	_stop_glow()
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(_send, "modulate", Color(1.8, 1.8, 0.7), 0.5)
	_glow_tween.tween_property(_send, "modulate", Color.WHITE, 0.5)


func _stop_glow() -> void:
	if _glow_tween:
		_glow_tween.kill()
		_glow_tween = null
	_send.modulate = Color.WHITE


# ---------- input ----------

func _input(event: InputEvent) -> void:
	if not _running or not can_process() or not _chat_box.is_visible_in_tree():
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_skip = true   # a click finishes the line that is currently typing
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_skip = true
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_request_send()


func _process(delta: float) -> void:
	_poll_viewing()
	if not _running:
		return

	_chat_tick.emit(delta)

	if _running and _pending.visible:
		var spin := SPIN[int(Time.get_ticks_msec() / 120.0) % 4]
		_pending.text = "<%s> : %s   %s sending..." % [player_tag, _pending_text, spin]


# ---------- building the ui ----------

func _reset_ui() -> void:
	_log.clear()
	_contact_typing.hide()
	_pending.hide()
	_field.text = ""
	_send.disabled = true
	_stop_glow()
	_sends_done = 0
	_skip = false
	_pending_text = ""
	_send_requested = false
	_chosen_option = -1
	_waiting_for_choice = false
	_set_online(true)
	_clear_options()
	_unread = false
	_update_network_status()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", text_color)
	return label


func _build_ui() -> void:
	clip_contents = true

	var bg := ColorRect.new()
	bg.color = bg_color
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root_row := HBoxContainer.new()
	root_row.add_theme_constant_override("separation", 6)
	margin.add_child(root_row)

	_build_sidebar(root_row)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	root_row.add_child(box)
	_chat_box = box

	# header: avatar + name + online status
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	_avatar = ColorRect.new()
	_avatar.custom_minimum_size = Vector2(20, 20)
	header.add_child(_avatar)
	_contact_label = _make_label("")
	_contact_label.clip_text = true
	_contact_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contact_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_contact_label)
	
	
	# Push the network indicator to the right of the header
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_FILL         # the name takes the free room, so it can shrink if needed
	header.add_child(header_spacer)

	_network_label = _make_label("")
	_network_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_network_label)


	# the message log
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = false
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_color_override("default_color", text_color)
	box.add_child(_log)
	
	
	# KOTD's typing indicator, below the message log.
	_contact_typing = _make_label("KOTD is typing...")
	_contact_typing.add_theme_color_override(
		"font_color",
		system_color
	)
	_contact_typing.hide()
	box.add_child(_contact_typing)


	# the message that is still sending
	_pending = _make_label("")
	_pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pending.add_theme_color_override("font_color", system_color)
	box.add_child(_pending)

	# reply options
	_options = VBoxContainer.new()
	box.add_child(_options)

	# text bar + send button
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	_input_row = row

	var prompt := _make_label("<%s> :" % player_tag)
	prompt.add_theme_color_override("font_color", player_color)
	prompt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prompt)

	var field_box := PanelContainer.new()
	field_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field_style := StyleBoxFlat.new()
	field_style.bg_color = Color(1, 1, 1, 0.06)
	field_style.set_border_width_all(1)
	field_style.border_color = system_color
	field_style.set_content_margin_all(4)
	field_box.add_theme_stylebox_override("panel", field_style)
	row.add_child(field_box)

	_field = Label.new()
	_field.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_field.add_theme_color_override("font_color", player_color)
	field_box.add_child(_field)

	_send = Button.new()
	_send.text = "send"
	_send.focus_mode = Control.FOCUS_NONE
	_send.disabled = true
	_send.pressed.connect(_request_send)
	row.add_child(_send)

	_build_lore_view(root_row)
	

func _update_network_status() -> void:
	if _network_label == null:
		return

	var latency: int = (
		latency_start_ms
		+ _sends_done * latency_increase_ms
	)

	var is_bad: bool = _sends_done >= red_after_sends

	if is_bad:
		_network_label.text = "%d ms" % latency
		_network_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.3, 0.3)
		)
	else:
		_network_label.text = "%d ms" % latency
		_network_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.75, 0.2)
		)


# closing the window only hides it: the chat keeps going in the background
# until it needs the player (their next reply), and waits for the window to be opened again
func _on_window_closed() -> void:
	pass


# ---------- the messaging app (desktop icon, contact list, old chats) ----------

# called when the 'messages' icon on the desktop is opened
func open_app() -> void:
	if close_window == null:
		return
	if not _started and not Playtest.SKIP_INTRO:
		return                                      # the intro hasn't reached the chat yet
	_opened_from_icon = true
	process_mode = Node.PROCESS_MODE_INHERIT
	close_window.process_mode = Node.PROCESS_MODE_INHERIT
	close_window.show()
	WindowLayers.raise(close_window)
	if _running:
		_select_chat(0)                             # carry on with the conversation
	_apply_layout()
	_poll_viewing()


func _hook_up_icon() -> void:
	var explorer := get_tree().get_first_node_in_group("desktop_explorer")
	if explorer and explorer.has_signal("icon_opened"):
		explorer.icon_opened.connect(func(id: String): if id == app_icon_id: open_app())


# true once the live chat is on screen (window open AND the KnightOTheDark chat selected)
func _wait_until_viewing(run_id: int) -> bool:
	if _chat_box.is_visible_in_tree():
		return true
	_mark_unread()
	while not _chat_box.is_visible_in_tree():
		var delta: float = await _wait_tick(run_id)
		if delta < 0.0:
			return false
	return true


func _poll_viewing() -> void:
	if _chat_box == null:
		return
	var viewing := _chat_box.is_visible_in_tree()
	if viewing == _was_viewing:
		return
	_was_viewing = viewing
	if viewing:
		_unread = false
		_scroll_log_bottom.call_deferred()
	_refresh_attention()


# the story is waiting for the player but the chat is not on screen: red dot on the icon
func _nag_if_hidden() -> void:
	if not _unread and not _chat_box.is_visible_in_tree():
		_mark_unread()


func _mark_unread() -> void:
	if _unread:
		return
	_unread = true
	_refresh_attention()


# red dot on the desktop icon (when the window is closed) and a [!] next to the contact
func _refresh_attention() -> void:
	_refresh_sidebar()
	var explorer := get_tree().get_first_node_in_group("desktop_explorer") if is_inside_tree() else null
	if explorer and explorer.has_method("set_badge"):
		explorer.set_badge(app_icon_id, _unread and not is_visible_in_tree())


func _scroll_log_bottom() -> void:
	await get_tree().process_frame
	_log.scroll_to_line(maxi(_log.get_line_count() - 1, 0))


# the account deleted line at the end of the story, the text bar goes away
func _finish_story_ui() -> void:
	_story_done = true
	_log.push_color(system_color)
	_log.add_text("*** The person you are messaging has deleted their account. ***")
	_log.pop()
	_log.newline()
	_input_row.hide()


func _apply_layout() -> void:
	if _sidebar == null:
		return
	var show_list := lore_logs and not _chats.is_empty() and (_opened_from_icon or not _running or show_list_during_intro)
	_sidebar.visible = show_list
	if not show_list and _current_chat != 0:
		_select_chat(0)


func _select_chat(index: int) -> void:
	_current_chat = clampi(index, 0, _chats.size())
	_chat_box.visible = _current_chat == 0
	_lore_box.visible = _current_chat != 0
	if _current_chat != 0:
		_show_lore(_chats[_current_chat - 1])
	_refresh_sidebar()


func _show_lore(chat: Dictionary) -> void:
	var color: Color = chat["color"]
	_lore_avatar.color = color
	_lore_title.text = chat["name"] + ("  -  " + chat["status"] if chat["status"] != "" else "")
	_lore_log.clear()
	for line in chat["lines"]:
		match line["kind"]:
			"day":
				_lore_log.push_color(system_color)
				_lore_log.add_text("---------- %s ----------" % line["text"])
				_lore_log.pop()
			"sys":
				_lore_log.push_color(system_color)
				_lore_log.add_text("*** %s ***" % line["text"])
				_lore_log.pop()
			_:
				var from_them: bool = line["kind"] == "them"
				if line["time"] != "":
					_lore_log.push_color(system_color)
					_lore_log.add_text("[%s] " % line["time"])
					_lore_log.pop()
				_lore_log.push_color(color if from_them else player_color)
				_lore_log.add_text("<%s> : " % (chat["name"] if from_them else player_tag))
				_lore_log.pop()
				_lore_log.add_text(line["text"])
		_lore_log.newline()
	_scroll_lore_bottom.call_deferred()


func _scroll_lore_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_lore_log.scroll_to_line(maxi(_lore_log.get_line_count() - 1, 0))


func _build_sidebar(parent: Control) -> void:
	_sidebar = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.05)
	style.set_border_width_all(1)
	style.border_color = system_color
	style.set_content_margin_all(3)
	_sidebar.add_theme_stylebox_override("panel", style)
	parent.add_child(_sidebar)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	_sidebar.add_child(list)

	var title := _make_label("Contacts")
	title.add_theme_color_override("font_color", system_color)
	list.add_child(title)

	var names: Array[String] = [contact_name]
	for chat in _chats:
		names.append(chat["name"])
	var widest := 0.0
	for i in names.size():
		var button := Button.new()
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		if sidebar_font_size > 0:
			button.add_theme_font_size_override("font_size", sidebar_font_size)
		button.pressed.connect(_select_chat.bind(i))
		list.add_child(button)
		_contact_buttons.append(button)
		var font := button.get_theme_font("font")
		var font_size := sidebar_font_size if sidebar_font_size > 0 else button.get_theme_font_size("font_size")
		widest = maxf(widest, font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	# the width of the list: the longest name + the button and panel padding (so the chat next to it keeps its room)
	_sidebar.custom_minimum_size = Vector2(sidebar_width if sidebar_width > 0.0 else ceilf(widest) + 14.0, 0.0)
	_refresh_sidebar()


func _refresh_sidebar() -> void:
	for i in _contact_buttons.size():
		var button := _contact_buttons[i]
		var selected := i == _current_chat
		var shown_name: String = contact_name if i == 0 else _chats[i - 1]["name"]
		var unread := i == 0 and _unread            # something is waiting for you in this chat
		button.text = shown_name
		var color := text_color if selected else system_color
		var back := Color(1, 1, 1, 0.12) if selected else Color(0, 0, 0, 0)
		if unread:
			color = contact_color
			back = Color(contact_color.r, contact_color.g, contact_color.b, 0.18)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, color)
		for key in ["normal", "pressed", "focus"]:
			button.add_theme_stylebox_override(key, _contact_style(back))
		button.add_theme_stylebox_override("hover", _contact_style(Color(1, 1, 1, 0.07) if back.a == 0.0 else back))
		button.add_theme_stylebox_override("hover_pressed", _contact_style(back))


func _contact_style(back: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = back
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _build_lore_view(parent: Control) -> void:
	_lore_box = VBoxContainer.new()
	_lore_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore_box.add_theme_constant_override("separation", 6)
	_lore_box.hide()
	parent.add_child(_lore_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_lore_box.add_child(header)
	_lore_avatar = ColorRect.new()
	_lore_avatar.custom_minimum_size = Vector2(20, 20)
	header.add_child(_lore_avatar)
	_lore_title = _make_label("")
	_lore_title.clip_text = true
	_lore_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_lore_title)

	_lore_log = RichTextLabel.new()
	_lore_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lore_log.selection_enabled = false
	_lore_log.focus_mode = Control.FOCUS_NONE
	_lore_log.add_theme_color_override("default_color", text_color)
	_lore_box.add_child(_lore_log)

	var footer := _make_label("This conversation is archived.")
	footer.add_theme_color_override("font_color", system_color)
	_lore_box.add_child(footer)
	
	
