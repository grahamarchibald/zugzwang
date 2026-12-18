extends TestCase
## Battle engine rules.


func _dummy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"name": "Dummy", "level": 1, "hp": 500, "iron": 5, "tide": 1, "flame": 5, "salt": 0,
		"armor": 0, "ward": 0, "weapon": {"damage": 5, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend", "stone_slam"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1")


func _hero(class_id: String, lvl: int = 1) -> Fighter:
	var c := CharacterData.create("Hero", class_id)
	c.level = lvl
	# The second ability each class had before 0.36 is now its first talent; engine tests use it.
	var first: String = {"warrior": "w_charge", "paladin": "p_mending_light", "mage": "m_fireball"}.get(class_id, "")
	if first != "":
		c.talents[first] = 1
	var f := c.to_fighter()
	f.stats["tide"] = 100.0  # always acts first
	return f


## Starts a battle and advances to the player's first turn.
func _engine(p: Fighter, e: Fighter, seed_value: int = 42) -> BattleEngine:
	var eng := BattleEngine.new([p, e], seed_value)
	eng.start()
	eng.advance()
	return eng


func _pass_enemy_turn(eng: BattleEngine, skill: String = "defend") -> void:
	eng.advance()
	if eng.awaiting != null and not eng.awaiting.is_player:
		eng.act(skill)


func test_player_acts_first_with_higher_finesse() -> void:
	var eng := _engine(_hero("warrior"), _dummy())
	check(eng.awaiting != null and eng.awaiting.is_player, "player should be awaiting first")


func test_strike_deals_damage_and_builds_rage() -> void:
	var p := _hero("warrior")
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("strike")
	check(e.hp < e.max_hp, "strike should damage")
	check(p.resource >= 12.0, "warrior should gain rage on hit (got %s)" % p.resource)
	check(p.momentum > 0.0, "momentum should build")


func test_mitigation_formula() -> void:
	var eng := BattleEngine.new([_hero("warrior"), _dummy({"armor": 100})], 1)
	check_near(eng._mitigate(100.0, "physical", eng.fighters[1]), 50.0, 0.01, "100 armor halves physical")
	check_near(eng._mitigate(100.0, "magic", eng.fighters[1]), 100.0, 0.01, "armor does not reduce magic")


func test_deterministic_with_seed() -> void:
	var logs: Array = []
	for i in 2:
		var p := _hero("mage")
		var e := _dummy()
		var eng := BattleEngine.new([p, e], 777)
		var text := ""
		for ev in eng.start():
			text += ev["text"]
		for t in 30:
			if eng.over:
				break
			for ev in eng.advance():
				text += ev["text"]
			if eng.awaiting != null:
				var sid := AutoPilot.choose(eng, eng.awaiting) if eng.awaiting.is_player else EnemyAI.choose(eng, eng.awaiting)
				for ev in eng.act(sid):
					text += ev["text"]
		logs.append(text)
	check_eq(logs[0], logs[1], "same seed must give the same battle")


func test_cooldown_blocks_reuse() -> void:
	var p := _hero("warrior", 2)
	p.resource = 100
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("rend")
	_pass_enemy_turn(eng)
	eng.advance()
	check(not eng.can_use(p, "rend")["ok"], "rend should be on cooldown next turn")
	eng.act("strike")
	_pass_enemy_turn(eng)
	eng.advance()
	check(eng.can_use(p, "rend")["ok"], "rend should be ready after one turn")


func test_rend_bleeds_over_time() -> void:
	var p := _hero("warrior", 2)
	p.resource = 100
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("rend")
	check(e.has_status("bleed"), "rend applies bleed")
	var hp_before := e.hp
	eng.advance()  # enemy turn start: bleed ticks
	check(e.hp < hp_before, "bleed should tick at the start of the victim's turn")


