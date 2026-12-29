extends CanvasLayer
## Farm, tunnels and dome scene swaps with a short fade. Autoloaded as
## `SceneSwitcher`. Tab (action "swap_scene") goes to the dome and back.

signal scene_swapped(path: String)
signal swap_finished

const FARM_SCENE: String = "res://scenes/main_farm.tscn"
const TITLE_SCENE: String = "res://scenes/title_menu.tscn"
const DOME_SCENE: String = "res://scenes/dome_interior.tscn"
const TUNNELS_SCENE: String = "res://scenes/basalt_tunnels.tscn"
const AQUIFER_SCENE: String = "res://scenes/flooded_aquifer.tscn"
const MINE_SCENE: String = "res://scenes/colony_mine.tscn"
const ICE_SCENE: String = "res://scenes/ice_caves.tscn"
const VALLES_SCENE: String = "res://scenes/valles_marineris.tscn"
const OLYMPUS_SCENE: String = "res://scenes/olympus_caves.tscn"
const POLAR_SCENE: String = "res://scenes/polar_caps.tscn"
const PHOBOS_SCENE: String = "res://scenes/phobos_hub.tscn"
const DEIMOS_SCENE: String = "res://scenes/deimos_hub.tscn"
const BELT_SCENE: String = "res://scenes/belt_hub.tscn"
const MOON_HUB_SCENE: String = "res://scenes/moon_hub.tscn"
const OWN_MOON_SCENE: String = "res://scenes/own_moon_hub.tscn"
const HULLABALOO_SCENE: String = "res://scenes/hullabaloo_hub.tscn"
## The moons' hubs, where the shuttle lands.
const HUB_SCENES: Array[String] = [PHOBOS_SCENE, DEIMOS_SCENE, BELT_SCENE, MOON_HUB_SCENE, OWN_MOON_SCENE, HULLABALOO_SCENE]
## The most real time a take-off may hold a swap back, however slow the frames [PLACEHOLDER].
const TAKE_OFF_CAP_S: float = 2.5
const FADE_SECONDS: float = 0.1  # each way; ~0.2 s total per the Week 2 board

## Where the dome's airlock leads: the farm or the tunnels, whichever was left.
var outside: String = FARM_SCENE

var _fade: ColorRect
var _busy: bool = false
## True while a guest waits for the host to acknowledge an airlock swap.
var _airlock_pending: bool = false
## The shuttle whose take-off a swap is waiting for, or null.
var _departing: ShuttleModel = null
## The shuttle that took off last and who is out of sight aboard it, until their screen is
## swapped or the swap comes to nothing.
var _departed: WeakRef = null
var _aboard: WeakRef = null
## True from a swap that is a shuttle flight (farm or dome to a hub, or a hub to the farm)
## until the scene it opens asks: that scene then shows the ship landing. A save opened at a
## hub, a hatch and every other way in leave it false.
var _flight_inbound: bool = false
## Bumped when an airlock wait is cancelled (e.g. leaving to title menu).
var _airlock_token: int = 0
## How long a guest waits for an airlock ack [PLACEHOLDER]; tests may lower it.
var airlock_timeout_s: float = ZonePresence.AIRLOCK_TIMEOUT_S


func _ready() -> void:
	layer = 100
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	GameState.shuttle_trips_changed.connect(reconcile_trip)
	scene_swapped.connect(func(_path: String) -> void: reconcile_trip())
	scene_swapped.connect(func(_path: String) -> void: swap_finished.emit())


## Any press skips the take-off, and does nothing else.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_departing) or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		_departing.finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()
		toggle_farm_dome()


func toggle_farm_dome() -> void:
	var current: Node = get_tree().current_scene
	if current != null and current.scene_file_path == TITLE_SCENE:
		return  # no farm is open yet
	if current != null and current.scene_file_path in [PHOBOS_SCENE, DEIMOS_SCENE, BELT_SCENE, BeltClaim.SCENE_PATH, MOON_HUB_SCENE, OWN_MOON_SCENE, HULLABALOO_SCENE, MoonCave.SCENE_PATH]:
		return  # the way home from a moon is the hub's return shuttle
	var on_dome: bool = current != null and current.scene_file_path == DOME_SCENE
	if on_dome:
		airlock_to(exit_path())
		return
	if current == null or current.scene_file_path == FARM_SCENE:
		var refusal: String = enter_dome()
		if refusal != "":
			GameState.phone_message.emit(refusal)
		return
	if CoopWalkers.away_from_own_rover():
		return  # only the rover goes anywhere
	airlock_to(DOME_SCENE)


