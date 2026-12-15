extends TestCase
## German reader mode (scripts/core/deutsch.gd, data/german.json).


func _c(level: int, done: int = 0) -> CharacterData:
	var c := CharacterData.create("Ana", CharacterData.WANDERER)
	c.german["level"] = level
	var db := GameDB.get_db()
	for i in done:
		c.quests_done.append(db.quests[i]["id"])
	return c


func test_off_leaves_text_alone() -> void:
	var c := _c(-1)
	var t := "Something is in the cellar, and it bites."
	check_eq(Deutsch.weave(c, t), t, "reader off: no change")
	check_eq(Deutsch.ui(c, "Continue"), "Continue", "reader off: English buttons")


func test_a1_words_from_the_start() -> void:
	var c := _c(1)
	var out := Deutsch.weave(c, "Something is in the cellar, and it bites.", false)
	check_eq(out, "Something is in the Keller, und it bites.", "A1 nouns and little words at once")
	check_eq(Deutsch.ui(c, "Continue"), "Weiter", "German buttons")


func test_words_arrive_with_the_story() -> void:
	var early := _c(1, 0)
	var later := _c(1, 9)
	var t := "the carts by the barn"
	check_eq(Deutsch.weave(early, t, false), t, "A2/B1 words wait")
	check_eq(Deutsch.weave(later, t, false), "the Karren by the Scheune", "and arrive later in the story")
	check(Deutsch.weave(early, "on the wood road", false).contains("Waldweg"), "phrases beat their parts")
	var beginner := _c(0, 0)
	check_eq(Deutsch.weave(beginner, "the cellar and the door", false), "the Keller und the Tür", "A0: A1 words of the first quest")


func test_capitals_and_plurals() -> void:
	var c := _c(3, 15)
	check_eq(Deutsch.weave(c, "Three ships. And wolves.", false), "Drei Schiffe. Und Wölfe.", "sentence starts and plurals")
	check_eq(Deutsch.weave(c, "Two-Knife Jörg's knife", false), "Two-Knife Jörg's Messer", "names stay")
	check_eq(Deutsch.weave(c, "the wolf's den", false), "the wolf's den", "possessives stay English")
	check(Deutsch.weave(c, "Iron, Salt and Flame", false).begins_with("Iron, Salt"), "stat names stay")
	var idx := Deutsch.word_index()
	check_eq(Deutsch.with_article(c, idx["Keller|cellar"]), "der Keller", "nouns get their article")
	check_eq(Deutsch.with_article(c, idx["rotes Glas|red glass"]), "rotes Glas", "adjective phrases stand alone")
	check_eq(Deutsch.weave(c, "Mühlbach Quay", false), "Mühlbacher Kai", "place names")


func test_gendered_for_the_hero() -> void:
	var c := _c(3, 15)
	check(Deutsch.weave(c, "Thank you, Warden.", false).contains("Wächter."), "male hero: Wächter")
	c.appearance["build"] = "f"
	check(Deutsch.weave(c, "Thank you, Warden.", false).contains("Wächterin"), "female hero: Wächterin")
	check(Deutsch.line_for(c, "Warden. I know how this sounds. The scarecrows are walking.").begins_with("Wächterin."), "lines too")


func test_rich_text_hints_and_glosses() -> void:
	var c := _c(0)
	var out := Deutsch.weave(c, "the cellar", true, true)
	check(out.contains("[hint=") and out.contains("[url=w") and out.contains("Keller") and out.contains("(cellar)"), "hint, link and first-time gloss")
	check(out.contains(Deutsch.STATUS_COLORS["new"]), "a word you haven't met is new (purple)")
	Deutsch.weave(c, "the cellar", true, true)
	Deutsch.weave(c, "the cellar", true, true)
	out = Deutsch.weave(c, "the cellar", true, true)
	check(not out.contains("(cellar)"), "gloss goes after three sightings")
	check(out.contains(Deutsch.STATUS_COLORS["learning"]), "then it's learning (orange)")
	check_eq(int(c.de_seen.get("Keller|cellar", 0)), 4, "sightings are counted")
	check(Deutsch.weave(_c(1), "the cellar and the door", true).contains("[color=%s]und" % Deutsch.STATUS_COLORS["known"]), "common words start known for an A1 reader")


func test_start_by_frequency_and_cycle() -> void:
	var idx := Deutsch.word_index()
	var und: Dictionary = idx["und|and"]
	var keller: Dictionary = idx["Keller|cellar"]
	check(int(und["freq"]) > 0 and int(und["freq"]) < int(keller["freq"]), "words carry their frequency rank")
	check_eq(Deutsch.start_status(_c(0), und), "known", "the most common words are known even to a beginner")
	check_eq(Deutsch.start_status(_c(0), keller), "new", "a beginner doesn't know Keller")
	check_eq(Deutsch.start_status(_c(2), keller), "learning", "A2: Keller is being learned")
	check_eq(Deutsch.start_status(_c(3), keller), "known", "B1: Keller is known")
	check_eq(Deutsch.start_status(_c(3), idx["Lampenöl|lamp oil"]), "new", "words not in the list start new")
	var c := _c(0)
	check_eq(Deutsch.cycle_status(c, keller), "known", "right-click: purple to green")
	check_eq(Deutsch.cycle_status(c, keller), "learning", "green to orange")
	check_eq(Deutsch.cycle_status(c, keller), "new", "orange to purple")
	for e: Dictionary in idx.values():
		check(String(e.get("ipa", "")) != "" and not String(e["ipa"]).contains("?"), "pronunciation for %s" % e["de"])
	check_eq(Deutsch.ipa(c, keller), "ˈkɛlɐ", "IPA")
	c.appearance["build"] = "f"
	check(Deutsch.ipa(c, idx["Wächter|warden"]).ends_with("ʁɪn"), "the hero's own form is pronounced")


