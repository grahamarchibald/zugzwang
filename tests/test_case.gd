class_name TestCase
extends RefCounted
## Minimal assertion helpers for the headless test runner.

var failures: Array = []
var current_test: String = ""


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append("%s: %s" % [current_test, msg])


func check_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s: %s (expected %s, got %s)" % [current_test, msg, str(expected), str(actual)])


func check_near(actual: float, expected: float, tol: float, msg: String = "") -> void:
	if absf(actual - expected) > tol:
		failures.append("%s: %s (expected ~%s, got %s)" % [current_test, msg, str(expected), str(actual)])
