class_name RoadData
extends RefCounted
## The map in use. Every region is a hand-authored file of junctions, road segments and places to visit, and only one is
## in memory at a time: a new region does not make the game any heavier.
##
## Coordinates are [west, north, height] in metres. World space uses x = -west, z = north, so the
## map reads north-up when drawn with (-x, -z).
##
## Edges
## a/b: end junctions · p: control points · g: grade profile · town: urban street · city: with blocks of flats · dirt: unpaved
## bridge: stretch without ground below, in metres · w: half width · no_cars: traffic never uses it · rail: chance of having a guard rail
## tunnel: stretch under the mountain, in metres. It has to be straight.
##
## Sites
## kind: depot, fuel, shop or gate (`to`: the region on the other side) · e: road index · f: position along the road (0..1) · s: side of the road
##
## Squares
## Main square of each town · e: road index · at: metres along it · s: side · w, d: size · deep: how far its walls go down
## church: length of the church · towers: 0 to 2 · mark: what stands in the middle · houses: the ones on both sides

const LANE_HALF_WIDTH := 4.6
const PAD_WIDTH := 44.0
const PAD_DEPTH := 40.0
const FIRST := "valle"
const REGIONS := {"valle": preload("res://src/world/maps/valle.gd"), "eje": preload("res://src/world/maps/eje.gd"),
	"sur": preload("res://src/world/maps/sur.gd")}

static var region := FIRST
static var nodes: Dictionary = MapValle.NODES
static var towns: Dictionary = MapValle.TOWNS
static var edges: Array[Dictionary] = MapValle.EDGES
static var sites: Array[Dictionary] = MapValle.SITES
static var squares: Array[Dictionary] = MapValle.SQUARES
static var landmarks: Array[Dictionary] = MapValle.LANDMARKS   ## What stands on a hill, far from the roads.
static var lake: Dictionary = MapValle.LAKE       ## Empty when the region has none.
static var coast: float = MapValle.COAST          ## Everything west of here is sea; -INF when it is far away.
static var origin: Vector2 = MapValle.ORIGIN
static var extent: Vector2 = MapValle.EXTENT
static var terrain: String = MapValle.TERRAIN
static var home: String = MapValle.HOME
static var pay: float = MapValle.PAY
static var mist: float = MapValle.MIST            ## Height where the cloud forest starts.
static var river: bool = MapValle.RIVER           ## The Cauca crosses the map.


## Chooses the map for the next world that is built. Returns its id: the first region if it does not know `id`.
static func use(id: String) -> String:
	region = id if REGIONS.has(id) else FIRST
	var map: GDScript = REGIONS[region]
	nodes = map.NODES
	towns = map.TOWNS
	edges = map.EDGES
	sites = map.SITES
	squares = map.SQUARES
	landmarks = map.LANDMARKS
	lake = map.LAKE
	coast = map.COAST
	origin = map.ORIGIN
	extent = map.EXTENT
	terrain = map.TERRAIN
	home = map.HOME
	pay = map.PAY
	mist = map.MIST
	river = map.RIVER
	return region
