class_name Playtest
extends RefCounted
## Playtest mode (F9 on the title screen; for the developer, not the story): builds a hero of any class, level,
## specialisation, gear and talents, and runs quick automatic fights. Playtest heroes are saved in their own file and
## never touch the three character slots. tests/sim_balance.gd uses the same story-gear builder.

const SAVE_PATH := "user://playtest.json"
## Only when the game runs from the project. In the download F9 does nothing: the arena would give every foe away (0.73.3).
static func available() -> bool:
	return not OS.has_feature("template")


const GEAR := ["start", "story", "shop"]
const GEAR_NAMES := {"start": "Starting clothes", "story": "Story gear for the level", "shop": "Best in the shops"}


## Every story battle in order: [{enemy, level, quest}].
static func story_battles() -> Array:
	var out: Array = []
	for q in GameDB.get_db().quests:
		for st in q["steps"]:
			if st["type"] == "battle":
				out.append({"enemy": st["enemy"], "level": int(st["level"]), "quest": q["id"]})
	return out


## Where a hero of `level` would be in the story: the index of the last story battle at or below that level.
static func story_index_for(level: int) -> int:
	var battles := story_battles()
	var idx := 0
	for i in battles.size():
		if int(battles[i]["level"]) <= level:
			idx = i
	return idx


## Quests finished before story battle `battle_index` (its own quest not included).
static func quests_before(battle_index: int) -> Array:
	var battles := story_battles()
	var done := {}
	for j in battle_index:
		done[battles[j]["quest"]] = true
	for q in GameDB.get_db().quests:
		if q["id"] == battles[battle_index]["quest"]:
			break
		done[q["id"]] = true
	return done.keys()


## Gives the hero what the story would have handed out before battle `battle_index`: drops for the class from the
## earlier fights and every earlier quest reward, wearing the latest of each.
static func give_story_gear(c: CharacterData, battle_index: int) -> void:
	var db := GameDB.get_db()
	var battles := story_battles()
	var loot: Array = []
	for j in battle_index:
		for l in db.get_enemy(battles[j]["enemy"]).get("loot", []):
			if not l.has("class") or l["class"] == c.class_id:
				loot.append(l["item"])
	var before := quests_before(battle_index)
	for q in db.quests:
		if before.has(q["id"]):
			loot.append_array(q["steps"][-1].get("items", []))
			loot.append_array(q["steps"][-1].get("class_items", {}).get(c.class_id, []))
	for item_id in loot:
		if db.get_item(item_id).get("slot", "") == "consumable":
			continue
		c.add_item(item_id)
		if c.can_equip(item_id)["ok"]:
			c.equip(item_id)   # later drops are better, so the last one wins


## The best shop item for each slot that the hero can use at their level (by price, which follows rarity and level).
static func give_shop_gear(c: CharacterData) -> void:
	var db := GameDB.get_db()
	var ids: Array = []
	for id in db.items:
		var item: Dictionary = db.items[id]
		if String(item.get("shop", "")) == "" or String(id).contains("#") or item.get("slot", "") == "consumable":
			continue
		if int(item.get("level", 1)) <= c.level:
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return Loot.value(db.get_item(a)) < Loot.value(db.get_item(b)))
	for id: String in ids:
		if c.can_equip(id)["ok"]:
			c.add_item(id)
			c.equip(id)


## A playtest hero. `spec_id` applies from level 5 (with its kit; rows take `pick`), `gear` is one of GEAR, `talents`
## "auto" spends every point the way the balance AutoPilot does ("none" leaves them to spend by hand). The story is
## moved on to where that level would be (quests done, every place on the map known).
static func build(class_id: String, level: int, spec_id: String = "", gear: String = "story", talents: String = "auto",
		difficulty: String = Difficulty.DEFAULT, pick: int = 0) -> CharacterData:
	var c := CharacterData.create("Tester", class_id)
	c.level = clampi(level, 1, CharacterData.MAX_LEVEL)
	c.difficulty = difficulty
	c.auto_allocate()
	var idx := story_index_for(c.level)
	for q in quests_before(idx):
		if not c.quests_done.has(q):
			c.quests_done.append(q)
	if class_id != CharacterData.WANDERER and not c.quests_done.has(CharacterData.PATH_QUEST):
		c.quests_done.append(CharacterData.PATH_QUEST)
	for sid in GameDB.get_db().maps:
		c.visit(sid)
	match gear:
		"story":
			give_story_gear(c, idx)
		"shop":
			give_shop_gear(c)
	if spec_id != "" and c.level >= CharacterData.SPEC_LEVEL and c.choose_spec(spec_id):
		var kit: String = c.spec_def()["kit"]
		c.add_item(kit)
		c.equip(kit)
		for r in c.spec_rows():
			c.pick_spec_option(r["level"], r["options"][clampi(pick, 0, r["options"].size() - 1)]["id"])
	if talents == "auto":
		AutoPilot.spend_talents(c)
	# Keep the bag sensible: one of each thing the hero's class could use, nothing for other classes.
	for id: String in c.inventory.keys():
		var cls: Array = GameDB.get_db().get_item(id).get("classes", [])
		if not cls.is_empty() and not cls.has(c.class_id):
			c.inventory.erase(id)
		else:
			c.inventory[id] = 1
	c.inventory["health_potion"] = maxi(int(c.inventory.get("health_potion", 0)), 5)
	c.credits = 500
	c.bag_slots = 28   # a playtest hero carries the biggest bag
	c.map_id = "mb_square"
	c.map_pos = Vector2(600, 730)
	return c


