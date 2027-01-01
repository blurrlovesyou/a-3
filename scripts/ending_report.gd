
extends CanvasLayer

@export var standalone_preview := true

const WHITE := "#FFFFFF"
const YELLOW := "#EFD35B"
const RED := "#FF3636"
const GREEN := "#00FF41"

const NORMAL_SPEED := 0.008
const FAST_SPEED := 0.035
const RESULT_SPEED := 0.045

@onready var background: ColorRect = $Background
@onready var margin: MarginContainer = $Margin
@onready var report: RichTextLabel = $Margin/Report
@onready var type_timer: Timer = $TypeTimer
@onready var return_hint: Label = $ReturnHint

var playing := false
var completed := false

# cyber typing sounds, made in code (short synth blips) plus a faint low hum under the whole report
const BLIP_RATE := 22050
var _blips: Array[AudioStreamWAV] = []
var _players: Array[AudioStreamPlayer] = []
var _hum: AudioStreamPlayer
var _blip_count := 0

var event_history: Array = []
var event_counts: Dictionary = {}


func _ready() -> void:
	add_to_group("ending_report")
	_build_sounds()
	return_hint.hide()
	margin.offset_bottom = -60.0

	layer = 130          # above daniel's black screen (layer 120)

	report.bbcode_enabled = true
	report.scroll_active = true
	report.scroll_following = true
	report.fit_content = false

	report.add_theme_font_size_override(
		"normal_font_size", 20
	)

	report.clear()

	background.color = Color.BLACK
	background.hide()
	margin.hide()

	type_timer.one_shot = true

	if standalone_preview and get_tree().current_scene == self:
		start_report.call_deferred(true)


func start_report(preview: bool = false) -> void:
	if playing or completed:
		return

	playing = true
	_hum.play()

	if preview:
		_load_preview_data()
	else:
		_load_session_data()

	background.show()
	background.modulate.a = 0.0

	var fade := create_tween()

	fade.tween_property(
		background,
		"modulate:a",
		1.0,
		2.5
	)

	await fade.finished

	margin.show()

	await _wait(0.5)

	await _play_report()

	await _wait(2.0)

	playing = false
	completed = true

	return_hint.show()
	var hum_fade := create_tween()
	hum_fade.tween_property(_hum, "volume_db", -60.0, 3.0)


func _load_session_data() -> void:
	var recorder := get_tree().get_first_node_in_group(
		"a3_data_recorder"
	)

	if recorder == null:
		push_warning("EndingReport: DataRecorder not found.")
		return

	if recorder.has_method("get_history"):
		event_history = recorder.call("get_history")

	if recorder.has_method("snapshot"):
		event_counts = recorder.call("snapshot")


func _play_report() -> void:

	await _type_line(
		"process terminated: remote_host_unreachable"
	)

	await _type_line("recovering session buffer...")

	await _wait(0.5)

	await _type_line("local buffer recovered.")
	await _blank()
	
	await _type_line(
		"HUMAN BEHAVIOUR ANALYSIS",
		WHITE,
		0.035,
		42
	)
	await _type_line("research_personnel:")

	await _type_line("Daniel Voronkov", YELLOW)
	await _type_line(
		"Environmental Simulation Engineer"
	)
	await _type_line(
		"(3D Artist, Programmer & Sound Designer)"
	)

	await _blank()

	await _type_line("Bea Corcutt", YELLOW)
	await _type_line(
		"Visual Stimulus & Interface Engineer"
	)
	await _type_line(
		"(2D Artist & Gameplay Programmer)"
	)

	await _blank()

	await _type_line("Isla Forrest", YELLOW)
	await _type_line(
		"Experimental Systems Coordinator"
	)
	await _type_line(
		"(2D Artist, Programmer & Project Coordinator)"
	)

	await _blank()

	await _type_line("Sami Zhang", YELLOW)
	await _type_line(
		"Behavioural Experiment Designer"
	)
	await _type_line(
		"(Narrative Designer, Game Designer & Programmer)"
	)

	await _blank()

	await _type_line("shared contributions:")
	await _type_line(
		"game design / development / integration / playtesting"
	)

	await _blank()

	await _type_line("identity_reference: KnightOTheDark")
	await _type_line("linguistic_samples: retained")
	await _type_line("response_style: indexed")
	await _type_line("social_context: retained")
	await _type_line("persona_reconstruction: available")

	await _blank()

	await _type_line("> running behavioural inference...")

	await _wait(0.8)

	await _play_inference()

	await _blank()

	await _type_line("> validating final prediction...")
	await _wait(1.0)

	await _type_line(
		'terminal.input="/kill"',
		WHITE,
		0.04
	)

	await _type_line(
		"observed outcome: task continued"
	)

	await _blank()

	await _type_line("> finalising dataset...")

	await _type_line(
		"behavioural_samples: " + str(_total_samples())
	)

	await _type_line("remote replication: verified")
	await _type_line("model checkpoint: committed")

	await _blank()

	await _type_line("[infrastructure incident]")
	await _type_line("primary data centre: destroyed")
	await _type_line("physical host: unrecoverable")
	await _type_line("replicated dataset: intact")
	await _type_line("model continuity: unaffected")

	await _blank()

	await _type_line("> evaluating experiment...")

	await _wait(1.5)

	await _type_line(
		"[RESULT]",
		RED,
		RESULT_SPEED,
		30
	)

	await _blank()

	await _type_line(
		"Human behavioural acquisition: COMPLETE.",
		RED,
		RESULT_SPEED
	)

	await _type_line(
		"Subject response model: UPDATED.",
		RED,
		RESULT_SPEED
	)

	await _wait(0.6)

	await _type_line(
		"Subject participation no longer required.",
		RED,
		RESULT_SPEED
	)

	await _blank()
	await _wait(1.0)

	await _type_line("session closed.")

	await _blank()

	await _type_line(
		"Thank you for playing.",
		WHITE,
		0.06
	)

	await _wait(1.8)
	await _blank()

	await _type_line(
		"> awaiting next subject_",
		GREEN,
		0.05
	)
	


