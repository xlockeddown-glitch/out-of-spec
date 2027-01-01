class_name CircusOpening
extends Node3D
## What "Opening Night" adds to the circus tank (slice 1035): the seats with their guests, the plank over the
## barrel, the player on the bar, and the evening itself. CircusTankRoom calls it once a frame.
## Nothing here is saved. The quest's row says what stands and what happened last.

## Numbers from here on in the room's list of shows are somebody's turn on the bar, one for each way it
## can end in OpeningNightQuest, and then the opening.
const TURN: int = 200
const OPENING: int = TURN + OpeningNightQuest.OPENING
const PLANK_AT := Vector3(-4.2, 0, 3.4)
const PLANK_M: float = 3.2
const BARREL_R: float = 0.3
const PLANK_THICK: float = 0.05
const PLANK_SOLID := Vector3(PLANK_M, 1.0, 0.6)
## Where Bruno is ringmaster, and his way there from the door over the edge of the ring.
const BRUNO_AT := Vector3(2.4, 0, 0.9)
const BRUNO_SOLID := Vector3(0.45, 1.6, 0.45)
const BRUNO_YAW: float = PI * 0.85
const DOOR_AT := Vector3(-9.0, 0, 2.27)
const TRIP_S: float = 0.9
const TRIP_RAD: float = 0.55
const TURNS_S: float = 0.6
## What the plank's and the catcher's views show. On a phone the keys cover more of the bar's ropes.
const LIES_AT := Vector3(-4.1, 0.55, 3.4)
const LIES_HEIGHT_M: float = 4.6
const LIES_PHONE_AT := Vector3(-4.1, 0.75, 3.4)
const LIES_PHONE_HEIGHT_M: float = 5.6
const CATCH_AT := Vector3(0, 5.6, -2.0)
const CATCH_HEIGHT_M: float = 13.0
const CATCH_PHONE_AT := Vector3(0, 7.0, -2.0)
const CATCH_PHONE_HEIGHT_M: float = 16.0
## How much room a walker needs who stood where something was just put down.
const ASIDE_M: float = Walker.RADIUS_M + 0.03

var room: CircusTankRoom
var seats := TankSeats.new()
## The turn that is shown now, a friend's or the player's own.
var turn: CatcherTurn
var plank: Node3D
var _barrel: Node3D
var _plank_solid: CollisionShape3D
var _bruno_solid: CollisionShape3D
var _rider: PlayerFigure
var _lying: PlayerFigure
var _was: Dictionary = {}
## Whose turn is shown, whether the guests watch, and whether she came down and they clapped yet.
var _who: String = ""
var _night: bool = false
var _landed: bool = false
var _clapped: bool = false
var _hidden: bool = false


static func row() -> Dictionary:
	return GameState.side_state[OpeningNightQuest.ID]


func build(in_room: CircusTankRoom) -> void:
	room = in_room
	name = "Opening"
	room.add_child(self)
	seats.build(room)
	_barrel = RoundKit.node(self, "Barrel", "circus_barrel", _draw_barrel, PLANK_AT)
	plank = RoundKit.node(self, "Plank", "circus_plank", _draw_plank, PLANK_AT + Vector3.UP * BARREL_R * 2.0)
	_plank_solid = room.hidden_solid(PLANK_SOLID, PLANK_AT + Vector3.UP * PLANK_SOLID.y * 0.5)
	_bruno_solid = room.hidden_solid(BRUNO_SOLID, BRUNO_AT + Vector3.UP * BRUNO_SOLID.y * 0.5)
	var press: String = Controls.prompt(&"interact")
	for bench: int in OpeningNightQuest.BENCHES:
		room._scene._click(TankSeats.AT[bench], "[%s] %s" % [press, OpeningNightQuest.line("mark")], _set_down.bind(bench), "circus:" + CircusTank.MARKS[bench], true)
	room._scene._click(PLANK_AT, "[%s] %s" % [press, OpeningNightQuest.line("plank_hint")], lie_down, "circus:plank", true)


## Whether the family's page is about this quest. It stays the one for good.
static func about() -> bool:
	return OpeningNightQuest.offered(GameState) or row().stage != ""


func forget() -> void:
	ends()
	_was = row().duplicate()
	_set_up()


## Everything that stands or doesn't at this stage.
func _set_up() -> void:
	var now: Dictionary = row()
	for bench: int in OpeningNightQuest.BENCHES:
		var here: bool = OpeningNightQuest.has_bench(now, bench)
		var fresh: bool = here and not seats.has(bench)
		seats.put(bench, here, now.stage == "seats")
		_switch(CircusTank.MARKS[bench], now.stage == "seats" and not here)
		if fresh:
			_make_way(TankSeats.AT[bench], TankSeats.SIZE)
	var lies: bool = now.stage == "plank"
	if lies and _plank_solid.disabled:
		_make_way(PLANK_AT, PLANK_SOLID)
	_barrel.visible = lies
	plank.visible = lies
	_plank_solid.disabled = not lies
	_switch("plank", lies)
	room._scene._hint_dirty = true


