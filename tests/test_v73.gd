extends TestCase
## 0.73: the end of Chapter 2. Prior Benedikt's chess lesson (the board in the story panel, ChessRules, the quiet move
## everyone learns), the Aschenberg's quests, the delve in the Bell Pit, and König Zark's last stand: he can't be beaten
## by force, only by making him move.

var db := GameDB.get_db()
const MAIN := ["q_ab_prior", "q_ab_road", "q_ab_gate", "q_ab_hall", "q_ab_pit", "q_ab_zark", "q_ab_home"]
const SIDE := ["sq_ab_song", "sq_ab_face"]
const GAME := "3k4/3P4/4K3/8/8/8/8/8 b"


func _before(qid: String) -> Array:
	var out: Array = []
	for q: Dictionary in db.quests:
		if q["id"] == qid:
			break
		if not q.get("side", false):
			out.append(q["id"])
	return out


func _hero(qid: String, flags: Array = []) -> CharacterData:
	var c := CharacterData.create("Dreiundsiebzig", "warrior")
	c.level = 14
	c.quests_done.append_array(_before(qid))
	for f: String in flags:
		c.flags[f] = true
	return c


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
			rng.seed = 73
			for gi in goals.size():
				var g: Dictionary = goals[gi]
				for si in (g.get("spots", []) as Array).size():
					c.search(qid, gi, si)
				for n in int(g.get("count", 0)) * 6:
					if String(g["kind"]) == "kill":
						c.credit_kill(String(g["enemy"]), String((g.get("maps", [""]) as Array)[0]), rng)
					elif String(g["kind"]) == "collect":
						c.credit_kill(String((g["from"] as Array)[0]), String((g.get("maps", [""]) as Array)[0]), rng)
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


# ------------------------------------------------------------------------------------------------- chess

func test_the_priors_position_is_zugzwang() -> void:
	var pos := ChessRules.parse(GAME)
	check_eq(ChessRules.moves(pos), ["d8c7"], "Black has one move")
	check(not ChessRules.in_check(pos, "b"), "and is not in check: nobody is beating him")
	var after := ChessRules.play(ChessRules.play(pos, "d8c7"), "e6e7")
	check(not ChessRules.moves(after).has("c7d8"), "after Ke7 the pawn can't be stopped")
	for m: String in ChessRules.moves(after):
		check(ChessRules.moves(ChessRules.play(after, m)).has("d7d8Q"), "whatever he plays (%s), the pawn queens" % m)
	# Had it been White's move, it would have been a draw at best: Kd6 is stalemate, anything else loses the pawn.
	var white := ChessRules.parse(GAME.replace(" b", " w"))
	for m: String in ChessRules.moves(white):
		var then := ChessRules.play(white, m)
		var replies := ChessRules.moves(then)
		var stale: bool = replies.is_empty() and not ChessRules.in_check(then, "b")
		check(stale or replies.has("d8d7"), "with White to move, %s is only a draw" % m)


func test_chess_rules() -> void:
	var start := ChessRules.parse(ChessRules.START)
	check_eq(ChessRules.moves(start).size(), 20, "twenty first moves")
	var n := 0
	for m: String in ChessRules.moves(start):
		n += ChessRules.moves(ChessRules.play(start, m)).size()
	check_eq(n, 400, "four hundred positions after one move each")
	var pin := ChessRules.parse("4r2k/8/8/8/8/8/4B3/4K3 w")
	check(ChessRules.moves(pin, "e2").is_empty(), "a pinned bishop stays put")
	var mate := ChessRules.parse("R5k1/5ppp/8/8/8/8/8/6K1 b")
	check(ChessRules.in_check(mate, "b") and ChessRules.moves(mate).is_empty(), "a back-rank mate is mate")
	var men: Dictionary = ChessRules.play(ChessRules.parse("8/3PK3/2k5/8/8/8/8/8 w"), "d7d8N")
	check_eq(String(men["men"]["d8"]), "N", "a pawn may become a knight")
	check(ChessRules.in_check(men, "b"), "and that is check, as the Prior says")


