class_name Letters
extends RefCounted
## What people said on the field phone, kept so it can be read again (MessagesUI): a quest's offer, its
## steps and its ending, a daily ask, a morning dispatch, a line of a named person. The phone's own log
## stays as it is; this is a list beside it, GameState.letters, that only the host writes.
##
## A row is { "day", "who", "text", "owner" }: the day it came (-1 from before the list), the name it is
## shown under, the words as they were posted, and whose personal quest it was about ("" for everybody).
## Never what is behind a line: only the words that the phone showed.
## Every number, name and colour is a [PLACEHOLDER].

## The newest rows a farm keeps.
const MOST: int = 80
## A generous limit for a name or a line from a damaged save.
const TEXT_MAX: int = 2048
## The day of a row that an older save's phone log did not date.
const EARLIER: int = -1
const DISPATCH: String = "Dispatch"
## The name in front of a line, in capitals -> the name it is shown under. A line of anybody else (JOB
## BOARD, ROBOT, FUEL ...) is a machine's.
const PEOPLE: Dictionary[String, String] = {
	"BRAM": "Bram", "LIN": "Lin", "DR. LIN": "Lin", "KESTREL": "Kestrel", "VANCE": "Vance", "MANAGER": "Manager",
	"ODALYS": "Odalys", "O.": "Odalys", "ODALYS BRANDT": "Odalys", "DISPATCH": DISPATCH, "MASA": "Masa",
	"RICK": "Rick", "ROZ": "Roz", "ROZ TANDY": "Roz", "ORIN": "Orin", "CHET": "Chet", "MUNGO": "Mungo",
	"DR. OVERTON": "Dr. Overton", "TIBBY": "Dr. Overton", "ONDINE QUILL": "Ondine Quill", "PIM": "Pim", "NANA BEA": "Nana Bea", "NANA": "Nana Bea", "BALLAST": "Ballast",
	"SORA-7": "Sora-7", "DOT PLIMSOLL": "Dot Plimsoll", "COURIER": "Courier", "COLONY WORKS": "Colony Works",
	"PHOBOS DESK": "Phobos desk", "PHOBOS STORES": "Phobos stores", "DEIMOS STORES": "Deimos stores",
	"DEIMOS WATCH": "Deimos watch", "BELT KITCHEN": "Belt kitchen", "BELT DOCK": "Belt dock",
	"TAMSIN": "Tamsin", "FERRO": "Ferro", "POSY": "Posy", "DOV": "Dov", "QUADE": "Quade", "AGGIE": "Aggie", "WENDELL": "Wendell", "LINTEL": "Lintel", "DADO": "Dado",
	"JUNIPER": "Juniper", "PHILIPPA": "Philippa", "BERTRAM": "Bertram", "HUSH": "Hush", "BUNTING": "Bunting", "FIZZ": "Fizz", "GUS": "Gus", "OTTO": "Otto", "PRU": "Pru",
	"ODILE": "Odile", "ODILE BRACK": "Odile", "TADDY MARROW": "Taddy Marrow", "HESTER": "Hester", "ZAZA": "Nonna Zaza", "NETTIE": "Nettie", "ILSE": "Ilse", "NOOR": "Noor", "DESMOND": "Desmond",
	"IMOGEN": "Imogen", "WINIFRED": "Winifred", "ALF": "Alf",
	"AURELIA": "Aurelia", "LEOPOLD": "Leopold", "MERRITT": "Merritt",
	"MABS": "Mabs", "TOBIN": "Tobin", "BETTINA": "Bettina", "OSRIC": "Osric",
	"MARIT": "Marit", "RAVI": "Ravi", "DELPHINE": "Delphine",
	"VOICE ON THE TAG'S EXTENSION": "Unknown voice",
}
## These also send receipts, so theirs counts only where it is a quest's.
const OFFICES: Dictionary[String, String] = { "OIRM": "OIRM", "AUD-1T": "AUD-1T" }
## A person's line that is a receipt or a reminder.
const RECEIPTS: Array[String] = ["LIN: Bought ", "BRAM: Your wheel nuts are due", "BRAM: Bulk fuel order", "BRAM: Delivered ",
	"BRAM: The farm fuel tank is full", "BRAM: One "]
## Where the receipts are that Dispatch signs: economy.json's blocks, and one line of the spiders' table.
const SIGNED_RECEIPTS: Array[String] = ["lab_sitter", "tunnel_recall", "shuttle"]
## Whoever has a colour of their own on the page. Each reads well on the dark glass.
const COLORS: Dictionary[String, Color] = {
	"Bram": Color("#F2A66E"), "Lin": Color("#8FD694"), "Kestrel": Color("#C9A4F0"), "Vance": Color("#9DB8E8"),
	"Odalys": Color("#F3D36B"), "Rick": Color("#6FC3E8"), "Roz": Color("#F49AB4"), "Orin": Color("#D8B48C"),
	"Chet": Color("#B9D36C"), "Dr. Overton": Color("#7FDDC8"),
}

static var _receipts: Array[PackedStringArray] = []


