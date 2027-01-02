class_name PhobosHub
extends Node3D
## The Phobos hub (docs/design/zones.md section 13, step 17, first half): a small
## dark grey cratered deck under a black sky with Mars large on the horizon, the
## parked shuttle, a station module, the return-shuttle console, the notice board and
## a shut service-tunnel hatch. On foot only, in the moon's low gravity. Every
## shape, colour and line is a [PLACEHOLDER]; there are no art files, only boxes.
##
## The escapee hook (zones section 10): the board's station log says stock escaped
## into the warm service tunnels, and a shed skin by a torn grille can be inspected.
## The hatch leads down to `PhobosServiceTunnel`, where Banded Regolith Runner strays
## can be caught for Odalys's `strays` quest; a second hatch at the tunnel's far end
## leads to `PhobosDeep` (`PhobosDepth` finds and the Larder wing).
##
## The way home: the console asks the host for `shuttle_home`; the trip's end, from
## the host's clock, takes the traveller home as well. Both end the trip, and this
## scene sees that (`shuttle_trips_changed`) and opens the farm again.

## How near the walker must be to use the console, the board or the hatch [PLACEHOLDER].
const REACH_M: float = 9.0
## Where the walker arrives, by the shuttle.
const ARRIVE_AT := Vector3(-2.0, 0.0, 7.0)
## Offset from the hatch when climbing back up from the service tunnel [PLACEHOLDER].
const HATCH_ARRIVE_OFFSET := Vector3(-2.0, 0.0, 0.0)
## Set by PhobosServiceTunnel when climbing back up the ladder.
static var arrive_at_hatch: bool = false
## A trip not seen this long after the scene opened is taken as gone, so a screen that
## never got it is not stranded [PLACEHOLDER].
const GRACE_S: float = 3.0
const TOAST_SECONDS: float = 4.0
## Two things this close to equally far away count as equally far for the controller's button. [PLACEHOLDER]
const SAME_M: float = 0.05
## The moon this hub is.
const MOON: String = Shuttle.PHOBOS

# Hub prompt verbs [PLACEHOLDER].
const VERB_FLY_HOME: String = "Fly home"
const VERB_READ: String = "Read"
## The old research desk (slice 261): what it shows on hover, and the last entry of its log.
const DESK_HINT: String = "Old research desk"
const DESK_LOG: String = "Station log, last entry: The tunnel grille is holding, but the count in the warm tunnel is higher than the sheet says, and tonight I am going to"
const VERB_DOWN: String = "Go down"
const VERB_LOOK: String = "Look"
## The signs over what can be used here, in the words of its hint. [PLACEHOLDER]
const SIGN_BOARD: String = "NOTICE BOARD"
const SIGN_DESK: String = "RESEARCH DESK"
const SIGN_HATCH: String = "SERVICE TUNNEL"
const SIGN_SLAB: String = "PRACTICE SLAB"
const SIGN_LAB: String = "INSTRUMENT ROOM"
const LAB_DOOR := Vector3(2.0, 1.4, -10.45)
const VERB_CAMP: String = "Camp"
const VERB_SLEEP: String = "Sleep"
const VERB_GET_UP: String = "Get up"

## Where the parts stand: name -> position.
const SPOTS: Dictionary[String, Vector3] = {
	"Console": Vector3(-6.0, 0.0, 3.0),
	"Board": Vector3(-3.0, 0.0, -8.6),
	"HookSign": Vector3(9.5, 0.0, -8.6),
	"Hatch": Vector3(14.0, 0.0, -2.0),
	"Desk": Vector3(5.0, 0.0, -4.5),
}
## The animal one meets at each of those two stations, and where.
const ANIMALS_AT: Dictionary[String, Vector3] = {
	Shuttle.PHOBOS: Vector3(7.8, 0, 7.8),
	Shuttle.DEIMOS: Vector3(-2.5, 0, 13.0),
}
## No stones this close to it [PLACEHOLDER].
const ANIMAL_ROOM_M: float = 3.0

var walker: PhobosWalker
var camera: IsoCamera
var shuttle: ShuttleModel
var console_click: Clickable
var board_click: Clickable
var _board_job: FarBenchQuest
var hatch_click: Clickable
var rope_click: Clickable
var slab_click: Clickable
var lab_click: Clickable
var hook_click: Inspectable
var desk_click: Clickable
## The day's small finds on Phobos and Deimos (MoonFindField). Null on every other ground that is built on this class.
var finds: MoonFindField
## Somebody to talk to on some days (slices 1054 and 1081).
var chance_person: ChancePerson
## The animal one can meet out here on Phobos or Deimos (slice 1085).
var animal: MoonAnimal
## The second one there (slice 1216): the hamster, or the raccoon. Null on every other ground.
var station_animal: MoonAnimal

var _hint: Label
var _clock: Label
var _pad_pointer: DomePadPointer
var _verb_prompt: VerbPrompt
var _verb_checks: Dictionary[Clickable, Callable] = {}
## The targets with a verb and no check of their own.
var _looks: Array[Clickable] = []
var _toast_left: float = 0.0
var _tips: TipReturn = TipReturn.new()
var _seen_trip: bool = false
var _since_s: float = 0.0
var _leaving: bool = false
## A way down is being asked of the host (DeimosHub): no other way out until it answers.
var _entering_deep: bool = false
var _busy: bool = false
var _asking: bool = false
## Where the way home goes; only tests set it (the real swap would change the scene).
var change_scene: Callable = Callable()


