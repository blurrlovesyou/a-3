extends Label
# taskbar clock. starts at the time from the opening screen (6:13 AM, january 16, 2034) and goes up with every real minute that passes.

const FAKE_YEAR := 2034

@export var start_hour := 6
@export var start_minute := 13
@export var start_day := 16
@export var start_month := 1

var _start_ms := 0

func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_update)
	add_child(timer)
	_update()

func _update() -> void:
	var minutes_passed := int((Time.get_ticks_msec() - _start_ms) / 60000)
	var total := start_hour * 60 + start_minute + minutes_passed
	var day := start_day + total / 1440
	var hour := (total / 60) % 24
	var minute := total % 60
	text = "%02d:%02d\n%02d/%02d/%d" % [hour, minute, day, start_month, FAKE_YEAR]
