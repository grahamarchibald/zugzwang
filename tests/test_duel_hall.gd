extends TestCase
## The Duel Hall in Eisenfurt: its data, the ladder of chess ranks, the rival, Marken, the weekly modifier, the
## quartermaster, saving, and the rule that duels never kill.

const MONDAY := 1765152000.0  # Monday 8 December 2025, 00:00 UTC


func _hero(class_id: String = "warrior", lvl: int = 12) -> CharacterData:
	var c := Playtest.build(class_id, lvl, "", "story", "auto", "normal", 0)
	DuelHall.join(c)
	return c


func _win(c: CharacterData, id: String, kind: String = "ladder") -> Dictionary:
	return DuelHall.finish(c, {"kind": kind, "id": id}, true, MONDAY)


func test_data_is_sound() -> void:
	var db := GameDB.get_db()
	var tiers := DuelHall.tiers()
	check_eq(tiers.size(), 6, "six chess ranks")
	check_eq((tiers.map(func(t): return t["id"])), ["bauer", "springer", "laeufer", "turm", "dame", "grossmeister"], "in order")
	var seen := {}
	for i in tiers.size():
		var t: Dictionary = tiers[i]
		check_eq((t["challengers"] as Array).size(), 0 if i == tiers.size() - 1 else 3, "%s: challengers" % t["id"])
		for id in (t["challengers"] as Array) + [t["holder"]]:
			var d := DuelHall.duellist(id)
			check(not d.is_empty(), "%s exists" % id)
			check_eq(int(d["tier"]), i, "%s in tier %d" % [id, i])
			check_eq(bool(d.get("holder", false)), id == t["holder"], "%s holder flag" % id)
			seen[id] = true
		check(float(t["power"]) > 0.5 and float(t["power"]) < 1.5, "%s power sane" % t["id"])
	check_eq(seen.size(), (DuelHall.data()["duellists"] as Dictionary).size(), "every duellist is on the ladder")
	for id in DuelHall.data()["duellists"]:
		var d := DuelHall.duellist(id)
		check(not db.get_class_def(String(d["class"])).is_empty(), "%s: class" % id)
		if String(d.get("spec", "")) != "":
			check_eq(String(db.get_spec_variant(String(d["spec"])).get("class", "")), String(d["class"]), "%s: spec of their class" % id)
		check(String(d["style"]) in DuelHall.STYLES, "%s: style" % id)
		for k in ["de", "en", "win", "lose"]:
			check(String(d.get(k, "")) != "", "%s: %s line" % [id, k])
	var r: Dictionary = DuelHall.data()["rival"]
	check_eq((r["bouts"] as Array).size(), tiers.size(), "one rival bout per tier")
	for cls in ["warrior", "paladin", "mage", "wanderer"]:
		check(String(r["class_for"][cls]) != cls, "Falk never mirrors a %s" % cls)
	for s: Dictionary in DuelHall.data()["stock"]:
		var it := db.get_item(String(s["item"]))
		check(not it.is_empty(), "stock %s exists" % s["item"])
		check(it.get("hall", false) or s["item"] == "health_potion", "%s is a hall item" % s["item"])
	for id in db.items:
		if db.items[id].get("hall", false):
			check(DuelHall.data()["stock"].any(func(s): return s["item"] == id), "%s is sold by the quartermaster" % id)


