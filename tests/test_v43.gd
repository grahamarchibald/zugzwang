extends TestCase
## 0.43: weapon-granted skills (12 rare/epic weapons) and saved builds (3 slots per hero).

const WEAPON_SKILLS := {
	"bandit_cutlass": "strandrecht",
	"captains_mace": "sturmglocke",
	"ironbark_blade": "eisenborke",
	"acolyte_wand": "aschenzoll",
	"magus_staff": "glutzeichen",
	"wardens_greatblade": "totenstreich",
	"wardens_lightbringer": "bannstrahl",
	"wardens_staff": "grabeshauch",
	"damenstab": "schachgebot",
	"storm_crossbow": "donnerbolzen",
	"wild_hunt_bow": "hetzpfeil",
	"irrlicht_wand": "sumpflicht",
}


func _dummy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"name": "Dummy", "level": 8, "hp": 2500, "iron": 12, "tide": 1, "flame": 10, "salt": 6,
		"armor": 30, "ward": 20, "weapon": {"damage": 10, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 10}, "skills": ["strike", "defend", "stone_slam"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1")


func _start_fight(p: Fighter, e: Fighter, seed_val: int = 43) -> BattleEngine:
	e.stats["tide"] = 0.0
	var eng := BattleEngine.new([p, e], seed_val)
	eng.start()
	eng.advance()
	return eng


func _owned_counts(c: CharacterData) -> Dictionary:
	var out: Dictionary = {}
	for raw_id: Variant in c.inventory.keys():
		var iid := String(raw_id)
		var cnt := int(c.inventory[raw_id])
		if cnt > 0:
			out[iid] = int(out.get(iid, 0)) + cnt
	for slot: String in CharacterData.SLOTS:
		var eq_id := String(c.equipped.get(slot, ""))
		if eq_id != "":
			out[eq_id] = int(out.get(eq_id, 0)) + 1
	return out


func test_twelve_weapon_skills_exist_and_common_uncommon_have_none() -> void:
	var db := GameDB.get_db()
	check_eq(WEAPON_SKILLS.size(), 12, "12 weapon skills specified")
	var seen_skills: Dictionary = {}
	for item_id: String in WEAPON_SKILLS.keys():
		var sid: String = WEAPON_SKILLS[item_id]
		var item: Dictionary = db.get_item(item_id)
		check(not item.is_empty(), "weapon %s exists" % item_id)
		check_eq(String(item.get("skill", "")), sid, "%s grants %s" % [item_id, sid])
		check(String(item.get("rarity", "")) in ["rare", "epic"], "%s is rare or epic" % item_id)
		check(not seen_skills.has(sid), "unique skill id %s" % sid)
		seen_skills[sid] = true
		var sk: Dictionary = db.get_skill(sid)
		check(not sk.is_empty(), "skill %s exists in skills.json" % sid)
		check(String(sk.get("name", "")).strip_edges() != "", "%s has a name" % sid)
		check(String(sk.get("desc", "")).strip_edges() != "", "%s has a plain-English desc" % sid)
		var cd := int(sk.get("cooldown", 0))
		check(cd >= 3 and cd <= 6, "%s cooldown (%d) is 3-6 turns" % [sid, cd])
		var glyph := SkillIcon.glyph_for(sid)
		check(glyph != "", "%s resolves an icon glyph (%s)" % [sid, glyph])
		check(SkillIcon.icon_svg(glyph) != "" or SkillIcon.TINTS.has(glyph), "%s glyph %s renders" % [sid, glyph])
	# Existing epic effects remain intact.
	for epic_id: String in ["wardens_greatblade", "wardens_lightbringer", "wardens_staff", "damenstab",
			"storm_crossbow", "wild_hunt_bow", "irrlicht_wand"]:
		var ep := db.get_item(epic_id)
		check(String(ep.get("effect", "")) != "", "%s keeps its existing effect text" % epic_id)
		check(not (ep.get("mods", []) as Array).is_empty(), "%s keeps its existing mods" % epic_id)
	# Common and uncommon weapons get none.
	for raw_id: Variant in db.items.keys():
		var iid := String(raw_id)
		if iid.contains("#"):
			continue
		var it: Dictionary = db.items[iid]
		if String(it.get("rarity", "")) in ["common", "uncommon"]:
			check_eq(String(it.get("skill", "")), "", "common/uncommon %s carries no weapon skill" % iid)


func test_weapon_skill_grant_remove_no_duplicates_and_ui_display() -> void:
	var db := GameDB.get_db()
	for item_id: String in WEAPON_SKILLS.keys():
		var sid: String = WEAPON_SKILLS[item_id]
		var item: Dictionary = db.get_item(item_id)
		var classes: Array = item.get("classes", [])
		var cid: String = String(classes[0])
		var c := CharacterData.create("Tester", cid)
		c.level = 10
		check(not c.known_skills().has(sid), "%s not known before equipping %s" % [sid, item_id])
		c.add_item(item_id, 1)
		check(c.equip(item_id), "%s equips %s" % [cid, item_id])
		check_eq(c.talent_points_spent(), 0, "%s needs no talent" % sid)
		check(c.known_skills().has(sid), "%s in known_skills() while %s equipped" % [sid, item_id])
		var f := c.to_fighter()
		check(f.action_ids().has(sid), "%s on action bar while %s equipped" % [sid, item_id])
		check_eq(c.known_skills().count(sid), 1, "%s appears once in known_skills()" % sid)
		check_eq(f.action_ids().count(sid), 1, "%s appears once in action_ids()" % sid)
		# Item summary and comparison text.
		var sk_name := String(db.get_skill(sid).get("name", ""))
		var sk_desc := String(db.get_skill(sid).get("desc", ""))
		var summary := UiKit.item_summary(item)
		check(summary.contains("Grants: " + sk_name) and summary.contains(sk_desc),
			"%s summary shows Grants: %s with desc" % [item_id, sk_name])
		# Unequipping removes it; comparing against basic gear shows Grants: <name>.
		var slot := String(item.get("slot", ""))
		check(c.unequip(slot), "unequip %s" % item_id)
		check(not c.known_skills().has(sid), "unequipping %s removes %s" % [item_id, sid])
		check(not c.to_fighter().action_ids().has(sid), "unequipping %s removes %s from action bar" % [item_id, sid])
		var cmp := Loot.compare(c, item)
		var cmp_bb := Loot.compare_bbcode(c, item)
		check(cmp.contains("+ Grants: " + sk_name) and not cmp.contains(sk_desc), "%s Loot.compare shows + Grants: name only" % item_id)
		check(cmp_bb.contains("+ Grants: " + sk_name) and not cmp_bb.contains(sk_desc), "%s Loot.compare_bbcode shows + Grants: name only" % item_id)
		# Rolled instance also grants and removes cleanly without duplicates.
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var rolled_id := c.gain_item(item_id, rng, true)
		check(c.equip(rolled_id), "equip rolled %s" % rolled_id)
		check_eq(c.known_skills().count(sid), 1, "rolled %s grants %s once" % [rolled_id, sid])
		# Abilities view marks it as coming from the weapon.
		var ab_box := CharacterViews.abilities(c)
		var found_weapon_badge := false
		var found_from_label := false
		var w_disp := String(db.get_item(rolled_id).get("name", ""))
		for lbl: Node in ab_box.find_children("*", "Label", true, false):
			var txt := String((lbl as Label).text)
			if txt == "Weapon":
				found_weapon_badge = true
			if txt == "From " + w_disp:
				found_from_label = true
		check(found_weapon_badge and found_from_label, "Abilities list marks %s as coming from %s" % [sid, w_disp])
		ab_box.free()
	# No duplicate even if two slots carry the same skill id.
	var probe := CharacterData.create("Dup", "warrior")
	probe.level = 10
	db.items["__dup_test_ring"] = {"id": "__dup_test_ring", "name": "Test Ring", "slot": "trinket", "type": "trinket",
		"rarity": "rare", "level": 1, "classes": [], "stats": {}, "skill": "strandrecht"}
	probe.add_item("bandit_cutlass", 1)
	probe.add_item("__dup_test_ring", 1)
	check(probe.equip("bandit_cutlass") and probe.equip("__dup_test_ring"), "equip two items with same skill")
	check_eq(probe.known_skills().count("strandrecht"), 1, "never twice in known_skills()")
	check_eq(probe.to_fighter().action_ids().count("strandrecht"), 1, "never twice on action bar")
	check_eq(probe.skill_schedule().filter(func(e: Dictionary) -> bool: return e["id"] == "strandrecht").size(), 1,
		"never twice in skill_schedule()")
	db.items.erase("__dup_test_ring")


func test_every_allowed_class_can_use_each_weapon_skill_and_effects_match_text() -> void:
	var db := GameDB.get_db()
	for item_id: String in WEAPON_SKILLS.keys():
		var sid: String = WEAPON_SKILLS[item_id]
		var item: Dictionary = db.get_item(item_id)
		var holders: Array[Array] = []   # [class_id, spec_id]
		for cls_var: Variant in item.get("classes", []):
			holders.append([String(cls_var), ""])
		for sp_var: Variant in item.get("also_specs", []):
			var sp_id := String(sp_var)
			var sp_cls := String(db.get_spec(sp_id).get("class", ""))
			holders.append([sp_cls, sp_id])
		check(not holders.is_empty(), "%s has at least one allowed class" % item_id)
		for pair: Array in holders:
			var cid := String(pair[0])
			var sp_id := String(pair[1])
			var c := CharacterData.create("Holder", cid)
			c.level = 10
			c.auto_allocate()
			if sp_id != "":
				check(c.choose_spec(sp_id), "%s chooses spec %s" % [cid, sp_id])
			c.add_item(item_id, 1)
			check(c.equip(item_id), "%s (%s) can equip %s" % [cid, sp_id, item_id])
			var p := c.to_fighter()
			# Fill natural combat pools (Rage, Momentum) within the fighter's own maximums to verify cost compatibility.
			p.resource = p.resource_max
			if p.uses_momentum:
				p.momentum = 60.0
			var e := _dummy()
			var eng := _start_fight(p, e, 101)
			var chk := eng.can_use(p, sid)
			check(bool(chk["ok"]), "%s (%s) can use %s from %s (%s)" % [cid, sp_id, sid, item_id, String(chk["reason"])])
			_verify_skill_behavior(cid, sp_id, item_id, sid)
	# Enemy AI and Duel Hall opponents holding weapon-skill items fight cleanly without errors.
	var bauer_id := String((DuelHall.tier(0)["challengers"] as Array)[0])
	var turm_id := String((DuelHall.tier(3)["challengers"] as Array)[0])
	for sp_key: String in ["shieldwall", "hospitaller", "frost", "rootwitch"]:
		var cls := String(db.get_spec_variant(sp_key)["class"])
		var hero := Playtest.build(cls, 10, sp_key, "shop", "auto", "normal", 0)
		var res0 := DuelHall.quick_duel(hero, {"kind": "ladder", "id": bauer_id}, 1, 500)
		check_eq(int(res0["runs"]), 1, "Duel Hall Bauer fight completes cleanly (%s vs %s)" % [sp_key, bauer_id])
		var res3 := DuelHall.quick_duel(hero, {"kind": "ladder", "id": turm_id}, 1, 600)
		check_eq(int(res3["runs"]), 1, "Duel Hall Turm fight completes cleanly with shop weapon skills (%s vs %s)" % [sp_key, turm_id])
	var foe := _dummy({"skills": ["strike", "strandrecht", "sturmglocke", "bannstrahl", "donnerbolzen"]})
	var hero_f := Playtest.build("warrior", 8, "shieldwall", "shop").to_fighter()
	var eng_ai := BattleEngine.new([hero_f, foe], 77)
	eng_ai.start()
	for _step: int in 20:
		if eng_ai.over:
			break
		eng_ai.advance()
		if eng_ai.awaiting != null:
			if eng_ai.awaiting.is_player:
				eng_ai.act(AutoPilot.choose(eng_ai, eng_ai.awaiting))
			else:
				eng_ai.ai_act()
	check(foe.turns_taken >= 2, "EnemyAI cleanly handles weapon skills on an enemy fighter")


func _verify_skill_behavior(cid: String, sp_id: String, item_id: String, sid: String) -> void:
	var c := CharacterData.create("Actor", cid)
	c.level = 10
	c.auto_allocate()
	if sp_id != "":
		c.choose_spec(sp_id)
	c.add_item(item_id, 1)
	c.equip(item_id)
	var p := c.to_fighter()
	p.resource = p.resource_max
	if p.uses_momentum:
		p.momentum = 60.0
	var e := _dummy()
	var eng := _start_fight(p, e, 202)
	match sid:
		"strandrecht":
			eng.act(sid)
			check(e.hp < e.max_hp, "strandrecht deals damage")
			check(e.has_status("sundered") and e.has_status("bleed"), "strandrecht applies sundered and bleed")
		"sturmglocke":
			eng.act(sid)
			var plain_loss := e.max_hp - e.hp
			check(plain_loss > 0 and not e.has_status("dazzled"), "sturmglocke hits without dazzle when not casting")
			var p2 := c.to_fighter()
			var e2 := _dummy()
			var eng2 := _start_fight(p2, e2, 202)
			e2.casting = {"skill": "stone_slam", "target": p2.id, "ctx": {}}
			eng2.act(sid)
			check(e2.casting.is_empty() and e2.cooldown_left("stone_slam") >= 2, "sturmglocke interrupts with 2t lockout")
			check(e2.has_status("dazzled"), "sturmglocke dazzles when catching a wind-up")
			check(e2.max_hp - e2.hp > plain_loss, "sturmglocke hits harder when catching a wind-up")
		"eisenborke":
			eng.act(sid)
			check(e.hp < e.max_hp, "eisenborke deals weapon damage")
			check(p.has_status("bark_skin") and p.has_status("riposte"), "eisenborke grants bark_skin and riposte")
		"aschenzoll":
			p.resource = 20.0
			eng.act(sid)
			check(p.hp < p.max_hp, "aschenzoll pays HP")
			check(e.hp < e.max_hp, "aschenzoll deals magic damage")
			check_near(p.resource, 45.0, 0.1, "aschenzoll restores 25 Mana")
		"glutzeichen":
			eng.act(sid)
			check(e.hp < e.max_hp, "glutzeichen deals magic damage")
			check(e.has_status("burn") and e.has_status("judged"), "glutzeichen applies burn and judged")
		"totenstreich":
			eng.add_status(e, "bleed", 3, 4.0, p)
			var evs := eng.act(sid)
			check(p.hp < p.max_hp, "totenstreich pays 7% max HP")
			var hits := evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "damage" and ev.get("target", "") == e.id)
			check(not hits.is_empty() and bool(hits[0].get("crit", false)), "totenstreich always crits vs bleeding foe")
		"bannstrahl":
			p.momentum = 30.0
			check(not bool(eng.can_use(p, sid)["ok"]), "bannstrahl requires 35 Momentum")
			p.momentum = 60.0
			eng.add_status(p, "burn", 3, 5.0, e)
			var charges_before := p.charges
			eng.act(sid)
			check(p.momentum < 40.0, "bannstrahl spends 35 Momentum before hit gain (got %.1f)" % p.momentum)
			check(e.hp < e.max_hp, "bannstrahl deals holy damage")
			check(not p.has_status("burn"), "bannstrahl cleanses DoTs")
			check_eq(p.charges, charges_before + 1, "bannstrahl grants 1 Holy Power")
		"grabeshauch":
			p.hp = int(p.max_hp * 0.5)
			var hp_before := p.hp
			eng.act(sid)
			check(e.has_status("poison"), "grabeshauch poisons target")
			check(e.hp < e.max_hp and p.hp > hp_before, "grabeshauch deals damage and heals caster")
			var e_one := _dummy()
			eng.add_status(e_one, "poison", 3, 4.0, p)
			var e_three := _dummy()
			eng.add_status(e_three, "poison", 3, 4.0, p)
			eng.add_status(e_three, "burn", 3, 4.0, p)
			eng.add_status(e_three, "bleed", 3, 4.0, p)
			var base_eff: Dictionary = GameDB.get_db().get_skill(sid)["effects"][1]
			var one_dot := eng._raw_damage(p, base_eff, GameDB.get_db().get_skill(sid), {}, e_one)
			var three_dots := eng._raw_damage(p, base_eff, GameDB.get_db().get_skill(sid), {}, e_three)
			check(three_dots > one_dot * 1.4, "grabeshauch scales with DoT count (%.1f vs %.1f)" % [three_dots, one_dot])
		"schachgebot":
			p.momentum = 35.0
			check(not bool(eng.can_use(p, sid)["ok"]), "schachgebot requires 40 Momentum")
			p.momentum = 60.0
			e.casting = {"skill": "stone_slam", "target": p.id, "ctx": {}}
			eng.act(sid)
			check(p.momentum < 36.0, "schachgebot spends 40 Momentum before hit gain (got %.1f)" % p.momentum)
			check(e.casting.is_empty() and e.has_status("silenced"), "schachgebot interrupts and silences")
			check(p.has_status("sidestep"), "schachgebot grants sidestep")
		"donnerbolzen":
			var shots_before := p.shots
			e.casting = {"skill": "stone_slam", "target": p.id, "ctx": {}}
			eng.act(sid)
			check_eq(p.shots, shots_before - 1, "donnerbolzen spends 1 Shot")
			check(e.casting.is_empty() and e.has_status("sundered"), "donnerbolzen interrupts and sunders")
		"hetzpfeil":
			var shots_before := p.shots
			eng.act(sid)
			check_eq(p.shots, shots_before - 1, "hetzpfeil spends 1 Shot")
			check(e.has_status("bleed") and e.has_status("hamstrung") and e.has_status("judged"),
				"hetzpfeil applies bow bleed, hamstrung and judged")
		"sumpflicht":
			var shots_before := p.shots
			eng.act(sid)
			check_eq(p.shots, shots_before - 1, "sumpflicht spends 1 Shot")
			check(e.has_status("burn") and e.has_status("dazzled"), "sumpflicht applies wisp burn and dazzled")
			check_eq(int(e.get_status("chill").get("stacks", 0)), 2, "sumpflicht applies 2 stacks of chill")


