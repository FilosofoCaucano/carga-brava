class_name JobBoard
extends RefCounted
## Freight offers of the region in use. Pay depends on distance, climb, weight, how delicate the cargo is and how hard
## the region is.

const CARGO := {
	"sugar": {"from": "saman", "max": 34.0, "body": "stakes"},
	"move": {"from": "berta", "max": 8.0, "body": "stakes"},
	"steel": {"from": "aceros", "max": 34.0, "body": "flatbed"},
	"coffee": {"from": "cafe", "max": 20.0, "body": "stakes"},
	"milk": {"from": "leche", "max": 16.0, "body": "box", "fragile": true},
	"grapes": {"from": "parral", "max": 16.0, "body": "box", "fragile": true},
	"pineapple": {"from": "pina", "max": 20.0, "body": "stakes"},
	"container": {"from": "muelle", "max": 34.0, "body": "container"},
	"fish": {"from": "marea", "max": 8.0, "body": "box", "urgent": true},
	"citrus": {"from": "citricos", "max": 20.0, "body": "stakes"},
	"plantain": {"from": "platano", "max": 20.0, "body": "stakes"},
	"flowers": {"from": "flores", "max": 10.0, "body": "box", "urgent": true},
	"bamboo": {"from": "guadua", "max": 34.0, "body": "flatbed"},
	"arracacha": {"from": "arracacha", "max": 20.0, "body": "stakes"},
	"clothes": {"from": "ropa", "max": 12.0, "body": "box"},
	"chorizo": {"from": "chorizo", "max": 8.0, "body": "box", "urgent": true},
	"panela": {"from": "panela", "max": 20.0, "body": "stakes"},
	"roasted": {"from": "tostado", "max": 16.0, "body": "box", "fragile": true},
	"tools": {"from": "herrajes", "max": 34.0, "body": "flatbed"},
	"potato": {"from": "papa", "max": 34.0, "body": "stakes"},
	"speakers": {"from": "sonido", "max": 10.0, "body": "box", "fragile": true},
	"medicine": {"from": "medicinas", "max": 10.0, "body": "box", "urgent": true},
	"cement": {"from": "cemento", "max": 34.0, "body": "flatbed"},
	"paper": {"from": "papel", "max": 34.0, "body": "container"},
	"plants": {"from": "vivero", "max": 8.0, "body": "stakes", "fragile": true},
	"corn": {"from": "maiz", "max": 34.0, "body": "stakes"},
	"sweets": {"from": "manjar", "max": 12.0, "body": "box", "fragile": true},
	"rice": {"from": "arroz", "max": 34.0, "body": "stakes"},
	"fruit": {"from": "cholado", "max": 12.0, "body": "stakes", "urgent": true},
}
const NEARBY := 3        ## Offers from the closest yards...
const FAR_AWAY := 2      ## ...and some from anywhere, so there is always a long trip.


static func offers(net: RoadNetwork, capacity: float, near: Vector2, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cargo: String in CARGO:
		var data: Dictionary = CARGO[cargo]
		var from := net.site(data.from)
		if from == null:
			continue     # It is loaded in another region.
		var targets := net.sites.filter(func(s: Site) -> bool:
			return s.kind == "depot" and s != from and s.town != from.town)
		var to: Site = targets[rng.randi() % targets.size()]
		out.append(make(net, cargo, from, to, capacity))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return net.site(a.from).center.distance_squared_to(near) < net.site(b.from).center.distance_squared_to(near))
	var picked: Array[Dictionary] = out.slice(0, NEARBY)
	var rest := out.slice(NEARBY)
	for _i in FAR_AWAY:
		picked.append(rest.pop_at(rng.randi() % rest.size()))
	return picked


static func make(net: RoadNetwork, cargo: String, from: Site, to: Site, capacity: float) -> Dictionary:
	var data: Dictionary = CARGO[cargo]
	var route := net.route(from.road_x, from.road_z, from.heading, to, "gentle")
	var tons := minf(capacity, data.max)
	var climb := maxf(0.0, to.y - from.y)
	var pay := (90.0 + route.length * 0.055 + climb * 0.45) * (0.62 + tons * 0.115)
	pay *= RoadData.pay
	pay *= 1.25 if data.get("fragile", false) else 1.0
	pay *= 1.35 if data.get("urgent", false) else 1.0
	var hurry := 0.9 if data.get("urgent", false) else 1.12
	return {
		"cargo": cargo, "from": from.id, "to": to.id, "tons": tons, "distance": route.length,
		"pay": roundi(pay / 10.0) * 10, "target_time": route.seconds * hurry + 25.0,
		"loaded": false, "health": 100.0, "time": 0.0,
	}


## Splits what a delivery earns: freight, reverse-parking bonus and on-time bonus.
static func settle(job: Dictionary, docked: bool) -> Dictionary:
	var freight := roundi(job.pay * job.health / 100.0)
	var parking := roundi(freight * 0.25) if docked else 0
	var on_time := roundi(freight * 0.15) if job.time < job.target_time else 0
	return {"freight": freight, "parking": parking, "on_time": on_time, "total": freight + parking + on_time}
