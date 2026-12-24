class_name RoadData
extends RefCounted
## Hand-authored map: junctions, road segments and places to visit.
##
## Coordinates are [west, north, height] in metres. World space uses x = -west, z = north, so the
## map reads north-up when drawn with (-x, -z).

const LANE_HALF_WIDTH := 4.6
const PAD_WIDTH := 44.0
const PAD_DEPTH := 40.0

const NODES := {
	"T0": [600, 900, 2], "T1": [560, 610, 2], "T2": [850, 880, 4], "T3": [640, 1190, 2],
	"T4": [330, 910, 1.5], "B": [700, 2000, 3], "B1": [450, 1890, 2], "B2": [960, 1950, 7],
	"J1": [1150, 790, 14], "J2": [1180, 1250, 22], "J3": [1250, 1800, 27],
	"S": [2060, 1400, 236], "S1": [1880, 1385, 233], "S2": [2070, 1170, 233], "S3": [2060, 1640, 239],
}

const TOWNS := {"Tuluá": "T0", "Bugalagrande": "B", "Sevilla": "S"}

## a/b: end junctions · p: control points · g: grade profile · town: urban street · dirt: unpaved
## w: half width · no_cars: traffic never uses it · rail: chance of having a guard rail
const EDGES: Array[Dictionary] = [
	{"a": "T1", "b": "T0", "p": [[575, 760]], "town": true},
	{"a": "T0", "b": "T3", "p": [[610, 1050]], "town": true},
	{"a": "T4", "b": "T0", "p": [[465, 895]], "town": true},
	{"a": "T0", "b": "T2", "p": [[725, 905]], "town": true},
	{"a": "T1", "b": "T4", "p": [[420, 640], [340, 760]]},
	{"a": "T4", "b": "T3", "p": [[412, 1000], [500, 1150]]},
	{"a": "T1", "b": "T2", "p": [[700, 610], [820, 700]]},
	{"a": "T3", "b": "B", "p": [[665, 1400], [655, 1700]], "n": "Panamericana"},
	{"a": "T4", "b": "B1", "p": [[268, 1050], [300, 1430], [325, 1700]]},
	{"a": "B1", "b": "B", "p": [[580, 1965]], "town": true},
	{"a": "B", "b": "B2", "p": [[830, 1995]], "town": true},
	{"a": "B1", "b": "B2", "p": [[440, 2080], [600, 2230], [830, 2210], [960, 2090]]},
	{"a": "T2", "b": "J1", "p": [[1000, 850]]},
	{"a": "T2", "b": "J2", "p": [[915, 1040], [1030, 1215]]},
	{"a": "J1", "b": "J2", "p": [[1215, 930], [1168, 1090]]},
	{"a": "J2", "b": "J3", "p": [[1205, 1390], [1190, 1600]]},
	{"a": "B2", "b": "J3", "p": [[1100, 1910]]},
	{
		"a": "J1", "b": "S2", "n": "La Suave", "rail": 0.75,
		"g": [0.6, 1, 1, 1.05, 1, 1.1, 1, 0.9, 1.05, 1, 1, 0.7],
		"p": [[1290, 690], [1430, 700], [1540, 600], [1480, 480], [1350, 430], [1370, 330], [1520, 300],
			[1680, 340], [1770, 460], [1740, 600], [1800, 700], [1920, 660], [1960, 530], [1990, 400],
			[2110, 350], [2220, 420], [2230, 560], [2140, 660], [2130, 780], [2220, 880], [2210, 1010],
			[2110, 1080]],
	},
	{
		"a": "J2", "b": "S1", "n": "La Pared", "rail": 0.5,
		"g": [0.55, 0.9, 1.05, 1.1, 0.8, 1.15, 1.2, 0.75, 1.1, 1.2, 1.15, 0.7],
		"p": [[1320, 1290], [1470, 1360], [1560, 1420], [1610, 1380], [1575, 1310], [1475, 1240],
			[1440, 1180], [1485, 1130], [1590, 1150], [1700, 1195], [1780, 1270], [1808, 1358]],
	},
	{
		"a": "J3", "b": "S3", "n": "Quiebrapatas", "dirt": true, "w": 3.7, "no_cars": true,
		"g": [0.4, 0.85, 1.15, 1.2, 0.5, 1.15, 1.22, 1.22, 0.45, 1.15, 1.2, 0.55],
		"p": [[1400, 1835], [1520, 1775], [1650, 1795], [1760, 1845], [1860, 1800], [1920, 1715], [1990, 1690]],
	},
	{"a": "S1", "b": "S", "p": [[1970, 1375]], "town": true},
	{"a": "S", "b": "S3", "p": [[2085, 1520]], "town": true},
	{"a": "S", "b": "S2", "p": [[2040, 1285]], "town": true},
	{"a": "S1", "b": "S2", "p": [[1892, 1265], [1965, 1172]]},
]

## kind: depot, fuel or shop · e: road index · f: position along the road (0..1) · s: side of the road
const SITES: Array[Dictionary] = [
	{"id": "saman", "kind": "depot", "n": "Ingenio El Samán", "e": 8, "f": 0.42, "s": -1, "town": "tul", "col": 0x0B6B3A},
	{"id": "berta", "kind": "depot", "n": "Trasteos Doña Berta", "e": 4, "f": 0.5, "s": -1, "town": "tul", "col": 0x1F5FA8},
	{"id": "aceros", "kind": "depot", "n": "Aceros Tres Cumbres", "e": 11, "f": 0.52, "s": -1, "town": "bug", "col": 0x2B3338},
	{"id": "cafe", "kind": "depot", "n": "Cooperativa Alto Café", "e": 23, "f": 0.5, "s": -1, "town": "sev", "col": 0x6B2F1F},
	{"id": "leche", "kind": "depot", "n": "Lácteos Santa Inés", "e": 21, "f": 0.5, "s": 1, "town": "sev", "col": 0x2A7FC0},
	{"id": "b1", "kind": "fuel", "n": "Bomba La Recta", "e": 7, "f": 0.45, "s": 1, "col": 0xD8341A},
	{"id": "b2", "kind": "fuel", "n": "Bomba Piedemonte", "e": 14, "f": 0.5, "s": 1, "col": 0xD8341A},
	{"id": "b3", "kind": "fuel", "n": "Bomba El Balcón", "e": 22, "f": 0.5, "s": 1, "col": 0xD8341A},
	{"id": "t1", "kind": "shop", "n": "Taller Don Evelio", "e": 6, "f": 0.5, "s": 1, "col": 0xE09F1E},
	{"id": "t2", "kind": "shop", "n": "Taller La Cima", "e": 20, "f": 0.5, "s": 1, "col": 0xE09F1E},
]
