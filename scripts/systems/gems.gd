class_name Gems
extends RefCounted
## Rough gem stones: who finds one, the pouch, the cut and the sale. Numbers are in data/gems.json.

const PATH: String = "res://data/gems.json"
const CUT_PICTURE: String = "res://assets/ui/gems/cut_%s.png"
const POCKET_PLACE: String = "farm_pocket"
const FULL_TEXT: String = "Your gem pouch is full. You had to leave a rough stone behind."
const STALE_TEXT: String = "That stone isn't there any more. Check your pouch again."
const WRONG_TEXT: String = "I checked this one and it isn't %s. Measure it again and I'll take another look."
# Hard caps on a save. The pouch limit in the data may be tuned below them.
const MAX_SAVED_ROWS: int = 200
const MAX_SAVED_CARAT_TENTHS: int = 1000
const NOTICE_SECONDS: float = 6.0
## Entries in `gem_state` that belong to the farm, not a player.
const SHARED_KEYS: Array[String] = [GemCase.KEY, GemOrders.KEY, Smithing.KEY, LinBasket.KEY, StationProjects.KEY, FinishedSets.KEY, LabVisits.KEY, KeptSpots.KEY, ShownFirst.KEY, Camp.PAID_KEY, HomeDecor.KEY, TownWaterPlay.KEY]

static var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))


static func data() -> Dictionary:
	return _data


static func rough(gem: String) -> String:
	return str(_data.gems[gem].rough)


static func picture(gem: String) -> Texture2D:
	var path: String = _data.gems.get(gem, {}).get("icon", "")
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## What a player's stone looks like on every screen. It follows the name they gave it, right or wrong.
## Before that, gems with the same rough name share one picture, so it never says which gem this is.
## A cut stone has a picture of the finished gem.
static func picture_of(row: Dictionary) -> Texture2D:
	if row.has("named"):
		if row.has("cut_grade"):
			return load(CUT_PICTURE % row.named) as Texture2D
		return picture(row.named)
	var shared: String = _data.shared_icons.get(rough(row.gem), "")
	return load(shared) as Texture2D if shared != "" else picture(row.gem)


