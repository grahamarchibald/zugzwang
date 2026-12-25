extends TestCase
## 0.65: the bag (locks, filters and sorting, quick actions, a fuller loot window, outgrown gear, buyback, the
## shared stash, the key ring) and first-time tips.


func _hero(cls := "warrior", lvl := 5) -> CharacterData:
	var c := Playtest.build(cls, lvl, "", "story", "auto", "normal")
	c.inventory.clear()
	c.new_items.clear()
	c.locked.clear()
	c.unclaimed = {}
	c.tips_seen.clear()
	c.tips_on = true
	Tips.queue.clear()
	Tips.last_shown = -1.0e9
	return c


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node("Game")


func _use_test_stash() -> String:
	var real := SaveSystem.slot_dir
	SaveSystem.slot_dir = "user://test_v65"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SaveSystem.slot_dir))
	if FileAccess.file_exists(Bag.stash_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Bag.stash_path()))
	Bag.reset_stash_cache()
	return real


# --------------------------------------------------------------------------- locks

func test_locked_things_are_never_dropped_or_sold() -> void:
	var c := _hero()
	c.add_item("captains_mace")
	c.add_item("torn_pelt", 4)
	check(Bag.toggle_lock(c, "captains_mace"), "locked")
	check(not c.drop_item("captains_mace"), "a locked item can't be dropped")
	check_eq(int(c.inventory.get("captains_mace", 0)), 1, "still there")
	check_eq(Loot.sell(c, "captains_mace"), 0, "nor sold")
	Bag.toggle_lock(c, "torn_pelt")
	check_eq(Loot.sell_junk(c), 0, "sell-all skips locked junk")
	check_eq(int(c.inventory.get("torn_pelt", 0)), 4, "the pelts stay")
	check(not Bag.toggle_lock(c, "captains_mace"), "unlocked again")
	check(c.drop_item("captains_mace"), "and now it drops")
	check(not c.locked.has("captains_mace"), "a lock goes with the item")


func test_set_pieces_lock_themselves() -> void:
	var c := _hero()
	c.add_item("erzwacht_helm")
	check(Bag.is_locked(c, "erzwacht_helm"), "a set piece locks itself on the way in")
	c.add_item("black_sun")
	check(Bag.is_locked(c, "black_sun"), "so does an heirloom")
	Bag.toggle_lock(c, "erzwacht_helm")
	check(not Bag.is_locked(c, "erzwacht_helm"), "but you can unlock it")
	var d := c.to_dict()
	d["version"] = 17
	d["locked"] = []
	var old := CharacterData.from_dict(d)
	check(old.locked.has("erzwacht_helm"), "an old save locks the set pieces already in the bag")


func test_locks_filters_and_tips_survive_a_save() -> void:
	var c := _hero()
	c.add_item("captains_mace")
	Bag.toggle_lock(c, "captains_mace")
	c.bag_view = {"filter": "gear", "sort": "value"}
	c.tips_seen["walk"] = true
	c.tips_on = false
	var back := CharacterData.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.locked.has("captains_mace"), "locks")
	check_eq(Bag.view(back), {"filter": "gear", "sort": "value"}, "filter and sort")
	check(back.tips_seen.has("walk") and not back.tips_on, "seen tips and the on/off switch")


# --------------------------------------------------------------------------- filters and sorting

func test_filters() -> void:
	var c := _hero()
	c.equipped["main_hand"] = "worn_longsword"
	c.add_item("captains_mace")      # better than the worn longsword
	c.add_item("apprentice_staff")   # a mage's
	c.add_item("torn_pelt", 2)
	c.add_item("health_potion", 3)
	var ids := func(f: String) -> Array: return Bag.cells(c, f).map(func(x: Dictionary) -> String: return String(x["id"]))
	check_eq(ids.call("all").size(), 3, "all: gear and junk (potions ride in the belt)")
	check(not ids.call("all").has("health_potion"), "no potions in the grid")
	check_eq(ids.call("gear"), ["captains_mace", "apprentice_staff"], "gear")
	check_eq(ids.call("mine"), ["captains_mace"], "for me: not the mage's staff")
	check_eq(ids.call("upgrades"), ["captains_mace"], "upgrades")
	check_eq(ids.call("other"), ["torn_pelt"], "junk")
	check_eq(c.bag_used(), 3, "potions take no slot")


