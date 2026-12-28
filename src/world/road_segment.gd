class_name RoadSegment
extends RefCounted
## Metadata of one road. Its samples live in the RoadNetwork arrays, starting at `offset`.

var index := 0
var a := ""
var b := ""
var title := ""
var town := false
var city := false     ## Its streets also have blocks of flats.
var dirt := false
var no_cars := false
var bridge := Vector2(-1, -1)   ## From and to, in metres; x < 0 when it has no bridge.
var tunnel := Vector2(-1, -1)   ## The same for its tunnel.
var rail_chance := 0.0
var half_width := RoadData.LANE_HALF_WIDTH
var length := 0.0
var count := 0        ## Number of intervals (samples = count + 1).
var step := 0.0       ## Metres between samples.
var offset := 0
var max_grade := 0.0