func _ready() -> void:
	get_viewport().physics_object_picking = true
	_build_world()
	_build_walker()
	_build_hud()
	if _moon() in FarTalks.PLACES:
		chance_person = ChancePerson.new(_moon())
		add_child(chance_person)
	_add_animal()
	# Used up even with no pad to land on (a belt claim and a moon's cave are built on this
	# scene), so no later hub shows a landing for it.
	var inbound: bool = SceneSwitcher.take_flight_inbound()
	if shuttle != null:
		shuttle.follow = walker
		if inbound:
			shuttle.land()  # only a show: the walker is out and free at once
	GameState.shuttle_trips_changed.connect(_on_trips_changed)
	GameState.phone_message.connect(_toast)
	_seen_trip = _has_trip()
	add_child(PlaceSounds.build(self))


func _process(delta: float) -> void:
	var pad_pick: Clickable = null
	var nearest: Clickable = null
	var on_pad: bool = Controls.shown_pad()
	if _pad_pointer != null:
		_pad_pointer.sync_state()
		if _walking():
			_pad_pointer.clear_selection()
		pad_pick = _pad_pointer.active_selection()
		if pad_pick == null:
			nearest = _nearest_pick() if on_pad else _key_pick()
		_update_verb_prompt(nearest if pad_pick == null else pad_pick)
	_clock.text = "%s   %s CR   %s" % [GameClock.format_now(), SP811.integer(GameState.credits), _title()]
	if _toast_left > 0.0:
		_toast_left -= delta
	else:
		var back: String = _tips.due()  # a toast cut a hint short: it comes back once
		if back != "":
			_toast(back)
		else:
			var hovered: Clickable = pad_pick if pad_pick != null or on_pad else Clickable.hovered
			_hint.text = hovered.hint if hovered != null and hovered.hint != "" else _idle_hint()
			if nearest != null:
				_hint.text = _near_hint(nearest)
			elif hovered == null and _playing_animal() != null:
				_hint.text = _playing_animal().words().name  # there is nothing to press until it is ready
	if not _seen_trip and not _asking and not SceneSwitcher.swap_pending():
		_since_s += delta
		if _since_s > GRACE_S:
			_trip_not_seen()


func _update_verb_prompt(pick: Clickable) -> void:
	var shown := func() -> Clickable: return pick if pick != null and _can_prompt(pick) else null
	if get_viewport().get_camera_3d() == null or (_without_mouse(shown) if Controls.shown_pad() else shown.call()) == null:
		_verb_prompt.clear()
		return
	# Only the instrument room's own sign stands where its prompt goes. A person keeps their name.
	_verb_prompt.label_camera = camera if pick == lab_click else null
	_verb_prompt.point_at(_pad_pointer.screen_point(pick), pick.verb)


func _can_prompt(pick: Clickable) -> bool:
	if _leaving or pick.verb.is_empty():
		return false
	var check: Callable = _verb_checks.get(pick, Callable())
	return not check.is_valid() or bool(check.call())


## The line at the bottom while there is nothing else to say.
func _idle_hint() -> String:
	return PhobosWalker.hint_text()


## The line at the bottom for what the key or button would use now. On a controller that can be anything here, and
## most of it has a sentence of its own to say.
func _near_hint(pick: Clickable) -> String:
	if Controls.shown_pad() and pick.hint != pick.verb and pick != _without_mouse(_key_pick):
		return pick.hint if pick.hint != "" else _idle_hint()
	return "%s: press %s." % [pick.hint, Controls.prompt(&"interact")]


# --- On a controller -------------------------------------------------------------

## Where the player is.
func _here() -> Vector3:
	return walker.global_position


## Whether the player walks now, which lets go of what the D-pad picked.
func _walking() -> bool:
	return Pads.walk_axes() != Vector2.ZERO and not _pad_pointer.is_paused() and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and (walker == null or not walker.asleep)


static func _from_pad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


## What the button uses while the D-pad has picked nothing: the nearest thing in reach.
func _nearest_pick() -> Clickable:
	if _leaving or RoverController.input_blocked or PlaytestNotes.is_typing() or VerbPrompt.screen_held(get_tree()):
		return null
	return _without_mouse(_find_nearest)


## Asks `what` as if the mouse lay on nothing: one that lies still has no say while the controller is in use.
func _without_mouse(what: Callable) -> Clickable:
	var under_mouse: Clickable = Clickable.hovered
	Clickable.hovered = null
	var pick: Clickable = what.call()
	Clickable.hovered = under_mouse
	return pick


func _find_nearest() -> Clickable:
	var best: Clickable = _only_pick()
	if best != null:
		return best
	if _playing_animal() != null:
		return _playing_animal().pick()
	best = _nearby_pick()
	var near_m: float = _flat_m(best) if best != null else INF
	for known: Variant in _verb_checks.keys() + _looks:
		if not is_instance_valid(known):
			continue
		var click: Clickable = known
		if not click.enabled or not click.is_visible_in_tree() or not _counts_as_near(click):
			continue
		var away_m: float = _flat_m(click)
		# Of two things as far away the first one made stays: no flicker between them.
		if away_m < near_m - SAME_M and (away_m <= REACH_M or not click in _looks) and _can_prompt(click):
			best = click
			near_m = away_m
	return best