func test_ladder_and_promotion() -> void:
	var c := _hero()
	check_eq(DuelHall.rank(c), 0, "everyone starts as a Bauer")
	check_eq(DuelHall.title(c), "Bauer of Eisenfurt", "and is called one")
	var t := DuelHall.tier(0)
	var holder := String(t["holder"])
	check(not DuelHall.can_fight(c, {"kind": "ladder", "id": holder})["ok"], "the holder waits for the challengers")
	check(not DuelHall.can_fight(c, {"kind": "ladder", "id": DuelHall.tier(1)["challengers"][0]})["ok"], "a higher tier is locked")
	var ch: Array = t["challengers"]
	for k in 2:
		var id := String(ch[k])
		check(DuelHall.can_fight(c, {"kind": "ladder", "id": id})["ok"], "can fight " + id)
		check(not DuelHall.can_fight(c, {"kind": "ladder", "id": holder})["ok"], "the holder still waits (%d beaten)" % k)
		var out := _win(c, id)
		check(not out["promoted"], "a challenger does not promote")
		check(not DuelHall.can_fight(c, {"kind": "ladder", "id": id})["ok"], "beaten once on the ladder")
		check(DuelHall.can_fight(c, {"kind": "practice", "id": id})["ok"], "then in the practice ring")
	check(DuelHall.can_fight(c, {"kind": "ladder", "id": holder})["ok"], "two of three challengers open the holder")
	var out := _win(c, holder)
	check(out["promoted"], "beating the holder promotes")
	check_eq(DuelHall.rank(c), 1, "to Springer")
	check_eq(String(out["title"]), "Springer of Eisenfurt", "with the new title")
	check(not DuelHall.can_fight(c, {"kind": "ladder", "id": holder})["ok"], "a beaten holder is for the practice ring")
	var skipped := {"kind": "ladder", "id": String(ch[2])}
	check(DuelHall.can_fight(c, skipped)["ok"], "the challenger you skipped stays open after promotion")
	check_eq(DuelHall.marken_for(c, skipped), int(t["marken"]), "and still pays a first win")
	_win(c, String(ch[2]))
	# Clear the rest.
	for i in range(1, DuelHall.tiers().size()):
		var ti := DuelHall.tier(i)
		for id in ti["challengers"]:
			_win(c, id)
		check(_win(c, String(ti["holder"]))["promoted"], "promoted out of %s" % ti["id"])
	check(DuelHall.cleared(c), "the ladder is cleared")
	check_eq(DuelHall.title(c), "Großmeister of Eisenfurt", "Großmeister")
	check_eq(int(c.duel["wins"]), 21, "21 ladder wins")


func test_rival() -> void:
	var c := _hero("paladin")
	check_eq(DuelHall.rival_bout(c), -1, "Falk waits until you have won a bout")
	check_eq(String(DuelHall.rival_def(c)["class"]), "mage", "a paladin meets a mage Falk")
	_win(c, DuelHall.tier(0)["challengers"][0])
	check_eq(DuelHall.rival_bout(c), 0, "then his first bout opens")
	var out := DuelHall.finish(c, {"kind": "rival", "id": DuelHall.RIVAL_ID}, true, MONDAY)
	check(int(out["marken"]) > 0, "a rival win pays")
	check_eq(DuelHall.rival_bout(c), -1, "one bout per tier")
	check_eq(int(c.duel["rival"]), 1, "recorded")
	check(DuelHall.can_fight(c, {"kind": "practice", "id": DuelHall.RIVAL_ID})["ok"], "and he will spar")
	# A skipped bout stays open after promotion.
	var d := _hero("mage")
	for id in DuelHall.tier(0)["challengers"]:
		_win(d, id)
	_win(d, DuelHall.tier(0)["holder"])
	check_eq(DuelHall.rival_bout(d), 0, "the Bauer bout is still open after promotion")
	check_eq(String(DuelHall.rival_def(d)["de"]), String(DuelHall.data()["rival"]["bouts"][0]["de"]), "with its own line")


