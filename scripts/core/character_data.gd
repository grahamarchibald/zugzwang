class_name CharacterData
extends RefCounted
## A player's persistent character: class, level, stat/talent allocation, gear, inventory.
## Converts itself into a battle Fighter via to_fighter().

const MAX_LEVEL := 15  # 0.67: Chapter 2 raises the cap from 10 (final cap 30, see docs/ROADMAP.md)
## 0.67: the level-10 loop (delve tiers, the bounty board, boss-set drops) still opens here and scales with your level
## past it; only renown waits for MAX_LEVEL.
const ENDGAME_LEVEL := 10
const STAT_POINTS_PER_LEVEL := 3
## Specialisations are chosen around this level; masteries grow from here (see tools/build_specs.py).
const SPEC_LEVEL := 5
const CORE_STATS := ["iron", "salt", "flame", "tide"]
## The names players see (0.73.1). The ids stay as they were in 0.17, so old saves and every data file still fit.
const STAT_NAMES := {"iron": "Strength", "salt": "Constitution", "flame": "Intellect", "tide": "Agility"}
const STAT_GERMAN := {"iron": "Stärke", "salt": "Konstitution", "flame": "Verstand", "tide": "Geschick"}
## 0.36: armour split into head, shoulders, chest and back (cloaks). Head and shoulders come late (levels 6-8, from bosses).
const SLOTS := ["main_hand", "off_hand", "ranged", "head", "shoulder", "chest", "back", "trinket"]
const SLOT_NAMES := {"main_hand": "Main Hand", "off_hand": "Off Hand", "ranged": "Ranged", "head": "Head", "shoulder": "Shoulders",
	"chest": "Chest", "back": "Back", "trinket": "Trinket"}
## Shots per fight with a ranged weapon (Agility 15, the Hunter and some epics add more).
const BASE_SHOTS := 3
const UNIVERSAL_SKILLS := ["strike", "defend", "use_potion"]
const STARTING_POTIONS := 3
const BUILD_SLOTS := 3

var char_name: String = "Hero"
var class_id: String = "warrior"
var level: int = 1
var xp: int = 0
var credits: int = 0
var stat_alloc: Dictionary = {"iron": 0, "salt": 0, "flame": 0, "tide": 0}
var talents: Dictionary = {}
## Specialisation (data/specs.json), chosen in "The Second Piece"; "" until then.
var spec_id: String = ""
## The spec's pick-one-of-three rows: row level (as a String) -> chosen option id.
var spec_picks: Dictionary = {}
## The spec's path, for a spec that has them (the Hunter: "bow" or "blade"); "" is the default path.
var spec_path: String = ""
var equipped: Dictionary = {"main_hand": "", "off_hand": "", "ranged": "", "head": "", "shoulder": "", "chest": "", "back": "", "trinket": ""}
## Unequipped items and consumables: item_id -> count.
var inventory: Dictionary = {}
## How many slots the bag has (BAG_START; bigger bags are bought at Udo's and in Eisenfurt).
var bag_slots: int = BAG_START
## Talent resets paid for so far (the first reset is free; see talent_reset_cost).
var talent_resets: int = 0
## Rolled items (Loot): instance id "<base>#<hex>" -> {"base", "bonus": {stat: amount}, "suffix"}.
var rolled: Dictionary = {}
## Mühlbach shops: {"restock": quests done when stocked, "sold": [special ids bought], "haggled": {offer id: "won"/"lost"}}.
var shop_state: Dictionary = {}
## enemy_id -> number of wins.
var victories: Dictionary = {}
## 0.64 Bestiary: foes you have fought (enemy_id -> true) and beaten foes whose page you have opened.
var foes_seen: Dictionary = {}
var bestiary_read: Dictionary = {}
## 0.65 bag (scripts/core/bag.gd): locked item ids, when each kind of item came into the bag (for "Newest"), and the
## bag grid's filter and sort.
var locked: Dictionary = {}
var acquired: Dictionary = {}
var acquire_seq := 0
var bag_view: Dictionary = {}
## 0.65 first-time tips (scripts/core/tips.gd): on or off for this hero, and the ones already shown. Off by default
## since 0.68 (Journal → Tips or Settings turns them on).
var tips_on := false
var tips_seen: Dictionary = {}
## Story progress: quest_id -> index of the next step to play; finished quest ids; story flags.
var quest_steps: Dictionary = {}
var quests_done: Array = []
## 0.48: side quests are offered, not forced on you. Accepted side quests (quest id -> true); abandoning removes the
## mark but keeps quest_steps and quest_progress, so taking it up again carries on where you left off.
var quests_taken: Dictionary = {}
## The quest tracker: quests pinned by hand (in order, up to TRACK_MAX) and quests taken off it by hand.
var track_pin: Array = []
var track_off: Dictionary = {}
## 0.48.1: hide the ! and ? over givers of side quests you aren't tracking (on the screen and the map).
var hide_untracked := false
## 0.49 level-10 loop: renown (XP past the cap, see Renown), the bounty board (see Bounties) and the best delve
## tier cleared per dungeon ("kupferberg" → 3).
var renown_xp := 0
var renown_gained := 0   # ranks gained by the last add_xp (for the results screen); not saved
var bounty: Dictionary = {}
var delve_best: Dictionary = {}
## 0.48.1 play clock: seconds actually played (idle time doesn't count), in all and per level ("3" → seconds).
var play_seconds := 0.0
var level_seconds: Dictionary = {}
const TRACK_MAX := 3
## Quest goals ("goals" steps: kill / collect / search / visit): quest id -> {"counts": [per goal], "found": ["g:s"]}.
var quest_progress: Dictionary = {}
## Quest progress from the last fight, for the world to show ("Wolf pelts 2/3"); not saved.
var progress_notes: Array = []
## The screen your hearth stone (Herdstein) takes you back to: the last inn or healer you rested with.
var home_map: String = "abbey_garden"
var flags: Dictionary = {}
## Paper-doll customisation (skin / hair colour hex strings).
var appearance: Dictionary = {"skin": "#e8c39e", "hair": "#5a3a22"}
## German reader mode (see Deutsch): level -1 off, 0 A0, 1 A1, 2 A2, 3 B1; pace 0-2; help 0-1.
var german: Dictionary = {"level": -1, "pace": 1, "help": 1, "colors": 0}
## German words met so far: Deutsch.key -> times seen.
var de_seen: Dictionary = {}
## Word status set by hand in a WordCard: Deutsch.key -> "known" / "learning" / "new".
var de_status: Dictionary = {}
## Where the character stands in the overworld ("" = the starting map's spawn point).
var map_id: String = ""
## Where the character stands on that screen, in canvas pixels (see data/maps.json).
var map_pos: Vector2 = Vector2.ZERO
## Health and mana carried between fights, as fractions of the maximum. They refill out of combat over
## REGEN_SECONDS, at once when resting at an inn or with a healer, and battles start from them.
var hp_frac: float = 1.0
var mana_frac: float = 1.0
const REGEN_SECONDS := 60.0
## Screens the hero has walked onto, and screens townsfolk have told them about (the map shows only what is known:
## these, the places of quests begun, and, faintly, the screens next to where the hero stands).
var explored: Array = []
var heard_of: Array = []
## Loot still lying on the last enemy you beat: {"coins": int, "items": [item ids]} (empty once taken). Taking it puts
## everything in the bag, never on the hero, and marks the items as new.
var unclaimed: Dictionary = {}
## Items in the bag not looked at yet (the Journal shows them as NEW; the HUD's Journal button has a dot).
var new_items: Array = []
## Story / Normal / Hardcore (Difficulty). Hardcore is fixed when the hero is made; Story and Normal can be swapped.
var difficulty: String = Difficulty.DEFAULT
## The Duel Hall in Eisenfurt (DuelHall): joined, rank (tier index; 0 = Bauer), beaten (duellist id -> wins), rival
## (rival bouts won), marken, week (the last week a weekly bonus was paid), wins, losses.
var duel: Dictionary = {}
## Hardcore only: how the hero fell ({"enemy", "level", "place", "date"}); empty while alive. A fallen hero can't be played.
var fallen: Dictionary = {}
## Three saved builds per hero (0.43): each {} when empty, or {"name", "talents", "spec_picks", "stat_alloc", "equipped"}.
var saved_builds: Array = [{}, {}, {}]
## Talent allocations paid for so far (starts with one blank {}; pay_talent_reset adds another {}), so swapping saved
## builds is free while changing spent talents by hand still requires paying talent_reset_cost().
var paid_trees: Array = [{}]
static var _speaker_maps: Dictionary = {}


static func create(p_name: String, p_class: String) -> CharacterData:
	var c := CharacterData.new()
	c.char_name = p_name if p_name.strip_edges() != "" else "Hero"
	c.class_id = p_class
	var gear: Dictionary = c.class_def().get("starting_gear", {})
	for slot in gear.keys():
		c.equipped[slot] = gear[slot]
	c.inventory["health_potion"] = STARTING_POTIONS
	return c


func db() -> GameDB:
	return GameDB.get_db()


func class_def() -> Dictionary:
	return db().get_class_def(class_id)


# --------------------------------------------------------------------------- XP and levels

## XP to go from `lvl` to the next. 0.36 slowed the pace by 40% (and moved every content level from 4 up one down to
## match), so Chapter 1 ends around level 8-9 and each level, talent point and gear step counts for more.
const XP_PACE := 1.4

static func xp_for_level(lvl: int) -> int:
	return int(round((60 * lvl + 20 * lvl * lvl) * XP_PACE))


func xp_to_next() -> int:
	return 0 if level >= MAX_LEVEL else xp_for_level(level)


## Adds XP and returns how many levels were gained.
func add_xp(amount: int) -> int:
	renown_gained = 0
	if level >= MAX_LEVEL:
		renown_gained = Renown.add(self, amount)   # past the cap XP counts as renown
		return 0
	xp += amount
	var gained := 0
	while level < MAX_LEVEL and xp >= xp_for_level(level):
		xp -= xp_for_level(level)
		level += 1
		gained += 1
	if level >= MAX_LEVEL:
		renown_gained = Renown.add(self, xp)   # what's left over on reaching the cap starts your renown
		xp = 0
	return gained


# --------------------------------------------------------------------------- stat points

func stat_points_total() -> int:
	return (level - 1) * STAT_POINTS_PER_LEVEL


func stat_points_unspent() -> int:
	var spent := 0
	for s in CORE_STATS:
		spent += int(stat_alloc.get(s, 0))
	return stat_points_total() - spent


func allocate_stat(stat: String) -> bool:
	if not CORE_STATS.has(stat) or stat_points_unspent() <= 0:
		return false
	stat_alloc[stat] = int(stat_alloc.get(stat, 0)) + 1
	return true


## Final stats as they would be with `extra` attribute points added ({stat: points}); nothing changes (0.48 preview).
func stats_with(extra: Dictionary) -> Dictionary:
	var keep := stat_alloc.duplicate()
	for st: String in extra:
		stat_alloc[st] = int(stat_alloc.get(st, 0)) + int(extra[st])
	var out := final_stats()
	stat_alloc = keep
	return out


## A sensible way to spend `points` (0.48 "Recommended"): the class's main stat up to its last threshold (45), then
## the second stat it cares about up to its next threshold, then the main stat again.
func recommended_points(points: int) -> Dictionary:
	var pri: Array = class_def().get("stat_priority", ["iron", "salt"])
	var main := String(pri[0])
	var second := main
	for st in pri:
		if String(st) != main:
			second = String(st)
			break
	var plan := {}
	for i in points:
		var now := stats_with(plan)
		var pick := main
		if float(now[main]) >= 45.0 and second != main:
			var nxt := StatThresholds.next_for(second, float(now[second]))
			if not nxt.is_empty():
				pick = second
		plan[pick] = int(plan.get(pick, 0)) + 1
	return plan


func reset_stats() -> void:
	for s in CORE_STATS:
		stat_alloc[s] = 0


## Spends all unspent points following the class's stat_priority (used by the simulator).
func auto_allocate() -> void:
	var prio: Array = class_def().get("stat_priority", ["iron"])
	var i := 0
	while stat_points_unspent() > 0:
		allocate_stat(prio[i % prio.size()])
		i += 1


# --------------------------------------------------------------------------- class choice

const WANDERER := "wanderer"
const PATH_QUEST := "q_path"


func is_wanderer() -> bool:
	return class_id == WANDERER


## Takes up a class (from the Wanderer, or later a change of path): its skills for your level unlock, talents open,
## and every attribute and talent point comes back to spend again. Health and mana are full.
func choose_class(cid: String) -> bool:
	if db().get_class_def(cid).is_empty() or cid == class_id:
		return false
	class_id = cid
	reset_stats()
	talents.clear()
	paid_trees = [{}]
	spec_id = ""
	spec_path = ""
	spec_picks.clear()
	restore()
	return true


# --------------------------------------------------------------------------- talents

func talent_tree() -> Dictionary:
	if not db().talents.has(class_id):
		return {"name": "Locked", "nodes": [], "tier_requirements": []}
	return db().get_talent_tree(class_id)


## Talent points (0.36): none while a Wanderer; one the moment a class is chosen (level 4 or earlier), then one per level
## from level 5, so level 10 has 7 and level 15 has 12. Each point is a decision, not a backlog.
const TALENT_FREE_LEVELS := 3
const KEYSTONE_LEVEL := 10

func talent_points_total() -> int:
	return maxi(1, level - TALENT_FREE_LEVELS)


func talent_points_spent() -> int:
	var n := 0
	for k in talents.keys():
		n += int(talents[k])
	return n


func talent_points_unspent() -> int:
	if not db().talents.has(class_id):
		return 0   # a Wanderer banks its points until it chooses a class
	return talent_points_total() - talent_points_spent()


func talent_rank(node_id: String) -> int:
	return int(talents.get(node_id, 0))


func talent_node(node_id: String) -> Dictionary:
	for n in talent_tree().get("nodes", []):
		if n["id"] == node_id:
			return n
	return {}


func tier_requirement(tier: int) -> int:
	var reqs: Array = talent_tree().get("tier_requirements", [0])
	return int(reqs[mini(tier, reqs.size() - 1)])


