extends TestCase
## 0.68: Chapter 2's bosses and the engine pieces they need: escorts that start the fight beside their leader, a hymn
## that heals the leader, a boss that hears your last move and turns it back on you ("Alle hören mit!"), a friend
## request you can decline ahead of time, a mirror shield, an ember aura, phase heals and a boss's own defeat line.

var db := GameDB.get_db()
const BOSSES := ["hartmut_glockner", "faceguard_captain", "feuermann", "arch_cantor", "koenig_zark"]


func _fight(enemy_id: String, lvl: int, cls: String = "warrior", flags: Dictionary = {}) -> Array:
	var c := CharacterData.create("Acht", cls)
	c.level = 15
	for k: String in flags:
		c.flags[k] = flags[k]
	var p := c.to_fighter()
	var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", lvl)
	var eng := BattleEngine.new([p, e], 68)
	eng.start()
	return [eng, p, e]


func _types(events: Array) -> Array:
	return events.map(func(ev: Dictionary) -> String: return String(ev.get("type", "")))


func test_the_bosses_are_whole() -> void:
	var anims: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anims.json"))["skills"]
	var pages := {}
	for e: Dictionary in Bestiary.data().get("entries", []):
		pages[String(e["id"])] = true
	for id: String in BOSSES:
		var e := db.get_enemy(id)
		check(not e.is_empty() and e.get("boss", false), "%s is a boss" % id)
		check(int(e["level"]) >= 11 and int(e["level"]) <= 15, "%s fights at Chapter 2's levels" % id)
		check(pages.has(id), "%s has a bestiary page" % id)
		for sid: String in e["skills"]:
			check(not db.get_skill(sid).is_empty(), "%s: skill %s exists" % [id, sid])
			check(sid in ["strike", "defend"] or anims.has(sid) or db.get_skill(sid).get("tags", []).has("attack"),
				"%s: %s is animated" % [id, sid])
		for l: Dictionary in e.get("loot", []):
			check(not db.get_item(String(l["item"])).is_empty(), "%s drops a real item: %s" % [id, l["item"]])
	check_eq(db.get_enemy("koenig_zark")["level"], 15, "Zark waits at the cap")


func test_escorts_start_beside_their_leader() -> void:
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	var zark: Fighter = r[2]
	var singers := eng.fighters.filter(func(f: Fighter) -> bool: return f.summoned_by == zark.id)
	check_eq(singers.size(), 2, "two choir singers come with König Zark")
	check(singers.all(func(f: Fighter) -> bool: return f.max_hp < zark.max_hp), "and they are weaker than him")


func test_the_hymn_heals_the_leader() -> void:
	var r := _fight("arch_cantor", 14)
	var eng: BattleEngine = r[0]
	var boss: Fighter = r[2]
	var singer: Fighter = eng.fighters.filter(func(f: Fighter) -> bool: return f.summoned_by == boss.id)[0]
	boss.hp = boss.max_hp / 2
	var before := boss.hp
	var singer_hp := singer.hp
	eng._execute(singer, db.get_skill("gefaellt_mir"), singer, {})
	check(boss.hp > before, "Gefällt mir! heals the Arch-Cantor (%d -> %d)" % [before, boss.hp])
	check_eq(singer.hp, singer_hp, "not the singer")
	check(EnemyAI.conditions_met(eng, singer, eng.first_opponent(singer), [{"cond": "leader_hp_below", "value": 0.85}]),
		"a singer knows its leader is hurt")


func test_zark_hears_your_last_move_after_the_bell() -> void:
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	var hero: Fighter = r[1]
	var zark: Fighter = r[2]
	zark.hp = zark.max_hp / 2 - 1
	eng._check_phases(zark)
	check(zark.listens, "below half he rings the Ash Bell and listens")
	hero.last_used = "strike"
	var ev_start := eng._events.size()
	eng._listen(zark)
	check_eq(zark.heard_skill, "strike", "he heard your Strike")
	check("read" in _types(eng._events.slice(ev_start)), "and says so")
	# Strike again: it comes to nothing and he answers with Daumen runter.
	eng.awaiting = hero
	var hp := hero.hp
	var zhp := zark.hp
	var events := eng.act("strike", zark.id)
	check("counter" in _types(events), "the same move twice is countered")
	check_eq(zark.hp, zhp, "and does him no harm")
	check(hero.hp < hp, "Daumen runter hits you instead")
	check_eq(zark.heard_skill, "", "a countered move is forgotten")


func test_a_move_used_on_a_singer_is_not_heard() -> void:
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	var hero: Fighter = r[1]
	var zark: Fighter = r[2]
	zark.listens = true
	var singer: Fighter = eng.fighters.filter(func(f: Fighter) -> bool: return f.summoned_by == zark.id)[0]
	eng.awaiting = hero
	eng.act("strike", singer.id)
	check_eq(hero.last_used, "", "Zark only hears what you do to him")


func test_a_stunned_zark_hears_nothing() -> void:
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	var zark: Fighter = r[2]
	zark.listens = true
	zark.heard_skill = "strike"
	eng.add_status(zark, "stun", 2, 0.0, r[1])
	eng.awaiting = null
	eng.turn_queue = [zark]
	var events := eng.advance()
	check(events.any(func(ev: Dictionary) -> bool: return String(ev.get("text", "")).contains("hears nothing")),
		"a stunned Zark says he heard nothing")
	check_eq(zark.heard_skill, "", "a stun knocks the move out of his head")


