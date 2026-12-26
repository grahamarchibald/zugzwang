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
]


func _initialize() -> void:
	var total := 0
	var failed: Array = []
	for path in SUITES:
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
			suite.call(name)
			if suite.failures.size() > before:
				failed.append_array(suite.failures.slice(before))
	for f in failed:
		printerr("FAIL  ", f)
	print("%d tests, %d failure(s)" % [total, failed.size()])
	quit(1 if not failed.is_empty() else 0)