## Every board and move in the story is a real position and a legal move.
func test_the_storys_chess_is_legal() -> void:
	var asks := 0
	for qid: String in ["q_ab_prior", "q_ab_home"]:
		for ending in 4:
			var pos := {}
			for st: Dictionary in db.get_quest(qid)["steps"]:
				var lines: Array = [st] + (st.get("lines", []) as Array)
				if st.has("options"):
					lines.append_array(st["options"][mini(ending, (st["options"] as Array).size() - 1)]["lines"])
				for l: Dictionary in lines:
					if l.has("board"):
						pos = ChessRules.parse(l["board"]) if String(l["board"]) != "" else {}
					for m: String in String(l.get("move", "")).split(" ", false):
						check(ChessRules.moves(pos).has(m), "%s: %s is legal" % [qid, m])
						pos = ChessRules.play(pos, m)
					if l.has("ask"):
						asks += 1
						var legal := ChessRules.moves(pos)
						var ask: Dictionary = l["ask"]
						check(legal.has(ask["show"]), "%s: Show me plays a legal move" % qid)
						for m: String in ask.get("moves", []):
							check(legal.has(m), "%s: %s is legal" % [qid, m])
						for m: String in ask.get("replies", {}):
							check(m == "*" or legal.has(m), "%s: the reply to %s can come up" % [qid, m])
						pos = ChessRules.play(pos, ask["show"])
	check_eq(asks, 8, "both boards ask the player to move")


# ------------------------------------------------------------------------------------------------- the story

func test_the_aschenberg_is_whole() -> void:
	var ids: Array = db.story["chapters"][1]["zones"].map(func(z: Dictionary) -> String: return String(z["id"]))
	check(ids.has("aschenberg"), "the Aschenberg is a zone of Chapter 2")
	for id: String in MAIN + SIDE:
		var q := db.get_quest(id)
		check(not q.is_empty(), "%s is in the story" % id)
		var c := _hero(id, ["falk_saved"])
		if SIDE.has(id):
			c.quests_done.append_array(MAIN.slice(0, 3))
		check(not c.find_npc(String(q["giver"])).is_empty(), "%s's giver %s stands somewhere" % [id, q["giver"]])
		_play(c, id)


func test_the_road_opens_step_by_step() -> void:
	for g: Array in [["ab_road", "ab_gate", "q_ab_road"], ["ab_gate", "ab_hall", "q_ab_gate"], ["ab_hall", "ab_pit", "q_ab_hall"],
			["ab_pit", "ab_crater", "q_ab_pit"]]:
		var e: Dictionary = (db.maps[g[0]]["exits"] as Array).filter(func(x: Dictionary) -> bool: return String(x["to"]) == g[1])[0]
		check(Array(e.get("requires", [])) == [g[2]] and String(e.get("locked", "")) != "", "%s to %s waits for %s" % g)
		check(not (db.maps[g[1]]["exits"] as Array).any(func(x: Dictionary) -> bool: return String(x["to"]) == g[0] and x.has("requires")),
			"and there is always a way back from %s" % g[1])


func test_everyone_learns_the_quiet_move() -> void:
	for cls: String in ["warrior", "mage", "paladin"]:
		var c := CharacterData.create("Still", cls)
		c.level = 13
		c.quests_done.append_array(_before("q_ab_prior"))
		check_eq(c.to_fighter().mod("riposte_bonus"), 0.0, "not yet")
		_play(c, "q_ab_prior")
		check(c.has_flag("quiet_move") and c.has_item_anywhere("prior_pawn"), "%s has the pawn and the quiet move" % cls)
		check(c.last_learned.contains("stille Zug"), "and the reward says so")
		check(c.to_fighter().mod("riposte_bonus") > 0.19, "Defend now readies a stronger Riposte")