func can_learn_talent(node_id: String) -> Dictionary:
	var node := talent_node(node_id)
	if node.is_empty():
		return {"ok": false, "reason": "Unknown talent"}
	if talent_rank(node_id) >= int(node.get("max_rank", 1)):
		return {"ok": false, "reason": "Max rank"}
	if talent_points_unspent() <= 0:
		return {"ok": false, "reason": "No talent points"}
	var tier := int(node.get("tier", 0))
	var need := tier_requirement(tier)
	if talent_points_spent() < need:
		return {"ok": false, "reason": "Spend %d points in the tree first" % need}
	if tier > 0 and column_points(String(node.get("theme", "")), gate_tier(String(node.get("theme", "")), tier)) <= 0:
		return {"ok": false, "reason": "Needs a %s talent from the row above" % theme_name(String(node.get("theme", "")))}
	if int(node.get("min_level", 0)) > level:
		return {"ok": false, "reason": "Requires level %d" % int(node["min_level"])}
	for one: String in ["keystone", "capstone"]:   # one level-10 keystone and one level-15 capstone (0.67)
		if node.get(one, false):
			for n: Dictionary in talent_tree().get("nodes", []):
				if n.get(one, false) and n["id"] != node_id and talent_rank(n["id"]) > 0:
					return {"ok": false, "reason": "Only one %s: you chose %s" % [one, n.get("name", n["id"])]}
	for req in node.get("requires", []):
		if talent_rank(req) <= 0:
			return {"ok": false, "reason": "Requires %s" % talent_node(req).get("name", req)}
	if not _can_commit_talent(node_id):
		return {"ok": false, "reason": "Reset talents first to change already-spent points"}
	return {"ok": true, "reason": ""}


## The row whose talents open `tier` in a column: the one above it, passing over a row of keystones (one per hero, so
## it can't be what opens the rows under it in every column). 0.67: the level 11+ row sits under the keystones.
func gate_tier(theme_id: String, tier: int) -> int:
	var t := tier - 1
	while t > 0:
		var cell := (talent_tree().get("nodes", []) as Array).filter(func(n: Dictionary) -> bool:
			return n.get("theme", "") == theme_id and int(n.get("tier", 0)) == t)
		if not cell.all(func(n: Dictionary) -> bool: return n.get("keystone", false)):
			break
		t -= 1
	return maxi(t, 0)


## Points spent in one theme's nodes at one tier (a column's row).
func column_points(theme_id: String, tier: int) -> int:
	var n := 0
	for node: Dictionary in talent_tree().get("nodes", []):
		if node.get("theme", "") == theme_id and int(node.get("tier", 0)) == tier:
			n += talent_rank(node["id"])
	return n


## A stat's name as the player sees it ("iron" -> "Strength"); anything else with a capital.
static func stat_name(id: String) -> String:
	return String(STAT_NAMES.get(id, id.capitalize()))


func theme_name(theme_id: String) -> String:
	for t: Dictionary in talent_tree().get("themes", []):
		if t["id"] == theme_id:
			return String(t["name"])
	return theme_id.capitalize()


## Whether a node's row is open to this hero (tree points spent, the row above in its column, level) — its rank and
## free points aside. The tree view draws closed nodes as locked.
func talent_open(node_id: String) -> bool:
	var node := talent_node(node_id)
	var tier := int(node.get("tier", 0))
	return talent_points_spent() >= tier_requirement(tier) and int(node.get("min_level", 0)) <= level \
		and (tier == 0 or column_points(String(node.get("theme", "")), gate_tier(String(node.get("theme", "")), tier)) > 0)


func learn_talent(node_id: String) -> bool:
	if not can_learn_talent(node_id)["ok"]:
		return false
	talents[node_id] = talent_rank(node_id) + 1
	_commit_talent(node_id)
	return true


func reset_talents() -> void:
	talents.clear()
	paid_trees = [{}]


## True if the hero has spent talents (now or committed earlier without an unused paid reset).
func has_talents_to_reset() -> bool:
	_sync_direct_talents()
	return not talents.is_empty() or not _has_blank_paid_tree()


## What resetting talents costs now: the first is free, then 6 credits a level, more each time (capped at 5x).
func talent_reset_cost() -> int:
	if not has_talents_to_reset() or talent_resets == 0:
		return 0
	return 6 * level * mini(talent_resets, 5)


## Pays for and resets the talents. Returns "" or why not.
func pay_talent_reset() -> String:
	if not has_talents_to_reset():
		return "No talents to reset"
	var cost := talent_reset_cost()
	if credits < cost:
		return "Needs %d credits" % cost
	credits -= cost
	talent_resets += 1
	talents.clear()
	if not _has_blank_paid_tree():
		paid_trees.append({})
	return ""


static func _talents_subset(sub: Dictionary, sup: Dictionary) -> bool:
	for raw_k: Variant in sub.keys():
		var r: int = int(sub[raw_k])
		if r > 0 and int(sup.get(String(raw_k), 0)) < r:
			return false
	return true


static func _talents_equal(a: Dictionary, b: Dictionary) -> bool:
	return _talents_subset(a, b) and _talents_subset(b, a)


func _has_blank_paid_tree() -> bool:
	for entry: Variant in paid_trees:
		if entry is Dictionary and _talents_subset(entry as Dictionary, {}):
			return true
	return false


func _sync_direct_talents() -> void:
	if paid_trees.is_empty():
		paid_trees = [talents.duplicate()]
	elif paid_trees.size() == 1 and _talents_subset(paid_trees[0] as Dictionary, {}) and not talents.is_empty():
		var clean: Dictionary = {}
		for raw_k: Variant in talents.keys():
			if int(talents[raw_k]) > 0:
				clean[String(raw_k)] = int(talents[raw_k])
		paid_trees[0] = clean


func _can_commit_talent(node_id: String) -> bool:
	_sync_direct_talents()
	var next_t: Dictionary = talents.duplicate()
	next_t[node_id] = talent_rank(node_id) + 1
	for entry: Variant in paid_trees:
		if not (entry is Dictionary):
			continue
		var tree: Dictionary = entry
		if _talents_subset(next_t, tree) or _talents_equal(tree, talents):
			return true
	return false


func _commit_talent(node_id: String) -> void:
	var prev_t: Dictionary = talents.duplicate()
	prev_t[node_id] = talent_rank(node_id) - 1
	if int(prev_t[node_id]) <= 0:
		prev_t.erase(node_id)
	for entry: Variant in paid_trees:
		if entry is Dictionary and _talents_subset(talents, entry as Dictionary):
			return
	for i: int in paid_trees.size():
		if paid_trees[i] is Dictionary and _talents_equal(paid_trees[i] as Dictionary, prev_t):
			var clean: Dictionary = {}
			for raw_k: Variant in talents.keys():
				if int(talents[raw_k]) > 0:
					clean[String(raw_k)] = int(talents[raw_k])
			paid_trees[i] = clean
			return


## Points spent in each of the tree's themes: {"bulwark": 3, "warlord": 2, ...} (every theme listed).
func theme_points() -> Dictionary:
	var out := {}
	for t in talent_tree().get("themes", []):
		out[t["id"]] = 0
	for node in talent_tree().get("nodes", []):
		var th := String(node.get("theme", ""))
		if out.has(th):
			out[th] += talent_rank(node["id"])
	return out


## Who the build makes you, from where the points sit: "Bulwark", "Bulwark-Warlord" (two themes close together), or ""
## before any point is spent.
func identity() -> String:
	var pts := theme_points()
	var names := {}
	for t in talent_tree().get("themes", []):
		names[t["id"]] = t["name"]
	var order: Array = pts.keys()
	order.sort_custom(func(a, b): return pts[a] > pts[b])
	if order.is_empty() or int(pts[order[0]]) == 0:
		return ""
	if order.size() > 1 and int(pts[order[1]]) > 0 and int(pts[order[0]]) - int(pts[order[1]]) <= 1:
		return "%s-%s" % [names[order[0]], names[order[1]]]
	return String(names[order[0]])


## Aggregates all talent and spec modifiers into the dictionary format Fighter.mod() reads.
func talent_mods() -> Dictionary:
	var mods := {}
	for node in talent_tree().get("nodes", []):
		var rank := talent_rank(node["id"])
		if rank <= 0:
			continue
		if node.has("ranks"):   # each rank held adds its own modifiers (an ability's first rank teaches it)
			var ranks: Array = node["ranks"]
			for i in mini(rank, ranks.size()):
				for m in ranks[i].get("mods", []):
					_add_mod(mods, m, float(m.get("value", 0)))
		else:
			for m in node.get("mods", []):
				_add_mod(mods, m, float(m.get("value", 0)) * rank)
	for m in spec_mastery_mods():
		_add_mod(mods, m, mastery_value(m))
	for o in spec_picked_options():
		for m in o.get("mods", []):
			_add_mod(mods, m, float(m.get("value", 0)))
	for slot in SLOTS:   # effect epics
		for m in db().get_item(equipped.get(slot, "")).get("mods", []):
			_add_mod(mods, m, float(m.get("value", 0)))
	for b: Dictionary in GearSets.active(self):   # 0.50 set bonuses
		for m in b.get("mods", []):
			_add_mod(mods, m, float(m.get("value", 0)))
	return mods


static func _add_mod(mods: Dictionary, m: Dictionary, v: float) -> void:
	var t: String = m.get("type", "")
	var key := ""
	match t:
		"stat_flat", "stat_pct":
			key = m.get("stat", "")
		"skill_damage_pct", "skill_heal_pct", "skill_cost", "skill_cooldown", "skill_status_chance":
			key = m.get("skill", "")
		"damage_kind_pct":
			key = m.get("kind", "")
		"proc_chance":
			key = m.get("proc", "")
	if key == "":
		mods[t] = float(mods.get(t, 0.0)) + v
	else:
		if not mods.has(t):
			mods[t] = {}
		mods[t][key] = float(mods[t].get(key, 0.0)) + v


# --------------------------------------------------------------------------- specialisation

## The spec, with its path applied (see GameDB.get_spec_variant).
func spec_def() -> Dictionary:
	return db().get_spec_variant(spec_key()) if spec_id != "" else {}


## "hunter", "hunter:blade", "frost", ...: the spec and its path ("" before a spec is chosen).
func spec_key() -> String:
	return db().spec_key(spec_id, spec_path) if spec_id != "" else ""


## Takes up a specialisation of your class: `key` is a spec id, or "spec:path" for a spec with paths (the Hunter's
## bow or blade). Its row picks start empty.
func choose_spec(key: String) -> bool:
	var parts := key.split(":")
	var sp := db().get_spec(parts[0])
	if sp.is_empty() or sp.get("class", "") != class_id:
		return false
	spec_id = parts[0]
	spec_path = parts[1] if parts.size() > 1 and sp.get("paths", {}).has(parts[1]) else ""
	spec_picks.clear()
	return true


## The spec's mastery modifiers (each grows by its per_level from the signature level on).
func spec_mastery_mods() -> Array:
	return spec_def().get("mastery", {}).get("mods", [])


func mastery_value(m: Dictionary) -> float:
	return mastery_value_at(m, level)


static func mastery_value_at(m: Dictionary, lvl: int) -> float:
	return float(m.get("value", 0)) + float(m.get("per_level", 0)) * maxi(0, lvl - SPEC_LEVEL)


## The mastery's description with today's numbers filled in.
func mastery_text() -> String:
	return format_mastery(spec_def(), maxi(level, SPEC_LEVEL))


## A spec's mastery description with its numbers at level `lvl` filled in.
static func format_mastery(sp: Dictionary, lvl: int) -> String:
	var ms: Dictionary = sp.get("mastery", {})
	var text: String = ms.get("desc", "")
	var mods: Array = ms.get("mods", [])
	for i in mods.size():
		var v := mastery_value_at(mods[i], lvl)
		var shown := ("%d%%" % roundi(v * 100.0)) if mods[i].get("fmt", "") == "pct" else str(roundi(v))
		text = text.replace("{%d}" % i, shown)
	return text


## The spec's rows: [{level, options, picked (option id or ""), open (level reached)}].
func spec_rows() -> Array:
	var out: Array = []
	for r in spec_def().get("rows", []):
		var lv := int(r.get("level", 1))
		out.append({"level": lv, "options": r.get("options", []), "picked": String(spec_picks.get(str(lv), "")),
			"open": level >= lv})
	return out


func can_pick_spec_option(row_level: int, option_id: String) -> Dictionary:
	for r in spec_rows():
		if int(r["level"]) != row_level:
			continue
		if not r["open"]:
			return {"ok": false, "reason": "Opens at level %d" % row_level}
		for o in r["options"]:
			if o["id"] == option_id:
				return {"ok": true, "reason": ""}
		return {"ok": false, "reason": "Unknown choice"}
	return {"ok": false, "reason": "No such row"}


## Picks (or changes) one option in a row. Free, and can be changed any time out of combat.
func pick_spec_option(row_level: int, option_id: String) -> bool:
	if not can_pick_spec_option(row_level, option_id)["ok"]:
		return false
	spec_picks[str(row_level)] = option_id
	return true


func spec_picked_options() -> Array:
	var out: Array = []
	for r in spec_rows():
		if not r["open"]:
			continue
		for o in r["options"]:
			if o["id"] == r["picked"]:
				out.append(o)
	return out


## Spec skills with their levels: the three of the spec, then any granted by row picks (at the row's level).
func spec_skill_schedule() -> Array:
	var out: Array = []
	var sp := spec_def()
	if sp.is_empty():
		return out
	for e in sp.get("skills", []):
		out.append({"id": e["id"], "level": int(e.get("level", 1))})
	for r in spec_rows():
		for o in r["options"]:
			if o["id"] == r["picked"] and o.get("skill", "") != "":
				out.append({"id": o["skill"], "level": int(r["level"])})
	return out


# --------------------------------------------------------------------------- skills

func known_skills() -> Array:
	var out: Array = UNIVERSAL_SKILLS.duplicate()
	for entry in class_def().get("skills", []):
		if int(entry.get("level", 1)) <= level:
			out.append(entry["id"])
	for sid in tree_skills():
		if not out.has(sid):
			out.append(sid)
	var first := true
	for entry in spec_skill_schedule():
		# The signature comes with the kit, whatever your level; the rest as you grow.
		if (first or int(entry["level"]) <= level) and not out.has(entry["id"]):
			out.append(entry["id"])
		first = false
	for entry: Dictionary in equipped_skills():
		if not out.has(entry["id"]):
			out.append(entry["id"])
	return out


## Skills granted by currently equipped gear, in SLOTS order, without duplicates: [{id, slot, item}].
func equipped_skills() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for slot: String in SLOTS:
		var item_id: String = String(equipped.get(slot, ""))
		if item_id == "":
			continue
		var item: Dictionary = db().get_item(item_id)
		var sid: String = String(item.get("skill", ""))
		if sid != "" and db().skills.has(sid) and not seen.has(sid):
			seen[sid] = true
			out.append({"id": sid, "slot": slot, "item": item_id})
	return out


