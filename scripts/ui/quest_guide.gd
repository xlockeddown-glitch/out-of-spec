class_name QuestGuide
extends PanelContainer
## Which Way: while a quest is pinned, a small arrow beside the phone's PINNED line that
## points, on this screen, to where its current step is done, with the place and how far.
## With nothing pinned, the first days' quests are guided by themselves (`suggested`), and after them
## the newest open story quest (`leading`).
## Where a step is done is data/quest_places.json; a step with no place has no arrow, and
## one on the `finds` list, where finding it is the puzzle, never gets one.
##
## Farm only (main_farm.gd makes one). It is this player's own: the pin and the setting are
## kept on this PC, and nothing here is saved in the farm or sent.

const TABLE: StringName = &"quest_places"
const GROUP: StringName = &"quest_guide"
const WAY: String = "%s, %s m %s."
const RIGHT_HERE: String = "%s is right here."
const ARROW_NOW: String = " An arrow now points the way."
## The arrow hides this near the place [PLACEHOLDER]; a place's within_m overrides it.
const WITHIN_M: float = 6.0
## [PLACEHOLDER] The room between the arrow's box and the phone, and the box and the screen's edge, px.
const GAP_PX: float = 12.0
const ARROW_PX: float = 34.0
const FONT_SIZE: int = 24
## [PLACEHOLDER] Player-facing words.
const NOT_HERE: String = "%s isn’t here now"
const IN_DOME: String = "%s, in the dome"
## Those who stand in one place: they are in no round of npc_rounds.json.
const STANDING: Dictionary[String, Vector2] = {"roz": ClaimCase.ROZ_AT, "rill": DownstreamCase.RILL_AT, "ondine": SecondCase.LANDING + Vector2(-3.1, 3.5), "nana": EchoCase.NANA_AT, "odile": PuckerCase.ODILE_AT}
const DOME_DOOR: String = "cal_lab"
## Slice 443: the tractor errand's second place, by the arrow. [PLACEHOLDER]
const ERRAND_TRACTOR: String = "Your rover"
const DIPPED_TRACTOR: String = "The rover you dipped"

static var _map_listeners: Array[Callable] = []
static var _today_target: Dictionary = {}

var _hud: Control
var _camera: IsoCamera
var _pinned: Control
var _arrow: Arrow
var _label: Label
## The place of the active target, or "".
var _place: String = ""
var _source: String = ""
var _fixed: Dictionary = {}
var _fuel_seen: Array = []
var _on_joined: Callable


## The arrow itself, drawn pointing along `way` (screen: x right, y down).
class Arrow extends Control:
	var way: Vector2 = Vector2.UP:
		set(value):
			if not way.is_equal_approx(value):
				way = value
				queue_redraw()

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		var points: PackedVector2Array = QuestGuide.arrow_shape()
		draw_set_transform(size * 0.5, way.angle(), Vector2(r, r))
		draw_colored_polygon(points, ScopeTheme.INK)


## The arrow's outline, pointing along +x. A long stem and a clear head: the point is the only end that widens into a triangle.
static func arrow_shape() -> PackedVector2Array:
	return PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.15, -0.8), Vector2(0.15, -0.28), Vector2(-0.95, -0.28),
		Vector2(-0.95, 0.28), Vector2(0.15, 0.28), Vector2(0.15, 0.8)])