static func thumbnail(row: Dictionary, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = picture_of(row)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2.ONE * side
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


static func limit() -> int:
	return int(_data.pouch_limit)


static func pouch(farm: Node, who: String) -> Array:
	return farm.gem_state.get(who, {}).get("stones", [])


static func missed(farm: Node, who: String) -> int:
	return int(farm.gem_state.get(who, {}).get("missed", 0))


static func price(row: Dictionary) -> int:
	# Before it is named, weight alone, so a price never says which gem it is.
	# A clean stone pays a little more. A cut stone's price per carat follows its grade.
	var each: float = float(_data.gems[row.named].named_per_carat if row.has("named") else _data.price_per_carat)
	if row.has("cut_grade"):
		each *= lerpf(float(_data.cut_low), float(_data.cut_high), float(row.cut_grade) / 100.0)
	var worth: float = float(_data.price_base) + each * float(tenths(row)) / 10.0
	if row.has("clean"):
		worth *= 1.0 + float(_data.clean_bonus_pct) / 100.0
	if weighed(row):
		worth *= 1.0 + float(_data.weighed_bonus_pct) / 100.0
	return roundi(worth)


## What the player may be told this stone is: the name they gave it, or how it looks.
static func label(row: Dictionary) -> String:
	return str(_data.gems[row.named].name) if row.has("named") else rough(row.gem)


## "a peridot", "an emerald".
static func with_article(gem: String) -> String:
	var word: String = str(_data.gems[gem].name).to_lower()
	return ("an " if word[0] in "aeiou" else "a ") + word


static func weighed(row: Dictionary) -> bool:
	return row.has("density")


## The weight the stone has now, in tenths of a carat. A cut stone is lighter than the one that was found.
static func tenths(row: Dictionary) -> int:
	return int(row.cut_tenths) if row.has("cut_tenths") else int(row.carat_tenths)


## The exact weight once the stone has been weighed. Before that, a whole number of carats.
static func carats(row: Dictionary) -> String:
	return carats_of([row])


## The weight of several stones together. One stone nobody has weighed makes it a rough figure.
static func carats_of(rows: Array) -> String:
	if rows.all(weighed):
		var total: int = 0
		for row: Dictionary in rows:
			total += tenths(row)
		return "%s carats" % SP811.number(total / 10.0, 1)
	# Each stone is rounded by itself, so the total can't give an exact weight away.
	var about: int = 0
	for row: Dictionary in rows:
		about += maxi(1, roundi(tenths(row) / 10.0))
	return "about %d carat%s" % [about, "" if about == 1 else "s"]


## The five fields a stone is found with. They never change, so they say whether two rows are one stone.
static func base_stamp(row: Dictionary) -> String:
	return "%s|%d|%d|%s|%d" % [row.gem, row.carat_tenths, row.clarity, row.place, row.day]


## The row as a player saw it. Changes to the stone or its paperwork make an older card stale.
static func stamp(row: Dictionary) -> String:
	var seen: String = "%s|%s|%s" % [base_stamp(row), row.get("named", ""), row.get("density", "")]
	if row.has("clean"):
		seen += "|clean|%s|%s" % [row.get("cut_tenths", ""), row.get("cut_grade", "")]
	return seen


static func known_place(place: String) -> bool:
	for gem: Dictionary in _data.gems.values():
		if gem.places.has(place):
			return true
	return false


## Where a named stone is most often found. A rough stone says nothing, and a wrong name says that name's line.
static func home_line(row: Dictionary) -> String:
	if not row.has("named"):
		return ""
	return str(_data.gems.get(str(row.named), {}).get("home", ""))


## A place listed in place_chance_pct uses that chance. The farm pocket uses pocket_chance_pct. Every other place uses seam_chance_pct.
static func _chance(place: String) -> int:
	var listed: Variant = _data.get("place_chance_pct", {}).get(place)
	if listed is float or listed is int:
		return int(listed)
	return int(_data.pocket_chance_pct if place == POCKET_PLACE else _data.seam_chance_pct)


## The stone this spot holds on `day`, or {}. The same question always has the same answer.
static func roll(world_seed: int, place: String, spot: String, day: int) -> Dictionary:
	var total: int = 0
	for gem: Dictionary in _data.gems.values():
		total += int(gem.places.get(place, 0))
	var base: int = ZoneDepth.stream(world_seed, "gem/%s/%s" % [place, spot], 0, day)
	var chance: int = _chance(place)
	if total <= 0 or ZoneDepth.draw(base, 0, 100) >= chance:
		return {}
	var pick: int = ZoneDepth.draw(base, 1, total)
	for id: String in _data.gems:
		pick -= int(_data.gems[id].places.get(place, 0))
		if pick < 0:
			var low: int = int(_data.carat_tenths_min)
			return {"gem": id, "carat_tenths": low + ZoneDepth.draw(base, 2, int(_data.carat_tenths_max) - low + 1),
				"clarity": ZoneDepth.draw(base, 3, 1001), "place": place, "day": day}
	return {}


static func can_hold_pouch(farm: Node, who: String) -> bool:
	return farm.gem_state.has(who) or players_in(farm.gem_state) < Cooking.MAX_PLAYERS_SAVED


## Host: puts this spot's stone, if it has one, in the player's pouch.
static func find(farm: Node, place: String, spot: String, player_id: String) -> void:
	var who: String = farm._player(player_id)
	if FarmCommands.guest or who == farm.MANAGER_ID or farm.robots.has(who):
		return
	var row: Dictionary = roll(farm.world_seed, place, spot, GameClock.get_day_index())
	if row.is_empty():
		return
	var mark := base_stamp(row)
	var displayed := GemCase.stone(farm, row.gem)
	if not displayed.is_empty() and base_stamp(displayed) == mark:
		return
	for holder: String in farm.gem_state:
		# A named, weighed, cleaned or cut stone still came from this spot.
		if pouch(farm, holder).any(func(had: Dictionary) -> bool: return base_stamp(had) == mark):
			return
	# A stone set in a tool is already out in the world too.
	if _set_stamps(farm.gem_state).has(mark):
		return
	# The same cap a load has, so a save can always be read back.
	if not can_hold_pouch(farm, who):
		return
	if pouch(farm, who).size() >= limit():
		farm.gem_state.get_or_add(who, {})["missed"] = missed(farm, who) + 1
	else:
		farm.gem_state.get_or_add(who, {}).get_or_add("stones", []).append(row)
	farm.gem_pouch_changed.emit()


## Takes what the pouch holds now as already told (a load, a join or a resync).
static func saw(farm: Node) -> void:
	var who: String = farm.local_player_id
	farm._gem_seen = Vector2i(pouch(farm, who).size(), missed(farm, who))


## The one place a find is told, on the finder's own screen.
static func tell(farm: Node) -> void:
	var seen: Vector2i = farm._gem_seen
	saw(farm)
	var now: Vector2i = farm._gem_seen
	# One update can bring a guest both. The full pouch comes last, as it does for the host.
	if now.y > seen.y:
		farm.gem_notice.emit(FULL_TEXT)
	elif now.x > seen.x:
		var last: Dictionary = pouch(farm, farm.local_player_id).back()
		if last.has("cut_tenths"):  # A stone back from the case.
			return
		farm.gem_notice.emit("You found a %s. It's in your gem pouch." % rough(last.gem).to_lower())


## A line over whatever scene is open, since mines and caves have no shared message strip.
static func show_notice(words: String, tree: SceneTree) -> void:
	# A second find can arrive while the previous card is still on screen.
	tree.call_group(&"gem_notice", &"queue_free")
	var layer := CanvasLayer.new()
	layer.layer = 92
	layer.add_to_group(&"gem_notice")
	var label := NotebookUI._words(words, NotebookSticker.INK, 23)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 2, 8, 12))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 90.0
	card.pivot_offset_ratio = Vector2(0.5, 0)
	card.scale = Vector2.ONE * maxf(1.0, 0.85 / tree.root.get_stretch_transform().get_scale().y)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stones := pouch(GameState, GameState.local_player_id)
	if words != FULL_TEXT and not stones.is_empty():
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override(&"separation", 12)
		line.add_child(thumbnail(stones.back(), 96))
		line.add_child(label)
		card.add_child(line)
	else:
		card.add_child(label)
	layer.add_child(card)
	tree.root.add_child(layer)
	tree.create_timer(NOTICE_SECONDS).timeout.connect(layer.queue_free)


