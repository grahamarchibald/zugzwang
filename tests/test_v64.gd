extends TestCase
## 0.64: the Bestiary. A numbered page for every foe in the Journal, filled in as you fight and beat it, each one
## teaching the foe's German name (gender, plural, IPA, voice, the words it is built from, a grammar point, a note
## and an example sentence).


func _hero() -> CharacterData:
	var c := Playtest.build("warrior", 5, "", "story", "auto", "normal")
	c.victories.clear()
	c.foes_seen.clear()
	c.bestiary_read.clear()
	return c


func test_every_foe_has_a_page_with_its_german() -> void:
	var db := GameDB.get_db()
	var nos := {}
	for id: String in db.enemies:
		var e := Bestiary.entry(id)
		check(not e.is_empty(), "%s has a bestiary page" % id)
		if e.is_empty():
			continue
		nos[int(e["no"])] = true
		check(not Bestiary.family(String(e["family"])).is_empty(), "%s belongs to a family" % id)
		check(String(e["de"]) != "" and String(e["ipa"]) != "", "%s: a German name and its IPA" % id)
		check(Deutsch.ARTICLES.has(String(e["g"])), "%s: a gender" % id)
		check((e["parts"] as Array).size() >= 1 and String(e["grammar"]).length() > 30 and String(e["note"]).length() > 10,
			"%s: word parts, a grammar point and a note" % id)
		check(String(e["say"]["de"]) != "" and String(e["say"]["en"]) != "", "%s: an example sentence and its English" % id)
	check(nos.size() == Bestiary.entries().size() and nos.has(1) and nos.has(Bestiary.entries().size()), "numbered 1 to %d without gaps" % nos.size())


func test_names_are_said_with_the_right_article() -> void:
	check_eq(Bestiary.german(Bestiary.entry("burrowkin_digger")), "der Koboldgräber", "masculine")
	check_eq(Bestiary.german(Bestiary.entry("grey_wolf")), "der Graue Wolf", "ein grauer Wolf, but der graue Wolf")
	check_eq(Bestiary.german(Bestiary.entry("pit_bat")), "die Grubenfledermaus", "feminine, like die Maus")
	check_eq(Bestiary.german(Bestiary.entry("dornfell")), "Dornfell", "a name has no article")
	check_eq(Bestiary.german(Bestiary.entry("grave_warden")), "Der Draugr", "one that already starts with its article")
	check(not Bestiary.word_for("der Kobold").is_empty(), "parts link to the word list where the game teaches them")


func test_every_name_and_example_can_be_heard() -> void:
	for e: Dictionary in Bestiary.entries():
		check(not Speech.clips_for(Bestiary.german(e)).is_empty(), "the voice says %s" % Bestiary.german(e))
		check(not Speech.clips_for(String(e["say"]["de"])).is_empty(), "and „%s“" % e["say"]["de"])


func test_pages_fill_in_as_you_fight_and_win() -> void:
	var c := _hero()
	check_eq(Bestiary.state(c, "grey_wolf"), "unknown", "not met")
	check_eq(Bestiary.see(c, ["grey_wolf", "grey_wolf", "nonsense"]), ["grey_wolf"], "a fight adds the page once")
	check_eq(Bestiary.state(c, "grey_wolf"), "seen", "fought")
	c.victories["grey_wolf"] = 1
	check_eq(Bestiary.state(c, "grey_wolf"), "beaten", "beaten")
	check(Bestiary.is_unread(c, "grey_wolf"), "a new page to read")
	check_eq(int(Bestiary.counts(c)["unread"]), 1, "counted on the tab")
	Bestiary.mark_read(c, "grey_wolf")
	check(not Bestiary.is_unread(c, "grey_wolf"), "read once opened")
	c.victories["grey_wolf"] = Bestiary.MASTERED
	check_eq(Bestiary.state(c, "grey_wolf"), "mastered", "mastered after %d wins" % Bestiary.MASTERED)
	var n := Bestiary.counts(c)
	check(int(n["seen"]) == 1 and int(n["beaten"]) == 1 and int(n["mastered"]) == 1, "counts: %s" % n)


func test_battles_record_what_you_meet() -> void:
	check(FileAccess.get_file_as_string("res://scripts/ui/battle.gd").contains("Bestiary.see(Game.character, [enemy_id] + Game.current_adds"),
		"every foe in a fight, adds included, gets its page")
	var c := _hero()
	c.apply_battle_result("dust_jackal", true, c.to_fighter(), RandomNumberGenerator.new())
	check(c.foes_seen.has("dust_jackal") and Bestiary.state(c, "dust_jackal") == "beaten", "a win also counts as met")


func test_saves_keep_the_bestiary_and_old_saves_fill_it() -> void:
	var c := _hero()
	Bestiary.see(c, ["pit_bat"])
	c.victories["grey_wolf"] = 2
	c.foes_seen["grey_wolf"] = true
	c.bestiary_read["grey_wolf"] = true
	var d := c.to_dict()
	var back := CharacterData.from_dict(d)
	check(back.foes_seen.has("pit_bat") and back.bestiary_read.has("grey_wolf"), "kept across a save")
	d.erase("foes_seen")
	d.erase("bestiary_read")
	var old := CharacterData.from_dict(d)
	check(old.foes_seen.has("grey_wolf"), "a save from before 0.64: every foe you beat counts as met")


func test_field_notes_come_from_the_game() -> void:
	var c := _hero()
	check(Bestiary.where("grey_wolf").size() >= 2, "wolves roam several screens: %s" % [Bestiary.where("grey_wolf")])
	check(Bestiary.where("copper_king").has("The Deep Goldberg"), "the Golden God waits in the delve")
	check(not Bestiary.drops(c, GameDB.get_db().get_enemy("bandit_thug")).is_empty(), "thugs drop things")
	check(Bestiary.moves(GameDB.get_db().get_enemy("stone_golem")).size() >= 3, "the golem's moves")
	check(Bestiary.weak_text(GameDB.get_db().get_enemy("grave_warden"))[0].begins_with("Weak to holy"), "the draugr fears holy light")
	check_eq(Bestiary.rank_and_text(GameDB.get_db().get_enemy("rod_troll"))[0], "BOSS", "boss chip")


func test_the_journal_has_a_bestiary_tab() -> void:
	check((Journal.MODE_TABS["journal"] as Array).has("Bestiary"), "in the Journal (J)")
	var c := _hero()
	Bestiary.see(c, ["grey_wolf", "burrowkin_digger"])
	c.victories["grey_wolf"] = 1
	BestiaryView.selected = ""
	var v := BestiaryView.create(c)
	check_eq(v._cards.size(), Bestiary.entries().size(), "a card for every foe")
	check_eq(BestiaryView.selected, "grey_wolf", "it opens on the newest page you've earned")
	check(not Bestiary.is_unread(c, "grey_wolf"), "opening it reads it")
	var texts := _texts(v)
	check(texts.contains("Koboldgräber") == false and texts.contains("der Graue Wolf"), "the wolf's page shows its German name")
	check(texts.contains("Built from") and texts.contains("Grammar") and texts.contains("Ein grauer Wolf heult"), "parts, grammar and example")
	v.show_page("copper_king")
	check(_texts(v).contains("haven't met"), "an unknown foe's page stays closed")
	v.free()


func _texts(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	elif n is RichTextLabel:
		out += (n as RichTextLabel).get_parsed_text() + "\n"
	for ch in n.get_children():
		if not ch.is_queued_for_deletion():
			out += _texts(ch)
	return out
