class_name MapEje
extends RefCounted
## Region 2, yellow: Risaralda and Caldas, from the toll gate of the coffee highway up to Manizales.
## The format is explained in RoadData.

const ORIGIN := Vector2(-2640, 0)
const EXTENT := Vector2(2160, 2420)
const TERRAIN := "res://data/terrain_eje.bin"
const HOME := "peaje"
const LEVEL := 2
const TRIPS := 4
const TOLL := 400
const PAY := 1.4
const RIVER := false
const LAKE := {}
const COAST := -INF
const MIST := 300.0

const NODES := {
	"G": [700, 150, 172],
	"PE0": [760, 620, 160], "PE1": [960, 600, 162], "PE2": [740, 800, 158], "PE3": [950, 790, 160],
	"D0": [1260, 900, 166], "SR0": [1560, 1180, 205], "SR1": [1740, 1200, 206],
	"CH0": [1180, 1720, 150], "CH1": [1360, 1760, 152],
	"M0": [2160, 2060, 322], "M1": [2350, 2080, 325], "M2": [2180, 2250, 323],
}

const TOWNS := {"Pereira": "PE0", "Santa Rosa": "SR0", "Chinchiná": "CH0", "Manizales": "M0"}

const EDGES: Array[Dictionary] = [
	{"a": "G", "b": "PE0", "n": "Autopista del Café", "p": [[690, 310], [725, 470]]},
	{"a": "G", "b": "PE1", "p": [[850, 190], [985, 320], [1000, 470]]},
	{"a": "PE0", "b": "PE1", "p": [[860, 612]], "town": true},
	{"a": "PE0", "b": "PE2", "p": [[752, 710]], "town": true},
	{"a": "PE2", "b": "PE3", "p": [[845, 797]], "town": true},
	{"a": "PE1", "b": "PE3", "p": [[952, 695]], "town": true},
	{"a": "PE3", "b": "D0", "n": "Viaducto César Gaviria", "bridge": [66, 258], "p": [[1050, 805], [1160, 850]]},
	{
		"a": "D0", "b": "SR0", "n": "La Helicoidal", "rail": 0.7,
		"g": [0.7, 1, 1.05, 1, 0.8],
		"p": [[1365, 905], [1465, 960], [1440, 1070]],
	},
	{"a": "SR0", "b": "SR1", "p": [[1650, 1195]], "town": true},
	{
		"a": "SR0", "b": "CH1", "n": "Bajada a Chinchiná", "rail": 0.6,
		"p": [[1520, 1300], [1420, 1380], [1440, 1500], [1535, 1580], [1500, 1700]],
	},
	{"a": "CH0", "b": "CH1", "p": [[1270, 1735]], "town": true},
	{
		"a": "CH0", "b": "PE2", "n": "Vía a Marsella", "rail": 0.4,
		"p": [[1040, 1665], [920, 1540], [840, 1400], [900, 1270], [860, 1130], [765, 1000]],
	},
	{
		"a": "CH1", "b": "M0", "n": "Subida a Manizales", "rail": 0.75,
		"g": [0.6, 1, 1.05, 0.95, 1.1, 1, 0.9, 1.1, 1, 1.05, 0.7],
		"p": [[1480, 1810], [1600, 1780], [1685, 1685], [1640, 1565], [1710, 1460], [1840, 1450], [1920, 1550], [1860, 1660],
			[1795, 1760], [1860, 1865], [1980, 1855], [2040, 1750], [2080, 1640], [2200, 1620], [2270, 1720], [2220, 1840],
			[2145, 1930]],
	},
	{"a": "M0", "b": "M1", "p": [[2255, 2075]], "town": true},
	{"a": "M0", "b": "M2", "p": [[2165, 2155]], "town": true},
	{"a": "M2", "b": "M1", "p": [[2300, 2270], [2375, 2190]]},
	{
		"a": "SR1", "b": "M1", "n": "Los Termales", "dirt": true, "w": 3.7, "no_cars": true,
		"g": [0.4, 1.3, 0.7, 1.4, 0.6, 1.4, 0.7, 1.4, 0.7, 1.2, 0.4],
		"p": [[1860, 1180], [1960, 1100], [2080, 1100], [2150, 1200], [2105, 1310], [2180, 1400], [2310, 1390], [2400, 1480],
			[2375, 1600], [2440, 1700], [2515, 1800], [2480, 1920], [2440, 2020]],
	},
]

