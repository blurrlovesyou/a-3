extends Control
#this script will be managing all of our minigames and challanges!!!
#A MINIGAME NEEDS: start(), stop(), signal finished
#A CHALLENGE needs: start(), stop(), signal succeeded, signal failed
#optional: signal appeared (if a minigame or challange that start() before it is visible 
# (like the webcamevent because it has to load the camera first), emit signal appeard to not pusish the player for getting up before they see the challange happen).

signal minigame_started(index: int, game: CanvasItem)
signal minigame_completed(index: int, game: CanvasItem)
signal all_minigames_completed
signal challenge_started(challenge: CanvasItem)
signal challenge_ended(challenge: CanvasItem, success: bool)
signal run_failed(challenge: CanvasItem)
signal explorer_ready    # the automatic part is over, the desktop explorer takes over from here

@export_group("Minigames (played in this order)")
@export var minigames: Array[CanvasItem] = []
@export var autostart := true
@export var next_minigame_delay := 3.0 #time to look at the win screen of a minigame
@export var minigame_delays: Array[float] = []
# desktop explorer: the games up to and including this index start one after another (login, notification, chat).
# after that nothing starts by itself anymore, the player starts games from desktop icons (launch()).
# -1 = off, everything chains automatically like before.
@export var explorer_takes_over_after := -1

@export_group("Challenges (picked at random)")
@export var challenges: Array[CanvasItem] = []
@export_range(0, 1000, 1, "or_greater") var challenge_free_minigames: int = 2
@export var min_challenge_interval := 20.0
@export var max_challenge_interval := 60.0
@export_range(0.0, 1.0, 0.05) var challenge_chance := 1.0

@export_group("Fail screen (shared by all challenges)")
@export var fail_screen: CanvasItem
@export var stop_run_on_challenge_fail := true
@export var fail_screen_time := 3.0 #only used if the run does NOT stop on a fail

@export_group("Player")
@export var pause_games_when_away := true
@export var pause_games_during_challenge := true
@export var cancel_challenge_when_leaving := true
@export var server: Server

var _at_computer := false
var _running := false
var _failed := false
var _strikes := 0
var _strike_boxes: Array[ColorRect] = []

var _game_index := -1
var _game: CanvasItem = null
var _next_game_timer := -1.0  #-1 = not switching

var _challenge: CanvasItem = null  #only ever one at a time, do we want to change that later??
var _challenge_visible := false
var _challenge_timer := 0.0
var _fail_timer := -1.0


func _ready() -> void:
	add_to_group("event_manager")
	_build_strike_ui()

	minigames = _check_events(minigames, ["finished"])
	challenges = _check_events(challenges, ["succeeded", "failed"])

	for game in minigames:
		game.connect("finished", _on_minigame_finished.bind(game))
		if game.has_signal("failed"):
			game.connect("failed", _on_minigame_failed.bind(game))
		_switch_off(game)

	for challenge in challenges:
		challenge.connect("succeeded", _on_challenge_done.bind(challenge, true))
		challenge.connect("failed", _on_challenge_done.bind(challenge, false))
		if challenge.has_signal("appeared"):
			challenge.connect("appeared", _on_challenge_appeared.bind(challenge))
		_switch_off(challenge)

	if fail_screen:
		fail_screen.hide()
	else:
		push_warning("EventManager: no fail screen assigned.")

	if Playtest.SKIP_INTRO:
		autostart = false     # playtesting: the desktop is already there, nothing starts by itself

	if autostart:
		start_run.call_deferred()


#------------------PUBLIC FUNCCTIONSSS--------------------
#starts everything from the first minigame (or restarts if needed? but i doubt)
func start_run() -> void:
	stop_run()
	for game in minigames:
		_switch_off(game)
	for challenge in challenges:
		challenge.call("stop")
		_switch_off(challenge)

	_failed = false
	_strikes = 0
	_update_strikes()
	_running = true
	_game_index = -1
	_schedule_challenge()
	_start_next_minigame()


func stop_run() -> void:
	_running = false
	_next_game_timer = -1.0
	_fail_timer = -1.0
	_hide_fail_screen()
	_cancel_challenge()
	if _game:
		_game.call("stop")


#this is called for when the player sits down or gets up form pc
func set_player_at_computer(at_computer: bool) -> void:
	if at_computer == _at_computer:
		return
	_at_computer = at_computer

	if not at_computer and _challenge and not _challenge.is_in_group("room_challenge"):
		if _challenge.is_in_group("non_blocking_challenge"):
			_on_challenge_done(_challenge, true)
		elif _challenge_visible:
			_on_challenge_done(_challenge, false) #got up during during challange = fail
		else:
			_cancel_challenge() #they never saw it, so no penalty
			_schedule_challenge()
	_update_pause()