func test_the_quiet_move_strengthens_riposte() -> void:
	var hits: Array = []
	for learned: bool in [false, true]:
		var c := CharacterData.create("Still", "warrior")
		c.level = 13
		if learned:
			c.flags["quiet_move"] = true
		var p := c.to_fighter()
		var e := Fighter.from_enemy(db.get_enemy("coal_golem"), 1, "e1", 13)
		var eng := BattleEngine.new([p, e], 73)
		eng.start()
		var total := 0
		for i in 60:
			e.hp = e.max_hp
			p.hp = p.max_hp
			p.resource = 100
			p.cooldowns = {}
			e.statuses = []
			p.statuses = []
			eng.awaiting = p
			eng.act("defend")
			e.hp = e.max_hp
			eng.awaiting = p
			eng.act("strike", e.id)
			total += e.max_hp - e.hp
		hits.append(total)
	var ratio := float(hits[1]) / maxf(1.0, float(hits[0]))
	check(ratio > 1.08 and ratio < 1.22, "Riposte +60%% instead of +40%%: a seventh harder (x%.2f)" % ratio)


func test_four_ways_into_the_castle() -> void:
	var plain := _hero("q_ab_gate")
	_step(plain, "q_ab_gate")
	check_eq(plain.visible_options(plain.current_step("q_ab_gate")).size(), 2, "always the old path and the front gate")
	var all := _hero("q_ab_gate", ["venn_charts", "jory_captured", "falk_saved"])
	_step(all, "q_ab_gate")
	check_eq(all.visible_options(all.current_step("q_ab_gate")).size(), 4, "with your friends, four ways")
	_step(all, "q_ab_gate", "Knock")
	check(all.has_flag("falk_castled"), "Falk comes to the front gate")
	check_eq(String(all.current_step("q_ab_gate").get("enemy", "")), "faceguard_captain", "and you meet the Captain")
	check(not all.current_step("q_ab_gate").has("adds"), "alone, thanks to Falk")
	_step(plain, "q_ab_gate", "Knock")
	check(plain.current_step("q_ab_gate").has("adds"), "without Falk a guard stands beside him")
	var sail := _hero("q_ab_gate", ["venn_charts"])
	check(not _play(sail, "q_ab_gate", "red sail").has("battle"), "Venn's stair needs no fight")


func test_the_way_things_are_afterwards() -> void:
	var c := _hero("q_ab_zark")
	check_eq(c.scene_of("ab_crater"), "ab_crater", "night on the crater rim")
	_play(c, "q_ab_zark")
	check_eq(c.scene_of("ab_crater"), "ab_crater_after", "and morning after")
	check(ResourceLoader.exists("res://assets/art/painted_scenes/ab_crater_after.jpg"), "which is painted")
	check(c.has_flag("zark_beaten") and not c.has_flag("chapter2_complete"), "Zark is beaten; the chapter ends at the Abbey")
	var changed := 0
	for mid: String in db.maps:
		for n: Dictionary in db.maps[mid].get("npcs", []):
			if n.has("after") and c.chatter_of(n) != n.get("chatter", []):
				changed += 1
				check(not c.chatter_of(n).is_empty(), "%s has something to say" % n.get("speaker", n.get("name", "")))
	check(changed >= 12, "people talk about it (%d of them)" % changed)
	check(c.find_npc("zark").is_empty(), "Zark is gone")
	check(not c.find_npc("bertl").is_empty(), "Bertl is back at the foundry")
	_play(c, "q_ab_home", "knight")
	check(c.has_flag("chapter2_complete") and c.has_flag("pawn_knight"), "and the old game ends as you chose")


func test_bertl_is_only_in_one_place() -> void:
	var done: Array = []
	for q: Dictionary in db.quests:
		var c := CharacterData.create("Eimer", "warrior")
		c.quests_done.append_array(done)
		var n := 0
		for mid: String in db.maps:
			for p: Dictionary in db.maps[mid].get("npcs", []):
				if String(p.get("speaker", "")) == "bertl" and c.npc_present(p):
					n += 1
		check(n <= 1, "before %s Bertl stands in %d places" % [q["id"], n])
		done.append(q["id"])