## Abilities learned in the talent tree (an ability node with at least one rank), in tree order.
func tree_skills() -> Array:
	var out: Array = []
	for node in talent_tree().get("nodes", []):
		if node.get("skill", "") != "" and talent_rank(node["id"]) > 0:
			out.append(node["skill"])
	return out


## Class proc triggers unlocked at the current level (see classes.json "procs"); a proc that empowers skills shows
## up once you know one of them (Sudden Death once you have Execute).
func known_procs() -> Array:
	var out: Array = []
	var known := known_skills()
	for p in class_def().get("procs", []):
		if int(p.get("level", 1)) > level:
			continue
		var empowers: Array = db().get_status(String(p.get("id", ""))).get("skills", [])
		if empowers.is_empty() or empowers.any(func(sid): return known.has(sid)):
			out.append(p)
	return out


## Each class's finisher comes with the class (the Wanderer has none, and no Momentum bar).
func finisher_unlocked() -> bool:
	return class_def().get("finisher", "") != ""


## All class skills with their unlock level, for the Abilities tab; talent-tree abilities have level 0 and "talent".
func skill_schedule() -> Array:
	var out: Array = []
	for sid in UNIVERSAL_SKILLS:
		out.append({"id": sid, "level": 1})
	for entry in class_def().get("skills", []):
		out.append({"id": entry["id"], "level": int(entry.get("level", 1))})
	for node in talent_tree().get("nodes", []):
		if node.get("skill", "") != "":
			out.append({"id": node["skill"], "level": 0, "talent": node["id"]})
	if class_def().get("finisher", "") != "":
		out.append({"id": class_def()["finisher"], "level": 1})
	for entry in spec_skill_schedule():
		out.append({"id": entry["id"], "level": entry["level"], "spec": true})
	for entry: Dictionary in equipped_skills():
		if not out.any(func(e: Dictionary) -> bool: return e["id"] == entry["id"]):
			out.append({"id": entry["id"], "level": 0, "weapon": entry["item"], "slot": entry["slot"]})
	return out


# --------------------------------------------------------------------------- saved builds

func _ensure_saved_build_slots() -> void:
	while saved_builds.size() < BUILD_SLOTS:
		saved_builds.append({})
	if saved_builds.size() > BUILD_SLOTS:
		saved_builds.resize(BUILD_SLOTS)
	for i: int in BUILD_SLOTS:
		if not (saved_builds[i] is Dictionary):
			saved_builds[i] = {}


func build_slot(slot_index: int) -> Dictionary:
	_ensure_saved_build_slots()
	if slot_index < 0 or slot_index >= BUILD_SLOTS:
		return {}
	return (saved_builds[slot_index] as Dictionary).duplicate(true)


func is_build_empty(slot_index: int) -> bool:
	_ensure_saved_build_slots()
	return slot_index < 0 or slot_index >= BUILD_SLOTS or (saved_builds[slot_index] as Dictionary).is_empty()


## Default name for a saved build: identity() ("Bulwark", "Frost-Arcane"), else spec name, else "Build N".
func default_build_name(slot_index: int = 0) -> String:
	var who := identity()
	if who != "":
		return who
	var sp_name := String(spec_def().get("name", ""))
	if sp_name != "":
		return sp_name
	return "Build %d" % (slot_index + 1)


## Short plain-English summary of a saved build slot for the UI.
func describe_build(slot_index: int) -> String:
	var b := build_slot(slot_index)
	if b.is_empty():
		return "Empty slot"
	var parts: Array[String] = []
	var tal: Dictionary = b.get("talents", {})
	var tal_pts := 0
	for raw_k: Variant in tal.keys():
		tal_pts += int(tal[raw_k])
	parts.append("%d talent%s" % [tal_pts, "" if tal_pts == 1 else "s"])
	var picks: Dictionary = b.get("spec_picks", {})
	if not picks.is_empty():
		parts.append("%d row%s" % [picks.size(), "" if picks.size() == 1 else "s"])
	var alloc: Dictionary = b.get("stat_alloc", {})
	var stat_parts: Array[String] = []
	for st: String in CORE_STATS:
		var v := int(alloc.get(st, 0))
		if v > 0:
			stat_parts.append("+%d %s" % [v, stat_name(st)])
	if not stat_parts.is_empty():
		parts.append(", ".join(stat_parts))
	var eq: Dictionary = b.get("equipped", {})
	var gear_count := 0
	var mh_name := ""
	for s: String in SLOTS:
		var iid := String(eq.get(s, ""))
		if iid != "":
			gear_count += 1
			if s == "main_hand":
				mh_name = _saved_item_name(iid)
	if mh_name != "":
		parts.append("%s (%d gear)" % [mh_name, gear_count])
	elif gear_count > 0:
		parts.append("%d gear" % gear_count)
	return " · ".join(parts)


## Saves the hero's current talents, spec option picks, spent stat points and equipped gear ids into `slot_index`.
func save_build(slot_index: int, p_name: String = "") -> bool:
	_ensure_saved_build_slots()
	if slot_index < 0 or slot_index >= BUILD_SLOTS:
		return false
	_sync_direct_talents()
	var clean_name := p_name.strip_edges().substr(0, 28)
	if clean_name == "":
		clean_name = default_build_name(slot_index)
	var tal_copy: Dictionary = {}
	for raw_k: Variant in talents.keys():
		var rk := int(talents[raw_k])
		if rk > 0:
			tal_copy[String(raw_k)] = rk
	var picks_copy: Dictionary = {}
	for raw_k: Variant in spec_picks.keys():
		var pv := String(spec_picks[raw_k])
		if pv != "":
			picks_copy[String(raw_k)] = pv
	var stats_copy: Dictionary = {}
	for st: String in CORE_STATS:
		stats_copy[st] = int(stat_alloc.get(st, 0))
	var eq_copy: Dictionary = {}
	for s: String in SLOTS:
		eq_copy[s] = String(equipped.get(s, ""))
	saved_builds[slot_index] = {
		"name": clean_name,
		"talents": tal_copy,
		"spec_picks": picks_copy,
		"stat_alloc": stats_copy,
		"equipped": eq_copy,
	}
	return true


func rename_build(slot_index: int, new_name: String) -> bool:
	_ensure_saved_build_slots()
	if slot_index < 0 or slot_index >= BUILD_SLOTS or (saved_builds[slot_index] as Dictionary).is_empty():
		return false
	var clean := new_name.strip_edges().substr(0, 28)
	(saved_builds[slot_index] as Dictionary)["name"] = clean if clean != "" else default_build_name(slot_index)
	return true


func clear_build(slot_index: int) -> bool:
	_ensure_saved_build_slots()
	if slot_index < 0 or slot_index >= BUILD_SLOTS:
		return false
	saved_builds[slot_index] = {}
	return true


func _saved_item_name(item_id: String) -> String:
	if item_id == "":
		return ""
	if db().items.has(item_id):
		return String(db().get_item(item_id).get("name", item_id))
	var base := Loot.base_of(item_id)
	if db().items.has(base):
		return String(db().get_item(base).get("name", item_id))
	return item_id


func _spec_name_for_option(option_id: String) -> String:
	for sid: String in db().spec_keys():
		var sp: Dictionary = db().get_spec_variant(sid)
		for r: Dictionary in sp.get("rows", []):
			for o: Dictionary in r.get("options", []):
				if String(o.get("id", "")) == option_id:
					return String(sp.get("name", sid))
	return ""


func _live_restriction(context: Dictionary) -> String:
	var in_battle: bool = bool(context.get("in_battle", false))
	var in_dungeon: bool = bool(context.get("in_dungeon", false))
	var in_duel: bool = bool(context.get("in_duel", false))
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		var game_node: Node = tree.root.get_node_or_null("Game") if tree.root != null else null
		if game_node != null and game_node.get("character") == self:
			var dg: Variant = game_node.get("dungeon")
			if dg is Dictionary and not (dg as Dictionary).is_empty():
				in_dungeon = true
			var dl: Variant = game_node.get("duel")
			if dl is Dictionary and not (dl as Dictionary).is_empty():
				in_duel = true
			var sc: Node = tree.current_scene
			if sc != null and sc.get_script() != null and String(sc.get_script().resource_path).ends_with("ui/battle.gd"):
				in_battle = true
	if in_battle:
		return "Cannot load a build during battle."
	if in_dungeon:
		return "Cannot load a build during a dungeon run."
	if in_duel:
		return "Cannot load a build during a duel."
	return ""


## Validates and loads `slot_index` all-or-nothing. Free out of battle, dungeon runs and duels.
## Returns {"ok": bool, "reason": String, "missing_gear": Array[String]}.
func load_build(slot_index: int, context: Dictionary = {}) -> Dictionary:
	_ensure_saved_build_slots()
	var none: Array[String] = []
	if slot_index < 0 or slot_index >= BUILD_SLOTS:
		return {"ok": false, "reason": "Choose a valid build slot.", "missing_gear": none}
	var b: Dictionary = saved_builds[slot_index]
	if b.is_empty():
		return {"ok": false, "reason": "That build slot is empty.", "missing_gear": none}
	var blocked := _live_restriction(context)
	if blocked != "":
		return {"ok": false, "reason": blocked, "missing_gear": none}

	# 1. Validate attribute points.
	var raw_stats: Variant = b.get("stat_alloc", {})
	if not (raw_stats is Dictionary):
		return {"ok": false, "reason": "Saved attribute points are unreadable.", "missing_gear": none}
	var clean_stats: Dictionary = {"iron": 0, "salt": 0, "flame": 0, "tide": 0}
	var spent_stats := 0
	for raw_k: Variant in (raw_stats as Dictionary).keys():
		var st := String(raw_k)
		if not CORE_STATS.has(st):
			return {"ok": false, "reason": "Unknown attribute '%s' in saved build." % st, "missing_gear": none}
		var v := int((raw_stats as Dictionary)[raw_k])
		if v < 0:
			return {"ok": false, "reason": "Negative attribute points in saved build.", "missing_gear": none}
		clean_stats[st] = v
		spent_stats += v
	if spent_stats > stat_points_total():
		return {"ok": false, "reason": "Needs %d attribute points, and you only have %d at level %d." % [
			spent_stats, stat_points_total(), level], "missing_gear": none}

	# 2. Validate specialisation row picks against today's spec and level.
	var raw_picks: Variant = b.get("spec_picks", {})
	if not (raw_picks is Dictionary):
		return {"ok": false, "reason": "Saved specialisation choices are unreadable.", "missing_gear": none}
	var clean_picks: Dictionary = {}
	for raw_k: Variant in (raw_picks as Dictionary).keys():
		var opt_id := String((raw_picks as Dictionary)[raw_k])
		if opt_id == "":
			continue
		var row_str := String(raw_k)
		if not row_str.is_valid_int():
			return {"ok": false, "reason": "Invalid specialisation row '%s'." % row_str, "missing_gear": none}
		var row_lv := int(row_str)
		var pchk := can_pick_spec_option(row_lv, opt_id)
		if not bool(pchk["ok"]):
			var owner_spec := _spec_name_for_option(opt_id)
			var cur_spec := String(spec_def().get("name", spec_id))
			if spec_id == "":
				var need_who := owner_spec if owner_spec != "" else "a specialisation"
				return {"ok": false, "reason": "This build uses choices for %s, and you have no specialisation." % need_who,
					"missing_gear": none}
			if owner_spec != "" and owner_spec != cur_spec:
				return {"ok": false, "reason": "This build is for %s (you are %s)." % [owner_spec, cur_spec],
					"missing_gear": none}
			if level < row_lv:
				return {"ok": false, "reason": "This build uses a level %d specialisation choice (you are level %d)." % [
					row_lv, level], "missing_gear": none}
			return {"ok": false, "reason": "Specialisation changed: choice '%s' is no longer available." % opt_id,
				"missing_gear": none}
		clean_picks[str(row_lv)] = opt_id

	# 3. Validate talents against today's talent tree, points available and level.
	var raw_talents: Variant = b.get("talents", {})
	if not (raw_talents is Dictionary):
		return {"ok": false, "reason": "Saved talents are unreadable.", "missing_gear": none}
	var clean_talents: Dictionary = {}
	var need_talents := 0
	for raw_k: Variant in (raw_talents as Dictionary).keys():
		var nid := String(raw_k)
		var rk := int((raw_talents as Dictionary)[raw_k])
		if rk < 0:
			return {"ok": false, "reason": "Invalid talent rank in saved build.", "missing_gear": none}
		if rk == 0:
			continue
		if not db().talents.has(class_id):
			return {"ok": false, "reason": "Your class has no talent tree yet.", "missing_gear": none}
		var node := talent_node(nid)
		if node.is_empty():
			return {"ok": false, "reason": "Talent tree changed: '%s' no longer exists." % nid, "missing_gear": none}
		var max_rk := int(node.get("max_rank", 1))
		if rk > max_rk:
			return {"ok": false, "reason": "Talent tree changed: %s only has %d rank%s now." % [
				node.get("name", nid), max_rk, "" if max_rk == 1 else "s"], "missing_gear": none}
		if int(node.get("min_level", 0)) > level:
			return {"ok": false, "reason": "%s requires level %d (you are level %d)." % [
				node.get("name", nid), int(node["min_level"]), level], "missing_gear": none}
		clean_talents[nid] = rk
		need_talents += rk
	var avail_talents := talent_points_total() if db().talents.has(class_id) else 0
	if need_talents > avail_talents:
		return {"ok": false, "reason": "Needs %d talent points, and you only have %d at level %d." % [
			need_talents, avail_talents, level], "missing_gear": none}
	if not clean_talents.is_empty():
		var probe := CharacterData.new()
		probe.class_id = class_id
		probe.level = level
		probe.paid_trees = [clean_talents.duplicate()]
		var guard := 0
		while not _talents_equal(probe.talents, clean_talents) and guard < 64:
			guard += 1
			var progressed := false
			for raw_k: Variant in clean_talents.keys():
				var nid := String(raw_k)
				if probe.talent_rank(nid) < int(clean_talents[nid]) and bool(probe.can_learn_talent(nid)["ok"]):
					probe.learn_talent(nid)
					progressed = true
			if not progressed:
				for raw_k: Variant in clean_talents.keys():
					var nid := String(raw_k)
					if probe.talent_rank(nid) < int(clean_talents[nid]):
						var why := String(probe.can_learn_talent(nid)["reason"])
						return {"ok": false, "reason": "Talent tree changed: cannot learn %s (%s)." % [
							talent_node(nid).get("name", nid), why], "missing_gear": none}
				break
		if not _talents_equal(probe.talents, clean_talents):
			return {"ok": false, "reason": "Talent tree changed: saved ranks no longer fit.", "missing_gear": none}

	var raw_eq: Variant = b.get("equipped", {})
	if not (raw_eq is Dictionary):
		return {"ok": false, "reason": "Saved equipment list is unreadable.", "missing_gear": none}
	var want_eq: Dictionary = raw_eq

	# 4. All validation passed: preserve current HP and Mana (clamped to new maximums after swap, never refilled).
	_sync_direct_talents()
	var old_stats := final_stats()
	var cur_hp := float(maxi(1, int(old_stats["max_hp"]))) * clampf(hp_frac, 0.0, 1.0)
	var cur_mana := maxf(1.0, float(old_stats["resource_max"])) * clampf(mana_frac, 0.0, 1.0)

	talents = clean_talents.duplicate()
	spec_picks = clean_picks.duplicate()
	stat_alloc = clean_stats.duplicate()

	# 5. Equip owned and allowed gear safely without ever losing, duplicating, or overflowing a full bag.
	var missing_gear: Array[String] = []
	for s: String in ["ranged", "head", "shoulder", "chest", "back", "trinket"]:
		_swap_build_slot(s, String(want_eq.get(s, "")), missing_gear)
	_swap_build_main_hand(String(want_eq.get("main_hand", "")), missing_gear)
	_swap_build_slot("off_hand", String(want_eq.get("off_hand", "")), missing_gear)
	for s: String in SLOTS:
		if want_eq.has(s) and String(want_eq.get(s, "")) == "" and String(equipped.get(s, "")) != "":
			if bool(can_unequip(s)["ok"]):
				unequip(s)

	var new_stats := final_stats()
	var new_max_hp := float(maxi(1, int(new_stats["max_hp"])))
	hp_frac = clampf(cur_hp, 0.0, new_max_hp) / new_max_hp
	if uses_mana():
		var new_max_res := maxf(1.0, float(new_stats["resource_max"]))
		mana_frac = clampf(cur_mana, 0.0, new_max_res) / new_max_res
	return {"ok": true, "reason": "", "missing_gear": missing_gear}