## In at the dome's door from the farm: the keys, the phone's button and a click all come here.
## Returns "" or the line that says how far the door is.
func enter_dome() -> String:
	var door: Dictionary = GameState.dome_door_check(GameState.local_player_id)
	if door.ok:
		airlock_to(DOME_SCENE)
	return door.line


## Where the dome's airlock leads. The tunnels only while a rover is there for
## the player: one that was sent home, or let go, leaves the farm out the door.
func exit_path() -> String:
	if is_zone_scene(outside) and (GameState.rover_zone == "" or TunnelRecall.closed(GameClock.elapsed_days)):
		outside = FARM_SCENE
	elif is_zone_scene(outside):
		outside = scene_for_zone(GameState.rover_zone)
	return outside


## True if `path` is the hub scene of a zone the farm's rover goes into (the Lava
## Tubes' tunnels, the Flooded Aquifer): one that shows a depth below it.
static func is_zone_scene(path: String) -> bool:
	return path == TUNNELS_SCENE or path == AQUIFER_SCENE or path == MINE_SCENE or path == ICE_SCENE or path == VALLES_SCENE or path == OLYMPUS_SCENE or path == POLAR_SCENE


## The hub scene of the zone the rover is in: the Aquifer's, else the tunnels'.
static func scene_for_zone(zone: String) -> String:
	if zone == MineDepth.ZONE:
		return MINE_SCENE
	if zone == IceDepth.ZONE:
		return ICE_SCENE
	if zone == VallesDepth.ZONE:
		return VALLES_SCENE
	if zone == OlympusDepth.ZONE:
		return OLYMPUS_SCENE
	if zone == PolarDepth.ZONE:
		return POLAR_SCENE
	return AQUIFER_SCENE if zone == AquiferDepth.ZONE else TUNNELS_SCENE


## The zone whose hub scene `path` is (the Lava Tubes' for the tunnels scene).
static func _zone_of_scene(path: String) -> String:
	if path == AQUIFER_SCENE:
		return AquiferDepth.ZONE
	if path == ICE_SCENE:
		return IceDepth.ZONE
	if path == VALLES_SCENE:
		return VallesDepth.ZONE
	if path == OLYMPUS_SCENE:
		return OlympusDepth.ZONE
	if path == POLAR_SCENE:
		return PolarDepth.ZONE
	return MineDepth.ZONE if path == MINE_SCENE else ZoneDepth.ZONE


## True if `scene_path` is the dome and a console or airlock request is out:
## nothing leaves the dome until it is answered, whatever the way (Tab, the
## airlock, the phone).
func trip_holds_dome(scene_path: String) -> bool:
	return (FastTravel.pending or _airlock_pending) and scene_path == DOME_SCENE


## True while an airlock arrival request is waiting for the host's answer.
func is_airlock_pending() -> bool:
	return _airlock_pending


## The dome stays while a console trip waits on the host; the title menu is always reachable
## (STOP HOSTING, quitting), so a stuck wait cannot hold the player in the dome.
func swap_blocked(path: String, scene_path: String) -> bool:
	return path != TITLE_SCENE and trip_holds_dome(scene_path)


## A screen follows the word on its player's trip (a guest's synced shuttle_trips, the
## host's own), not the answer to its booking, which can be lost, and not only its own
## booking: someone else's can fly this player too (a party). On a trip but still at the
## farm or the dome, it goes to the moon's hub. The other way (a hub with no trip) is the
## hub's own doing, which asks the host first. Returns the scene it set out for, or "".
func reconcile_trip() -> String:
	var to: String = _trip_hub()
	if to != "":
		_follow_trip(to)
	return to


## The scene path the screen is at now; a test can set `fake_scene_path` to stand in for it.
var fake_scene_path: String = ""
## A test sets this to see where a trip would swap to instead of swapping.
var swap_hook: Callable


func _scene_path_now() -> String:
	if fake_scene_path != "":
		return fake_scene_path
	var current: Node = get_tree().current_scene
	return current.scene_file_path if current != null else ""


## The hub this player's trip says to be at, or "" when none applies now: not on a trip,
## not at the farm or dome (the title scene and every zone are left alone), or the trip
## is gone because the player left the session.
func _trip_hub() -> String:
	return Shuttle.hub_to_join(GameState.shuttle_trips.get(GameState.local_player_id), _scene_path_now())


## Goes to the trip's hub, after a swap in progress; then asks again, since the trip can
## have ended or the screen gone elsewhere (the title, a left session) while it waited.
func _follow_trip(to: String) -> void:
	var waited: bool = false
	while _busy:
		waited = true
		await swap_finished
	if waited:
		to = _trip_hub()
	if to == "" or _scene_path_now() == to:
		return
	if swap_hook.is_valid():
		swap_hook.call(to)
		return
	to = await _shuttle_away(to)
	if to != "":
		swap_to(to)


