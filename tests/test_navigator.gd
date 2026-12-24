extends TestCase
## GPS instructions.

var net := RoadNetwork.new()


func test_guides_to_the_target() -> void:
	var nav := Navigator.new(net)
	var from := net.site("saman")
	nav.go_to(net.site("aceros"))
	nav.update(0.1, from.road_x, from.road_z, from.heading, 0.0, null)
	check(nav.route != null and nav.line.size() > 10, "draws a route")
	check(nav.text_key != "", "gives an instruction")


func test_yard_messages() -> void:
	var nav := Navigator.new(net)
	var s := net.site("cafe")
	nav.go_to(s)
	nav.update(0.1, s.center.x, s.center.y, s.inward, 0.0, s)
	check(nav.text_key == "wait_in_yard", "recognises the target yard")


func test_wrong_way() -> void:
	var nav := Navigator.new(net)
	var p := net.at(7, 400.0)
	nav.go_to(net.site("aceros"))
	nav.update(0.1, p.x, p.z, p.heading + PI, 5.0, null)
	check(nav.text_key == "turn_around", "asks to turn around, got " + nav.text_key)
