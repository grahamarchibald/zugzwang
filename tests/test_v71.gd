extends TestCase
## 0.71: the deep Eichwald's quests (Chapter 2, part 2): König Zark's toll gate (pay, sail with Venn, show his ring
## or fight the Face Guard Captain), the Köhler and their kiln golem, the Feuermann of Brandholz (fight him, or give
## him back his hearth), and the Moss-Wives' ward against the mountain's ash. Side quests: Rod's toll, the ash-hound
## pack, and Venn's river charts. Engine: ash-born foes and the "ash_ward" mod, choices you pay for ("if_credits").

var db := GameDB.get_db()
const MAIN := ["q_ew_toll", "q_ew_kiln", "q_ew_burned", "q_ew_moss"]
const SIDE := ["sq_ew_rod", "sq_ew_hounds", "sq_ew_charts"]
const EISENFURT := ["q_ef_letter", "q_ef_apprentice", "q_ef_cellars", "q_ef_faces", "q_ef_glockner", "q_ef_zark"]


func _hero(flags: Array = [], done: Array = []) -> CharacterData:
	var c := CharacterData.create("Einundsiebzig", "warrior")
	c.level = 12
	c.quests_done.append("q_venn")
	c.quests_done.append_array(EISENFURT)
	c.quests_done.append_array(done)
	for f: String in flags:
		c.flags[f] = true
	return c


## Plays a quest's current step (choices: the option whose text contains `pick`, else the first). Returns the type.
func _step(c: CharacterData, qid: String, pick: String = "") -> String:
	var st := c.current_step(qid)
	var t := String(st.get("type", ""))
	match t:
		"dialogue", "battle":
			c.advance_quest(qid)
		"choice":
			var opts: Array = c.visible_options(st)
			var i := 0
			for k in opts.size():
				if pick != "" and String(opts[k]["text"]).contains(pick):
					i = k
			c.choose_option(qid, i)
		"goals":
			var goals: Array = st.get("goals", [])
			var rng := RandomNumberGenerator.new()
			for gi in goals.size():
				var g: Dictionary = goals[gi]
				for si in (g.get("spots", []) as Array).size():
					c.search(qid, gi, si)
				if String(g.get("kind", "")) == "kill":
					for n in int(g.get("count", 1)):
						c.credit_kill(String(g["enemy"]), String((g.get("maps", [""]) as Array)[0]), rng)
		"reward":
			c.claim_reward(qid)
	return t


func _play(c: CharacterData, qid: String, pick: String = "") -> Array:
	var types: Array = []
	if c.quest_status(qid) == "offered":
		c.accept_quest(qid)
	var guard := 0
	while c.quest_status(qid) != "done" and guard < 30:
		guard += 1
		types.append(_step(c, qid, pick))
	check(c.quest_status(qid) == "done", "%s can be played to the end" % qid)
	return types


func _option_texts(c: CharacterData, qid: String) -> Array:
	return c.visible_options(c.current_step(qid)).map(func(o: Dictionary) -> String: return String(o["text"]))


func test_the_eichwald_is_chapter_two_part_two() -> void:
	var zones: Array = db.story["chapters"][1]["zones"]
	check(zones.any(func(z: Dictionary) -> bool: return String(z["id"]) == "deep_eichwald"), "the deep Eichwald is a zone of Chapter 2")
	for id: String in MAIN + SIDE:
		check(not db.get_quest(id).is_empty(), "%s is in the story" % id)
		var q := db.get_quest(id)
		var lv := int(q["level"])
		check(lv >= 11 and lv <= 13, "%s is for levels 11 to 13" % id)
		check(not _hero(["venn_freed"]).find_npc(String(q["giver"])).is_empty(), "%s's giver stands somewhere" % id)
	check(db.get_quest("q_ew_toll")["requires"].has("q_ef_zark"), "the forest road's quests start after Zark's friend request")


