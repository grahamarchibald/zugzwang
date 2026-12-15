class_name Deutsch
extends RefCounted
## German reader mode: weaves German into the English text a little at a time, like a graded reader.
##
## data/german.json (written by tools/build_german.py) holds words, whole lines and a few buttons. What shows depends
## on the character's settings (CharacterData.german) and how far the story has got (quests done):
## - level: -1 off, 0 beginner (A0), 1 A1, 2 A2, 3 B1. Words and lines at or below the level show from the start.
## - pace: 0 gentle, 1 normal, 2 quick. Scales the story progress that brings in new words.
## - help: 1 more (English after a new word for its first 3 sightings, English under German lines), 0 less (once,
##   and English under German lines only on hover).
## A word or line above the starting level shows once progress reaches its `at`, two quests later per extra level.

const LEVELS := ["Beginner (A0)", "A1", "A2", "B1"]
const PACES := ["Gentle", "Normal", "Quick"]
const PACE_MULT := [0.7, 1.0, 1.5]
const RANK := {"A1": 1, "A2": 2, "B1": 3}
const GENDER_COLORS := {"m": "#245a9c", "f": "#a8322e", "n": "#2e7a2a", "pl": "#8a5512", "": "#1f6a6a"}
const ARTICLES := {"m": "der", "f": "die", "n": "das", "pl": "die"}
const GLOSS_COLOR := "#8a7a62"

static var _re_cache: Dictionary = {}


static func data() -> Dictionary:
	return GameDB.get_db().german


static func is_on(c: CharacterData) -> bool:
	return c != null and int(c.german.get("level", -1)) >= 0


static func female(c: CharacterData) -> bool:
	return c != null and String(c.appearance.get("build", "m")) == "f"


## Story progress for the reader: quests done, scaled by the pace.
static func progress(c: CharacterData) -> float:
	var pace := clampi(int(c.german.get("pace", 1)), 0, PACE_MULT.size() - 1)
	return c.quests_done.size() * PACE_MULT[pace]


## Whether something at this CEFR level, brought in after `at` quests, shows for this character now.
static func shows(c: CharacterData, cefr: String, at: float) -> bool:
	if not is_on(c):
		return false
	var lvl := int(c.german.get("level", 1))
	var r := int(RANK.get(cefr, 1))
	if r <= lvl:
		return true
	return progress(c) + 0.001 >= at + 2.0 * maxi(0, r - lvl - 1)


## Picks {male|female} options in a German text for the hero.
static func gendered(c: CharacterData, de: String) -> String:
	var re := RegEx.create_from_string("\\{([^{}|]*)\\|([^{}|]*)\\}")
	var out := de
	for m in re.search_all(de):
		out = out.replace(m.get_string(0), m.get_string(2) if female(c) else m.get_string(1))
	return out


## The German for a whole line of dialogue, or "" if it should stay in English for now.
static func line_for(c: CharacterData, english: String) -> String:
	if not is_on(c):
		return ""
	for l: Dictionary in data().get("lines", []):
		if l["en"] == english:
			return gendered(c, l["de"]) if shows(c, l["cefr"], float(l["at"])) else ""
	return ""


## A button's text, in German when the reader is on.
static func ui(c: CharacterData, english: String) -> String:
	if not is_on(c):
		return english
	return String(data().get("ui", {}).get(english, english))


## Words whose time has come, in data order.
static func active_words(c: CharacterData) -> Array:
	var out: Array = []
	if not is_on(c):
		return out
	for e: Dictionary in data().get("words", []):
		if shows(c, e["cefr"], float(e["at"])):
			out.append(e)
	return out


## The key a word is counted under (Journal word list).
static func key(e: Dictionary) -> String:
	return "%s|%s" % [e["de"], e["gloss"]]


## German form of a word for this hero ("Wächter" / "Wächterin").
static func form(c: CharacterData, e: Dictionary) -> String:
	if female(c) and e.has("de_f"):
		return e["de_f"]
	return e["de"]