func _switch(spot: String, on: bool) -> void:
	var click: Clickable = room._scene._interactions["circus:" + spot][1]
	click.enabled = on
	click.collision_layer = 8 if on else 0


## Somebody who stands where something was just put down steps toward the net.
func _make_way(at: Vector3, size: Vector3) -> void:
	var walker: Node3D = room._scene.walker
	if walker == null:
		return
	var away: Vector3 = walker.position - at
	if absf(away.x) < size.x * 0.5 + ASIDE_M and absf(away.z) < size.z * 0.5 + ASIDE_M:
		walker.position.z = at.z - size.z * 0.5 - ASIDE_M


func changed() -> void:
	var was: Dictionary = _was
	var now: Dictionary = row()
	if was == now:
		return
	_was = now.duplicate()
	var benches: bool = was.stage == "seats" and was.value != now.value
	_set_up()
	if benches:
		room._sound(&"thump")
	var what: int = OpeningNightQuest.happened(now)
	# Every try counts up by one. The bow after the first show leaves the count where it was.
	if what == OpeningNightQuest.NOTHING or int(was.value) % OpeningNightQuest.SHOW == int(now.value) % OpeningNightQuest.SHOW:
		return
	var night: bool = OpeningNightQuest.is_due(was)
	var mine: bool = now.by == GameState.local_player_id
	if what == OpeningNightQuest.OPENING:
		if mine:
			room._close_page(OpeningNightQuest.ID)
			room._reading_s = 0.0
		room.play([OPENING], func() -> void:
			if mine:
				room.open(), {"who": now.by, "night": true})
	elif mine:
		return  # They hung there themselves.
	elif night or (what == OpeningNightQuest.CAUGHT and was.stage == "try"):
		_show_friend(now.by, what, night)
	else:
		room.tell(OpeningNightQuest.line(OpeningNightQuest.said(what)))


## A friend's turn. Only the newest one waits, because trying again takes less time than watching.
func _show_friend(who: String, what: int, night: bool) -> void:
	room._waiting = room._waiting.filter(func(next: Array) -> bool: return next[0][0] < TURN or next[0][0] == OPENING)
	room.play([TURN + what], func() -> void:
		room.tell(OpeningNightQuest.line(OpeningNightQuest.said(what))), {"who": who, "night": night})


# --- What the player does --------------------------------------------------------

func _set_down(bench: int) -> void:
	var answer: Variant = await FarmCommands.request(&"side_answer", [OpeningNightQuest.ID, -float(bench + 1)])
	if is_inside_tree():
		room.tell(WellUI.said_by(answer))


func lie_down() -> void:
	room._put_away()
	room._then = _hold_plank


func _hold_plank() -> void:
	room._hold(PlankWatch.new(), false)
	room._view_at = LIES_PHONE_AT if PhoneZoom.is_small() else LIES_AT
	room._view_height_m = LIES_PHONE_HEIGHT_M if PhoneZoom.is_small() else LIES_HEIGHT_M


func climb() -> void:
	room._hold(CatchWatch.new(), false)
	room._view_at = CATCH_PHONE_AT if PhoneZoom.is_small() else CATCH_AT
	room._view_height_m = CATCH_PHONE_HEIGHT_M if PhoneZoom.is_small() else CATCH_HEIGHT_M


func _begin_show() -> void:
	var answer: Variant = await FarmCommands.request(&"side_answer", [OpeningNightQuest.ID, -float(OpeningNightQuest.OPENING)])
	if is_inside_tree() and not (answer as Dictionary).get("ok", false):
		room.tell(WellUI.said_by(answer))


func page(now: Dictionary) -> Dictionary:
	var out: Dictionary = OpeningNightQuest.card(now)
	out.extra = {}
	if now.stage == "plank":
		out.extra[OpeningNightQuest.line("lie_down")] = _leads_to.bind(_hold_plank)
	elif OpeningNightQuest.may_catch(now):
		out.extra[OpeningNightQuest.line("climb" if OpeningNightQuest.is_due(now) or now.stage == "try" else "practice")] = _leads_to.bind(climb)
	elif OpeningNightQuest.is_due(now):
		out.extra[OpeningNightQuest.line("begin")] = _leads_to.bind(_begin_show)
	if now.stage == "done":
		out.extra[TenSwingsQuest.line("warm")] = room._take_watch
		out.extra[MindTheNetQuest.line("again")] = room._watch_again
	return out


