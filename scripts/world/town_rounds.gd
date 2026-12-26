class_name TownRounds
extends RefCounted
## Town meters are right and away. Faces are degrees from right towards away.

const SPEED_MPS: float = 1.3

static func stops(id: String) -> Array:
	return DataManager.get_raw(&"town_rounds")[id]

static func point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func _index(rows: Array, days: float) -> int:
	if not is_finite(days) or days < 0.0:
		return 0
	var i := rows.size() - 1
	while i > 0:
		if days >= _departure(rows[i], days):
			return i
		i -= 1
	return 0

static func _departure(row: Dictionary, days: float) -> float:
	return floorf(days) + (row.from_hour - GameClock.DAY_START_HOUR) / GameClock.HOURS_PER_DAY

## The hub supplies its own dictionary for each person to reuse between frames.
static func pose(id: String, days: float, out: Dictionary = {}) -> Dictionary:
	var rows := stops(id)
	var i := _index(rows, days)
	var row: Dictionary = rows[i]
	if i > 0:
		var left := (days - _departure(row, days)) * GameClock.seconds_per_day * SPEED_MPS
		var at := point(rows[i - 1].at)
		var via: Array = row.via
		for j: int in via.size() + 1:
			var next := point(via[j] if j < via.size() else row.at)
			var length := at.distance_to(next)
			if left < length:
				out.at = at.move_toward(next, left)
				out.deg = rad_to_deg((next - at).angle())
				out.walking = true
				out.stop = ""
				return out
			left -= length
			at = next
	out.at = point(row.at)
	out.deg = row.face
	out.walking = false
	out.stop = row.id
	return out
