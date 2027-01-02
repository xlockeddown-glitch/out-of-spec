extends Node
## Shows every new level: a small card for this screen's player (LevelCard) and a firework over
## whoever it is (LevelSpark), here or on a friend's screen. An autoload, so each place a player
## can stand in is served alike. A place only joins the group PLAYER_FINDER with two things:
## `camera`, and `node_of`, which says what a player is shown as there.
## It only listens to GameState.skill_leveled: nothing is saved or sent.
## Every time here is [PLACEHOLDER].

## A card or a firework began, for the tests.
signal card_shown(skill: String, level: int, small: bool)
signal spark_shown(player_id: String, skill: String, tier: int)

const PLAYER_FINDER: StringName = &"player_finder"
## A farm that has just come in brings no news for this long.
const HUSH_S: float = 0.5
const CARD_S: float = 3.4
const CARD_WITH_NEWS_S: float = 5.5
const CARD_SMALL_S: float = 2.6
## With another one waiting, a card and its firework get this long.
const NEXT_S: float = 1.5
## Between two meshes built ahead of time, in frames.
const WARM_EVERY: int = 5

## News for this player's card, and for friends' fireworks: [{player, skill, from, level}].
var _mine: Array[Dictionary] = []
var _theirs: Array[Dictionary] = []
## The one firework kept back while a page is open.
var _held: Dictionary = {}
var _card: LevelCard
## Player -> the firework over them.
var _sparks: Dictionary[String, LevelSpark] = {}
var _hush_s: float = 0.0
var _to_warm: Array[String] = []
var _warm_in: int = 60
var _drawn_once: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.skill_leveled.connect(_on_leveled)
	GameState.farm_loaded.connect(forget)
	if DisplayServer.get_name() != "headless":
		_to_warm = GameState.skill_ids()
	else:
		_drawn_once = true


## A load and a guest's first sync: what is there now is not news.
func forget() -> void:
	_mine.clear()
	_theirs.clear()
	_held.clear()
	_hush_s = HUSH_S
	if is_instance_valid(_card):
		_card.queue_free()
	_card = null
	for player_id: String in _sparks:
		if is_instance_valid(_sparks[player_id]):
			_sparks[player_id].queue_free()
	_sparks.clear()


func _on_leveled(player_id: String, skill: String, level: int) -> void:
	if _hush_s > 0.0 or LevelSpark.record(skill).is_empty():
		return
	var from: int = GameState._previous_level if GameState._previous_level > 0 else level - 1
	var news := {"player": player_id, "skill": skill, "from": from, "level": level}
	# A level of the whole farm is everyone's.
	_wait(_mine if player_id == "" or player_id == GameState.local_player_id else _theirs, news)


## Several levels of one skill are one piece of news, about the last of them.
static func _wait(line: Array[Dictionary], news: Dictionary) -> void:
	for other: Dictionary in line:
		if other["player"] == news["player"] and other["skill"] == news["skill"]:
			other["level"] = maxi(other["level"], news["level"])
			other["from"] = mini(other["from"], news["from"])
			return
	line.append(news)


func _process(delta: float) -> void:
	_hush_s = maxf(0.0, _hush_s - delta)
	_warm_one()
	if _mine.is_empty() and _theirs.is_empty() and _held.is_empty() and _card == null:
		return
	for player_id: String in _sparks.keys():
		if not is_instance_valid(_sparks[player_id]):
			_sparks.erase(player_id)
	if get_tree().paused or SceneSwitcher.is_busy() or SceneSwitcher.swap_pending() or _taking_photos():
		if is_instance_valid(_card):
			_card.visible = false
		return
	var page: bool = QuestsUI.other_panel_open(get_tree())
	var wait_for_page: bool = page and PhoneZoom.is_small()
	if is_instance_valid(_card):
		_card.visible = not wait_for_page
		if not wait_for_page:
			_card.middle_px = _middle_px()
			if page and not _card.small:
				_card.make_small(CARD_SMALL_S)
	else:
		_card = null
	if not wait_for_page:
		_next_of_mine(page)
	_next_of_theirs()


func _next_of_mine(page: bool) -> void:
	if not _mine.is_empty() and _card != null:
		_card.hurry(NEXT_S)
		return
	if _mine.is_empty():
		if not page and not _held.is_empty() and _sparks.is_empty():
			var kept: Dictionary = _held
			_held = {}
			_fire(kept, false)
		return
	if not page and not _free_for_mine(_mine[0]["player"]):
		return
	var news: Dictionary = _mine.pop_front()
	var tier: int = LevelSpark.tier_of(news["from"], news["level"])
	var rewards: String = _rewards(news)
	var keep_s: float = CARD_SMALL_S if page else CARD_WITH_NEWS_S if rewards != "" else CARD_S
	_card = LevelCard.make(news["skill"], news["level"], rewards, tier, page, keep_s)
	_card.middle_px = _middle_px()
	add_child(_card)
	card_shown.emit(news["skill"], news["level"], page)
	if page:
		EverydaySounds.ask(&"level_soft")
		if _held.is_empty() or tier >= LevelSpark.tier_of(_held["from"], _held["level"]):
			_held = news
		return
	# One is enough, unless the one kept back is the greater: that one comes after this.
	if not _held.is_empty() and tier >= LevelSpark.tier_of(_held["from"], _held["level"]):
		_held = {}
	_fire(news, not _mine.is_empty())