func _flat_m(click: Clickable) -> float:
	var off: Vector3 = click.global_position - _here()
	return Vector2(off.x, off.z).length()


## The one thing the button is for now, however near something else is (getting up from the camp bed).
func _only_pick() -> Clickable:
	return null


## The animal this player has begun something with. Until that is over, the button and the key are for it alone: a
## second press while it gets ready must not open the hatch next to it.
func _playing_animal() -> MoonAnimal:
	for one: MoonAnimal in [animal, station_animal]:
		if one != null and one.holds_key():
			return one
	return null


## What the key works on now.
func _key_pick() -> Clickable:
	if _playing_animal() != null:
		return _playing_animal().pick()
	var pick := _nearby_pick()
	# The instrument room's reach includes the board. Leave its key at the door.
	if _board_job != null and GameState.quest_state.has(_board_job.id) and _only_pick() == null \
			and Clickable.hovered in [null, board_click] and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and distance_to("Board") <= WalkArea.REACH_M \
			and (pick == null or distance_to("Board") < _flat_m(pick) - SAME_M):
		return board_click
	return pick


## Whether the button may use it only because it is near. What it may not is still there for the D-pad.
func _counts_as_near(_click: Clickable) -> bool:
	return true


## For targets about to be freed: everything under `root` is forgotten.
func _forget(root: Node) -> void:
	for node: Node in [root] + root.find_children("*", "Clickable", true, false):
		if node is Clickable:
			_verb_checks.erase(node)
			_looks.erase(node)


func _rope_in_reach() -> bool:
	return rope_click != null and (Clickable.hovered == null or Clickable.hovered == rope_click) \
			and not RoverController.input_blocked and not PlaytestNotes.is_typing() and _can_prompt(rope_click)


func _nearby_pick() -> Clickable:
	var someone: Clickable = chance_person.pick() if chance_person != null else null
	var beast: MoonAnimal = _nearest_animal()
	if beast != null:
		# With somebody standing close by as well, the key is for whoever is nearer.
		return someone if someone != null and chance_person._off(walker.global_position) < beast.distance() else beast.pick()
	if _rope_in_reach():
		return rope_click
	# A find is only ever within a few steps, and the slab within nine, so the find goes first.
	var find: Clickable = finds.pick() if finds != null else null
	if find != null:
		return find
	if slab_click != null and Clickable.hovered in [null, slab_click] and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) and slab_near():
		return slab_click
	if Clickable.hovered in [null, lab_click] and not RoverController.input_blocked and not PlaytestNotes.is_typing() \
			and not QuestsUI.other_panel_open(get_tree()) and lab_near():
		return lab_click
	return someone


## Of the two animals here, the nearer one the key could begin with now.
func _nearest_animal() -> MoonAnimal:
	var best: MoonAnimal = null
	for one: MoonAnimal in [animal, station_animal]:
		if one != null and one.pick() != null and (best == null or one.distance() < best.distance()):
			best = one
	return best


## The water bear. Deimos has the crab in its crate.
func _add_animal() -> void:
	if _moon() == MOON:
		animal = WaterBear.new(self, "water_bear", WaterBear.AT)
		animal.settle(WaterBear.BOX)


func slab_near() -> bool:
	return slab_click != null and not _busy and not _leaving and not _entering_deep and _has_trip() \
			and not SceneSwitcher.swap_pending() and not CoopWalkers.is_riding(GameState.local_player_id) \
			and PracticeSlab.in_reach(walker.global_position)


func _open_slab() -> void:
	if QuestsUI.other_panel_open(get_tree()) or RoverController.input_blocked:
		return
	if slab_near():
		get_node("UI").add_child(SlabUI.new(self))
	else:
		_toast(Shuttle.text("hub_too_far"))


## At the door of the instrument room (LabVisits). The host asks the same of its own record.
func lab_near() -> bool:
	return lab_click != null and not _busy and not _leaving and not _entering_deep and _has_trip() \
			and not SceneSwitcher.swap_pending() and not CoopWalkers.is_riding(GameState.local_player_id) \
			and Vector2(walker.global_position.x - LAB_DOOR.x, walker.global_position.z - LAB_DOOR.z).length() <= LabVisits.place(MOON).reach


func _open_lab() -> void:
	if QuestsUI.other_panel_open(get_tree()) or RoverController.input_blocked:
		return
	if not lab_near():
		_toast(Shuttle.text("hub_too_far"))
	elif not LabVisitUI.open_for(self, MOON):
		_toast(LabVisits.place(MOON).door_look)


