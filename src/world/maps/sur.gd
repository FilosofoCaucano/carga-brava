class_name MapSur
extends RefCounted
## Region 3, green: the south of Valle del Cauca, from the toll gate of Betania to Cali and Jamundí. The Cauca splits it:
## Cali and Yumbo at the foot of the Farallones on one bank, Palmira and Buga among cane fields on the other.
## The format is explained in RoadData.

const ORIGIN := Vector2(-1504, -160)
const EXTENT := Vector2(2800, 2640)
const TERRAIN := "res://data/terrain_sur.bin"
const HOME := "betania"
const LEVEL := 1
const TRIPS := 2
const TOLL := 200
const PAY := 1.15
const RIVER := true
const LAKE := {}
const COAST := -INF
const MIST := 105.0

const NODES := {
	"T0": [-260, 700, 4], "C1": [-260, 480, 4], "C2": [-270, 930, 5], "C3": [-60, 690, 3], "C4": [-480, 720, 10],
	"R0": [50, 725, 3], "Y0": [-330, 1500, 6], "Y1": [-130, 1510, 4],
	"P0": [880, 1000, 6], "P1": [1090, 1010, 9], "P2": [890, 1200, 6],
	"B0": [760, 2020, 8], "B1": [950, 2030, 12], "B2": [770, 2200, 9],
	"J0": [-300, 60, 6], "J1": [-110, 70, 4],
	"K0": [-1050, 950, 155], "GI": [1270, 1480, 66],
}

const TOWNS := {"Cali": "T0", "Yumbo": "Y0", "Palmira": "P0", "Buga": "B0", "Jamundí": "J0"}

const EDGES: Array[Dictionary] = [
	{"a": "C1", "b": "T0", "p": [[-255, 590]], "town": true, "city": true},
	{"a": "T0", "b": "C2", "p": [[-262, 815]], "town": true, "city": true},
	{"a": "T0", "b": "C3", "p": [[-160, 700]], "town": true, "city": true},
	{"a": "C4", "b": "T0", "p": [[-370, 705]], "town": true, "city": true},
	{"a": "C1", "b": "C3", "p": [[-150, 490], [-75, 570]], "town": true, "city": true},
	{"a": "C3", "b": "C2", "p": [[-70, 800], [-150, 905]], "town": true, "city": true},
	{"a": "C2", "b": "C4", "p": [[-390, 915], [-470, 840]], "town": true},
	{"a": "C4", "b": "C1", "p": [[-465, 590], [-385, 495]], "town": true},
	{"a": "C2", "b": "Y0", "n": "Autopista a Yumbo", "p": [[-290, 1080], [-360, 1290]]},
	{"a": "C3", "b": "R0", "p": [[-5, 705]]},
	{"a": "R0", "b": "Y1", "n": "Vía Cencar", "p": [[40, 880], [20, 1120], [-60, 1350]]},
	{"a": "Y0", "b": "Y1", "p": [[-230, 1508]], "town": true},
	{"a": "R0", "b": "P0", "n": "Recta Cali–Palmira", "bridge": [80, 222], "p": [[200, 742], [540, 862]]},
	{"a": "Y1", "b": "P2", "n": "Paso de La Torre", "bridge": [182, 324], "p": [[60, 1480], [300, 1400], [600, 1290]]},
	{"a": "P0", "b": "P1", "p": [[985, 1003]], "town": true},
	{"a": "P0", "b": "P2", "p": [[883, 1100]], "town": true},
	{"a": "P2", "b": "P1", "p": [[1000, 1195], [1085, 1120]], "town": true},
	{"a": "P2", "b": "B0", "n": "Panamericana", "p": [[870, 1450], [800, 1740]]},
	{"a": "Y1", "b": "B0", "n": "Vía a Mediacanoa", "bridge": [626, 767],
		"p": [[-60, 1700], [-40, 1900], [30, 2030], [170, 2060], [330, 2070], [550, 2060]]},
	{"a": "B0", "b": "B1", "p": [[855, 2022]], "town": true},
	{"a": "B0", "b": "B2", "p": [[765, 2110]], "town": true},
	{"a": "B2", "b": "B1", "p": [[790, 2300], [880, 2345], [980, 2300], [1000, 2150]]},
	{"a": "C1", "b": "J0", "n": "Panamericana sur", "p": [[-280, 350], [-315, 200]]},
	{"a": "J0", "b": "J1", "p": [[-205, 66]], "town": true},
	{"a": "J1", "b": "P1", "n": "Vía a Candelaria", "bridge": [228, 384],
		"p": [[60, 60], [190, 75], [420, 190], [720, 420], [980, 700], [1080, 880]]},
	{
		"a": "C4", "b": "K0", "n": "Vía al Mar", "rail": 0.7,
		"g": [0.6, 1, 1.05, 1, 1.1, 1, 1, 1.05, 0.8],
		"p": [[-600, 680], [-720, 625], [-815, 655], [-810, 745], [-710, 790], [-620, 840], [-630, 930], [-730, 945], [-840, 880],
			[-930, 790], [-1030, 760], [-1075, 845]],
	},
	{
		"a": "K0", "b": "Y0", "n": "Bajada de Dapa", "rail": 0.6,
		"p": [[-1090, 1070], [-1010, 1170], [-880, 1150], [-780, 1080], [-680, 1120], [-700, 1230], [-820, 1290], [-900, 1380],
			[-850, 1480], [-730, 1470], [-620, 1400], [-520, 1430], [-430, 1500]],
	},
	{
		"a": "K0", "b": "J0", "n": "Vía a Pance", "dirt": true, "w": 3.7, "no_cars": true,
		"g": [0.5, 1.2, 0.8, 1.3, 0.7, 1.3, 0.7, 1.2, 0.8, 1.1, 0.5],
		"p": [[-1160, 880], [-1200, 760], [-1130, 650], [-1180, 530], [-1090, 440], [-970, 480], [-880, 420], [-900, 300],
			[-780, 240], [-660, 290], [-560, 220], [-470, 110], [-390, 60]],
	},
	{"a": "P1", "b": "GI", "n": "Vía a El Paraíso", "rail": 0.4, "p": [[1200, 1080], [1290, 1200], [1320, 1340]]},
	{"a": "GI", "b": "B1", "n": "Vía a El Paraíso", "rail": 0.4, "p": [[1180, 1600], [1230, 1760], [1130, 1900]]},
]