func test_worst_case_action_bar_hotkeys_and_fit() -> void:
	# Level 10 Mage with all 7 tree abilities + 4 spec abilities + main_hand skill + ranged skill = 19 buttons.
	var c := CharacterData.create("Archmage", "mage")
	c.level = 10
	check(c.choose_spec("frost"), "choose frost")
	for nid: String in ["m_frost_barrier", "m_fireball", "m_fire_blast", "m_counterspell",
			"m_ice_block", "m_evocation", "m_arcane_missiles"]:
		check(c.learn_talent(nid), "learn " + nid)
	check(c.pick_spec_option(6, "fr_frozen_orb"), "row 6 skill")
	check(c.pick_spec_option(8, "fr_glacial"), "row 8 skill")
	check(c.pick_spec_option(10, "fr_ absolute_zero".replace(" ", "") if GameDB.get_db().get_spec("frost")["rows"][2]["options"][0]["id"] == "fr_absolute_zero" else String(GameDB.get_db().get_spec("frost")["rows"][2]["options"][0]["id"])), "row 10 capstone")
	c.add_item("wardens_staff", 1)
	c.add_item("irrlicht_wand", 1)
	check(c.equip("wardens_staff") and c.equip("irrlicht_wand"), "equip both skill weapons")
	var actions := c.to_fighter().action_ids()
	check_eq(actions.size(), 19, "worst-case action bar has 19 actions")
	var battle_script: Script = load("res://scripts/ui/battle.gd")
	var hotkeys: Array = battle_script.get("HOTKEYS")
	var labels: Array = battle_script.get("HOTKEY_LABELS")
	check(hotkeys.size() >= actions.size() and labels.size() >= actions.size(),
		"every button in worst case has a hotkey (%d >= %d)" % [hotkeys.size(), actions.size()])
	var cols := maxi(5, ceili((actions.size() - 1) / 2.0))
	var gap := 5 if cols >= 9 else 6
	var slot_px := 80 if cols <= 8 else clampi(floori((852.0 - cols * gap) / float(cols + 2)), 60, 80)
	var total_bar_w := 24 + 16 + 220 + (slot_px * 2 + gap) + (cols * slot_px + (cols - 1) * gap) + 132 + 36
	check(total_bar_w <= 1280, "19-button action bar width (%d px) fits inside 1280x720" % total_bar_w)


