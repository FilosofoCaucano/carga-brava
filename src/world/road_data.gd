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
	"R1": [20, 900, 3], "R2": [-170, 905, 4], "R3": [-60, 1080, 4],
	"L1": [-750, 1130, 108], "L2": [-900, 1570, 108], "L3": [-915, 1725, 109],
	"P1": [-1360, 1180, 2.4], "P2": [-1330, 1010, 2.4], "P3": [-1500, 1098, 2],
}

const TOWNS := {"Tuluá": "T0", "Bugalagrande": "B", "Sevilla": "S", "Riofrío": "R1", "Calima": "L2", "Buenaventura": "P1"}

const LAKE := {"x": -640.0, "z": 1400.0, "rx": 185.0, "rz": 190.0, "y": 105.0}   ## Lago Calima.
const COAST := -1555.0                    ## West of here everything is sea.

## a/b: end junctions · p: control points · g: grade profile · town: urban street · dirt: unpaved
## bridge: stretch without ground below, in metres · w: half width · no_cars: traffic never uses it · rail: chance of having a guard rail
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
	# Across the Cauca river: Riofrío, lake Calima and the Pacific.
	{"a": "T4", "b": "R1", "n": "Puente del Cauca", "bridge": [66, 210], "p": [[230, 905], [130, 900]]},
	{"a": "R1", "b": "R2", "p": [[-75, 896]], "town": true},
	{"a": "R1", "b": "R3", "p": [[8, 1000]]},
	{"a": "R3", "b": "R2", "p": [[-150, 1040]]},
	{
		"a": "R2", "b": "L1", "n": "La Niebla", "rail": 0.7,
		"g": [0.5, 0.95, 1.05, 1, 1.1, 1, 0.9, 1.1, 1.05, 1, 0.7],
		"p": [[-250, 900], [-335, 850], [-400, 755], [-385, 640], [-445, 540], [-560, 545], [-610, 660],
			[-545, 780], [-575, 895], [-675, 900], [-745, 830], [-820, 890], [-800, 1010]],
	},
	{"a": "L1", "b": "L2", "p": [[-800, 1210], [-862, 1300], [-874, 1430]]},
	{"a": "L2", "b": "L3", "p": [[-915, 1650]], "town": true},
	{
		"a": "L3", "b": "P1", "n": "Vía al Mar", "rail": 0.7,
		"g": [0.5, 1, 1.05, 1, 1.1, 0.95, 1, 1.1, 1, 0.9, 0.6],
		"p": [[-960, 1830], [-1065, 1880], [-1185, 1850], [-1235, 1745], [-1165, 1650], [-1060, 1610], [-1015, 1525],
			[-1080, 1440], [-1195, 1430], [-1295, 1475], [-1375, 1410], [-1380, 1290]],
	},
	{
		"a": "L1", "b": "P2", "n": "La Vieja", "dirt": true, "w": 3.7, "no_cars": true,
		"g": [0.4, 0.95, 1.1, 0.7, 1.15, 1.2, 0.8, 1.1, 0.5],
		"p": [[-845, 1112], [-945, 1110], [-1035, 1060], [-1080, 965], [-1170, 915], [-1265, 945]],
	},
	{"a": "P1", "b": "P2", "p": [[-1352, 1095]], "town": true},
	{"a": "P1", "b": "P3", "p": [[-1425, 1190], [-1482, 1160]]},
	{"a": "P3", "b": "P2", "p": [[-1484, 1034], [-1420, 998]]},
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
	{"id": "parral", "kind": "depot", "n": "Viñedos El Parral", "e": 26, "f": 0.5, "s": 1, "town": "rio", "col": 0x6E2A6B},
	{"id": "pina", "kind": "depot", "n": "Piñera La Brisa", "e": 29, "f": 0.36, "s": -1, "town": "cal", "col": 0xB8860B},
	{"id": "muelle", "kind": "depot", "n": "Muelle Cinco", "e": 34, "f": 0.5, "s": 1, "town": "bue", "col": 0x1B4F72},
	{"id": "marea", "kind": "depot", "n": "Pescadería Marea Alta", "e": 35, "f": 0.5, "s": 1, "town": "bue", "col": 0x0F7C80},
	{"id": "b4", "kind": "fuel", "n": "Bomba El Lago", "e": 29, "f": 0.78, "s": -1, "col": 0xD8341A},
	{"id": "t3", "kind": "shop", "n": "Taller El Faro", "e": 33, "f": 0.5, "s": -1, "col": 0xE09F1E},
]

## Main square of each town · e: road index · at: metres along it · s: side · w, d: size · deep: how far its walls go down
## church: length of the church · towers: 0 to 2 · mark: what stands in the middle · houses: the ones on both sides
const SQUARES: Array[Dictionary] = [
	{"town": "Tuluá", "e": 1, "at": 45.0, "s": 1, "w": 34.0, "d": 30.0, "church": 18.0, "towers": 2, "trim": 0xE9AE34, "dome": 0x2A5FA8,
		"mark": "fountain", "palms": true, "houses": [TownKit.House.BALCONY, TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Bugalagrande", "e": 10, "at": 41.0, "s": 1, "w": 34.0, "d": 30.0, "church": 18.0, "towers": 1, "trim": 0x5B9BD0, "dome": 0x5B9BD0,
		"mark": "bandstand", "houses": [TownKit.House.SHOP, TownKit.House.BALCONY, TownKit.House.BALCONY]},
	{"town": "Sevilla", "e": 22, "at": 37.0, "s": -1, "w": 26.0, "d": 22.0, "deep": 5.0, "church": 17.0, "towers": 1, "trim": 0xC8452F, "dome": 0xC8452F,
		"mark": "statue", "palms": true, "houses": [TownKit.House.INN, TownKit.House.SHOP]},
	{"town": "Riofrío", "e": 25, "at": 145.0, "s": -1, "w": 30.0, "d": 22.0, "church": 16.0, "towers": 0, "trim": 0x7E3F7A, "dome": 0x7E3F7A,
		"mark": "fountain", "houses": [TownKit.House.WIDE, TownKit.House.BALCONY]},
	{"town": "Calima", "e": 30, "at": 116.0, "s": -1, "w": 27.0, "d": 13.0, "deep": 6.5, "church": 14.0, "towers": 0, "trim": 0x2F8A8A, "dome": 0x2F8A8A,
		"mark": ""},
	{"town": "Buenaventura", "e": 33, "at": 38.0, "s": 1, "w": 44.0, "d": 34.0, "deep": 2.6, "mark": "lighthouse", "palms": true},
]