## Sends a finished climb for the slab screen. A refusal that comes after the
## screen has closed still reaches the player in the usual short message.
func slab_request(screen: Object, day: int, which: int, text: String) -> String:
	var reply: String = await FarmCommands.request(&"climb_slab", [day, which, text])
	var unsure: bool = reply in [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, ZonePresence.NO_ANSWER]
	if reply != "" and reply != PracticeSlab.ALREADY and not unsure \
			and (not is_instance_valid(screen) or screen.is_queued_for_deletion()):
		_toast("Climb wasn't saved. " + reply)
	return reply


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if _pad_pointer != null:
		_pad_pointer.handle_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if _pad_pointer == null or event.is_action_pressed(&"moon_tether"):
		return
	# Only the advertised interact action accepts a pick. Space still jumps.
	if event.is_action_pressed(&"ui_accept") and not event.is_action_pressed(&"interact"):
		return
	if event.is_action_pressed(&"interact") and _pad_pointer.active_selection() == null \
			and not QuestsUI.other_panel_open(get_tree()):
		var pick := _nearest_pick() if _from_pad(event) else _key_pick()
		if pick != null:
			get_viewport().set_input_as_handled()
			pick.activate()
			return
	_pad_pointer.handle_unhandled_input(event)


## What differs between the moons' hubs: which moon, the title line, where the parts stand
## and what the board says. DeimosHub overrides these (and _build_world).
func _moon() -> String:
	return MOON


func _title() -> String:
	return Shuttle.text("hub_title")


func _spots() -> Dictionary[String, Vector3]:
	return SPOTS


func _board_text() -> String:
	return "\n".join([Shuttle.text("hub_board_log")] + _board_lines())


## What every moon's board says under its own notice, read fresh each time: this place's
## quests (data/quests.json, `zone`), each with its next step, then the line of the day.
## Reading only, and a guest's copy of the farm says the same as the host's.
func _board_lines() -> Array[String]:
	var own: Dictionary = GameState.player_quest_state.get(GameState.local_player_id, {})
	var out: Array[String] = NoticeBoard.lines(QuestEngine.quests(), GameState.quest_state, own, "zone", _moon())
	var said: String = board_news(_news_key(), _moon(), GameState.world_seed, GameClock.get_day_index())
	if said != "":
		out.append(Shuttle.text("hub_board_today") % said)
	return out


## The line of the day on a moon's board, by the farm's seed, the day and the moon: gossip,
## never a task, and never the line of the day before.
static func board_news(key: String, moon: String, world_seed: int, day: int) -> String:
	var all: Variant = DataManager.get_value(Shuttle.TABLE, Shuttle.PATH + key, [])
	if not all is Array or (all as Array).is_empty():
		return ""
	var start: int = QuestEngine.daily_roll(world_seed, 0, moon) % all.size()
	return str(all[(start + day) % all.size()])


func _news_key() -> String:
	return "phobos_board_news"


## The words on the console's screen and under the cursor. BeltHub says its own (its console
## calls a recovery flight, not the return shuttle).
func _console_label() -> String:
	return "RETURN SHUTTLE"


func _console_verb() -> String:
	return VERB_FLY_HOME


func _can_prompt_console() -> bool:
	return not _busy and not _entering_deep and _has_trip() and _in_reach("Console")


func _console_hint() -> String:
	return Shuttle.text("hub_hint_console")


## What the board panel shows, painted once: short and unchanging. The toast says
## `_board_text()`, which may carry things that change (a shuttle window).
func _board_painted() -> String:
	return Shuttle.text("hub_board_log")


## True while the host has this player on a trip to THIS moon.
func _has_trip() -> bool:
	var trip: Variant = GameState.shuttle_trips.get(GameState.local_player_id)
	return trip is Dictionary and str((trip as Dictionary).get("moon", "")) == _moon()


func _on_trips_changed() -> void:
	if _has_trip():
		_seen_trip = true
	elif _seen_trip:
		_go_home()


## The trip is over (the console, the clock, the 02:00 straggler sweep): the farm opens,
## where the host has put this player beside the landing pad's terminal. The trip has already
## ended, so the take-off in front of it is only a show, and any press skips it.
func _go_home() -> void:
	if _leaving:
		return
	_leaving = true
	if change_scene.is_valid():
		change_scene.call(SceneSwitcher.FARM_SCENE)
		return
	var flown: bool = await SceneSwitcher.fly_out(shuttle, walker)
	if not is_inside_tree():
		return  # another swap took this scene away meanwhile
	if flown:
		SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE, _still_here)
	else:
		_still_here()


## The way home came to nothing: another swap overtook the take-off, or the farm did not open.
## If that other swap takes the player elsewhere, this scene is gone and that place sends them
## home. If they are still here after another grace, `_trip_not_seen` does.
func _still_here() -> void:
	_leaving = false
	_seen_trip = _has_trip()
	_since_s = 0.0


## No trip has come for this player in GRACE_S. On the host that is final: the trip is
## theirs and there is none. A guest may only have a late send, so the host is asked
## (report_place for this moon is accepted exactly while the host has them on a trip,
## and changes nothing): "not away" brings them home; any other answer (they are away,
## or the host did not answer) keeps them here for another grace, and the synced trip
## then comes, or the host's word at the next ask does.
func _trip_not_seen() -> void:
	if not FarmCommands.guest:
		_go_home()
		return
	_asking = true
	var problem: Variant = await FarmCommands.request(&"report_place", [_moon(), 0])
	_asking = false
	_since_s = 0.0
	if not is_inside_tree() or _has_trip():
		return
	if str(problem) == Shuttle.text("not_away_text"):
		_go_home()


