class_name Site
extends RefCounted
## A yard next to the road: freight depot, fuel station, workshop or the gate to another region.

var id := ""
var kind := ""
var title := ""
var town := ""
var color := Color.WHITE
var leads_to := ""         ## Region on the other side of a gate.
var edge := 0
var side := 1
var edge_s := 0.0           ## Where its entrance is, in metres along the road.
var road_x := 0.0
var road_z := 0.0
var y := 0.0
var heading := 0.0          ## Heading of the road at the entrance.
var out_x := 0.0            ## Unit vector from the road into the yard.
var out_z := 0.0
var inward := 0.0           ## Heading that points into the yard.
var center := Vector2.ZERO
var dock := 0.0             ## Depth of the loading dock measured from the road centre.