func test_marken_weekly_and_modifier() -> void:
	var c := _hero()
	var first := _win(c, DuelHall.tier(0)["challengers"][0])
	check_eq(int(first["weekly"]), int(DuelHall.data()["weekly_marken"]), "the week's first win pays a bonus")
	check_eq(int(first["marken"]), int(DuelHall.tier(0)["marken"]) + int(first["weekly"]), "plus the tier's")
	var second := _win(c, DuelHall.tier(0)["challengers"][1])
	check_eq(int(second["weekly"]), 0, "once a week")
	var next_week := DuelHall.finish(c, {"kind": "ladder", "id": DuelHall.tier(0)["challengers"][2]}, true, MONDAY + 7 * 86400.0)
	check(int(next_week["weekly"]) > 0, "next week, again")
	check_eq(DuelHall.marken(c), int(first["marken"]) + int(second["marken"]) + int(next_week["marken"]), "all banked")
	var holder_pay := DuelHall.marken_for(c, {"kind": "ladder", "id": DuelHall.tier(0)["holder"]})
	check_eq(holder_pay, 2 * int(DuelHall.tier(0)["marken"]), "a holder pays double")
	check_eq(DuelHall.marken_for(c, {"kind": "practice", "id": "hannes"}), int(DuelHall.data()["practice_marken"]), "rematches pay a little")
	var lost := DuelHall.finish(c, {"kind": "ladder", "id": DuelHall.tier(0)["holder"]}, false, MONDAY)
	check_eq(int(lost["marken"]), 0, "a loss pays nothing")
	check_eq(int(c.duel["losses"]), 1, "and is counted")
	# The modifier is the same all week and changes on Monday.
	var mods: Array = DuelHall.data()["modifiers"]
	check_eq(DuelHall.modifier(MONDAY)["id"], DuelHall.modifier(MONDAY + 6.9 * 86400.0)["id"], "one modifier all week")
	check(DuelHall.modifier(MONDAY)["id"] != DuelHall.modifier(MONDAY + 7 * 86400.0)["id"], "a new one on Monday")
	var ids := {}
	for w in mods.size():
		ids[DuelHall.modifier(MONDAY + w * 7 * 86400.0)["id"]] = true
	check_eq(ids.size(), mods.size(), "every modifier comes round")
	check_eq(DuelHall.week_number(MONDAY) - DuelHall.week_number(MONDAY - 1.0), 1, "weeks turn at Monday 00:00 UTC")


func test_quartermaster() -> void:
	var c := _hero("mage")
	check(not DuelHall.buy(c, "bauernstolz"), "no Marken, no sale")
	c.duel["marken"] = 500
	check(not DuelHall.buy(c, "damenstab"), "the Dame's staff waits for the rank")
	check(DuelHall.buy(c, "bauernstolz"), "a Bauer's piece for a Bauer")
	check_eq(DuelHall.marken(c), 500 - 25, "paid in Marken")
	check(c.inventory.has("bauernstolz") and c.new_items.has("bauernstolz"), "in the bag, marked new")
	check(not DuelHall.buy(c, "bauernstolz"), "one of each")
	var credits := c.credits
	var pots := int(c.inventory.get("health_potion", 0))
	check(DuelHall.buy(c, "health_potion") and DuelHall.buy(c, "health_potion"), "potions as often as you like")
	check_eq(int(c.inventory.get("health_potion", 0)), pots + 2, "two more potions")
	check_eq(c.credits, credits, "credits untouched: Marken only")
	c.duel["rank"] = 4
	check(DuelHall.buy(c, "damenstab"), "a Dame may buy the staff")


func test_save_roundtrip() -> void:
	var c := _hero()
	_win(c, DuelHall.tier(0)["challengers"][0])
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.duel, c.duel, "the hall record survives a save")
	check_eq(DuelHall.title(back), DuelHall.title(c), "and the title")
	var fresh := CharacterData.create("New", "warrior")
	check_eq(DuelHall.title(fresh), "", "no title before joining")
	check(not SaveSystem.describe(fresh).contains("Eisenfurt"), "nor on the title screen")
	check(SaveSystem.describe(c).contains("Bauer of Eisenfurt"), "the title shows on the title screen")


func test_fighters() -> void:
	var c := _hero("warrior", 14)
	var low := DuelHall.make_fighter(c, {"kind": "ladder", "id": "hannes"}, MONDAY)
	var high := DuelHall.make_fighter(c, {"kind": "ladder", "id": "aurel"}, MONDAY)
	check(not low.is_player and low.team == 1, "a duellist is the other side, played by the AI")
	check(low.ai_style != "", "with a personality")
	check(high.max_hp > low.max_hp, "the Großmeister is tougher than a Bauer (%d vs %d)" % [high.max_hp, low.max_hp])
	check(high.is_boss and not low.is_boss, "rank-holders fight as bosses")
	check(high.level > low.level, "and higher")
	var p := DuelHall.prepare_player(c, MONDAY)
	check_eq(p.hp, p.max_hp, "the hero enters the ring at full health")
	check_eq(int(p.consumables.get("health_potion", 0)), 1, "with one potion from the hall")
	var story := _hero("warrior", 14)
	story.difficulty = "story"
	check(DuelHall.make_fighter(story, {"kind": "ladder", "id": "aurel"}, MONDAY).max_hp < high.max_hp, "Story softens the hall too")
	# The weekly modifier reaches both sides.
	for w in 6:
		var t := MONDAY + w * 7 * 86400.0
		var m := DuelHall.modifier(t)
		var e := DuelHall.make_fighter(c, {"kind": "ladder", "id": "hannes"}, t)
		check_eq(e.consumable_max, int(m.get("potions", 1)), "%s: potions" % m["id"])
		for k in (m.get("mods", {}) as Dictionary).keys():
			check(e.mods.has(k) and DuelHall.prepare_player(c, t).mods.has(k), "%s: %s on both" % [m["id"], k])


