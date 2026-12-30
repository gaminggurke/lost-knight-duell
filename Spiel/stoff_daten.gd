extends RefCounted
## Stoff-Netze der Aermel (Bogenschuetzinnen), fuer umhang.gd. Erzeugt von Quellen/bau/stoff_daten.py aus
## Quellen/bau/work/<figur>/<figur>_stoff.json: je Seite CU x CV Knochen, obere Reihe starr am Knochen "halt",
## "laenge" je Spalte bis zum Saum, "richtung" = Haengerichtung in der Ruhelage (Modellraum).
const AERMEL := {
	"flamme": {
		"R": {"CU": 8, "CV": 10, "knochen": "wingR%d_%d",
			"oben": [Vector3(-0.1886, 1.2218, 0.0557), Vector3(-0.1865, 1.1889, 0.0394), Vector3(-0.2089, 1.1575, 0.0434), Vector3(-0.2340, 1.1288, 0.0509), Vector3(-0.2597, 1.1007, 0.0590), Vector3(-0.2856, 1.0729, 0.0675), Vector3(-0.3116, 1.0453, 0.0762), Vector3(-0.3374, 1.0175, 0.0849)],
			"halt": ["upperarmR", "upperarmR", "forearmR", "forearmR", "forearmR", "forearmR", "forearmR", "forearmR"],
			"laenge": [0.6230, 0.6576, 0.6619, 0.7244, 0.7648, 0.7780, 0.7035, 0.5924],
			"richtung": [Vector3(-0.0010, -0.9907, -0.1364), Vector3(-0.0696, -0.9906, -0.1179), Vector3(-0.0959, -0.9872, -0.1271), Vector3(-0.1145, -0.9830, -0.1436), Vector3(-0.1307, -0.9788, -0.1574), Vector3(-0.1461, -0.9750, -0.1676), Vector3(-0.1654, -0.9720, -0.1666), Vector3(-0.1911, -0.9694, -0.1538)]},
		"L": {"CU": 8, "CV": 10, "knochen": "wingL%d_%d",
			"oben": [Vector3(0.1834, 1.2196, -0.0800), Vector3(0.1918, 1.1923, -0.0870), Vector3(0.2158, 1.1729, -0.0800), Vector3(0.2408, 1.1553, -0.0715), Vector3(0.2660, 1.1382, -0.0626), Vector3(0.2913, 1.1214, -0.0534), Vector3(0.3167, 1.1048, -0.0442), Vector3(0.3422, 1.0884, -0.0348)],
			"halt": ["upperarmL", "upperarmL", "forearmL", "forearmL", "forearmL", "forearmL", "forearmL", "forearmL"],
			"laenge": [0.6477, 0.6790, 0.7004, 0.7495, 0.7789, 0.8030, 0.7656, 0.6619],
			"richtung": [Vector3(-0.0091, -0.9915, -0.1299), Vector3(0.0279, -0.9925, -0.1194), Vector3(0.0401, -0.9907, -0.1300), Vector3(0.0488, -0.9881, -0.1458), Vector3(0.0574, -0.9851, -0.1622), Vector3(0.0658, -0.9815, -0.1799), Vector3(0.0788, -0.9773, -0.1968), Vector3(0.1014, -0.9715, -0.2141)]},
		"kapseln": [["upperarm<S>", "forearm<S>", 0.045], ["forearm<S>", "hand<S>", 0.042], ["thighR", "shinR", 0.085], ["thighL", "shinL", 0.085], ["hips", "chest", 0.130], ["chest", "neck", 0.120]]},
	"frost": {
		"R": {"CU": 8, "CV": 10, "knochen": "wingR%d_%d",
			"oben": [Vector3(-0.1796, 1.3194, 0.1194), Vector3(-0.2007, 1.2698, 0.1343), Vector3(-0.2263, 1.2220, 0.1480), Vector3(-0.2604, 1.1786, 0.1568), Vector3(-0.3006, 1.1400, 0.1614), Vector3(-0.3427, 1.1032, 0.1645), Vector3(-0.3855, 1.0673, 0.1671), Vector3(-0.4285, 1.0315, 0.1699)],
			"halt": ["upperarmR", "upperarmR", "upperarmR", "forearmR", "forearmR", "forearmR", "forearmR", "forearmR"],
			"laenge": [0.4825, 0.4282, 0.3569, 0.2329, 0.2830, 0.2891, 0.3573, 0.4216],
			"richtung": [Vector3(0.0869, -0.9186, 0.3855), Vector3(0.0501, -0.9505, 0.3066), Vector3(0.0236, -0.9776, 0.2092), Vector3(0.0118, -0.9944, 0.1054), Vector3(0.0566, -0.9908, -0.1230), Vector3(0.1212, -0.9332, -0.3382), Vector3(0.2171, -0.8307, -0.5126), Vector3(0.2917, -0.7065, -0.6448)]},
		"L": {"CU": 8, "CV": 10, "knochen": "wingL%d_%d",
			"oben": [Vector3(0.1532, 1.3322, 0.0415), Vector3(0.1400, 1.2798, 0.0456), Vector3(0.1260, 1.2276, 0.0514), Vector3(0.1376, 1.1776, 0.0607), Vector3(0.1860, 1.1559, 0.0712), Vector3(0.2384, 1.1446, 0.0809), Vector3(0.2914, 1.1364, 0.0902), Vector3(0.3443, 1.1278, 0.0996)],
			"halt": ["upperarmL", "upperarmL", "upperarmL", "upperarmL", "forearmL", "forearmL", "forearmL", "forearmL"],
			"laenge": [0.5301, 0.4650, 0.4188, 0.3665, 0.3389, 0.3459, 0.4332, 0.5204],
			"richtung": [Vector3(-0.0859, -0.9666, 0.2416), Vector3(-0.0114, -0.9856, 0.1689), Vector3(0.0698, -0.9957, 0.0617), Vector3(0.0902, -0.9920, -0.0885), Vector3(-0.0281, -0.9677, -0.2505), Vector3(-0.1387, -0.9118, -0.3865), Vector3(-0.2405, -0.8608, -0.4485), Vector3(-0.3002, -0.8119, -0.5007)]},
		"kapseln": [["upperarm<S>", "forearm<S>", 0.045], ["forearm<S>", "hand<S>", 0.042], ["thighR", "shinR", 0.085], ["thighL", "shinL", 0.085], ["hips", "chest", 0.130], ["chest", "neck", 0.120]]},
}
