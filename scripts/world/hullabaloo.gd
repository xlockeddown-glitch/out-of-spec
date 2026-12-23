class_name Hullabaloo
extends RefCounted
## Hullabaloo, the third moon the shuttle flies to, and its town Ta-Dah (HullabalooHub): the
## leaflet's voucher and the town's words. Pure rules; GameState keeps the voucher and spends it.
## The window, the fare and the gravity are the shuttle's own (data/economy.json, "shuttle").
## Every word is in data/hullabaloo.json [PLACEHOLDER].

const TABLE: StringName = &"hullabaloo"
const BUNTING: String = "bunting"
const FIZZ: String = "fizz"
const OTTO: String = "otto"
const PRU: String = "pru"
const PEOPLE: Array[String] = [BUNTING, FIZZ, OTTO, PRU]
## What the farm's one voucher is: not here yet, in the drawer, or flown on.
const NONE: String = ""
const HELD: String = "held"
const USED: String = "used"
const VOUCHERS: Array[String] = [NONE, HELD, USED]


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


## The pieces of the town that say something: name -> { sign, hint, says }.
static func place(key: String) -> Dictionary:
	return DataManager.get_value(TABLE, "places/" + key, {})


## Why a saved voucher cannot be loaded, or "".
static func saved_problem(voucher: Variant) -> String:
	return "" if voucher is String and voucher in VOUCHERS else "is not a voucher"


## The leaflet comes the morning after both are true: somebody has been to Phobos, and the
## farm holds the license. One leaflet, ever.
static func leaflet_due(voucher: String, licensed: bool, reached_phobos: bool) -> bool:
	return voucher == NONE and licensed and reached_phobos


## What a party of `people` pays: nothing while the voucher is held.
static func fare(voucher: String, people: int) -> int:
	return 0 if voucher == HELD else Shuttle.fare() * people