## The guide for a farm screen: `hud` is the phone it stands beside, `camera` the world's.
static func make(hud: Control, camera: IsoCamera) -> QuestGuide:
	var guide := QuestGuide.new()
	guide.name = "QuestGuide"
	guide._hud = hud
	guide._camera = camera
	return guide


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(ZoomLabel.COVER)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", ScopeTheme.chip_box(ScopeTheme.GLASS_LINE))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_arrow = Arrow.new()
	_arrow.name = "Arrow"
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.custom_minimum_size = Vector2(ARROW_PX, ARROW_PX)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_arrow)
	_label = Label.new()
	_label.name = "Text"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.add_theme_color_override(&"font_color", ScopeTheme.INK)
	row.add_child(_label)
	hide()
	if _hud is FieldPhoneHUD:
		_hud.idea_changed.connect(_refresh_place)
	QuestPin.add_listener(_refresh_place)
	add_map_listener(_refresh_place)
	GameState.quests_changed.connect(_refresh_place)
	GameState.gem_pouch_changed.connect(_refresh_place)
	GameState.pucker_changed.connect(_refresh_place)
	GameState.farm_loaded.connect(_on_farm_changed)
	_on_joined = _on_farm_changed.unbind(1)
	CoopSession.joined.connect(_on_joined)
	GameState.tractor_job_changed.connect(_refresh_place)
	GameState.recal_changed.connect(_refresh_place)
	GameState.drift_exposure_changed.connect(_recal_changed)
	GameState.oirm_changed.connect(_recal_changed)
	GameState.calibration_recorded.connect(_recal_changed.unbind(1))
	GameState.farm_fuel_changed.connect(_recal_changed)
	GameState.credits_changed.connect(_recal_changed.unbind(1))
	GameState.fuel_changed.connect(_fuel_changed)
	GameClock.day_started.connect(_recal_changed.unbind(1))
	_refresh_place()


func _exit_tree() -> void:
	QuestPin.remove_listener(_refresh_place)
	remove_map_listener(_refresh_place)
	if _on_joined.is_valid() and CoopSession.joined.is_connected(_on_joined):
		CoopSession.joined.disconnect(_on_joined)


func _on_farm_changed() -> void:
	stop_leading()
	_refresh_place()


func _process(_delta: float) -> void:
	var me: Vector2 = _me()
	if _source not in ["", "map"] and _place.begins_with(TodaySpots.PREFIX) and not _still_here(_fixed):
		_fixed = where_is(_place)
		if _fixed.is_empty():
			_place = ""
	if map_target().begins_with(TodaySpots.PREFIX):
		# A turn can end even while the tractor errand has the arrow.
		if not _still_here(_today_target) or (me.is_finite() and me.distance_to(_today_target.at) <= _today_target.within_m):
			stop_leading()
	elif _source == "map" and _place != "" and me.is_finite():
		var where: Dictionary = where_is(_place)
		if where.is_empty():
			stop_leading()
		elif not where.has("at"):
			var who: String = str(where.get("name", _place))
			stop_leading()
			GameState.phone_message.emit(NOT_HERE % who)
		elif me.distance_to(where["at"]) <= float(where["within_m"]):
			stop_leading()
	var seen: Dictionary = {}
	if not VerbPrompt.screen_held(get_tree()):
		seen = showing(_place, me, _fixed)
	visible = not seen.is_empty()
	if not visible:
		return
	_arrow.visible = seen.has("at")
	if _arrow.visible:
		_arrow.way = screen_way(_camera.global_basis, seen["from"], seen["at"])
	_label.text = seen["text"]
	_stand_by_phone()


## For the phone's chosen task: where `place` is, how far and which way, as a sentence,
## and that the arrow is on it. "" when there is nowhere to point from or to.
func way_words(place: String) -> String:
	var me: Vector2 = _me()
	if place == "" or not me.is_finite():
		return ""
	# A scattered site is searched for once (see _refresh_place), never again here.
	var where: Dictionary = _fixed if place == _place and not _fixed.is_empty() else where_is(place)
	if where.is_empty():
		return ""
	if not where.has("at"):
		return NOT_HERE % where["name"] + "."
	var at: Vector2 = where["at"]
	var away_m: float = me.distance_to(at)
	if away_m <= float(where["within_m"]):
		return RIGHT_HERE % where["name"]
	var said: String = WAY % [where["name"], SP811.integer(roundi(away_m)), PlaceBearing.long_word(me, at)]
	return said + (ARROW_NOW if GameSettings.show_the_way() and not on_errand() else "")


func _recal_changed() -> void:
	if RecoveryChain.is_running(GameState):
		_refresh_place()


## Driving changes fuel all the time. Only a dip or a can changes the step.
func _fuel_changed() -> void:
	if RecoveryChain.is_running(GameState) and _fuel_seen != RecoveryChain.fuel_marks(GameState):
		_refresh_place()


