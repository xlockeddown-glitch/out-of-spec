extends Node3D
## Opening day is local to this view. All times in seconds [PLACEHOLDER].
## A request can wait here, empty, until the talk or another panel closes.

const TIMES := {
	"whistle": 0.0, "wait": 3.0, "knee": 6.5, "home": 13.5, "watch": 18.0,
	"dock": 20.5, "swim": 22.0, "turn": 29.5, "sign": 37.0, "climb": 40.0,
	"beach": 41.0, "walk": 45.0, "fade": 48.25, "gone": 49.0, "end": 50.0,
}
const FINISH_S: int = 252
## So long the last line stands, whatever is pressed.
const LAST_S: float = 1.5
## A loose half ring round the chair, most of it on the open side toward the umbrellas. The hut
## and the towel rack hide nobody from where the player looks, and the way to the dock stays open.
const SAND: Array[Vector2] = [
	Vector2(95.65, -83.8), Vector2(97.6, -82.2), Vector2(96.0, -82.0), Vector2(87.15, -83.0),
	Vector2(97.3, -84.1), Vector2(96.7, -80.6), Vector2(85.9, -81.9), Vector2(99.3, -81.9),
]
## Inside the rope, on screen between Odile's name and the teal umbrella, which hides the water behind it.
const BATHERS: Array[Vector2] = [
	Vector2(94.4, -86.5), Vector2(92.8, -86.5), Vector2(91.15, -86.5), Vector2(89.5, -86.5),
]
## The Commodore keeps this far south while they swim, between them and the shore.
const LANE_Z: float = -85.2
## Kestrel never takes the pack off, and it holds the whole shop.
const DRY: Array[String] = ["kestrel"]
## Along the dock from its end to the shore, after the swim.
const DECK_M: float = 5.6
const UP_S: float = 0.7

var view: PuckerLook.View
var elapsed: float = 0.0
var crowd: Array[NpcFigure] = []
var swimmer: NpcFigure
var escort: PuckerCommodore
var captions: Captions
var _home: String
var _lesson: String
var _beats: Array = TIMES.keys()
var _next: int = 0
var _start: Vector2
var _deck: Vector3
var _finished: bool = false
var _was_processing: bool
var _fading: Array[GeometryInstance3D] = []


static func words(key: String) -> String:
	return PuckerCase.line("opening_scene/" + key)


## Keep the cast's order, except for her teacher. A later story cannot introduce someone.
static func guests(farm: Node) -> Array[String]:
	var first: Dictionary[String, String] = {}
	for quest: Dictionary in QuestEngine.quests():
		var giver: String = quest.get("giver", "")
		if quest.get("kind") == "story" and not first.has(giver):
			first[giver] = quest["id"]
	var out: Array[String] = []
	for id: String in NpcFigure.IDS:
		if id == PuckerCase.NPC or not first.has(id) or not QuestEngine.is_done(farm, first[id]):
			continue
		if id == "rill":
			out.push_front(id)
		else:
			out.append(id)
	return out.slice(0, SAND.size())


func _ready() -> void:
	view = get_parent() as PuckerLook.View
	if not VerbPrompt.screen_held(get_tree()):
		_begin()
		_picture()


func _exit_tree() -> void:
	finish(true)


