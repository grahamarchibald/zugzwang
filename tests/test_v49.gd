extends TestCase
## 0.49: the level-10 loop: renown ranks, the Wardens' bounty board, delve tiers.


func _cap_hero() -> CharacterData:
	var c := CharacterData.create("Loop", "warrior")
	c.level = CharacterData.MAX_LEVEL
	return c


## 0.67: the bounty board and delves open at level 10, below the cap of 15.
func _loop_hero() -> CharacterData:
	var c := CharacterData.create("Loop", "warrior")
	c.level = CharacterData.ENDGAME_LEVEL
	return c


func test_xp_at_the_cap_becomes_renown() -> void:
	var c := _cap_hero()
	check_eq(c.add_xp(500), 0, "no levels past the cap")
	check_eq(c.renown_xp, 500, "the XP counts as renown")
	check_eq(Renown.rank_of(c), 0, "not yet a rank")
	c.add_xp(Renown.cost(0))
	check_eq(Renown.rank_of(c), 1, "rank 1 after %d" % Renown.cost(0))
	check_eq(c.renown_gained, 1, "the rank-up is reported")
	check_eq(Renown.title(c), "Wandersmann", "rank 1 title")
	var lowc := CharacterData.create("Low", "warrior")
	lowc.level = CharacterData.MAX_LEVEL - 1
	lowc.xp = CharacterData.xp_for_level(lowc.level) - 10
	lowc.add_xp(110)
	check(lowc.level == CharacterData.MAX_LEVEL and lowc.renown_xp == 100, "XP left over at the cap starts the renown (%d)" % lowc.renown_xp)


func test_renown_rewards() -> void:
	var c := _cap_hero()
	var bag := c.bag_slots
	var total := 0
	for r in 2:
		total += Renown.cost(r)
	c.add_xp(total)
	check_eq(Renown.rank_of(c), 2, "rank 2")
	check_eq(c.bag_slots, bag + 4, "rank 2 gives 4 bag slots")
	for r in range(2, 8):
		c.add_xp(Renown.cost(r))
	check_eq(Renown.rank_of(c), 8, "rank 8")
	check_eq(c.bag_slots, bag + 8, "rank 6 gives 4 more")
	check(Renown.hearth_mult(c) < 1.0 and Renown.coin_mult(c) > 1.0 and Renown.board_size(c) == 4, "hearth, coins and board")
	var full := 0
	for s: Dictionary in DuelHall.stock(c):
		if String(s["item"]) == "health_potion":
			full = int(s["marken"])
	var raw := 0
	for s: Dictionary in DuelHall.data().get("stock", []):
		if String(s["item"]) == "health_potion":
			raw = int(s["marken"])
	check(raw == 0 or full <= raw, "the quartermaster gives a discount (%d vs %d)" % [full, raw])
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.renown_xp, c.renown_xp, "renown is saved")


func _board(c: CharacterData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	Bounties.refresh(c, rng)


func test_board_closed_below_level_10() -> void:
	var c := CharacterData.create("Young", "warrior")
	c.level = 9
	_board(c)
	check(Bounties.posted(c).is_empty(), "no contracts below level 10")


func test_board_posts_and_rotates() -> void:
	var c := _cap_hero()
	_board(c)
	check_eq(Bounties.posted(c).size(), 3, "three contracts")
	var first: String = Bounties.posted(c)[0]
	check(Bounties.take(c, first), "take one")
	c.play_seconds += 31 * 60.0
	_board(c)
	check(Bounties.posted(c).has(first), "a taken contract stays")
	check_eq(Bounties.posted(c).size(), 3, "still three after the rotation")
	var back := CharacterData.from_dict(c.to_dict())
	check(Bounties.is_taken(back, first), "contracts are saved")


func _force(c: CharacterData, id: String) -> void:
	_board(c)
	if not Bounties.posted(c).has(id):
		Bounties.posted(c).append(id)
	Bounties.take(c, id)


func test_hunt_emboldens_counts_and_pays() -> void:
	var c := _loop_hero()
	_force(c, "b_wolves")
	check_eq(Bounties.foe_level(c, "grey_wolf", "lw_den", 6), 9, "wolves are emboldened to level 9")
	check_eq(Bounties.foe_level(c, "grey_wolf", "tf_lane", 2), 2, "only on the contract's screens")
	check(Bounties.is_target(c, "grey_wolf", "lw_den"), "they wear the crest")
	var rng := RandomNumberGenerator.new()
	for i in 5:
		c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 9)
		c.unclaimed = {}
	check(Bounties.is_ready(c, "b_wolves") == false, "kills on another map don't count (map_id is %s)" % c.map_id)
	c.map_id = "lw_den"
	for i in 5:
		c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 9)
		c.unclaimed = {}
	check(Bounties.is_ready(c, "b_wolves"), "five wolves on the den: done")
	var coins := c.credits
	var renown := c.renown_xp
	var xp0 := c.xp
	var p := Bounties.claim(c, "b_wolves")
	check(c.credits == coins + int(p["credits"]) and int(p["marken"]) > 0, "paid: %s" % str(p))
	# 0.67: below the cap of 15 a contract's renown is plain XP
	check(c.renown_xp == renown and c.xp == xp0 + int(p["renown"]), "renown below the cap is XP (%d -> %d)" % [xp0, c.xp])
	check(not Bounties.posted(c).has("b_wolves"), "off the board")


