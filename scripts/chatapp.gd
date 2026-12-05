extends Control

signal finished
signal attachment_received(file_name: String)   # trojan.zip: put it on the desktop when this fires
signal player_spoke(text: String)               # the player's spoken lines at the end (subtitles / voice)

@export var contact_name := "KnightOTheDark"
@export var player_tag := "you"
@export var player_name := "buddy"             # replaces [NAME] in the messages // we can change this name later, or let the player set their own name? it was [NAME] in sami's script so yeah
@export var notification_sound: AudioStream
@export var test_start_key := KEY_Z            # TEMPORARY: starts the chat while testing (KEY_NONE turns it off)

@export_group("timing")
@export var char_delay := 0.05                  # contact typing speed
@export var message_gap := 0.9                  # pause before each new line
@export var player_pause := 0.9                 # pause before the reply starts typing itself
@export var player_char_delay := 0.08
@export var spoken_time_per_char := 0.08
@export var glow_every_send := false            # false means only the first send button glows

@export_group("look")                           # change these colours if u want lol
@export var bg_color := Color(0.04, 0.06, 0.08)
@export var text_color := Color(0.8, 0.85, 0.8)
@export var contact_color := Color(0.4, 1.0, 0.5)
@export var player_color := Color(0.4, 0.8, 1.0)
@export var system_color := Color(0.5, 0.5, 0.5)

# step types:
# ["c", "text"]                       contact message (types in by itself)
# ["p", "text"]                       player reply (types into the bar, player presses send)
# ["p", "text", true]                 same, but the message sends slowly (deliver it later)
# ["choice", [[option, [replies]]]]   player picks one option, then the contact answers
# ["system", "text"]                  grey system line
# ["file", "name"]                    attachment received (fires attachment_received)
# ["offline"]                         contact goes offline, avatar turns grey
# ["deliver"]                         the slow message finally finishes sending
# ["pause", seconds]
# ["say", "text"]                     player speaks out loud (fires player_spoke)
# ["notify"]                          notification sound
const STORY := [
	["notify"],
	["system", "incoming message from KnightOTheDark"],
	["c", "Hey, buddy."],
	["c", "Thank God you're online!"],
	["c", "What's up?"],
	["c", "How've you been?"],
	["choice", [
		["Good. How about you?", [
			"Come on, don't give me that automated customer-service crap. I know things haven't been great for you lately.",
		]],
		["Eh. Same as usual.", [
			"Fair enough. I've actually got some good news for you.",
		]],
		["Absolutely! That's a fantastic question. I'm doing wonderfully, and I truly appreciate you taking the time to check in! Let's break it down step by step.", [
			"...",
			"Is this supposed to be a joke?",
			"I really hope you're still you, [NAME].",
			"There's not much choice. I'm putting all my faith in you.",
			"I can't stand the thought of you turning into one of them, too.",
			"Those disgusting things have practically killed human society, and I still don't know what they're after.",
			"I just don't want you to lose yourself.",
			"But I don't have anyone else to turn to.",
			"You're my last shot.",
		]],
	]],
	["c", "Anyway..."],
	["c", "You're the last person I know who still has one of those ancient computers up and running."],
	["c", "Which means I've got a job that only you can do."],
	["file", "trojan.zip"],
	["c", "I need you to destroy them."],
	["p", "What do you mean?"],
	["c", "I know you gave up on all this a long ago. But I haven't."],
	["c", "I need you to get back to what you used to do."],
	["c", "Give it everything you've got. Break into their stronghold and put an end to this whole sick joke, once and for all."],
	["c", "Nobody deserves to live like this."],
	["c", "Look, I know we don't always see eye to eye."],
	["c", "But when it comes to this, you're the person I trust most, [NAME]."],
	["p", "I should be the one saying that."],
	["c", "Besides, it's not like we have many options left."],
	["c", "Find the central server. Plant the Trojan there."],
	["c", "With your skills, you should be able to slip in unnoticed."],
	["p", "Wait, will I ever see you again?", true],
	["c", "The connection's been getting worse every day."],
	["c", "Soon we won't even be able to send messages like this anymore."],
	["c", "If we don't stop them now, they'll take over everything."],
	["c", "Looks like I have to go."],
	["c", "Farewell, my friend."],
	["c", "May fortune be on your side."],
	["offline"],
	["pause", 1.5],
	["deliver"],
	["pause", 2.0],
]

const SPIN := "|/-\\"

signal _send_clicked
signal _option_chosen(index: int)

var _running := false
var _skip := false
var _sends_done := 0
var _pending_text := ""

var _log: RichTextLabel
var _options: VBoxContainer
var _pending: Label
var _field: Label
var _send: Button
var _avatar: ColorRect
var _contact_label: Label
var _audio: AudioStreamPlayer
var _glow_tween: Tween