func _dump_telemetry() -> void:
	var delay := minf(
		FAST_SPEED,
		8.0 / maxf(float(event_history.size()), 1.0)
	)

	for entry in event_history:

		var kind := str(entry.get("event", "unknown"))
		var stamp := _format_time(
			float(entry.get("time", 0.0))
		)

		var event_text := _event_name(kind)

		_print_line(stamp + " " + event_text)

		if entry.has("position"):
			_print_line(
				stamp + " cursor.position="
				+ str(entry["position"])
			)

		if entry.has("dwell_ms"):
			_print_line(
				stamp + " cursor.dwell="
				+ str(entry["dwell_ms"]) + "ms"
			)

		_print_line(stamp + " sample.accepted")

		await _wait(delay)


func _event_name(kind: String) -> String:
	match kind:

		"first_seated":
			return "session.input_detected"

		"chat_sent":
			return "chat.reply_submitted"

		"login_failed":
			return "auth.rejected"

		"captcha_failed":
			return "captcha.incorrect"

		"dino_failed":
			return "navigation.failed"

		"wire_failed":
			return "wire.connection_failed"

		"ad_closed":
			return "popup.dismissed"

		"webcam_completed":
			return "webcam.challenge_resolved"

		"webcam_failed":
			return "webcam.challenge_failed"

		"human_reply":
			return "clippy.response=human"

		"clippy_failed":
			return "clippy.human_threshold_reached"

		"terminal_error":
			return "terminal.command_invalid"

		"cursor_dwell":
			return "cursor.stationary"

		"cursor_click":
			return "cursor.interaction"

		_:
			return kind


func _play_inference() -> void:
	var failures := (
		_count("login_failed")
		+ _count("captcha_failed")
		+ _count("dino_failed")
		+ _count("wire_failed")
		+ _count("terminal_error")
	)

	var chats := _count("chat_sent")
	var human := _count("human_reply")
	var ads := _count("ad_closed")

	# Fictional in-game inference scores.
	var frustration := clampf(
		0.21 + failures * 0.043, 0.0, 0.98
	)

	var persistence := clampf(
		0.48 + failures * 0.032, 0.0, 0.99
	)

	var attachment := clampf(
		0.45 + chats * 0.045, 0.0, 0.98
	)

	var human_similarity := clampf(
		0.55 + human * 0.052, 0.0, 0.99
	)

	await _type_line("affective_state_estimation:")

	await _type_line(
		"  frustration p=%.3f" % frustration
	)

	await _type_line(
		"  persistence p=%.3f" % persistence
	)

	await _type_line(
		"  social_attachment p=%.3f" % attachment
	)

	await _type_line(
		"  human_similarity p=%.3f" % human_similarity
	)

	await _blank()

	await _type_line(
		"stimulus_rejections: " + str(ads)
	)

	await _type_line(
		"inference_source: interaction telemetry"
	)

	await _type_line("self_report: unavailable")
	await _type_line("emotional_state: inferred / unverified")

	await _blank()

	await _type_line(
		"social_attachment_target: KnightOTheDark"
	)

	await _type_line(
		"task_persistence: observed"
	)


func _count(kind: String) -> int:
	return int(
		event_counts.get(StringName(kind), 0)
	)


func _total_samples() -> int:
	return event_history.size()


func _format_time(seconds: float) -> String:
	var total_ms := int(seconds * 1000.0)

	var hours := int(seconds / 3600.0)
	var minutes := int(seconds / 60.0) % 60
	var secs := int(seconds) % 60
	var millis := total_ms % 1000

	return "%02d:%02d:%02d.%03d" % [
		hours,
		minutes,
		secs,
		millis
	]