func _refresh_place() -> void:
	_fuel_seen = RecoveryChain.fuel_marks(GameState) if RecoveryChain.is_running(GameState) else []
	var idea: Dictionary = _hud._choice if _hud is FieldPhoneHUD else {}
	var early: Dictionary = (_hud as FieldPhoneHUD).early_idea() if _hud is FieldPhoneHUD else {}
	var target: Dictionary = active_target(GameState, GameState.local_player_id, idea, early)
	_source = str(target.get("source", ""))
	_place = str(target.get("place", ""))
	_fixed = {}
	if _source in ["idea", "early"] and _place in ["gnats", "sand"] or _source not in ["", "map"] and _place.begins_with(TodaySpots.PREFIX):
		# Resolve scattered sites once, never search the ground in a play frame.
		_fixed = where_is(_place)
		if _fixed.is_empty():
			_place = ""


# --- Local map leading and single target priority ----------------------------------

## The place picked on the farm map, or "". GameState holds it, so another farm never starts with it.
static func map_target() -> String:
	return GameState._map_choice


static func lead_to(place_id: String) -> bool:
	if place_id == "":
		stop_leading()
		return false
	var target: Dictionary = {}
	if place_id.begins_with(TodaySpots.PREFIX):
		target = _nearest_today(place_id)
		if target.is_empty():
			return false
	_today_target = target
	GameState._map_choice = place_id
	GameState._idea_choice = {}
	_notify_map_listeners()
	return true


static func stop_leading() -> void:
	_today_target = {}
	if GameState._map_choice == "":
		return
	GameState._map_choice = ""
	_notify_map_listeners()


static func add_map_listener(cb: Callable) -> void:
	if not _map_listeners.has(cb):
		_map_listeners.append(cb)


static func remove_map_listener(cb: Callable) -> void:
	_map_listeners.erase(cb)


static func _notify_map_listeners() -> void:
	for cb: Callable in _map_listeners.duplicate():
		if cb.is_valid():
			cb.call()
		else:
			_map_listeners.erase(cb)


## The single priority order for what the arrow and phone lead toward:
## 1. tractor errand, 2. player's newest own choice (map place or What Now idea;
## choosing one lets go of the other), 3. pinned quest, 4. a ripe crop on the farm (slice 1270),
## 5. opening quests, 6. the newest open story quest (QuestLead), 7. the top WHAT NOW? idea (`early`).
static func active_target(farm: Node, player_id: String, idea_choice: Dictionary = {}, early: Dictionary = {}) -> Dictionary:
	if on_errand():
		return {"source": "errand", "place": ""}
	if map_target() != "":
		return {"source": "map", "place": map_target()}
	if not idea_choice.is_empty():
		return {"source": "idea", "place": str(idea_choice.get("place", "")), "idea": idea_choice}
	var open_rows: Array = QuestLog.open_of(farm, player_id)
	var pin: String = QuestPin.pinned()
	if pin != "" and _has(open_rows, pin):
		return {"source": "pin", "place": _place_for_quest(farm, player_id, pin), "quest": pin}
	var ripe: Dictionary = ripe_crop(farm, player_id)
	if not ripe.is_empty():
		return {"source": "crop", "place": str(ripe.place), "idea": ripe}
	var open_id: String = suggested(farm, player_id, open_rows)
	if open_id != "":
		return {"source": "opening", "place": _place_for_quest(farm, player_id, open_id), "quest": open_id}
	var lead: String = leading(farm, player_id, open_rows)
	if lead != "":
		return {"source": "quest", "place": _place_for_quest(farm, player_id, lead), "quest": lead}
	if not early.is_empty():
		return {"source": "early", "place": str(early.place), "idea": early}
	return {"source": "", "place": ""}


## WHAT NOW?'s own row for a crop that is ready to harvest, or {}. A quest the player pinned, or anything
## they chose, still goes first. Off with "Show the way", while the player is off the farm, and after the
## days when ideas may lead: by then something is ripe most of the time, and the quests should lead.
static func ripe_crop(farm: Node, player_id: String) -> Dictionary:
	if farm.plantings.is_empty() or not _may_suggest(farm, player_id) or farm.place_of(player_id) != ZonePresence.FARM:
		return {}
	if GameClock.get_day_index() > int(DataManager.get_number(TABLE, "idea_days", 0.0)) and not FirstDays.is_newcomer(farm, player_id):
		return {}
	return WhatNow.ripe_crop(farm, player_id)