func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_build_ui()
	_reset_ui()


# ---------- the chat itself ----------

func start() -> void:
	if _running:
		return
	_running = true
	_reset_ui()

	for step in STORY:
		match step[0]:
			"notify":
				if notification_sound:
					_audio.stream = notification_sound
					_audio.play()
				await get_tree().create_timer(1.0).timeout
			"system":
				await _system_line(step[1])
			"c":
				await _contact_says(step[1])
			"p":
				await _player_turn(step[1], step.size() > 2 and step[2])
			"choice":
				var options: Array = step[1]
				var idx: int = await _choose(options)
				await _player_turn(options[idx][0])
				for reply in options[idx][1]:
					await _contact_says(reply)
			"file":
				await _system_line("attachment received: " + step[1])
				attachment_received.emit(step[1])
			"offline":
				_set_online(false)
				await _system_line("%s is now offline." % contact_name)
			"deliver":
				_deliver_pending()
			"pause":
				await get_tree().create_timer(step[1]).timeout
			"say":
				player_spoke.emit(step[1])
				print(player_tag, " says: ", step[1])
				await get_tree().create_timer(maxf(1.2, step[1].length() * spoken_time_per_char)).timeout

	_running = false
	print("done")
	finished.emit()


func _contact_says(text: String) -> void:
	text = text.replace("[NAME]", player_name)
	await get_tree().create_timer(message_gap).timeout
	_log.push_color(contact_color)
	_log.add_text("<%s> : " % contact_name)
	_log.pop()
	await _type_to_log(text)
	_log.newline()


func _type_to_log(text: String) -> void:
	_skip = false
	for i in text.length():
		_log.add_text(text[i])
		if _skip:
			_log.add_text(text.substr(i + 1))
			return
		await get_tree().create_timer(char_delay).timeout


func _system_line(text: String) -> void:
	await get_tree().create_timer(message_gap).timeout
	_log.push_color(system_color)
	_log.add_text("*** %s ***" % text)
	_log.pop()
	_log.newline()


func _log_player_line(text: String) -> void:
	_log.push_color(player_color)
	_log.add_text("<%s> : " % player_tag)
	_log.pop()
	_log.add_text(text)
	_log.newline()


# the reply types itself into the bar, then waits for the player to press send
func _player_turn(text: String, slow := false) -> void:
	await get_tree().create_timer(player_pause).timeout
	_skip = false
	_field.text = ""
	for i in text.length():
		_field.text = text.substr(0, i + 1)
		if _skip:
			_field.text = text
			break
		await get_tree().create_timer(player_char_delay).timeout

	_send.disabled = false
	if glow_every_send or _sends_done == 0:
		_start_glow()
	await _send_clicked
	_stop_glow()
	_send.disabled = true

	_field.text = ""
	_sends_done += 1
	if slow:
		_pending_text = text
		_pending.show()
	else:
		_log_player_line(text)


func _deliver_pending() -> void:
	if _pending.visible:
		_pending.hide()
		_log_player_line(_pending_text)


# several options: the player clicks one, and then it types itself into the bar
func _choose(options: Array) -> int:
	await get_tree().create_timer(message_gap).timeout
	for i in options.size():
		var button := Button.new()
		button.text = "[%d] %s" % [i + 1, options[i][0]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: _option_chosen.emit(i))
		_options.add_child(button)
	var idx: int = await _option_chosen
	for child in _options.get_children():
		child.queue_free()
	return idx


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
	_send.modulate = Color.WHITE


# ---------- input ----------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_skip = true   # a click finishes the line that is currently typing
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_skip = true
		elif (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and not _send.disabled:
			_send_clicked.emit()
		elif test_start_key != KEY_NONE and event.keycode == test_start_key and not _running:
			start()


func _process(_delta: float) -> void:
	if _pending.visible:
		var spin := SPIN[int(Time.get_ticks_msec() / 120.0) % 4]
		_pending.text = "<%s> : %s   %s sending..." % [player_tag, _pending_text, spin]


# ---------- building the ui ----------

func _reset_ui() -> void:
	_log.clear()
	_pending.hide()
	_field.text = ""
	_send.disabled = true
	_stop_glow()
	_sends_done = 0
	_set_online(true)
	for child in _options.get_children():
		child.queue_free()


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

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	# header: avatar + name + online status
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	_avatar = ColorRect.new()
	_avatar.custom_minimum_size = Vector2(20, 20)
	header.add_child(_avatar)
	_contact_label = _make_label("")
	_contact_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_contact_label)

	# the message log
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = false
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_color_override("default_color", text_color)
	box.add_child(_log)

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
	_send.pressed.connect(func() -> void: _send_clicked.emit())
	row.add_child(_send)