# --- Build ----------------------------------------------------------------------

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MoonLook.PHOBOS_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MoonLook.PHOBOS_AMBIENT
	env.ambient_light_energy = 0.8
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	# The deck: one flat slab to stand on, with shallow cratered basins and outer ridges.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Deck"
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(90.0, 1.0, 90.0)
	floor_shape.shape = slab
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(_unseen(_part("DeckPlate", Vector3(0.0, -0.05, 0.0), Vector3(72.0, 0.1, 72.0), MoonLook.PHOBOS_DECK)))
	var pits: Array[Vector3] = MoonPlans.craters(MOON, GameState.world_seed)
	MoonGround.add(self, MoonGround.PHOBOS, pits)
	for i: int in pits.size():
		MoonLook.add_crater(self, Vector3(pits[i].x, 0.0, pits[i].y), pits[i].z, MoonLook.PHOBOS_CRATER, MoonLook.PHOBOS_RIM, 11 + i)
	MoonLook.add_outer_rocks(self, 101, MoonLook.PHOBOS_BOULDER, MoonLook.PHOBOS_RIM, false)
	MoonLook.add_lander_pad(self, Vector3(-14.0, 0.0, 1.0), false, MoonLook.PHOBOS_PAD)
	MoonLook.add_pad_edge_lights(self, Vector3(-14.0, 0.0, 1.0), false)
	# Mars: a big flat-shaded sphere low on the horizon, behind the station, with sky stars and faint horizon glow.
	MoonLook.add_starfield(self, MoonLook.STAR_SEED_PHOBOS, MoonLook.STAR_COUNT_PHOBOS)
	MoonLook.add_mars_horizon_glow(self, Vector3(-75.0, 12.0, -90.0), 60.0, MoonLook.MARS_GLOW_PHOBOS, MoonLook.MARS_GLOW_ALPHA_PHOBOS)
	MoonLook.add_mars(self, Vector3(-75.0, 12.0, -90.0), 60.0, MoonLook.PHOBOS_MARS)
	# The parked shuttle: solid collision boxes, and the ship that flies.
	shuttle = ShuttleModel.add(self, Vector3(-14.0, 0.0, 1.0), MoonLook.PHOBOS_HULL, MoonLook.PHOBOS_WING)
	shuttle.suit(MoonLook.PHOBOS_PAD)
	# The station module, its door, and visual facade dressing.
	add_child(_part("Station", Vector3(2.0, 2.2, -14.0), Vector3(22.0, 4.4, 7.0), MoonLook.PHOBOS_STATION, true))
	add_child(_part("StationDoor", Vector3(2.0, 1.4, -10.45), Vector3(2.2, 2.8, 0.2), MoonLook.DARK_METAL))
	add_child(_part("StationDome", Vector3(8.0, 4.8, -14.0), Vector3(4.0, 1.2, 4.0), MoonLook.PHOBOS_WING, true))
	MoonLook.add_phobos_station_detail(self)
	MoonLook.add_utility_props(self, false)
	var clear_spots: Array[Vector3] = [ARRIVE_AT, SPOTS["Hatch"] + HATCH_ARRIVE_OFFSET]
	for spot: Vector3 in SPOTS.values():
		clear_spots.append(spot)
	MoonLook.add_regolith_scatter(
		self,
		MoonLook.SCATTER_SEED_PHOBOS,
		MoonLook.SCATTER_DRIFTS_PHOBOS,
		MoonLook.SCATTER_ROCKS_PHOBOS,
		MoonLook.DRIFT_PHOBOS,
		MoonLook.DRIFT_PHOBOS_LIGHT,
		MoonLook.PHOBOS_BOULDER,
		MoonLook.PHOBOS_RIM,
		clear_spots,
		false
	)
	MoonLook.add_tunnel_mouth_dressing(self, SPOTS["Hatch"])
	console_click = _make_console()
	board_click = _make_board()
	hook_click = _make_hook_sign()
	hatch_click = _make_hatch()
	desk_click = _make_desk()
	console_click.clicked.connect(_on_console)
	board_click.clicked.connect(_on_board)
	hatch_click.clicked.connect(_on_hatch)
	desk_click.clicked.connect(_on_desk)
	hook_click.inspected.connect(_toast)
	MoonProps.dress_phobos(self, SPOTS["Desk"], SPOTS["Hatch"])
	_add_scatter()
	if _moon() == MOON:
		rope_click = UmbraLedge.mount(self)
		add_child(SlabProp.new())
		slab_click = _clickable(Clickable.new(), PracticeSlab.SITE + Vector3.UP * 2.5, Vector3(5, 5, 1.8),
			"Climb the slab", "Climb the slab", slab_near)
		slab_click.rotation.y = PI / 4
		slab_click.clicked.connect(_open_slab)
		# In front of the mat, below the bell and the pennants and left of the climbers' board.
		add_child(_label(SIGN_SLAB, PracticeSlab.SITE + SlabProp.TURN * Vector3(-1.0, 1.1, 2.2)))
		# The Umbra Society's instrument room is behind the station's door (slice 1200).
		lab_click = _clickable(Clickable.new(), LAB_DOOR, Vector3(2.2, 2.8, 0.8), "Look into the instrument room", "Look inside", lab_near)
		lab_click.clicked.connect(_open_lab)
		add_child(_label(SIGN_LAB, LAB_DOOR + Vector3(0, 1.9, 0.3)))