func test_the_bell_pit_delve() -> void:
	var d: Dictionary = db.dungeons["glockengrube"]
	check_eq((d["rooms"] as Array).size(), 4, "four rooms")
	for r: Dictionary in d["rooms"]:
		for e: Array in r["enemies"]:
			check(not db.get_enemy(String(e[0])).is_empty(), "%s exists" % e[0])
	var c := _hero("q_ab_pit")
	var gerold: Dictionary = (db.maps["ab_pit"]["npcs"] as Array).filter(func(n: Dictionary) -> bool: return n.has("dungeon"))[0]
	check(not c.npc_present(gerold), "the winch-hand comes back once the winch is yours")
	_play(c, "q_ab_pit")
	check(c.npc_present(gerold), "and opens the pit")


func test_bounties_wait_for_the_road() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var c := CharacterData.create("Jagd", "warrior")
	c.level = 12
	var later := ["b_faceguards", "b_hounds", "b_gargoyles", "b_golems"]
	for i in 40:
		c.bounty = {}
		Bounties.refresh(c, rng)
		for id: String in later:
			check(not Bounties.posted(c).has(id), "%s isn't posted before you've been there" % id)
	c.quests_done.append_array(_before("q_ab_zark"))
	var seen := {}
	for i in 80:
		c.bounty = {}
		Bounties.refresh(c, rng)
		for id in Bounties.posted(c):
			seen[id] = true
	check(later.all(func(id: String) -> bool: return seen.has(id)), "afterwards they are: %s" % str(seen.keys()))


# ------------------------------------------------------------------------------------------------- the finale

func _finale() -> Array:
	var c := CharacterData.create("Finale", "warrior")
	c.level = 15
	c.flags["quiet_move"] = true
	c.inventory["health_potion"] = 3
	var p := c.to_fighter()
	var z := Fighter.from_enemy(db.get_enemy("koenig_zark"), 1, "e1", 15)
	var eng := BattleEngine.new([p, z], 73)
	eng.start()
	return [eng, p, z]


## Lets everyone else act until the hero is to move or the fight is over.
func _to_hero(eng: BattleEngine, p: Fighter) -> Array:
	var out: Array = []
	var guard := 0
	while not eng.over and eng.awaiting != p and guard < 50:
		guard += 1
		out.append_array(eng.advance() if eng.awaiting == null else eng.ai_act())
	return out


func _types(events: Array) -> Array:
	return events.map(func(ev: Dictionary) -> String: return String(ev.get("type", "")))


func test_force_does_not_finish_the_king() -> void:
	var r := _finale()
	var eng: BattleEngine = r[0]
	var p: Fighter = r[1]
	var z: Fighter = r[2]
	z.statuses.append({"id": "burning", "turns": 5, "stacks": 1, "magnitude": 40, "source": p.id})
	eng._events = []
	eng._apply_damage(p, z, 999999, "physical", {})
	check(z.is_alive() and z.cornered and not eng.over, "however hard you hit, he keeps the last tenth")
	check(_types(eng._events).has("corner"), "and takes the rope")
	var said: Array = eng._events.filter(func(ev: Dictionary) -> bool: return ev["type"] == "corner")
	check(String(said[0]["text"]).contains("Finale") and not String(said[0]["text"]).contains("{"), "he calls you by name")
	check(z.statuses.is_empty(), "no wound can finish it for you either")
	check(not eng.fighters.any(func(f: Fighter) -> bool: return f.summoned_by == z.id and f.is_alive()), "the singers run")
	var left := z.hp
	eng._apply_damage(p, z, 500, "holy", {})
	check_eq(z.hp, left, "nothing touches him now")