#--------------NOT PUBLIC FUNCTIONSSSSS___-------------------------
func _process(delta: float) -> void:
	if not _running:
		return

	if _fail_timer >= 0.0:
		_fail_timer -= delta
		if _fail_timer < 0.0:
			_hide_fail_screen()
			_schedule_challenge()
			_update_pause()
		return

	#short wait between two minigames
	if _next_game_timer >= 0.0:
		if not _is_game_paused():
			_next_game_timer -= delta
			if _next_game_timer < 0.0:
				_start_next_minigame()
		return #no new challenges while switching

	# No challenges during the first X minigames.
	# _game_index is zero-based: 0 and 1 are the first two games.
	if _game == null or _game_index < maxi(0, challenge_free_minigames):
		return
	if _game.is_in_group("no_challenges"):
		return

	# The challenge clock only ticks while the player is at the computer.
	if _challenge == null and _at_computer and not challenges.is_empty():
		_challenge_timer -= delta
		if _challenge_timer <= 0.0:
			if randf() <= challenge_chance:
				_start_challenge(challenges.pick_random())
			else:
				_schedule_challenge()


#------------DESKTOP EXPLORER (start games from icons)-------
#starts one specific minigame right now (called by the desktop apps)
func launch(game: CanvasItem) -> void:
	var index := minigames.find(game)
	if index < 0:
		push_error("EventManager: launch() got a game that is not in the minigames list: %s" % game)
		return
	if _failed:
		return
	if _game and _game != game:
		_game.call("stop")
		_switch_off(_game)

	_running = true
	_next_game_timer = -1.0
	_game_index = index
	_game = game
	_switch_on(_game)
	_game.call("start")
	_update_pause()
	minigame_started.emit(_game_index, _game)
	if Playtest.AUTO_SKIP_MINIGAMES:
		skip_current_game.call_deferred()

#playtesting: counts the current minigame as won (key: Playtest.SKIP_KEY, or automatic with Playtest.AUTO_SKIP_MINIGAMES)
func skip_current_game() -> void:
	if _game == null or _failed:
		return
	var game := _game
	if game.has_method("skip"):
		game.call("skip")
	else:
		game.emit_signal("finished")
	# games started from the desktop close themselves a moment after winning; make sure it really happens
	await get_tree().create_timer(2.0).timeout
	if _game == game and explorer_takes_over_after >= 0 and _game_index > explorer_takes_over_after:
		close_game(game)

func _input(event: InputEvent) -> void:
	if Playtest.ENABLE_SKIP_KEY and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == Playtest.SKIP_KEY:
		skip_current_game()

#stops and hides a game that was started with launch(), e.g. after the player won it
func close_game(game: CanvasItem) -> void:
	if game == null:
		return
	game.call("stop")
	_switch_off(game)
	if game == _game:
		_game = null

func _hand_over_to_explorer() -> void:
	if _game:
		_game.call("stop")
		_switch_off(_game)
		_game = null
	explorer_ready.emit()


#------------MINIGAMEEESSSSSSSSSS-------
func _start_next_minigame() -> void:
	_next_game_timer = -1.0
	if explorer_takes_over_after >= 0 and _game_index >= explorer_takes_over_after:
		_hand_over_to_explorer()
		return
	if _game_index + 1 >= minigames.size():
		_complete_run()
		return
	if _game:
		_game.call("stop")
		_switch_off(_game)

	_game_index += 1
	_game = minigames[_game_index]
	_switch_on(_game)
	_game.call("start")
	_update_pause()
	minigame_started.emit(_game_index, _game)

func _on_minigame_finished(game: CanvasItem) -> void: #selfexplanatory lol
	if not _running or game != _game or _next_game_timer >= 0.0:
		return

	minigame_completed.emit(_game_index, game)

	# started from the desktop: no automatic next game, the explorer decides what happens next
	if explorer_takes_over_after >= 0 and _game_index > explorer_takes_over_after:
		return

	var delay := next_minigame_delay
	if _game_index < minigame_delays.size():
		delay = minigame_delays[_game_index]

	_next_game_timer = maxf(0.0, delay)

func _on_minigame_failed(game: CanvasItem) -> void:
	if not _running or game != _game or _next_game_timer >= 0.0:
		return
	_fail(game)

func _complete_run() -> void:
	stop_run() #the last win screen stays visible, e.g. ending screen
	if not minigames.is_empty():
		all_minigames_completed.emit()


#---------cinnamonchallange----------------------------
func _schedule_challenge() -> void:
	_challenge_timer = randf_range(
		minf(min_challenge_interval, max_challenge_interval),
		maxf(min_challenge_interval, max_challenge_interval)
	)