func _next_of_theirs() -> void:
	for news: Dictionary in _theirs.duplicate():
		if _free_for_mine(news["player"]):
			_theirs.erase(news)
			_fire(news, _theirs.any(func(other: Dictionary) -> bool: return other["player"] == news["player"]))


func _free_for_mine(player_id: String) -> bool:
	return _sparks.is_empty() if player_id == "" else not _sparks.has(player_id)


## What the levels bring, without the line that says which level it is.
static func _rewards(news: Dictionary) -> String:
	var said: String = GameState.skill_up_text(news["skill"], news["level"], news["from"])
	return said.substr(said.find(".") + 1).strip_edges()


func _fire(news: Dictionary, short: bool) -> void:
	var tier: int = LevelSpark.tier_of(news["from"], news["level"])
	var finder: Node = _finder()
	if finder == null:
		return
	var heard: LevelSpark = null
	for player_id: String in CoopSession.players if news["player"] == "" and not CoopSession.players.is_empty() else [news["player"] if news["player"] != "" else GameState.local_player_id]:
		var figure: Node3D = _shown_here(finder, player_id)
		if figure == null:
			continue
		var spark := LevelSpark.make(news["skill"], tier, figure, finder.camera, hash([player_id, news["skill"], news["level"]]), short, GameSettings.reduced_effects())
		_sparks[player_id] = spark
		finder.add_child(spark)
		spark_shown.emit(player_id, news["skill"], tier)
		heard = spark
	if heard != null:
		# The pop comes as the firework opens; one that is taken away first makes no sound.
		heard.create_tween().tween_callback(EverydaySounds.ask.bind(&"level_grand" if tier > LevelSpark.PLAIN else &"level")).set_delay(LevelSpark.seconds("rise_s") if not heard.calm else 0.0)


## Who knows where the players stand in the scene that is open, or null.
func _finder() -> Node:
	for node: Node in get_tree().get_nodes_in_group(PLAYER_FINDER):
		if not node.is_queued_for_deletion() and is_instance_valid(node.camera) and (node.node_of as Callable).is_valid():
			return node
	return null


## Whether this screen's player has a firework over them now.
func over_me() -> bool:
	return is_instance_valid(_sparks.get(GameState.local_player_id))


## Where the character stands across the screen: the middle of what the phone leaves free.
func _middle_px() -> float:
	var finder: Node = _finder()
	var view: PhoneWorldView = finder.camera.get_viewport().get_parent() as PhoneWorldView if finder != null else null
	if view == null:
		return get_tree().root.get_visible_rect().size.x / 2.0
	return view.global_position.x + view.clear_rect().get_center().x


## What a player is shown as in the open scene, or null. A friend somewhere else has nothing
## here, though their parked rover may be.
static func _shown_here(finder: Node, player_id: String) -> Node3D:
	var markers: PingMarkers = finder as PingMarkers
	if markers != null and player_id != GameState.local_player_id and (GameState.place_of(player_id) != markers.place or GameState.depth_of(player_id) != markers.depth):
		return null
	var figure: Node3D = finder.node_of.call(player_id) as Node3D
	return figure if figure != null and figure.is_inside_tree() and figure.is_visible_in_tree() else null


func _taking_photos() -> bool:
	return get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP).any(func(node: Node) -> bool:
		return node.get_parent() is PhotoMode)


## Builds the meshes a little at a time while nothing happens, and has the card draw them once
## where nobody sees it, so that the first firework does not hold up the game.
func _warm_one() -> void:
	if _to_warm.is_empty() and _drawn_once:
		return
	_warm_in -= 1
	if _warm_in > 0 or SceneSwitcher.is_busy():
		return
	_warm_in = WARM_EVERY
	# The title screen has nobody to draw it over, however long it stays open.
	var finder: Node = _finder() if not _drawn_once else null
	var figure: Node3D = _shown_here(finder, GameState.local_player_id) if finder != null else null
	if figure != null:
		_drawn_once = true
		var spark := LevelSpark.make(GameState.skill_ids()[0], LevelSpark.PLAIN, figure, finder.camera, 1)
		spark.length_s = 0.1  # two or three frames of it, each piece too small to see
		finder.add_child(spark)
	if not _to_warm.is_empty():
		LevelSpark.warm(_to_warm.pop_back())
