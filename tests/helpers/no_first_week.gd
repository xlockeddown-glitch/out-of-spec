extends RefCounted
## Takes the calmer first week (FirstWeek) out of the quest table while a test on a new farm needs every
## quest whose gate holds to come at once. `off` returns what `back` puts in again.


static func off() -> Dictionary:
	var pace: Dictionary = DataManager.get_value(QuestEngine.TABLE, QuestQueue.PACE, {})
	var row: Dictionary = pace.get(FirstWeek.KEY, {})
	pace.erase(FirstWeek.KEY)
	return row


static func back(row: Dictionary) -> void:
	if not row.is_empty():
		(DataManager.get_value(QuestEngine.TABLE, QuestQueue.PACE, {}) as Dictionary)[FirstWeek.KEY] = row
