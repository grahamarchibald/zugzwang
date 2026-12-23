class_name GameDB
extends RefCounted
## Loads and caches all game data from res://data/*.json.
## Pure data access: no scene or autoload dependencies, so tests can use it headless.

const DATA_DIR := "res://data"

static var _instance: GameDB = null

var classes: Dictionary = {}
var skills: Dictionary = {}
var statuses: Dictionary = {}
var items: Dictionary = {}
## Where heirlooms come from: [{"item", "enemy", "chance"}] (data/heirlooms.json).
var heirloom_drops: Array = []
var enemies: Dictionary = {}
## Dungeons (data/dungeons.json): a chain of rooms fought back to back, health and mana carried over.
var dungeons: Dictionary = {}
var talents: Dictionary = {}
var story: Dictionary = {}
## Flattened quest list in story order: each quest dict gets "zone_id", "zone_name", "chapter_id".
var quests: Array = []
var _quest_index: Dictionary = {}
## Exploration screens (data/maps.json, written by tools/build_world.py): screen id -> screen dict.
var maps: Dictionary = {}
## Where a new game starts ({map, at}) and each area's colour for the map view.
var world_start: Dictionary = {"map": "abbey_yard", "at": [560, 720]}
var areas: Dictionary = {}
## German reader mode: words, lines and buttons (data/german.json, written by tools/build_german.py).
var german: Dictionary = {}
## Specialisations (data/specs.json, written by tools/build_specs.py): spec id -> spec dict. Their skills, statuses
## and kit items are merged into the tables above.
var specs: Dictionary = {}
## The Duel Hall (data/duel_hall.json, written by tools/build_duel_hall.py): tiers, duellists, rival, modifiers, stock.
var duel: Dictionary = {}


static func get_db() -> GameDB:
	if _instance == null:
		_instance = GameDB.new()
		_instance.load_all(DATA_DIR)
	return _instance


## Forces a reload (e.g. after editing JSON while the game runs).
static func reload() -> GameDB:
	_instance = null
	return get_db()


func load_all(dir: String) -> void:
	classes = _load_table(dir + "/classes.json")
	skills = _load_table(dir + "/skills.json")
	statuses = _load_table(dir + "/statuses.json")
	items = _load_table(dir + "/items.json")
	enemies = _load_table(dir + "/enemies.json")
	dungeons = _load_table(dir + "/dungeons.json")
	talents = _load_table(dir + "/talents.json")
	var st: Variant = _load_json(dir + "/story.json")
	story = st if st is Dictionary else {}
	quests = []
	_quest_index = {}
	for chapter in story.get("chapters", []):
		for zone in chapter.get("zones", []):
			for q in zone.get("quests", []):
				q["zone_id"] = zone["id"]
				q["zone_name"] = zone["name"]
				q["chapter_id"] = chapter["id"]
				_quest_index[q["id"]] = q
				quests.append(q)
	var sp: Variant = _load_json(dir + "/specs.json")
	if sp is Dictionary:
		for pair: Array in [["skills", skills], ["statuses", statuses], ["items", items], ["specs", specs]]:
			var src: Dictionary = (sp as Dictionary).get(pair[0], {})
			var into: Dictionary = pair[1]
			for key in src.keys():
				if into.has(key):
					push_error("specs.json %s '%s' clashes with an existing one" % [pair[0], key])
				into[key] = src[key]
				into[key]["id"] = key
	# Heirlooms (0.50): hand-made legendary items in data/heirlooms.json, merged into the item table.
	var hl: Variant = _load_json(dir + "/heirlooms.json")
	if hl is Dictionary:
		heirloom_drops = (hl as Dictionary).get("drops", [])
		var hitems: Dictionary = (hl as Dictionary).get("items", {})
		for key in hitems.keys():
			if items.has(key):
				push_error("heirlooms.json item '%s' clashes with an existing one" % key)
			items[key] = hitems[key]
			items[key]["id"] = key
			items[key]["rarity"] = "legendary"
	var de: Variant = _load_json(dir + "/german.json")
	german = de if de is Dictionary else {}
	var dh: Variant = _load_json(dir + "/duel_hall.json")
	duel = dh if dh is Dictionary else {}
	var mp: Variant = _load_json(dir + "/maps.json")
	if mp is Dictionary:
		maps = mp.get("maps", {})
		world_start = mp.get("start", world_start)
		areas = mp.get("areas", {})
		for key in maps.keys():
			maps[key]["id"] = key


