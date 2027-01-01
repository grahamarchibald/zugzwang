extends SceneTree
## Headless test runner:
##   godot --headless --path . -s res://tests/run_tests.gd

const SUITES := [
	"res://tests/test_data.gd",
	"res://tests/test_engine.gd",
	"res://tests/test_character.gd",
	"res://tests/test_german.gd",
	"res://tests/test_specs.gd",
	"res://tests/test_music.gd",
	"res://tests/test_speech.gd",
	"res://tests/test_loot.gd",
	"res://tests/test_difficulty.gd",
	"res://tests/test_duel_hall.gd",
	"res://tests/test_anims.gd",
	"res://tests/test_ranged.gd",
	"res://tests/test_compare.gd",
	"res://tests/test_v36.gd",
	"res://tests/test_v37.gd",
	"res://tests/test_v38.gd",
	"res://tests/test_v39.gd",
	"res://tests/test_v40.gd",
	"res://tests/test_v41.gd",
	"res://tests/test_v42.gd",
	"res://tests/test_v43.gd",
	"res://tests/test_v44.gd",
	"res://tests/test_v45.gd",
	"res://tests/test_v46.gd",
	"res://tests/test_v48.gd",
	"res://tests/test_v49.gd",
	"res://tests/test_v50.gd",
	"res://tests/test_v53.gd",
	"res://tests/test_v54.gd",
	"res://tests/test_v55.gd",
	"res://tests/test_v56.gd",
	"res://tests/test_v57.gd",
	"res://tests/test_v58.gd",
	"res://tests/test_v59.gd",
	"res://tests/test_v60.gd",
	"res://tests/test_v61.gd",
	"res://tests/test_v62.gd",
	"res://tests/test_v63.gd",
	"res://tests/test_v64.gd",
	"res://tests/test_v65.gd",
	"res://tests/test_v66.gd",
	"res://tests/test_v67.gd",
	"res://tests/test_v68.gd",
	"res://tests/test_v69.gd",
	"res://tests/test_v70.gd",
	"res://tests/test_v70_1.gd",
	"res://tests/test_v71.gd",
	"res://tests/test_v72.gd",
	"res://tests/test_v724.gd",
	"res://tests/test_v725.gd",
	"res://tests/test_v726.gd",
	"res://tests/test_v73.gd",
	"res://tests/test_v733.gd",
	"res://tests/test_v734.gd",
	"res://tests/test_v735.gd",
]


## 0.73: a script error ends a test early without failing a check, so it used to count as a pass. Now it fails it.
class ErrorCatcher extends Logger:
	var errors: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var what := rationale if rationale != "" else code
		if error_type == ERROR_TYPE_SCRIPT and not what.contains("Identifier not found: Game") and not what.contains("Failed to compile depended scripts"):
			errors.append("%s (%s:%d in %s)" % [what, file.get_file(), line, function])


func _initialize() -> void:
	var total := 0
	var failed: Array = []
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	# TEST_SHARD=1/3 runs every third suite, so three processes can share the work (give each its own XDG_DATA_HOME).
	var shard := OS.get_environment("TEST_SHARD").split("/")
	for i in SUITES.size():
		if shard.size() == 2 and i % int(shard[1]) != int(shard[0]) - 1:
			continue
		var path: String = SUITES[i]
		var suite: TestCase = load(path).new()
		for m in suite.get_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			suite.current_test = "%s::%s" % [path.get_file(), name]
			if OS.get_environment("TEST_VERBOSE") != "": print("RUN ", suite.current_test)
			# 0.53: every test starts from its own fixed random seed, so a run never passes or fails on luck.
			# TEST_SEED shifts every seed at once, to check that no test leans on one lucky roll.
			seed(hash(suite.current_test) + int(OS.get_environment("TEST_SEED")))
			var before := suite.failures.size()
			catcher.errors.clear()
			suite.call(name)
			if not catcher.errors.is_empty():
				suite.failures.append("%s: script error: %s" % [suite.current_test, catcher.errors[0]])
			if suite.failures.size() > before:
				failed.append_array(suite.failures.slice(before))
	for f in failed:
		printerr("FAIL  ", f)
	print("%d tests, %d failure(s)" % [total, failed.size()])
	quit(1 if not failed.is_empty() else 0)