func _swap_build_slot(s: String, want_id: String, missing_gear: Array[String]) -> void:
	if want_id == "" or want_id == String(equipped.get(s, "")):
		return
	if not db().items.has(want_id) or int(inventory.get(want_id, 0)) <= 0:
		missing_gear.append(_saved_item_name(want_id))
		return
	var item := db().get_item(want_id)
	if String(item.get("slot", "")) != s or not bool(can_equip(want_id)["ok"]):
		missing_gear.append(_saved_item_name(want_id))
		return
	var cur_id := String(equipped.get(s, ""))
	remove_item(want_id, 1)
	if cur_id != "":
		add_item(cur_id, 1)
	equipped[s] = want_id


func _swap_build_main_hand(want_mh: String, missing_gear: Array[String]) -> void:
	var cur_mh := String(equipped.get("main_hand", ""))
	if want_mh == "" or want_mh == cur_mh:
		return
	if not db().items.has(want_mh) or int(inventory.get(want_mh, 0)) <= 0:
		missing_gear.append(_saved_item_name(want_mh))
		return
	var item := db().get_item(want_mh)
	if String(item.get("slot", "")) != "main_hand" or not bool(can_equip(want_mh)["ok"]):
		missing_gear.append(_saved_item_name(want_mh))
		return
	var two_h := bool(item.get("two_handed", false))
	var cur_oh := String(equipped.get("off_hand", ""))
	var bag_delta := (1 if cur_mh != "" else 0) + (1 if two_h and cur_oh != "" else 0) - 1
	if bag_delta > 0 and bag_used() + bag_delta > bag_slots:
		missing_gear.append("%s (bag full)" % _saved_item_name(want_mh))
		return
	remove_item(want_mh, 1)
	if cur_mh != "":
		add_item(cur_mh, 1)
	if two_h and cur_oh != "":
		add_item(cur_oh, 1)
		equipped["off_hand"] = ""
	equipped["main_hand"] = want_mh


# --------------------------------------------------------------------------- equipment

func can_equip(item_id: String) -> Dictionary:
	var item := db().get_item(item_id)
	if item.is_empty() or not SLOTS.has(item.get("slot", "")):
		return {"ok": false, "reason": "Not equippable"}
	var classes: Array = item.get("classes", [])
	var by_spec: bool = spec_id != "" and (item.get("also_specs", []) as Array).has(spec_id)
	if not classes.is_empty() and not classes.has(class_id) and not by_spec:
		return {"ok": false, "reason": "%s cannot use this" % class_def().get("name", class_id)}
	if item.has("spec") and item["spec"] != spec_id:
		return {"ok": false, "reason": "Only for %s" % db().get_spec(item["spec"]).get("name", item["spec"])}
	if int(item.get("level", 1)) > level:
		return {"ok": false, "reason": "Requires level %d" % int(item["level"])}
	if item["slot"] == "off_hand" and bool(db().get_item(equipped.get("main_hand", "")).get("two_handed", false)):
		return {"ok": false, "reason": "Your weapon needs both hands"}
	return {"ok": true, "reason": ""}


func equip(item_id: String) -> bool:
	if int(inventory.get(item_id, 0)) <= 0 or not can_equip(item_id)["ok"]:
		return false
	var slot: String = db().get_item(item_id)["slot"]
	remove_item(item_id)
	if equipped.get(slot, "") != "":
		add_item(equipped[slot])
	equipped[slot] = item_id
	if bool(db().get_item(item_id).get("two_handed", false)):
		unequip("off_hand")   # a two-handed weapon takes both hands
	return true


func unequip(slot: String) -> bool:
	if equipped.get(slot, "") == "":
		return false
	add_item(equipped[slot])
	equipped[slot] = ""
	return true


## Loot: rares and epics come with bonus stats (a new rolled instance); anything else is added as it is.
## Returns the id that went into the bag.
func gain_item(base_id: String, rng: RandomNumberGenerator, to_bag: bool = true) -> String:
	if not Loot.is_rollable(db().get_item(base_id)):
		if to_bag:
			add_item(base_id)
		return base_id
	var inst := Loot.roll(base_id, rng)
	var id := Loot.new_id(base_id, rng)
	rolled[id] = inst
	Loot.register({id: inst})
	if to_bag:
		add_item(id)
	return id


# --------------------------------------------------------------------------- the bag

const BAG_START := 16
## Things of these kinds stack: one bag slot holds this many.
const STACKS := {"consumable": 20, "junk": 10}


## Bag slots one kind of item takes at this count.
func slots_for(item_id: String, count: int) -> int:
	if count <= 0:
		return 0
	var kind := String(db().get_item(item_id).get("slot", ""))
	if kind == "consumable":
		return 0   # 0.65: potions ride in your belt, not the bag (the line under the bag counts them)
	var st := int(STACKS.get(kind, 1))
	return int(ceil(float(count) / float(st)))


func bag_used() -> int:
	var n := 0
	for id in inventory:
		n += slots_for(id, int(inventory[id]))
	return n


func bag_free() -> int:
	return bag_slots - bag_used()


## Whether count more of an item fit (into a stack with room, or a free slot).
func has_room_for(item_id: String, count: int = 1) -> bool:
	var have := int(inventory.get(item_id, 0))
	return bag_used() - slots_for(item_id, have) + slots_for(item_id, have + count) <= bag_slots


## One {"id": String, "count": int} cell per occupied bag slot; size always equals bag_used().
## Order: gear by SLOTS order (best Loot.item_level first, ties by id), then everything else by id.
func bag_cells() -> Array[Dictionary]:
	var ids: Array[String] = []
	for raw_id: Variant in inventory.keys():
		var item_id: String = String(raw_id)
		if int(inventory[raw_id]) > 0 and String(db().get_item(item_id).get("slot", "")) != "consumable":
			ids.append(item_id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ia: Dictionary = db().get_item(a)
		var ib: Dictionary = db().get_item(b)
		var sa: int = SLOTS.find(String(ia.get("slot", "")))
		var sb: int = SLOTS.find(String(ib.get("slot", "")))
		var gear_a: bool = sa >= 0
		var gear_b: bool = sb >= 0
		if gear_a != gear_b:
			return gear_a
		if gear_a:
			if sa != sb:
				return sa < sb
			var la: int = Loot.item_level(ia)
			var lb: int = Loot.item_level(ib)
			return la > lb if la != lb else a < b
		return a < b)
	var cells: Array[Dictionary] = []
	for item_id: String in ids:
		var item: Dictionary = db().get_item(item_id)
		var stack_max: int = int(STACKS.get(String(item.get("slot", "")), 1))
		var rem: int = int(inventory[item_id])
		while rem > 0:
			var take: int = mini(rem, stack_max)
			cells.append({"id": item_id, "count": take})
			rem -= take
	return cells


## Distinct item ids in the bag that fit `slot`, best Loot.item_level first, ties by id.
## Includes items the hero cannot equip yet; empty for an unknown slot.
func bag_items_for(slot: String) -> Array[String]:
	var out: Array[String] = []
	if not SLOTS.has(slot):
		return out
	for raw_id: Variant in inventory.keys():
		var item_id: String = String(raw_id)
		if int(inventory[raw_id]) <= 0:
			continue
		if String(db().get_item(item_id).get("slot", "")) == slot:
			out.append(item_id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var la: int = Loot.item_level(db().get_item(a))
		var lb: int = Loot.item_level(db().get_item(b))
		return la > lb if la != lb else a < b)
	return out


## Whether `slot` can be unequipped without overflowing the bag: {"ok": bool, "reason": String}.
func can_unequip(slot: String) -> Dictionary:
	if not SLOTS.has(slot):
		return {"ok": false, "reason": "Unknown slot"}
	var cur_id: String = String(equipped.get(slot, ""))
	if cur_id == "":
		return {"ok": false, "reason": "Nothing equipped"}
	if not has_room_for(cur_id, 1):
		return {"ok": false, "reason": "Your bag is full"}
	return {"ok": true, "reason": ""}


## Like can_equip, plus a bag-room check (e.g. a two-handed weapon replacing main hand + off hand).
func equip_check(item_id: String) -> Dictionary:
	var base: Dictionary = can_equip(item_id)
	if not bool(base["ok"]):
		return base
	var item: Dictionary = db().get_item(item_id)
	var slot: String = String(item["slot"])
	var returned: int = 0
	if String(equipped.get(slot, "")) != "":
		returned += 1
	if bool(item.get("two_handed", false)) and slot != "off_hand" and String(equipped.get("off_hand", "")) != "":
		returned += 1
	var delta: int = returned - 1
	if delta > 0 and bag_used() + delta > bag_slots:
		return {"ok": false, "reason": "Need 1 free bag slot to unequip your off-hand"}
	return {"ok": true, "reason": ""}


## Throws an item away (from the bag, never from the hero). Rolled instances are forgotten.
## Throws it away. Locked things (0.65) are kept: returns false.
func drop_item(item_id: String, count: int = 1) -> bool:
	if locked.has(item_id) or int(inventory.get(item_id, 0)) <= 0:
		return false
	remove_item(item_id, count)
	if not inventory.has(item_id) and rolled.has(item_id) and not equipped.values().has(item_id):
		rolled.erase(item_id)
	new_items.erase(item_id)
	return true


## Takes one thing from the fallen enemy: "coins" or an item id. Returns false if it is not there (or the bag is full).
func take_loot(what: String) -> bool:
	if unclaimed.is_empty():
		return false
	if what == "coins":
		if int(unclaimed.get("coins", 0)) <= 0:
			return false
		credits += int(unclaimed["coins"])
		unclaimed["coins"] = 0
	else:
		var items: Array = unclaimed.get("items", [])
		if not items.has(what) or not has_room_for(what):
			return false
		items.erase(what)
		add_item(what)
		if db().get_item(what).get("slot", "") != "consumable" and not new_items.has(what):
			new_items.append(what)
	if int(unclaimed.get("coins", 0)) <= 0 and (unclaimed.get("items", []) as Array).is_empty():
		unclaimed = {}
	return true


## Takes everything still lying there that fits (Take all, or going on without looting). Returns the item ids left
## behind because the bag was full (they are gone).
func take_all_loot() -> Array:
	if unclaimed.is_empty():
		return []
	take_loot("coins")
	for id in (unclaimed.get("items", []) as Array).duplicate():
		take_loot(id)
	var left: Array = (unclaimed.get("items", []) as Array).duplicate()
	for id: String in left:
		if rolled.has(id) and not inventory.has(id) and not equipped.values().has(id):
			rolled.erase(id)
	unclaimed = {}
	return left


## Whether the hero has `base_id` (or a rolled copy of it) in the bag or on.
func owns_item(base_id: String) -> bool:
	for id: Variant in inventory.keys() + equipped.values():
		if Loot.base_of(String(id)) == base_id:
			return true
	return false


func add_item(item_id: String, count: int = 1) -> void:
	if not inventory.has(item_id):
		acquire_seq += 1
		acquired[item_id] = acquire_seq
		if Bag.auto_locked(db().get_item(item_id)):
			locked[item_id] = true
	inventory[item_id] = int(inventory.get(item_id, 0)) + count


func remove_item(item_id: String, count: int = 1) -> void:
	var n := int(inventory.get(item_id, 0)) - count
	if n <= 0:
		inventory.erase(item_id)
		acquired.erase(item_id)
		if not equipped.values().has(item_id):
			locked.erase(item_id)
	else:
		inventory[item_id] = n


# --------------------------------------------------------------------------- derived stats

