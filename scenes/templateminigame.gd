extends Control

signal finished
@export var win_button: Button
@export var lose_button: Button
@export var restart_button: Button
@export var status_label: Label
var running := false

func _ready() -> void:
	win_button.pressed.connect(_win)
	lose_button.pressed.connect(_lose)
	restart_button.pressed.connect(_restart)

func start() -> void:
	running = true
	status_label.text = "Started. This is a little template minigame, 
	make sure to delete this later lol. ALSOOOOO
	TRANSITION MOMENTS, like executing terminal to
	get to next section, SHOULD BE DONE LIKE THISSSS"
	win_button.show()
	lose_button.show()
	restart_button.show()

func stop() -> void:
	running = false
	status_label.text = "Stopped"

func _win() -> void:
	if running:
		running = false
		status_label.text = "Win clicked. the next game 
		should load in 3 sec"
		win_button.hide()
		lose_button.hide()
		restart_button.hide()
		finished.emit()

func _lose() -> void:
	running = false
	status_label.text = "Lose clicked. restart i guess"
	win_button.hide()
	lose_button.hide()

func _restart() -> void:
	start()
	status_label.text = "Restart clicked"
