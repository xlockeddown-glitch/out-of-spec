class_name PlayerText
extends RefCounted
## Text shown to the player. A "[PLACEHOLDER]" tag marks a line Ryan has not approved yet: it stays in
## the data files and the code, and is stripped where text is shown (DataManager on load, the phone
## log, the HUD log).

const TAG: String = "[PLACEHOLDER]"


## `text` without the tag and the space after it.
static func clean(text: String) -> String:
	if not text.contains(TAG):
		return text
	return text.replace(TAG + " ", "").replace(TAG, "").strip_edges()


## Cleans every string under `value` in place, except under keys that start with "_" (data notes).
static func clean_data(value: Variant) -> Variant:
	if value is String:
		return clean(value)
	if value is Dictionary:
		var dict: Dictionary = value
		for key: Variant in dict.keys():
			if key is String and (key as String).begins_with("_"):
				continue
			dict[key] = clean_data(dict[key])
	elif value is Array:
		var list: Array = value
		for i: int in list.size():
			list[i] = clean_data(list[i])
	return value
