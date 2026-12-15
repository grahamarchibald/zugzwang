class_name TalentTreeView
extends Control
## The class talent tree as icon nodes: one row per tier, rank badges, and lines from each talent to the ones that
## require it. Emits `hovered` and (when editable) `learned`.

signal hovered(node_id: String)
signal learned(node_id: String)

const NODE := 64.0
const ROW_GAP := 34.0
const TOP := 26.0

var c: CharacterData
var editable := false
var _centers: Dictionary = {}   # node id -> Vector2
var _links: Array = []          # [from_id, to_id]


func _init(p_char: CharacterData, p_editable: bool) -> void:
	c = p_char
	editable = p_editable
	custom_minimum_size = Vector2(360, 380)
	resized.connect(_layout)


func _ready() -> void:
	_build()
	_layout()


func _tiers() -> Array:
	var out: Array = []
	var tree := c.talent_tree()
	for t in (tree.get("tier_requirements", [0]) as Array).size():
		out.append((tree.get("nodes", []) as Array).filter(func(n): return int(n.get("tier", 0)) == t))
	return out


func _build() -> void:
	for tier_nodes in _tiers():
		for node in tier_nodes:
			var b := Button.new()
			b.custom_minimum_size = Vector2(NODE, NODE)
			b.size = Vector2(NODE, NODE)
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.set_meta("node_id", node["id"])
			b.mouse_entered.connect(func(): hovered.emit(node["id"]))
			b.pressed.connect(func(): if editable: learned.emit(node["id"]))
			var rank := c.talent_rank(node["id"])
			var max_rank := int(node.get("max_rank", 1))
			var open: bool = c.talent_points_spent() >= c.tier_requirement(int(node.get("tier", 0)))
			var icon := SkillIcon.new("", int(NODE) - 6)
			icon.glyph_override = glyph_for(node)
			icon.dim = rank == 0 and not (editable and c.can_learn_talent(node["id"])["ok"])
			icon.position = Vector2(3, 3)
			b.add_child(icon)
			var ring := Ring.new()
			ring.state = "max" if rank >= max_rank else ("some" if rank > 0 else ("open" if open else "locked"))
			ring.size = Vector2(NODE, NODE)
			b.add_child(ring)
			var badge := UiKit.label("MAX" if rank >= max_rank else "%d/%d" % [rank, max_rank], 12,
				Color("#1b130c") if rank > 0 else Color("#e8dcc8"))
			badge.add_theme_font_override("font", UiKit.font("bold"))
			var bg := PanelContainer.new()
			bg.add_theme_stylebox_override("panel", UiKit._box(UiKit.GOLD if rank > 0 else Color("#3a2e24"), Color("#1b130c"), 3, 2, 1))
			bg.add_child(badge)
			bg.position = Vector2(NODE - 30, NODE - 18)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bg)
			add_child(b)
			for r in node.get("requires", []):
				_links.append([r, node["id"]])


func _layout() -> void:
	var tiers := _tiers()
	var rows := tiers.size()
	var row_h := maxf(NODE + ROW_GAP, (size.y - TOP) / maxf(rows, 1))
	for ch in get_children():
		if not ch.has_meta("node_id"):
			continue
		var id: String = ch.get_meta("node_id")
		for t in rows:
			var ids: Array = tiers[t].map(func(n): return n["id"])
			var i := ids.find(id)
			if i < 0:
				continue
			var x := size.x * (i + 1) / float(ids.size() + 1)
			var y := TOP + row_h * t + NODE / 2.0
			_centers[id] = Vector2(x, y)
			(ch as Control).position = Vector2(x, y) - Vector2(NODE, NODE) / 2.0
	queue_redraw()


func _draw() -> void:
	var tiers := _tiers()
	var row_h := maxf(NODE + ROW_GAP, (size.y - TOP) / maxf(tiers.size(), 1))
	var f := UiKit.font("title")
	for t in tiers.size():
		var y := TOP + row_h * t - 8.0
		var req := c.tier_requirement(t)
		var open := c.talent_points_spent() >= req
		var label := "Tier %s" % ["I", "II", "III", "IV"][mini(t, 3)] + ("" if req == 0 else "  ·  %d pts" % req)
		draw_string(f, Vector2(2, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e7c56f") if open else Color("#7d6e5c"))
		if t > 0:
			draw_line(Vector2(0, y - 14), Vector2(size.x, y - 14), Color(0.42, 0.32, 0.2, 0.5), 1.0)
	for l in _links:
		if not (_centers.has(l[0]) and _centers.has(l[1])):
			continue
		var a: Vector2 = _centers[l[0]] + Vector2(0, NODE / 2.0)
		var b: Vector2 = _centers[l[1]] - Vector2(0, NODE / 2.0)
		var lit := c.talent_rank(l[0]) > 0
		var col := Color("#e7c56f") if lit else Color("#5a4a3a")
		var mid := (a.y + b.y) / 2.0
		var pts := PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b])
		draw_polyline(pts, Color(0, 0, 0, 0.6), 6.0, true)
		draw_polyline(pts, col, 3.0, true)


## A glyph for a talent from what it modifies (its first modifier).
static func glyph_for(node: Dictionary) -> String:
	var mods: Array = node.get("mods", [])
	if mods.is_empty():
		return "star"
	var m: Dictionary = mods[0]
	match m.get("type", ""):
		"stat_pct", "stat_flat":
			return {"max_hp": "heal", "iron": "sword", "tide": "charge", "flame": "star", "salt": "scales"}.get(m.get("stat", ""), "star")
		"damage_kind_pct":
			return {"physical": "axe", "holy": "sun", "magic": "flame"}.get(m.get("kind", ""), "burst")
		"skill_damage_pct", "skill_heal_pct", "skill_cost", "skill_cooldown", "skill_status_chance":
			return SkillIcon.glyph_for(m.get("skill", ""))
		"rage_on_hit":
			return "horn"
		"block":
			return "tower"
		"crit":
			return "burst"
		"resource_regen", "resource_max":
			return "mana"
		"momentum_pct":
			return "whirl"
		"potion_pct":
			return "flask"
		"block_strength", "deflect":
			return "aegis"
		"crit_damage":
			return "burst"
		"dot_pct", "dot_turns":
			return "flame"
		"lifesteal", "low_hp_damage":
			return "bleed"
		"low_hp_heal":
			return "heal"
		"opening_damage_pct", "initiative":
			return "charge"
		"shatter_pct":
			return "ice"
		"proc_chance":
			return "star"
	return "star"


class Ring:
	extends Control
	## Frame around a talent node: gold when maxed, bronze when partly learned, dark when locked.
	var state := "open"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var col: Color = {"max": Color("#f2cf6b"), "some": Color("#c08a3e"), "open": Color("#8a7356"), "locked": Color("#3e342a")}[state]
		draw_rect(r.grow(-1.0), col, false, 3.0 if state in ["max", "some"] else 2.0)
		if state == "max":
			draw_rect(r.grow(2.0), Color(col, 0.35), false, 2.0)
		if state == "locked":
			draw_rect(r.grow(-3.0), Color(0, 0, 0, 0.45))
