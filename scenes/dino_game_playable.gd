extends Node

signal finished

var _active := false
var _fade_tween: Tween

# Preload obstacles
const OBSTACLE_SCENES : Array[PackedScene] = [
	preload("res://texture/dinoplaceholder/obstcls/OneObstcl.tscn"),
	preload("res://texture/dinoplaceholder/obstcls/TwoObstcl.tscn"),
	preload("res://texture/dinoplaceholder/obstcls/VERT.tscn"),
]

# Optional: drag comp.tscn here. Not needed if a node named "comp" is already in the scene.
@export var comp_scene : PackedScene
@export var start_sfx: AudioStream
@export var fail_sfx: AudioStream
@export var win_sfx: AudioStream

var _sfx := AudioStreamPlayer.new()

# Game variables
const ROBOT_START_POS := Vector2(78, 660)
const CAM_START_POS := Vector2(930, 540)

const START_SPEED : float = 1100.0   # pixels per second
const MAX_SPEED : float = 2500.0
const ACCELERATION : float = 12.0    # pixels/second gained every second

const SCREEN_WIDTH := 1920.0
const FLOOR_WIDTH := 1920.0          # width of ONE floor piece
const FLOOR_START_X := -200.0        # first piece starts a bit left of the screen

# y position for each obstacle (bigger number = lower on screen)
const ONE_Y := 873.0
const TWO_Y := 873.0
const VERT_Y := 923.0                # raise/lower this until VERT sits on the floor

# Same order as OBSTACLE_SCENES: OneObstcl, TwoObstcl, VERT
const OBSTACLE_YS : Array[float] = [ONE_Y, TWO_Y, VERT_Y]

const COMP_Y := 920.0

# Obstacle spacing (in pixels)
const MIN_GAP := 700.0
const MAX_GAP := 1400.0

# Win condition
const WIN_TIME := 15.0     # seconds of gameplay before the computer appears
const FADE_TIME := 2.0     # seconds for the fade to white

var speed : float
var game_running : bool = false
var game_won : bool = false
var game_time : float = 0.0
var floors : Array[StaticBody2D] = []
var obstacles : Array[Node2D] = []
var last_obs : Node2D = null
var next_gap : float = MIN_GAP
var comp_node : Node2D = null
var comp_spawned : bool = false
var fade_rect : ColorRect

@onready var robot: CharacterBody2D = $robot
@onready var camera: Camera2D = $Camera2D
@onready var floor_node: StaticBody2D = $floor_node
@onready var start_label: Node = $Dino_Start.get_node("StartLabel")


func _ready() -> void:
	build_floor()
	build_fade_overlay()
	setup_comp()
	_sfx.volume_db = -14.0
	add_child(_sfx)

func play_sfx(sound: AudioStream) -> void:
	if sound:
		_sfx.stream = sound
		_sfx.play()

func start() -> void:
	if _active:
		return

	_active = true
	new_game()


func stop() -> void:
	_active = false
	game_running = false
	robot.set_physics_process(false)

	if _fade_tween:
		_fade_tween.kill()
		_fade_tween = null


func build_floor() -> void:
	var count := ceili(SCREEN_WIDTH / FLOOR_WIDTH) + 2
	floors.append(floor_node)
	for i in range(count - 1):
		var copy := floor_node.duplicate() as StaticBody2D
		add_child(copy)
		floors.append(copy)


func build_fade_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100   # draw on top of everything
	add_child(layer)

	fade_rect = ColorRect.new()
	fade_rect.color = Color(1, 1, 1, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func setup_comp() -> void:
	# If "comp" is already placed in the scene, park it far away and hide it until it's time
	var existing := get_node_or_null("comp") as Node2D
	if existing:
		comp_node = existing
		comp_node.position = Vector2(-100000, -100000)
		comp_node.hide()
		connect_comp(comp_node)


func connect_comp(node: Node) -> void:
	if node is Area2D:
		node.body_entered.connect(_on_comp_hit)
	else:
		push_warning("The comp's root node must be an Area2D.")


func _on_obstacle_hit(body: Node2D) -> void:
	if _active and game_running and body == robot and not game_won:
		game_over()


func _on_comp_hit(body: Node2D) -> void:
	if _active and game_running and body == robot:
		win_game()


func game_over() -> void:
	if not _active or not game_running or game_won:
		return

	game_running = false
	play_sfx(fail_sfx)
	robot.set_physics_process(false)
	_restart_after_loss.call_deferred()


func _restart_after_loss() -> void:
	if _active:
		new_game()


func win_game() -> void:
	if not _active or game_won or not comp_spawned:
		return

	game_won = true
	game_running = false
	play_sfx(win_sfx)
	robot.set_physics_process(false)

	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, "color:a", 1.0, FADE_TIME)
	_fade_tween.tween_callback(_finish_game)


