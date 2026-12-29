extends CanvasItem

@export var speed := 1.0

func _ready() -> void:
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "modulate:a", 0.15, speed)
	tween.tween_property(self, "modulate:a", 1.0, speed)
