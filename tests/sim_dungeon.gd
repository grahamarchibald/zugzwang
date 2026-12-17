extends SceneTree
## Dungeon balance: every spec at the dungeon's level, story gear, Normal difficulty, N delves each.
## Run: godot --headless --path . -s res://tests/sim_dungeon.gd   (DUNGEON=kupferberg RUNS=20 LEVEL=7)


func _initialize() -> void:
	var did := OS.get_environment("DUNGEON") if OS.get_environment("DUNGEON") != "" else "kupferberg"
	var runs := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 20
	var d := GameDB.get_db().get_dungeon(did)
	var lvl := int(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else int(d.get("level", 7))
	print("%s at level %d, %d delves each (Normal, story gear)" % [d.get("name", did), lvl, runs])
	for spec_id: String in GameDB.get_db().specs.keys():
		var cls := String(GameDB.get_db().specs[spec_id]["class"])
		var c := Playtest.build(cls, lvl, spec_id, "story", "auto", "normal")
		var r := Playtest.dungeon_sim(c, did, "normal", runs)
		print("  %-12s clears %2d/%d  rooms %s  hp left %d%%" % [spec_id, r["clears"], r["runs"], str(r["rooms"]), int(r["hp_left"] * 100)])
	quit()
