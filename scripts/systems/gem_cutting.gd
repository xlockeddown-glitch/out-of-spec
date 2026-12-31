class_name GemCutting
extends RefCounted
## The rules of cleaning and cutting a gem. Numbers are in data/gems.json.
## The gauge's true error is used here. A player only ever sees the observed error.

const ID: String = "facet_gauge"
const BLOCK_ID: String = "angle_block"
const NOT_OWNED: String = "Buy the angle block from Bram first. The gauge comes with it."
const NOT_HERE: String = "Use the faceting wheel in the dome."
const CLEAN_NOT_HERE: String = "Brush the stone clean in the dome."
const ALREADY_CLEAN: String = "This stone is already clean."
const NOT_CLEAN: String = "Brush this stone clean first."
const UNNAMED: String = "Find out which gem this is first. The refractometer can tell you."
const WRONG_NAME: String = "This doesn't cut like %s. Measure it again on the refractometer."
const BAD_STYLE: String = "Pick a large cut or a bright cut."
const BAD_SETTING: String = "Set the angle to a real number the gauge can show."
const BAD_DOME: String = "Set how far off center the dome sits, from 0 to 100."
const BAD_POLISH: String = "Set the polish from 0 to 100."
const ALREADY_CUT: String = "This stone is already cut."


static func numbers() -> Dictionary:
	return Gems.data().cutting


static func domed(gem: String) -> bool:
	return str(Gems.data().gems[gem].get("cut", "")) == "dome"


## The crown angle that suits this gem, in degrees. It uses the middle of the index range.
static func best_angle(gem: String) -> float:
	var row: Dictionary = Gems.data().gems[gem]
	var mid: float = (float(row.index_low) + float(row.index_high)) / 2.0
	var book: Dictionary = numbers()
	return float(book.crown) - (mid - float(book.reference_index)) * float(book.index_slope)


## The gauge setting, in tenths of a degree, for that angle.
static func setting_for(gem: String) -> int:
	return roundi(best_angle(gem) * 10.0)


## The weight a cut leaves, in tenths. The first cut keeps a share of the found weight.
## Cutting again takes a smaller share off the weight it has now.
static func kept(current: int, style: String, again: bool) -> int:
	var book: Dictionary = numbers()
	if again:
		var loss: int = maxi(int(book.min_tenth), roundi(float(current) * float(book.recut_off_pct) / 100.0))
		return current - loss
	var pct: float = float(book.large_keep_pct if style == "large" else book.bright_keep_pct)
	return maxi(int(book.min_tenth), roundi(float(current) * pct / 100.0))


static func word(grade: int) -> String:
	var book: Dictionary = numbers()
	var names: Array = book.grade_words
	var at: Array = book.grade_at
	var found: String = str(names[0])
	for i: int in names.size():
		if grade >= int(at[i]):
			found = str(names[i])
	return found


static func answer(tenths_now: int, grade: int) -> String:
	return "The stone is now %s carats. The cut is %s." % [SP811.number(float(tenths_now) / 10.0, 1), word(grade)]


## What has been done to a stone, for the end of its line in a list. "" for a stone as it was found.
static func state_words(row: Dictionary) -> String:
	if row.has("cut_grade"):
		return ", %s cut" % word(int(row.cut_grade))
	return ", clean" if row.has("clean") else ""


static func too_small() -> String:
	return "Another cut would leave less than %s carats. This stone stays as it is." % SP811.number(float(numbers().recut_floor) / 10.0, 1)


## A clean, or a cut that reported the new weight. A wrong name is not one: it only takes the name off.
static func worked(reply: String) -> bool:
	return reply == "" or reply.begins_with("The stone is now")


static func use_problem(farm: Node, who: String) -> String:
	if not farm.is_in_service(ID):
		return NOT_OWNED
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	return TagOut.refusal(farm, ID)


## Host: brushes one of the player's own stones. Any refusal changes nothing. "" when it worked.
static func clean_gem(farm: Node, who: String, index: int, row_seen: String) -> String:
	if farm.place_of(who) != ZonePresence.DOME:
		return CLEAN_NOT_HERE
	var rows: Array = Gems.pouch(farm, who)
	if index < 0 or index >= rows.size() or Gems.stamp(rows[index]) != row_seen:
		return Gems.STALE_TEXT
	var row: Dictionary = rows[index]
	if row.has("clean"):
		return ALREADY_CLEAN
	row["clean"] = true
	farm.gem_pouch_changed.emit()
	return ""


## Host: cuts one of the player's own stones. A bad value or any other refusal changes nothing,
## except a wrong name, which comes off and leaves the weight as it was.
static func cut_gem(farm: Node, who: String, index: int, row_seen: String, style: String, setting: int, polish: int) -> String:
	var problem: String = use_problem(farm, who)
	if problem != "":
		return problem
	var rows: Array = Gems.pouch(farm, who)
	if index < 0 or index >= rows.size() or Gems.stamp(rows[index]) != row_seen:
		return Gems.STALE_TEXT
	var row: Dictionary = rows[index]
	var book: Dictionary = numbers()
	if style not in ["large", "bright"]:
		return BAD_STYLE
	if setting < 0 or setting > int(book.setting_max_tenths):
		return BAD_SETTING
	if polish < 0 or polish > int(book.polish_max):
		return BAD_POLISH
	if not row.has("clean"):
		return NOT_CLEAN
	if not row.has("named"):
		return UNNAMED
	if str(row.named) != str(row.gem):
		var called: String = Gems.with_article(str(row.named))
		row.erase("named")
		farm.gem_pouch_changed.emit()
		return WRONG_NAME % called
	# After the name: a domed gem with a faceted gem's name is sent a wheel angle, and the name is what's wrong.
	var dome: bool = domed(str(row.gem))
	if dome and setting > int(book.dome_setting_max):
		return BAD_DOME
	var again: bool = row.has("cut_tenths")
	var next: int = kept(Gems.tenths(row), style, again)
	if again and next < int(book.recut_floor):
		return too_small()
	var miss: float = float(setting) if dome else absf(float(setting) / 10.0 - farm.get_sensor(ID).error - best_angle(str(row.gem)))
	var allowance: float = float(book.dome_allowance if dome else book.facet_allowance)
	var far: float = float(book.dome_far if dome else book.facet_far)
	var peak: float = float(book.fit_peak)
	var fit_value: float = peak
	if miss > allowance:
		fit_value = float(book.fit_floor) if miss >= far else lerpf(peak, float(book.fit_floor), (miss - allowance) / (far - allowance))
	var cap: int = int(book.large_grade_cap if style == "large" else book.bright_grade_cap)
	var grade: int = mini(cap, roundi(fit_value * float(polish) / peak))
	row["cut_tenths"] = next
	row["cut_grade"] = grade
	farm.gem_pouch_changed.emit()
	return answer(next, grade)