func test_charge_only_first_turn() -> void:
	var p := _hero("warrior")
	var eng := _engine(p, _dummy())
	check(eng.can_use(p, "charge")["ok"], "charge usable on turn 1")
	eng.act("charge")
	_pass_enemy_turn(eng)
	eng.advance()
	check(not eng.can_use(p, "charge")["ok"], "charge not usable after turn 1")


func test_heavy_blow_needs_rage() -> void:
	var p := _hero("warrior")
	var eng := _engine(p, _dummy())
	check(not eng.can_use(p, "heavy_blow")["ok"], "no rage at start")
	p.resource = 30
	check(eng.can_use(p, "heavy_blow")["ok"], "30 rage is enough")


func test_holy_power_and_mending_light() -> void:
	var p := _hero("paladin")
	p.procs = []  # no Divine Purpose: this test is about spending real Holy Power
	var e := _dummy()
	var eng := _engine(p, e)
	check(not eng.can_use(p, "mending_light")["ok"], "needs holy power")
	eng.act("righteous_strike")
	check_eq(p.charges, 1, "righteous strike grants holy power")
	_pass_enemy_turn(eng)
	eng.advance()
	p.hp = 50
	p.charges = 3
	eng.act("mending_light")
	check_eq(p.charges, 0, "mending light spends all charges")
	check(p.hp > 50 + 3 * 12, "3-charge heal should be large (hp=%d)" % p.hp)


func test_chill_stacks_into_frozen() -> void:
	var p := _hero("mage")
	var e := _dummy()
	var eng := BattleEngine.new([p, e], 5)
	for i in 3:
		eng.add_status(e, "chill", 3, 0.0, p)
	check(e.has_status("frozen"), "3 chill stacks should freeze")
	check(not e.has_status("chill"), "chill is consumed when frozen")


func test_stun_skips_turn() -> void:
	var p := _hero("warrior")
	var e := _dummy()
	var eng := _engine(p, e)
	eng.add_status(e, "stun", 1, 0.0, p)
	eng.act("strike")
	var events := eng.advance()
	var skipped := events.any(func(ev): return ev["type"] == "skip")
	check(skipped, "stunned enemy should lose its turn")
	check(not e.has_status("stun"), "stun expires after skipping")


func test_wind_up_resolves_next_turn_and_can_be_interrupted() -> void:
	var p := _hero("paladin", 4)
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("strike")
	eng.advance()
	eng.act("stone_slam")
	check(not e.casting.is_empty(), "stone slam should wind up")
	var hp_before := p.hp
	# Player interrupts with Hammer of Justice.
	eng.advance()
	eng.act("hammer_of_justice")
	check(e.casting.is_empty(), "stun should interrupt the wind-up")
	eng.advance()  # enemy turn: stunned
	check(p.hp == hp_before, "interrupted slam should not land")

	# Without interruption it lands on the enemy's next turn.
	var p2 := _hero("warrior")
	var e2 := _dummy()
	var eng2 := _engine(p2, e2)
	eng2.act("strike")
	eng2.advance()
	eng2.act("stone_slam")
	eng2.advance()
	eng2.act("strike")
	var hp2 := p2.hp
	var events := eng2.advance()
	check(events.any(func(ev): return ev["type"] == "use_skill" and ev["skill"] == "stone_slam"), "slam resolves")
	check(p2.hp < hp2, "slam should damage")


func test_absorb_shield() -> void:
	var p := _hero("mage", 2)
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("frost_barrier")
	var shield: float = p.get_status("frost_barrier")["magnitude"]
	check(shield > 20.0, "barrier has a sizeable shield")
	var hp_before := p.hp
	eng._apply_damage(e, p, 10, "physical", {})
	check_eq(p.hp, hp_before, "small hit fully absorbed")


func test_immunity() -> void:
	var p := _hero("paladin", 5)
	var e := _dummy()
	var eng := _engine(p, e)
	eng.add_status(p, "divine_shield", 1, 0.0, p)
	var hp_before := p.hp
	eng._apply_damage(e, p, 50, "physical", {})
	check_eq(p.hp, hp_before, "divine shield blocks damage")