## Final stats shown on the character sheet and used to build the Fighter.
func final_stats() -> Dictionary:
	var cd := class_def()
	var base: Dictionary = cd.get("base", {})
	var growth: Dictionary = cd.get("growth", {})
	var mods := talent_mods()
	var s := {}
	for st in CORE_STATS:
		s[st] = float(base.get(st, 0)) + floorf(float(growth.get(st, 0)) * (level - 1)) + int(stat_alloc.get(st, 0))
		s[st] += float(mods.get("stat_flat", {}).get(st, 0.0))
	var armor := 0.0
	var ward := 0.0
	var extra := {"max_hp": 0.0, "crit": 0.0, "block": 0.0, "deflect": 0.0, "resource_max": 0.0, "resource_regen": 0.0}
	for slot in SLOTS:
		var item := db().get_item(equipped.get(slot, ""))
		if item.is_empty():
			continue
		armor += float(item.get("armor", 0))
		ward += float(item.get("ward", 0))
		var item_stats: Dictionary = item.get("stats", {})
		for k in item_stats.keys():
			if s.has(k):
				s[k] += float(item_stats[k])
			else:
				extra[k] = float(extra.get(k, 0.0)) + float(item_stats[k])
	for b: Dictionary in GearSets.active(self):   # 0.50 set bonuses
		var bs: Dictionary = b.get("stats", {})
		for k in bs.keys():
			if s.has(k):
				s[k] += float(bs[k])
			else:
				extra[k] = float(extra.get(k, 0.0)) + float(bs[k])
	var weapon := db().get_item(equipped.get("main_hand", ""))
	s["weapon_damage"] = float(weapon.get("damage", 3))
	s["weapon_stat"] = weapon.get("scaling", "iron")
	s["armor"] = (armor + s["iron"] * 0.5) * (1.0 + float(mods.get("stat_pct", {}).get("armor", 0.0)))   # 0.67: Iron Hide
	s["ward"] = (ward + s["flame"] * 0.5) * (1.0 + float(mods.get("stat_pct", {}).get("ward", 0.0)))
	s["crit"] = extra["crit"]
	s["block"] = extra["block"]
	s["deflect"] = extra["deflect"]
	var hp: float = float(base.get("hp", 100)) + float(growth.get("hp", 0)) * (level - 1) + 3.0 * s["salt"] + extra["max_hp"]
	hp *= 1.0 + float(mods.get("stat_pct", {}).get("max_hp", 0.0))
	s["max_hp"] = int(round(hp))
	var res: Dictionary = cd.get("resource", {})
	s["resource_max"] = float(res.get("max", 100)) + extra["resource_max"] + float(mods.get("resource_max", 0.0))
	s["resource_regen"] = float(res.get("regen", 0)) + extra["resource_regen"]
	return s


## Extra potion uses per fight from gear with pockets (the adventurer's cloak).
func pockets() -> int:
	var n := 0
	for slot in equipped:
		n += int(db().get_item(equipped[slot]).get("pockets", 0))
	return n


const QUIET_MOVE_RIPOSTE := 0.2
## What the reward just claimed taught you, for the reward text (a reward step's "learned", 0.73). Not saved.
var last_learned := ""


func to_fighter(p_team: int = 0, fighter_id: String = "p1") -> Fighter:
	var cd := class_def()
	var s := final_stats()
	var f := Fighter.new()
	f.id = fighter_id
	f.display_name = char_name
	f.team = p_team
	f.is_player = true
	f.level = level
	f.class_id = class_id
	f.spec_id = spec_key()
	f.color = Color(cd.get("color", "#ffffff"))
	f.stats = {}
	for k in ["iron", "tide", "flame", "salt", "armor", "ward", "crit", "block", "deflect"]:
		f.stats[k] = float(s[k])
	f.max_hp = int(s["max_hp"])
	f.hp = clampi(roundi(f.max_hp * hp_frac), 1, f.max_hp)
	var res: Dictionary = cd.get("resource", {})
	f.resource_type = res.get("type", "mana")
	f.resource_name = res.get("name", "Mana")
	f.resource_max = float(s["resource_max"])
	f.resource = minf(float(res.get("start", f.resource_max)), f.resource_max)
	if f.resource_type == "mana":
		f.resource = f.resource_max * clampf(mana_frac, 0.0, 1.0)
	f.resource_regen = float(s["resource_regen"])
	f.rage_on_hit = float(res.get("on_hit", 0))
	f.rage_taken_pct = float(res.get("on_taken_pct", 0))
	f.rage_taken_cap = float(res.get("on_taken_cap", 0))
	f.defend_gain = float(res.get("defend_gain", 10))
	var ch: Dictionary = cd.get("charges", {})
	if ch.is_empty():
		ch = spec_def().get("charges", {})   # a spec may bring its own (the Hunter's Fährte)
	f.charges_max = int(ch.get("max", 0))
	f.charges_name = ch.get("name", "")
	f.weapon_damage = float(s["weapon_damage"])
	f.weapon_stat = s["weapon_stat"]
	f.offhand_type = db().get_item(equipped.get("off_hand", "")).get("type", "")
	f.skills = known_skills()
	var rng_item := db().get_item(equipped.get("ranged", ""))
	if not rng_item.is_empty():
		f.ranged_type = String(rng_item.get("type", "sling"))
		f.ranged_damage = float(rng_item.get("damage", 5))
		f.ranged_stat = String(rng_item.get("scaling", "tide"))
		f.ranged_kind = String(rng_item.get("kind", "physical"))
		f.ranged_on_hit = (rng_item.get("on_shot", {}) as Dictionary).duplicate()
		f.skills.insert(1, "shot")   # right after Strike on the action bar
	f.finisher = cd.get("finisher", "") if finisher_unlocked() else ""
	f.uses_momentum = f.finisher != ""   # Momentum only matters with a finisher to spend it on
	f.mods = talent_mods()
	StatThresholds.apply(f.mods, s)
	if has_flag("quiet_move"):   # 0.73: der stille Zug, from Prior Benedikt: your Riposte after Defend hits harder
		f.mods["riposte_bonus"] = float(f.mods.get("riposte_bonus", 0.0)) + QUIET_MOVE_RIPOSTE
	if f.ranged_type != "":
		f.shots_max = BASE_SHOTS + int(f.mod("shots"))
		f.shots = f.shots_max
	f.procs = known_procs()
	f.consumables = {"health_potion": int(inventory.get("health_potion", 0))}
	f.flags = flags.duplicate()   # 0.68: a boss may know what you chose
	f.sees_all = Bestiary.sees_all(self)   # 0.69: whose next move you can read
	f.known_foes = Bestiary.known_foes(self)
	f.consumable_max = BattleEngine.MAX_CONSUMABLE_USES + pockets()
	f.appearance = doll_appearance()
	return f


## Paper-doll description built from class, customisation and equipped gear (see ArtFigure).
func doll_appearance() -> Dictionary:
	var look := {"skin": appearance.get("skin", "#e8c39e"), "hair": appearance.get("hair", "#5a3a22"),
		"build": appearance.get("build", "m"), "hair_style": appearance.get("hair_style", "short"),
		"beard": appearance.get("beard", "none"),
		"armor": "homespun", "body": "#cdbf9e", "trim": "#d0c080",
		"helm": "none", "main": "none", "main_color": "#c0c0c0", "off": "none", "off_color": "#7a5530"}
	var armor := db().get_item(equipped.get("chest", ""))
	if not armor.is_empty():
		look["armor"] = armor.get("type", "cloth")
		look["body"] = armor.get("color", look["body"])
		look["tier"] = ArtFigure.gear_tier(armor)
	# Head, shoulders and back show only what is worn there (0.36): a helm or a pauldron is a step up you can see.
	var head := db().get_item(equipped.get("head", ""))
	look["helm"] = String(head.get("type", "none")) if not head.is_empty() else "none"
	look["helm_tier"] = ArtFigure.gear_tier(head) if not head.is_empty() else 0
	var shoulder := db().get_item(equipped.get("shoulder", ""))
	look["pauldron"] = String(shoulder.get("type", "plate")) if not shoulder.is_empty() else "none"
	look["pauldron_tier"] = ArtFigure.gear_tier(shoulder) if not shoulder.is_empty() else 0
	var back := db().get_item(equipped.get("back", ""))
	look["cape"] = "cloak" if not back.is_empty() else "none"
	look["cape_tier"] = ArtFigure.gear_tier(back) if not back.is_empty() else 0
	if not back.is_empty():
		look["cape_color"] = back.get("color", "#5a6b4a")
	var main := db().get_item(equipped.get("main_hand", ""))
	if not main.is_empty():
		look["main"] = main.get("type", "sword")
		look["main_color"] = main.get("color", "#c0c0c0")
		look["main_rarity"] = main.get("rarity", "common")
		look["main_tier"] = ArtFigure.gear_tier(main)
	var off := db().get_item(equipped.get("off_hand", ""))
	if not off.is_empty():
		look["off"] = off.get("type", "shield")
		look["off_color"] = off.get("color", "#7a5530")
		look["off_tier"] = ArtFigure.gear_tier(off)
	look["trim"] = {"warrior": "#c05030", "paladin": "#e0b85a", "mage": "#c0d0ff"}.get(class_id, "#d0c080")
	# Art pilot: PAINTED=<set> (e.g. paladin) dresses the hero in a painted set (assets/art/painted/), whatever the gear.
	var painted := OS.get_environment("PAINTED")
	if painted != "" and painted != "lib" and painted != "off":
		look["painted"] = painted
	return look


# --------------------------------------------------------------------------- health between fights

## True if this class carries mana between fights (rage always starts empty).
func uses_mana() -> bool:
	return String(class_def().get("resource", {}).get("type", "")) == "mana"


## Out-of-combat recovery: empty to full in REGEN_SECONDS.
func regen(seconds: float) -> void:
	# Constitution speeds recovery: +1% per point.
	var rate := seconds / REGEN_SECONDS * (1.0 + float(final_stats()["salt"]) / 100.0)
	hp_frac = minf(1.0, hp_frac + rate)
	mana_frac = minf(1.0, mana_frac + rate)


## Rast: a short round of German words instead of waiting. Each right answer restores RAST_HEAL of health and
## mana, RAST_STREAK more for every right answer before it in a row; a wrong answer restores nothing and ends the
## streak. Five right in a row (15+20+25+30+35%) takes you from empty to full.
const RAST_HEAL := 0.15
const RAST_STREAK := 0.05


static func rast_gain(streak: int) -> float:
	return RAST_HEAL + RAST_STREAK * maxi(streak - 1, 0)


## Restores `frac` of health and mana; returns the health actually gained (in HP).
func rest_by(frac: float) -> int:
	var max_hp := int(final_stats()["max_hp"])
	var before := roundi(max_hp * hp_frac)
	hp_frac = minf(1.0, hp_frac + frac)
	mana_frac = minf(1.0, mana_frac + frac)
	return roundi(max_hp * hp_frac) - before


## Hardcore: the hero falls for good.
func fall(enemy_name: String, enemy_level: int) -> void:
	fallen = {"enemy": enemy_name, "level": level, "enemy_level": enemy_level,
		"place": String(db().get_map(map_id).get("name", "")), "date": Time.get_date_string_from_system()}


func is_fallen() -> bool:
	return not fallen.is_empty()


func restore() -> void:
	hp_frac = 1.0
	mana_frac = 1.0


func is_rested() -> bool:
	return hp_frac >= 1.0 and (mana_frac >= 1.0 or not uses_mana())


## Second wind (0.41): before choosing a path, a won fight gives back this share of max health.
const SECOND_WIND := 0.4


## Keeps what a battle left: health and mana as they ended (a loss leaves you at a quarter of your health).
## Until a class is chosen, winning also restores SECOND_WIND of max health.
func keep_after_battle(f: Fighter, won: bool) -> void:
	if won:
		hp_frac = clampf(float(f.hp) / float(maxi(f.max_hp, 1)), 0.05, 1.0)
		if is_wanderer():
			hp_frac = minf(1.0, hp_frac + SECOND_WIND)
	else:
		hp_frac = maxf(0.25, minf(hp_frac, float(f.hp) / float(maxi(f.max_hp, 1))))
	if f.resource_type == "mana":
		mana_frac = clampf(f.resource / maxf(f.resource_max, 1.0), 0.0, 1.0)


## Sets health and mana for a Retry after a loss: full health and mana for normal/story world fights,
## unchanged battle-start values for Duel Hall bouts and dungeons, and disallowed on Hardcore outside duels.
func prepare_retry(battle_start: Vector2, in_duel: bool = false, in_dungeon: bool = false) -> bool:
	if not in_duel and Difficulty.permadeath(difficulty):
		return false
	if in_duel or in_dungeon:
		hp_frac = battle_start.x
		mana_frac = battle_start.y
	else:
		restore()
	return true


# --------------------------------------------------------------------------- battle results

# --------------------------------------------------------------------------- story / quests

func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


## 0.70: an entry's "if_flag" / "unless_flag" (each a flag or a list of flags; if_flag needs all, unless_flag none)
## and "if_item" (an item you carry or wear).
func flags_allow(entry: Dictionary) -> bool:
	for k: String in ["if_flag", "unless_flag"]:
		if not entry.has(k):
			continue
		var fl: Array = entry[k] if entry[k] is Array else [entry[k]]
		for f: Variant in fl:
			if has_flag(String(f)) != (k == "if_flag"):
				return false
	if entry.has("if_item") and not has_item_anywhere(String(entry["if_item"])):
		return false
	if entry.has("if_credits") and credits < int(entry["if_credits"]):
		return false   # 0.71: a choice you have to pay for only shows when you can
	return true


## Carried or worn.
func has_item_anywhere(item_id: String) -> bool:
	return int(inventory.get(item_id, 0)) > 0 or equipped.values().has(item_id)


## 0.70: takes an item away, from the bag or off the hero (a quest takes back what it gave).
func take_item(item_id: String) -> bool:
	for s: String in SLOTS:
		if equipped[s] == item_id and int(inventory.get(item_id, 0)) <= 1:
			equipped[s] = ""
	if int(inventory.get(item_id, 0)) <= 0:
		return false
	remove_item(item_id)
	locked.erase(item_id)
	return true


## A choice option's or reward step's story effects: flags set and cleared, items given and taken back.
func _apply_story_effects(e: Dictionary) -> Array:
	var given: Array = []
	if e.has("set_flag"):
		flags[e["set_flag"]] = true
	for f: Variant in e.get("set_flags", []):
		flags[String(f)] = true
	for f: Variant in e.get("clear_flags", []):
		flags.erase(String(f))
	for id: Variant in e.get("take_items", []):
		take_item(String(id))
	for id: Variant in e.get("give_items", []):
		add_item(String(id))
		given.append(String(id))
		if not new_items.has(String(id)):
			new_items.append(String(id))
	return given


## False for a quest kept for another class (a mentor's quest has "if_class").
func quest_for_me(q: Dictionary) -> bool:
	return not q.has("if_class") or class_id in q["if_class"]


func quest_status(quest_id: String) -> String:
	if quests_done.has(quest_id):
		return "done"
	var q := db().get_quest(quest_id)
	if q.is_empty():
		return "locked"
	for req in q.get("requires", []):
		if not quests_done.has(req):
			return "locked"
	var any: Array = q.get("requires_any", [])
	if not any.is_empty() and not any.any(func(r): return quests_done.has(r)):
		return "locked"
	if not quest_for_me(q):
		return "locked"   # a mentor's quest is only for their own class
	if not flags_allow(q):
		return "locked"   # 0.70: "if_flag" / "unless_flag" on a quest (Konto löschen only for Zark's friends)
	if q.get("side", false) and not quests_taken.has(quest_id):
		return "offered"   # the giver has it for you; it isn't in your log until you accept
	return "in_progress" if int(quest_steps.get(quest_id, 0)) > 0 else "available"