func test_the_toll_gate_has_four_ways_past() -> void:
	var c := _hero()
	c.credits = 10
	_step(c, "q_ew_toll")   # Kasimir's welcome
	var opts := _option_texts(c, "q_ew_toll")
	check(opts.size() == 1 and String(opts[0]).contains("barrier"), "a poor hero with no friends can only lift the barrier: %s" % str(opts))
	var rich := _hero(["venn_freed", "zark_friend"])
	rich.credits = 200
	_step(rich, "q_ew_toll")
	check(_option_texts(rich, "q_ew_toll").size() == 4, "with Taler, Venn's boat and the King's ring there are four ways")
	_step(rich, "q_ew_toll", "Pay")
	check(rich.credits == 160 and rich.has_flag("toll_paid"), "the seven Taler come to forty")
	check(rich.active_spots("ew_toll").is_empty(), "paying skips the Captain")
	_play(rich, "q_ew_toll")
	# Fighting: the Captain comes out of the booth, and the Face Guard at the barrier steps away for it.
	_step(c, "q_ew_toll", "barrier")
	check(_step(c, "q_ew_toll") == "dialogue", "the Captain marches out")
	var spots := c.active_spots("ew_toll")
	check(spots.size() == 1 and String(spots[0]["enemy"]) == "faceguard_captain", "the Face Guard Captain waits at the gate")
	var guard: Dictionary = (db.maps["ew_toll"]["npcs"] as Array).filter(func(n: Dictionary) -> bool: return String(n.get("name", "")) == "Face Guard")[0]
	check(not c.npc_present(guard), "the barrier's Face Guard isn't also standing there")
	_play(c, "q_ew_toll")
	check(c.npc_present(guard), "he's back at the barrier afterwards")


func test_the_road_opens_in_order() -> void:
	var toll: Dictionary = (db.maps["ew_toll"]["exits"] as Array).filter(func(e: Dictionary) -> bool: return String(e["to"]) == "ew_kiln")[0]
	check(Array(toll.get("requires", [])) == ["q_ew_toll"] and String(toll.get("locked", "")) != "", "the barrier stays down until the toll quest is done")
	var door: Dictionary = (db.maps["ew_grotto"]["exits"] as Array).filter(func(e: Dictionary) -> bool: return String(e["to"]) == "ab_road")[0]
	check(Array(door.get("requires", [])) == ["q_ew_moss"] and String(door.get("locked", "")) != "", "the old path up the Aschenberg opens with the Moss-Wives' ward")


func test_the_feuermann_can_be_laid_to_rest() -> void:
	var c := _hero([], ["q_ew_toll"])
	_play(c, "q_ew_kiln")
	check(c.has_flag("smith_ash"), "the Köhler give you the smithy's hearth ash")
	check(c.has_item_anywhere("koehlerkohle"), "and a lump of their best coal")
	var fight := _hero(["smith_ash"], ["q_ew_toll", "q_ew_kiln"])
	_step(c, "q_ew_burned")
	check(_option_texts(c, "q_ew_burned").size() == 2, "with the ash you can fight him or give it back")
	_step(c, "q_ew_burned", "hearth")
	check(c.active_spots("ew_burned").is_empty(), "laid to rest, there is no fight")
	_play(c, "q_ew_burned")
	check(c.has_item_anywhere("eberhards_tongs"), "the smith leaves you his tongs")
	_step(fight, "q_ew_burned")
	_step(fight, "q_ew_burned", "weapon")
	var spots := fight.active_spots("ew_burned")
	check(spots.size() == 1 and String(spots[0]["enemy"]) == "feuermann", "or you fight the Feuermann at midnight")
	check(db.get_enemy("feuermann").get("boss", false), "he is a boss")


func test_the_moss_wives_ward_you() -> void:
	var c := _hero([], ["q_ew_toll", "q_ew_kiln", "q_ew_burned"])
	var types := _play(c, "q_ew_moss")
	check(types.has("goals") and types.has("battle"), "three things to find, then the hounds follow you in")
	check(c.has_item_anywhere("moss_ward") and c.has_flag("eichwald_done"), "you leave with the Moss-Ward, and the Eichwald is done")
	check(bool(db.get_item("moss_ward").get("quest", false)), "the Moss-Ward can't be sold")


