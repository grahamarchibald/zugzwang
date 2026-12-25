class_name Tips
extends RefCounted
## 0.65 first-time tips (data/tips.json, docs/PLAN_BAG_TIPS.md). A tip shows once per hero, the first time its trigger
## fires: trigger() queues it, and the scene's TipHost shows the queued ones one at a time, never while a dialogue,
## a menu or the foe's turn is on screen, with at least GAP seconds between cards. Turning tips off empties the queue;
## "Show all again" forgets which were seen.

const PATH := "res://data/tips.json"
const GAP := 20.0

static var _tips: Array = []
static var _by_id: Dictionary = {}
## Tip ids waiting to be shown, oldest first.
static var queue: Array = []
## When the last card went up (seconds, Tips.now()).
static var last_shown := -1.0e9


static func all() -> Array:
	if _tips.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			_tips = d.get("tips", [])
			for t: Dictionary in _tips:
				_by_id[String(t["id"])] = t
	return _tips


static func get_tip(id: String) -> Dictionary:
	all()
	return _by_id.get(id, {})


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Queues a tip the first time its moment comes. True if it was queued.
static func trigger(c: CharacterData, id: String) -> bool:
	if c == null or not c.tips_on or c.tips_seen.has(id) or queue.has(id) or get_tip(id).is_empty():
		return false
	queue.append(id)
	return true


## The next tip to show in `scene` (world, battle or choice), or {}. It counts as seen from here on.
static func pop_ready(c: CharacterData, scene: String, t: float = now()) -> Dictionary:
	if c == null or not c.tips_on:
		queue.clear()
		return {}
	if t - last_shown < GAP:
		return {}
	for i in queue.size():
		var id := String(queue[i])
		var tip := get_tip(id)
		if c.tips_seen.has(id):
			queue.remove_at(i)
			return {}
		if String(tip.get("scene", "world")) == scene:
			queue.remove_at(i)
			c.tips_seen[id] = true
			last_shown = t
			return tip
	return {}


static func set_on(c: CharacterData, on: bool) -> void:
	c.tips_on = on
	if not on:
		queue.clear()


## "Show all tips again": forgets the seen ones and turns tips on.
static func reset(c: CharacterData) -> void:
	c.tips_seen.clear()
	c.tips_on = true
	queue.clear()
	last_shown = -1.0e9


## The tips this hero has seen, in the order of data/tips.json (the Journal's Tips page).
static func seen(c: CharacterData) -> Array:
	return all().filter(func(t: Dictionary) -> bool: return c.tips_seen.has(String(t["id"])))
