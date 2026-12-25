extends SceneTree
## Writes tools/voice_lines.txt: every German word or phrase the game can say aloud (each word in its masculine and
## feminine form, with its article as the word card shows it, and the pieces of number words). tools/make_voice.py
## records them. Run: godot --headless --path . -s res://tests/dump_speech.gd


func _init() -> void:
	var lines := {}
	var heroes: Array = []
	for build in ["m", "f"]:
		var c := CharacterData.new()
		c.appearance["build"] = build
		heroes.append(c)
	var d := Deutsch.data()
	for e: Dictionary in d.get("words", []) + d.get("lexicon", []):
		for c: CharacterData in heroes:
			lines[Deutsch.with_article(c, e)] = true
			lines[Deutsch.form(c, e)] = true
			for f in e.get("forms", []):
				lines[String(f)] = true
	# 0.64 Bestiary: each foe's German name (as shown, and bare), the parts it is built from, and its example line.
	for e: Dictionary in Bestiary.entries():
		lines[Bestiary.german(e)] = true
		lines[String(e["de"])] = true
		for p: Dictionary in e.get("parts", []):
			lines[String(p["de"])] = true
		lines[String(e["say"]["de"])] = true
	# 0.65 first-time tips: each card's German word.
	for t: Dictionary in Tips.all():
		lines[String(t.get("de", ""))] = true
	# Number words are built from these pieces (Speech.clips_for).
	for p: String in Speech.number_pieces():
		lines[p] = true
	lines[Speech.TEST] = true
	var out: Array = []
	for k: String in lines.keys():
		if k.strip_edges() != "":
			out.append(k.strip_edges())
	out.sort()
	var f := FileAccess.open("res://tools/voice_lines.txt", FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	print("voice lines: %d" % out.size())
	quit()