## Takes up a side quest (offered by its giver, or one you abandoned before).
func accept_quest(quest_id: String) -> void:
	quests_taken[quest_id] = true
	track_off.erase(quest_id)


## Drops a side quest from your log. Progress is kept; its giver offers it again. Main story quests can't be dropped.
func abandon_quest(quest_id: String) -> bool:
	if not can_abandon(quest_id):
		return false
	quests_taken.erase(quest_id)
	track_pin.erase(quest_id)
	track_off.erase(quest_id)
	return true


func can_abandon(quest_id: String) -> bool:
	return bool(db().get_quest(quest_id).get("side", false)) and quests_taken.has(quest_id) and not quests_done.has(quest_id)


## Pins a quest to the tracker (on) or takes it off (off). Pinning a fourth drops the oldest pin.
func track_quest(quest_id: String, on: bool) -> void:
	track_pin.erase(quest_id)
	if on:
		track_off.erase(quest_id)
		track_pin.append(quest_id)
		while track_pin.size() > TRACK_MAX:
			track_pin.pop_front()
	else:
		track_off[quest_id] = true


## The marker over a speaker, after the "hide untracked side quests" setting.
func quest_marker(speaker: String) -> String:
	var q := npc_quest(speaker)
	var mk := String(q.get("marker", ""))
	if mk == "" or not hide_untracked:
		return mk
	var quest := db().get_quest(String(q.get("quest", "")))
	if bool(quest.get("side", false)) and not is_tracked(String(q["quest"])):
		return ""
	return mk


## Adds played time (seconds) to the clock and to the current level.
func add_play_time(sec: float) -> void:
	play_seconds += sec
	var k := str(level)
	level_seconds[k] = float(level_seconds.get(k, 0.0)) + sec


## "2 h 05 m" / "14 m" / "40 s".
static func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d h %02d m" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d m" % (s / 60)
	return "%d s" % s


func is_tracked(quest_id: String) -> bool:
	return tracked_objectives().any(func(o: Dictionary) -> bool: return o["quest"] == quest_id)


## What the tracker shows: pinned quests first, then the rest of your log (main story first) that you haven't taken
## off, up to TRACK_MAX. Same entries as objectives().
func tracked_objectives() -> Array:
	var objs := objectives()
	var out: Array = []
	for qid: String in track_pin:
		for o: Dictionary in objs:
			if o["quest"] == qid:
				out.append(o)
	for o: Dictionary in objs:
		if out.size() >= TRACK_MAX:
			break
		if not track_pin.has(o["quest"]) and not track_off.has(o["quest"]):
			out.append(o)
	return out


## Side quests whose givers have them for you: [{quest, name, giver, where, level, resume}].
func offered_quests() -> Array:
	var out: Array = []
	for q in db().quests:
		if quest_status(q["id"]) == "offered":
			out.append({"quest": q["id"], "name": q["name"], "giver": q.get("giver", ""), "level": int(q.get("level", 1)),
				"resume": int(quest_steps.get(q["id"], 0)) > 0})
	return out


func current_step(quest_id: String) -> Dictionary:
	var steps: Array = db().get_quest(quest_id).get("steps", [])
	var i := int(quest_steps.get(quest_id, 0))
	return steps[i] if i < steps.size() else {}


func advance_quest(quest_id: String) -> void:
	var q := db().get_quest(quest_id)
	if q.get("side", false):
		quests_taken[quest_id] = true   # getting on with a quest means you have it
	quest_steps[quest_id] = int(quest_steps.get(quest_id, 0)) + 1
	# 0.70: a step with "if_flag" / "unless_flag" that doesn't apply to you is skipped (Jörg's way past a fight).
	var steps: Array = q.get("steps", [])
	while int(quest_steps[quest_id]) < steps.size() - 1 and not flags_allow(steps[int(quest_steps[quest_id])]):
		quest_steps[quest_id] = int(quest_steps[quest_id]) + 1


## Dialogue lines whose if_flag / unless_flag conditions pass, with {name} and {class} filled in.
func visible_lines(lines: Array) -> Array:
	var out: Array = []
	for line in lines:
		if line.has("if_flag") and not has_flag(line["if_flag"]):
			continue
		if line.has("unless_flag") and has_flag(line["unless_flag"]):
			continue
		if line.has("if_class") and not class_id in line["if_class"]:
			continue
		var l: Dictionary = line.duplicate()
		l["text"] = String(line.get("text", "")).replace("{name}", char_name).replace("{class}", class_def().get("name", ""))
		out.append(l)
	return out


## 0.73: what a townsperson says in passing. An entry's "after" [{"quest" or "flag", "lines"}] replaces its chatter
## once that quest is done or that flag set; the last one that holds wins.
func chatter_of(entry: Dictionary) -> Array:
	var lines: Array = entry.get("chatter", [])
	for a: Dictionary in entry.get("after", []):
		if (a.has("quest") and quests_done.has(a["quest"])) or (a.has("flag") and has_flag(String(a["flag"]))):
			lines = a.get("lines", lines)
	return lines


## 0.73: the painting a screen shows, which may change with the story: maps.json "repainted" [{"quest", "scene"}].
func scene_of(p_map_id: String) -> String:
	for r: Dictionary in db().get_map(p_map_id).get("repainted", []):
		if quests_done.has(r["quest"]):
			return String(r["scene"])
	return p_map_id


## A choice step's options that apply to you (an option with "if_class" shows only for those classes; 0.70: options
## can also need flags or an item, see flags_allow).
func visible_options(step: Dictionary) -> Array:
	return step.get("options", []).filter(func(o): return (not o.has("if_class") or class_id in o["if_class"]) and flags_allow(o))


## Resolves a choice step; `option_index` counts the visible options. Returns the option's follow-up lines (filtered).
func choose_option(quest_id: String, option_index: int) -> Array:
	var step := current_step(quest_id)
	var options: Array = visible_options(step)
	if step.get("type", "") != "choice" or option_index < 0 or option_index >= options.size():
		return []
	var opt: Dictionary = options[option_index]
	_apply_story_effects(opt)
	if opt.has("set_class"):
		choose_class(opt["set_class"])
	if opt.has("set_spec"):
		choose_spec(opt["set_spec"])
	credits += int(opt.get("credits", 0))
	advance_quest(quest_id)
	return visible_lines(opt.get("lines", []))


## Claims a reward step and completes the quest. Returns a summary like apply_battle_result().
func claim_reward(quest_id: String, pick: String = "") -> Dictionary:
	var step := current_step(quest_id)
	last_learned = String(step.get("learned", ""))
	var result := {"xp": int(step.get("xp", 0)), "credits": int(step.get("credits", 0)), "loot": [], "levels_gained": 0}
	credits += result["credits"]
	var choices := reward_choices(quest_id)
	if not choices.is_empty():   # pick one (WoW-style); none picked: the first
		var chosen := pick if choices.has(pick) else String(choices[0])
		add_item(chosen)
		result["loot"].append(chosen)
		if chosen != "health_potion" and not new_items.has(chosen):
			new_items.append(chosen)
	for item_id in step.get("items", []):
		add_item(item_id)
		result["loot"].append(item_id)
	# Kit handed to you for your class is put on straight away (what it replaces goes to the bag).
	for item_id in step.get("class_items", {}).get(class_id, []):
		add_item(item_id)
		result["loot"].append(item_id)
		if can_equip(item_id)["ok"]:
			equip(item_id)
	# The kit piece of the spec you just chose.
	if step.get("spec_kit", false) and not spec_def().is_empty():
		var kit: String = spec_def().get("kit", "")
		add_item(kit)
		result["loot"].append(kit)
		if can_equip(kit)["ok"]:
			equip(kit)
	for id: String in _apply_story_effects(step):
		result["loot"].append(id)
	result["levels_gained"] = add_xp(result["xp"])
	result["new_level"] = level
	quest_steps[quest_id] = int(db().get_quest(quest_id).get("steps", []).size())
	if not quests_done.has(quest_id):
		quests_done.append(quest_id)
	return result


## A reward step's pick-one items that suit this hero (by class), or [].
func reward_choices(quest_id: String) -> Array:
	var step := current_step(quest_id)
	return (step.get("choose", []) as Array).filter(func(id: String) -> bool:
		var cls: Array = db().get_item(id).get("classes", [])
		return cls.is_empty() or cls.has(class_id) or is_wanderer())


# --------------------------------------------------------------------------- the map: explored and heard of

func visit(p_map_id: String) -> void:
	if p_map_id != "" and not explored.has(p_map_id):
		explored.append(p_map_id)
	for qid: String in _goal_quests():
		var goals: Array = current_step(qid).get("goals", [])
		for gi in goals.size():
			if String(goals[gi].get("kind", "")) == "visit" and String(goals[gi].get("map", "")) == p_map_id:
				_bump(qid, gi, 1)


# --------------------------------------------------------------------------- quest goals

## Quests now on a "goals" step.
func _goal_quests() -> Array:
	var out: Array = []
	for q in db().quests:
		if quest_status(q["id"]) == "in_progress" and current_step(q["id"]).get("type", "") == "goals":
			out.append(q["id"])
	return out


static func goal_target(g: Dictionary) -> int:
	match String(g.get("kind", "")):
		"search":
			return (g.get("spots", []) as Array).size()
		"visit":
			return 1
	return int(g.get("count", 1))


func goal_count(qid: String, gi: int) -> int:
	var counts: Array = quest_progress.get(qid, {}).get("counts", [])
	return int(counts[gi]) if gi < counts.size() else 0


func goals_done(qid: String) -> bool:
	var goals: Array = current_step(qid).get("goals", [])
	for gi in goals.size():
		if goal_count(qid, gi) < goal_target(goals[gi]):
			return false
	return true


## Adds to a goal (capped); finishing the last goal moves the quest on (to its hand-in).
func _bump(qid: String, gi: int, n: int) -> String:
	var goals: Array = current_step(qid).get("goals", [])
	var target := goal_target(goals[gi])
	if goal_count(qid, gi) >= target:
		return ""
	if not quest_progress.has(qid):
		quest_progress[qid] = {"counts": [], "found": []}
	var counts: Array = quest_progress[qid]["counts"]
	while counts.size() < goals.size():
		counts.append(0)
	counts[gi] = mini(target, int(counts[gi]) + n)
	var note := "%s %d/%d" % [goal_name(goals[gi]), int(counts[gi]), target]
	if goals_done(qid):
		advance_quest(qid)
		note += "  ·  %s: return to %s" % [db().get_quest(qid).get("name", qid), db().get_speaker(hand_in_npc(qid)).get("name", "town")]
	progress_notes.append(note)
	return note


func goal_name(g: Dictionary) -> String:
	if g.has("name"):
		return String(g["name"])
	match String(g.get("kind", "")):
		"kill":
			return "%s slain" % db().get_enemy(String(g.get("enemy", ""))).get("name", g.get("enemy", ""))
		"visit":
			return "Reach %s" % db().get_map(String(g.get("map", ""))).get("name", g.get("map", ""))
	return "Done"


const _MAP_HERE := "@here"


## Unfinished active-quest goals ("<Goal> <done>/<need>") that `p_enemy_id` counts toward on `on_map`.
## Pure query: rare foes count as their `base_enemy`; empty when none apply.
func quest_foe_goals(p_enemy_id: String, on_map: String = _MAP_HERE) -> Array[String]:
	var out: Array[String] = []
	if p_enemy_id == "":
		return out
	var check_map := map_id if on_map == _MAP_HERE else on_map
	var edef: Dictionary = db().enemies.get(p_enemy_id, {})
	var base := String(edef.get("base_enemy", p_enemy_id))
	var kinds: Array[String] = [p_enemy_id]
	if base != "" and base != p_enemy_id:
		kinds.append(base)
	for qid: String in _goal_quests():
		var goals: Array = current_step(qid).get("goals", [])
		for gi: int in goals.size():
			var g: Dictionary = goals[gi]
			var target := goal_target(g)
			var done := goal_count(qid, gi)
			if done >= target:
				continue
			var maps: Array = g.get("maps", [])
			if not maps.is_empty() and not maps.has(check_map):
				continue
			var kind := String(g.get("kind", ""))
			var matches := false
			if kind == "kill":
				matches = kinds.has(String(g.get("enemy", "")))
			elif kind == "collect":
				matches = (g.get("from", []) as Array).any(func(e: Variant) -> bool: return kinds.has(String(e)))
			if matches:
				out.append("%s %d/%d" % [goal_name(g), done, target])
	return out


## Pure test for whether `p_enemy_id` on `on_map` counts toward any unfinished goal of an active quest.
func is_quest_foe(p_enemy_id: String, on_map: String = _MAP_HERE) -> bool:
	return not quest_foe_goals(p_enemy_id, on_map).is_empty()


## A won fight against enemy_id on map_id: kill goals count it (a rare counts as its base kind), collect goals may
## take a quest drop from it. Returns the notes.
func credit_kill(enemy_id: String, on_map: String, rng: RandomNumberGenerator) -> Array:
	var kinds: Array = [enemy_id, String(db().get_enemy(enemy_id).get("base_enemy", enemy_id))]
	var notes: Array = []
	for qid: String in _goal_quests():
		var goals: Array = current_step(qid).get("goals", [])
		for gi in goals.size():
			var g: Dictionary = goals[gi]
			var maps: Array = g.get("maps", [])
			if not maps.is_empty() and not maps.has(on_map):
				continue
			var note := ""
			if String(g.get("kind", "")) == "kill" and kinds.has(String(g.get("enemy", ""))):
				note = _bump(qid, gi, 1)
			elif String(g.get("kind", "")) == "collect" and (g.get("from", []) as Array).any(func(e): return kinds.has(String(e))) \
					and rng.randf() < float(g.get("chance", 0.6)):
				note = _bump(qid, gi, 1)
			if note != "":
				notes.append(note)
			if current_step(qid).get("type", "") != "goals":
				break   # that finished it
	return notes


## Search spots still to find on a screen: [{quest, goal, spot, at, label, text}].
func search_spots(p_map_id: String) -> Array:
	var out: Array = []
	for qid: String in _goal_quests():
		var goals: Array = current_step(qid).get("goals", [])
		var found: Array = quest_progress.get(qid, {}).get("found", [])
		for gi in goals.size():
			var g: Dictionary = goals[gi]
			if String(g.get("kind", "")) != "search":
				continue
			var spots: Array = g.get("spots", [])
			for si in spots.size():
				var sp: Dictionary = spots[si]
				if String(sp.get("map", "")) == p_map_id and not found.has("%d:%d" % [gi, si]):
					out.append({"quest": qid, "goal": gi, "spot": si, "at": sp["at"], "label": String(sp.get("label", g.get("name", "Search"))),
						"text": String(sp.get("text", ""))})
	return out