## Which family the hub's props are built in (slice 495): the console and the hatch follow it. The player's own
## moon says none and keeps the old console.
func _prop_family() -> StringName:
	return &"phobos"


## Which place this is for MoonProps.PIECES, the table of which hub gets which new prop. Hullabaloo, Frostline Base and the
## player's own moon share this class chain, so each one names itself.
func _prop_hub() -> StringName:
	return &"phobos"


## Small clutter with no collision (ZoneScatter, slice 96), freed with this hub scene.
func _add_scatter() -> void:
	var list: Array[Dictionary] = ZoneScatter.zone_props(_moon(), 0, GameState.world_seed, 0)
	if _moon() == MOON:
		list = list.filter(UmbraLedge.clear_of_rope).filter(SlabProp.clear_of_slab)
	elif _moon() == Shuttle.DEIMOS:
		list = list.filter(StrayShelf.away).filter(DeimosJump.away)
	if ANIMALS_AT.has(_moon()):
		_add_station_animal()
		list = list.filter(clear_of_animal.bind(_moon()))
	if not list.is_empty():
		ZoneScatter.build_scatter(self, list, ZoneScatter.MOON_GRID_SIZE, ZoneScatter.CELL_M, _moon())
	# The trail goes round the finds' rack, and the finds lie beside the trail.
	if MoonFindField.RACKS.has(_moon()):
		finds = MoonFindField.new(self, _moon())
		finds.settle()
	# The faint wayfinding trail (slice 211), round the props built above.
	ZoneTrailsOpen.add(self, _moon(), GameState.world_seed)
	if finds != null:
		finds.scatter()


## Whether a loose stone leaves the animal of that moon its room.
static func clear_of_animal(prop: Dictionary, moon: String) -> bool:
	var off: Vector3 = ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin - ANIMALS_AT[moon]
	return Vector2(off.x, off.z).length() > ANIMAL_ROOM_M


func _add_station_animal() -> void:
	var at: Vector3 = ANIMALS_AT[_moon()]
	if _moon() == MOON:
		station_animal = BallHamster.new(self, "station_hamster", at)
		station_animal.settle(Vector3(2.4, 2.4, 2.4))
	else:
		station_animal = LampRaccoon.new(self, "cargo_raccoon", at)
		station_animal.settle(Vector3(1.4, 1.5, 1.4))


func _build_walker() -> void:
	camera = _new_camera()
	camera.name = "IsoCamera"
	camera.ortho_size_m = 24.0
	add_child(camera)
	walker = PhobosWalker.new()
	walker.name = "Walker"
	walker.moon = _moon()
	walker.camera = camera
	add_child(walker)
	walker.position = UmbraLedge.take_return() if _moon() == MOON else ARRIVE_AT
	if arrive_at_hatch:
		arrive_at_hatch = false
		walker.position = SPOTS["Hatch"] + HATCH_ARRIVE_OFFSET
	_dress_walker()
	GameState.loadouts_changed.connect(_dress_walker)
	camera.target = walker
	camera.current = true
	MoonWalkers.join(self, _room, walker, walker.model)


## The farm's own moon has one that shows the whole of it (OwnMoonHub).
func _new_camera() -> IsoCamera:
	return IsoCamera.new()


## The room of the moon this is, as CoopWalkers.moon_rooms has it: who else is in it shows here.
## A cave and a claim (built on this scene) each say their own.
func _room() -> String:
	return _moon()


## The walker wears the parts this player picked (the picker opens here too).
func _dress_walker() -> void:
	walker.model.dress_suit(GameState.local_player_id)
	walker.model.set_loadout(GameState.loadout_of()["parts"])


func _build_hud() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	_clock = Label.new()
	_clock.name = "ClockLabel"
	_clock.position = Vector2(16.0, 12.0)
	_clock.add_theme_font_size_override(&"font_size", 22)
	ui.add_child(_clock)
	PhoneZoom.over_world(_clock)
	_hint = Label.new()
	_hint.name = "HintLabel"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -64.0
	_hint.offset_left = 16.0
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN  # a board with many lines grows up, not off the screen
	_hint.add_theme_font_size_override(&"font_size", 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_hint)
	PhoneZoom.over_world(_hint)
	_pad_pointer = DomePadPointer.new()
	_pad_pointer.name = "DomePadPointer"
	_pad_pointer.stick_steps = false
	add_child(_pad_pointer)
	_verb_prompt = VerbPrompt.new()
	_verb_prompt.floor_px = -_hint.offset_top
	# Two lines of larger words reach higher.
	_hint.resized.connect(func() -> void: _verb_prompt.floor_px = maxf(-_hint.offset_top, _hint.size.y) if PhoneZoom.is_small() else -_hint.offset_top)
	ui.add_child(_verb_prompt)
	ui.add_child(SkillsUI.new())
	ui.add_child(TagOutUI.new())
	ui.add_child(ToolRollUI.new())
	ui.add_child(PickerUI.new())
	ui.add_child(ControlsGuideUI.new())
	ui.add_child(QuestsUI.new())
	ui.add_child(CoopUI.new())
	ui.add_child(ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS + ActionsMenuUI.SIGNAL_ACTIONS))