func test_execute_requires_low_hp() -> void:
	var p := _hero("warrior", 6)
	p.resource = 100
	var e := _dummy()
	var eng := _engine(p, e)
	check(not eng.can_use(p, "execute")["ok"], "execute locked at full hp")
	e.hp = int(e.max_hp * 0.2)
	check(eng.can_use(p, "execute")["ok"], "execute usable under 25%")


func test_arcane_surge_makes_spells_free() -> void:
	var p := _hero("mage", 5)
	var e := _dummy()
	var eng := _engine(p, e)
	p.momentum = 100
	eng.act("arcane_surge")
	_pass_enemy_turn(eng)
	eng.advance()
	var mana := p.resource
	eng.act("fireball")
	check_near(p.resource, mana, 0.01, "empowered fireball costs no mana")
	check_eq(int(p.get_status("arcane_surge").get("stacks", 0)), 1, "one surge stack left")


func test_potion_limit() -> void:
	var p := _hero("warrior")
	p.consumables["health_potion"] = 5
	var eng := _engine(p, _dummy())
	p.hp = 10
	eng.act("use_potion")
	check(p.hp > 10, "potion heals")
	p.consumable_uses = BattleEngine.MAX_CONSUMABLE_USES
	check(not eng.can_use(p, "use_potion")["ok"], "potion limit per fight")
	p.consumable_max = BattleEngine.MAX_CONSUMABLE_USES + 1
	check(eng.can_use(p, "use_potion")["ok"], "a pocketed cloak allows one more")


func test_boss_phase_triggers() -> void:
	var db := GameDB.get_db()
	var boss := Fighter.from_enemy(db.get_enemy("grave_warden"), 1, "boss")
	var p := _hero("warrior")
	var eng := _engine(p, boss)
	boss.hp = int(boss.max_hp * 0.55)
	var events: Array = []
	eng._apply_damage(p, boss, int(boss.max_hp * 0.1), "physical", {})
	events = eng._flush()
	check(events.any(func(ev): return ev["type"] == "phase"), "phase event emitted")
	check(boss.skills.has("doom"), "phase adds skills")


func test_full_battles_finish() -> void:
	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Sim", cid)
		var eng := BattleEngine.new([c.to_fighter(), Fighter.from_enemy(GameDB.get_db().get_enemy("bandit_thug"), 1, "e1")], 99)
		eng.start()
		var steps := 0
		while not eng.over and steps < 400:
			eng.advance()
			if eng.awaiting != null:
				if eng.awaiting.is_player:
					eng.act(AutoPilot.choose(eng, eng.awaiting))
				else:
					eng.ai_act()
			steps += 1
		check(eng.over, "%s battle should finish" % cid)


# --------------------------------------------------------------------------- Phase 1: procs, intent, interrupts, defensives

func _always_proc(f: Fighter) -> void:
	var m := {}
	for pr in f.procs:
		m[pr["id"]] = 1.0
	f.mods["proc_chance"] = m


func test_procs_unlock_by_level() -> void:
	var c := CharacterData.create("Hero", "warrior")
	var ids := func(): return c.known_procs().map(func(p): return p["id"])
	check_eq(ids.call(), ["revenge"], "level 1 warrior knows Revenge")
	c.level = 6
	check(not ids.call().has("sudden_death"), "no Sudden Death without Execute")
	c.talents["w_execute"] = 1
	check(ids.call().has("sudden_death"), "Sudden Death once Execute is learned")
	var first := {"warrior": "", "paladin": "p_mending_light", "mage": "m_fireball"}
	for cid in ["warrior", "paladin", "mage"]:
		var cc := CharacterData.create("Hero", cid)
		if first[cid] != "":
			cc.talents[first[cid]] = 1   # Divine Purpose / Brain Freeze come with the heal / Fireball they empower
		check(not cc.to_fighter().procs.is_empty(), "%s has a proc with its first talent" % cid)


