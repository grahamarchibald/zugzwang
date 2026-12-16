class_name TalentTreeView
extends Control
## The class talent tree as icon nodes: three themed columns (each a way to play the class) by three tiers, rank
## badges, the points in each theme above its column, and lines from each talent to the ones that require it.
## Ability nodes (they teach a skill) wear the skill's icon and a gold corner; passives a glyph. Emits `hovered` and
## (when editable) `learned`.

signal hovered(node_id: String)
signal learned(node_id: String)

const NODE := 54.0
const ROW_GAP := 26.0
const TOP := 46.0
const GAP := 8.0

var c: CharacterData
var editable := false
var _centers: Dictionary = {}   # node id -> Vector2
var _links: Array = []          # [from_id, to_id]


func _init(p_char: CharacterData, p_editable: bool) -> void:
	c = p_char
	editable = p_editable
	custom_minimum_size = Vector2(360, 330)
	resized.connect(_layout)


func _ready() -> void:
	_build()
	_layout()


func _themes() -> Array:
	return c.talent_tree().get("themes", [])


func _tier_count() -> int:
	return (c.talent_tree().get("tier_requirements", [0]) as Array).size()


## The nodes of one theme in one tier.
func _cell(theme_id: String, tier: int) -> Array:
	return (c.talent_tree().get("nodes", []) as Array).filter(func(n): return n.get("theme", "") == theme_id and int(n.get("tier", 0)) == tier)


func _build() -> void:
	for node: Dictionary in c.talent_tree().get("nodes", []):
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
		var icon := SkillIcon.new(String(node.get("skill", "")), int(NODE) - 6)
		if String(node.get("skill", "")) == "":
			icon.glyph_override = glyph_for(node)
		icon.dim = rank == 0 and not (editable and c.can_learn_talent(node["id"])["ok"])
		icon.position = Vector2(3, 3)
		b.add_child(icon)
		var ring := Ring.new()
		ring.state = "max" if rank >= max_rank else ("some" if rank > 0 else ("open" if open else "locked"))
		ring.ability = String(node.get("skill", "")) != ""
		ring.size = Vector2(NODE, NODE)
		b.add_child(ring)
		var badge := UiKit.label("MAX" if rank >= max_rank else "%d/%d" % [rank, max_rank], 11,
			Color("#1b130c") if rank > 0 else Color("#e8dcc8"))
		badge.add_theme_font_override("font", UiKit.font("bold"))
		var bg := PanelContainer.new()
		bg.add_theme_stylebox_override("panel", UiKit._box(UiKit.GOLD if rank > 0 else Color("#3a2e24"), Color("#1b130c"), 3, 2, 1))
		bg.add_child(badge)
		bg.position = Vector2(NODE - 28, NODE - 16)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		add_child(b)
		for r in node.get("requires", []):
			_links.append([r, node["id"]])


func _row_h() -> float:
	return maxf(NODE + ROW_GAP, (size.y - TOP) / maxf(_tier_count(), 1))


func _layout() -> void:
	var themes := _themes()
	var col_w := size.x / maxf(themes.size(), 1)
	var row_h := _row_h()
	for ti in themes.size():
		for t in _tier_count():
			var cell := _cell(themes[ti]["id"], t)
			var w := cell.size() * NODE + (cell.size() - 1) * GAP
			for k in cell.size():
				var x := col_w * ti + (col_w - w) / 2.0 + k * (NODE + GAP) + NODE / 2.0
				var y := TOP + row_h * t + NODE / 2.0
				_centers[cell[k]["id"]] = Vector2(x, y)
	for ch in get_children():
		if ch.has_meta("node_id") and _centers.has(ch.get_meta("node_id")):
			(ch as Control).position = _centers[ch.get_meta("node_id")] - Vector2(NODE, NODE) / 2.0
	queue_redraw()


func _draw() -> void:
	var themes := _themes()
	var col_w := size.x / maxf(themes.size(), 1)
	var row_h := _row_h()
	var f := UiKit.font("title")
	var pts := c.theme_points()
	for ti in themes.size():
		var x0 := col_w * ti
		var tname := String(themes[ti]["name"])
		var n := int(pts.get(themes[ti]["id"], 0))
		var w := f.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(x0 + (col_w - w) / 2.0, 16), tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
			Color("#e7c56f") if n > 0 else Color("#b8a888"))
		var sub := "%d point%s" % [n, "" if n == 1 else "s"]
		var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(f, Vector2(x0 + (col_w - sw) / 2.0, 31), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#8a7a62"))
		if ti > 0:
			draw_line(Vector2(x0, 6), Vector2(x0, size.y - 4), Color(0.42, 0.32, 0.2, 0.35), 1.0)
	for t in _tier_count():
		var y := TOP + row_h * t - 6.0
		var req := c.tier_requirement(t)
		var open := c.talent_points_spent() >= req
		var label: String = ["I", "II", "III", "IV"][mini(t, 3)] + ("" if req == 0 else " · %d" % req)
		draw_string(f, Vector2(2, y + 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e7c56f") if open else Color("#7d6e5c"))
	for l in _links:
		if not (_centers.has(l[0]) and _centers.has(l[1])):
			continue
		var a: Vector2 = _centers[l[0]] + Vector2(0, NODE / 2.0)
		var b: Vector2 = _centers[l[1]] - Vector2(0, NODE / 2.0)
		var lit := c.talent_rank(l[0]) > 0
		var col := Color("#e7c56f") if lit else Color("#5a4a3a")
		var mid := (a.y + b.y) / 2.0
		var pts_line := PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b])
		draw_polyline(pts_line, Color(0, 0, 0, 0.6), 5.0, true)
		draw_polyline(pts_line, col, 2.5, true)


## A glyph for a talent from what it modifies (its first modifier).
static func glyph_for(node: Dictionary) -> String:
	var mods: Array = node.get("mods", [])
	if mods.is_empty() and not (node.get("ranks", []) as Array).is_empty():
		mods = node["ranks"][-1].get("mods", [])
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
	## Frame around a talent node: gold when maxed, bronze when partly learned, dark when locked; abilities get a gold
	## corner so they stand out from passives.
	var state := "open"
	var ability := false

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
		if ability:
			draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(14, 0), Vector2(0, 14)]), Color("#e7c56f"))