const SITES: Array[Dictionary] = [
	{"id": "betania", "kind": "gate", "n": "Peaje Betania", "e": 21, "f": 0.42, "s": -1, "col": 0x1F6FB5, "to": "valle"},
	{"id": "sonido", "kind": "depot", "n": "Sonido La Rumba", "e": 10, "f": 0.28, "s": -1, "town": "cali", "col": 0x8E2F6B},
	{"id": "medicinas", "kind": "depot", "n": "Laboratorio San Rafael", "e": 22, "f": 0.4, "s": 1, "town": "cali", "col": 0x2A7FC0},
	{"id": "cemento", "kind": "depot", "n": "Cementos El Cerro", "e": 8, "f": 0.7, "s": -1, "town": "yum", "col": 0x5F666D},
	{"id": "papel", "kind": "depot", "n": "Papelera del Pacífico", "e": 10, "f": 0.72, "s": -1, "town": "yum", "col": 0x2B6CB0},
	{"id": "vivero", "kind": "depot", "n": "Viveros de Dapa", "e": 26, "f": 0.05, "s": 1, "town": "yum", "col": 0x3E7D32},
	{"id": "maiz", "kind": "depot", "n": "Granos La Llanura", "e": 12, "f": 0.75, "s": 1, "town": "pal", "col": 0xC98A1E},
	{"id": "manjar", "kind": "depot", "n": "Manjar Doña Elvia", "e": 17, "f": 0.8, "s": 1, "town": "bug", "col": 0xB06A2E},
	{"id": "arroz", "kind": "depot", "n": "Molino El Arrozal", "e": 22, "f": 0.75, "s": -1, "town": "jam", "col": 0x8A7A3A},
	{"id": "cholado", "kind": "depot", "n": "Frutas El Cholado", "e": 24, "f": 0.06, "s": 1, "town": "jam", "col": 0xD8482F},
	{"id": "b8", "kind": "fuel", "n": "Bomba Menga", "e": 8, "f": 0.35, "s": 1, "col": 0xD8341A},
	{"id": "b9", "kind": "fuel", "n": "Bomba El Cerrito", "e": 17, "f": 0.4, "s": -1, "col": 0xD8341A},
	{"id": "b10", "kind": "fuel", "n": "Bomba Candelaria", "e": 24, "f": 0.6, "s": 1, "col": 0xD8341A},
	{"id": "t7", "kind": "shop", "n": "Taller La Recta", "e": 12, "f": 0.5, "s": -1, "col": 0xE09F1E},
	{"id": "t8", "kind": "shop", "n": "Taller Los Farallones", "e": 22, "f": 0.55, "s": 1, "col": 0xE09F1E},
]

## Cristo Rey looks at Cali from its hill.
const HILL := Vector2(-640, 500)
const LANDMARKS: Array[Dictionary] = [{"kind": "christ", "at": HILL, "y": 84.0, "size": 1.9, "turn": -PI / 2.0}]

const SQUARES: Array[Dictionary] = [
	{"town": "Cali", "e": 1, "at": 110.0, "s": 1, "w": 38.0, "d": 32.0, "church": 19.0, "towers": 1, "trim": 0x6F9CC4, "dome": 0x4F7FB0,
		"mark": "cat", "palms": true, "houses": [TownKit.House.BALCONY, TownKit.House.SHOP, TownKit.House.INN]},
	{"town": "Yumbo", "e": 11, "at": 100.0, "s": 1, "w": 28.0, "d": 24.0, "church": 16.0, "towers": 1, "trim": 0xC8452F, "dome": 0xC8452F,
		"mark": "bandstand", "houses": [TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Palmira", "e": 14, "at": 105.0, "s": 1, "w": 34.0, "d": 30.0, "church": 18.0, "towers": 1, "trim": 0xE9AE34, "dome": 0x3E7D32,
		"mark": "fountain", "palms": true, "houses": [TownKit.House.BALCONY, TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Buga", "e": 19, "at": 95.0, "s": 1, "w": 34.0, "d": 28.0, "church": 20.0, "towers": 2, "trim": 0xB4685A, "dome": 0x9C5247,
		"mark": "statue", "palms": true, "houses": [TownKit.House.SHOP, TownKit.House.BALCONY, TownKit.House.INN]},
	{"town": "Jamundí", "e": 23, "at": 95.0, "s": -1, "w": 30.0, "d": 24.0, "church": 16.0, "towers": 0, "trim": 0x2F8A8A, "dome": 0x2F8A8A,
		"mark": "bandstand", "palms": true, "houses": [TownKit.House.WIDE, TownKit.House.SHOP]},
]


## Flat land on both sides of the Cauca, between the Farallones de Cali and the Central Cordillera.
static func base_height(west: float, z: float) -> float:
	var hill := MathX.ease01(1.0 - HILL.distance_to(Vector2(west, z)) / 230.0) * 95.0
	return 1.0 + hill + MathX.ease01((-500.0 - west) / 620.0) * 195.0 + MathX.ease01((west - 1130.0) / 330.0) * 125.0