## Host: sells the stone at `index` if it is still the one the seller saw. The counter is checked first.
static func sell(farm: Node, who: String, index: int, row_seen: String) -> Dictionary:
	var rows: Array = pouch(farm, who)
	if index < 0 or index >= rows.size() or stamp(rows[index]) != row_seen:
		return Fishing._no_sale(STALE_TEXT)
	var row: Dictionary = rows[index]
	var wrong := clear_wrong_name(farm, row)
	if wrong != "":
		return Fishing._no_sale(wrong)
	var credits: int = price(row)
	_remove_stone(farm, who, rows, index)
	farm.add_credits(credits)
	farm.gem_pouch_changed.emit()
	return {"ok": true, "reason": "", "credits": credits, "sold": []}


## An incorrect label comes off before a buyer considers the stone.
static func clear_wrong_name(farm: Node, row: Dictionary) -> String:
	if row.get("named", row.gem) == row.gem:
		return ""
	var wrong := with_article(row.named)
	row.erase("named")
	farm.gem_pouch_changed.emit()
	return WRONG_TEXT % wrong


## Host: gives away the first cut stone in this pouch that still has stamp `seen`.
## "" once the stone has been taken. STALE_TEXT when none matches, or the match is not cut.
static func give(farm: Node, who: String, seen: String) -> String:
	var rows: Array = pouch(farm, who)
	for index: int in rows.size():
		var row: Dictionary = rows[index]
		if stamp(row) != seen:
			continue
		if not row.has("cut_tenths"):
			return STALE_TEXT
		_remove_stone(farm, who, rows, index)
		farm.gem_pouch_changed.emit()
		return ""
	return STALE_TEXT


## An entry with nothing to remember would only use up the cap. A missed count stays.
static func _remove_stone(farm: Node, who: String, rows: Array, index: int) -> void:
	rows.remove_at(index)
	if rows.is_empty() and missed(farm, who) == 0:
		farm.gem_state.erase(who)