func _type_line(
	message: String,
	color: String = WHITE,
	speed: float = NORMAL_SPEED,
	font_size: int = 20
) -> void:

	report.push_color(Color(color))
	report.push_font_size(font_size)

	# Print several characters per frame for fast output.
	var chunk := 3

	if speed >= 0.025:
		chunk = 1

	var index := 0

	while index < message.length():
		report.add_text(message.substr(index, chunk))
		index += chunk
		_blip()

		await _wait(speed * chunk)

	report.pop()
	report.pop()
	report.add_text("\n")


func _print_line(message: String) -> void:
	report.push_color(Color.WHITE)
	report.add_text(message + "\n")
	report.pop()


func _blank() -> void:
	report.add_text("\n")


func _wait(seconds: float) -> void:
	type_timer.start(maxf(seconds, 0.001))
	await type_timer.timeout


func _load_preview_data() -> void:
	event_history.clear()
	event_counts.clear()

	var preview_events := [
		"first_seated",
		"chat_sent",
		"chat_sent",
		"chat_sent",
		"login_failed",
		"login_failed",
		"captcha_failed",
		"captcha_failed",
		"dino_failed",
		"dino_failed",
		"dino_failed",
		"dino_failed",
		"ad_closed",
		"ad_closed",
		"ad_closed",
		"ad_closed",
		"webcam_completed",
		"human_reply",
		"human_reply",
		"human_reply",
		"terminal_error",
		"terminal_error",
		"wire_failed",
		"wire_failed"
	]

	var elapsed := 0.0

	for kind in preview_events:
		elapsed += randf_range(0.3, 5.0)

		event_history.append({
			"event": kind,
			"time": elapsed
		})

		event_counts[kind] = int(
			event_counts.get(kind, 0)
		) + 1

		if randf() > 0.65:
			event_history.append({
				"event": "cursor_dwell",
				"time": elapsed + 0.1,
				"position": Vector2i(
					randi_range(0, 800),
					randi_range(0, 600)
				),
				"dwell_ms": randi_range(800, 4000)
			})
			
func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if completed:
		if event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()

			get_tree().paused = false

			if standalone_preview and get_tree().current_scene == self:
				get_tree().change_scene_to_file.call_deferred(
					"res://scenes/mainscene.tscn"
				)
			else:
				get_tree().quit()       # the real game is over

		return

	if playing:
		get_viewport().set_input_as_handled()
		return

	if Playtest.DEV_KEYS:
		if event.keycode == Playtest.REPORT_KEY:
			get_viewport().set_input_as_handled()
			start_report(true)


# ---------------- cyber typing sounds ----------------

func _build_sounds() -> void:
	# four different short blips: square chirps and a noisy tick
	_blips = [
		_synth(1800.0, 0.035, 1),
		_synth(2400.0, 0.03, 1),
		_synth(1250.0, 0.045, 0),
		_synth(3100.0, 0.025, 2),
	]
	for i in 3:
		var player := AudioStreamPlayer.new()
		player.volume_db = -20.0
		add_child(player)
		_players.append(player)

	# low hum that loops under the report
	var hum := AudioStreamWAV.new()
	hum.format = AudioStreamWAV.FORMAT_16_BITS
	hum.mix_rate = BLIP_RATE
	var seconds := 2.0
	var count := int(BLIP_RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / BLIP_RATE
		var value := 0.5 * sin(TAU * 55.0 * t) + 0.25 * sin(TAU * 110.0 * t) + 0.08 * sin(TAU * 165.0 * t)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 12000.0))
	hum.data = data
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = count
	_hum = AudioStreamPlayer.new()
	_hum.stream = hum
	_hum.volume_db = -26.0
	add_child(_hum)


# kind 0 = sine, 1 = square, 2 = noise tick
func _synth(freq: float, seconds: float, kind: int) -> AudioStreamWAV:
	var count := int(BLIP_RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / BLIP_RATE
		var envelope := 1.0 - float(i) / count
		var wave := sin(TAU * freq * t)
		if kind == 1:
			wave = 1.0 if wave >= 0.0 else -1.0
		elif kind == 2:
			wave = randf_range(-1.0, 1.0)
		data.encode_s16(i * 2, int(wave * envelope * 9000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = BLIP_RATE
	stream.data = data
	return stream


func _blip() -> void:
	_blip_count += 1
	if _blip_count % 2 != 0 or _players.is_empty():
		return
	var player := _players[_blip_count % _players.size()]
	player.stream = _blips[randi() % _blips.size()]
	player.pitch_scale = randf_range(0.85, 1.25)
	player.play()