func _leads_to(card: SideCardUI, then: Callable) -> void:
	card.queue_free()
	room._then = then


# --- Who hangs there -------------------------------------------------------------

## Starts a turn with `player_id` on the bar.
func hang(new_turn: CatcherTurn, player_id: String, night: bool) -> void:
	turn = new_turn
	_who = player_id
	_night = night
	_landed = false
	_clapped = false
	if _rider == null:
		_rider = PlayerFigure.new()
		room.stage.add_child(_rider)
	_rider.dress(player_id)
	room._beat_at = INF


## Gives Bruno his bar back, and everybody their place.
func ends() -> void:
	turn = null
	_friend_stands(true)
	_who = ""
	room.stage.take_catcher(null)
	room.stage.people["bruno"].visible = true
	if _lying != null:
		_lying.visible = false
	plank.rotation = Vector3.ZERO
	_hide_walker(false)


## The walker stands on the floor meanwhile, and that one person shouldn't be there twice.
func _hide_walker(on: bool) -> void:
	if on == _hidden:
		return
	_hidden = on
	room._scene.walker.model.visible = not on
	room._zaza.visible = not (on and turn != null) and room.act == null


## The same for a friend whose turn is shown.
func _friend_stands(on: bool) -> void:
	var friend: Node3D = room._scene.friends.get(_who)
	if friend != null:
		friend.visible = on


func bruno_is_down() -> bool:
	return turn != null or OpeningNightQuest.opened(row())


func tick(delta: float) -> void:
	if seats.seated() != _guests_stay():
		seats.seat(not seats.seated())
	if seats.tick(delta):
		room._sound(&"clap")
	if room.act != null:
		return
	_hide_walker(room.watch is PlankWatch or room.watch is CatchWatch)
	var down: bool = bruno_is_down()
	if down:
		room.stage.bruno_walks(BRUNO_AT, BRUNO_YAW)
	else:
		room.stage.bruno_climbs()
	if down and _bruno_solid.disabled:
		_make_way(BRUNO_AT, BRUNO_SOLID)
	_bruno_solid.disabled = not down


## Nobody sits down or goes home while somebody is on the bar, or before everybody has seen that turn. The
## row already says what comes after it.
func _guests_stay() -> bool:
	if room.watch is CatchWatch:
		return (room.watch as CatchWatch).night
	if room.act != null and room.act.shows[0] >= TURN:
		return _night
	for next: Array in room._waiting:
		if next[0][0] >= TURN:
			return next[2].night
	return OpeningNightQuest.has_guests(row())


## The player's own turn or their rest on the plank. Says whether the trapeze is taken.
func pose() -> bool:
	if room.watch is PlankWatch:
		if _lying == null:
			_lying = PlayerFigure.new()
			plank.add_child(_lying)
		_lying.visible = true
		_lying.dress(GameState.local_player_id)
		var watch: PlankWatch = room.watch
		plank.rotation.z = deg_to_rad(watch.tilt_deg)
		_lying.lie(Vector3(-watch.cm / 100.0, PLANK_THICK, 0))
	if turn == null:
		return false
	_pose_turn()
	return true


func _pose_turn() -> void:
	room.stage.show_turn(turn, _rider)
	if not _landed and turn.t >= turn.lands_s():
		_landed = true
		room._sound(&"thump")
		if _night and turn.kind() == OpeningNightQuest.CAUGHT:
			seats.clap(OpeningNightQuest.tune().clap_s)


# --- What everybody is shown -----------------------------------------------------

## Gets ready to show `show`, and says what is written above it. `of` says who did it and whether there
## are guests. Another friend may do something meanwhile, so that belongs to each show.
func begins(show: int, of: Dictionary) -> String:
	_night = of.night
	_landed = false
	_clapped = false
	if show == OPENING:
		var meets: float = FifteenSwingsQuest.tune().span_s
		room.lanterns.go(meets - OpeningNightQuest.tune().open_s, meets + OpeningNightQuest.tune().clap_s * 0.5, false)
		return OpeningNightQuest.line("lanterns_open")
	hang(CatcherTurn.replay(room.stage.ropes, show - TURN), of.who, of.night)
	return PlayerText.glue(OpeningNightQuest.line("friend_hangs", {"who": CoopUI.player_name(_who)}))


## After a show, or when it was skipped.
func over(show: int) -> void:
	if show == OPENING:
		room.lanterns.still()
	ends()


## When the lanterns meet, in the seconds of the opening.
static func meets_s() -> float:
	return LanternRow.HELD_S + OpeningNightQuest.tune().open_s


