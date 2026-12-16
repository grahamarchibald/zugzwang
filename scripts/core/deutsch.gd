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
##
## Like a language-learning subtitle reader, every German word has a status, shown by its colour:
## known (green), learning (orange) or new (purple). A word starts by how common it is in German (its `freq` rank):
## the most common words for the chosen level begin known, the next band learning, the rest new. New words turn
## learning after a few sightings and known after many. Clicking a word opens its card (WordCard); right-clicking
## cycles its colour; either way a hand-set status always wins. Whole German lines are coloured word by word too, using data/german.json's "lexicon" (every
## other word in the lines, with its forms). The "colors" setting switches to colouring nouns by gender instead.

const LEVELS := ["Beginner (A0)", "A1", "A2", "B1"]
const PACES := ["Gentle", "Normal", "Quick"]
const PACE_MULT := [0.7, 1.0, 1.5]
const RANK := {"A1": 1, "A2": 2, "B1": 3}
const GENDER_COLORS := {"m": "#245a9c", "f": "#a8322e", "n": "#2e7a2a", "pl": "#8a5512", "": "#1f6a6a"}
const ARTICLES := {"m": "der", "f": "die", "n": "das", "pl": "die"}
const GLOSS_COLOR := "#8a7a62"
const STATUSES := ["known", "learning", "new"]
const STATUS_COLORS := {"known": "#2f7a34", "learning": "#c25a00", "new": "#7c3ab3"}
const STATUS_NAMES := {"known": "Known", "learning": "Learning", "new": "New"}
const NEW_SIGHTINGS := 3     # a word is new for this many sightings...
const KNOWN_SIGHTINGS := 12  # ...then learning until this many
## By starting level (A0, A1, A2, B1): the most common words you know, and how far down the list you're learning.
const KNOWN_RANK := [50, 500, 1500, 3000]
const LEARNING_RANK := [200, 1500, 3000, 6000]
const GENDER_NAMES := {"m": "masculine", "f": "feminine", "n": "neuter", "pl": "plural"}

static var _re_cache: Dictionary = {}
static var _entries: Array = []        # every word: WORDS, then the lexicon
static var _ids: Dictionary = {}       # key -> index in _entries
static var _forms: Dictionary = {}     # lower-case single-word form -> index
static var _phrases: Array = []        # [lower-case tokens, index], longest first
static var _token_re: RegEx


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
	# Names made of an adjective and a noun ("Heilendes Licht", "Grauer Wolf") are already declined to stand alone.
	var words := de.split(" ", false)
	if words.size() > 1 and words[1].substr(0, 1) == words[1].substr(0, 1).to_upper():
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


## Weaves German words into `text`. Rich: BBCode colours (status or gender), a hover hint, a link to the word card,
## and the English after a new word (counted in c.de_seen when `track`; `again` when redrawing a counted text).
## Plain: just the words, for buttons and labels. With `once` (a Dictionary kept by the caller), each word is counted
## only the first time it is met (the battle log: once per fight).
static func weave(c: CharacterData, text: String, rich: bool = true, track: bool = false, again: bool = false,
		once: Variant = null) -> String:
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
	var more_help := int(c.german.get("help", 1)) == 1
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
			var seen := int(c.de_seen.get(k, 0)) - (1 if again else 0)
			out += word_bb(c, e, de, again)
			if status(c, e, again) == "new" and (more_help or seen <= 0 or c.de_status.get(k, "") == "new"):
				out += " [color=%s][font_size=15](%s)[/font_size][/color]" % [GLOSS_COLOR, e["gloss"]]
			if track and not counted.has(k) and not (once is Dictionary and (once as Dictionary).has(k)):
				counted[k] = true
				c.de_seen[k] = seen + 1
				if once is Dictionary:
					once[k] = true
		else:
			out += de
		pos = t[1]
	out += text.substr(pos)
	return out


## Every word with a key (woven words and the words of the German lines), for the Journal list: key -> entry.
static func word_index() -> Dictionary:
	_index()
	var out := {}
	for e: Dictionary in _entries:
		out[key(e)] = e
	return out


static func _index() -> void:
	if not _entries.is_empty():
		return
	_token_re = RegEx.create_from_string("[A-Za-zÄÖÜäöüß]+")
	for e: Dictionary in data().get("words", []) + data().get("lexicon", []):
		var k := key(e)
		if _ids.has(k):
			continue
		var id := _entries.size()
		_entries.append(e)
		_ids[k] = id
		var forms: Array = e.get("forms", []).duplicate()
		for f in [e["de"], e.get("de_f", "")]:
			if f == "":
				continue
			var toks := String(f).to_lower().split(" ", false)
			if toks.size() > 1:
				_phrases.append([toks, id])
			else:
				forms.append(toks[0])
		for f in forms:
			if not _forms.has(f) or not _entries[_forms[f]].has("en"):
				_forms[f] = id   # a woven word wins over the lexicon
	_phrases.sort_custom(func(a: Array, b: Array) -> bool: return a[0].size() > b[0].size())