## Who said `line` and what: ["Rick", "Two fish, and ..."], or ["", ""] for a machine's.
static func read(line: String) -> Array[String]:
	var nobody: Array[String] = ["", ""]
	if line.begins_with("DAY "):
		var at: int = line.find("  [")
		if at < 0 or not line.substr(4, at - 4).is_valid_int():
			return nobody
		return _signed([DISPATCH, line.substr(at + 2)])
	if line.begins_with("["):
		var shut: int = line.find("] ")
		if shut < 0 or _is_signed_receipt(line.substr(shut + 2)):
			return nobody
		var sender: String = line.substr(1, shut - 1)
		if sender.contains("BNH Dispatch"):
			return [PEOPLE.get(sender.get_slice(",", 0).to_upper(), DISPATCH), line.substr(shut + 2)]
		return nobody
	var colon: int = line.find(": ")
	if colon <= 0:
		return nobody
	for receipt: String in RECEIPTS:
		if line.begins_with(receipt):
			return nobody
	var name: String = line.left(colon).to_upper()
	var words: String = line.substr(colon + 2)
	if PEOPLE.has(name):
		return [PEOPLE[name], words]
	if OFFICES.has(name) and _is_quests(line, words):
		return [OFFICES[name], words]
	return nobody


## A morning line under the name in its brackets, where that is a person's: "[MASA] Good morning." is
## Masa's, and "[Audit Division] ..." stays Dispatch's.
static func _signed(row: Array[String]) -> Array[String]:
	var shut: int = row[1].find("] ")
	if row[0] == DISPATCH and row[1].begins_with("[") and shut > 0:
		var name: String = row[1].substr(1, shut - 1).to_upper()
		if PEOPLE.has(name):
			return [PEOPLE[name], row[1].substr(shut + 2)]
	return row


static func _is_quests(line: String, words: String) -> bool:
	return words.begins_with("New quest, ") or words.contains("Today's ask: ") or QuestEngine.dialogue_notices().has(line) \
		or QuestEngine.is_old_notice(line)


## Whether these words fill in one of the receipts that Dispatch signs: the sitter, the recall, the shuttle.
static func _is_signed_receipt(words: String) -> bool:
	if _receipts.is_empty():
		var texts: Array = [str(DataManager.get_value(&"spider_care", "lines/sitter", ""))]
		# Older phone logs used this spelling before the sitter receipt changed.
		texts.append("[Odalys Brandt, BNH Dispatch] The sitter booking is cancelled for %s. %s. Warmly, Dispatch.")
		for block: String in SIGNED_RECEIPTS:
			var found: Variant = DataManager.get_value(&"economy", block, {})
			if found is Dictionary:
				texts.append_array((found as Dictionary).values())
		for text: Variant in texts:
			if text is String and (text as String).begins_with("[") and (text as String).contains("] "):
				_receipts.append((text as String).get_slice("] ", 1).trim_suffix(TransferCase.SIGN_OFF).split("%s"))
	return _receipts.any(func(parts: PackedStringArray) -> bool: return _fits(parts, words))


## Whether `words` has all of `parts` in their order, the first one at its start.
static func _fits(parts: PackedStringArray, words: String) -> bool:
	if not words.begins_with(parts[0]):
		return false
	var at: int = parts[0].length()
	for part: String in parts.slice(1):
		at = words.find(part, at)
		if at < 0:
			return false
		at += part.length()
	return true


## Host: keeps `line` if a person said it, for `owner` ("" for everybody). True if it did.
static func keep(farm: Node, line: String, owner: String = "") -> bool:
	if FarmCommands.guest:
		return false
	var said: Array[String] = read(line)
	if said[0] == "":
		return false
	var rows: Array[Dictionary] = farm.letters
	rows.append({ "day": GameClock.get_day_index(), "who": said[0].left(TEXT_MAX), "text": said[1].left(TEXT_MAX), "owner": owner })
	while rows.size() > MOST:
		rows.remove_at(0)
	farm.letters_changed.emit()
	return true


## The rows an older save's phone log still holds. A morning dispatch dates what came after it.
static func from_log(log: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var day: int = EARLIER
	for line: Variant in log:
		if not line is String:
			continue
		var said: Array[String] = read(line)
		if (line as String).begins_with("DAY ") and said[0] != "":
			day = (line as String).get_slice(" ", 1).to_int()
		if said[0] != "":
			rows.append({ "day": day, "who": said[0], "text": said[1], "owner": "" })
	return rows


## A saved list with only its good rows, the newest MOST.
static func clean(value: Variant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Variant in value if value is Array else []:
		if row is Dictionary and row.get("day") is int and row.get("who") is String and row.get("text") is String and row.get("owner") is String:
			# A list from before Masa's morning line had its own name is put right here.
			var said: Array[String] = _signed([row["who"], row["text"]])
			rows.append({ "day": row["day"], "who": said[0].left(TEXT_MAX), "text": said[1].left(TEXT_MAX), "owner": row["owner"] })
	return rows.slice(maxi(rows.size() - MOST, 0))


## What `player` may read, newest first: what is for everybody, and what is theirs.
static func of(farm: Node, player: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in farm.letters:
		if row["owner"] in ["", player]:
			rows.push_front(row)
	return rows


## Whoever is in `rows`, in the order they come.
static func names(rows: Array[Dictionary]) -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in rows:
		if not row["who"] in found:
			found.append(row["who"])
	return found


static func color(who: String) -> Color:
	return COLORS.get(who, ScopeTheme.ENAMEL_TOP)
