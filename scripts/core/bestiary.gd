class_name Bestiary
extends RefCounted
## 0.64: the Bestiary, a numbered book of every foe, kept in the Journal. A foe is "seen" once you have fought it,
## "beaten" once you have won, and "mastered" after MASTERED wins (its drop chances show). Each entry carries its
## German name with the parts it is made of, one grammar point, a note on folklore or word history, and an example
## sentence (data/bestiary.json, written by tools/build_bestiary.py); the field notes (level, health, weaknesses,
## moves, where it is found, what it drops) come from the game's own data, so they never go stale.

const PATH := "res://data/bestiary.json"
const MASTERED := 5
## Rank shown as a chip, from the start of the foe's description ("BOSS. A troll named Rod...").
const RANKS := ["MINI-BOSS", "BOSS", "RARE", "SPAR"]
## Names said without an article (proper names, or names that already start with one).
const NO_ARTICLE := ["Der ", "Die ", "Das ", "Ein ", "Eine "]

## 0.69 earned intent: beat a kind of foe this many times and you know its habits (its next move shows in fights).
## A Hunter reads tracks: one win is enough. Bosses never show their everyday moves (only the wind-ups everyone
## can see), except on Story, where every foe's next move shows.
const HABITS := 3
const HABITS_HUNTER := 1
const READER_SPEC := "hunter"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {"families": [], "entries": []}
	return _data


static func entries() -> Array:
	return data()["entries"]


static func entry(enemy_id: String) -> Dictionary:
	for e: Dictionary in entries():
		if e["id"] == enemy_id:
			return e
	return {}


static func family(fam_id: String) -> Dictionary:
	for f: Dictionary in data()["families"]:
		if f["id"] == fam_id:
			return f
	return {}


## "unknown", "seen", "beaten" or "mastered".
static func state(c: CharacterData, enemy_id: String) -> String:
	var wins := int(c.victories.get(enemy_id, 0))
	if wins >= MASTERED:
		return "mastered"
	if wins > 0:
		return "beaten"
	return "seen" if c.foes_seen.has(enemy_id) else "unknown"


static func habits_need(c: CharacterData) -> int:
	return HABITS_HUNTER if c != null and c.spec_id == READER_SPEC else HABITS


static func sees_all(c: CharacterData) -> bool:
	return c == null or c.difficulty == "story"


## True if the hero can read this foe's next move (bosses: only on Story).
static func knows_habits(c: CharacterData, enemy_id: String) -> bool:
	if sees_all(c):
		return true
	if bool(GameDB.get_db().get_enemy(enemy_id).get("boss", false)):
		return false
	return int(c.victories.get(enemy_id, 0)) >= habits_need(c)


## Wins still needed before a foe's habits are known (0 once known; -1 for a boss, which never shows them).
static func habits_left(c: CharacterData, enemy_id: String) -> int:
	if knows_habits(c, enemy_id):
		return 0
	if bool(GameDB.get_db().get_enemy(enemy_id).get("boss", false)):
		return -1
	return habits_need(c) - int(c.victories.get(enemy_id, 0))


static func known_foes(c: CharacterData) -> Dictionary:
	var out := {}
	if c == null:
		return out
	for k: Variant in c.victories.keys():
		if knows_habits(c, String(k)):
			out[String(k)] = true
	return out


## Marks foes as met (battle start). Returns the ids that were new.
static func see(c: CharacterData, enemy_ids: Array) -> Array:
	var fresh: Array = []
	for id: Variant in enemy_ids:
		var k := String(id)
		if k != "" and not entry(k).is_empty() and not c.foes_seen.has(k):
			c.foes_seen[k] = true
			fresh.append(k)
	return fresh


static func counts(c: CharacterData) -> Dictionary:
	var out := {"total": entries().size(), "seen": 0, "beaten": 0, "mastered": 0, "unread": 0}
	for e: Dictionary in entries():
		var s := state(c, e["id"])
		if s != "unknown":
			out["seen"] += 1
		if s == "beaten" or s == "mastered":
			out["beaten"] += 1
			if not c.bestiary_read.has(e["id"]):
				out["unread"] += 1
		if s == "mastered":
			out["mastered"] += 1
	return out


