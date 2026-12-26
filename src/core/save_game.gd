class_name SaveGame
extends RefCounted
## Player progress and settings, stored as JSON in user://.

const VERSION := 1

static var path := "user://save.json"   ## Tools and tests point this somewhere else.

var money := 120                  ## Thousands of Colombian pesos. It can go negative: you get credit.
var truck := "turbo"
var owned := ["turbo"]
var condition := {"turbo": 84.0, "troque": 100.0, "mula": 100.0}
var fuel := {"turbo": 0.7, "troque": 1.0, "mula": 1.0}
var paint := {"turbo": 0, "troque": 1, "mula": 2}
var chiva := {"turbo": 0, "troque": 0, "mula": 0}     ## 0 not bought, 1 painted, 2 bought but plain.
var clock := 8.0
var language := ""
var steering := "slide"
var sound := true
var radio := 1                    ## 0 off, then the stations of Radio.
var camera := 0
var gps := "gentle"
var job := {}
var pose := []                    ## [x, z, heading, trailer_heading]
var delivered := 0
var region := "valle"             ## Map in use, one of RoadData.REGIONS.
var open := ["valle"]             ## Regions whose toll is already paid.
var arrival := ""                 ## Yard to appear in after crossing to another region.

const _KEYS := ["money", "truck", "owned", "condition", "fuel", "paint", "chiva", "clock", "language", "steering", "sound", "radio", "camera",
	"gps", "job", "pose", "delivered", "region", "open", "arrival"]


func store() -> void:
	var data := {"version": VERSION}
	for key: String in _KEYS:
		data[key] = get(key)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


## Reads a save, ignoring anything missing or with an unexpected type.
static func restore() -> SaveGame:
	var save := SaveGame.new()
	if not FileAccess.file_exists(path):
		return save
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or data.get("version") != float(VERSION):
		return save
	for key: String in _KEYS:
		var value: Variant = data.get(key)
		var current: Variant = save.get(key)
		if typeof(value) == TYPE_FLOAT and typeof(current) == TYPE_INT:
			save.set(key, int(value))
		elif typeof(value) == typeof(current):
			if typeof(current) == TYPE_DICTIONARY and key != "job":
				current.merge(value, true)
			else:
				save.set(key, value)
	if not data.has("owned"):
		save._keep_used_trucks()
	save.owned = TruckSpec.IDS.filter(func(id: String) -> bool: return id == "turbo" or id in save.owned)
	if save.truck not in save.owned:
		save.truck = "turbo"
	if save.pose.size() != 4:
		save.pose = []
	return save


## Until version 0.2 every truck was free: whoever comes from there keeps the ones that were driven.
func _keep_used_trucks() -> void:
	var fresh := SaveGame.new()
	for id: String in TruckSpec.IDS:
		if id == truck or fuel[id] != fresh.fuel[id] or condition[id] != fresh.condition[id]:
			owned.append(id)


static func pesos(thousands: int) -> String:
	var digits := str(absi(thousands) * 1000)
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return ("-$" if thousands < 0 else "$") + out