func test_duels_never_kill() -> void:
	var c := _hero("mage", 12)
	c.difficulty = "hardcore"
	c.hp_frac = 0.4
	DuelHall.prepare_player(c, MONDAY)
	check_near(c.hp_frac, 0.4, 0.0001, "a bout does not touch your health outside the ring")
	var lost := DuelHall.finish(c, {"kind": "ladder", "id": "aurel"}, false, MONDAY)
	check(not lost["won"], "a loss")
	check(not c.is_fallen(), "even on Hardcore, nobody dies in the hall")
	var r := DuelHall.quick_duel(c, {"kind": "ladder", "id": "hannes"}, 4, 77, MONDAY)
	check_eq(int(r["runs"]), 4, "bouts play out")
	check(float(r["rounds"]) > 1.0, "and take a few rounds")


func test_ring_tuning() -> void:
	var c := _hero("paladin", 10)
	var outside := c.to_fighter()
	var inside := DuelHall.prepare_player(c, MONDAY)
	var ct: Dictionary = DuelHall.data()["ring_class"]["paladin"]
	check(inside.mod("heal_done_pct") <= float(ct.get("heal", 0.0)) + 0.0001, "paladins heal less in the ring")
	check_near(outside.mod("heal_done_pct"), 0.0, 0.0001, "and as much as ever outside it")
	var w := _hero("warrior", 10)
	check(DuelHall.prepare_player(w, MONDAY).max_hp > w.to_fighter().max_hp, "warriors are sturdier in the ring")
	for sid in DuelHall.data().get("ring_spec", {}):
		check(not GameDB.get_db().get_spec_variant(sid).is_empty(), "ring tuning for a real spec: " + sid)
	for id in DuelHall.data()["duellists"]:
		var d := DuelHall.duellist(id)
		if String(d.get("spec", "")) != "":
			check(d.has("pick") and int(d["pick"]) >= 0 and int(d["pick"]) <= 2, "%s has a chosen talent pick" % id)


func test_duellists_do_not_telegraph() -> void:
	var c := _hero("mage", 10)
	var p := DuelHall.prepare_player(c, MONDAY)
	var e := DuelHall.make_fighter(c, {"kind": "ladder", "id": "agathe"}, MONDAY)
	var eng := BattleEngine.new([p, e], 11)
	eng.start()
	check_eq(e.intent, "", "a duellist announces nothing: heroes choose on their turn")
	var guard := 0
	while not eng.over and guard < 60:
		eng.advance()
		if eng.awaiting == p:
			eng.act(AutoPilot.choose(eng, p))
		elif eng.awaiting != null:
			eng.ai_act()
		check_eq(e.intent, "", "still nothing announced")
		guard += 1


func test_grossmeister_studies_you() -> void:
	var bout := {"kind": "ladder", "id": "aurel"}
	var seen := {}
	for cls in ["warrior", "paladin", "mage"]:
		var c := _hero(cls, 10)
		var d := DuelHall.def_for(c, bout)
		check(not GameDB.get_db().get_spec_variant(String(d["spec"])).is_empty(), "Aurel has a real spec against a %s" % cls)
		check_eq(String(GameDB.get_db().get_spec_variant(String(d["spec"]))["class"]), String(d["class"]), "of his class")
		seen[String(d["spec"])] = true
		check_eq(DuelHall.make_fighter(c, bout, MONDAY).spec_id, String(d["spec"]), "and fights with it")
	check(seen.size() > 1, "he picks a different weapon for different heroes")
	check_eq(String(DuelHall.duellist("aurel")["name"]), "Großmeister Carlsen", "the data is left alone")
