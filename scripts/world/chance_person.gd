class_name ChancePerson
extends Node3D
## Slice 1054: whoever is in this cave or on the belt's deck today (ChanceTalk), with a name over
## them like every other thing to use. In a cave nobody can be stuck behind them: they step aside.
## At the far-out places (slice 1081) they brought something along, and are busy with it until somebody comes near.

## Toward the camera.
const REST: float = -2.35
const SIGN_M: float = 2.3
const ASIDE_M: float = 0.5
const TURN_RATE: float = 4.0
const GREET_M: float = 5.0
## On a new day they leave once nobody can see it, or after this long.
const LEAVE_S: float = 20.0
const SIGN_COLOR := Color("ffe3a3")

var scene: Node3D
var place: String
var person: Dictionary = {}
var day: int
var figure: NpcFigure
var sign: Label3D
var click: Clickable
var body: StaticBody3D
var prop: Node3D
var prop_body: StaticBody3D
var _waiting: float
var _step: float
var _side: Vector3
var _turn: float
## Which way they look while nobody is near.
var _rest: float = REST


func _init(at: String) -> void:
	place = at
	name = "ChancePerson"
	# They are here for one day, so the trail laid for the season does not bend around them.
	set_meta(ZoneTrailsOpen.DAILY_META, true)


func _ready() -> void:
	scene = get_parent() as Node3D
	GameState.world_seed_changed.connect(layout)
	GameState.npc_moods_changed.connect(_mood)
	GameState.gem_pouch_changed.connect(_party)
	if place in FarTalks.PLACES:
		GameState.quests_changed.connect(_imogen_job)
		GameState.farm_loaded.connect(_imogen_job)
	# An empty place sleeps until the host or the guest clock shows another day.
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)
	layout()


func _new_day() -> void:
	if person.is_empty() and day != GameClock.get_day_index():
		layout()


## The host's word that they are at the farm today can come after the new day did.
func _party() -> void:
	if not person.is_empty() and person.who in FinishedSets.data.visitors and FinishedSets.party_on(GameState, day) != "":
		layout()


func _imogen_job() -> void:
	var today: Dictionary = ChanceTalk.at_place(GameState.world_seed, GameClock.get_day_index(), place)
	if today.get("who", "") == "imogen" and person.is_empty() != ChanceTalk.busy(GameState, "imogen"):
		layout.call_deferred()


func layout() -> void:
	for node: Node in get_children():
		node.free()
	if is_instance_valid(click):
		if scene is PhobosHub:
			scene._verb_checks.erase(click)
		click.free()
	body = null
	prop = null
	prop_body = null
	_rest = REST
	day = GameClock.get_day_index()
	_waiting = 0
	_step = 0
	_turn = REST
	person = ChanceTalk.at_place(GameState.world_seed, day, place)
	if ChanceTalk.busy(GameState, person.get("who", "")):
		person = {}
	set_process(not person.is_empty())
	if scene is WalkAreaScene:
		scene._hint_dirty = true
	if person.is_empty():
		return
	position = person.at
	if scene is OwnMoonHub:
		position.y = scene.ground_y(position)
	var who: String = person.who
	figure = NpcFigure.make(who)
	add_child(figure)
	# The sign below says the name, large enough to read from across the room.
	(figure.get_node(^"NameTag") as Node3D).visible = false
	(figure.get_node(^"MoodIcon") as Node3D).visible = false
	_mood()
	if place in FarTalks.PLACES:
		_set_up(FarTalks.value("work/" + who, {}))
	CuteLook.add_blob_shadow(self, Vector2(0.75, 0.75))
	sign = TunnelLook.label(NpcMoods.definition(who).name.to_upper(), Vector3.UP * SIGN_M, SIGN_COLOR)
	add_child(sign)
	if scene is WalkAreaScene:
		figure.position.y = -CrawlGround.RELIEF_M * 0.5
		click = scene._click(position, NpcTalk.verb(who), _talk, "", true)
	else:
		body = ClaimPatch.solid(self, Vector3(0.9, 2.2, 0.9))
		body.collision_layer = 0
		click = scene._clickable(Clickable.new(), position + Vector3.UP * 1.1, Vector3(1.8, 2.4, 1.8), NpcTalk.verb(who), NpcTalk.verb(who), _near)
		click.clicked.connect(func() -> void:
			if _near():
				_talk()
			elif not scene._busy:
				scene._toast(ChanceTalk.words("far", person.who)))
	click.name = "ChancePersonClick"
	_process(0)