func test_every_attack_is_heard_and_never_kills() -> void:
	var r := _finale()
	var eng: BattleEngine = r[0]
	var p: Fighter = r[1]
	var z: Fighter = r[2]
	eng._apply_damage(p, z, 999999, "physical", {})
	p.hp = 40
	var hints: Array = []
	for i in 30:
		_to_hero(eng, p)
		var res := p.resource
		eng.act("strike", z.id)
		check(p.is_alive() and not eng.over, "turned back, never killed (try %d)" % i)
		check(p.resource >= res, "and it costs nothing but the turn")
		for ev: Dictionary in _to_hero(eng, p):
			if String(ev.get("hint", "")) != "" and not hints.has(ev["hint"]):
				hints.append(ev["hint"])
	check_eq(p.hp, 1, "down to a last breath")
	check_eq(hints.size(), 3, "three hints")
	check(String(hints[2]).contains("Defend"), "and the last one says it plainly")


func test_a_quiet_move_wins() -> void:
	for quiet: String in ["defend", "use_potion"]:
		var r := _finale()
		var eng: BattleEngine = r[0]
		var p: Fighter = r[1]
		var z: Fighter = r[2]
		eng._apply_damage(p, z, 999999, "physical", {})
		p.hp = p.max_hp / 2
		_to_hero(eng, p)
		if not eng.can_use(p, quiet)["ok"]:
			check(quiet != "defend", "Defend is always there")
			continue
		eng.act(quiet)
		check(not eng.over, "%s: nothing happens yet" % quiet)
		var evs := _to_hero(eng, p)
		check(_types(evs).has("zugzwang"), "%s: it's his move, and he has no good one" % quiet)
		check(eng.over and eng.winner_team == p.team, "%s: he pulls the rope, and you have won" % quiet)
		check(evs.any(func(ev: Dictionary) -> bool: return String(ev.get("text", "")).contains("Metaversum")), "he leaves through his mirror")


func test_the_autopilot_knows_the_lesson() -> void:
	var r := _finale()
	var eng: BattleEngine = r[0]
	eng._apply_damage(r[1], r[2], 999999, "physical", {})
	_to_hero(eng, r[1])
	check_eq(AutoPilot.choose(eng, r[1]), "defend", "it plays the quiet move")


func test_the_story_leads_up_to_it() -> void:
	var text := JSON.stringify(db.get_quest("q_ab_prior"))
	for w: String in ["Zugzwang", "Zug, the move. Zwang, the must", "quiet move", "What does he hear if you don't make one?"]:
		check(text.contains(w), "the Prior says: %s" % w)
	check(db.get_quest("q_ab_road")["requires"].has("q_ab_prior"), "and says it before anyone climbs the mountain")


## 0.73.1: players read Strength, Constitution, Intellect and Agility; the old ids never show.
func test_stat_names() -> void:
	check_eq(CharacterData.stat_name("salt"), "Constitution", "a stat id has its shown name")
	check_eq(UiKit.stat_nice("tide"), "Agility", "on item cards too")
	check_eq(UiKit.stat_nice("max_hp"), "Max HP", "other keys as before")
	var old := RegEx.create_from_string("[+−-]\\d+ (Iron|Salt|Flame|Tide)\\b|\\((Iron|Salt|Flame|Tide)\\)|\\b(with|your|more) (Iron|Salt|Flame|Tide)\\b")
	for f: String in ["specs", "talents", "items", "skills", "sets", "story", "tips"]:
		var hit := old.search(FileAccess.get_file_as_string("res://data/%s.json" % f))
		check(hit == null, "%s.json still says %s" % [f, hit.get_string() if hit != null else ""])


## An item rolled before 0.73.1 keeps its bonus and takes the new suffix.
func test_old_suffix() -> void:
	var item := Loot.merged({"base": "iron_shield", "bonus": {"tide": 2}, "suffix": "of the Tide"})
	check_eq(String(item["name"]), "Banded Iron Shield of the Knight", "the old suffix reads as the new one")
	check(float((item["stats"] as Dictionary)["tide"]) >= 2.0, "its bonus stays")