## A flat piece of ground or a wall that is never drawn: MoonGround lays its own mesh over the same place. It stays
## there for its name, its size and its solid, as the trail survey reads the ground's height off it.
func _unseen(piece: Node3D) -> Node3D:
	piece.visible = false
	return piece


## A coloured box. `solid` also stops the walker (layer 1).
func _part(part_name: String, at: Vector3, size: Vector3, colour: Color, solid: bool = false) -> Node3D:
	var box := MeshInstance3D.new()
	box.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = _flat(colour)
	box.position = at
	if solid:
		var body := StaticBody3D.new()
		body.input_ray_pickable = false
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size = size
		shape.shape = hull
		body.add_child(shape)
		box.add_child(body)
	return box


func _flat(colour: Color) -> StandardMaterial3D:
	return TunnelLook.flat_mat(colour)


## A click target: layer 8, no mask, a box of `size` at `at`.
func _clickable(click: Clickable, at: Vector3, size: Vector3, hint_text: String,
		verb: String = "", can_prompt: Callable = Callable()) -> Clickable:
	click.verb = verb
	if can_prompt.is_valid():
		_verb_checks[click] = can_prompt
	elif verb != "":
		_looks.append(click)
	click.collision_layer = 8
	click.collision_mask = 0
	if hint_text != "":
		click.hint = hint_text
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	click.add_child(shape)
	click.position = at
	if click.get_parent() == null:
		add_child(click)
	return click


## A sign over a part of the deck, in the look and the size of every place sign.
func _label(text: String, at: Vector3, colour: Color = MoonLook.SCREEN_GLOW) -> Label3D:
	return TunnelLook.label(text, at, colour)


func _make_console() -> Clickable:
	var at: Vector3 = _spots()["Console"]
	var root := Node3D.new()
	root.name = "ConsoleDesk"
	root.position = at
	root.add_child(_part("Desk", Vector3(0.0, 0.5, 0.0), Vector3(1.4, 1.0, 0.7), MoonLook.PHOBOS_STATION_TRIM, true))
	var screen: Node3D = _part("Screen", Vector3(0.0, 1.3, -0.1), Vector3(1.2, 0.7, 0.06), MoonLook.COCKPIT_GLASS)
	screen.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	root.add_child(screen)
	MoonLook.add_console_detail(root)
	# Above the desk, not on the screen: a billboard on the glass is cut by the screen from the camera's angle.
	root.add_child(_label(_console_label(), Vector3(0.0, 2.1, 0.0)))
	add_child(root)
	if _prop_family() != &"" and MoonProps.gets(_prop_hub(), &"console"):
		MoonProps.dress_console(root, _prop_family())
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 0.9, 0.0), Vector3(1.5, 1.8, 0.9), _console_hint(), _console_verb(), _can_prompt_console)
	click.name = "Console"
	return click


func _make_board() -> Clickable:
	var at: Vector3 = _spots()["Board"]
	if _moon() == Shuttle.DEIMOS:
		_board_job = DeimosEggQuest.new()
	elif _moon() == Shuttle.PHOBOS:
		_board_job = PhobosParcelsQuest.new()
	add_child(_part("BoardPanel", at + Vector3(0.0, 1.6, 0.0), Vector3(3.0, 1.8, 0.12), MoonLook.BOARD_WOOD))
	var trim := MoonLook.add_board_detail(self, at)
	if _moon() in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		HubRocks.fitting(get_node("BoardPanel") as MeshInstance3D, "panel")
		for piece: Node in trim.get_children():
			MoonProps.soften(piece)
	# Painted on the panel face, not a camera-turning billboard: a billboard's ends swing through the flat
	# panel, and drawing it without depth showed it over a player standing in front. Fixed flat and just proud
	# of the front face (z +0.06) and the note card (+0.095), it is depth-tested, so a player in front hides it. Keep it inside the 3 m.
	var painted := Label3D.new()
	painted.text = _board_painted()
	painted.position = at + Vector3(0.0, 1.6, 0.1)
	painted.pixel_size = 0.01
	painted.font_size = 24
	painted.modulate = MoonLook.CREAM
	painted.width = 270.0
	painted.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(painted)
	var label := _label(SIGN_BOARD, at + Vector3(0.0, 3.8, 0.0))
	add_child(label)
	if _board_job != null:
		FarBenchProps.shelf(self, at, _board_job, label)
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 1.5, 0.0), Vector3(3.2, 2.2, 0.8), Shuttle.text("hub_hint_board"), VERB_READ, _in_reach.bind("Board"))
	click.name = "Board"
	return click