## Like swap_to, but after a swap in progress instead of not at all; nothing if that swap
## (or an earlier go_to) already brought this screen to `path`, so two asks load it once.
## `on_failure` is called when the swap itself is refused or fails, as in swap_to.
func go_to(path: String, on_failure: Callable = Callable()) -> void:
	while _busy:
		await swap_finished
	var current: Node = get_tree().current_scene
	if current != null and current.scene_file_path == path:
		return
	path = await _shuttle_away(path)
	if path != "":
		_commit_swap(path, on_failure)


## Before a swap from the farm to a hub, the shuttle on the farm's pad takes off. Returns the
## scene to go to then, or "" when there is nothing left to go to: another ask's take-off is
## under way and ends in the swap, the screen went elsewhere meanwhile, or the trip was taken
## away. Any other swap, and a farm with no shuttle, gets its `path` back at once.
func _shuttle_away(path: String) -> String:
	if swap_hook.is_valid() or fake_scene_path != "" or not path in HUB_SCENES or _scene_path_now() != FARM_SCENE:
		return path
	if _departing != null:
		return ""
	var pad := get_tree().get_first_node_in_group(PadShuttle.GROUP) as PadShuttle
	if pad == null:
		return path
	# A guest's go_to can come before their trip does: only a trip seen can be taken away.
	var had_trip: bool = _trip_hub() != ""
	var rider: Node3D = pad.rider()
	if not await fly_out(pad.ship, rider):
		return ""
	var to: String = _trip_hub()
	if to == "" and had_trip:
		_let_off()
		return ""
	return to if to != "" else path


## Plays `ship`'s take-off, with `rider` (who is aboard) out of sight and held still. Returns
## when it is over: played out, skipped by a press, or out of time. True if the swap it was
## for should go on, false if another swap or a scene change overtook it. It never holds
## `_busy`, so the title and the airlock are not kept waiting.
func fly_out(ship: ShuttleModel, rider: Node3D) -> bool:
	if _departing != null:
		return false
	if ship == null or _busy:
		return true  # no show; the swap itself waits its turn
	ship.take_off()
	_departed = weakref(ship)
	if not ship.is_flying():
		return true
	_departing = ship
	_hold(rider, true)
	var stop_at: int = Time.get_ticks_msec() + int(TAKE_OFF_CAP_S * 1000.0)
	while is_instance_valid(ship) and ship.is_inside_tree() and ship.is_flying() and not _busy and Time.get_ticks_msec() < stop_at:
		await get_tree().process_frame
	_departing = null
	if is_instance_valid(ship) and ship.is_inside_tree() and not _busy:
		ship.finish()
		return true
	_hold(rider, false)
	return false


## `rider` is untyped because it may have been freed during the flight (the host takes a
## traveller's walker away), which a typed argument refuses.
func _hold(rider: Variant, held: bool) -> void:
	_aboard = null
	if is_instance_valid(rider):
		if held:
			_aboard = weakref(rider)
		rider.visible = not held
		rider.process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT


## The swap a take-off was for came to nothing: the shuttle comes back, and whoever is still
## aboard gets off.
func _let_off() -> void:
	var ship := (_departed.get_ref() if _departed != null else null) as ShuttleModel
	_departed = null
	if ship != null and ship.is_away():
		ship.land()
	if _aboard != null:
		_hold(_aboard.get_ref(), false)


## Whether a swap between these two scenes is a flight, shown by a landing at its end.
static func is_flight(from: String, to: String) -> bool:
	return to in HUB_SCENES if from in [FARM_SCENE, DOME_SCENE] else from in HUB_SCENES and to == FARM_SCENE


## Whether the scene now opening was flown to, once: the scene that asks shows the landing.
func take_flight_inbound() -> bool:
	var inbound: bool = _flight_inbound
	_flight_inbound = false
	return inbound


## Intentionally rebuilds a scene even when its path is already current.
func reload_to(path: String, on_failure: Callable = Callable()) -> void:
	while _busy:
		await swap_finished
	_commit_swap(path, on_failure)


## True while a swap is in progress (a second one is ignored).
func is_busy() -> bool:
	return _busy


## True while a swap is running or on its way (busy, an airlock answer or a trip awaited, the
## shuttle taking off), so a caller's safety net does not undo a way out that is only slow.
func swap_pending() -> bool:
	return _busy or _airlock_pending or FastTravel.pending or _departing != null