func test_saved_build_round_trip_validation_and_vitals_clamping() -> void:
	var c := CharacterData.create("Hilda", "warrior")
	c.level = 8
	c.credits = 250
	c.quests_done = ["q_cellar", "q_wolves"]
	check(c.choose_spec("shieldwall"), "choose shieldwall")
	c.add_item("linden_shield", 1)
	c.add_item("bandit_cutlass", 1)
	c.add_item("ironbark_blade", 1)
	c.add_item("golem_core", 1)
	c.add_item("wolf_fang_charm", 1)
	check(c.equip("bandit_cutlass") and c.equip("linden_shield") and c.equip("golem_core"), "equip build 1 gear")
	for _i: int in 6:
		c.allocate_stat("salt")
	for _i: int in 4:
		c.allocate_stat("iron")
	check(c.learn_talent("w_shield_wall") and c.learn_talent("w_toughness") and c.learn_talent("w_toughness"), "bulwark talents")
	check(c.pick_spec_option(6, "sw_stout"), "row 6 stout heart")
	check_eq(c.default_build_name(0), "Bulwark", "default name comes from identity()")
	check(c.save_build(0), "save build 0")
	var slot0 := c.build_slot(0)
	check_eq(String(slot0.get("name", "")), "Bulwark", "stored default name")
	# Build stores only name, talents, spec_picks, stat_alloc, equipped.
	for forbidden: String in ["spec_id", "credits", "level", "quests_done", "inventory"]:
		check(not slot0.has(forbidden), "build never stores %s" % forbidden)

	# Pay first reset, create a second distinct build at lower max HP, save in slot 1, rename and clear slot 2.
	check_eq(c.pay_talent_reset(), "", "first reset free")
	c.reset_stats()
	for _i: int in 10:
		c.allocate_stat("iron")
	check(c.learn_talent("w_charge") and c.learn_talent("w_pummel"), "warlord talents")
	check(c.pick_spec_option(6, "sw_iron_rim"), "row 6 iron rim")
	check(c.equip("ironbark_blade") and c.equip("wolf_fang_charm"), "equip build 2 gear")
	check(c.save_build(1, "Road Blade"), "save build 1")
	check(c.save_build(2, "Temp") and c.rename_build(2, "Renamed") and String(c.build_slot(2)["name"]) == "Renamed", "rename works")
	check(c.clear_build(2) and c.is_build_empty(2), "clear works")

	# Persist through SaveSystem and mutate level, credits, quests and bag.
	var path := "user://test_v43_builds.json"
	check(SaveSystem.save(c, path), "save to disk")
	var loaded := SaveSystem.load_character(path)
	SaveSystem.delete_save(path)
	check(loaded != null, "load from disk")
	check_eq(String(loaded.build_slot(0).get("name", "")), "Bulwark", "slot 0 persisted")
	check_eq(String(loaded.build_slot(1).get("name", "")), "Road Blade", "slot 1 persisted")
	check(loaded.is_build_empty(2), "slot 2 empty persisted")

	loaded.level = 10   # +2 talent points and +6 stat points gained since saving!
	loaded.credits = 999
	loaded.quests_done.append("q_copper")
	loaded.add_item("health_potion", 4)
	var bag_snapshot := loaded.inventory.duplicate()

	# Vitals clamping: start at full HP on lower-HP build 1, swap to higher-HP build 0 -> HP must NOT refill to new max!
	loaded.restore()
	var low_max_hp := int(loaded.final_stats()["max_hp"])
	var res0 := loaded.load_build(0)
	check(bool(res0["ok"]), "load slot 0 ok: " + String(res0["reason"]))
	var high_max_hp := int(loaded.final_stats()["max_hp"])
	check(high_max_hp > low_max_hp, "build 0 has higher max HP (%d > %d)" % [high_max_hp, low_max_hp])
	check_near(loaded.hp_frac * high_max_hp, float(low_max_hp), 1.0, "swapping to higher max HP does not refill HP")
	# Refill to high_max_hp, swap down to low_max_hp (clamps to low_max_hp), then back to high_max_hp (stays at low_max_hp).
	loaded.restore()
	check(bool(loaded.load_build(1)["ok"]), "load slot 1 ok")
	check_near(loaded.hp_frac * float(int(loaded.final_stats()["max_hp"])), float(low_max_hp), 1.0, "clamped to lower max HP")
	check(bool(loaded.load_build(0)["ok"]), "reload slot 0 ok")
	check_near(loaded.hp_frac * high_max_hp, float(low_max_hp), 1.0, "swapping low -> high never heals")

	# Points gained since saving stay unspent; credits, level, spec and quests stay untouched.
	check_eq(loaded.level, 10, "level unchanged by load_build")
	check_eq(loaded.credits, 999, "credits unchanged by load_build")
	check_eq(loaded.spec_id, "shieldwall", "spec unchanged by load_build")
	check(loaded.quests_done.has("q_copper"), "quests unchanged by load_build")
	check_eq(loaded.inventory.get("health_potion", 0), bag_snapshot["health_potion"], "potions untouched")
	check_eq(loaded.talent_points_unspent(), loaded.talent_points_total() - 3, "talent points gained since saving stay unspent")
	check_eq(loaded.stat_points_unspent(), loaded.stat_points_total() - 10, "stat points gained since saving stay unspent")

	# Mana clamping check on a Mage.
	var m := CharacterData.create("Mira", "mage")
	m.level = 6
	m.add_item("novice_tome", 1)   # +20 Max Mana
	m.save_build(0, "No Tome")
	check(m.equip("novice_tome"), "equip tome")
	m.save_build(1, "With Tome")
	m.restore()   # 170 / 170 Mana
	check(bool(m.load_build(0)["ok"]), "swap to 150 max mana")
	check(bool(m.load_build(1)["ok"]), "swap back to 170 max mana")
	check_near(m.mana_frac * float(m.final_stats()["resource_max"]), 150.0, 0.5, "mana clamped and never refilled by swapping")

	# Missing gear is listed and current piece in that slot stays.
	loaded.unequip("trinket")
	loaded.drop_item("golem_core", 1)
	check(loaded.equip("wolf_fang_charm"), "wear wolf_fang_charm")
	var miss_res := loaded.load_build(0)   # wanted golem_core
	check(bool(miss_res["ok"]), "load succeeds even when a gear piece is missing")
	check((miss_res["missing_gear"] as Array).has("Humming Golem Core"), "lists missing Humming Golem Core")
	check_eq(String(loaded.equipped["trinket"]), "wolf_fang_charm", "current piece in that slot stays")

	# All-or-nothing refusal when spec no longer matches or tree changed.
	var fm := CharacterData.create("Elsa", "mage")
	fm.level = 8
	fm.choose_spec("frost")
	fm.learn_talent("m_frost_barrier")
	fm.pick_spec_option(6, "fr_frozen_orb")
	fm.save_build(0, "Holle")
	fm.choose_spec("hearthfire")
	fm.pick_spec_option(6, "hf_ignite")
	var snap_tal := fm.talents.duplicate()
	var snap_picks := fm.spec_picks.duplicate()
	var bad_spec := fm.load_build(0)
	check(not bool(bad_spec["ok"]) and String(bad_spec["reason"]) != "", "refuses build from other spec with plain reason")
	check_eq(fm.talents, snap_tal, "talents untouched on failed load")
	check_eq(fm.spec_picks, snap_picks, "spec picks untouched on failed load")

	fm.saved_builds[1] = {"name": "Old Tree", "talents": {"m_removed_node": 1}, "spec_picks": {}, "stat_alloc": {}, "equipped": {}}
	var bad_tree := fm.load_build(1)
	check(not bool(bad_tree["ok"]) and String(bad_tree["reason"]).to_lower().contains("tree"), "refuses changed tree node")
	check_eq(fm.talents, snap_tal, "nothing changed on invalid tree")


