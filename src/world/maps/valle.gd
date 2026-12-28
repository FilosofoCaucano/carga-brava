class_name MapValle
extends RefCounted
## Region 1, green: Valle del Cauca and Quindío, from the port of Buenaventura to the tunnel of La Línea.
## The format is explained in RoadData.

const ORIGIN := Vector2(-4288, -110)
const EXTENT := Vector2(5928, 2620)
const TERRAIN := "res://data/terrain.bin"
const HOME := "t1"            ## Yard where a new game starts.
const LEVEL := 1              ## 1 green, 2 yellow, 3 red.
const TRIPS := 0              ## Deliveries it asks for before opening its gate.
const TOLL := 0               ## Paid once, in thousands of pesos.
const PAY := 1.0              ## Hard regions pay more.
const RIVER := true
const MIST := INF             ## This map chooses its countryside by itself: see World.region().

const NODES := {
	"T0": [600, 900, 2], "T1": [560, 610, 2], "T2": [850, 880, 4], "T3": [640, 1190, 2],
	"T4": [330, 910, 1.5], "B": [700, 2000, 3], "B1": [450, 1890, 2], "B2": [960, 1950, 7],
	"J1": [1150, 790, 14], "J2": [1180, 1250, 22], "J3": [1250, 1800, 27],
	"S": [2060, 1400, 236], "S1": [1880, 1385, 233], "S2": [2070, 1170, 233], "S3": [2060, 1640, 239],
	"R1": [20, 900, 3], "R2": [-170, 905, 4], "R3": [-60, 1080, 4],
	"L1": [-750, 1130, 108], "L2": [-900, 1570, 108], "L3": [-915, 1725, 109],
	"P1": [-1360, 1180, 2.4], "P2": [-1330, 1010, 2.4], "P3": [-1500, 1098, 2],
	"CA0": [2420, 1900, 190], "CA1": [2600, 1890, 191],
	"A0": [2960, 2080, 214], "A1": [3140, 2100, 216], "A2": [2970, 1890, 213], "A3": [3150, 1910, 215], "G": [2760, 2370, 205],
	"C0": [3400, 2030, 230], "C1": [3570, 2010, 232], "K0": [4130, 1780, 258], "K1": [4140, 1600, 258], "H": [3760, 1440, 326],
}

const TOWNS := {"Tuluá": "T0", "Bugalagrande": "B", "Sevilla": "S", "Riofrío": "R1", "Calima": "L2", "Buenaventura": "P1",
	"Caicedonia": "CA0", "Armenia": "A0", "Calarcá": "C0", "Cajamarca": "K0"}