func test_revenge_procs_on_block() -> void:
	var p := _hero("warrior")
	p.max_hp = 100000
	p.hp = p.max_hp
	var e := _dummy()
	var eng := _engine(p, e)
	var strike := GameDB.get_db().get_skill("strike")
	var blocked := false
	for i in 60:
		eng._effect_damage(e, p, strike["effects"][0], strike, {})
		var evs := eng._flush()
		if evs.any(func(ev): return ev["type"] == "damage" and ev["blocked"]):
			blocked = true
			check(p.has_status("revenge"), "blocking grants Revenge")
			check(evs.any(func(ev): return ev["type"] == "proc" and ev["status"] == "revenge"), "proc event emitted")
			break
	check(blocked, "some hit out of 60 should be blocked")
	p.resource = 0
	check(eng.can_use(p, "heavy_blow")["ok"], "Revenge makes Heavy Blow free")
	check_eq(eng.resource_cost(p, GameDB.get_db().get_skill("heavy_blow")), 0.0, "no Rage cost")
	var events := eng.act("heavy_blow")
	check(not p.has_status("revenge"), "Revenge is consumed")
	check(events.any(func(ev): return ev["type"] == "use_skill" and ev["proc"] == "Revenge"), "use_skill names the proc")


func test_proc_damage_bonus() -> void:
	var base_total := 0
	var proc_total := 0
	for i in 2:
		var p := _hero("mage")
		p.procs = []
		var e := _dummy()
		var eng := _engine(p, e, 7)
		if i == 1:
			eng.add_status(p, "brain_freeze", 3, 0.0, p)
		eng.act("fireball")
		if i == 0:
			base_total = e.max_hp - e.hp
		else:
			proc_total = e.max_hp - e.hp
	check(proc_total > base_total * 1.25, "Brain Freeze Fireball hits harder (%d vs %d)" % [proc_total, base_total])


func test_brain_freeze_from_frostbolt() -> void:
	var p := _hero("mage")
	_always_proc(p)
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("frostbolt")
	check(p.has_status("brain_freeze"), "Frostbolt procs Brain Freeze")
	_pass_enemy_turn(eng)
	eng.advance()
	var mana := p.resource
	eng.act("fireball")
	check_near(p.resource, mana, 0.01, "Brain Freeze Fireball is free")


func test_sudden_death_and_grand_crusader() -> void:
	var w := _hero("warrior", 6)
	var e := _dummy()
	var eng := _engine(w, e)
	w.resource = 0
	check(not eng.can_use(w, "execute")["ok"], "Execute locked at full HP")
	eng.add_status(w, "sudden_death", 3, 0.0, w)
	check(eng.can_use(w, "execute")["ok"], "Sudden Death: Execute at any HP, free")

	var p := _hero("paladin", 3)
	var e2 := _dummy()
	var eng2 := _engine(p, e2)
	eng2.act("judgment")
	_pass_enemy_turn(eng2)
	eng2.advance()
	check(not eng2.can_use(p, "judgment")["ok"], "Judgment on cooldown")
	eng2.add_status(p, "grand_crusader", 3, 0.0, p)
	check(eng2.can_use(p, "judgment")["ok"], "Grand Crusader resets Judgment")


func test_divine_purpose_heals_as_three_charges() -> void:
	var p := _hero("paladin")
	var e := _dummy()
	var eng := _engine(p, e)
	p.charges = 0
	check(not eng.can_use(p, "mending_light")["ok"], "no Holy Power, no Mending Light")
	eng.add_status(p, "divine_purpose", 3, 0.0, p)
	check(eng.can_use(p, "mending_light")["ok"], "Divine Purpose allows it")
	p.hp = 20
	eng.act("mending_light")
	check_eq(p.charges, 0, "no charges spent or gained")
	check(p.hp > 20 + 3 * 10, "heals like 3 charges (hp=%d)" % p.hp)
	check(not p.has_status("divine_purpose"), "consumed")


