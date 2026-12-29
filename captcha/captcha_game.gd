extends Node2D

signal finished
signal failed

enum State { IDLE, LOADING, PLAYING, CLEARED, FAILED, FINISHED }

const LOADING_TEXTS: Array[String] = [
	"Calibrating input device...",
	"Initializing precision test...",
	"Preparing final verification...",
]

@export var autostart_when_main_scene: bool = true
@export var show_fail_label: bool = true
@export var next_button_text: String = "NEXT STAGE >"
@export var final_button_text: String = "FINISH"
@export var retry_after_fail_when_main_scene: bool = true
@export var retry_delay: float = 1.5
@export var pass_sfx: AudioStream
@export var fail_sfx: AudioStream

var _sfx := AudioStreamPlayer.new()

@onready var fail_label: CanvasItem = $FailLabel
@onready var next_button: Button = $NextButton
@onready var loading_overlay: CanvasItem = $GameArea/LoadingOverlay
@onready var loading_label: Label = $GameArea/LoadingOverlay/LoadingLabel
@onready var loading_timer: Timer = $GameArea/LoadingOverlay/LoadingTimer
@onready var spinner_animation: AnimationPlayer = $GameArea/LoadingOverlay/AnimationPlayer
@onready var stages: Array = [
	$GameArea/Stage1,
	$GameArea/Stage2,
	$GameArea/Stage3,
]

var state: State = State.IDLE
var current_stage: int = 0
var _run_id: int = 0


func _ready() -> void:
	for i in range(stages.size()):
		var stage: Node = stages[i]
		var stage_number: int = i + 1
		if not stage.has_signal("stage_cleared") or not stage.has_signal("stage_failed"):
			push_error("CAPTCHA: %s is missing stage_cleared / stage_failed signals." % stage.name)
			continue
		stage.connect("stage_cleared", _on_stage_cleared.bind(stage_number))
		stage.connect("stage_failed", _on_stage_failed.bind(stage_number))

	next_button.move_to_front()
	fail_label.move_to_front()
	next_button.z_index = 10
	fail_label.z_index = 11
	_sfx.volume_db = -14.0
	add_child(_sfx)
	_stop_internal()

	if autostart_when_main_scene and _is_standalone():
		start()

func play_sfx(sound: AudioStream) -> void:
	if sound:
		_sfx.stream = sound
		_sfx.play()
		
func start() -> void:
	if not is_node_ready():
		await ready
	_stop_internal()
	_begin_stage(1)


func stop() -> void:
	if not is_node_ready():
		return
	_run_id += 1
	state = State.IDLE
	loading_timer.stop()
	spinner_animation.stop()
	next_button.hide()
	next_button.disabled = true
	for stage in stages:
		_stage_call(stage, &"lock_stage")


func set_input_suspended(suspended: bool) -> void:
	if current_stage >= 1 and current_stage <= stages.size():
		_stage_call(stages[current_stage - 1], &"set_input_suspended", [suspended])


func _stop_internal() -> void:
	_run_id += 1
	state = State.IDLE
	current_stage = 0
	loading_timer.stop()
	spinner_animation.stop()
	loading_overlay.hide()
	next_button.hide()
	next_button.disabled = true
	fail_label.hide()
	for stage in stages:
		_stage_call(stage, &"lock_stage")
		stage.hide()


func _begin_stage(stage_number: int) -> void:
	current_stage = stage_number
	state = State.LOADING

	for stage in stages:
		_stage_call(stage, &"lock_stage")
		stage.hide()
	_stage_call(stages[stage_number - 1], &"reset_stage")

	next_button.hide()
	next_button.disabled = true
	fail_label.hide()

	loading_label.text = LOADING_TEXTS[stage_number - 1]
	loading_overlay.show()
	spinner_animation.play("spin")
	loading_timer.start()


func _show_only_stage(stage_number: int) -> void:
	for i in range(stages.size()):
		stages[i].visible = (i + 1 == stage_number)


func _on_loading_timer_timeout() -> void:
	if state != State.LOADING:
		return

	spinner_animation.stop()
	loading_overlay.hide()
	_show_only_stage(current_stage)
	state = State.PLAYING


func _on_stage_cleared(stage_number: int) -> void:
	if state != State.PLAYING or stage_number != current_stage:
		return

	state = State.CLEARED
	print("CAPTCHA GAME: STAGE %d CLEARED" % stage_number)
	play_sfx(pass_sfx)
	if current_stage >= stages.size():
		next_button.text = final_button_text
	else:
		next_button.text = next_button_text
	next_button.disabled = false
	next_button.show()


func _on_next_button_pressed() -> void:
	if state != State.CLEARED:
		return

	next_button.disabled = true
	next_button.hide()

	if current_stage >= stages.size():
		state = State.FINISHED
		print("CAPTCHA GAME: FINISHED")
		finished.emit()
		return

	_begin_stage(current_stage + 1)


func _on_stage_failed(stage_number: int) -> void:
	if state != State.PLAYING or stage_number != current_stage:
		print("CAPTCHA GAME: IGNORED FAILURE FROM STAGE %d (state %s, current stage %d)" % [stage_number, State.keys()[state], current_stage])
		return

	state = State.FAILED
	print("CAPTCHA GAME: FAILURE RECEIVED (stage %d)" % stage_number)
	play_sfx(fail_sfx)

	for stage in stages:
		_stage_call(stage, &"lock_stage")
	next_button.hide()
	next_button.disabled = true

	if show_fail_label and _is_standalone():
		fail_label.show()

	failed.emit()

	if retry_after_fail_when_main_scene and _is_standalone():
		_retry_after_delay(stage_number)


func _retry_after_delay(stage_number: int) -> void:
	var run_id: int = _run_id
	await get_tree().create_timer(retry_delay).timeout
	if run_id != _run_id or state != State.FAILED:
		return
	_begin_stage(stage_number)


func _stage_call(stage: Node, method: StringName, args: Array = []) -> void:
	if stage == null:
		push_error("CAPTCHA: stage node is missing.")
		return
	if not stage.has_method(method):
		push_error("CAPTCHA: %s has no method %s. Check that its root node uses stage_1.gd or stage_2.gd." % [stage.name, method])
		return
	stage.callv(method, args)


func _is_standalone() -> bool:
	#return get_tree().current_scene == self
	return true