func test_sorting_is_remembered_and_newest_is_newest() -> void:
	var c := _hero()
	c.add_item("torn_pelt")
	c.add_item("worn_longsword")
	c.add_item("captains_mace")
	check_eq(String(Bag.view(c)["sort"]), "slot", "slot first")
	check_eq(Bag.next_sort(c), "ilvl", "then item level")
	check_eq(String(Bag.cells(c, "all", "ilvl")[0]["id"]), "captains_mace", "highest item level first")
	check_eq(String(Bag.cells(c, "all", "newest")[0]["id"]), "captains_mace", "newest: the last thing picked up")
	check_eq(String(Bag.cells(c, "all", "value")[0]["id"]), "captains_mace", "value: the most credits first")
	for i in 3:
		Bag.next_sort(c)
	check_eq(String(Bag.view(c)["sort"]), "slot", "round again")


# --------------------------------------------------------------------------- outgrown gear

func test_outgrown() -> void:
	var c := _hero()
	c.equipped["main_hand"] = "captains_mace"
	c.add_item("worn_longsword")
	c.add_item("apprentice_staff")
	c.add_item("ironbark_blade")   # level 6, better: not outgrown, just not yet
	check(Bag.is_outgrown(c, "worn_longsword"), "worse in every way than the mace you wear")
	check(Bag.is_outgrown(c, "apprentice_staff"), "a warrior can never wear a staff")
	check(not Bag.is_outgrown(c, "ironbark_blade"), "something for later is not outgrown")
	Bag.toggle_lock(c, "worn_longsword")
	check(not Bag.is_outgrown(c, "worn_longsword"), "locked things are never called outgrown")
	var w := _hero("wanderer", 1)
	w.add_item("apprentice_staff")
	check(not Bag.is_outgrown(w, "apprentice_staff"), "a Wanderer has no class yet: nothing is outgrown for that")


func test_sell_junk_and_outgrown_then_buy_back() -> void:
	var c := _hero()
	c.equipped["main_hand"] = "captains_mace"
	c.add_item("worn_longsword")
	c.add_item("torn_pelt", 3)
	c.add_item("ironbark_blade")
	c.add_item("chipped_dice")
	Bag.toggle_lock(c, "chipped_dice")
	var plan := Bag.junk_and_outgrown(c)
	check((plan["ids"] as Array).has("worn_longsword") and (plan["ids"] as Array).has("torn_pelt"), "junk and the old sword")
	check(not (plan["ids"] as Array).has("chipped_dice"), "not the locked dice")
	check(not (plan["ids"] as Array).has("ironbark_blade"), "not gear for later")
	var buyback: Array = []
	var before := c.credits
	var gain := Bag.sell_junk_and_outgrown(c, buyback)
	check_eq(gain, int(plan["credits"]), "what the button said")
	check_eq(c.credits, before + gain, "paid")
	check(not c.inventory.has("worn_longsword") and c.inventory.has("chipped_dice") and c.inventory.has("ironbark_blade"), "the rest stays")
	check_eq(buyback.size(), 4, "each sold thing can be bought back (three pelts and a sword)")
	var sword := buyback.map(func(e: Dictionary) -> String: return String(e["id"])).find("worn_longsword")
	var price := int(buyback[sword]["price"])
	check_eq(Bag.buy_back(c, buyback, sword), "", "bought back")
	check(c.inventory.has("worn_longsword"), "the sword is back")
	check_eq(c.credits, before + gain - price, "at the price it fetched")
	check_eq(buyback.size(), 3, "off the list")
	c.credits = 0
	check_eq(Bag.buy_back(c, buyback, 0), "Not enough credits", "not for free")


func test_buyback_keeps_ten_and_rolled_stats() -> void:
	var c := _hero()
	c.credits = 100000
	var buyback: Array = []
	for i in 12:
		c.add_item("torn_pelt")
		Bag.sell(c, "torn_pelt", buyback)
	check_eq(buyback.size(), Bag.BUYBACK_MAX, "the last ten")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var id := Loot.new_id("captains_mace", rng)
	c.rolled[id] = Loot.roll("captains_mace", rng)
	Loot.register({id: c.rolled[id]})
	c.add_item(id)
	if true:
		var bonus: Dictionary = (c.rolled[id] as Dictionary).get("bonus", {}).duplicate()
		Bag.sell(c, id, buyback)
		check(not c.rolled.has(id), "sold: its rolled stats leave with it")
		Bag.buy_back(c, buyback, 0)
		check(c.rolled.has(id) and (c.rolled[id] as Dictionary).get("bonus", {}) == bonus, "bought back with the same bonus stats")


# --------------------------------------------------------------------------- the stash