static func _place_for_quest(farm: Node, player_id: String, id: String) -> String:
	if id == RecoveryChain.QUEST:
		return str(RecoveryChain.next_step(farm).get("place", ""))
	if id == "":
		return ""
	var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
	var own: bool = str(quest.get("scope", "")) == QuestEngine.SCOPE_PLAYER
	var kept: Dictionary = farm.player_quest_state.get(player_id, {}) if own else farm.quest_state
	var step: String = str(QuestLog.open_step(quest, kept[id]).get("id", ""))
	# The jar test finishes the pour step back at Odile's chair.
	if id == PuckerCase.QUEST_OPENING and step == "poured" and farm.pucker_state.has("most"):
		return "odile"
	if QuestLead.still_to_grow(farm, QuestLog.open_step(quest, kept[id])):
		return "farm"
	return place_of(id, step)


## Who this screen follows (the walker, the rover, or the rover ridden along in) as (x, z),
## or Vector2.INF when that is not on the farm.
func _me() -> Vector2:
	if not is_instance_valid(_camera) or not is_instance_valid(_camera.target) or not _camera.target.is_inside_tree():
		return Vector2.INF
	var rover := _camera.target as RoverController
	if rover != null and GameState.rover_is_away(rover.rover_id):
		return Vector2.INF
	return Vector2(_camera.target.global_position.x, _camera.target.global_position.z)


## Left of the phone, level with its PINNED line.
func _stand_by_phone() -> void:
	reset_size()
	if not is_instance_valid(_hud):
		return
	if not is_instance_valid(_pinned):
		_pinned = _hud.find_child("PinnedQuestLabel", true, false) as Control
	var middle: float = GAP_PX + size.y * 0.5
	if _pinned != null and _pinned.is_visible_in_tree():
		middle = maxf(middle, _pinned.get_global_rect().get_center().y)
	var edge: float = _hud.global_position.x
	if _hud is FieldPhoneHUD and _hud.put_away:
		edge = _hud.strip.face.global_position.x
		middle = maxf(middle, _hud.strip.face.get_global_rect().get_center().y)
	global_position = Vector2(maxf(GAP_PX, edge - GAP_PX - size.x), middle - size.y * 0.5)


# --- What to show ------------------------------------------------------------------

## What the guide shows for `place` to a player at `me`: { "text", "from", "at" }, with no
## "at" (so no arrow) for a person who isn't here now. {} for nothing at all: no place, near
## enough to see it, or switched off. Until the host's tractor runs the arrow is the errand's own.
static func showing(place: String, me: Vector2, fixed: Dictionary = {}) -> Dictionary:
	if not me.is_finite() or not GameSettings.show_the_way():
		return {}
	if on_errand():
		return _errand(me)
	if place == "":
		return {}
	var where: Dictionary = where_is(place) if fixed.is_empty() else fixed
	if where.is_empty():
		return {}
	if not where.has("at"):
		return {"text": NOT_HERE % where["name"]}
	var at: Vector2 = where["at"]
	var away_m: float = me.distance_to(at)
	if away_m <= float(where["within_m"]):
		return {}
	return {"text": "%s  %s m" % [where["name"], SP811.integer(roundi(away_m))], "from": me, "at": at}


static func _site_at(place: String) -> Vector2:
	match place:
		"umbra_paint_sheet":
			return UmbraCrescentQuest.spot()
		"pucker_drains":
			return PuckerLook.pipe_at("7")  # Middle of the three drains.
		"pucker_door":
			return PuckerLook.doorway_at()
		"pucker_sound":
			return PuckerCase.sound_at()
	return StationLayout.site_at(place)


static func _nearest_today(id: String) -> Dictionary:
	var who := GameState.local_player_id
	var day := GameClock.get_day_index()
	var game := TodaySpots.row(GameState, who, day, id)
	var slot := TodaySpots.nearest(game, FarmMapUI.local_player_pose().get("at", Vector2.INF))
	if slot < 0:
		return {}
	return {"id": id, "who": who, "day": day, "slot": slot, "name": game.name,
		"at": game.places[slot], "within_m": Forage.REACH_M}