## What they came to do: the thing beside them, where they look and how they move.
func _set_up(work: Dictionary) -> void:
	_rest = deg_to_rad(work.face)
	_turn = _rest
	figure.work = work
	prop = CastArt.prop(work.prop)
	add_child(prop)
	prop.position = Vector3(work.at[0], 0, work.at[1])
	prop.rotation.y = deg_to_rad(work.turn)
	if scene is OwnMoonHub:
		prop.position.y = scene.ground_y(position + prop.position) - position.y
	var box := CastArt.box_of(prop)
	prop_body = ClaimPatch.solid(prop, box.size, Vector3(box.get_center().x, 0, box.get_center().z))
	prop_body.collision_layer = 0
	CuteLook.add_blob_shadow(prop, Vector2(box.size.x, box.size.z) * 0.6).position += Vector3(box.get_center().x, 0, box.get_center().z)


func _mood() -> void:
	if not person.is_empty():
		figure.set_mood(NpcTalk.mood_of(person.who))


func here() -> bool:
	return not person.is_empty() and day == GameClock.get_day_index() and not ChanceTalk.busy(GameState, person.who)


func _off(from: Vector3) -> float:
	return Vector2(from.x - position.x, from.z - position.z).length()


func _near() -> bool:
	return here() and not scene._busy and _off(scene.walker.global_position) <= WalkArea.REACH_M


## What E would do here, for the cave's nearest_target().
func target() -> Dictionary:
	if not _near():
		return {}
	return {"call": _talk, "hint": "[%s] %s" % [Controls.prompt(&"interact"), NpcTalk.verb(person.who)]}


## The same on the belt's deck.
func pick() -> Clickable:
	var free: bool = _near() and Clickable.hovered in [null, click] and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree())
	return click if free else null


func _talk() -> void:
	if _near():
		scene.walker.velocity = Vector3.ZERO  # Nobody slides out of a talk on ice.
		NpcTalk.talk(self, person.who)


func _process(delta: float) -> void:
	click.enabled = here()
	if scene.walker == null:
		return  # The deck is built before whoever walks on it.
	var nearest: Vector3 = scene.walker.position
	if not here() and get_tree().get_first_node_in_group(ConversationUI.GROUP) == null:
		_waiting += delta
		if _waiting >= LEAVE_S or _off(nearest) > 6 or not scene.camera.is_position_in_frustum(position + Vector3.UP):
			layout()
			return
	if scene is WalkAreaScene:
		for friend: Node3D in scene.friends.values():
			if _off(friend.position) < _off(nearest):
				nearest = friend.position
	elif body.collision_layer == 0 and _off(nearest) > 1.2:
		body.collision_layer = 1  # Nobody is caught inside them when they arrive.
	if prop_body != null and prop_body.collision_layer == 0 and Vector2(nearest.x - prop.global_position.x, nearest.z - prop.global_position.z).length() > 1.6:
		prop_body.collision_layer = 1
	var offset := nearest - position
	offset.y = 0
	if offset.length() > 0.35:
		var still := GameSettings.reduced_effects()
		var near := offset.length() <= GREET_M
		var angle := REST if still else atan2(-offset.x, -offset.z) if near else _rest
		_turn = MeetingsView.move_toward_angle(_turn, angle, delta * TURN_RATE)
		figure.busy = move_toward(figure.busy, float(prop != null and not near and not still), delta * 2)
	figure.rotation.y = _turn
	if scene is WalkAreaScene:
		var aside: bool = scene.area.world_to_cell(nearest) == person.cell
		if aside and _step == 0:
			_side = offset.normalized().cross(Vector3.UP) if offset.length() > 0.01 else Vector3.RIGHT
		_step = move_toward(_step, float(aside), delta * 5)
		figure.position = _side * _step * ASIDE_M + Vector3.DOWN * CrawlGround.RELIEF_M * 0.5