func finish(leaving: bool = false) -> void:
	if _finished:
		return
	_finished = true
	if captions != null:
		hide()
		captions.hide()
		view.odile_click.verb = NpcTalk.verb(PuckerCase.NPC)
		view.odile.act(FigurePoses.SIT, true)
		view.odile.set_process(_was_processing)
		view.odile.show()
		view.commodore.show()
		view._swim(0.0)
	# A farm that is put away and brought back must not bring a finished scene along.
	queue_free()
	if not leaving:
		get_parent().remove_child(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and captions != null:
		captions.hide()


func _process(delta: float) -> void:
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if view.current_stage != 7 or not standing is Vector3 or Vector2(standing.x, standing.z).distance_to(PuckerLake.CENTER) > PuckerLook.NEAR_M:
		finish()
		return
	if captions != null and elapsed >= TIMES.beach:
		_keep_clear()  # The lake goes on behind a panel, so he does too.
	if VerbPrompt.screen_held(get_tree()):
		if captions != null:
			captions.hide()
		return
	if captions == null:
		_begin()
	captions.show()
	elapsed += delta
	if elapsed >= TIMES.end:
		finish()
		return
	_picture()


func caption_height() -> float:
	return captions.height if captions != null and captions.visible else 0.0


## Once to the last picture. There, after a moment to read it, E ends the scene.
func skip() -> void:
	if captions == null:
		return
	if elapsed >= TIMES.walk + LAST_S:
		finish()
	elif elapsed < TIMES.walk:
		elapsed = TIMES.walk
		_back_in_chair()
		_next = _beats.find("walk")
		_picture()


func _figure(id: String) -> NpcFigure:
	var who := NpcFigure.make(id)
	for node: Node in who.get_children():
		if node is NameTag or node == who._icon:
			node.free()
	add_child(who)
	who.set_process(not GameSettings.reduced_effects())
	return who


func _begin() -> void:
	_home = PuckerCase.refuge_of(GameState.pucker_state)
	var ids := guests(GameState)
	_lesson = "rick" if "rill" in ids else "leaflet"
	for id: String in ids:
		var at := SAND[crowd.size()]
		var who := _figure(id)
		who.position = PuckerLook.on_ground(at)
		who.rotation.y = _yaw(PuckerLook.CHAIR_AT - at)
		# Eyes on the water until the whistle. Then everyone looks up at the chair.
		who.set_process(false)
		who._head.rotation.y = 0.55 * signf(PuckerLook.CHAIR_AT.x - at.x)
		crowd.append(who)
	_was_processing = view.odile.is_processing()
	view.odile_click.verb = words("skip")
	captions = Captions.new()
	add_child(captions)


static func _yaw(way: Vector2) -> float:
	return atan2(-way.x, -way.y)


func _picture() -> void:
	# Cross every cue even if a long frame straddles more than one.
	while _next < _beats.size() and elapsed >= TIMES[_beats[_next]]:
		_enter(_beats[_next])
		_next += 1
	var still := GameSettings.reduced_effects()
	if elapsed >= TIMES.swim and elapsed < TIMES.sign:
		var part: float = (elapsed - TIMES.swim) / (TIMES.sign - TIMES.swim)
		_swim(0.25 if still else part)
		captions.time(FINISH_S if still else floori(FINISH_S * part))
	if not still and elapsed >= TIMES.sign and elapsed < TIMES.climb:
		_along_dock(elapsed - TIMES.sign)
	if not still and elapsed >= TIMES.climb and elapsed < TIMES.beach:
		var rise: float = smoothstep(TIMES.climb, TIMES.beach, elapsed)
		swimmer.position = _foot().lerp(view.odile.position, rise)
	if not still and elapsed >= TIMES.fade:
		var fade: float = smoothstep(TIMES.fade, TIMES.gone, elapsed)
		captions.plate.modulate.a = 1.0 - fade
		for part: GeometryInstance3D in _fading:
			part.transparency = fade
	var world := get_viewport().get_parent() as PhoneWorldView
	captions.arrange(world.clear_rect().size if world != null else get_viewport().get_visible_rect().size)


func _enter(beat: String) -> void:
	match beat:
		"whistle":
			view.seated_gesture(FigurePoses.WHISTLE)
			captions.say(words(beat))
		"wait":
			for who: NpcFigure in crowd:
				who.advance(0.0)
				who.set_process(not GameSettings.reduced_effects())
			view.odile.act(FigurePoses.SIT, true)
			view.odile.set_process(not GameSettings.reduced_effects())
			captions.say(words("alone" if crowd.is_empty() else beat))
		"knee":
			captions.say(words(beat))
		"home":
			captions.say(words(_home))
		"watch":
			captions.say(words(beat), words("assumed"))
		"dock":
			_leave_chair()
		"swim", "turn":
			if beat == "swim":
				swimmer.act(FigurePoses.SWIM, true)
			captions.say(words(_lesson if beat == "swim" else beat))
		"sign":
			_swim(1.0)
			captions.say(words(beat), words("tested"))
			captions.time(FINISH_S)
		"climb":
			if not GameSettings.reduced_effects():
				swimmer.act("", true)
				swimmer.position = _foot()
				swimmer.rotation.y = 0.0
				swimmer.speed_mps = 1.0
		"beach":
			_back_in_chair()
			captions.say(words(_home + "_end"))
		"walk":
			captions.say(words(beat))
		"fade":
			_fading.assign(find_children("*", "GeometryInstance3D", true, false))
		"gone":
			for who: NpcFigure in crowd:
				who.hide()


func _foot() -> Vector3:
	return PuckerLook.on_ground(PuckerCase.ODILE_AT)


func _leave_chair() -> void:
	var dock: Node3D = view._features["dock"].get_node("DockSpot/Dock")
	var deck := to_local((dock.get_node("End") as Node3D).global_position)
	# Off the north side of End, beyond the piles. Turn short of the raft's west side.
	_start = Vector2(deck.x, deck.z - 2.0)
	view.odile.hide()
	view.commodore.hide()
	swimmer = _figure(PuckerCase.NPC)
	_deck = deck
	swimmer.position = deck
	swimmer.rotation.y = _yaw(PuckerLook.RAFT_AT - _start)
	escort = PuckerCommodore.make()
	add_child(escort)
	escort.position = PuckerLook.on_water(_start + Vector2.UP, -0.12)
	for who: NpcFigure in crowd:
		who.rotation.y = _yaw(_start - Vector2(who.position.x, who.position.z))


func _swim(part: float) -> void:
	var turn := PuckerLook.RAFT_AT + Vector2(-2.2, 0.7)
	var at := _start.lerp(turn, 1.0 - absf(2.0 * part - 1.0))
	var yaw := _yaw(turn - _start) + (PI if part >= 0.5 else 0.0)
	swimmer.position = PuckerLook.on_water(at)
	swimmer.rotation.y = yaw
	escort.position = PuckerLook.on_water(at + Vector2.UP * 0.85, -0.12)
	escort.rotation.y = yaw


## Up at the end of the dock and back along it on foot, certificate and all.
func _along_dock(spent: float) -> void:
	if spent < UP_S:
		swimmer.position = PuckerLook.on_water(_start).lerp(_deck, smoothstep(0.0, UP_S, spent))
		return
	if swimmer.speed_mps == 0.0:
		swimmer.act("", true)
		swimmer.speed_mps = DECK_M / (TIMES.climb - TIMES.sign - UP_S)
		swimmer.rotation.y = _yaw(Vector2.LEFT)
	swimmer.position = _deck + Vector3.LEFT * swimmer.speed_mps * (spent - UP_S)


## The Commodore's own round, with its north side held in the lane until the guests are gone.
func _keep_clear() -> void:
	view._swim(0.0)
	var at := view.commodore.position
	at.z = lerpf(maxf(at.z, LANE_Z), at.z, smoothstep(TIMES.gone, TIMES.end, elapsed))
	view.commodore.position = at


func _back_in_chair() -> void:
	if is_instance_valid(swimmer):
		swimmer.free()
		escort.free()
		swimmer = null
		escort = null
	view.odile.act(FigurePoses.SIT, true)
	view.odile.set_process(not GameSettings.reduced_effects())
	view.odile.show()
	view.commodore.show()
	_keep_clear()
	var wet: int = 0
	for i: int in crowd.size():
		var who := crowd[i]
		who.set_process(not GameSettings.reduced_effects())
		if wet < BATHERS.size() and not who.npc_id in DRY:
			who.position = PuckerLook.on_water(BATHERS[wet])
			wet += 1
			who.rotation.y = -PI * 0.5
			who.act(FigurePoses.SWIM, true)
		else:
			who.rotation.y = _yaw(PuckerLook.CHAIR_AT - SAND[i])
			who.act(FigurePoses.WAVE, true)


## Inside the world viewport so the phone stays clear. Just labels, no focus or input.
class Captions extends CanvasLayer:
	var plate: Label
	var paper: Label
	var clock: Label
	var height: float = 0.0


	func _ready() -> void:
		layer = 40
		plate = _label(ScopeTheme.INK, 23, ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 12, 12))
		plate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paper = _label(ScopeTheme.CARD_INK, 23, ScopeTheme.box(PuckerBenchUI.PAPER, ScopeTheme.ENAMEL_LIP, 3, 4, 12))
		clock = _label(ScopeTheme.TEAL, 28, ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 12, 8))
		clock.custom_minimum_size.x = 210.0


	func _label(ink: Color, pixels: int, style: StyleBox) -> Label:
		var label := PlanBoardUI._label("", ink, pixels)
		label.theme = ScopeTheme.theme()
		label.add_theme_stylebox_override(&"normal", style)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		return label


	func say(line: String, certificate: String = "") -> void:
		plate.text = line
		paper.text = certificate
		paper.visible = certificate != ""
		clock.hide()


	func time(seconds: int) -> void:
		clock.show()
		clock.text = PuckerCase.line("opening_scene/clock").format({
			"m": SP811.integer(floori(seconds / 60.0)), "s": SP811.integer(seconds % 60).pad_zeros(2),
		})


	func arrange(room: Vector2) -> void:
		plate.size = Vector2(minf(760.0, room.x - 36.0), 0.0)
		plate.size.y = plate.get_minimum_size().y
		plate.position = Vector2((room.x - plate.size.x) * 0.5, room.y - 104.0 - plate.size.y)
		var top: float = plate.position.y
		for item: Label in [paper, clock]:
			if item.visible:
				item.reset_size()
				top -= item.size.y + 8.0
				item.position = Vector2((room.x - item.size.x) * 0.5, top)
		height = room.y - top