func test_stash_is_shared_and_saved() -> void:
	var real := _use_test_stash()
	var a := _hero()
	a.add_item("captains_mace")
	a.add_item("torn_pelt", 5)
	a.add_item("health_potion", 2)
	check_eq(Bag.to_stash(a, "captains_mace"), "", "into the chest")
	check_eq(Bag.to_stash(a, "torn_pelt"), "", "junk moves as a stack")
	check_eq(Bag.to_stash(a, "health_potion"), "Potions stay with you", "potions don't")
	check(not a.inventory.has("captains_mace") and not a.inventory.has("torn_pelt"), "out of the bag")
	check_eq(Bag.stash_used(), 2, "two slots in the chest")
	Bag.reset_stash_cache()   # as if the game started again
	var b := _hero("mage", 3)
	check_eq(int(Bag.stash()["items"].get("captains_mace", 0)), 1, "another hero finds it, read from disk")
	check_eq(Bag.from_stash(b, "captains_mace"), "", "and takes it")
	check(b.inventory.has("captains_mace"), "into that hero's bag")
	check(not Bag.stash()["items"].has("captains_mace"), "the chest is empty of it")
	SaveSystem.slot_dir = real
	Bag.reset_stash_cache()


func test_stash_has_forty_slots() -> void:
	var real := _use_test_stash()
	var c := _hero()
	c.bag_slots = 60
	c.add_item("worn_longsword", Bag.STASH_SLOTS + 1)
	for i in Bag.STASH_SLOTS:
		Bag.to_stash(c, "worn_longsword")
	check_eq(Bag.stash_used(), Bag.STASH_SLOTS, "full at forty")
	check_eq(Bag.to_stash(c, "worn_longsword"), "The chest is full", "no forty-first")
	c.bag_slots = c.bag_used()
	check_eq(Bag.from_stash(c, "worn_longsword"), "Your bag is full", "a full bag takes nothing out")
	SaveSystem.slot_dir = real
	Bag.reset_stash_cache()


func test_chests_stand_at_the_inn_and_in_eisenfurt() -> void:
	var db := GameDB.get_db()
	check(db.get_map("mb_inn").has("stash"), "the Tatzelwurm")
	check(db.get_map("ef_quay").has("stash"), "the Eisenfurt quay")
	for mid in ["mb_inn", "ef_quay"]:
		var at: Array = db.get_map(mid)["stash"]
		var w := Walkable.from_map(db.get_map(mid))
		check(not w.blocked(Vector2(float(at[0]), float(at[1]))), "%s: you can walk up to it" % mid)


# --------------------------------------------------------------------------- key ring

func test_key_ring_shows_quest_pickups() -> void:
	var c := _hero()
	if not c.quests_done.has("q_cellar"):
		c.quests_done.append("q_cellar")
	c.quests_done.erase("sq_oil")
	c.quests_taken["sq_oil"] = true
	c.quest_steps["sq_oil"] = 1
	c.quest_progress["sq_oil"] = {"counts": [2], "found": []}
	var ring := Bag.key_ring(c)
	var oil := ring.filter(func(e: Dictionary) -> bool: return String(e["name"]) == "Jugs of lamp oil")
	check_eq(oil.size(), 1, "the lamp oil is on the key ring")
	if not oil.is_empty():
		check_eq([int(oil[0]["have"]), int(oil[0]["need"])], [2, 3], "two of three")
	check_eq(c.bag_used(), 0, "and takes no bag slot")


# --------------------------------------------------------------------------- the loot window

func test_loot_swap_and_take_upgrades() -> void:
	var c := _hero()
	c.equipped["main_hand"] = "worn_longsword"
	c.add_item("torn_pelt", c.bag_slots * 10)   # full of pelts
	check_eq(c.bag_free(), 0, "full")
	c.unclaimed = {"coins": 9, "items": ["captains_mace", "health_potion", "roadwarden_hatchet"]}
	check_eq(Bag.left_behind(c), ["captains_mace", "roadwarden_hatchet"], "what would be left: not the potion")
	check(Bag.loot_upgrades(c).has("captains_mace"), "the mace is an upgrade")
	check_eq(Bag.swap(c, "captains_mace", "torn_pelt"), "", "swap a pelt stack for the mace")
	check(c.inventory.has("captains_mace"), "the mace is in")
	check_eq(int(c.inventory["torn_pelt"]), (c.bag_slots - 1) * 10, "one stack of pelts gone")
	Bag.toggle_lock(c, "torn_pelt")
	check_eq(Bag.swap(c, "roadwarden_hatchet", "torn_pelt"), "That one is locked", "nothing locked is given up")


