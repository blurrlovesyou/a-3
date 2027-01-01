class_name WindowLayers
extends RefCounted
# keeps the layers of the desktop in the right order.
# every window you open or click goes on top of the others (raise). the only exceptions:
#   - while a challenge is on screen (webcam, tab pop-ups, server warning) the event manager stays above the windows
#   - the fail screen always stays on top
# windows that live inside the event manager (terminal, messages, minigames) and windows outside it (readme, browser...)
# are handled the same way from the outside: WindowLayers.raise(window)

static func raise(window: Control) -> void:
	var manager := window.get_tree().get_first_node_in_group("event_manager")
	if manager == null:
		window.move_to_front()
		return

	if manager.is_ancestor_of(window):
		# inside the manager: move the window to the front of its group, then the whole manager above the desktop
		var top: Node = window
		while top.get_parent() != null and top.get_parent().get_parent() != manager:
			top = top.get_parent()
		if top is Control:
			(top as Control).move_to_front()
		(manager as Control).move_to_front()
	else:
		var top: Node = window
		while top.get_parent() != null and top.get_parent() != manager.get_parent():
			top = top.get_parent()
		if top is Control:
			(top as Control).move_to_front()
		if manager.get_parent() == top.get_parent() and manager.get("_challenge") != null:
			(manager as Control).move_to_front()      # a pop-up challenge is busy: it stays on top

	var fail_screen: Control = manager.get("fail_screen")
	if fail_screen != null and fail_screen.visible and manager.get_parent() == fail_screen.get_parent():
		fail_screen.move_to_front()
