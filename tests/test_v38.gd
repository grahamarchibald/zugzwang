extends TestCase
## 0.38: quest goals (kill / collect / search / visit), hub towns with several quests at once, pick-one rewards, rare
## named foes, the carter and the hearth stone.


func _hero() -> CharacterData:
	var c := CharacterData.create("H", "warrior")
	c.level = 3
	return c


func _start(c: CharacterData, qid: String) -> void:
	for req in GameDB.get_db().get_quest(qid).get("requires", []):
		if not c.quests_done.has(req):
			c.quests_done.append(req)
	if c.quest_status(qid) == "offered":
		c.accept_quest(qid)   # 0.48: side quests are offered first
	check_eq(c.quest_status(qid), "available", "%s available" % qid)
	c.advance_quest(qid)   # the giver's dialogue
	check_eq(c.current_step(qid).get("type", ""), "goals", "%s on its goals" % qid)


func test_hubs_offer_several_quests() -> void:
	var c := _hero()
	c.quests_done.append_array(["q_cellar"])
	var open := GameDB.get_db().quests.filter(func(q): return c.quest_status(q["id"]) in ["available", "offered"]).map(func(q): return q["id"])
	check(open.has("q_wolves") and open.has("sq_sorrel") and open.has("sq_oil"), "the Abbey hub: %s" % str(open))
	c.quests_done.append_array(["q_wolves", "q_letter"])
	open = GameDB.get_db().quests.filter(func(q): return c.quest_status(q["id"]) in ["available", "offered"]).map(func(q): return q["id"])
	for q in ["q_copper", "sq_bounty", "sq_nets", "sq_ore"]:
		check(open.has(q), "Mühlbach hub offers %s" % q)
	check(not c.objectives()[0]["side"], "the main story leads the tracker")


func test_kill_goals_and_hand_in() -> void:
	var c := _hero()
	_start(c, "sq_bounty")
	var rng := RandomNumberGenerator.new()
	for i in 4:
		c.credit_kill("grey_wolf", "mine_mouth", rng)
	check_eq(c.goal_count("sq_bounty", 0), 4, "four wolves")
	c.credit_kill("grey_wolf", "mine_mouth", rng)
	check_eq(c.goal_count("sq_bounty", 0), 4, "capped")
	check(c.objective_text("sq_bounty").contains("4/4"), c.objective_text("sq_bounty"))
	c.credit_kill("bandit_thug", "gp_cliffs", rng)
	c.credit_kill("old_greyjaw", "mine_mouth", rng)   # a rare counts as its kind (but wolves are done)
	check_eq(c.current_step("sq_bounty").get("type", ""), "goals", "one thug to go")
	c.credit_kill("bandit_thug", "gp_cliffs", rng)
	check_eq(c.current_step("sq_bounty").get("type", ""), "dialogue", "done: back to Hale")
	check_eq(c.npc_quest("hale").get("marker", ""), "?", "Hale shows a gold ?")
	c.advance_quest("sq_bounty")
	check_eq(c.reward_choices("sq_bounty"), ["roadwarden_hatchet", "roadwarden_badge"], "a warrior's choice")
	var r := c.claim_reward("sq_bounty", "roadwarden_badge")
	check_eq(r["loot"], ["roadwarden_badge"], "picked the badge")
	check(c.quests_done.has("sq_bounty"), "done")


func test_collect_goals_roll() -> void:
	var c := _hero()
	_start(c, "sq_ore")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	c.credit_kill("burrowkin_digger", "mb_quay", rng)
	check_eq(c.goal_count("sq_ore", 0), 0, "only in the mine")
	for i in 40:
		c.credit_kill("burrowkin_digger", "mine_gallery", rng)
	check(c.quest_status("sq_ore") == "in_progress" and c.current_step("sq_ore").get("type", "") == "dialogue", "five nuggets")


func test_search_spots() -> void:
	var c := _hero()
	_start(c, "sq_sorrel")
	var spots := c.search_spots("abbey_garden")
	check_eq(spots.size(), 2, "two in the garden")
	c.search("sq_sorrel", 0, int(spots[0]["spot"]))
	check_eq(c.search_spots("abbey_garden").size(), 1, "one found")
	c.search("sq_sorrel", 0, int(spots[0]["spot"]))
	check_eq(c.goal_count("sq_sorrel", 0), 1, "the same spot counts once")
	var c2 := CharacterData.from_dict(c.to_dict())
	check_eq(c2.search_spots("abbey_garden").size(), 1, "progress is saved")


func test_rare_foes() -> void:
	var db := GameDB.get_db()
	for id in ["old_greyjaw", "kupferknopf"]:
		var e := db.get_enemy(id)
		check(e.get("rare", false), "%s is rare" % id)
		check(db.items.has(String(e["loot"][0]["item"])) and float(e["loot"][0]["chance"]) >= 1.0, "%s drops its piece" % id)
	var rares := 0
	for sid in db.maps:
		for f: Dictionary in db.maps[sid].get("foes", []):
			if f.has("rare_chance"):
				rares += 1
	check(rares >= 2, "rares placed")


func test_quest_rewards_exist() -> void:
	var db := GameDB.get_db()
	for q in db.quests:
		for st: Dictionary in q.get("steps", []):
			for id in st.get("choose", []):
				check(db.items.has(id), "%s reward %s" % [q["id"], id])
			for g: Dictionary in st.get("goals", []):
				if g.get("kind", "") == "kill":
					check(not db.get_enemy(String(g["enemy"])).is_empty(), "%s kills %s" % [q["id"], g["enemy"]])
				for sp: Dictionary in g.get("spots", []):
					check(db.maps.has(String(sp["map"])), "%s spot map" % q["id"])