func get_skill(id: String) -> Dictionary:
	return _lookup(skills, id, "skill")


func get_status(id: String) -> Dictionary:
	return _lookup(statuses, id, "status")


func get_item(id: String) -> Dictionary:
	return _lookup(items, id, "item")


func get_dungeon(id: String) -> Dictionary:
	return dungeons.get(id, {})


## A dungeon room's foes at their levels (the dungeon's level plus each foe's offset): [[enemy id, level], ...].
func room_foes(dungeon_id: String, room: int) -> Array:
	var d := get_dungeon(dungeon_id)
	var rooms: Array = d.get("rooms", [])
	if room < 0 or room >= rooms.size():
		return []
	var out: Array = []
	for e: Array in rooms[room].get("enemies", []):
		out.append([String(e[0]), maxi(1, int(d.get("level", 1)) + int(e[1]))])
	return out


func get_enemy(id: String) -> Dictionary:
	return _lookup(enemies, id, "enemy")


func get_class_def(id: String) -> Dictionary:
	return _lookup(classes, id, "class")


func get_spec(id: String) -> Dictionary:
	return _lookup(specs, id, "spec")


## A spec with one of its paths applied. `key` is "spec" or "spec:path" (the Hunter: "hunter" is the bow, its default
## path, "hunter:blade" the blade). A spec's own keys are its default path; another path's keys replace them.
func get_spec_variant(key: String) -> Dictionary:
	var parts := key.split(":")
	var sp := get_spec(parts[0])
	var paths: Dictionary = sp.get("paths", {})
	if paths.is_empty():
		return sp
	var pid: String = parts[1] if parts.size() > 1 and paths.has(parts[1]) else String(sp.get("default_path", ""))
	var out := sp.duplicate()
	for k in paths.get(pid, {}):
		out[k] = paths[pid][k]
	out["path"] = pid
	out["id"] = spec_key(parts[0], pid)
	return out


## "hunter" for a spec's default path (or a spec without paths), "hunter:blade" for another.
func spec_key(sid: String, path: String) -> String:
	var sp: Dictionary = specs.get(sid, {})
	if path == "" or not sp.get("paths", {}).has(path) or path == String(sp.get("default_path", "")):
		return sid
	return "%s:%s" % [sid, path]


## Every spec of a class, each path as its own entry (with "id" its key), in data order.
func specs_for(class_id: String) -> Array:
	var out: Array = []
	for sid in specs.keys():
		if specs[sid].get("class", "") != class_id:
			continue
		var paths: Dictionary = specs[sid].get("paths", {})
		if paths.is_empty():
			out.append(specs[sid])
		for pid in paths:
			out.append(get_spec_variant("%s:%s" % [sid, pid]))
	return out


## The keys of every spec and path ("shieldwall", ..., "hunter", "hunter:blade", ...).
func spec_keys() -> Array:
	var out: Array = []
	for cid in classes:
		for sp in specs_for(cid):
			out.append(String(sp["id"]))
	return out


func get_quest(id: String) -> Dictionary:
	return _lookup(_quest_index, id, "quest")


func get_map(id: String) -> Dictionary:
	return _lookup(maps, id, "map")


func get_speaker(id: String) -> Dictionary:
	return story.get("speakers", {}).get(id, {"name": id.capitalize(), "color": "#cccccc"})


func zones() -> Array:
	var out: Array = []
	for chapter in story.get("chapters", []):
		out.append_array(chapter.get("zones", []))
	return out


func get_talent_tree(class_id: String) -> Dictionary:
	return _lookup(talents, class_id, "talent tree")


func _lookup(table: Dictionary, id: String, what: String) -> Dictionary:
	if id == "" or not table.has(id):
		if id != "":
			push_error("Unknown %s: %s" % [what, id])
		return {}
	return table[id]


static func _load_table(path: String) -> Dictionary:
	var data: Variant = _load_json(path)
	if not (data is Dictionary):
		push_error("Expected a JSON object in %s" % path)
		return {}
	var table: Dictionary = data
	for key in table.keys():
		if table[key] is Dictionary:
			table[key]["id"] = key
	return table


static func _load_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s" % path)
		return null
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("JSON error in %s (line %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
