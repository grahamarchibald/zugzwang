extends TestCase
## 0.70.1: fighters stand on the painted floor. A fight on an exploration screen's painting used to pin the painting
## to cover the whole window, so its floor sat under the action bar and everyone stood on whatever was painted
## higher up (the cellar's boat, the abbey's barrels, the bell in the pit). Now the battle frames the painting so the
## feet meet the front of that screen's floor, at the scale people have there, clear of its props.

var db := GameDB.get_db()
const SIZES := [Vector2(1280, 720), Vector2(1707, 720), Vector2(1280, 960)]   # 16:9, ultrawide, 4:3


func _k(size: Vector2) -> float:
	return clampf((445.0 - 4.0 - 150.0) / 150.0, 1.5, 2.4)


func test_every_screen_fight_stands_on_its_floor() -> void:
	for mid: String in db.maps:
		var m: Dictionary = db.maps[mid]
		if not Scenery.has_screen_painting(mid):
			continue
		var fl: Array = m.get("floor", [40, 640, 1240, 790])
		var walk := Walkable.from_map(m)
		for size: Vector2 in SIZES:
			var fr := BattleFrame.frame(mid, _k(size), size, 445.0, 535.0, 3)
			check(not fr.is_empty(), "%s is framed for a fight" % mid)
			var st := float(fr["stand"])
			check(st >= float(fl[1]) and st <= float(fl[3]), "%s: the feet are on its floor (row %d)" % [mid, int(st)])
			for n in [1, 2, 3]:
				for p: Vector2 in BattleFrame.frame_feet(fr, size, 445.0, 535.0, n):
					check(p.x > float(fl[0]) and p.x < float(fl[2]), "%s %s: a fighter stands off the floor's ends (%d)" % [mid, size, int(p.x)])
					check(not walk.blocked(p), "%s %s: a fighter stands in a painted prop at %s" % [mid, size, p])


func test_the_painting_still_fills_the_field() -> void:
	for mid: String in db.maps:
		if not Scenery.has_screen_painting(mid):
			continue
		for size: Vector2 in SIZES:
			var fr := BattleFrame.frame(mid, _k(size), size, 445.0, 535.0, 3)
			var fit := Scenery.layout(size, Vector2(1280, 900), float(fr["stand"]), 445.0, 535.0, float(fr["zoom"]), float(fr["cx"]), 8.0)
			check(fit.y <= 0.0 and fit.y + 1280.0 * fit.x >= size.x, "%s %s: covers the width" % [mid, size])
			check(fit.z <= 0.0 and fit.z + 900.0 * fit.x >= 535.0, "%s %s: covers the field down to the action bar" % [mid, size])
			check(absf(fit.z + float(fr["stand"]) * fit.x - 445.0) < 1.0, "%s %s: its floor row meets the feet" % [mid, size])


func test_people_are_as_tall_as_on_the_screen() -> void:
	# The painting is scaled so a fighter matches a person on that screen next to its doors and barrels.
	var fr := BattleFrame.frame("ef_cellars", 1.94)
	var person := ScreenActor.scale_at(float(fr["stand"]), 1.4)
	check(absf(float(fr["zoom"]) * person - 1.94) < 0.01, "a cellar fighter is a cellar person's height")


func test_groups_keep_clear_of_the_foe_plates() -> void:
	for n in [1, 2, 3]:
		var s: Array = BattleFrame.fighter_spots(n)
		check(s.size() == n + 1 and float(s[-1]) <= 0.8, "the last of %d foes stands left of the plates' edge" % n)
	check(BattleFrame.spot_x(0.5, 1707, 720) == 853.5 and BattleFrame.spot_x(0.0, 1707, 720) == 853.5 - 640.0, "a wide window keeps the 16:9 spread")


## Two people who can be on a screen at the same time don't stand in each other: an NPC and a quest fight that
## can both be showing, or an NPC and a roaming foe's patch of ground.
func test_people_on_a_screen_keep_apart() -> void:
	for mid: String in db.maps:
		var m: Dictionary = db.maps[mid]
		for n: Dictionary in m.get("npcs", []):
			var at: Array = n["at"]
			for q: Dictionary in db.quests:
				var steps: Array = q["steps"]
				for i in steps.size():
					var st: Dictionary = steps[i]
					if st.get("type", "") != "battle" or st.get("map", "") != mid:
						continue
					if Array(n.get("requires", [])).has(q["id"]):
						continue   # the NPC only comes once that quest is done
					var gone := false
					for r in q.get("requires", []):
						gone = gone or Array(n.get("unless", [])).has(r)
					for a: Array in n.get("away_during", []):
						gone = gone or (String(a[0]) == q["id"] and int(a[1]) == i)
					if gone:
						continue
					var sp: Array = st["at"]
					check(absf(float(sp[0]) - float(at[0])) >= 115.0 or absf(float(sp[1]) - float(at[1])) >= 50.0,
						"%s: %s's fight (%s) stands in %s" % [mid, q["id"], st["enemy"], n.get("speaker", n.get("name", "?"))])
			for f: Dictionary in m.get("foes", []):
				var fa: Array = f["at"]
				check(absf(float(fa[0]) - float(at[0])) >= 100.0 + float(f.get("wander", 0)) or absf(float(fa[1]) - float(at[1])) >= 50.0,
					"%s: a roaming %s wanders into %s" % [mid, f["enemy"], n.get("speaker", n.get("name", "?"))])


func test_a_person_steps_out_while_their_fight_waits() -> void:
	var c := CharacterData.new()
	var falk: Dictionary = {}
	for n: Dictionary in db.maps["ef_hall"]["npcs"]:
		if n.get("speaker", "") == "falk":
			falk = n
	check(c.npc_present(falk), "Falk is in the Duel Hall")
	c.quests_done = ["q_ef_zark"]
	c.quests_taken["sq_ef_falk"] = true
	c.quest_steps["sq_ef_falk"] = 2
	check(c.quest_status("sq_ef_falk") != "locked", "Falk's quest is open after the King's arrival")
	check(not c.npc_present(falk), "while his grudge match waits in the ring, Falk isn't also standing by the wall")
	c.quest_steps["sq_ef_falk"] = 3
	check(c.npc_present(falk), "he's back after the match")