static func entry(id: int) -> Dictionary:
	_index()
	return _entries[id] if id >= 0 and id < _entries.size() else {}


static func id_of(e: Dictionary) -> int:
	_index()
	return int(_ids.get(key(e), -1))


## "known", "learning" or "new". `again`: the word was already counted in this text (redrawing it).
static func status(c: CharacterData, e: Dictionary, again: bool = false) -> String:
	var k := key(e)
	var manual := String(c.de_status.get(k, ""))
	if manual in STATUSES:
		return manual
	var start := start_status(c, e)
	var seen := int(c.de_seen.get(k, 0)) - (1 if again else 0)
	if start == "known" or seen >= KNOWN_SIGHTINGS:
		return "known"
	if start == "learning" or seen >= NEW_SIGHTINGS:
		return "learning"
	return "new"


## A word's colour before any sightings: by how common it is, against the chosen starting level.
static func start_status(c: CharacterData, e: Dictionary) -> String:
	var r := int(e.get("freq", 0))
	var lvl := clampi(int(c.german.get("level", 1)), 0, KNOWN_RANK.size() - 1)
	if r > 0 and r <= KNOWN_RANK[lvl]:
		return "known"
	if r > 0 and r <= LEARNING_RANK[lvl]:
		return "learning"
	return "new"


## Right-click: known -> learning -> new -> known.
static func cycle_status(c: CharacterData, e: Dictionary) -> String:
	var next: String = STATUSES[(STATUSES.find(status(c, e)) + 1) % STATUSES.size()]
	set_status(c, e, next)
	return next


## Pronunciation (IPA) of the form the hero sees.
static func ipa(c: CharacterData, e: Dictionary) -> String:
	if female(c) and e.has("ipa_f"):
		return e["ipa_f"]
	return String(e.get("ipa", ""))


static func set_status(c: CharacterData, e: Dictionary, s: String) -> void:
	if s in STATUSES:
		c.de_status[key(e)] = s
	else:
		c.de_status.erase(key(e))


static func by_gender(c: CharacterData) -> bool:
	return int(c.german.get("colors", 0)) == 1


static func color(c: CharacterData, e: Dictionary, again: bool = false) -> String:
	if not by_gender(c):
		return STATUS_COLORS[status(c, e, again)]
	if female(c) and e.has("de_f"):
		return GENDER_COLORS["f"]
	return GENDER_COLORS.get(String(e.get("g", "")), GENDER_COLORS[""])


## A German word as rich text: its colour, a hover hint, and a link that opens its WordCard.
static func word_bb(c: CharacterData, e: Dictionary, shown: String, again: bool = false) -> String:
	return "[url=w%d][hint=\"%s\"][color=%s]%s[/color][/hint][/url]" % [id_of(e), hint(c, e).replace("\"", "'"),
		color(c, e, again), shown]


## Status counts over the words met so far.
static func counts(c: CharacterData) -> Dictionary:
	var out := {"known": 0, "learning": 0, "new": 0}
	var index := word_index()
	for k in c.de_seen:
		if index.has(k):
			out[status(c, index[k])] += 1
	return out


## A whole German line as rich text, every word we know coloured and clickable. Names stay plain ink.
static func colour_line(c: CharacterData, de: String, track: bool = false, again: bool = false) -> String:
	_index()
	var toks: Array = _token_re.search_all(de)
	var out := ""
	var pos := 0
	var i := 0
	var counted := {}
	while i < toks.size():
		var m: RegExMatch = toks[i]
		if _inside_braces(de, m.get_start()):
			i += 1
			continue
		var id := -1
		var span := 1
		for ph: Array in _phrases:
			if _phrase_at(de, toks, i, ph[0]):
				id = ph[1]
				span = ph[0].size()
				break
		if id < 0:
			id = int(_forms.get(m.get_string().to_lower(), -1))
		if id < 0:
			i += 1
			continue
		var last: RegExMatch = toks[i + span - 1]
		var e: Dictionary = _entries[id]
		out += de.substr(pos, m.get_start() - pos) + word_bb(c, e, de.substr(m.get_start(), last.get_end() - m.get_start()), again)
		var k := key(e)
		if track and not counted.has(k):
			counted[k] = true
			c.de_seen[k] = int(c.de_seen.get(k, 0)) + 1
		pos = last.get_end()
		i += span
	return out + de.substr(pos)


static func _phrase_at(text: String, toks: Array, i: int, words: Array) -> bool:
	if i + words.size() > toks.size():
		return false
	for j in words.size():
		var m: RegExMatch = toks[i + j]
		if m.get_string().to_lower() != words[j]:
			return false
		if j > 0 and text.substr((toks[i + j - 1] as RegExMatch).get_end(), m.get_start() - (toks[i + j - 1] as RegExMatch).get_end()).strip_edges() != "":
			return false
	return true