const LAKE := {"x": -640.0, "z": 1400.0, "rx": 185.0, "rz": 190.0, "y": 105.0}   ## Lago Calima.
const COAST := -1555.0                    ## West of here everything is sea.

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
	# East of Sevilla: Quindío, the tunnel under the Central Cordillera and the old pass above it.
	{
		"a": "S3", "b": "CA0", "n": "Vía a Caicedonia", "rail": 0.6,
		"p": [[2085, 1760], [2050, 1870], [2110, 1960], [2210, 1940], [2270, 1840], [2350, 1840]],
	},
	{"a": "CA0", "b": "CA1", "p": [[2510, 1905]], "town": true},
	{"a": "CA1", "b": "A2", "n": "Barragán", "rail": 0.5, "p": [[2690, 1860], [2790, 1800], [2890, 1820]]},
	{"a": "A0", "b": "A1", "p": [[3050, 2095]], "town": true},
	{"a": "A2", "b": "A0", "p": [[2955, 1985]], "town": true},
	{"a": "A3", "b": "A1", "p": [[3155, 2005]], "town": true},
	{"a": "A2", "b": "A3", "p": [[3060, 1895]], "town": true},
	{"a": "A0", "b": "G", "n": "Autopista del Café", "p": [[2925, 2190], [2860, 2300]]},
	{"a": "G", "b": "CA0", "p": [[2640, 2350], [2510, 2250], [2420, 2090]]},
	{"a": "A1", "b": "C0", "p": [[3230, 2140], [3325, 2090]]},
	{"a": "A3", "b": "C0", "p": [[3240, 1890], [3335, 1935]]},
	{"a": "C0", "b": "C1", "p": [[3485, 2030]], "town": true},
	{"a": "C1", "b": "K0", "n": "Túnel de La Línea", "tunnel": [150, 470], "p": [[3660, 1985], [3752, 1945], [3890, 1885], [4028, 1825]]},
	{"a": "K0", "b": "K1", "p": [[4145, 1690]], "town": true},
	{
		"a": "K1", "b": "H", "n": "Alto de La Línea", "rail": 0.6, "no_cars": true,
		"g": [0.5, 1, 1.05, 1, 1.1, 1, 1.05, 0.6],
		"p": [[4185, 1500], [4155, 1390], [4050, 1350], [3960, 1410], [3965, 1515], [3895, 1580], [3805, 1540]],
	},
	{
		"a": "H", "b": "C1", "n": "Alto de La Línea", "rail": 0.6, "no_cars": true,
		"g": [0.6, 1.05, 1, 1.1, 1, 1.05, 1.1, 1, 0.6],
		"p": [[3690, 1365], [3590, 1365], [3530, 1450], [3580, 1550], [3680, 1610], [3670, 1710], [3565, 1740], [3490, 1810],
			[3505, 1910]],
	},
]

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
	{"id": "citricos", "kind": "depot", "n": "Cítricos El Edén", "e": 38, "f": 0.22, "s": 1, "town": "cai", "col": 0xE07B1E},
	{"id": "platano", "kind": "depot", "n": "Plátanos Don Chepe", "e": 43, "f": 0.3, "s": 1, "town": "arm", "col": 0x3E7D32},
	{"id": "flores", "kind": "depot", "n": "Flores del Quindío", "e": 46, "f": 0.4, "s": -1, "town": "arm", "col": 0xB83A6B},
	{"id": "guadua", "kind": "depot", "n": "Guaduas La Ceiba", "e": 45, "f": 0.55, "s": -1, "town": "cla", "col": 0x4F7A3A},
	{"id": "arracacha", "kind": "depot", "n": "Acopio La Despensa", "e": 50, "f": 0.12, "s": -1, "town": "caj", "col": 0x8A5A2B},
	{"id": "b5", "kind": "fuel", "n": "Bomba La Herradura", "e": 44, "f": 0.45, "s": 1, "col": 0xD8341A},
	{"id": "t4", "kind": "shop", "n": "Taller El Cuyabro", "e": 38, "f": 0.72, "s": -1, "col": 0xE09F1E},
	{"id": "peaje", "kind": "gate", "n": "Peaje Filandia", "e": 43, "f": 0.8, "s": -1, "col": 0x1F6FB5, "to": "eje"},
	{"id": "betania", "kind": "gate", "n": "Peaje Betania", "e": 6, "f": 0.2, "s": 1, "col": 0x1F6FB5, "to": "sur"},
]

const LANDMARKS: Array[Dictionary] = []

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
	{"town": "Caicedonia", "e": 37, "at": 60.0, "s": 1, "w": 26.0, "d": 24.0, "deep": 4.0, "church": 17.0, "towers": 1, "trim": 0x4E8A5B, "dome": 0x4E8A5B,
		"mark": "fountain", "houses": [TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Armenia", "e": 39, "at": 90.0, "s": 1, "w": 36.0, "d": 30.0, "deep": 4.0, "church": 19.0, "towers": 2, "trim": 0xD9A441, "dome": 0x8C3B2E,
		"mark": "statue", "palms": true, "houses": [TownKit.House.BALCONY, TownKit.House.SHOP, TownKit.House.INN]},
	{"town": "Calarcá", "e": 47, "at": 80.0, "s": -1, "w": 28.0, "d": 24.0, "deep": 5.0, "church": 17.0, "towers": 1, "trim": 0x3B7FB5, "dome": 0x3B7FB5,
		"mark": "bandstand", "palms": true, "houses": [TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Cajamarca", "e": 49, "at": 90.0, "s": 1, "w": 26.0, "d": 22.0, "deep": 5.0, "church": 16.0, "towers": 1, "trim": 0xC8452F, "dome": 0xC8452F,
		"mark": "statue", "houses": [TownKit.House.INN, TownKit.House.SHOP]},
]
