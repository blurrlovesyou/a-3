extends CharacterBody2D


const SPEED = 100.0
const JUMP_VELOCITY = -1000.0
const GRAVITY_MULTIPLIER = 3.0

# Jump frame thresholds, as a fraction of JUMP_VELOCITY.
# Keep these ordered from fastest upward to slowest.
const FRAME_0_THRESHOLD = JUMP_VELOCITY * 0.85  # -510
const FRAME_1_THRESHOLD = JUMP_VELOCITY * 0.65  # -390

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var run_shape: CollisionShape2D = find_child("run_collision", true, false)
@onready var duck_shape: CollisionShape2D = find_child("duck_collision", true, false)
@export var jump_sfx: AudioStream
@export var duck_sfx: AudioStream

var _sfx := AudioStreamPlayer.new()


func _ready() -> void:
	# Debug: shows what this script can actually see.
	print("Script is on: ", name)
	print_tree_pretty()
	_sfx.volume_db = -14.0
	add_child(_sfx)
	if run_shape == null:
		push_error("run_collision not found under " + name)
	if duck_shape == null:
		push_error("duck_collision not found under " + name)

func play_sfx(sound: AudioStream) -> void:
	if sound:
		_sfx.stream = sound
		_sfx.play()
		
func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * GRAVITY_MULTIPLIER * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor() and get_parent().game_running:
		velocity.y = JUMP_VELOCITY
		play_sfx(jump_sfx)

	# Horizontal movement.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
	update_animation()


func update_animation() -> void:
	if not is_on_floor():
		play_jump_frame()
		set_collision(true)   # run shape while in the air
	elif Input.is_action_pressed("ui_down"):
		if sprite.animation != "duck":
			play_sfx(duck_sfx)
		sprite.play("duck")
		set_collision(false)  # duck shape
	else:
		sprite.play("run")
		set_collision(true)   # run shape


func play_jump_frame() -> void:
	sprite.animation = "jump"
	sprite.pause()

	if velocity.y < FRAME_0_THRESHOLD:    # lift-off
		sprite.frame = 0
	elif velocity.y < FRAME_1_THRESHOLD:  # still launching
		sprite.frame = 1
	elif velocity.y < 0:                  # rest of the rise
		sprite.frame = 2
	else:                                 # falling
		sprite.frame = 3


func set_collision(use_run: bool) -> void:
	if run_shape == null or duck_shape == null:
		return
	run_shape.set_deferred("disabled", not use_run)
	duck_shape.set_deferred("disabled", use_run)