static func _still_here(target: Dictionary) -> bool:
	return not target.is_empty() and target.who == GameState.local_player_id and target.day == GameClock.get_day_index() \
		and TodaySpots.still_open(GameState, target.who, target.day, target.id, target.slot, target.at)


## Where `place` is now: { "name", "at", "within_m" }, with no "at" for a person who isn't
## here, or {} for a place nobody knows. Someone in the dome is shown by its airlock.
static func where_is(place: String) -> Dictionary:
	if place == "":
		return {}
	if place.begins_with(TodaySpots.PREFIX):
		if map_target() == place:
			return _today_target if _still_here(_today_target) else {}
		return _nearest_today(place)
	if place == "gnats":
		return {"name": "Jar tree", "at": GameState.Gnats.shelf(GameState), "within_m": GameState.Gnats.SHELF}
	if place == "sand":
		var sand: Vector2 = GameState.Castles.site(GameState)
		return {"name": "Red sand", "at": sand, "within_m": WITHIN_M} if sand.is_finite() else {}
	if place == "fuel_pump":
		var pump: Vector3 = FarmFuel.PUMP_SPOT
		return {"name": "Farm fuel pump", "at": Vector2(pump.x, pump.z), "within_m": FarmFuel.PUMP_REACH_M}
	if place == "notice_board":
		return {"name": "Notice board", "at": StationLayout.site_at("notice_board"), "within_m": WITHIN_M}
	if place in ["tractor", "dipped_tractor"]:
		var own: String = GameState.rover_for(GameState.local_player_id)
		var rid: String = RecoveryChain.dipped_rover(GameState) if place == "dipped_tractor" else own
		if rid == "":
			rid = own
		var called: String = ERRAND_TRACTOR if rid == own else DIPPED_TRACTOR
		var spot: Variant = GameState._rover_pose_now(rid)
		if spot == null or GameState.rover_is_away(rid):
			return {"name": called}
		return {"name": called, "at": Vector2(spot.x, spot.z), "within_m": CoopWalkers.REACH_M}
	var row: Variant = DataManager.get_value(TABLE, "places/" + place)
	if place in ["lin", "bram"] and row == null:
		row = { "name": NpcFigure.NAMES[place], "person": place }
	if not row is Dictionary:
		return {}
	var out: Dictionary = {"name": str((row as Dictionary).get("name", "")), "within_m": float((row as Dictionary).get("within_m", WITHIN_M))}
	var person: String = str((row as Dictionary).get("person", ""))
	var at: Vector2 = Vector2.INF
	if person == "":
		at = _site_at(place)
	elif STANDING.has(person):
		at = STANDING[person]
	elif NpcRounds.has(person):
		var pose: Dictionary = GameState.npc_pose(person)
		if pose.is_empty():
			if person == "lin" and BurrowVisits.lin(GameState) != "":
				out["at"] = BurrowCase.HATCH_AT
				out["name"] = BurrowCase.line("visit/guide")
			return out
		if pose["zone"] == NpcRounds.FARM:
			at = pose["at"]
		else:
			out["name"] = IN_DOME % out["name"]
			at = StationLayout.site_at(DOME_DOOR)
	if not at.is_finite():
		return {}
	out["at"] = at
	return out


## The way from `from` to `to` (x, z) as it runs on the screen of a camera turned `basis`:
## a unit vector, x right and y down. The ground is taken as level.
static func screen_way(basis: Basis, from: Vector2, to: Vector2) -> Vector2:
	var way := Vector3(to.x - from.x, 0.0, to.y - from.y)
	return Vector2(way.dot(basis.x), -way.dot(basis.y)).normalized()


## Whether this screen is still led by the host's tractor errand, whatever else is picked.
static func on_errand() -> bool:
	return GameState.tractor_job < GameState.TRACTOR_JOB_DONE and GameState.local_player_id == GameState.HOST_PLAYER_ID


## What the watch calls the errand's next stop: the arrow's own name for it.
static func errand_words() -> String:
	if GameState.tractor_job == GameState.TRACTOR_JOB_INVENTORY:
		return "Check your inventory"
	return PlaceBearing.ERRAND_LABEL if GameState.tractor_job <= GameState.TRACTOR_JOB_PICK_UP else ERRAND_TRACTOR


