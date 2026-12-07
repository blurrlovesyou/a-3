extends Control

signal finished

@onready var game: Node = $SubViewportContainer/SubViewport/main


func _ready() -> void:
	game.connect("finished", _on_game_finished)
	game.process_mode = Node.PROCESS_MODE_DISABLED


func start() -> void:
	game.process_mode = Node.PROCESS_MODE_INHERIT
	game.call("start")


func stop() -> void:
	game.call("stop")
	game.process_mode = Node.PROCESS_MODE_DISABLED


func _on_game_finished() -> void:
	finished.emit()
