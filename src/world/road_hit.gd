class_name RoadHit
extends RefCounted
## Result of a "what is under this point?" query. Reused between calls to avoid allocations.

var index := -1        ## Nearest sample in the network arrays.
var edge := -1         ## Road index, or -1 when no road is close.
var s := 0.0           ## Distance along the road.
var d := 1e6           ## Signed lateral offset from the centre line.
var dist := 1e6        ## Absolute distance to the road.
var heading := 0.0
var road_y := 0.0
var grade := 0.0
var half_width := 0.0
var curvature := 0.0
var pad: Site = null   ## Yard the point is in, if any.
var off_road := false
var dirt := false
var ground_y := 0.0


func clear() -> void:
	index = -1
	edge = -1
	d = 1e6
	dist = 1e6