func search(qid: String, gi: int, si: int) -> String:
	if not _goal_quests().has(qid):
		return ""
	if not quest_progress.has(qid):
		quest_progress[qid] = {"counts": [], "found": []}
	var key := "%d:%d" % [gi, si]
	if (quest_progress[qid]["found"] as Array).has(key):
		return ""
	(quest_progress[qid]["found"] as Array).append(key)
	return _bump(qid, gi, 1)


## Marks screens as heard of; returns the ones that were new.
func reveal(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var sid := String(id)
		if db().maps.has(sid) and not map_known(sid):
			heard_of.append(sid)
			out.append(sid)
	return out


## The screens a quest's steps play on: its battles, the NPCs you talk to, and the spots where its fights start.
func quest_places(quest_id: String) -> Array:
	if _speaker_maps.is_empty():
		for sid: String in db().maps.keys():
			for n: Dictionary in db().maps[sid].get("npcs", []):
				var sp := String(n.get("speaker", ""))
				if sp != "":
					if not _speaker_maps.has(sp):
						_speaker_maps[sp] = []
					_speaker_maps[sp].append(sid)
	var out: Array = []
	var q := db().get_quest(quest_id)
	var steps: Array = q.get("steps", [])
	for i in steps.size():
		var places: Array = []
		if steps[i].get("type", "") == "battle":
			places = [steps[i].get("map", "")]
		elif steps[i].get("type", "") == "goals":
			for g: Dictionary in steps[i].get("goals", []):
				places.append_array(g.get("maps", []))
				if g.has("map"):
					places.append(g["map"])
				for sp: Dictionary in g.get("spots", []):
					places.append(sp.get("map", ""))
		else:
			places = _speaker_maps.get(step_npc(q, i), [])
		for p in places:
			if String(p) != "" and not out.has(p):
				out.append(p)
	return out


## Whether the map shows a screen in full: walked onto, heard of, or where a begun or finished quest plays.
func map_known(sid: String) -> bool:
	if explored.has(sid) or heard_of.has(sid):
		return true
	for q in db().quests:
		var st := quest_status(q["id"])
		if (st == "in_progress" or st == "done") and quest_places(q["id"]).has(sid):
			return true
	return false


# --------------------------------------------------------------------------- story in the overworld

## Who plays a quest step: "" for battles; a speaker id (talk to that NPC); "@spot" (plays when you reach the
## next battle's spot on the map); "auto" (plays straight after the previous step, e.g. after a won battle).
static func step_npc(q: Dictionary, i: int) -> String:
	var steps: Array = q.get("steps", [])
	if i < 0 or i >= steps.size():
		return ""
	var st: Dictionary = steps[i]
	if st.get("type", "") in ["battle", "goals"]:
		return ""
	if st.has("npc"):
		return st["npc"]
	return q.get("giver", "") if i == 0 else "auto"


func _step_index(qid: String) -> int:
	return int(quest_steps.get(qid, 0))


## True if this NPC entry (from maps.json) is present given story progress ("requires" / "unless" quest lists,
## and an optional "if_flag" story flag). 0.70.1: "away_during" [[quest, step], ...] sends them out of sight while that
## quest waits on that step, so a person whose fight is waiting on this screen isn't standing there twice.
func npc_present(entry: Dictionary) -> bool:
	for qs in entry.get("away_during", []):
		var st := quest_status(String(qs[0]))
		if (st == "available" or st == "in_progress") and _step_index(String(qs[0])) == int(qs[1]):
			return false
	var flag: String = entry.get("if_flag", "")
	if flag != "" and not has_flag(flag):
		return false
	for q in entry.get("requires", []):
		if not quests_done.has(q):
			return false
	for q in entry.get("unless", []):
		if quests_done.has(q):
			return false
	return true


## The quest this NPC can play right now, and its marker: "!" a new quest, "?" (gold) something to do with them now,
## usually handing a quest in. With nothing to play, an NPC who will take a quest in once its fights are done shows
## "?-" (a grey ?) and "talk" is false. {} when the NPC has no part in any quest just now.
func npc_quest(speaker: String) -> Dictionary:
	var waiting := {}
	var offer := {}
	for q in db().quests:
		var st := quest_status(q["id"])
		if st == "offered" and offer.is_empty() and String(q.get("giver", "")) == speaker:
			offer = {"quest": q["id"], "marker": "!", "talk": true, "offer": true}
		if st == "available" or st == "in_progress":
			var i := _step_index(q["id"])
			if step_npc(q, i) == speaker:
				return {"quest": q["id"], "marker": "!" if st == "available" else "?", "talk": true}
			if st == "in_progress" and waiting.is_empty() and hand_in_npc(q["id"]) == speaker:
				waiting = {"quest": q["id"], "marker": "?-", "talk": false}
	return offer if not offer.is_empty() else waiting


## Who a quest is handed in to: the last NPC still to talk to in it ("" when it ends on its own).
func hand_in_npc(quest_id: String) -> String:
	var q := db().get_quest(quest_id)
	var steps: Array = q.get("steps", [])
	for j in range(steps.size() - 1, _step_index(quest_id) - 1, -1):
		var who := step_npc(q, j)
		if not who in ["", "auto", "@spot"]:
			return who
	return ""


## 0.70: the extra foes of a quest's current battle step ("adds": [[enemy, level]]), as Game.current_adds wants them.
func quest_adds(quest_id: String, enemy_id: String) -> Array:
	var step := current_step(quest_id)
	var out: Array = []
	if String(step.get("type", "")) == "battle" and String(step.get("enemy", "")) == enemy_id:
		for a: Variant in step.get("adds", []):
			out.append([String(a[0]), int(a[1])])
	return out


## Battle spots to show on a map: [{quest, step, enemy, level, at, scene, where}]. A spot appears for the quest's
## current step when it is a battle on this map, or when the current step is an "@spot" dialogue leading to it.
func active_spots(p_map_id: String) -> Array:
	var out: Array = []
	for q in db().quests:
		var st := quest_status(q["id"])
		if st != "available" and st != "in_progress":
			continue
		var steps: Array = q.get("steps", [])
		var i := _step_index(q["id"])
		if i >= steps.size():
			continue
		if step_npc(q, i) == "@spot":
			i += 1
		elif steps[i].get("type", "") != "battle":
			continue
		if i >= steps.size() or steps[i].get("type", "") != "battle":
			continue
		var b: Dictionary = steps[i]
		if b.get("map", "") != p_map_id:
			continue
		out.append({"quest": q["id"], "step": i, "enemy": b["enemy"], "level": int(b.get("level", 0)), "at": b.get("at", [0, 0]),
			"scene": b.get("scene", ""), "where": b.get("where", "")})
	return out


## A quest whose next step should play on its own (dialogue/choice/reward right after a won battle), or "".
func pending_auto_quest() -> String:
	for q in db().quests:
		if quest_status(q["id"]) == "in_progress" and step_npc(q, _step_index(q["id"])) == "auto":
			return q["id"]
	return ""


## Where an NPC can currently be found: {map, name} or {} if nowhere.
func find_npc(speaker: String) -> Dictionary:
	for mid in db().maps.keys():
		var m: Dictionary = db().maps[mid]
		for n in m.get("npcs", []):
			if n.get("speaker", "") == speaker and npc_present(n):
				return {"map": mid, "name": m.get("name", mid)}
	return {}


## Current objectives for the tracker and quest log: [{quest, name, text}], in story order.
func objectives() -> Array:
	var out: Array = []
	for q in db().quests:
		var st := quest_status(q["id"])
		if st != "available" and st != "in_progress":
			continue
		out.append({"quest": q["id"], "name": q["name"], "text": objective_text(q["id"]), "status": st, "side": q.get("side", false)})
	# The main story first, then side quests: begun ones before ones not yet taken.
	var rank := func(o: Dictionary) -> int:
		return (2 if o["side"] else 0) + (1 if o["status"] == "available" and o["side"] else 0)
	var idx := {}
	for i in out.size():
		idx[out[i]["quest"]] = i
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = rank.call(a)
		var rb: int = rank.call(b)
		return ra < rb if ra != rb else int(idx[a["quest"]]) < int(idx[b["quest"]]))
	return out


func objective_text(qid: String) -> String:
	var q := db().get_quest(qid)
	var steps: Array = q.get("steps", [])
	var i := _step_index(qid)
	if i >= steps.size():
		return ""
	var who := step_npc(q, i)
	if who == "@spot":
		i += 1
		who = ""
	if i < steps.size() and steps[i].get("type", "") == "goals":
		var parts: Array = []
		var goals: Array = steps[i].get("goals", [])
		for gi in goals.size():
			parts.append("%s %d/%d" % [goal_name(goals[gi]), goal_count(qid, gi), goal_target(goals[gi])])
		var where := String(steps[i].get("where", ""))
		return " · ".join(parts) + ((" (%s)" % where) if where != "" else "")
	if i < steps.size() and steps[i].get("type", "") == "battle":
		var b: Dictionary = steps[i]
		var place: String = db().get_map(b.get("map", "")).get("name", "") if b.get("map", "") != "" else ""
		var foe: String = db().get_enemy(b["enemy"]).get("name", b["enemy"])
		var where: String = b.get("where", "")
		return "Face %s%s%s." % [foe, (" " + where) if where != "" else "", (" (%s)" % place) if place != "" else ""]
	if who == "auto":
		return "Continue the story."
	var sp: String = db().get_speaker(who).get("name", who)
	var loc := find_npc(who)
	var at := (" in %s" % loc["name"]) if not loc.is_empty() else ""
	var fights_done := steps.slice(0, i).any(func(st): return st.get("type", "") == "battle")
	if fights_done and not steps.slice(i).any(func(st): return st.get("type", "") == "battle"):
		return "Return to %s%s to hand it in." % [sp, at]
	return "Talk to %s%s." % [sp, at]


## Applies the outcome of a battle. Returns a summary for the results screen.
## `quick` (0.48.1, "Make short work of it"): full XP and coins, but no random gear or junk is rolled.
func apply_battle_result(enemy_id: String, won: bool, fighter: Fighter, rng: RandomNumberGenerator, at_level: int = 0, quick: bool = false) -> Dictionary:
	inventory["health_potion"] = int(fighter.consumables.get("health_potion", 0))
	if int(inventory["health_potion"]) <= 0:
		inventory.erase("health_potion")
	var result := {"won": won, "xp": 0, "credits": 0, "loot": [], "levels_gained": 0, "new_level": level}
	if not won:
		return result
	var enemy := db().get_enemy(enemy_id)
	var enemy_level := at_level if at_level > 0 else int(enemy.get("level", 1))
	var rewards := Fighter.scaled_rewards(enemy, enemy_level)
	var diff := level - enemy_level
	var factor := clampf(1.0 - 0.25 * maxi(0, diff - 1), 0.25, 1.0)
	result["xp"] = int(round(float(rewards["xp"]) * factor))
	result["credits"] = roundi(int(rewards["credits"]) * Renown.coin_mult(self))
	victories[enemy_id] = int(victories.get(enemy_id, 0)) + 1
	foes_seen[enemy_id] = true
	if not Bestiary.sees_all(self) and Bestiary.knows_habits(self, enemy_id) \
			and int(victories[enemy_id]) == Bestiary.habits_need(self):   # 0.69: the win that teaches its habits
		result["habits"] = String(enemy.get("name", enemy_id))
	result["quest_notes"] = credit_kill(enemy_id, map_id, rng) + Bounties.credit_kill(self, enemy_id, map_id)
	# The loot stays on the enemy until you take it (take_loot / take_all_loot).
	take_all_loot()   # anything left from the fight before
	for entry in enemy.get("loot", []):
		if entry.has("class") and entry["class"] != class_id:
			continue
		var it := db().get_item(String(entry["item"]))
		if not (it.get("classes", []) as Array).is_empty() and not class_id in it["classes"] and not is_wanderer():
			continue
		if rng.randf() < float(entry.get("chance", 0)):
			result["loot"].append(gain_item(entry["item"], rng, false))
	var extra := "" if quick else Loot.battle_drop(self, enemy_level, bool(enemy.get("boss", false)), rng)
	if extra != "":
		result["loot"].append(gain_item(extra, rng, false))
	for h: String in Loot.heirloom_drops(self, enemy_id, rng):   # 0.50: legendary heirlooms
		result["loot"].append(gain_item(h, rng, false))
	for junk: String in ([] if quick else Loot.junk_drop(enemy, rng)):   # bits to sell: they fill the bag and the purse
		result["loot"].append(junk)
	unclaimed = {"coins": result["credits"], "items": result["loot"].duplicate()}
	result["levels_gained"] = add_xp(result["xp"])
	result["new_level"] = level
	return result


# --------------------------------------------------------------------------- save format

func to_dict() -> Dictionary:
	_ensure_saved_build_slots()
	_sync_direct_talents()
	return {
		"version": 19,
		"renown_xp": renown_xp, "bounty": bounty.duplicate(true), "delve_best": delve_best.duplicate(),
		"hide_untracked": hide_untracked, "play_seconds": play_seconds, "level_seconds": level_seconds.duplicate(),
		"name": char_name, "class_id": class_id, "spec_id": spec_id, "spec_path": spec_path, "spec_picks": spec_picks.duplicate(), "level": level, "xp": xp, "credits": credits,
		"stat_alloc": stat_alloc.duplicate(), "talents": talents.duplicate(),
		"equipped": equipped.duplicate(), "inventory": inventory.duplicate(), "victories": victories.duplicate(),
		"foes_seen": foes_seen.keys(), "bestiary_read": bestiary_read.keys(),
		"locked": locked.keys(), "acquired": acquired.duplicate(), "acquire_seq": acquire_seq, "bag_view": bag_view.duplicate(),
		"tips_on": tips_on, "tips_seen": tips_seen.keys(),
		"quest_steps": quest_steps.duplicate(), "quests_done": quests_done.duplicate(), "flags": flags.duplicate(),
		"quests_taken": quests_taken.keys(), "track_pin": track_pin.duplicate(), "track_off": track_off.keys(),
		"appearance": appearance.duplicate(), "german": german.duplicate(), "de_seen": de_seen.duplicate(),
		"de_status": de_status.duplicate(),
		"map_id": map_id, "map_pos": [map_pos.x, map_pos.y], "hp_frac": hp_frac, "mana_frac": mana_frac,
		"rolled": rolled.duplicate(true), "shop_state": shop_state.duplicate(true),
		"explored": explored.duplicate(), "heard_of": heard_of.duplicate(),
		"unclaimed": unclaimed.duplicate(true), "new_items": new_items.duplicate(),
		"bag_slots": bag_slots, "talent_resets": talent_resets, "quest_progress": quest_progress.duplicate(true), "home_map": home_map,
		"difficulty": difficulty, "fallen": fallen.duplicate(), "duel": duel.duplicate(true),
		"saved_builds": saved_builds.duplicate(true), "paid_trees": paid_trees.duplicate(true),
	}