func test_intent_announced_and_followed() -> void:
	for enemy_id in ["grey_wolf", "cult_acolyte", "burrowkin_tunnelboss", "two_knife_jory"]:
		var p := _hero("warrior", 4)
		p.stats["tide"] = 0.0  # enemy acts first
		var e := Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e1")
		var eng := BattleEngine.new([p, e], 11)
		var evs := eng.start()
		check(evs.any(func(ev): return ev["type"] == "intent" and ev["actor"] == "e1"), "%s announces an intent" % enemy_id)
		var planned := e.intent
		check(planned != "", "intent set")
		eng.advance()
		check(eng.awaiting == e, "enemy acts first")
		var acted := eng.ai_act()
		var used := acted.filter(func(ev): return ev["type"] in ["use_skill", "cast_start"])
		check(not used.is_empty() and used[0]["skill"] == planned, "%s follows its intent %s" % [enemy_id, planned])


func test_intent_is_always_usable_when_the_turn_comes() -> void:
	var db := GameDB.get_db()
	var broken: Array = []
	for enemy_id in db.enemies.keys():
		var edef: Dictionary = db.get_enemy(enemy_id)
		for cid in ["warrior", "paladin", "mage"]:
			var c := CharacterData.create("Sim", cid)
			c.level = int(edef.get("level", 1))
			var eng := BattleEngine.new([c.to_fighter(), Fighter.from_enemy(edef, 1, "e1")], 3)
			eng.start()
			var steps := 0
			while not eng.over and steps < 300:
				eng.advance()
				var a := eng.awaiting
				if a != null:
					if a.is_player:
						eng.act(AutoPilot.choose(eng, a))
					else:
						if a.intent == "" or not eng.can_use(a, a.intent)["ok"]:
							broken.append("%s/%s: %s" % [enemy_id, cid, a.intent])
						eng.ai_act()
				steps += 1
	check(broken.is_empty(), "announced intents must be usable: %s" % str(broken.slice(0, 5)))


func test_heavy_intent_for_boss_wind_up() -> void:
	var p := _hero("mage", 3)
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("burrowkin_tunnelboss"), 1, "e1")
	e.ai_rules = [{"use": "cave_in", "if": []}]
	var eng := BattleEngine.new([p, e], 1)
	var evs := eng.start()
	var intent: Array = evs.filter(func(ev): return ev["type"] == "intent")
	check(not intent.is_empty() and intent[0]["skill"] == "cave_in", "plans Cave-In")
	check(not intent.is_empty() and intent[0]["heavy"], "Cave-In is flagged heavy")


func test_interrupt_locks_out_and_counterspell_silences() -> void:
	var p := _hero("mage", 2)
	var e := _dummy({"skills": ["strike", "defend", "stone_slam", "shadow_bolt"]})
	var eng := _engine(p, e)
	eng.act("strike")
	eng.advance()
	eng.act("stone_slam")
	check(not e.casting.is_empty(), "enemy winds up")
	var cd_before := e.cooldown_left("stone_slam")
	eng.advance()
	var evs := eng.act("counterspell")
	check(e.casting.is_empty(), "Counterspell interrupts")
	check(evs.any(func(ev): return ev["type"] == "interrupted"), "interrupted event")
	check_eq(e.cooldown_left("stone_slam"), cd_before + 2, "interrupted move locked out 2 extra turns")
	check(e.has_status("silenced"), "enemy is silenced")
	var hp := p.hp
	eng.advance()
	check(eng.awaiting == e, "enemy still gets its turn")
	check(not eng.can_use(e, "shadow_bolt")["ok"], "silenced: no spells on its next turn")
	check(eng.can_use(e, "strike")["ok"], "attacks still allowed")
	eng.act("defend")
	check_eq(p.hp, hp, "the slam never lands")


func test_interrupts_without_a_cast_just_hit() -> void:
	for pair in [["warrior", "pummel"], ["paladin", "rebuke"], ["mage", "counterspell"]]:
		var p := _hero(pair[0], 2)
		p.resource = p.resource_max
		var e := _dummy()
		var eng := _engine(p, e)
		eng.act(pair[1])
		check(e.hp < e.max_hp, "%s deals a little damage" % pair[1])
		check(not e.has_status("silenced"), "no silence without an interrupt")