func _start_challenge(challenge: CanvasItem) -> void:
	_challenge = challenge
	move_to_front()          # pop-ups go above every open window
	_challenge_visible = false
	_switch_on(challenge)
	challenge.call("start")

	#challenges without an "appeared" signal count as visible immediatly
	if not challenge.has_signal("appeared"):
		_on_challenge_appeared(challenge)

func _on_challenge_appeared(challenge: CanvasItem) -> void:
	if challenge != _challenge or _challenge_visible:
		return
	_challenge_visible = true
	_update_pause()
	challenge_started.emit(challenge)

func _cancel_challenge() -> void:
	if _challenge == null:
		return
	var challenge := _challenge
	_challenge = null
	_challenge_visible = false
	challenge.call("stop")
	_switch_off(challenge)

func _on_challenge_done(challenge: CanvasItem, success: bool) -> void:
	if challenge != _challenge:
		return

	challenge_ended.emit(challenge, success)
	_cancel_challenge()
	if not success:
		_strikes += 1
		_update_strikes()
		if _strikes >= 3:
			_fail(challenge)
			return
		if fail_screen:
			fail_screen.call("play_penalty")

	_schedule_challenge()
	_update_pause()


#-------FAILINHG__________---------------

#every challenge ends up here when it's failed
func _fail(challenge: CanvasItem) -> void:
	if stop_run_on_challenge_fail:
		_failed = true
		_running = false
		_next_game_timer = -1.0
		if _game:
			_game.call("stop")
			_switch_off(_game)
	else:
		_fail_timer = fail_screen_time
		_update_pause()

	if fail_screen:
		fail_screen.show()
		fail_screen.move_to_front() #draw on top of everything
	server.set_state(Server.State.ERROR)
	run_failed.emit(challenge)

func _hide_fail_screen() -> void:
	if fail_screen:
		fail_screen.hide()


#----------visibiily and script control helper methods and stuff alike---------------------

#hiding a node does not stop its script only disabling its process_mode does
func _switch_on(node: CanvasItem) -> void:
	var window := _window_of(node)
	window.process_mode = Node.PROCESS_MODE_INHERIT
	window.show()
	node.process_mode = Node.PROCESS_MODE_INHERIT
	node.show()
	if window is Control and not _is_challenge(node):
		WindowLayers.raise(window as Control)     # a game that opens is the newest window

func _is_challenge(node: CanvasItem) -> bool:
	return challenges.has(node)

func _switch_off(node: CanvasItem) -> void:
	var window := _window_of(node)
	window.hide()
	window.process_mode = Node.PROCESS_MODE_DISABLED

#for example the wiregame is inside a wiregameholder, 
#so to hide that aswell we check its grandparent node which is a direct child under "games"
func _window_of(node: CanvasItem) -> CanvasItem:
	var current: Node = node
	while current.get_parent():
		if current.get_parent().name == "games":
			return current as CanvasItem
		current = current.get_parent()
	return node

func _is_game_paused() -> bool:
	var challenge_blocks_game := _challenge_visible

	if _challenge != null and _challenge.is_in_group("non_blocking_challenge"):
		challenge_blocks_game = false

	return (pause_games_when_away and not _at_computer) \
		or (pause_games_during_challenge and challenge_blocks_game) \
		or _fail_timer >= 0.0
		
func _update_pause() -> void:
	if _game == null or _failed:
		return
	_game.process_mode = Node.PROCESS_MODE_DISABLED if _is_game_paused() \
		else Node.PROCESS_MODE_INHERIT

#alll minigmaes and challanges need their specific functions, i could hae maybe used class inhertince on scripts but
#this should be easier for yall
func _check_events(list: Array[CanvasItem], needed_signals: Array) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for node in list:
		if node == null:
			push_warning("EventManager: empty slot in the list.")
			continue
			
		var ok := node.has_method("start") and node.has_method("stop")
		for signal_name in needed_signals:
			ok = ok and node.has_signal(signal_name)
		if ok:
			out.append(node)
			
		else:
			push_error("EventManager: '%s' needs start(), stop() and signals %s." % [node.name, needed_signals])
	return out


func _build_strike_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	get_tree().root.add_child.call_deferred(layer)

	var row := HBoxContainer.new()
	layer.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -30
	row.offset_left = -30
	row.offset_top = 30
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for i in 3:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(32, 32)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.5)
		style.border_color = Color.WHITE
		style.set_border_width_all(2)
		style.set_content_margin_all(5)
		box.add_theme_stylebox_override("panel", style)
		row.add_child(box)

		var fill := ColorRect.new()
		fill.color = Color(1.0, 0.15, 0.15)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.visible = false
		box.add_child(fill)
		_strike_boxes.append(fill)


func _update_strikes() -> void:
	for i in _strike_boxes.size():
		_strike_boxes[i].visible = i < _strikes
