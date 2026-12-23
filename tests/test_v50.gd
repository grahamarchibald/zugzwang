extends TestCase
## 0.50: smarter foes (resistances, immunities, guards, breakable shells, the Ash Requiem), boss gear sets, and
## legendary heirlooms.


func _hero(cls: String = "warrior", lvl: int = 10) -> CharacterData:
	var c := CharacterData.create("Fifty", cls)
	c.level = lvl
	return c


func _fight(enemy_id: String, lvl: int) -> Array:
	var db := GameDB.get_db()
	var p := _hero().to_fighter()
	var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", lvl)
	var eng := BattleEngine.new([p, e], 77)
	eng.start()
	return [eng, p, e]


func test_resistances_and_immunities() -> void:
	var r := _fight("stone_golem", 5)
	var eng: BattleEngine = r[0]
	var golem: Fighter = r[2]
	check(float(golem.weaknesses.get("physical", 0.0)) < 0.0, "golems resist physical")
	check(eng._mitigate(100.0, "physical", golem) < eng._mitigate(100.0, "magic", golem) * 1.5, "physical is cut further")
	eng.add_status(golem, "poison", 3, 5.0, r[1])
	check(not golem.has_status("poison"), "golems are immune to poison")
	eng.add_status(golem, "bleed", 3, 5.0, r[1])
	check(golem.has_status("bleed"), "but they still bleed")


func test_guard_cuts_damage_until_it_falls() -> void:
	var r := _fight("grave_warden", 8)
	var eng: BattleEngine = r[0]
	var boss: Fighter = r[2]
	boss.hp = int(boss.max_hp * 0.7)
	eng._check_phases(boss)
	var g := eng.guard_of(boss)
	check(g != null and g.guard, "the acolyte guards the Grave Warden")
	var before := boss.hp
	eng._apply_damage(r[1], boss, 100, "physical", {})
	check_eq(before - boss.hp, 40, "60% less while guarded")
	eng._apply_damage(r[1], g, 99999, "physical", {})
	check(eng.guard_of(boss) == null, "guard down")
	before = boss.hp
	eng._apply_damage(r[1], boss, 100, "physical", {})
	check_eq(before - boss.hp, 100, "full damage once the guard falls")


func test_shell_break_staggers() -> void:
	var r := _fight("copper_king", 7)
	var eng: BattleEngine = r[0]
	var king: Fighter = r[2]
	king.hp = int(king.max_hp * 0.65)
	eng._check_phases(king)
	check(not king.shell.is_empty() and king.has_status(BattleEngine.SHELL_STATUS), "the Copper King hides under copper")
	var shell := int(king.get_status(BattleEngine.SHELL_STATUS)["magnitude"])
	check_eq(shell, roundi(king.max_hp * 0.1), "shell is 10% of max health")
	eng._apply_damage(r[1], king, shell + 5, "magic", {})
	check(king.shell.is_empty() and king.has_status("staggered") and king.has_status("stun"), "broken: staggered and stunned")


func test_shell_that_holds_brings_the_mother_lode() -> void:
	var r := _fight("copper_king", 7)
	var eng: BattleEngine = r[0]
	var king: Fighter = r[2]
	eng.raise_shell(king, {"pct": 0.5, "turns": 1, "then": "mother_lode"})
	eng._end_turn(king)
	check_eq(king.intent, "mother_lode", "the shell held: Mother Lode is next")
	eng.awaiting = king
	eng.ai_act()
	check(king.shell.is_empty() and not king.has_status(BattleEngine.SHELL_STATUS), "it sheds the shell when it strikes")
	check(not king.skills.has("mother_lode"), "Mother Lode is not one of its usual moves")


func test_elites_and_casts_have_mechanics() -> void:
	for id in ["b_grimmzahn", "b_rotbart", "b_schlacke", "b_sandlaeufer"]:
		check(not (Bounties.def(id).get("phases", []) as Array).is_empty(), "%s has a mechanic" % id)
	var ak := GameDB.get_db().get_enemy("aschekantor")
	check(JSON.stringify(ak.get("phases", [])).contains("ash_requiem"), "the Ash Cantor learns the Requiem")
	check(GameDB.get_db().get_skill("ash_requiem").get("wind_up", false), "the Requiem winds up (interruptible)")


func test_set_bonuses() -> void:
	var c := _hero("warrior")
	var base := c.final_stats()
	for id in ["erzwacht_helm", "erzwacht_cuirass"]:
		c.add_item(id)
		c.equip(id)
	check_eq(GearSets.worn(c, "erzwacht"), 2, "two pieces worn")
	var two := c.final_stats()
	var item_hp := 25 + 30
	check(int(two["max_hp"]) >= int(base["max_hp"]) + item_hp + 30, "2 pieces: +30 health on top of the items")
	check_near(float(c.talent_mods().get("crit_damage", 0.0)), 0.0, 0.001, "no 4-piece yet")
	for id in ["erzwacht_pauldrons", "erzwacht_cloak"]:
		c.add_item(id)
		c.equip(id)
	check_near(float(c.talent_mods().get("crit_damage", 0.0)), 0.25, 0.001, "4 pieces: Ore-blood")
	check(GearSets.summary(GameDB.get_db().get_item("erzwacht_helm"), c).contains("4/4"), "the tooltip counts the set")
	check(not Loot.is_rollable(GameDB.get_db().get_item("erzwacht_helm")), "set pieces don't roll bonus stats")


func test_set_pieces_drop_missing_first() -> void:
	var c := _hero("mage")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var got: Array = []
	for i in 4:
		got.append(GearSets.grant(c, rng, 1.0))
	got.sort()
	var want: Array = GearSets.def("aschenmantel")["pieces"].duplicate()
	want.sort()
	check_eq(got, want, "four grants: the whole set, no repeats")
	check_eq(GearSets.grant(c, rng, 1.0), "", "nothing left to give")
	check_eq(GearSets.grant(_hero("mage", 9), rng, 1.0), "", "only at level 10")
	var d := _hero("paladin")
	d.flags["dungeon_kupferberg_cleared"] = true
	var p := Delve.reward_clear(d, "kupferberg", 5, rng)
	check(String(p.get("set_item", "")).begins_with("glockenwacht"), "a tier V clear always brings a piece")


func test_heirloom_drops_once() -> void:
	var db := GameDB.get_db()
	db.items["test_heirloom"] = {"id": "test_heirloom", "name": "Test Heirloom", "slot": "trinket", "type": "charm", "rarity": "legendary",
		"level": 1, "classes": [], "stats": {"tide": 1}, "lore": "Only a test."}
	var saved := db.heirloom_drops
	db.heirloom_drops = [{"item": "test_heirloom", "enemy": "grey_wolf", "chance": 1.0}]
	var c := _hero()
	var rng := RandomNumberGenerator.new()
	var r := c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 2)
	check((r["loot"] as Array).has("test_heirloom"), "the heirloom drops")
	c.add_item("test_heirloom")
	r = c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 2)
	check(not (r["loot"] as Array).has("test_heirloom"), "only once")
	check(UiKit.item_summary(db.items["test_heirloom"]).contains("Only a test."), "its lore line shows")
	check(UiKit.RARITY_COLORS.has("legendary"), "legendary has a colour")
	db.heirloom_drops = saved
	db.items.erase("test_heirloom")
