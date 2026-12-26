extends TestCase
## 0.70: Eisenfurt's quests (Chapter 2, part 1): the six main quests from the Watch Captain's letter to König Zark's
## friend request, five side quests, and the story-engine pieces they use: flag-gated quests, choices and steps
## (Jörg's way past a fight), items given and taken back, quest fights with more than one foe, and Zark knowing
## the friends who wear his ring.

var db := GameDB.get_db()
const MAIN := ["q_ef_letter", "q_ef_apprentice", "q_ef_cellars", "q_ef_faces", "q_ef_glockner", "q_ef_zark"]
const SIDE := ["sq_ef_petition", "sq_ef_painting", "sq_ef_bakery", "sq_ef_falk", "sq_ef_delete"]


func _hero(flags: Array = []) -> CharacterData:
	var c := CharacterData.create("Siebzig", "warrior")
	c.level = 10
	c.quests_done.append("q_venn")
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
			for gi in goals.size():
				for si in (goals[gi].get("spots", []) as Array).size():
					c.search(qid, gi, si)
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


func test_eisenfurt_is_chapter_two() -> void:
	var ch: Array = db.story["chapters"]
	check(ch.size() >= 2 and String(ch[1]["id"]) == "ch2", "Chapter 2 is in the story")
	for id: String in MAIN + SIDE:
		check(not db.get_quest(id).is_empty(), "%s exists" % id)
	var c := CharacterData.create("Neu", "warrior")
	check(c.quest_status("q_ef_letter") == "locked", "Eisenfurt waits for the end of Chapter 1")
	check(_hero().quest_status("q_ef_letter") == "available", "and opens after The Irrlicht")


func test_the_main_story_plays_through() -> void:
	var c := _hero()
	for id: String in MAIN:
		check(c.quest_status(id) == "available", "%s opens in turn" % id)
		_play(c, id, "Decline")
	check(c.has_flag("eisenfurt_done") and c.has_flag("zark_declined"), "Eisenfurt done; Zark declined")
	check(not c.has_item_anywhere("freundesring"), "no ring when you decline")


func test_the_forest_road_opens_after_zark() -> void:
	var ex: Dictionary = {}
	for e: Dictionary in db.maps["ef_guild"]["exits"]:
		if e["to"] == "ew_toll":
			ex = e
	check((ex.get("requires", []) as Array).has("q_ef_zark"), "the forest road needs the Zark scene")


func test_joergs_way_skips_the_thieves() -> void:
	var with_j := _hero(["jory_captured"])
	for id: String in ["q_ef_letter", "q_ef_apprentice"]:
		_play(with_j, id)
	var t1 := _play(with_j, "q_ef_cellars")
	var without := _hero(["jory_bounty"])
	for id: String in ["q_ef_letter", "q_ef_apprentice"]:
		_play(without, id)
	var t2 := _play(without, "q_ef_cellars")
	check(t1.count("battle") == 1 and t2.count("battle") == 2, "Jörg's door: one fight instead of two (%d / %d)" % [t1.count("battle"), t2.count("battle")])


func test_a_quest_fight_brings_its_adds() -> void:
	var c := _hero(["jory_bounty"])
	for id: String in ["q_ef_letter", "q_ef_apprentice"]:
		_play(c, id)
	c.advance_quest("q_ef_cellars")
	check(c.current_step("q_ef_cellars").get("type", "") == "battle", "at the thieves")
	var adds := c.quest_adds("q_ef_cellars", "bridge_thief")
	check(adds.size() == 1 and adds[0][0] == "bridge_thief", "a second thief joins")
	check(c.quest_adds("q_ef_cellars", "grey_wolf").is_empty(), "only for that step's foe")


func test_queue_or_night() -> void:
	var a := _hero()
	for id: String in MAIN.slice(0, 3):
		_play(a, id)
	var ta := _play(a, "q_ef_faces", "Queue")
	var b := _hero()
	for id: String in MAIN.slice(0, 3):
		_play(b, id)
	var tb := _play(b, "q_ef_faces", "night")
	check(ta.count("battle") == 0 and tb.count("battle") == 1, "the queue is peaceful; the back door is guarded")


