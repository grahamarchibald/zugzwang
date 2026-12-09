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
var enemies: Dictionary = {}
var talents: Dictionary = {}
var encounters: Array = []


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
	talents = _load_table(dir + "/talents.json")
	var enc: Variant = _load_json(dir + "/encounters.json")
	encounters = enc if enc is Array else []


func get_skill(id: String) -> Dictionary:
	return _lookup(skills, id, "skill")


func get_status(id: String) -> Dictionary:
	return _lookup(statuses, id, "status")


func get_item(id: String) -> Dictionary:
	return _lookup(items, id, "item")


func get_enemy(id: String) -> Dictionary:
	return _lookup(enemies, id, "enemy")


func get_class_def(id: String) -> Dictionary:
	return _lookup(classes, id, "class")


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