func test_loot_window_shows_swap_and_left_behind() -> void:
	var c := _hero()
	_game().set("character", c)
	_game().set("persist", false)
	c.equipped["main_hand"] = "worn_longsword"
	c.add_item("torn_pelt", c.bag_slots * 10)
	c.unclaimed = {"coins": 0, "items": ["captains_mace"]}
	var w := LootWindow.new()   # not popped up: the test tree isn't running yet
	w.c = c
	w.enemy_name = "a test"
	w.refresh()
	var texts := _texts(w)
	check(texts.has("Swap…"), "a Swap button in place of Bag full")
	check(texts.any(func(t: String) -> bool: return t.begins_with("Left behind if you go on now")), "what would be left behind")
	w.swap_for = "captains_mace"
	w.refresh()
	check(_texts(w).any(func(t: String) -> bool: return t.begins_with("Swap Captain")), "pick what to leave")
	w.do_swap("captains_mace", "torn_pelt")
	check(c.inventory.has("captains_mace"), "swapped from the window")
	w.free()
	_game().set("persist", true)


func _texts(n: Node) -> Array:
	var out: Array = []
	if n is Button:
		out.append((n as Button).text)
	elif n is Label:
		out.append((n as Label).text)
	for ch in n.get_children():
		out.append_array(_texts(ch))
	return out


# --------------------------------------------------------------------------- the bag screen

func test_bag_screen_filters_lock_and_quick_actions() -> void:
	var c := _hero()
	_game().set("character", c)
	_game().set("persist", false)
	c.equipped["main_hand"] = "worn_longsword"
	c.add_item("captains_mace")
	c.add_item("bandit_cutlass")
	c.add_item("torn_pelt", 2)
	var dropped: Array = []
	var equipped: Array = []
	var v := EquipmentView.new(c, func(id: String) -> void:
		equipped.append(id)
		c.equip(id), func(_s: String) -> void: pass, func(id: String) -> void:
		dropped.append(id)
		c.drop_item(id))
	v._build_ui()
	check_eq(v.filter_buttons.size(), Bag.FILTERS.size(), "a tab for each filter")
	v.filter_buttons["other"].pressed.emit()
	check_eq(String(c.bag_view["filter"]), "other", "the filter is remembered on the hero")
	check_eq(v.bag_buttons.size(), 1, "only the pelts under Junk & other")
	v.filter_buttons["all"].pressed.emit()
	v.quick_action("captains_mace", "equip")
	check_eq(equipped, ["captains_mace"], "double- or right-click equips")
	v.quick_action("bandit_cutlass", "drop")
	check(dropped.is_empty(), "a rare asks first")
	check_eq(v.confirm_drop, "bandit_cutlass", "the drop button now asks: really drop?")
	v.quick_action("bandit_cutlass", "drop")
	check_eq(dropped, ["bandit_cutlass"], "the second shift-click drops it")
	v.toggle_lock("torn_pelt")
	check(c.locked.has("torn_pelt"), "locked from the bag")
	v.quick_action("torn_pelt", "drop")
	check(not dropped.has("torn_pelt"), "a locked thing is not dropped")
	check(v.lock_button != null and v.lock_button.text == "Unlock", "its button says Unlock")
	v.free()
	_game().set("persist", true)


func test_b_opens_the_bag_and_the_hud_counts_slots() -> void:
	check(FileAccess.get_file_as_string("res://scripts/world/world.gd").contains("KEY_B:"), "B in the world")
	var hud := FileAccess.get_file_as_string("res://scripts/world/world_hud.gd")
	check(hud.contains("\"bag\", \"B\"") and hud.contains("_bag_btn.key_text = \"B %d/%d\""), "a bag button on the bar showing used/cap")
	var keys: Array = []
	for g: Array in SettingsView.CONTROLS:
		for row: Array in g[1]:
			keys.append(String(row[0]))
	check(keys.has("B"), "B is on the Controls list")


# --------------------------------------------------------------------------- tips

func test_every_tip_is_complete() -> void:
	var ids := {}
	var scenes := ["world", "battle", "choice"]
	var anchors := ["", "bag", "hero", "journal", "map", "rast", "tracker", "abilities", "foe", "loot"]
	for t: Dictionary in Tips.all():
		var id := String(t["id"])
		check(not ids.has(id), "%s is listed once" % id)
		ids[id] = true
		check(String(t["title"]) != "" and String(t["text"]).length() > 30, "%s: a title and a sentence" % id)
		check(String(t["de"]) != "" and String(t["en"]) != "", "%s: a German word" % id)
		check(scenes.has(String(t["scene"])), "%s: a scene" % id)
		check(anchors.has(String(t["anchor"])), "%s: a known anchor" % id)
	check(Tips.all().size() >= 26, "about 26 tips (%d)" % Tips.all().size())