## "der Keller" / "die Wölfe (der Wolf)" / "und".
static func with_article(c: CharacterData, e: Dictionary) -> String:
	var g: String = e.get("g", "")
	var de := form(c, e)
	# Little words, phrases that bring their own article, and adjective phrases ("rotes Glas") stand alone.
	if g == "" or de.begins_with("die ") or de.begins_with("der ") or de.begins_with("das ") or de.substr(0, 1) != de.substr(0, 1).to_upper():
		return de
	var art: String = ARTICLES[g]
	if female(c) and e.has("de_f"):
		art = "die"
	return "%s %s" % [art, de]


static func hint(c: CharacterData, e: Dictionary) -> String:
	var s := "%s = %s" % [with_article(c, e), e["gloss"]]
	if e.has("sg"):
		s += "  (one: %s)" % e["sg"]
	return s


static func _regex(e: Dictionary) -> RegEx:
	var k := String(e["en"]) + ("#cs" if e.get("cs", false) else "")
	if not _re_cache.has(k):
		var flags := "" if e.get("cs", false) else "(?i)"
		_re_cache[k] = RegEx.create_from_string(flags + "\\b(?:" + String(e["en"]) + ")\\b(?!['’])")
	return _re_cache[k]


static func _sentence_start(text: String, at: int) -> bool:
	var i := at - 1
	while i >= 0 and text[i] in [" ", "\"", "(", "'", "“"]:
		i -= 1
	return i < 0 or text[i] in [".", "!", "?", "…"]


static func _inside_braces(text: String, at: int) -> bool:
	var open := text.rfind("{", at)
	return open >= 0 and text.find("}", open) >= at


## Weaves German words into `text`. Rich: BBCode colours by gender, a hover hint, and the English after the word
## for its first sightings (counted in c.de_seen when `track`). Plain: just the words, for buttons and labels.
static func weave(c: CharacterData, text: String, rich: bool = true, track: bool = false) -> String:
	if not is_on(c) or text == "":
		return text
	var found: Array = []
	for e: Dictionary in active_words(c):
		for m in _regex(e).search_all(text):
			found.append([m.get_start(), m.get_end(), e])
	if found.is_empty():
		return text
	found.sort_custom(func(a: Array, b: Array) -> bool:
		var la: int = a[1] - a[0]
		var lb: int = b[1] - b[0]
		return la > lb or (la == lb and a[0] < b[0]))
	var taken: Array = []
	for f: Array in found:
		if _inside_braces(text, f[0]):
			continue
		var clash := false
		for t: Array in taken:
			if f[0] < t[1] and t[0] < f[1]:
				clash = true
				break
		if not clash:
			taken.append(f)
	taken.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var gloss_times := 3 if int(c.german.get("help", 1)) == 1 else 1
	var out := ""
	var pos := 0
	var counted: Dictionary = {}
	for t: Array in taken:
		var e: Dictionary = t[2]
		out += text.substr(pos, t[0] - pos)
		var de := form(c, e)
		if String(e.get("g", "")) == "" or not de.substr(0, 1).to_upper() == de.substr(0, 1):
			de = (de.substr(0, 1).to_upper() if _sentence_start(text, t[0]) else de.substr(0, 1).to_lower()) + de.substr(1)
		if rich:
			var k := key(e)
			var seen := int(c.de_seen.get(k, 0))
			var col: String = GENDER_COLORS.get(String(e.get("g", "")), GENDER_COLORS[""])
			if female(c) and e.has("de_f"):
				col = GENDER_COLORS["f"]
			out += "[hint=\"%s\"][color=%s]%s[/color][/hint]" % [hint(c, e).replace("\"", "'"), col, de]
			if seen < gloss_times:
				out += " [color=%s][font_size=15](%s)[/font_size][/color]" % [GLOSS_COLOR, e["gloss"]]
			if track and not counted.has(k):
				counted[k] = true
				c.de_seen[k] = seen + 1
		else:
			out += de
		pos = t[1]
	out += text.substr(pos)
	return out


## Every word with a key, for the Journal list: key -> entry.
static func word_index() -> Dictionary:
	var out := {}
	for e: Dictionary in data().get("words", []):
		out[key(e)] = e
	return out