## Host-acknowledged airlock swap to `path`. On solo/host this acknowledges
## synchronously and starts the fade immediately; on a guest it asks the host
## first, so the host records the guest in transit before the fade begins. A
## refusal or timeout leaves the guest where they were with a phone line.
func airlock_to(path: String) -> void:
	if _busy or _airlock_pending:
		return
	var current_path: String = _scene_path_now()
	if swap_blocked(path, current_path):
		return
	var at: Array = ZonePresence.for_scene(path)
	if at.is_empty():
		_commit_swap(path)
		return
	var place: String = str(at[0])
	if not FarmCommands.guest:
		var sync_problem: String = ZonePresence.request_airlock_sync(place)
		if sync_problem != "":
			GameState.phone_message.emit("AIRLOCK: " + sync_problem)
			return
		_commit_swap(path)
		return
	_airlock_pending = true
	var token: int = _airlock_token
	var problem: String = await ZonePresence.request_airlock(place, get_tree(), airlock_timeout_s)
	if token != _airlock_token:
		return
	_airlock_pending = false
	if _scene_path_now() != current_path:
		return
	if problem != "":
		GameState.phone_message.emit("AIRLOCK: " + problem)
		if problem == ZonePresence.NO_ANSWER:
			# The host may have taken it and the answer is late: it would then hold this
			# player in transit to a place they never went. Say where they still are.
			ZonePresence.forget_acknowledged()
			CoopScenes.report_scene(current_path)
		reconcile_trip()
		return
	_commit_swap(path)


func _commit_swap(path: String, on_failure: Callable = Callable()) -> void:
	if swap_hook.is_valid():
		swap_hook.call(path)
	else:
		swap_to(path, on_failure)


func _change_scene(path: String) -> Error:
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneSwitcher: could not load %s (error %d)." % [path, err])
	return err


func swap_to(path: String, on_failure: Callable = Callable()) -> void:
	var from := _scene_path_now()
	if _busy or swap_blocked(path, from):
		if not _busy and _departing == null:  # a take-off still under way is for another swap
			_let_off()
		if on_failure.is_valid():
			on_failure.call()
		return
	_busy = true
	var previous_outside := outside
	var previous_depth := ZoneDepth.local_depth
	var previous_layout := ZoneDepth.local_layout
	var previous_zone := ZoneDepth.local_zone
	var me := GameState.local_player_id
	var place := GameState.place_of(me)
	var depth := GameState.depth_of(me)
	if path == TITLE_SCENE:
		FastTravel.pending = false  # leaving the farm: no answer is waited for
		_airlock_pending = false
		_airlock_token += 1
	if not is_zone_scene(path):
		# Anywhere but a zone, no screen is below it.
		ZoneDepth.set_local(0, {})
	else:
		# A zone shows the depth the one rover is at.
		ZoneDepth.follow(GameState.rover_depth, GameState.world_seed, GameClock.get_day_index(), _zone_of_scene(path), GameState.basalt_cleared)
	_flight_inbound = is_flight(from, path)
	_note_outside(path)
	note_arrival(path)
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", 1.0, FADE_SECONDS)
	await tween.finished
	var err := _change_scene(path)
	if err != OK:
		outside = previous_outside
		ZoneDepth.set_local(previous_depth, previous_layout, previous_zone)
		if FarmCommands.guest:
			# Even an unchanged place must clear the host's airlock transit.
			# Keep a report in flight so it sends the correction next.
			if not ZonePresence._sending:
				ZonePresence.forget_acknowledged()
			CoopScenes.report_scene(from)
		else:
			GameState._in_transit.erase(me)
			GameState._set_place(me, place, depth)
		_flight_inbound = false
		_let_off()
	# change_scene_to_file swaps at the end of the frame; wait for it.
	await get_tree().process_frame
	await get_tree().process_frame
	tween = create_tween()
	tween.tween_property(_fade, "color:a", 0.0, FADE_SECONDS)
	await tween.finished
	_busy = false
	if err != OK:
		if on_failure.is_valid():
			on_failure.call()
		swap_finished.emit()
		return
	scene_swapped.emit(path)


## The player is in a zone from the moment the swap into it is committed, not when
## its scene has loaded: nothing the host decides in the fade (a console arrival, a
## rescue) may treat them as still at home. The host sets it directly; a guest tells
## the host now, as the console path does (the report after the swap says it again,
## and a place the host already has is not sent twice). Any other place is reported
## when the swap is done.
func note_arrival(path: String) -> void:
	var at: Array = ZonePresence.for_scene(path)
	if at.is_empty() or at[0] in [ZonePresence.FARM, ZonePresence.DOME]:
		return
	if FarmCommands.guest:
		CoopScenes.report_scene(path)
	else:
		GameState._set_place(GameState.local_player_id, str(at[0]), int(at[1]))


func _note_outside(path: String) -> void:
	if is_zone_scene(path):
		outside = path
	elif path != DOME_SCENE:
		outside = FARM_SCENE