func _to_zark(c: CharacterData) -> void:
	for id: String in MAIN.slice(0, 5):
		_play(c, id)


func test_accepting_gives_the_ring_and_he_knows_you() -> void:
	var c := _hero()
	_to_zark(c)
	_play(c, "q_ef_zark", "Accept")
	check(c.has_flag("zark_friend") and not c.has_flag("zark_declined"), "friends")
	check(c.has_item_anywhere("freundesring"), "you have the Freundesring")
	var ring := db.get_item("freundesring")
	check(ring.get("quest", false), "the ring is a quest item")
	check(Loot.sell(c, "freundesring") == 0 and c.has_item_anywhere("freundesring"), "it can't be sold")
	c.equip("freundesring")
	var p := c.to_fighter()
	var z := Fighter.from_enemy(db.get_enemy("koenig_zark"), 1, "e1", 15)
	var eng := BattleEngine.new([p, z], 70)
	eng.start()
	check(z.listens, "Zark listens from turn 1 to a friend")
	var d := _hero(["zark_declined"])
	var z2 := Fighter.from_enemy(db.get_enemy("koenig_zark"), 1, "e1", 15)
	BattleEngine.new([d.to_fighter(), z2], 70).start()
	check(not z2.listens, "not to someone who declined")


func test_konto_loeschen_takes_the_ring_back() -> void:
	var d := _hero()
	_to_zark(d)
	_play(d, "q_ef_zark", "Decline")
	check(d.quest_status("sq_ef_delete") == "locked", "nothing to delete if you declined")
	var c := _hero()
	_to_zark(c)
	_play(c, "q_ef_zark", "Accept")
	c.equip("freundesring")
	check(c.equipped["trinket"] == "freundesring", "worn")
	check(c.quest_status("sq_ef_delete") == "offered", "the Registrar offers to delete your page")
	_play(c, "sq_ef_delete")
	check(not c.has_item_anywhere("freundesring") and c.equipped["trinket"] == "", "the ring is gone, even off your finger")
	check(not c.has_flag("zark_friend") and not c.has_flag("zark_declined"), "no longer friends, but you never declined")


func test_falk_talks_or_fights() -> void:
	var d := _hero()
	_to_zark(d)
	_play(d, "q_ef_zark", "Decline")
	var opts: Array = d.visible_options(db.get_quest("sq_ef_falk")["steps"][1])
	check(opts.size() == 2, "having declined, you can talk Falk round")
	check(_play(d, "sq_ef_falk", "Tell him").count("battle") == 0, "talking: no fight")
	var c := _hero()
	_to_zark(c)
	_play(c, "q_ef_zark", "Accept")
	opts = c.visible_options(db.get_quest("sq_ef_falk")["steps"][1])
	check(opts.size() == 1, "wearing his ring, you can only fight for it")
	check(_play(c, "sq_ef_falk").count("battle") == 1, "a grudge match")
	check(c.has_flag("falk_saved"), "Falk sends the ring back either way")


func test_side_quests_and_rewards() -> void:
	var c := _hero()
	_play(c, "q_ef_letter")
	for id: String in ["sq_ef_petition", "sq_ef_painting", "sq_ef_bakery"]:
		check(c.quest_status(id) == "offered", "%s is offered after the letter" % id)
		_play(c, id)
	for it: String in ["watch_badge", "massagestiefel", "heron_cloak", "warm_pretzel"]:
		check(c.has_item_anywhere(it), "reward %s" % it)


func test_people_and_foes_are_there() -> void:
	for sid: String in ["odila", "ambrosius", "ignaz", "wendelin", "bertl", "kunigunde", "veit", "glockner", "zark", "falk"]:
		check(not db.get_speaker(sid).is_empty(), "speaker %s" % sid)
	var c := _hero()
	check(not c.find_npc("odila").is_empty(), "Odila stands on the Bridge Market")
	_to_zark(c)
	check(String(c.find_npc("zark").get("map", "")) == "ef_dom", "Zark waits in Cathedral Square")
	check(String(c.find_npc("bertl").get("map", "")) == "ef_guild", "Bertl is home on the Row")
	check(not db.get_enemy("falk_grudge").is_empty() and not Bestiary.entry("falk_grudge").is_empty(), "Falk's duel has a page")