func test_word_status() -> void:
	var c := _c(0)
	var keller: Dictionary = Deutsch.word_index()["Keller|cellar"]
	check_eq(Deutsch.status(c, keller), "new", "new before any sighting")
	c.de_seen["Keller|cellar"] = Deutsch.NEW_SIGHTINGS
	check_eq(Deutsch.status(c, keller), "learning", "learning after a few")
	check_eq(Deutsch.status(c, keller, true), "new", "a redraw doesn't count this sighting twice")
	c.de_seen["Keller|cellar"] = Deutsch.KNOWN_SIGHTINGS
	check_eq(Deutsch.status(c, keller), "known", "known after many")
	Deutsch.set_status(c, keller, "learning")
	check_eq(Deutsch.status(c, keller), "learning", "marking by hand wins")
	check_eq(Deutsch.counts(c)["learning"], 1, "counts by status")
	c.german["colors"] = 1
	check(Deutsch.weave(c, "the cellar", true).contains(Deutsch.GENDER_COLORS["m"]), "gender colours on request")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(String(back.de_status.get("Keller|cellar", "")), "learning", "marks are saved")
	check_eq(int(back.german["colors"]), 1, "colour setting saved")


func test_german_lines_word_by_word() -> void:
	var c := _c(1)
	var out := Deutsch.colour_line(c, "Hast du den Keller freigemacht? Dann komm und sieh dir meine Mauer an.", true)
	check(out.contains("[url=w") and out.contains("Keller[/color]"), "words in a German line are links")
	check(out.contains("[color=%s]freigemacht" % Deutsch.STATUS_COLORS["new"]), "a B1 word is new for an A1 reader")
	check(out.contains("[color=%s]du" % Deutsch.STATUS_COLORS["known"]), "an A1 word is known")
	check(int(c.de_seen.get("freimachen|to clear", 0)) == 1, "line words are counted under their dictionary form")
	var named := Deutsch.colour_line(c, "Bring es zu Benedikt ins Kloster.")
	check(named.contains(" Benedikt ") and not named.contains("]Benedikt"), "names stay plain")
	check(Deutsch.colour_line(c, "Sei vorsichtig, {name}.").contains("{name}"), "the hero's name is left for later")
	check(Deutsch.colour_line(c, "...Rotes Glas. Wunderbar.").contains("Rotes Glas[/color]"), "phrases stay together")
	var db := GameDB.get_db()
	var re := RegEx.create_from_string("[A-Za-zÄÖÜäöüß]+")
	var names := {}
	for n in db.german.get("names", []):
		names[n] = true
	var links := RegEx.create_from_string("\\[url=[^\\]]*\\].*?\\[/url\\]")
	for l: Dictionary in db.german.get("lines", []):
		var left := links.sub(Deutsch.colour_line(c, Deutsch.gendered(c, l["de"])).replace("{name}", ""), "", true)
		var loose: Array = []
		for m in re.search_all(left):
			if not names.has(m.get_string().to_lower()):
				loose.append(m.get_string())
		check(loose.is_empty(), "every word of a German line is a link: %s %s" % [l["de"].substr(0, 30), loose])


func test_lines_match_the_story() -> void:
	var db := GameDB.get_db()
	var texts := {}
	for q in db.quests:
		for st: Dictionary in q.get("steps", []):
			for k in ["intro", "prompt"]:
				if st.has(k):
					texts[st[k]] = true
			for ln: Dictionary in st.get("lines", []):
				texts[ln["text"]] = true
			for o: Dictionary in st.get("options", []):
				for ln: Dictionary in o.get("lines", []):
					texts[ln["text"]] = true
	for m: Dictionary in db.maps.values():
		for n: Dictionary in m.get("npcs", []):
			for t in n.get("chatter", []):
				texts[t] = true
	for l: Dictionary in db.german.get("lines", []):
		check(texts.has(l["en"]), "German line has its English in the story: %s" % l["en"].substr(0, 40))
	for e: Dictionary in db.german.get("words", []):
		check(RegEx.create_from_string("\\b(?:" + String(e["en"]) + ")\\b").is_valid(), "word pattern compiles: %s" % e["en"])
		check(String(e["gloss"]).length() > 0 and not String(e["gloss"]).contains("?") and not String(e["gloss"]).contains("\\"), "word has its English: %s" % e["en"])


func test_settings_saved() -> void:
	var c := _c(2)
	c.german["pace"] = 2
	c.de_seen["Keller|cellar"] = 3
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.german["level"], 2, "level saved")
	check_eq(back.german["pace"], 2, "pace saved")
	check_eq(int(back.de_seen["Keller|cellar"]), 3, "words met saved")
	var old := c.to_dict()
	old.erase("german")
	check_eq(CharacterData.from_dict(old).german["level"], 1, "older saves start at A1")