## A beaten foe whose page you have not opened yet shows "NEW".
static func is_unread(c: CharacterData, enemy_id: String) -> bool:
	var s := state(c, enemy_id)
	return (s == "beaten" or s == "mastered") and not c.bestiary_read.has(enemy_id)


static func mark_read(c: CharacterData, enemy_id: String) -> void:
	if is_unread(c, enemy_id):
		c.bestiary_read[enemy_id] = true


## The German name as you'd say it: "der Koboldgräber", "die Grubenfledermaus", but "Goldknopf" and "Der Draugr".
static func german(e: Dictionary) -> String:
	var de := String(e["de"])
	if e.get("name", false):
		return de
	for a: String in NO_ARTICLE:
		if de.begins_with(a):
			return de
	return "%s %s" % [Deutsch.ARTICLES.get(String(e["g"]), ""), String(e.get("def", de))]


## ["BOSS", "A troll named Rod. Twice a man's height..."]: the rank chip and the description without it.
static func rank_and_text(enemy: Dictionary) -> Array:
	var text := String(enemy.get("description", ""))
	for r: String in RANKS:
		if text.begins_with(r + ". "):
			return [r, text.substr(r.length() + 2)]
	return ["", text]


## Where you meet it: screens it roams, quests it is fought in, bounties and delves.
static func where(enemy_id: String) -> Array:
	var db := GameDB.get_db()
	var out: Array = []
	for mid: String in db.maps:
		for f: Dictionary in db.maps[mid].get("foes", []):
			if String(f.get("enemy", "")) == enemy_id:
				_add(out, String(db.maps[mid].get("name", mid)))
	for q: Dictionary in db.quests:
		for s: Dictionary in q.get("steps", []):
			if String(s.get("type", "")) == "battle" and String(s.get("enemy", "")) == enemy_id:
				_add(out, "%s (%s)" % [String(q.get("name", "")), String(db.maps.get(String(s.get("map", "")), {}).get("name", "story"))] if s.has("map") else String(q.get("name", "")))
	var bounties: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/bounties.json"))
	if bounties is Dictionary:
		for b: Dictionary in bounties.get("contracts", []):
			if String(b.get("enemy", "")) == enemy_id and String(b.get("type", "")) in ["elite", "rare"]:
				_add(out, "Bounty: %s" % String(b.get("name", b.get("title", ""))))
	for did: String in db.dungeons:
		var d: Dictionary = db.dungeons[did]
		for room: Dictionary in d.get("rooms", []):
			for foe: Array in room.get("enemies", []):
				if String(foe[0]) == enemy_id:
					_add(out, String(d.get("name", did)))
	return out


static func _add(out: Array, s: String) -> void:
	if s != "" and not out.has(s):
		out.append(s)


## Its moves by name.
static func moves(enemy: Dictionary) -> Array:
	var out: Array = []
	for sid: Variant in enemy.get("skills", []):
		var sk := GameDB.get_db().get_skill(String(sid))
		_add(out, String(sk.get("name", String(sid).capitalize())))
	return out


## "Weak to holy (+25%)", "Resists physical (-15%)".
static func weak_text(enemy: Dictionary) -> Array:
	var out: Array = []
	var w: Dictionary = enemy.get("weak_to", {})
	for k: String in w:
		var v := float(w[k])
		out.append("%s %s (%+d%%)" % ["Weak to" if v > 0 else "Resists", k, roundi(v * 100.0)])
	return out


## What it can drop: [[item name, chance]] (chance shown once mastered).
static func drops(c: CharacterData, enemy: Dictionary) -> Array:
	var out: Array = []
	for d: Dictionary in enemy.get("loot", []):
		if d.has("class") and String(d["class"]) != c.class_id:
			continue
		var it := GameDB.get_db().get_item(String(d.get("item", "")))
		if not it.is_empty():
			out.append([String(it.get("name", d["item"])), float(d.get("chance", 1.0)), it])
	return out


## The word-list entry for a German word or name, if the game teaches it ({} if not): "der Kobold" -> Kobold.
static func word_for(de: String) -> Dictionary:
	var bare := de
	for a: String in ["der ", "die ", "das "]:
		if bare.to_lower().begins_with(a):
			bare = bare.substr(a.length())
	var d := Deutsch.data()
	for e: Dictionary in d.get("words", []) + d.get("lexicon", []):
		if String(e.get("de", "")) == bare:
			return e
	return {}
