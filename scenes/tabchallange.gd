extends Control

signal succeeded
signal failed

@export_range(1, 5, 1) var min_tabs := 3
@export_range(1, 5, 1) var max_tabs := 5
@export var min_spawn_delay := 0.15
@export var max_spawn_delay := 0.6
@export var screen_margin := 10.0

var running := false

var _templates: Array[Control] = []
var _spawn_order: Array[Control] = []
var _open_tabs: Array[Control] = []
var _spawn_timer := 0.0


func _ready() -> void:
	add_to_group("non_blocking_challenge")
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	for child in get_children():
		if child is Control and child.has_signal("closed"):
			_templates.append(child)
			child.hide()
			child.process_mode = Node.PROCESS_MODE_DISABLED


func start() -> void:
	stop()
	running = true

	if _templates.is_empty():
		push_warning("tabchallenge: no tabs with a closed signal found.")
		running = false
		succeeded.emit()
		return

	var lowest := clampi(mini(min_tabs, max_tabs), 1, _templates.size())
	var highest := clampi(maxi(min_tabs, max_tabs), lowest, _templates.size())
	var count := randi_range(lowest, highest)

	var shuffled: Array[Control] = []
	shuffled.assign(_templates)
	shuffled.shuffle()

	for i in count:
		_spawn_order.append(shuffled[i])

	_spawn_next_tab()


func stop() -> void:
	running = false
	_spawn_timer = 0.0
	_spawn_order.clear()

	for tab in _open_tabs:
		if is_instance_valid(tab):
			tab.hide()
			tab.process_mode = Node.PROCESS_MODE_DISABLED
			tab.queue_free()

	_open_tabs.clear()


func _process(delta: float) -> void:
	if not running or _spawn_order.is_empty():
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_next_tab()


func _spawn_next_tab() -> void:
	if not running or _spawn_order.is_empty():
		return

	var template: Control = _spawn_order.pop_back()
	var tab := template.duplicate(
		Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_GROUPS
	) as Control

	tab.process_mode = Node.PROCESS_MODE_INHERIT
	tab.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tab)

	tab.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tab.size = template.size.max(tab.get_combined_minimum_size())

	var margin := maxf(screen_margin, 0.0)
	var available := size - tab.size

	var min_x := minf(margin, maxf(available.x, 0.0))
	var min_y := minf(margin, maxf(available.y, 0.0))
	var max_x := maxf(min_x, available.x - margin)
	var max_y := maxf(min_y, available.y - margin)

	tab.position = Vector2(
		randf_range(min_x, max_x),
		randf_range(min_y, max_y)
	)

	_open_tabs.append(tab)
	tab.connect("closed", _on_tab_closed.bind(tab))
	tab.show()
	tab.move_to_front()

	_spawn_timer = randf_range(
		maxf(0.0, minf(min_spawn_delay, max_spawn_delay)),
		maxf(0.0, maxf(min_spawn_delay, max_spawn_delay))
	)



func _on_tab_closed(tab: Control) -> void:
	if not running or not _open_tabs.has(tab):
		return

	get_tree().call_group("a3_data_recorder", "record", &"ad_closed")

	_open_tabs.erase(tab)

	if _spawn_order.is_empty() and _open_tabs.is_empty():
		running = false
		succeeded.emit()