func test_no_item_lost_or_duplicated_over_many_random_swaps() -> void:
	var c := CharacterData.create("Swapper", "warrior")
	c.level = 10
	c.choose_spec("berserker")
	c.bag_slots = 16
	c.inventory.clear()
	for slot: String in CharacterData.SLOTS:
		c.equipped[slot] = ""
	var rng := RandomNumberGenerator.new()
	rng.seed = 43043
	var gear_pool: Array[String] = [
		"worn_longsword", "bandit_cutlass", "captains_mace", "ironbark_blade", "bearded_axe",
		"wooden_shield", "iron_shield", "lindwurm_scale",
		"shepherds_sling", "storm_crossbow", "wild_hunt_bow",
		"gravewatch_helm", "kupfer_spaulders", "golemstone_plate", "adventurers_cloak", "wolf_fang_charm",
	]
	for gid: String in gear_pool:
		c.add_item(gid, 1)
	var rolled_sword := c.gain_item("wardens_greatblade", rng, true)
	gear_pool.append(rolled_sword)
	# Put starting gear on so everything fits within 16 bag slots, then top up fillers to test full-bag swaps too.
	c.equip("bandit_cutlass")
	c.equip("wooden_shield")
	c.equip("shepherds_sling")
	c.equip("gravewatch_helm")
	c.equip("kupfer_spaulders")
	c.equip("golemstone_plate")
	c.equip("adventurers_cloak")
	c.equip("wolf_fang_charm")
	for _fill: int in 64:
		if c.bag_free() <= 0:
			break
		c.add_item("knotted_club", 1)
	var expected := _owned_counts(c)

	for step: int in 220:
		var action := rng.randi_range(0, 4)
		if action == 0:
			# Try equipping a random item currently in the bag (respecting equip_check bag room).
			var bag_ids: Array = c.inventory.keys()
			if not bag_ids.is_empty():
				var pick_id := String(bag_ids[rng.randi_range(0, bag_ids.size() - 1)])
				if bool(c.equip_check(pick_id)["ok"]):
					c.equip(pick_id)
		elif action == 1:
			# Try unequipping a random slot if bag has room.
			var sl := String(CharacterData.SLOTS[rng.randi_range(0, CharacterData.SLOTS.size() - 1)])
			if bool(c.can_unequip(sl)["ok"]):
				c.unequip(sl)
		elif action == 2:
			c.save_build(rng.randi_range(0, 2))
		elif action == 3:
			c.load_build(rng.randi_range(0, 2))
		else:
			# Free 1-2 clubs or fill bag back to full, updating `expected` intentionally.
			if c.bag_free() == 0 and int(c.inventory.get("knotted_club", 0)) > 0:
				c.drop_item("knotted_club", 1)
				expected["knotted_club"] = int(expected["knotted_club"]) - 1
				if int(expected["knotted_club"]) <= 0:
					expected.erase("knotted_club")
			elif c.bag_free() > 0:
				c.add_item("knotted_club", 1)
				expected["knotted_club"] = int(expected.get("knotted_club", 0)) + 1

		check_eq(_owned_counts(c), expected, "step %d: exact item conservation" % step)
		check(c.bag_used() <= c.bag_slots, "step %d: bag never overflows (%d/%d)" % [step, c.bag_used(), c.bag_slots])
		var mh_two := bool(GameDB.get_db().get_item(String(c.equipped["main_hand"])).get("two_handed", false))
		check(not (mh_two and String(c.equipped["off_hand"]) != ""), "step %d: 2H weapon never paired with off-hand" % step)


