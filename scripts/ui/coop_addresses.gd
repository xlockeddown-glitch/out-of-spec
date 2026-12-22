class_name CoopAddresses
extends RefCounted
## The last friends' farms this PC got into, so nobody types an address twice.
## Local to this PC only: one ConfigFile in the player's own user folder (like
## QuestPin). An address is private: it is never in a save, in a log or sent on.

const SECTION: String = "farms"
const KEY: String = "latest"
## How many are kept, the latest first [PLACEHOLDER].
const MOST: int = 3

## Overridable so a test writes elsewhere.
static var path: String = "user://coop_addresses.cfg"


## The addresses kept, the latest first. The player may edit the file, so only
## real addresses are taken from it.
static func recent() -> PackedStringArray:
	var out: PackedStringArray = []
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return out
	var kept: Variant = file.get_value(SECTION, KEY, [])
	for address: Variant in (kept if kept is Array else []):
		if address is String and address.is_valid_ip_address() and not address in out and out.size() < MOST:
			out.append(address)
	return out


## The one to offer first, or "".
static func latest() -> String:
	var kept: PackedStringArray = recent()
	return kept[0] if not kept.is_empty() else ""


## A host at `address` let this player in.
static func remember(address: String) -> void:
	if not address.is_valid_ip_address() or latest() == address:
		return
	var now: Array = [address]
	for kept: String in recent():
		if kept != address and now.size() < MOST:
			now.append(kept)
	var file := ConfigFile.new()
	file.set_value(SECTION, KEY, now)
	file.save(path)
