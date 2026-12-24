extends TestCase
## 0.53: Teacher Alicia and her cats, Ediccar as a fair, blond mage-priest, painted figures only, and random
## generators that follow the global seed (so each test runs the same every time).


func test_alicia_and_the_runaway_cats() -> void:
	var c := CharacterData.create("H", "warrior")
	c.level = 2
	check_eq(c.quest_status("sq_cats"), "locked", "the cats go missing once you can reach Mühlbach")
	for q: String in ["q_cellar", "q_wolves", "q_letter"]:
		c.quests_done.append(q)
	check_eq(c.quest_status("sq_cats"), "offered", "Alicia offers Sesame and Toby after the letter")
	c.accept_quest("sq_cats")
	var maps: Array = []
	var guard := 0
	while c.quest_status("sq_cats") != "done" and guard < 20:
		guard += 1
		var st := c.current_step("sq_cats")
		match String(st.get("type", "")):
			"dialogue":
				c.advance_quest("sq_cats")
			"goals":
				var spots: Array = (st["goals"] as Array)[0]["spots"]
				for si: int in spots.size():
					maps.append(String(spots[si]["map"]))
					c.search("sq_cats", 0, si)
			"reward":
				check(c.reward_choices("sq_cats").has("doorstopper"), "the book is one of the rewards")
				c.claim_reward("sq_cats", "doorstopper")
	check_eq(c.quest_status("sq_cats"), "done", "both cats found and brought home")
	check(maps.has("mb_quay") and maps.has("mb_inn"), "Sesame is on the quay and Toby by Kuno's fire")
	check(c.inventory.has("doorstopper"), "The Doorstopper is in the bag")


func test_alicia_stands_in_the_abbey_garden() -> void:
	var db := GameDB.get_db()
	var alicia: Dictionary = {}
	for n: Dictionary in db.maps["abbey_garden"]["npcs"]:
		if String(n.get("speaker", "")) == "alicia":
			alicia = n
	check(not alicia.is_empty(), "Teacher Alicia is in the Abbey garden")
	var said := " ".join(alicia.get("chatter", []))
	for word: String in ["Sesame", "Toby", "Fußball", "volleyball", "fae"]:
		check(said.contains(word), "her chatter mentions %s" % word)
	check_eq(String(db.story["speakers"]["alicia"]["name"]), "Teacher Alicia", "her name")
	for id: String in ["sesame_bell", "doorstopper"]:
		check(db.items.has(id) and String(db.items[id]["slot"]) == "trinket", "%s is a trinket anyone can wear" % id)


func test_ediccar_is_a_fair_blond_mage_priest() -> void:
	var db := GameDB.get_db()
	var ed: Dictionary = db.enemies["ediccar_spar"]
	var look: Dictionary = ed["appearance"]
	check_eq(String(look["hair"]), "#e6c66a", "blond hair")
	check_eq(String(look["skin"]), "#f4dcc6", "fair skin")
	check(String(look["body"]) == "#ece6d6" and String(look["armor"]) == "cloth", "white priest's robes")
	check((ed["skills"] as Array).has("dawn_prayer"), "he prays mid-fight")
	check(bool(db.skills["dawn_prayer"].get("wind_up", false)), "Dawn Prayer winds up, so it can be interrupted")
	var uses := false
	for rule: Dictionary in ed["ai"]:
		if String(rule["use"]) == "dawn_prayer":
			uses = true
	check(uses, "his AI uses Dawn Prayer")
	for n: Dictionary in db.maps["mb_quay"]["npcs"]:
		if String(n.get("speaker", "")) == "ediccar":
			check_eq(n["look"], look, "he looks the same on the quay as in the spar")


func test_figures_are_always_painted() -> void:
	var vs := VisualSettings.new()
	check(vs.find_child("painted", true, false) == null, "no drawn/painted switch in Settings")
	vs.free()
	check(not ("use_library" in ArtFigure.new()), "the switch is gone from ArtFigure too")
	var fig := ArtFigure.humanoid({"armor": "leather", "tier": 1})
	fig._build()
	var painted := 0
	for it: Dictionary in fig._items:
		if String(it["part"]).begins_with("painted:lib/") or it.has("mesh"):
			painted += 1
	check(painted >= 10, "a leather hero is painted (%d parts and body meshes)" % painted)
	fig.free()


func test_battle_dice_follow_the_global_seed() -> void:
	seed(4242)
	var a := BattleEngine.new([], 0).rng.seed
	seed(4242)
	var b := BattleEngine.new([], 0).rng.seed
	check_eq(a, b, "same global seed, same battle dice")
	seed(4343)
	check(BattleEngine.new([], 0).rng.seed != a, "another seed, other dice")