func test_loading_refused_in_battle_dungeon_and_duel() -> void:
	var c := CharacterData.create("gerd", "warrior")
	c.level = 6
	c.learn_talent("w_shield_wall")
	c.save_build(0, "Tank")
	c.pay_talent_reset()
	c.learn_talent("w_pummel")
	var before := c.talents.duplicate()

	for mode: String in ["in_battle", "in_dungeon", "in_duel"]:
		var res := c.load_build(0, {mode: true})
		check(not bool(res["ok"]), "load_build refused when %s" % mode)
		check(String(res["reason"]) != "", "refusal for %s gives plain-English reason" % mode)
		check_eq(c.talents, before, "talents unchanged when refused (%s)" % mode)

	# Also check live Game autoload dungeon/duel detection if present in SceneTree.
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root.get_node_or_null("Game") != null:
		var game_node: Node = (loop as SceneTree).root.get_node("Game")
		var prev_char: Variant = game_node.get("character")
		var prev_dg: Variant = game_node.get("dungeon")
		var prev_dl: Variant = game_node.get("duel")
		game_node.set("character", c)
		game_node.set("dungeon", {"id": "deep_kupferberg", "room": 1})
		check(not bool(c.load_build(0)["ok"]), "Game.dungeon blocks load_build automatically")
		var real_duellist := String((DuelHall.tier(0)["challengers"] as Array)[0])
		game_node.set("dungeon", {})
		game_node.set("duel", {"kind": "ladder", "id": real_duellist})
		check(not bool(c.load_build(0)["ok"]), "Game.duel blocks load_build automatically")
		game_node.set("character", prev_char)
		game_node.set("dungeon", prev_dg)
		game_node.set("duel", prev_dl)