static func from_dict(d: Dictionary) -> CharacterData:
	var c := CharacterData.new()
	c.char_name = d.get("name", "Hero")
	c.class_id = d.get("class_id", "warrior")
	c.level = int(d.get("level", 1))
	c.xp = int(d.get("xp", 0))
	c.credits = int(d.get("credits", 0))
	var old_names := {"iron": "might", "salt": "focus", "flame": "arcana", "tide": "finesse"}   # saves before version 5
	for s in CORE_STATS:
		var alloc: Dictionary = d.get("stat_alloc", {})
		c.stat_alloc[s] = int(alloc.get(s, alloc.get(old_names[s], 0)))
	for k in d.get("talents", {}).keys():
		c.talents[k] = int(d["talents"][k])
	c.spec_id = String(d.get("spec_id", ""))
	if c.spec_id != "" and c.db().specs.get(c.spec_id, {}).get("class", "") != c.class_id:
		c.spec_id = ""
	c.spec_path = String(d.get("spec_path", "")) if c.spec_id != "" else ""
	for k in d.get("spec_picks", {}).keys():
		c.spec_picks[String(k)] = String(d["spec_picks"][k])
	# Picks the spec no longer offers (0.30 rebuilt the Berserker, Root-witch and Hunter) are dropped: pick again.
	for r in c.spec_rows():
		if r["picked"] != "" and not (r["options"] as Array).any(func(o): return o["id"] == r["picked"]):
			c.spec_picks.erase(str(r["level"]))
	for id in d.get("rolled", {}).keys():   # before the gear, so rolled ids can be looked up
		var r: Dictionary = d["rolled"][id]
		if c.db().items.has(String(r.get("base", ""))):
			var bonus := {}
			for k in r.get("bonus", {}):
				bonus[String(k)] = int(r["bonus"][k])
			c.rolled[String(id)] = {"base": String(r["base"]), "bonus": bonus, "suffix": String(r.get("suffix", ""))}
			if int(r.get("hone", 0)) > 0:
				c.rolled[String(id)]["hone"] = int(r["hone"])
	Loot.register(c.rolled)
	var st: Dictionary = d.get("shop_state", {})
	if not st.is_empty():
		c.shop_state = {"restock": int(st.get("restock", -1)), "sold": Array(st.get("sold", [])).map(func(x): return String(x)),
			"haggled": {}}
		for k in st.get("haggled", {}):
			c.shop_state["haggled"][String(k)] = String(st["haggled"][k])
	var eq: Dictionary = (d.get("equipped", {}) as Dictionary).duplicate()
	if eq.has("armor"):   # before 0.36 there was one armour slot: it is the chest now (a cloak goes on the back)
		var old := String(eq["armor"])
		if String(c.db().get_item(old).get("slot", "")) == "back":
			eq["back"] = old
			eq["chest"] = "homespun_clothes"
		else:
			eq["chest"] = old
		eq.erase("armor")
	for slot in SLOTS:
		c.equipped[slot] = eq.get(slot, "")
		if not c.db().items.has(c.equipped[slot]):
			c.equipped[slot] = ""   # a rolled item whose base no longer exists
	for k in d.get("inventory", {}).keys():
		if c.db().items.has(k):
			c.inventory[k] = int(d["inventory"][k])
	for k in d.get("victories", {}).keys():
		c.victories[k] = int(d["victories"][k])
	for k: Variant in d.get("foes_seen", []):
		c.foes_seen[String(k)] = true
	for k: Variant in d.get("victories", {}).keys():   # saves from before 0.64: every foe you beat, you met
		c.foes_seen[String(k)] = true
	for k: Variant in d.get("bestiary_read", []):
		c.bestiary_read[String(k)] = true
	for k: Variant in d.get("locked", []):
		c.locked[String(k)] = true
	if int(d.get("version", 1)) < 18:   # heirlooms and set pieces already in the bag lock themselves
		for k: Variant in c.inventory.keys():
			if Bag.auto_locked(c.db().get_item(String(k))):
				c.locked[String(k)] = true
	for k: Variant in (d.get("acquired", {}) as Dictionary):
		c.acquired[String(k)] = int(d["acquired"][k])
	c.acquire_seq = int(d.get("acquire_seq", c.acquired.size()))
	for k: Variant in (d.get("bag_view", {}) as Dictionary):
		c.bag_view[String(k)] = String(d["bag_view"][k])
	# Tips are off by default since 0.68 (save version 19): older saves have them switched off once; Settings turns
	# them on again.
	c.tips_on = bool(d.get("tips_on", false)) and int(d.get("version", 1)) >= 19
	for k: Variant in d.get("tips_seen", []):
		c.tips_seen[String(k)] = true
	for k in d.get("quest_steps", {}).keys():
		c.quest_steps[k] = int(d["quest_steps"][k])
	for q in d.get("quests_done", []):
		c.quests_done.append(String(q))
	if d.has("quests_taken"):
		for q in d["quests_taken"]:
			c.quests_taken[String(q)] = true
	else:   # saves from before 0.48: side quests already begun count as taken; the others become offers
		for q in c.db().quests:
			if q.get("side", false) and int(c.quest_steps.get(q["id"], 0)) > 0 and not c.quests_done.has(q["id"]):
				c.quests_taken[q["id"]] = true
	for q in d.get("track_pin", []):
		c.track_pin.append(String(q))
	for q in d.get("track_off", []):
		c.track_off[String(q)] = true
	c.hide_untracked = bool(d.get("hide_untracked", false))
	c.renown_xp = int(d.get("renown_xp", 0))
	c.bounty = (d.get("bounty", {}) as Dictionary).duplicate(true)
	for k in (d.get("delve_best", {}) as Dictionary).keys():
		c.delve_best[String(k)] = int(d["delve_best"][k])
	c.play_seconds = float(d.get("play_seconds", 0.0))
	for k in (d.get("level_seconds", {}) as Dictionary).keys():
		c.level_seconds[String(k)] = float(d["level_seconds"][k])
	for k in d.get("flags", {}).keys():
		c.flags[k] = bool(d["flags"][k])
	var look: Dictionary = d.get("appearance", {})
	for k in look.keys():
		c.appearance[k] = String(look[k])
	if d.has("german"):
		for k in ["level", "pace", "help", "colors"]:
			c.german[k] = int(d["german"].get(k, c.german[k]))
	else:
		c.german["level"] = 1   # saves from before the German reader: start at A1 (change it in the pause menu)
	for k in d.get("de_seen", {}).keys():
		c.de_seen[k] = int(d["de_seen"][k])
	for k in d.get("de_status", {}).keys():
		c.de_status[k] = String(d["de_status"][k])
	c.map_id = String(d.get("map_id", ""))
	var mp: Array = d.get("map_pos", [0, 0])
	if mp.size() == 2:
		c.map_pos = Vector2(float(mp[0]), float(mp[1]))
	if int(d.get("version", 1)) < 4:
		c.map_id = ""   # saves from the old top-down world start again at the Abbey
	# Saves from before the Wanderer start already have a class: the choosing quest counts as done.
	if int(d.get("version", 1)) < 5 and c.class_id != WANDERER and not c.quests_done.has(PATH_QUEST):
		c.quests_done.append(PATH_QUEST)
		c.quest_steps[PATH_QUEST] = int(c.db().get_quest(PATH_QUEST).get("steps", []).size())
	c.hp_frac = clampf(float(d.get("hp_frac", 1.0)), 0.05, 1.0)
	c.mana_frac = clampf(float(d.get("mana_frac", 1.0)), 0.0, 1.0)
	for k in d.get("explored", []):
		if c.db().maps.has(String(k)):
			c.explored.append(String(k))
	for k in d.get("heard_of", []):
		if c.db().maps.has(String(k)):
			c.heard_of.append(String(k))
	var un: Dictionary = d.get("unclaimed", {})
	if not un.is_empty():
		c.unclaimed = {"coins": int(un.get("coins", 0)),
			"items": Array(un.get("items", [])).map(func(x): return String(x)).filter(func(x): return c.db().items.has(x))}
	for k in d.get("new_items", []):
		if c.inventory.has(String(k)):
			c.new_items.append(String(k))
	c.difficulty = String(d.get("difficulty", Difficulty.DEFAULT))
	if not Difficulty.DEFS.has(c.difficulty):
		c.difficulty = Difficulty.DEFAULT
	c.fallen = (d.get("fallen", {}) as Dictionary).duplicate()
	c.bag_slots = maxi(BAG_START, int(d.get("bag_slots", BAG_START)))
	c.talent_resets = int(d.get("talent_resets", 0))
	c.quest_progress = (d.get("quest_progress", {}) as Dictionary).duplicate(true)
	c.home_map = String(d.get("home_map", "abbey_garden"))
	c.duel = (d.get("duel", {}) as Dictionary).duplicate(true)
	if int(d.get("version", 1)) < 13:
		# 0.36: one talent point on choosing a class, then one per level, and new trees (core ability + talents):
		# every point comes back to spend again.
		c.talents.clear()
	if int(d.get("version", 1)) < 10:
		# Before 0.25 talents were passives and abilities came with levels: the new trees teach abilities, so every
		# point comes back to spend again (and spec rows that changed lose a pick that no longer exists).
		c.talents.clear()
	for k in c.talents.keys():
		if c.talent_node(String(k)).is_empty():
			c.talents.erase(k)
	c.saved_builds = [{}, {}, {}]
	var raw_builds: Variant = d.get("saved_builds", [])
	if raw_builds is Array:
		for i: int in mini(BUILD_SLOTS, (raw_builds as Array).size()):
			var entry: Variant = (raw_builds as Array)[i]
			if entry is Dictionary and not (entry as Dictionary).is_empty():
				var src: Dictionary = entry
				var sb_tal: Dictionary = {}
				if src.get("talents", {}) is Dictionary:
					for raw_k: Variant in (src["talents"] as Dictionary).keys():
						var rk := int((src["talents"] as Dictionary)[raw_k])
						if rk > 0:
							sb_tal[String(raw_k)] = rk
				var sb_picks: Dictionary = {}
				if src.get("spec_picks", {}) is Dictionary:
					for raw_k: Variant in (src["spec_picks"] as Dictionary).keys():
						var pv := String((src["spec_picks"] as Dictionary)[raw_k])
						if pv != "":
							sb_picks[String(raw_k)] = pv
				var sb_stats: Dictionary = {}
				var src_st: Dictionary = src.get("stat_alloc", {}) if src.get("stat_alloc", {}) is Dictionary else {}
				for st_name: String in CORE_STATS:
					sb_stats[st_name] = int(src_st.get(st_name, 0))
				var sb_eq: Dictionary = {}
				var src_eq: Dictionary = src.get("equipped", {}) if src.get("equipped", {}) is Dictionary else {}
				for s_name: String in SLOTS:
					sb_eq[s_name] = String(src_eq.get(s_name, ""))
				c.saved_builds[i] = {
					"name": String(src.get("name", "Build %d" % (i + 1))),
					"talents": sb_tal,
					"spec_picks": sb_picks,
					"stat_alloc": sb_stats,
					"equipped": sb_eq,
				}
	c.paid_trees = []
	var raw_paid: Variant = d.get("paid_trees", [])
	if int(d.get("version", 1)) >= 13 and raw_paid is Array:
		for entry: Variant in (raw_paid as Array):
			if entry is Dictionary:
				var clean_pt: Dictionary = {}
				for raw_k: Variant in (entry as Dictionary).keys():
					var rk := int((entry as Dictionary)[raw_k])
					if rk > 0 and not c.talent_node(String(raw_k)).is_empty():
						clean_pt[String(raw_k)] = rk
				c.paid_trees.append(clean_pt)
	if c.paid_trees.is_empty():
		c.paid_trees = [c.talents.duplicate()]
	if int(d.get("version", 1)) < 12 and c.equipped.get("ranged", "") == "":
		# 0.34 added the ranged slot: every hero gets a sling (a Mage a hazel wand) to try it.
		c.equipped["ranged"] = "hazel_wand" if c.class_id == "mage" else "shepherds_sling"
	if not d.has("explored"):
		# Saves from before the explored map: everywhere a finished quest went counts as walked, plus where you stand.
		c.visit(String(c.db().world_start.get("map", "abbey_yard")))
		c.visit(c.map_id)
		for q in c.quests_done:
			for sid in c.quest_places(q):
				c.visit(sid)
	c._repair_quest_state()
	return c


## Repairs unfinished quest indices and goal progress on load so old saves stay completable if quest steps change.
## Finished quests in `quests_done` are never touched.
func _repair_quest_state() -> void:
	for raw_qid: Variant in quest_steps.keys().duplicate():
		var qid: String = String(raw_qid)
		if quests_done.has(qid):
			continue
		var q: Dictionary = db().get_quest(qid)
		if q.is_empty():
			continue
		var steps: Array = q.get("steps", [])
		if steps.is_empty():
			continue
		var idx: int = clampi(int(quest_steps[qid]), 0, steps.size() - 1)
		quest_steps[qid] = idx
		var st: Dictionary = steps[idx]
		if String(st.get("type", "")) != "goals":
			if quest_progress.has(qid):
				quest_progress.erase(qid)
			continue
		if not quest_progress.has(qid):
			continue
		var goals: Array = st.get("goals", [])
		var prog: Variant = quest_progress[qid]
		if not (prog is Dictionary):
			quest_progress.erase(qid)
			continue
		var counts: Variant = (prog as Dictionary).get("counts", [])
		var found: Variant = (prog as Dictionary).get("found", [])
		var bad: bool = not (counts is Array) or not (found is Array)
		if not bad:
			var ca: Array = counts
			if not ca.is_empty() and ca.size() != goals.size():
				bad = true
			else:
				for gi: int in ca.size():
					var v: int = int(ca[gi])
					if v < 0 or v > goal_target(goals[gi]):
						bad = true
						break
		if not bad:
			for raw_key: Variant in (found as Array):
				var parts: PackedStringArray = String(raw_key).split(":")
				if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
					bad = true
					break
				var gi: int = int(parts[0])
				var si: int = int(parts[1])
				if gi < 0 or gi >= goals.size() or String(goals[gi].get("kind", "")) != "search":
					bad = true
					break
				var spots: Array = goals[gi].get("spots", [])
				if si < 0 or si >= spots.size():
					bad = true
					break
		if bad:
			quest_progress.erase(qid)
