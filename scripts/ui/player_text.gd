class_name PlayerText
extends RefCounted
## Text shown to the player. A "[PLACEHOLDER]" tag marks a line Ryan has not approved yet: it stays in
## the data files and the code, and is stripped where text is shown (DataManager on load, the phone
## log, the HUD log).

const TAG: String = "[PLACEHOLDER]"
const NO_BREAK_SPACE: String = "\u00a0"


## `text` without the tag and the space after it.
static func clean(text: String) -> String:
	if not text.contains(TAG):
		return text
	return text.replace(TAG + " ", "").replace(TAG, "").strip_edges()


## `text` with the space before each "%" made a no-break space (U+00A0), so a wrapping
## label never leaves "%" alone at the start of a line. Use it where text is SHOWN;
## keep plain spaces in data and format strings (SP811: "80 %").
static func glue(text: String) -> String:
	return text.replace(" %", NO_BREAK_SPACE + "%") if text.contains(" %") else text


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