func test_talent_reset_cost_cannot_be_bypassed() -> void:
	var c := CharacterData.create("Konrad", "warrior")
	c.level = 6   # 3 talent points
	c.credits = 0
	# Attempt 1: save an empty-talent build before spending points, spend points, load empty build, try to pick new talents.
	check(c.save_build(0, "Blank"), "save blank build")
	check(c.learn_talent("w_shield_wall") and c.learn_talent("w_toughness"), "spend initial talents")
	check(c.save_build(1, "Wall"), "save Wall")
	check(bool(c.load_build(0)["ok"]), "load blank build")
	check(not c.learn_talent("w_rend"), "cannot use blank build to branch new talents without resetting")
	check(c.has_talents_to_reset(), "reset is still required")

	# Use the 1st (free) reset legitimately to build a second build; now talent_resets == 1 and next reset costs 36 credits.
	check_eq(c.pay_talent_reset(), "", "consume the one free reset")
	check_eq(c.talent_resets, 1, "talent_resets incremented to 1")
	check(c.learn_talent("w_charge") and c.learn_talent("w_pummel"), "spend second build talents")
	check(c.save_build(2, "Warlord"), "save Warlord")
	check_eq(c.talent_reset_cost(), 36, "next manual reset costs 36 credits")
	check(c.pay_talent_reset() != "", "cannot pay 36-credit reset with 0 credits")

	# Swapping between already-saved Wall and Warlord is free even with 0 credits!
	check(bool(c.load_build(1)["ok"]) and c.known_skills().has("shield_wall"), "swap to Wall is free")
	check(bool(c.load_build(2)["ok"]) and c.known_skills().has("pummel"), "swap to Warlord is free")
	check_eq(c.talent_reset_cost(), 36, "swapping saved builds does not erase reset cost")

	# Attempt 2: load Blank (0 talents) with 0 credits — still cannot learn a 3rd talent path (w_rend) or pay 0 to reset!
	check(bool(c.load_build(0)["ok"]), "load Blank")
	check(not c.learn_talent("w_rend"), "still cannot learn w_rend without paying the 36-credit reset")
	check_eq(c.talent_reset_cost(), 36, "reset cost is still 36 even while wearing Blank")
	check(c.pay_talent_reset() != "", "still blocked with 0 credits")

	# Attempt 3: level up (+1 point), spend it on Warlord (w_battle_shout), then reload older 2-pt Warlord snapshot to re-spend on w_rend!
	check(bool(c.load_build(2)["ok"]), "back on Warlord")
	c.level = 7   # +1 new talent point (4 total)
	check(c.learn_talent("w_battle_shout"), "spend newly gained level-up point on Warlord")
	check(bool(c.load_build(2)["ok"]), "reload 2-point Warlord snapshot")
	check(not c.learn_talent("w_rend"), "cannot re-spend already-committed level-up point on a different talent for free")
	check(c.learn_talent("w_battle_shout"), "can re-apply the committed w_battle_shout rank")

	# Once credits are earned and paid, resetting works as today.
	c.credits = 50
	var cost := c.talent_reset_cost()
	check(cost > 0 and c.pay_talent_reset() == "", "paying reset cost succeeds")
	check_eq(c.credits, 50 - cost, "exact reset cost deducted")
	check(c.learn_talent("w_rend"), "new talent path open after paying reset")