static func _whole(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high


## How many players have an entry. The shared entries are not players.
static func players_in(state: Dictionary) -> int:
	return state.size() - SHARED_KEYS.filter(func(key: String) -> bool: return state.has(key)).size()


## Why a saved `gem_state` cannot load, or "".
static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary or players_in(saved) > Cooking.MAX_PLAYERS_SAVED:
		return "must be a dictionary of players."
	var pastime_problem := TownWaterPlay.state_problem(saved.get(TownWaterPlay.KEY, {}))
	if pastime_problem != "":
		return pastime_problem
	var smith_problem := Smithing.state_problem(saved.get(Smithing.KEY, {}))
	if smith_problem != "":
		return smith_problem
	var case_problem := GemCase.state_problem(saved.get(GemCase.KEY, {}))
	if case_problem != "":
		return case_problem
	var displayed: Dictionary = saved.get(GemCase.KEY, {})
	var set_stamps := _set_stamps(saved)
	for who: Variant in saved:
		if not who is String or who == "" or who.length() > CoopSession.MAX_TEXT:
			return "has a player id that is not valid."
		if who in SHARED_KEYS:
			continue
		var entry: Variant = saved[who]
		if not entry is Dictionary or not entry.keys().all(func(key: Variant) -> bool: return key is String and key in ["stones", "missed"]):
			return "has a player entry that is not known."
		var rows: Variant = entry.get("stones", [])
		if not rows is Array or rows.size() > MAX_SAVED_ROWS:
			return "has a pouch that is not a short list."
		for row: Variant in rows:
			var problem := row_problem(row)
			if problem != "":
				return problem
			var on_show: Dictionary = displayed.get(row.gem, {})
			if not on_show.is_empty() and base_stamp(on_show) == base_stamp(row):
				return "holds the same stone in the case and a pouch."
			if set_stamps.has(base_stamp(row)):
				return "holds the same stone in a tool and a pouch."
		if not _whole(entry.get("missed", 0), 0, 1000000000):
			return "has a count that is not valid."
	for cushion: Variant in displayed.values():
		if not cushion.is_empty() and set_stamps.has(base_stamp(cushion)):
			return "holds the same stone in a tool and the case."
	return ""


## The stones on the racks in a live or already validated smith's book.
static func _set_stamps(saved: Dictionary) -> Dictionary:
	var stamps: Dictionary = {}
	for rack: Array in saved.get(Smithing.KEY, {}).get("tools", {}).values():
		for row: Dictionary in rack:
			if row.has("gem"):
				stamps[base_stamp(row.gem)] = true
	return stamps


static func row_problem(row: Variant) -> String:
	if not row is Dictionary:
		return "holds a stone that is not known."
	var extras: int = int(row.has("named")) + int(row.has("density")) + int(row.has("clean")) + int(row.has("cut_tenths")) + int(row.has("cut_grade"))
	if row.size() != 5 + extras or int(row.has("cut_tenths")) != int(row.has("cut_grade")) or not row.get("gem") is String \
			or not _data.gems.has(row.gem) or not row.get("place") is String or not known_place(row.place):
		return "holds a stone that is not known."
	if row.has("named") and (not row.named is String or not _data.gems.has(row.named) or rough(row.named) != rough(row.gem)):
		return "holds a stone with a name that does not fit it."
	if row.has("clean") and (not row.clean is bool or not row.clean):
		return "holds a stone that is not known."
	if not _whole(row.get("carat_tenths"), 1, MAX_SAVED_CARAT_TENTHS) or not _whole(row.get("clarity"), 0, 1000) \
			or not _whole(row.get("day"), 0, 1000000000):
		return "holds a stone with a number out of range."
	if row.has("cut_tenths") and (not row.has("clean") or str(row.get("named", "")) != str(row.gem) \
			or not _whole(row.cut_tenths, 1, int(row.carat_tenths)) or not _whole(row.cut_grade, 0, 100)):
		return "holds a stone with a cut that is not valid."
	if row.has("density") and not _whole(row.density, CaratBalance.num("density_min"), CaratBalance.num("density_max")):
		return "holds a stone with a density out of range."
	return ""
