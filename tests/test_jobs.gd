extends TestCase
## Economy rules.

var net := RoadNetwork.new()


func _offers(capacity: float) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return JobBoard.offers(net, capacity, Vector2(-600, 900), rng)


func test_offers_are_valid() -> void:
	var offers := _offers(4.0)
	check(offers.size() == 5, "five offers")
	check(offers.all(func(o: Dictionary) -> bool: return offers.count(o) == 1), "all different")
	for o in offers:
		check(net.site(o.from).town != net.site(o.to).town, "goes to another town")
		check(o.tons <= 4.0, "fits in the truck")
		check(o.pay > 0 and o.pay % 10 == 0, "pay is a round number")


func test_bigger_trucks_earn_more() -> void:
	var a := net.site("aceros")
	var b := net.site("cafe")
	var small := JobBoard.make(net, "steel", a, b, 4.0)
	var big := JobBoard.make(net, "steel", a, b, 32.0)
	check(big.pay > small.pay * 2, "32 t pays more than twice 4 t")


func test_every_cargo_can_be_picked_up() -> void:
	var yards := {}
	for cargo: String in JobBoard.CARGO:
		yards[JobBoard.CARGO[cargo].from] = cargo
	for region: String in RoadData.REGIONS:
		for data: Dictionary in RoadData.REGIONS[region].SITES:
			if data.kind == "depot":
				check(yards.erase(data.id), "%s sends something" % data.n)
	check(yards.is_empty(), "every cargo has a depot: %s" % [yards])


func test_urgent_cargo_pays_more_for_less_time() -> void:
	var a := net.site("marea")
	var b := net.site("saman")
	var fish := JobBoard.make(net, "fish", a, b, 8.0)
	var sugar := JobBoard.make(net, "sugar", a, b, 8.0)
	check(fish.pay > sugar.pay * 1.3, "fish pays more")
	check(fish.target_time < sugar.target_time, "and cannot wait")


func test_settlement() -> void:
	var job := {"pay": 1000, "health": 80.0, "time": 50.0, "target_time": 60.0}
	var s := JobBoard.settle(job, true)
	check(s.freight == 800 and s.parking == 200 and s.on_time == 120 and s.total == 1120, "bonuses: %s" % [s])
	job.time = 90.0
	check(JobBoard.settle(job, false).total == 800, "no bonus when late and not docked")