## `runs` automatic fights (the balance AutoPilot plays the hero) against `enemy_id` at `enemy_level` on `difficulty`,
## each from full health: {"wins", "runs", "rounds", "hp_left", "potions"} (averages; hp_left over the wins).
static func quick_sim(c: CharacterData, enemy_id: String, enemy_level: int, difficulty: String, runs: int = 20, seed_base: int = 1000) -> Dictionary:
	var db := GameDB.get_db()
	var wins := 0
	var rounds := 0
	var hp_left := 0.0
	var potions := 0
	var keep := Vector2(c.hp_frac, c.mana_frac)
	c.hp_frac = 1.0
	c.mana_frac = 1.0
	for r in runs:
		var p := c.to_fighter()
		var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", enemy_level)
		Difficulty.apply(e, difficulty)
		var eng := BattleEngine.new([p, e], seed_base + r)
		eng.difficulty_id = difficulty
		eng.start()
		var guard := 0
		while not eng.over and guard < 1000:
			eng.advance()
			if eng.awaiting != null:
				if eng.awaiting.is_player:
					eng.act(AutoPilot.choose(eng, eng.awaiting), AutoPilot.aim(eng, eng.awaiting).id)
				else:
					eng.ai_act()
			guard += 1
		if eng.winner_team == 0:
			wins += 1
			hp_left += p.hp_frac()
		rounds += eng.round_num
		potions += p.consumable_uses
	c.hp_frac = keep.x
	c.mana_frac = keep.y
	return {"wins": wins, "runs": runs, "rounds": float(rounds) / runs, "hp_left": hp_left / maxi(wins, 1), "potions": float(potions) / runs}


## `runs` automatic delves through a dungeon: rooms back to back with health, mana and potions carried over, the hero
## striking the weakest foe first. {"clears", "runs", "rooms": [wins per room], "hp_left": average after a clear}.
static func dungeon_sim(c: CharacterData, dungeon_id: String, difficulty: String, runs: int = 20, seed_base: int = 3000, tier: int = 0) -> Dictionary:
	var db := GameDB.get_db()
	var rooms: Array = db.get_dungeon(dungeon_id).get("rooms", [])
	var per_room: Array = []
	per_room.resize(rooms.size())
	per_room.fill(0)
	var clears := 0
	var hp_left := 0.0
	for r in runs:
		var hp := -1
		var mana := -1.0
		var potions := int(c.inventory.get("health_potion", 0))
		var alive := true
		for i in rooms.size():
			var p := c.to_fighter()
			Delve.apply_player(p, tier)
			var br := Delve.breather(c, tier) if tier > 0 else Renown.breather(c)
			if hp > 0:   # a breather between rooms (Game.start_room)
				p.hp = mini(p.max_hp, hp + int(p.max_hp * br))
				if p.resource_type == "mana":
					p.resource = minf(p.resource_max, mana + p.resource_max * br)
			p.consumables["health_potion"] = potions
			var foes: Array = []
			var list := Delve.room_foes(dungeon_id, i, tier, Delve.lift(c, tier))
			for j in list.size():
				var e := Fighter.from_enemy(db.get_enemy(String(list[j][0])), 1, "e%d" % (j + 1), int(list[j][1]))
				if j > 0:
					e.make_minion()
				Difficulty.apply(e, difficulty, true)
				Delve.apply_foe(e, tier)
				foes.append(e)
			var eng := BattleEngine.new([p] + foes, seed_base + r * 17 + i)
			eng.difficulty_id = difficulty
			eng.in_dungeon = true
			eng.start()
			var guard := 0
			while not eng.over and guard < 2000:
				eng.advance()
				if eng.awaiting != null:
					if eng.awaiting.is_player:
						eng.act(AutoPilot.choose(eng, eng.awaiting), AutoPilot.aim(eng, eng.awaiting).id)
					else:
						eng.ai_act()
				guard += 1
			if eng.winner_team != 0:
				alive = false
				break
			per_room[i] = int(per_room[i]) + 1
			hp = p.hp
			mana = p.resource
			potions = int(p.consumables.get("health_potion", 0))
		if alive:
			clears += 1
			hp_left += float(hp) / float(c.to_fighter().max_hp)
	return {"clears": clears, "runs": runs, "rooms": per_room, "hp_left": hp_left / maxi(clears, 1)}