## What it shows for the tractor errand: the pad while the part is there, then the tractor.
## {} when near enough, while the tool roll is the next thing, and when not on foot.
static func _errand(me: Vector2) -> Dictionary:
	if not CoopWalkers.on_foot() or GameState.tractor_job == GameState.TRACTOR_JOB_INVENTORY:
		return {}
	var out: bool = GameState.tractor_job <= GameState.TRACTOR_JOB_PICK_UP
	var tractor: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
	var at: Vector2 = GameState.tractor_errand_at() if out else Vector2(tractor.x, tractor.z)
	var away_m: float = me.distance_to(at)
	if not at.is_finite() or away_m <= (GameState.TRACTOR_REACH_M if out else CoopWalkers.REACH_M):
		return {}
	return {"text": "%s  %s m" % [PlaceBearing.ERRAND_LABEL if out else ERRAND_TRACTOR, SP811.integer(roundi(away_m))], "from": me, "at": at}


# --- The pinned quest's step -------------------------------------------------------

## The quest `player_id` is guided through: the one they pinned while it is open, else `suggested`.
## `open_rows` as for `suggested`.
static func guided(farm: Node, player_id: String, open_rows: Variant = null) -> String:
	var id: String = QuestPin.pinned()
	if id == "" and not _may_suggest(farm, player_id):
		return ""
	var rows: Array = open_rows if open_rows is Array else QuestLog.open_of(farm, player_id)
	return id if id != "" and _has(rows, id) else suggested(farm, player_id, rows)


## The first of the opening quests (data/quest_places.json) that is open and that the player has not
## unpinned, or "". Off with "Show the way", and not before the host's tractor runs: that errand has its own arrow.
## `open_rows` are their QuestLog.of(...).open when the caller has them already.
static func suggested(farm: Node, player_id: String, open_rows: Variant = null) -> String:
	if not _may_suggest(farm, player_id):
		return ""
	var rows: Array = open_rows if open_rows is Array else QuestLog.open_of(farm, player_id)
	for id: Variant in DataManager.get_value(TABLE, "opening", []):
		if not QuestPin.declined(str(id)) and _has(rows, str(id)) and _is_for(farm, player_id, str(id), rows):
			return str(id)
	if RecoveryChain.is_running(farm) and not QuestPin.declined(RecoveryChain.QUEST) and _has(rows, RecoveryChain.QUEST) \
			and _is_for(farm, player_id, RecoveryChain.QUEST, rows):
		return RecoveryChain.QUEST
	return ""


## The quest that leads `player_id` when they pinned none and no opening quest does: QuestLead's
## newest open story quest. Off with "Show the way", as `suggested` is.
static func leading(farm: Node, player_id: String, open_rows: Variant = null) -> String:
	return QuestLead.of(farm, player_id, open_rows) if _may_suggest(farm, player_id) else ""


## The quest whose place the map marks and whose card the quest list brings up.
static func followed(farm: Node, player_id: String) -> String:
	var id: String = guided(farm, player_id)
	return id if id != "" else leading(farm, player_id)


## The instrument the calibration bench opens on: the one the followed quest's open step asks for,
## or the hygrometer.
static func bench_instrument(farm: Node, player_id: String) -> String:
	var id: String = followed(farm, player_id)
	if id == "" or id == RecoveryChain.QUEST:
		return "hygrometer"
	var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
	var own: bool = str(quest.get("scope", "")) == QuestEngine.SCOPE_PLAYER
	var kept: Dictionary = farm.player_quest_state.get(player_id, {}) if own else farm.quest_state
	var step: Dictionary = QuestLog.open_step(quest, kept.get(id, {"steps_done": []}))
	return str(step.get("where", {}).get("instrument_id", "hygrometer")) if str(step.get("log", "")) == "cal_log" else "hygrometer"


static func followed_place(farm: Node, player_id: String) -> String:
	return _place_for_quest(farm, player_id, followed(farm, player_id))