func test_defensive_cooldowns() -> void:
	var w := _hero("warrior", 3)
	var e := _dummy()
	var eng := _engine(w, e)
	eng.act("shield_wall")
	var hp := w.hp
	eng._apply_damage(e, w, 100, "physical", {})
	check_eq(hp - w.hp, 50, "Shield Wall halves damage")

	var pal := _hero("paladin", 3)
	var e2 := _dummy()
	var eng2 := _engine(pal, e2)
	eng2.add_status(pal, "poison", 3, 5.0, e2)
	eng2.add_status(pal, "intimidated", 2, 0.0, e2)
	eng2.act("divine_protection")
	check(not pal.has_status("poison"), "Divine Protection removes DoTs")
	check(pal.has_status("intimidated"), "but not other debuffs")
	var hp2 := pal.hp
	eng2._apply_damage(e2, pal, 100, "physical", {})
	check_eq(hp2 - pal.hp, 60, "Divine Protection: 40% less damage")

	var m := _hero("mage", 3)
	var e3 := _dummy()
	var eng3 := _engine(m, e3)
	eng3.add_status(m, "bleed", 3, 5.0, e3)
	eng3.add_status(m, "chill", 3, 0.0, e3)
	eng3.act("ice_block")
	check(m.statuses.all(func(s): return not GameDB.get_db().get_status(s["id"]).get("debuff", false)), "Ice Block clears all debuffs")
	var hp3 := m.hp
	eng3._apply_damage(e3, m, 100, "physical", {})
	check_eq(m.hp, hp3, "Ice Block: immune")


func test_dark_mend_can_be_interrupted() -> void:
	var p := _hero("paladin", 2)
	p.resource = p.resource_max
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("cult_acolyte"), 1, "e1")
	var eng := _engine(p, e)
	eng.act("strike")
	eng.advance()
	e.hp = 40
	eng.act("dark_mend")
	check(not e.casting.is_empty(), "Dark Mend is a wind-up now")
	eng.advance()
	eng.act("rebuke")
	check(e.casting.is_empty(), "Rebuke interrupts it")
	eng.advance()
	check(e.hp <= 40, "no heal lands")


func test_defend_halves_refunds_and_ripostes() -> void:
	var p := _hero("warrior")
	var e := _dummy()
	var eng := _engine(p, e)
	var rage := p.resource
	eng.act("defend")
	check(p.resource >= rage + 29.0, "Defend gives back about a third of the resource (%.0f -> %.0f)" % [rage, p.resource])
	check(p.has_status("defending") and p.has_status("riposte"), "defending and Riposte")
	eng.advance()
	eng.act("strike")
	eng.advance()
	check(eng.awaiting == p, "back to the hero")
	check(p.has_status("riposte"), "Riposte waits for the next attack")
	var mom := p.momentum
	var ehp := e.hp
	eng.act("strike")
	check(not p.has_status("riposte"), "Riposte is spent by the attack")
	check(p.momentum - mom >= 2.0 * BattleEngine.MOMENTUM_ON_HIT - 0.1, "Riposte doubles the Momentum from the hit")
	check(ehp - e.hp > 0, "the riposte lands")


func test_class_defensives_do_not_use_the_turn() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.level = 10
	var p := c.to_fighter()
	if not p.skills.has("shield_wall"):
		p.skills.append("shield_wall")
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("shield_wall")
	check(eng.awaiting == p, "after Shield Wall the warrior still acts")
	eng.advance()
	check(eng.awaiting == p, "advance waits for the hero")
	var ehp := e.hp
	eng.act("strike")
	check(e.hp < ehp, "and strikes in the same turn")
	eng.advance()
	check(eng.awaiting == e, "then the enemy")
	check(not GameDB.get_db().skills.has("hold_fast"), "Hold Fast is gone")
