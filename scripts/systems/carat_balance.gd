class_name CaratBalance
extends RefCounted
## The rules of the carat balance: a stone's density, the two weighings, and writing the weight on a stone.
## Weights on the pan are whole tenths of a carat, the rider is whole thousandths. Numbers are in data/gems.json.

const ID: String = "carat_balance"
const WEIGHTS_ID: String = "carat_weights"
const NOT_OWNED: String = "Buy the carat weights from Bram first. The balance comes with them."
const NOT_HERE: String = "Use the carat balance in the dome."
const NOT_MATCHED: String = "The brass weights don't match this stone. Weigh it in air again."
const NOT_LEVEL: String = "The beam isn't level yet. Slide the rider until it is."
const NO_MATCH: String = "This density doesn't match any gem on the chart. The balance may need calibrating."
const SMALL: String = "Small stones are harder to tell apart this way."
const MISNAMED: String = "This doesn't fit %s. Measure it again on the refractometer."


static func num(key: String) -> int:
	return int(Gems.data().carat_balance[key])


## The brass weights in the box, in tenths of a carat.
static func brass() -> Array[int]:
	var out: Array[int] = []
	for tenths: float in Gems.data().carat_balance.brass_tenths:
		out.append(int(tenths))
	return out


## A gem's density range, in hundredths.
static func span(gem: String) -> Vector2i:
	var row: Dictionary = Gems.data().gems[gem]
	return Vector2i(roundi(float(row.density_low) * 100.0), roundi(float(row.density_high) * 100.0))


## This stone's own density in hundredths. Worked out from what it was found with, so it never changes.
static func density_of(row: Dictionary) -> int:
	var range_of: Vector2i = span(row.gem)
	var base: int = ZoneDepth.stream(int(row.carat_tenths), "gem_density/%s/%s" % [row.gem, row.place], int(row.clarity), int(row.day))
	return range_of.x + ZoneDepth.draw(base, 0, range_of.y - range_of.x + 1)


## What a stone of this weight loses in water, in thousandths of a carat.
static func lost(tenths: int, density: int) -> float:
	return tenths * 10000.0 / density


## Where the rider levels the beam, in thousandths. It uses the observed error, as every reading does.
static func level_at(farm: Node, true_loss: float) -> float:
	return clampf(true_loss + farm.get_sensor(ID).observed_error * 1000.0, num("rider_low"), num("rider_high"))


static func stone_level(farm: Node, row: Dictionary) -> float:
	return level_at(farm, lost(int(row.carat_tenths), density_of(row)))


## Level on the screen: no other step of the rider is closer.
static func is_level(rider: int, at: float) -> bool:
	return absf(rider - at) <= num("rider_step") / 2.0 + 0.0001


## The density the two weighings give, in hundredths.
static func measured(tenths: int, loss: int) -> int:
	return clampi(roundi(lost(tenths, maxi(loss, 1))), num("density_min"), num("density_max"))


## The lowest and the highest density this reading allows when the balance is in good order.
static func spread(tenths: int, loss: int) -> Vector2i:
	return Vector2i(measured(tenths, loss + num("loss_off")), measured(tenths, loss - num("loss_off")))


static func fits(gem: String, tenths: int, loss: int) -> bool:
	var range_of: Vector2i = span(gem)
	return loss >= lost(tenths, range_of.y) - num("loss_off") - 0.0001 and loss <= lost(tenths, range_of.x) + num("loss_off") + 0.0001


## The gems that look like this one and fit the two weighings.
static func matches(gem: String, tenths: int, loss: int) -> Array[String]:
	return Refractometer.lookalikes(gem).filter(func(id: String) -> bool: return fits(id, tenths, loss))


## What the reading says about the stone, from the chart and the name on its card alone.
static func verdict(row: Dictionary, tenths: int, loss: int) -> String:
	var found: Array[String] = matches(row.gem, tenths, loss)
	if found.is_empty():
		return NO_MATCH
	if row.has("named") and not row.named in found:
		return MISNAMED % Gems.with_article(row.named)
	return SMALL if found.size() > 1 else ""


## "3.31", from hundredths.
static func said(hundredths: int) -> String:
	return SP811.number(hundredths / 100.0, 2)


## "0.725 ct", from thousandths.
static func carats(thousandths: int) -> String:
	return "%s ct" % SP811.number(thousandths / 1000.0, 3)


static func range_text(gem: String) -> String:
	var range_of: Vector2i = span(gem)
	return "%s to %s" % [said(range_of.x), said(range_of.y)]


## Why nobody can weigh with it now, or "".
static func use_problem(farm: Node, who: String) -> String:
	if not farm.is_in_service(ID):
		return NOT_OWNED
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	return TagOut.refusal(farm, ID)


## Host: writes the weight and the measured density on the stone. Any refusal changes nothing.
static func weigh_gem(farm: Node, who: String, index: int, row_seen: String, tenths: int, loss: int) -> String:
	var problem: String = use_problem(farm, who)
	if problem != "":
		return problem
	var rows: Array = Gems.pouch(farm, who)
	if index < 0 or index >= rows.size() or Gems.stamp(rows[index]) != row_seen:
		return Gems.STALE_TEXT
	var row: Dictionary = rows[index]
	if tenths != int(row.carat_tenths):
		return NOT_MATCHED
	if absf(loss - stone_level(farm, row)) > num("loss_off") + 0.0001:
		return NOT_LEVEL
	row["density"] = measured(tenths, loss)
	farm.gem_pouch_changed.emit()
	return ""