const SITES: Array[Dictionary] = [
	{"id": "peaje", "kind": "gate", "n": "Peaje Filandia", "e": 0, "f": 0.22, "s": 1, "col": 0x1F6FB5, "to": "valle"},
	{"id": "ropa", "kind": "depot", "n": "Confecciones La Villa", "e": 1, "f": 0.68, "s": -1, "town": "per", "col": 0x2B6CB0},
	{"id": "chorizo", "kind": "depot", "n": "Chorizos Doña Fabiola", "e": 6, "f": 0.12, "s": 1, "town": "per", "col": 0xB23A2A},
	{"id": "panela", "kind": "depot", "n": "Trapiche El Rosario", "e": 11, "f": 0.3, "s": 1, "town": "chi", "col": 0x8A5A2B},
	{"id": "tostado", "kind": "depot", "n": "Café del Alba", "e": 11, "f": 0.12, "s": -1, "town": "chi", "col": 0x5A2E1C},
	{"id": "herrajes", "kind": "depot", "n": "Herrajes El Ruiz", "e": 15, "f": 0.45, "s": -1, "town": "man", "col": 0x2B3338},
	{"id": "papa", "kind": "depot", "n": "Papas del Nevado", "e": 14, "f": 0.6, "s": 1, "town": "man", "col": 0xA9803A},
	{"id": "b6", "kind": "fuel", "n": "Bomba La Villa", "e": 1, "f": 0.36, "s": -1, "col": 0xD8341A},
	{"id": "b7", "kind": "fuel", "n": "Bomba La Postrera", "e": 8, "f": 0.6, "s": -1, "col": 0xD8341A},
	{"id": "t5", "kind": "shop", "n": "Taller Matecaña", "e": 3, "f": 0.5, "s": 1, "col": 0xE09F1E},
	{"id": "t6", "kind": "shop", "n": "Taller Las Araucarias", "e": 8, "f": 0.72, "s": 1, "col": 0xE09F1E},
]

const LANDMARKS: Array[Dictionary] = []

const SQUARES: Array[Dictionary] = [
	{"town": "Pereira", "e": 2, "at": 100.0, "s": 1, "w": 38.0, "d": 32.0, "deep": 4.0, "church": 19.0, "towers": 1, "trim": 0xD9A441, "dome": 0x7A3B2E,
		"mark": "statue", "palms": true, "houses": [TownKit.House.BALCONY, TownKit.House.SHOP, TownKit.House.INN]},
	{"town": "Santa Rosa", "e": 8, "at": 38.0, "s": 1, "w": 26.0, "d": 22.0, "deep": 5.0, "church": 16.0, "towers": 1, "trim": 0xC8452F, "dome": 0xC8452F,
		"mark": "fountain", "houses": [TownKit.House.SHOP, TownKit.House.INN]},
	{"town": "Chinchiná", "e": 10, "at": 95.0, "s": 1, "w": 28.0, "d": 24.0, "deep": 5.0, "church": 17.0, "towers": 1, "trim": 0x3E7D32, "dome": 0x3E7D32,
		"mark": "bandstand", "palms": true, "houses": [TownKit.House.SHOP, TownKit.House.BALCONY]},
	{"town": "Manizales", "e": 13, "at": 100.0, "s": -1, "w": 36.0, "d": 30.0, "deep": 7.0, "church": 20.0, "towers": 2, "trim": 0x8F959B, "dome": 0x5F666D,
		"mark": "statue", "houses": [TownKit.House.BALCONY, TownKit.House.INN, TownKit.House.SHOP]},
]


## Shape of the land away from the roads: it rises from the Cauca, in the west, to the snow-capped mountains.
static func base_height(west: float, _z: float) -> float:
	return 158.0 + MathX.ease01((west - 1300.0) / 1000.0) * 190.0 + MathX.ease01((west - 2380.0) / 250.0) * 100.0 \
		- MathX.ease01((900.0 - west) / 450.0) * 45.0