func length_s(show: int) -> float:
	var clap_s: float = OpeningNightQuest.tune().clap_s
	if show == OPENING:
		return meets_s() + clap_s
	return turn.whole_s() + (clap_s if _night and show == TURN + OpeningNightQuest.CAUGHT else 0.0)


## When Gus hits his drum after `t`.
func next_beat_s(show: int, t: float) -> float:
	if show == OPENING:
		return meets_s() if t < meets_s() else INF
	return turn.next_beat_s()


func pose_show(show: int, t: float) -> void:
	if show == OPENING:
		_pose_opening(t)
	else:
		turn.t = t
		_friend_stands(false)
		room.stage.bruno_walks(BRUNO_AT, BRUNO_YAW)
		_pose_turn()


## The lanterns swing together while Bruno comes in, trips over the edge of the ring, and is in his place
## when they meet.
func _pose_opening(t: float) -> void:
	var still: Dictionary[String, float] = {"bruno": 0.0}
	room.stage.rest(room._time, false, still)
	var bruno_s: float = OpeningNightQuest.tune().bruno_s
	var in_s: float = t - meets_s() + bruno_s
	room.stage.people["bruno"].visible = in_s > 0.0
	var walk_s: float = bruno_s - TURNS_S
	var k: float = clampf(in_s / walk_s, 0.0, 1.0)
	var way: Vector3 = BRUNO_AT - DOOR_AT
	var ahead: float = atan2(-way.x, -way.z)
	var trip: float = sin(PI * clampf((in_s - 0.1) / TRIP_S, 0.0, 1.0)) * TRIP_RAD
	var yaw: float = lerp_angle(ahead, BRUNO_YAW, smoothstep(walk_s, bruno_s, in_s))
	room.stage.bruno_walks(DOOR_AT + way * k, yaw, -trip, way.length() / walk_s if in_s > 0.0 and k < 1.0 else 0.0)
	if not _clapped and t >= meets_s():
		_clapped = true
		seats.clap(OpeningNightQuest.tune().clap_s)


# --- Drawing ---------------------------------------------------------------------

## A barrel on its side, across the plank, with its two iron hoops and a wedge against rolling at each end.
static func _draw_barrel(kit: RoundKit) -> void:
	var line: Array[Vector2] = []
	for step: int in 9:
		var k: float = step / 4.0 - 1.0
		line.append(Vector2(BARREL_R * (1.0 - 0.16 * k * k), k * 0.42))
	var staves: Array[Color] = [CatchStage.WOOD]
	kit.lathe(line, staves, Vector3.UP * BARREL_R, Vector3(90, 0, 0), 24)
	for side: float in [-1.0, 1.0]:
		kit.ring(BARREL_R * 0.955, 0.022, CatchStage.STEEL, Vector3(0, BARREL_R, side * 0.23), Vector3(90, 0, 0), 24)
		kit.can(BARREL_R * 0.78, BARREL_R * 0.78, 0.03, CatchStage.WOOD.darkened(0.2), Vector3(0, BARREL_R, side * 0.405 - 0.015), Vector3(90, 0, 0), 22)
		for wedge: float in [-1.0, 1.0]:
			kit.box(Vector3(0.16, 0.1, 0.12), CatchStage.RED, Vector3(wedge * 0.24, 0.05, side * 0.3), Vector3(0, 0, wedge * 24.0), 0.03, 0.03)


## The plank, with a mark every ten centimeters and a red one where the barrel is.
static func _draw_plank(kit: RoundKit) -> void:
	kit.box(Vector3(PLANK_M, PLANK_THICK, 0.5), CatchStage.WOOD.lightened(0.16), Vector3.UP * PLANK_THICK * 0.5, Vector3.ZERO, 0.06, 0.02)
	for tenth: int in range(-15, 16):
		var long: float = 0.09 if tenth % 5 == 0 else 0.05
		kit.box(Vector3(0.012, 0.012, long), CatchStage.RED if tenth == 0 else CatchStage.WOOD.darkened(0.45), Vector3(tenth * 0.1, PLANK_THICK, 0.24 - long * 0.5), Vector3.ZERO, 0.004, 0.004)
	kit.box(Vector3(0.05, PLANK_THICK + 0.014, 0.06), CatchStage.RED, Vector3(0, PLANK_THICK * 0.5, 0.235), Vector3.ZERO, 0.02, 0.015)
	for end: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, PLANK_THICK + 0.016, 0.515), CatchStage.STEEL, Vector3(end * (PLANK_M * 0.5 - 0.09), PLANK_THICK * 0.5, 0), Vector3.ZERO, 0.02, 0.015)