func _finish_game() -> void:
	if not _active or not game_won:
		return

	_active = false
	finished.emit()


func new_game() -> void:
	if _fade_tween:
		_fade_tween.kill()
		_fade_tween = null

	for obs in obstacles:
		if is_instance_valid(obs):
			remove_child(obs)
			obs.queue_free()

	obstacles.clear()
	last_obs = null
	next_gap = MIN_GAP

	comp_spawned = false
	if is_instance_valid(comp_node):
		comp_node.hide()
		comp_node.position = Vector2(-100000, -100000)

	fade_rect.color = Color(1, 1, 1, 0)

	game_running = false
	game_won = false
	game_time = 0.0
	speed = START_SPEED

	robot.position = ROBOT_START_POS
	robot.velocity = Vector2.ZERO
	robot.set_physics_process(false)

	camera.position = CAM_START_POS

	for i in floors.size():
		floors[i].position = Vector2(FLOOR_START_X + i * FLOOR_WIDTH, 0)

	start_label.show()

func _process(delta: float) -> void:
	if not _active:
		return

	# Waiting to start: do nothing until space is pressed
	if not game_running:
		if Input.is_action_just_pressed("ui_accept") and not game_won:
			game_running = true
			play_sfx(start_sfx)
			robot.set_physics_process(true)
			start_label.hide()
		return

	game_time += delta

	speed = min(speed + ACCELERATION * delta, MAX_SPEED)
	robot.position.x += speed * delta
	camera.position.x += speed * delta

	# Recycle any floor piece that has fully left the screen
	var camera_left : float = camera.position.x - SCREEN_WIDTH / 2.0
	for f in floors:
		while f.position.x + FLOOR_WIDTH < camera_left:
			f.position.x += FLOOR_WIDTH * floors.size()

	if game_time < WIN_TIME:
		generate_obs()
	else:
		try_spawn_comp()

	check_comp_reached()
	remove_old_obs(camera_left)


func check_comp_reached() -> void:
	# Backup for the signal: win if the robot overlaps the comp or has reached it
	if not comp_spawned or game_won or comp_node == null:
		return
	if comp_node is Area2D and (comp_node as Area2D).overlaps_body(robot):
		win_game()
	elif robot.position.x >= comp_node.position.x:
		win_game()


func generate_obs() -> void:
	var camera_right : float = camera.position.x + SCREEN_WIDTH / 2.0

	# Spawn when there are none yet, or the last one is far enough from the right edge
	var should_spawn := obstacles.is_empty()
	if not should_spawn and is_instance_valid(last_obs):
		should_spawn = camera_right - last_obs.position.x >= next_gap
	if not should_spawn:
		return

	# Pick an obstacle by index so we can look up its own y value
	var index : int = randi() % OBSTACLE_SCENES.size()
	var obs : Node2D = OBSTACLE_SCENES[index].instantiate()

	# Just off the right side of the screen, at this obstacle's own height
	obs.position = Vector2(camera_right + 100.0, OBSTACLE_YS[index])

	add_child(obs)
	if obs is Area2D:
		obs.body_entered.connect(_on_obstacle_hit)
	else:
		push_warning(obs.name + " must have an Area2D root to detect the robot.")
	obstacles.append(obs)
	last_obs = obs
	next_gap = randf_range(MIN_GAP, MAX_GAP)


func try_spawn_comp() -> void:
	# Only spawn once
	if comp_spawned:
		return

	var camera_right : float = camera.position.x + SCREEN_WIDTH / 2.0

	# Wait until the last obstacle is far enough in, so the computer never overlaps one
	if is_instance_valid(last_obs) and camera_right - last_obs.position.x < MIN_GAP:
		return

	# No comp placed in the scene? Make one from the Inspector slot
	if comp_node == null:
		if comp_scene == null:
			push_warning("No comp found. Name a node 'comp' in the main scene, or fill the Comp Scene slot in the Inspector.")
			return
		comp_node = comp_scene.instantiate()
		add_child(comp_node)
		connect_comp(comp_node)

	comp_node.position = Vector2(camera_right + 100.0, COMP_Y)
	comp_node.show()
	comp_spawned = true


func remove_old_obs(camera_left: float) -> void:
	for obs in obstacles.duplicate():
		if obs.position.x < camera_left - 200.0:
			obstacles.erase(obs)
			obs.queue_free()