func test_rare_and_elite_contracts() -> void:
	var c := _loop_hero()
	_force(c, "b_greyjaw")
	check(Bounties.forces_rare(c, "old_greyjaw", "mine_mouth"), "the rare always shows")
	_force(c, "b_grimmzahn")
	var el := Bounties.elites_on(c, "lw_den")
	check(el.size() == 1 and String(el[0]["name"]) == "Grimmzahn" and int(el[0]["level"]) == 10, "the elite waits in the den: %s" % str(el))
	Bounties.credit_fight(c, {"roamer": "bounty#b_grimmzahn", "foe_level": 10})
	check(Bounties.is_ready(c, "b_grimmzahn"), "beating it finishes the contract")
	check(Bounties.elites_on(c, "lw_den").is_empty(), "and it is gone")


func test_rule_contracts() -> void:
	var c := _cap_hero()
	_force(c, "b_nopotion")
	Bounties.credit_fight(c, {"foe_level": 5, "potions": 0})
	check_eq(Bounties.progress(c, "b_nopotion"), 0, "low foes don't count")
	Bounties.credit_fight(c, {"foe_level": 8, "potions": 1})
	check_eq(Bounties.progress(c, "b_nopotion"), 0, "a potion spoils it")
	Bounties.credit_fight(c, {"foe_level": 8, "potions": 0, "quick": true})
	check_eq(Bounties.progress(c, "b_nopotion"), 0, "quick wins don't count")
	Bounties.credit_fight(c, {"foe_level": 8, "potions": 0})
	check_eq(Bounties.progress(c, "b_nopotion"), 1, "a clean win counts")
	Bounties.drop(c, "b_nopotion")
	check(not Bounties.is_taken(c, "b_nopotion") and not Bounties.posted(c).has("b_nopotion"), "dropped")


func test_delve_tiers() -> void:
	var c := _cap_hero()
	check_eq(Delve.unlocked(c, "kupferberg"), 0, "no tiers before a clear")
	c.flags["dungeon_kupferberg_cleared"] = true
	check_eq(Delve.unlocked(c, "kupferberg"), 1, "tier I after a clear")
	var plain := GameDB.get_db().room_foes("kupferberg", 0)
	var t3 := Delve.room_foes("kupferberg", 0, 3)
	check_eq(int(t3[0][1]), int(plain[0][1]) + int(Delve.tier_def(3)["levels"]), "tier foes are stronger")
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("copper_king"), 1, "e1", 10)
	var hp := e.max_hp
	Delve.apply_foe(e, 5)
	check(e.max_hp > hp and e.enrage_round == 12 and float(e.mods.get("difficulty_damage_pct", 0.0)) > 0.0, "tier V foes: more health, frenzy, more damage")
	var p := c.to_fighter()
	Delve.apply_player(p, 2)
	check(float(p.mods.get("heal_taken_pct", 0.0)) < 0.0, "bad air: weaker healing")
	check(Delve.breather(c, 4) < Delve.breather(c, 3), "tier IV: half a breather")
	_force(c, "b_delve2")
	var rng := RandomNumberGenerator.new()
	var r1 := Delve.reward_clear(c, "kupferberg", 1, rng)
	check(r1["first"] and int(c.delve_best["kupferberg"]) == 1 and Delve.unlocked(c, "kupferberg") == 2, "a tier I clear opens tier II")
	check(not Bounties.is_ready(c, "b_delve2"), "tier I is not enough for the delve contract")
	var r2 := Delve.reward_clear(c, "kupferberg", 2, rng)
	check(Bounties.is_ready(c, "b_delve2"), "tier II finishes it")
	var again := Delve.reward_clear(c, "kupferberg", 2, rng)
	check(not again["first"] and int(again["credits"]) > 0, "clearing again still pays, without the first-clear item")
	check_eq(int(CharacterData.from_dict(c.to_dict()).delve_best.get("kupferberg", 0)), 2, "best tier is saved")
