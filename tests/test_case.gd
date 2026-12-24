class_name TestCase
extends RefCounted
## Tiny assertion helper so the suite has no external dependencies.

var checks := 0
var failures: Array[String] = []


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func near(actual: float, expected: float, tolerance: float, what: String) -> void:
	check(absf(actual - expected) <= tolerance, "%s: got %.4f, expected %.4f ± %.4f" % [what, actual, expected, tolerance])