func test_old_save_loads_unchanged_with_three_empty_build_slots() -> void:
	var c := CharacterData.create("OldHero", "paladin")
	c.level = 6
	c.credits = 140
	c.learn_talent("p_judgment")
	c.add_item("captains_mace", 1)
	c.equip("captains_mace")
	var old_dict := c.to_dict()
	old_dict["version"] = 14
	old_dict.erase("saved_builds")
	old_dict.erase("paid_trees")
	var loaded := CharacterData.from_dict(old_dict)
	check_eq(loaded.char_name, "OldHero", "old save name intact")
	check_eq(loaded.level, 6, "old save level intact")
	check_eq(loaded.credits, 140, "old save credits intact")
	check_eq(loaded.talent_rank("p_judgment"), 1, "old save talents intact")
	check(loaded.known_skills().has("sturmglocke"), "equipped weapon skill active on old save")
	for i: int in CharacterData.BUILD_SLOTS:
		check(loaded.is_build_empty(i), "old save slot %d starts empty" % i)
	# Also ensure v43_shots.gd compiles cleanly.
	var shots_script: Script = load("res://tests/v43_shots.gd")
	check(shots_script != null, "v43_shots.gd compiles cleanly")


func test_missing_fighter_rejected_immediately() -> void:
	var hero := Playtest.build("warrior", 6, "shieldwall", "story", "auto", "normal", 0)
	var hero_f := hero.to_fighter()
	var eng := BattleEngine.new([hero_f, null], 1)
	var evs := eng.start()
	check(eng.over, "BattleEngine.start ends battle at once when a fighter is null")
	check(eng.awaiting == null, "BattleEngine.start leaves awaiting null on missing fighter")
	check_eq(eng.winner_team, -1, "winner_team is -1 on aborted battle")
	check(evs.size() == 1 and String(evs[0].get("error", "")) != "", "BattleEngine.start returns one clear error event")
	check(eng.advance().is_empty() and eng.over, "BattleEngine.advance does not loop after rejected start")

	var bad_duel := DuelHall.quick_duel(hero, {"kind": "ladder", "id": "no_such_duellist"}, 3, 500)
	check_eq(int(bad_duel.get("runs", -1)), 0, "quick_duel stops immediately on unknown duellist")
	check_eq(int(bad_duel.get("wins", -1)), 0, "quick_duel records 0 wins on unknown duellist")
	check(String(bad_duel.get("error", "")) != "", "quick_duel reports error on unknown duellist")