# --- Übung: a short practice round over the words the hero has met ---

const PRACTICE_RIGHT := 3   # sightings a right answer is worth


## Met words to practise: `prefer` keys first (words from the last fight), then words still being learned
## (fewest sightings first); known words only when nothing else is left.
static func practice_pool(c: CharacterData, prefer: Array = []) -> Array:
	var index := word_index()
	var first: Array = []
	var learning: Array = []
	var known: Array = []
	var seen_keys := {}
	for k in prefer:
		if index.has(k) and not seen_keys.has(k):
			seen_keys[k] = true
			first.append(index[k])
	for k in c.de_seen:
		if not index.has(k) or seen_keys.has(k):
			continue
		seen_keys[k] = true
		(known if status(c, index[k]) == "known" else learning).append(index[k])
	var by_seen := func(a: Dictionary, b: Dictionary) -> bool:
		return int(c.de_seen.get(key(a), 0)) < int(c.de_seen.get(key(b), 0))
	learning.sort_custom(by_seen)
	known.sort_custom(by_seen)
	return first + learning + known


## Up to `n` questions: {key, entry, options: [4 English glosses], answer: index of the right one}.
static func practice_round(c: CharacterData, n: int, rng: RandomNumberGenerator, prefer: Array = []) -> Array:
	return _questions(practice_pool(c, prefer), n, rng)


## Rast's round: the words you are learning first, then (so a new hero can rest too) the commonest words you have
## not met yet, A1 before A2.
static func rast_round(c: CharacterData, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := practice_pool(c)
	if pool.size() < n:
		var fresh: Array = data().get("words", []).filter(func(e: Dictionary) -> bool: return not c.de_seen.has(key(e)))
		fresh.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if String(a.get("cefr", "")) != String(b.get("cefr", "")):
				return String(a.get("cefr", "")) < String(b.get("cefr", ""))
			return int(a.get("freq", 0)) < int(b.get("freq", 0)))
		pool += fresh.slice(0, n - pool.size())
	return _questions(pool, n, rng)


static func _questions(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var glosses: Array = []
	for e: Dictionary in data().get("words", []):
		var gl := String(e["gloss"])
		if not gl in glosses:
			glosses.append(gl)
	var out: Array = []
	for e: Dictionary in pool.slice(0, n):
		var right := String(e["gloss"])
		var others: Array = glosses.filter(func(g: String) -> bool: return g != right)
		var opts: Array = [right]
		while opts.size() < 4 and not others.is_empty():
			opts.append(others.pop_at(rng.randi_range(0, others.size() - 1)))
		for i in range(opts.size() - 1, 0, -1):   # shuffle with the given rng (tests stay repeatable)
			var j := rng.randi_range(0, i)
			var t: String = opts[i]
			opts[i] = opts[j]
			opts[j] = t
		out.append({"key": key(e), "entry": e, "options": opts, "answer": opts.find(right)})
	return out


## A right answer counts as extra sightings; a wrong one pulls the word back to "learning".
## Words the player marked by hand keep their mark.
static func practice_answer(c: CharacterData, e: Dictionary, right: bool) -> void:
	var k := key(e)
	var manual := String(c.de_status.get(k, "")) in STATUSES
	var seen := int(c.de_seen.get(k, 0))
	if right:
		c.de_seen[k] = seen + PRACTICE_RIGHT
	elif not manual:
		c.de_seen[k] = clampi(seen, NEW_SIGHTINGS, KNOWN_SIGHTINGS - PRACTICE_RIGHT)
		if start_status(c, e) == "known":
			c.de_status[k] = "learning"


# --- numbers, for haggling ---

const _ONES := ["null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf",
	"dreizehn", "vierzehn", "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn"]
const _TENS := ["", "", "zwanzig", "dreißig", "vierzig", "fünfzig", "sechzig", "siebzig", "achtzig", "neunzig"]


## A number in German words, as one word the way it is written: 42 "zweiundvierzig", 112 "hundertzwölf",
## 1350 "tausenddreihundertfünfzig".
static func number_word(n: int) -> String:
	if n < 0:
		return "minus " + number_word(-n)
	if n < 20:
		return _ONES[n]
	if n < 100:
		var u := n % 10
		var t: String = _TENS[n / 10]
		return t if u == 0 else ("ein" if u == 1 else _ONES[u]) + "und" + t
	if n < 1000:
		var h := n / 100
		var rest := n % 100
		return ("" if h == 1 else _ONES[h]) + "hundert" + ("" if rest == 0 else number_word(rest))
	var th := n / 1000
	var r := n % 1000
	return ("" if th == 1 else number_word(th)) + "tausend" + ("" if r == 0 else number_word(r))
