extends "res://tests/coop_net.gd"

const Ping := preload("res://scripts/autoload/CoopPing.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Helper := preload("res://tests/test_planboard_kestrel_ui.gd")
const ME := "player_1"
const FRIEND := "player_2"
var helper := Helper.new()
var errors: Array[String] = []


func _check(ok: bool, reason: String) -> void:
	if not ok:
		errors.append(reason)


func _waves(session: Node) -> Ping:
	var pings := Ping.new()
	var farm: Node = session.commands.state
	farm.walkers_node = Walkers.new()
	pings.start(session, farm, farm.walkers_node)
	return pings


func _done(pings: Array[Ping], elapsed: float) -> String:
	GameClock.elapsed_days = elapsed
	for ping: Ping in pings:
		ping.walkers.free()
		ping.free()
	return _finish(", ".join(errors))


func test_solo_wave_nearest_in_front_and_daily_credit() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var ping := _waves(_session())
	var farm: Node = ping.farm
	var bram: Vector2 = farm.npc_pose("bram").at
	# At supper both are ahead. Then turn away from Bram toward Lin.
	ping.walkers.out[ME] = [bram.x, 0.0, bram.y + 2.0, 0.0, 0.0]
	_check(ping.ping("wave", Vector2.ZERO, 0) and ping.replies.keys() == ["bram"], "nearest")
	ping.ping("wave", Vector2.ZERO, 19999)
	_check(ping.replies.get("bram", {}).get("made") == 0, "early wave")
	ping._taken_at.clear()
	ping._asked_at = 0
	ping.ping("wave", Vector2.ZERO, 20000)
	_check(ping.replies.get("bram", {}).get("made") == 20000, "20 seconds")
	_check(NpcMoods.bond(farm, "bram", ME).friendship == 1, "one point today")
	ping.walkers.out[ME] = [bram.x + 1, 0.0, bram.y, -PI / 2, 0.0]
	ping.ping("wave", Vector2.ZERO, 40000)
	_check(ping.replies.has("lin") and ping.replies.bram.made == 20000, "behind")
	GameClock.elapsed_days += 1
	ping.walkers.out[ME] = [bram.x, 0.0, bram.y + 2, 0.0, 0.0]
	ping.ping("wave", Vector2.ZERO, 60000)
	_check(NpcMoods.bond(farm, "bram", ME).friendship == 2, "tomorrow")
	return _done([ping], elapsed)


class Lake extends Node:
	func opening() -> Node:
		return self


func test_no_wave_during_talk_scene_or_sleep() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var ping := _waves(_session())
	var at: Vector2 = ping.farm.npc_pose("bram").at
	ping.walkers.out[ME] = [at.x, 0.0, at.y + 2, 0.0, 0.0]
	_check(ping.farm.npc_conversation("bram", 1, 0, ME), "open talk")
	ping.ping("wave", Vector2.ZERO, 0)
	_check(ping.replies.is_empty(), "answered during talk")
	ping.farm.npc_conversation("bram", 1, -1, ME)
	var lake := Lake.new()
	helper._tree().root.add_child(lake)
	lake.add_to_group(PuckerLake.GROUP)
	ping.ping("wave", Vector2.ZERO, 20000)
	lake.free()
	_check(ping.replies.is_empty(), "answered during scene")
	GameClock.elapsed_days = 0.8
	ping.ping("wave", Vector2.ZERO, 40000)
	_check(ping.replies.is_empty(), "asleep")
	return _done([ping], elapsed)


func test_friends_see_the_same_wave() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var host := _host()
	var other := _guest(host)
	var a := _waves(host)
	var b := _waves(other)
	var at: Vector2 = a.farm.npc_pose("bram").at
	a.walkers.out[FRIEND] = [at.x, 0.0, at.y + 8.1, 0.0, 0.0]
	a._on_pinged(FRIEND, ["wave", 0.0, 0.0], -1000)
	_check(a.replies.is_empty(), "too far")
	a.walkers.out[FRIEND][2] = at.y + 7.9
	_check(b.ping("wave") and _until(func() -> bool: return b.replies.has("bram")), "guest reply")
	_check(a.replies.get("bram", {}).get("line") == b.replies.get("bram", {}).get("line"), "same line")
	_check(NpcMoods.bond(a.farm, "bram", FRIEND).friendship == 1 and NpcMoods.bond(a.farm, "bram", ME).friendship == 0, "owner")
	a.walkers.out[ME] = a.walkers.out[FRIEND]
	var made: int = a.replies.bram.made
	a.ping("wave", Vector2.ZERO, made + 1000)
	_check(a.replies.bram.made == made and NpcMoods.bond(a.farm, "bram", ME).friendship == 1, "shared pause")
	return _done([a, b], elapsed)