func test_the_friend_request_and_declining_it_in_eisenfurt() -> void:
	var sk := db.get_skill("freundschaftsanfrage")
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	eng._execute(r[2], sk, r[1], {})
	check(r[1].has_status("befriended") and r[1].has_status_kind("skip"), "an unanswered friend request costs your turn")
	var r2 := _fight("koenig_zark", 15, "warrior", {"zark_declined": true})
	var eng2: BattleEngine = r2[0]
	eng2._events = []
	eng2._execute(r2[2], sk, r2[1], {})
	check(not r2[1].has_status("befriended"), "declined in Eisenfurt: it does nothing")
	check(eng2._events.any(func(ev: Dictionary) -> bool: return String(ev.get("text", "")).contains("already declined")),
		"and the log says why")


func test_mirror_shield_turns_spells_back() -> void:
	var r := _fight("faceguard_captain", 12, "mage")
	var eng: BattleEngine = r[0]
	var mage: Fighter = r[1]
	var cap: Fighter = r[2]
	eng.add_status(cap, "mirror_shield", 2, 0.0, cap)
	var hp := cap.hp
	var mhp := mage.hp
	eng._apply_damage(mage, cap, 100, "magic", {})
	check_eq(hp - cap.hp, 65, "a third of the spell is turned aside")
	check(mage.hp < mhp, "and comes back at the caster")
	hp = cap.hp
	mhp = mage.hp
	eng._apply_damage(mage, cap, 100, "physical", {})
	check_eq(hp - cap.hp, 100, "steel goes through")
	check_eq(mage.hp, mhp, "with nothing thrown back")


func test_the_feuermann_burns_whoever_strikes_him() -> void:
	var r := _fight("feuermann", 13)
	var eng: BattleEngine = r[0]
	var hero: Fighter = r[1]
	var ghost: Fighter = r[2]
	check(ghost.has_status("ember_aura"), "he starts the fight wreathed in embers")
	eng._apply_damage(hero, ghost, 50, "physical", {"melee": true})
	check(hero.has_status("burn"), "a melee blow sets you Burning")
	hero.remove_status("burn")
	eng._apply_damage(hero, ghost, 50, "magic", {})
	check(not hero.has_status("burn"), "a spell does not")
	eng.add_status(ghost, "burn", 3, 10.0, hero)
	check(not ghost.has_status("burn"), "fire cannot burn him")
	check(float(ghost.weaknesses.get("holy", 0.0)) > 0.0, "holy light hurts him more")


func test_phase_heal_and_defeat_lines() -> void:
	var r := _fight("feuermann", 13)
	var eng: BattleEngine = r[0]
	var ghost: Fighter = r[2]
	ghost.hp = int(ghost.max_hp * 0.39)
	var before := ghost.hp
	eng._check_phases(ghost)
	check(ghost.hp > before, "below 40%% the coals flare and heal him (%d -> %d)" % [before, ghost.hp])
	var z := _fight("koenig_zark", 15)
	var zark: Fighter = z[2]
	check(zark.defeat_text.contains("Metaversum"), "Zark leaves through his mirror")
	var eng2: BattleEngine = z[0]
	eng2._events = []
	eng2._fall(zark)   # 0.73: force alone no longer fells him (see test_v73)
	check(eng2._events.any(func(ev: Dictionary) -> bool: return String(ev.get("text", "")).contains("Metaversum")),
		"and says so when he falls")


func test_the_kings_crowning_set() -> void:
	var d := GearSets.def("krone")
	check(not d.is_empty(), "Des Königs Krönung is a set")
	for p: String in d["pieces"]:
		check_eq(String(db.get_item(p).get("set", "")), "krone", "%s belongs to it" % p)
	var c := CharacterData.create("Acht", "warrior")
	check(GearSets.for_class(c) != "krone", "it is no class's own delve set")


func test_autopilot_does_not_repeat_a_heard_move() -> void:
	var r := _fight("koenig_zark", 15)
	var eng: BattleEngine = r[0]
	var hero: Fighter = r[1]
	var zark: Fighter = r[2]
	for f: Fighter in eng.fighters:
		if f.summoned_by == zark.id:
			f.hp = 0
	zark.listens = true
	eng.awaiting = hero
	for i in 20:
		var pick := AutoPilot.choose(eng, hero)
		zark.heard_skill = pick
		var again := AutoPilot.choose(eng, hero)
		check(again != pick or pick in ["defend", "use_potion"], "turn %d: AutoPilot avoids the heard %s" % [i, pick])
		if again != pick:
			break


func test_every_boss_can_be_beaten_at_its_level() -> void:
	for id: String in BOSSES:
		var lvl := int(db.get_enemy(id)["level"])
		var c := Playtest.build("warrior", lvl, "berserker", "shop", "auto", "normal")
		var res := Playtest.quick_sim(c, id, lvl, "normal", 6)
		check(int(res["wins"]) >= 2, "%s: a Berserker at %d wins some (%d/%d)" % [id, lvl, int(res["wins"]), int(res["runs"])])
