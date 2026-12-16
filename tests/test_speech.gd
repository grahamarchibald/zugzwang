extends TestCase
## Saying German aloud (scripts/ui/speech.gd, assets/voice, tools/make_voice.py).


func test_only_german_system_voices() -> void:
	var english := [{"id": "com.apple.voice.compact.en-US.Samantha", "name": "Samantha", "language": "en-US"},
		{"id": "com.apple.speech.synthesis.voice.Alex", "name": "Alex", "language": "en_US"}]
	check(Speech.pick_german(english).is_empty(), "never an English voice for German words")
	var mixed := english + [
		{"id": "com.apple.eloquence.de-DE.Grandpa", "name": "Grandpa", "language": "de-DE"},
		{"id": "com.apple.voice.compact.de-CH.Lena", "name": "Lena", "language": "de_CH"},
		{"id": "com.apple.voice.compact.de-DE.Anna", "name": "Anna", "language": "de_DE"},
		{"id": "x", "name": "Dennis", "language": "den"}]
	check_eq(Speech.pick_german(mixed)["name"], "Anna", "de-DE Anna before Swiss Lena and novelty Grandpa")
	var premium := mixed + [{"id": "com.apple.voice.premium.de-DE.Petra", "name": "Petra", "language": "de-DE"}]
	check_eq(Speech.pick_german(premium)["name"], "Petra", "a premium German voice first")
	check(Speech.computer_voice().is_empty(), "no system voice when headless")


func test_every_word_is_recorded() -> void:
	check(ResourceLoader.exists(Speech.PACK), "the recordings exist")
	var pack := load(Speech.PACK) as AudioStreamOggVorbis
	check(pack != null, "the pack is Ogg Vorbis")
	var length := pack.get_length() if pack != null else 0.0
	var missing: Array = []
	var d := Deutsch.data()
	for build in ["m", "f"]:
		var c := CharacterData.new()
		c.appearance["build"] = build
		for e: Dictionary in d.get("words", []) + d.get("lexicon", []):
			var shown := Deutsch.with_article(c, e)
			var parts := Speech.clips_for(shown)
			if parts.is_empty():
				missing.append(shown)
			for p: Array in parts:
				if float(p[0]) + float(p[1]) > length + 0.01:
					missing.append(shown + " (past the end)")
	check(missing.is_empty(), "every word card can be heard: missing %s" % [missing.slice(0, 8)])
	check(not Speech.clips_for(Speech.TEST).is_empty(), "the settings test line is recorded")


func test_numbers_are_built_from_pieces() -> void:
	for n in range(0, 2501):
		var w := Deutsch.number_word(n)
		var parts := Speech.clips_for(w)
		if parts.is_empty():
			check(false, "%d (%s) can be said" % [n, w])
			return
	check_eq(Speech.clips_for("dreihundertvierundzwanzig").size(), 5, "drei-hundert-vier-und-zwanzig")
	check_eq(Speech.clips_for("dreizehn").size(), 1, "dreizehn is one recording")
	check(Speech.clips_for("Hello there").is_empty(), "English is not said with German pieces")


func test_which_voice_speaks() -> void:
	var before := Speech.mode
	Speech.mode = "built-in"
	check(Speech.available(), "Hear it shows")
	check_eq(Speech.active_voice(), "built-in", "the recordings by default")
	Speech.mode = "computer"
	check_eq(Speech.active_voice(), "built-in", "without a German system voice the recordings speak")
	Speech.mode = before
