extends Area3D
# Main/3dWorld/OldStack

@export_multiline var description := """Me and Knight built this thing out of spare parts.

Took us three weekends to get it running.

She wanted to call it the world's most expensive heater.

...She wasn't wrong."""

@export var debug_overlay := true
@export_range(0.5, 3.0, 0.1) var reach := 1.4
var prompt: Label
var panel: ColorRect
var body_text: Label
var hint: Label
var debug_text: Label
var server_box: CollisionShape3D
var zone: CollisionShape3D
var preview := false
var last_status := ""
var reading := false
var inspected := false
var restore_dot := false
var player: Node3D
var desk: Node
var manager: Node
var dialogue: Node
var ending: Node
var crosshair: CanvasLayer

# Keep the editor nodes when present. Supply missing UI at runtime.
func _child(parent: Node, key: String, kind: StringName) -> Node:
	var item := parent.get_node_or_null(NodePath(key))
	if not item:
		item = ClassDB.instantiate(kind) as Node
		item.name = key
		parent.add_child(item)
	return item

func _ready() -> void:
	print("[OldStack] loaded ", get_path())
	var hud := _child(self, "HUD", &"CanvasLayer") as CanvasLayer
	hud.layer = 30
	hud.show()
	if debug_overlay and OS.is_debug_build():
		debug_text = Label.new()
		hud.add_child(debug_text)
		debug_text.position = Vector2(18, 18)
		debug_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		debug_text.add_theme_font_size_override("font_size", 20)
		debug_text.add_theme_constant_override("outline_size", 6)
		debug_text.text = "OldStack | loading"
	prompt = _child(hud, "Prompt", &"Label") as Label
	panel = _child(hud, "ReadPanel", &"ColorRect") as ColorRect
	body_text = _child(panel, "Description", &"Label") as Label
	hint = _child(panel, "ExitHint", &"Label") as Label
	body_text.show()
	hint.show()
	var root := get_tree().current_scene
	var world := root.get_node_or_null("3dWorld")
	if not world:
		world = get_parent()
	player = world.get_node_or_null("Player") as Node3D
	zone = get_node_or_null("InteractionZone") as CollisionShape3D
	server_box = world.get_node_or_null("room/server/StaticBody3D/CollisionShape3D") as CollisionShape3D
	crosshair = root.get_node_or_null("PostProcessing/UI/dot") as CanvasLayer
	desk = world.get_node_or_null("SCREEn/interact sphere")
	manager = root.get_node_or_null("ComputerScreen/Desktop/EVENTMANAGER")
	dialogue = root.get_node_or_null("dialogue")
	ending = root.get_node_or_null("endingsequence")
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.hide()
	panel.hide()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color(0.012, 0.016, 0.023, 0.74)
	var original := root.get_node_or_null("PostProcessing/UI/Label") as Label
	prompt.text = "[press 'e' to interact]"
	hint.text = "[press 'esc' to close]"
	if original:
		prompt.text = original.text
		prompt.label_settings = original.label_settings
		hint.label_settings = original.label_settings
		if original.label_settings and original.label_settings.font:
			body_text.add_theme_font_override("font", original.label_settings.font)
	if not prompt.get_script():
		var blink := prompt.create_tween().set_loops()
		blink.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		blink.tween_property(prompt, "modulate:a", 0.15, 2.0)
		blink.tween_property(prompt, "modulate:a", 1.0, 2.0)
	for line in [prompt, hint]:
		line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_top = -58
		line.offset_bottom = -28
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_text.text = description
	body_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body_text.offset_left = 32
	body_text.offset_right = -32
	body_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_text.add_theme_font_size_override("font_size", 24)
	body_text.add_theme_constant_override("line_spacing", 6)

# Distance to the nearest point of the actual rack, not its mesh origin.
func _distance() -> float:
	if not player:
		return -1.0
	if server_box and server_box.shape is BoxShape3D:
		var half_size := (server_box.shape as BoxShape3D).size * 0.5
		var point := server_box.to_local(player.global_position)
		return player.global_position.distance_to(server_box.to_global(point.clamp(-half_size, half_size)))
	return player.global_position.distance_to(global_position)

func _status() -> String:
	if reading:
		return "READING | Esc"
	if not player:
		return "Missing 3dWorld/Player"
	if desk and (desk.get("is_using_computer") or desk.get("is_transitioning")):
		return "Exit computer first"
	if player.get("is_locked_in"):
		return "Player locked"
	if dialogue and dialogue.get("_playing"):
		return "Dialogue playing"
	if ending and ending.get("_started"):
		return "Ending started"
	if manager and (manager.get("_challenge") != null or manager.get("_failed")):
		return "Challenge or fail screen"
	if desk and desk.get("can_interact"):
		return "Computer in range"
	if zone and zone.shape and monitoring and overlaps_body(player):
		return "READY"
	if _distance() <= reach:
		return "READY"
	return "Move closer"

func _process(_delta: float) -> void:
	var status := _status()
	prompt.visible = status == "READY"
	if debug_text:
		if status != last_status:
			print("[OldStack] ", status)
			last_status = status
		debug_text.text = "OldStack | %s | %.1f m | P preview" % [status, _distance()]

func _input(event: InputEvent) -> void:
	if reading:
		if event.is_action_pressed("ui_cancel"):
			_set_reading(false)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if debug_text and event.keycode == KEY_P:
			if not player or not player.get("is_locked_in"):
				preview = true
				_set_reading(true)
				get_viewport().set_input_as_handled()
			return
	var use_key := InputMap.has_action("interact") and event.is_action_pressed("interact")
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		use_key = true
	if use_key and _status() == "READY":
		get_viewport().set_input_as_handled()
		_set_reading(true)

func _set_reading(opened: bool) -> void:
	reading = opened
	panel.visible = opened
	prompt.visible = false
	if opened and not preview:
		inspected = true
	if not opened:
		preview = false
	if is_instance_valid(player):
		player.set("is_locked_in", opened)
	if is_instance_valid(crosshair):
		if opened:
			restore_dot = crosshair.visible
		crosshair.visible = false if opened else restore_dot

func _exit_tree() -> void:
	if reading:
		if is_instance_valid(player):
			player.set("is_locked_in", false)
		if is_instance_valid(crosshair):
			crosshair.visible = restore_dot