func _make_hook_sign() -> Inspectable:
	var at: Vector3 = SPOTS["HookSign"]
	# A torn mesh grille low on the station wall, a pale shed skin caught in it.
	add_child(_part("Grille", at + Vector3(0.0, 0.7, 0.0), Vector3(1.6, 1.0, 0.1), MoonLook.PHOBOS_BOULDER))
	add_child(_part("GrilleTear", at + Vector3(0.2, 0.55, 0.08), Vector3(0.7, 0.6, 0.05), MoonLook.DARK_METAL))
	add_child(_part("ShedSkin", at + Vector3(0.9, 0.3, 0.35), Vector3(0.6, 0.18, 0.3), MoonLook.SKIN_PALE))
	MoonProps.soften(get_node("Grille"))
	MoonProps.soften(get_node("GrilleTear"))
	HubRocks.fitting(get_node("ShedSkin") as MeshInstance3D, "molt")
	MoonLook.add_hook_detail(self, at)
	# The sign is placed in the scene file (its prop_id is data/props.json's); this
	# gives it a shape and a place.
	var click: Inspectable = get_node("HookSign") as Inspectable
	_clickable(click, at + Vector3(0.4, 0.6, 0.2), Vector3(2.2, 1.4, 0.9), "", VERB_LOOK)
	return click


func _make_desk() -> Clickable:
	var at: Vector3 = SPOTS["Desk"]
	# The station's old research desk, still powered: a dark screen with a faint line of text.
	add_child(_part("ResearchDesk", at + Vector3(0.0, 0.45, 0.0), Vector3(1.6, 0.9, 0.8), MoonLook.PHOBOS_STATION_TRIM, true))
	add_child(_part("ResearchScreen", at + Vector3(0.0, 1.25, -0.2), Vector3(1.0, 0.6, 0.06), MoonLook.DARK_METAL))
	add_child(_label(SIGN_DESK, at + Vector3(0.0, 2.1, 0.0)))
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 0.8, 0.0), Vector3(1.8, 1.6, 1.0), DESK_HINT, VERB_READ, _in_reach.bind("Desk"))
	click.name = "ResearchDeskClick"
	return click


func _make_hatch() -> Clickable:
	var at: Vector3 = SPOTS["Hatch"]
	add_child(_part("HatchPlate", at + Vector3(0.0, 0.06, 0.0), Vector3(2.4, 0.12, 2.4), MoonLook.HATCH_RIM))
	add_child(_part("HatchLid", at + Vector3(0.0, 0.14, 0.0), Vector3(2.0, 0.06, 2.0), MoonLook.PHOBOS_BOULDER))
	MoonLook.add_hatch_detail(self, at)
	add_child(_label(SIGN_HATCH, at + Vector3(0.0, 1.3, 0.0)))
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 0.3, 0.0), Vector3(2.6, 0.8, 2.6), Shuttle.text("hub_hint_hatch"), VERB_DOWN,
		func() -> bool: return not _busy and not _entering_deep and _in_reach("Hatch"))
	click.name = "Hatch"
	return click


# --- Use ------------------------------------------------------------------------

## The metres from the walker to a part, flat.
func distance_to(part_name: String) -> float:
	var at: Vector3 = _spots()[part_name]
	return Vector2(walker.global_position.x - at.x, walker.global_position.z - at.z).length()


func _in_reach(part_name: String) -> bool:
	return distance_to(part_name) <= REACH_M


func _can_prompt_camp() -> bool:
	return not _busy and GameState.camps_open.has(_moon()) and Camp.near(_moon(), walker.global_position)


func _near(part_name: String) -> bool:
	if _in_reach(part_name):
		return true
	_toast(Shuttle.text("hub_too_far"))
	return false


func _on_console() -> void:
	if _busy or _entering_deep or not _near("Console"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"shuttle_home")
	_busy = false
	if problem != "" and is_inside_tree():
		_toast(problem)


func _on_board() -> void:
	if not _near("Board"):
		return
	if _board_job != null:
		_board_job.open_board(self, _read_notices)
	else:
		_read_notices()


func _read_notices() -> void:
	_toast(_board_text())


func _on_desk() -> void:
	if _busy or not _near("Desk"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"read_station_log")
	_busy = false
	if not is_inside_tree():
		return
	_toast(DESK_LOG if problem == "" else problem)


func _on_hatch() -> void:
	if _moon() != MOON:
		_toast(Shuttle.text("hub_hatch_text"))
		return
	if not _near("Hatch") or _leaving or _entering_deep:
		return
	_leaving = true
	if change_scene.is_valid():
		change_scene.call(PhobosServiceTunnel.SCENE_PATH)
	else:
		SceneSwitcher.go_to(PhobosServiceTunnel.SCENE_PATH)


## A hazard's first-contact hint (HazardHints), told on a real trip once no other toast is up,
## so neither hides the other. Safe to ask every frame while the hazard is met.
func _tell_tip(kind: StringName) -> void:
	if _toast_left > 0.0 or not _seen_trip:
		return
	var back: String = _tips.due()  # a toast cut a hint short: it comes before a new one
	if back != "":
		_toast(back)
		return
	var tip: String = HazardHints.tell(kind, GameState.local_player_id)
	if tip != "":
		_toast(tip)
		_tips.shown(tip)


func _toast(text: String) -> void:
	if _hint == null:
		return
	_tips.replacing(_hint.text, _toast_left, text)
	_hint.text = text
	_toast_left = maxf(TOAST_SECONDS, text.length() * 0.04)