func test_the_moss_ward_softens_ash_born_blows() -> void:
	var c := _hero()
	c.level = 13
	c.add_item("moss_ward")
	check(bool(c.equip("moss_ward")) or c.equipped.values().has("moss_ward"), "a level-13 hero can wear the Moss-Ward")
	var p := c.to_fighter()
	check(is_equal_approx(p.mod("ash_ward"), 0.2), "the Moss-Ward is a 20% ash ward")
	var hound := Fighter.from_enemy(db.get_enemy("ash_hound"), 1, "e1", 12)
	var thief := Fighter.from_enemy(db.get_enemy("bridge_thief"), 1, "e2", 12)
	check(hound.ashen and not thief.ashen, "ash-hounds are ash-born; bridge thieves are not")
	var eng := BattleEngine.new([p, hound, thief], 7)
	var hp := p.hp
	eng._apply_damage(hound, p, 100, "physical", {})
	var from_hound := hp - p.hp
	hp = p.hp
	eng._apply_damage(thief, p, 100, "physical", {})
	var from_thief := hp - p.hp
	check(from_hound == 80 and from_thief == 100, "an ash-hound's 100 becomes 80; a thief's stays 100 (%d, %d)" % [from_hound, from_thief])
	for id: String in ["ash_hound", "coal_golem", "bell_gargoyle", "feuermann", "arch_cantor", "koenig_zark"]:
		check(bool(db.get_enemy(id).get("ashen", false)), "%s is ash-born" % id)


func test_rod_charges_his_own_toll() -> void:
	var c := _hero()
	var rod: Dictionary = (db.maps["ew_toll"]["npcs"] as Array).filter(func(n: Dictionary) -> bool: return String(n.get("speaker", "")) == "rodtroll")[0]
	check(c.npc_present(rod), "Rod is at the toll gate in Chapter 2")
	var joke := _hero()
	_play(joke, "sq_ew_rod", "stripes")
	check(joke.has_flag("rod_joke") and joke.has_item_anywhere("rods_toll_token"), "a joke pays Rod's toll")
	var goat := _hero()
	var types := _play(goat, "sq_ew_rod", "goat")
	check(types.has("goals") and goat.has_flag("rod_goat"), "a goat means fetching Ulf's goat first")
	check(not _play(_hero(), "sq_ew_rod", "revolving").has("goals"), "a joke needs no goat")


func test_the_hound_pack_and_venns_charts() -> void:
	var c := _hero([], ["q_ew_toll"])
	var types := _play(c, "sq_ew_hounds")
	check(types.has("goals") and types.has("battle") and c.has_item_anywhere("aschehund_mantle"), "four hounds, then the pack leader, for a smoked hide")
	var jailed := _hero(["venn_jailed"], ["q_ew_toll"])
	check(jailed.quest_status("sq_ew_charts") == "locked", "no charts quest if Venn was jailed")
	var venn: Dictionary = (db.maps["ef_quay"]["npcs"] as Array).filter(func(n: Dictionary) -> bool: return String(n.get("speaker", "")) == "venn")[0]
	check(not jailed.npc_present(venn), "and she isn't on Eisenfurt Quay")
	var freed := _hero(["venn_freed"], ["q_ew_toll"])
	check(freed.npc_present(venn), "if she sailed, Captain Venn waits on Eisenfurt Quay")
	_play(freed, "sq_ew_charts")
	check(freed.has_flag("venn_charts") and freed.has_item_anywhere("venns_spyglass"), "her charts back, for the cliff road later")


func test_a_choice_you_cant_afford_is_hidden() -> void:
	var c := CharacterData.new()
	c.credits = 39
	check(not c.flags_allow({"if_credits": 40}), "39 credits can't pay 40")
	c.credits = 40
	check(c.flags_allow({"if_credits": 40}), "40 can")