static func _may_suggest(farm: Node, player_id: String) -> bool:
	return GameSettings.show_the_way() and (farm.tractor_job >= GameState.TRACTOR_JOB_DONE or player_id != GameState.HOST_PLAYER_ID)


## Slice 1071: a guest in their first days here, on a new farm or an old one, is only led to an opening
## quest whose step they can do right now, and not to a Long Recal that has to wait. Its steps that earn
## credits or levels still lead. Anyone else is led as before, and so is a guest who is not on the farm.
static func _is_for(farm: Node, player_id: String, id: String, open_rows: Array) -> bool:
	if not FirstDays.is_newcomer(farm, player_id) or farm.place_of(player_id) != ZonePresence.FARM:
		return true
	if id == RecoveryChain.QUEST:
		return not RecoveryChain.next_step(farm).get("action", "wait") in ["audit", "wait", "away", "fuel_wait"]
	var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
	for row: Dictionary in open_rows:
		if row["id"] == id:
			var step: Dictionary = QuestLog.open_step(quest, farm.quest_state.get(id, {"steps_done": []}))
			return WhatNow._ready_now(farm, player_id, quest, step, maxi(1, row["need"] - row["have"]))
	return false


static func _is_open(farm: Node, player_id: String, id: String) -> bool:
	return _has(QuestLog.open_of(farm, player_id), id)


static func _has(open_rows: Array, id: String) -> bool:
	return open_rows.any(func(row: Dictionary) -> bool: return row["id"] == id)


## The place of the step `player_id`'s guided quest is at, as the phone's quest line shows it, or "".
static func pinned_place(farm: Node, player_id: String) -> String:
	return _place_for_quest(farm, player_id, guided(farm, player_id))


## The place data/quest_places.json gives a quest's step, or "". A step on the `finds` list
## has none, whatever else the file says.
static func place_of(quest_id: String, step_id: String) -> String:
	if is_find(quest_id, step_id):
		return ""
	return str(DataManager.get_value(TABLE, "steps/%s/%s" % [quest_id, step_id], ""))


## Whether finding it is what the step is about.
static func is_find(quest_id: String, step_id: String) -> bool:
	return DataManager.get_value(TABLE, "finds/%s/%s" % [quest_id, step_id]) != null


## What is wrong in a quest_places table: an unknown quest, step, place, person or spot, or a
## step that is both placed and a find. Empty when it is right.
static func problems(table: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var places: Dictionary = table.get("places", {})
	for id: String in places:
		var row: Dictionary = places[id]
		var person: String = str(row.get("person", ""))
		if str(row.get("name", "")) == "":
			out.append("place %s has no name" % id)
		if person == "" and not _site_at(id).is_finite():
			out.append("place %s is nowhere" % id)
		if person != "" and not STANDING.has(person) and not NpcRounds.has(person):
			out.append("place %s: nobody is called %s" % [id, person])
	for list: String in ["opening", "lead_first"]:
		for id: Variant in table.get(list, []):
			if not DataManager.has_record(&"quests", str(id), "quests"):
				out.append("%s: no quest %s" % [list, id])
	for part: String in ["steps", "finds"]:
		var quests: Dictionary = table.get(part, {})
		for quest_id: String in quests:
			var known: Array = (DataManager.get_record(&"quests", quest_id, "quests").get("steps", []) as Array).map(func(step: Dictionary) -> String: return str(step.get("id", "")))
			if known.is_empty():
				out.append("%s: no quest %s" % [part, quest_id])
				continue
			for step_id: String in quests[quest_id]:
				if not step_id in known:
					out.append("%s: %s has no step %s" % [part, quest_id, step_id])
				if part == "steps" and quests[quest_id][step_id] != "tractor" and not places.has(quests[quest_id][step_id]) and not TodaySpots.GAMES.has(quests[quest_id][step_id].trim_prefix(TodaySpots.PREFIX)):
					out.append("%s/%s: no place %s" % [quest_id, step_id, quests[quest_id][step_id]])
				if part == "steps" and (table.get("finds", {}) as Dictionary).get(quest_id, {}).has(step_id):
					out.append("%s/%s is a find and has a place" % [quest_id, step_id])
	out.append_array(QuestLead.problems(table, GameState))
	return out
