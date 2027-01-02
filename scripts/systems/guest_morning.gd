class_name GuestMorning
extends RefCounted
## Refreshes a local view when the guest clock shows a different day.


static func watch(node: Node, on_new_day: Callable) -> void:
	var shown: Array[int] = [GameClock.get_day_index()]
	var look := func() -> void:
		var today: int = GameClock.get_day_index()
		if today == shown[0]:
			return
		shown[0] = today
		on_new_day.call()
	GameClock.guest_time_shown.connect(look)
	var stop := func() -> void: GameClock.guest_time_shown.disconnect(look)
	node.tree_exiting.connect(stop, CONNECT_ONE_SHOT)
