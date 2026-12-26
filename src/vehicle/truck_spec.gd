class_name TruckSpec
extends RefCounted
## Handling data of each truck. Distances in metres, capacity in tonnes.

var id := ""
var title := ""
var capacity := 0.0
var level := 1              ## How hard it is to drive: 1 easy, 2 demanding, 3 hard.
var front := 2.95           ## Centre of mass to front axle.
var back := 2.3             ## Centre of mass to rear axle.
var rear_bumper := 4.4
var power_empty := 1.0
var power_full := 0.8
var brakes := 1.0
var cg_empty := 1.55        ## Height of the centre of mass: decides when it rolls over.
var cg_full := 1.8
var price := 0              ## In thousands of pesos, like all the money of the game. The first truck is a gift.
var tank := 150.0           ## Cost of a full tank.
var repair_factor := 1.0
var articulated := false
var hitch := 0.0
var trailer_axle := 0.0
var trailer_back := 0.0
var engine_pitch := 1.0
var horn := [392.0, 494.0]

const IDS := ["turbo", "troque", "mula"]
const CHIVA_PRICE := 350     ## The drawings of a chiva, for one truck.
const PAINTS := [0xD9402B, 0x1F6FB5, 0xF2B233, 0x2E8B57, 0xEDEFF0, 0x6B3FA0]

const _DATA := {
	"turbo": {"title": "El Veterano", "capacity": 4.0, "rear_bumper": 4.4, "power_empty": 1.06, "power_full": 0.86,
		"brakes": 0.92, "cg_empty": 1.55, "cg_full": 1.8, "tank": 150.0, "engine_pitch": 1.25, "horn": [392.0, 494.0]},
	"troque": {"title": "El Andino", "level": 2, "price": 1800, "capacity": 16.0, "rear_bumper": 4.5, "power_empty": 1.08, "power_full": 0.74,
		"brakes": 1.0, "cg_empty": 1.6, "cg_full": 1.95, "tank": 280.0, "repair_factor": 1.6, "engine_pitch": 1.0,
		"horn": [233.0, 294.0]},
	"mula": {"title": "El Titán", "level": 3, "price": 5500, "capacity": 32.0, "back": 1.7, "rear_bumper": 3.1, "power_empty": 0.86,
		"power_full": 0.62, "brakes": 0.95, "cg_empty": 1.5, "cg_full": 1.95, "tank": 420.0, "repair_factor": 2.3,
		"articulated": true, "hitch": 1.7, "trailer_axle": 9.2, "trailer_back": 11.2, "engine_pitch": 0.8,
		"horn": [147.0, 185.0, 220.0]},
}

static var _cache := {}


static func of(truck_id: String) -> TruckSpec:
	if not _cache.has(truck_id):
		var spec := TruckSpec.new()
		spec.id = truck_id
		for key: String in _DATA[truck_id]:
			spec.set(key, _DATA[truck_id][key])
		_cache[truck_id] = spec
	return _cache[truck_id]
