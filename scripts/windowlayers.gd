class_name WindowLayers
extends RefCounted
# keeps the layers of the desktop in the right order.
# desktop apps (browser, readme, connect window) call WindowLayers.raise(self) when they open.
# the event manager (with the minigames, the notification pop-up, the tab pop-ups and the webcam challenge)
# always stays ABOVE every app window, and the fail screen stays above everything.

static func raise(window: Control) -> void:
	window.move_to_front()
	var manager := window.get_tree().get_first_node_in_group("event_manager")
	if manager == null or manager.get_parent() != window.get_parent():
		return
	manager.move_to_front()
	var fail_screen: Control = manager.get("fail_screen")
	if fail_screen != null and fail_screen.visible:
		fail_screen.move_to_front()