func test_every_tip_has_a_trigger_in_the_code() -> void:
	var src := ""
	for p in ["res://scripts/world/world.gd", "res://scripts/ui/battle.gd", "res://scripts/world/story_panel.gd"]:
		src += FileAccess.get_file_as_string(p)
	for t: Dictionary in Tips.all():
		var id := String(t["id"])
		check(src.contains("Tips.trigger(c, \"%s\")" % id) or src.contains("Tips.trigger(Game.character, \"%s\")" % id)
			or (id.ends_with("_choice") and src.contains("\"%s\"" % id)), "%s is triggered somewhere" % id)


func test_tips_queue_once_and_wait_their_turn() -> void:
	var c := _hero()
	check(Tips.trigger(c, "walk"), "queued")
	check(not Tips.trigger(c, "walk"), "not twice")
	check(Tips.trigger(c, "battle"), "a battle tip")
	check(Tips.pop_ready(c, "battle", 100.0).get("id", "") == "battle", "the battle shows its own")
	check(Tips.pop_ready(c, "world", 110.0).is_empty(), "the next waits 20 seconds")
	check_eq(String(Tips.pop_ready(c, "world", 121.0).get("id", "")), "walk", "then it comes")
	check(c.tips_seen.has("walk") and c.tips_seen.has("battle"), "both seen")
	check(not Tips.trigger(c, "walk"), "a seen tip never comes back")
	check(Tips.trigger(c, "map"), "another")
	Tips.set_on(c, false)
	check(Tips.queue.is_empty(), "turning tips off empties the queue")
	check(not Tips.trigger(c, "shop"), "and stops every one")
	Tips.reset(c)
	check(c.tips_on and c.tips_seen.is_empty(), "show all again")
	check(Tips.trigger(c, "walk"), "the first tip again")
	Tips.queue.clear()


func test_old_saves_past_level_three_start_with_tips_off() -> void:
	var c := _hero("warrior", 5)
	var d := c.to_dict()
	d.erase("tips_on")
	d.erase("tips_seen")
	check(not CharacterData.from_dict(d).tips_on, "level 5: off")
	var y := _hero("wanderer", 1)
	var d2 := y.to_dict()
	d2.erase("tips_on")
	check(CharacterData.from_dict(d2).tips_on, "level 1: on")
	check(CharacterData.new().tips_on, "a new hero: on")


func test_tip_host_shows_a_card_only_when_free() -> void:
	var c := _hero()
	_game().set("character", c)
	_game().set("persist", false)
	var busy := [true]   # lambdas capture locals by value: share an array
	var host := TipHost.new()
	host.scene = "world"
	host.blocked = func() -> bool: return busy[0]
	host.anchor_rect = func(_a: String) -> Rect2: return Rect2(600, 600, 60, 60)
	Tips.trigger(c, "new_item")
	host.poll_now()
	check(host.card == null, "nothing while a dialogue or menu is open")
	busy[0] = false
	host.poll_now()
	check(host.card != null, "a card when free")
	check(host.card.find_child("GotIt", true, false) != null and host.card.find_child("TurnOff", true, false) != null,
		"Got it and Turn tips off")
	check(host.card.find_child("Word", true, false) != null, "a German word to hear")
	host.turn_off()
	check(host.card == null and not c.tips_on, "Turn tips off closes it and stops tips")
	host.free()
	_game().set("persist", true)


func test_choice_tips_show_over_the_choice() -> void:
	var c := _hero()
	_game().set("character", c)
	_game().set("persist", false)
	var host := TipHost.new()
	host.blocked = func() -> bool: return true   # the story panel is open
	host.choice_open = func() -> String: return "class_choice"
	Tips.trigger(c, "class_choice")
	host.poll_now()
	check(host.card != null and String(host.tip.get("id", "")) == "class_choice", "the class tip shows over its choice")
	host.free()
	_game().set("persist", true)


func test_journal_has_a_tips_page_and_help_settings() -> void:
	check((Journal.MODE_TABS["journal"] as Array).has("Tips"), "a Tips page in the Journal")
	var src := FileAccess.get_file_as_string("res://scripts/ui/journal.gd")
	check(src.contains("\"TipsOn\"") and src.contains("\"TipsAgain\""), "Settings, Help: on/off and show all again")
