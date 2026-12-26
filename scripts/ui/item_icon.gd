class_name ItemIcon
extends Control
## An item's picture (0.72), wherever it is listed: the bag, the worn slots, loot, shops. It looks for, in order:
##   assets/art/items/<id>.png        a hand-coloured woodcut painted with Gemini (tools/gemini_paint.py --batch icons,
##                                    cut by tools/cut_icons.py)
##   assets/art/items/draft/<id>.png  a stand-in baked from the painted gear the figures wear (tools/bake_item_icons.gd)
##   an inked shape for the item's kind, as before.
## The object alone is painted. The game draws what is behind it (`tiled`): a paper tile washed in the rarity's colour,
## and a wax corner seal on epics and legendaries, so a change of rarity never needs a new picture.

const DIR := "res://assets/art/items/"

var item_id := ""
var slot := ""
var item_type := ""
var tint := Color("#7a6852")
var ghost := false
var dimmed := false
## Draws its own tile and rarity border (lists and shops; the bag's squares have their own border).
var framed := false
var _tex: Texture2D

static var _cache: Dictionary = {}


func _init(p_item_id: String, p_ghost: bool = false, p_dimmed: bool = false, p_slot: String = "") -> void:
	item_id = p_item_id
	ghost = p_ghost
	dimmed = p_dimmed
	slot = p_slot
	var item := GameDB.get_db().get_item(item_id) if item_id != "" else {}
	if not item.is_empty():
		slot = String(item.get("slot", p_slot))
		item_type = String(item.get("type", ""))
		tint = Color(String(item.get("color", "#8f7553")))
		_tex = texture_for(item_id)
	elif ghost:
		tint = UiKit.MUTED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## A framed icon of a fixed size, for a row in a list.
static func boxed(p_item_id: String, side: float = 44.0) -> ItemIcon:
	var i := ItemIcon.new(p_item_id)
	i.framed = true
	i.custom_minimum_size = Vector2(side, side)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


## "painted", "draft" or "" (only the inked shape).
static func source_of(p_item_id: String) -> String:
	p_item_id = Loot.base_of(p_item_id)   # "Ironbark Blade of the Knight" is a rolled ironbark_blade
	if ResourceLoader.exists(DIR + p_item_id + ".png"):
		return "painted"
	return "draft" if ResourceLoader.exists(DIR + "draft/" + p_item_id + ".png") else ""


static func texture_for(p_item_id: String) -> Texture2D:
	p_item_id = Loot.base_of(p_item_id)
	if not _cache.has(p_item_id):
		var src := source_of(p_item_id)
		var t: Texture2D = null
		if src != "":
			var img := (load(DIR + ("draft/" if src == "draft" else "") + p_item_id + ".png") as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()   # a 192 px picture shown at 40: without them the ink lines break up
			t = ImageTexture.create_from_image(img)
		_cache[p_item_id] = t
	return _cache[p_item_id]


func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var item := GameDB.get_db().get_item(item_id) if item_id != "" else {}
	var side := minf(size.x, size.y)
	if side < 8.0:
		return
	if not item.is_empty() and not ghost:
		_draw_tile(item)
	if _tex != null:
		var m := side * (0.09 if framed else 0.05)
		var r := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side)).grow(-m)
		draw_texture_rect(_tex, Rect2(r.position + Vector2(1.5, 2.0), r.size), false, Color(0, 0, 0, 0.22 if not dimmed else 0.08))
		draw_texture_rect(_tex, r, false, Color(1, 1, 1, 0.5) if dimmed else Color.WHITE)
	else:
		_draw_shape()
	if String(item.get("rarity", "")) in ["epic", "legendary"] and not ghost:
		_draw_corner_seal(UiKit.rarity_color(item), String(item["rarity"]) == "legendary")


## The tile: a wash of the rarity's colour rising from the foot, cut by hatching. Plain and common things get none.
func _draw_tile(item: Dictionary) -> void:
	var col := UiKit.rarity_color(item)
	var rarity := String(item.get("rarity", "common"))
	var r := Rect2(Vector2.ZERO, size)
	if framed:
		draw_rect(r, Color("#f6ebd1"))
	else:
		r = r.grow_individual(0.0, offset_top, 0.0, -offset_bottom)   # the bag cell's whole square, not only the icon's part
	if not rarity in ["poor", "common"]:
		var in_r := r.grow(-3.0)
		var a := 0.30 if not dimmed else 0.12
		draw_polygon(PackedVector2Array([in_r.position, Vector2(in_r.end.x, in_r.position.y), in_r.end, Vector2(in_r.position.x, in_r.end.y)]),
			PackedColorArray([Color(col, a * 0.15), Color(col, a * 0.15), Color(col, a), Color(col, a)]))
		var n := 5
		for i in n:
			var y := in_r.end.y - 2.0 - i * 3.2
			draw_line(Vector2(in_r.position.x + 1.0, y), Vector2(in_r.end.x - 1.0, y), Color(col, a * (1.0 - i / float(n))), 1.0)
	if framed:
		draw_rect(r.grow(-1.0), Color(Brand.SOOT, 0.9), false, 2.0)
		draw_rect(r.grow(-3.5), col, false, 2.0)


## A drop of wax in the lower right corner: plum on an epic, orange with a gilt rim on a legendary.
func _draw_corner_seal(col: Color, gilt: bool) -> void:
	var rad := clampf(minf(size.x, size.y) * 0.105, 4.0, 9.0)
	var at := Vector2(size.x - rad * 1.5, size.y - rad * (1.5 if framed else 1.1))
	draw_circle(at, rad + 1.4, Brand.SOOT, true, -1.0, true)
	draw_circle(at, rad, Color("#e7c56f") if gilt else col, true, -1.0, true)
	draw_circle(at, rad * (0.74 if gilt else 0.62), col if gilt else col.darkened(0.25), true, -1.0, true)
	draw_circle(at - Vector2(rad, rad) * 0.3, rad * 0.2, Color(1, 1, 1, 0.5), true, -1.0, true)


## The inked silhouette for a gear slot, item type, consumable or junk.
func _draw_shape() -> void:
	var cx: float = size.x * 0.5
	var cy: float = size.y * 0.5
	var r: float = minf(size.x, size.y) * 0.34
	var alpha: float = 0.35 if ghost else (0.45 if dimmed else 1.0)
	var ink := Color(UiKit.TEXT, alpha)
	var fill := Color(UiKit.MUTED, 0.22) if ghost else Color(tint, alpha)
	var kind: String = slot if slot in ["head", "shoulder", "chest", "back", "trinket", "consumable", "junk"] else (item_type if item_type != "" else slot)
	match kind:
		"sword", "hirschfanger", "main_hand":
			draw_line(Vector2(cx - r * 0.75, cy + r * 0.75), Vector2(cx + r * 0.8, cy - r * 0.8), fill, 5.0, true)
			draw_line(Vector2(cx - r * 0.75, cy + r * 0.75), Vector2(cx + r * 0.8, cy - r * 0.8), ink, 1.8, true)
			draw_line(Vector2(cx - r * 0.55, cy + r * 0.15), Vector2(cx - r * 0.1, cy + r * 0.6), ink, 3.0, true)
		"axe":
			draw_line(Vector2(cx - r * 0.6, cy + r * 0.8), Vector2(cx + r * 0.55, cy - r * 0.75), Color("#6b4a2a", alpha), 3.4, true)
			var blade := PackedVector2Array([
				Vector2(cx + r * 0.15, cy - r * 0.75), Vector2(cx + r * 0.85, cy - r * 0.35),
				Vector2(cx + r * 0.65, cy + r * 0.25), Vector2(cx + r * 0.05, cy - r * 0.15),
			])
			draw_colored_polygon(blade, fill)
			draw_polyline(blade + PackedVector2Array([blade[0]]), ink, 1.8, true)
		"mace", "warhammer", "club":
			draw_line(Vector2(cx - r * 0.65, cy + r * 0.75), Vector2(cx + r * 0.35, cy - r * 0.35), Color("#6b4a2a", alpha), 3.4, true)
			draw_circle(Vector2(cx + r * 0.45, cy - r * 0.45), r * 0.38, fill)
			draw_arc(Vector2(cx + r * 0.45, cy - r * 0.45), r * 0.38, 0.0, TAU, 16, ink, 1.8, true)
		"staff", "wand":
			draw_line(Vector2(cx - r * 0.65, cy + r * 0.8), Vector2(cx + r * 0.5, cy - r * 0.55), Color("#6b4a2a", alpha), 3.2, true)
			draw_circle(Vector2(cx + r * 0.55, cy - r * 0.6), r * 0.28, fill)
			draw_arc(Vector2(cx + r * 0.55, cy - r * 0.6), r * 0.28, 0.0, TAU, 14, ink, 1.6, true)
		"shield", "off_hand":
			var sh := PackedVector2Array([
				Vector2(cx - r * 0.65, cy - r * 0.7), Vector2(cx + r * 0.65, cy - r * 0.7),
				Vector2(cx + r * 0.55, cy + r * 0.2), Vector2(cx, cy + r * 0.85),
				Vector2(cx - r * 0.55, cy + r * 0.2),
			])
			draw_colored_polygon(sh, fill)
			draw_polyline(sh + PackedVector2Array([sh[0]]), ink, 2.0, true)
		"tome":
			var book := Rect2(cx - r * 0.65, cy - r * 0.75, r * 1.3, r * 1.5)
			draw_rect(book, fill)
			draw_rect(book, ink, false, 2.0)
			draw_line(Vector2(cx - r * 0.35, cy - r * 0.75), Vector2(cx - r * 0.35, cy + r * 0.75), ink, 1.6)
		"bow", "crossbow", "sling", "spear", "ranged":
			draw_arc(Vector2(cx - r * 0.25, cy), r * 0.8, -PI * 0.42, PI * 0.42, 16, ink, 3.0, true)
			draw_line(Vector2(cx - r * 0.05, cy - r * 0.78), Vector2(cx - r * 0.05, cy + r * 0.78), Color(UiKit.MUTED, alpha), 1.4, true)
			draw_line(Vector2(cx - r * 0.55, cy), Vector2(cx + r * 0.75, cy), fill, 2.6, true)
		"head", "helm", "hood", "hat":
			draw_arc(Vector2(cx, cy + r * 0.1), r * 0.7, PI, TAU, 18, ink, 2.2, true)
			var helm := PackedVector2Array([
				Vector2(cx - r * 0.7, cy + r * 0.1), Vector2(cx - r * 0.55, cy - r * 0.55),
				Vector2(cx, cy - r * 0.75), Vector2(cx + r * 0.55, cy - r * 0.55),
				Vector2(cx + r * 0.7, cy + r * 0.1), Vector2(cx + r * 0.5, cy + r * 0.65),
				Vector2(cx - r * 0.5, cy + r * 0.65),
			])
			draw_colored_polygon(helm, fill)
			draw_polyline(helm + PackedVector2Array([helm[0]]), ink, 2.0, true)
			draw_line(Vector2(cx - r * 0.42, cy + r * 0.15), Vector2(cx + r * 0.42, cy + r * 0.15), ink, 2.0)
		"shoulder", "pauldrons", "mantle":
			var pa := PackedVector2Array([
				Vector2(cx - r * 0.85, cy + r * 0.45), Vector2(cx - r * 0.65, cy - r * 0.45),
				Vector2(cx, cy - r * 0.6), Vector2(cx + r * 0.65, cy - r * 0.45),
				Vector2(cx + r * 0.85, cy + r * 0.45), Vector2(cx, cy + r * 0.15),
			])
			draw_colored_polygon(pa, fill)
			draw_polyline(pa + PackedVector2Array([pa[0]]), ink, 2.0, true)
		"chest", "armour", "armor", "robe", "mail", "plate", "leather", "cloth":
			var ch := PackedVector2Array([
				Vector2(cx - r * 0.55, cy - r * 0.75), Vector2(cx - r * 0.25, cy - r * 0.55),
				Vector2(cx + r * 0.25, cy - r * 0.55), Vector2(cx + r * 0.55, cy - r * 0.75),
				Vector2(cx + r * 0.8, cy - r * 0.2), Vector2(cx + r * 0.55, cy + r * 0.8),
				Vector2(cx - r * 0.55, cy + r * 0.8), Vector2(cx - r * 0.8, cy - r * 0.2),
			])
			draw_colored_polygon(ch, fill)
			draw_polyline(ch + PackedVector2Array([ch[0]]), ink, 2.0, true)
		"back", "cloak", "cape":
			var cl := PackedVector2Array([
				Vector2(cx - r * 0.45, cy - r * 0.75), Vector2(cx + r * 0.45, cy - r * 0.75),
				Vector2(cx + r * 0.78, cy + r * 0.8), Vector2(cx, cy + r * 0.6),
				Vector2(cx - r * 0.78, cy + r * 0.8),
			])
			draw_colored_polygon(cl, fill)
			draw_polyline(cl + PackedVector2Array([cl[0]]), ink, 2.0, true)
		"trinket", "charm", "amulet", "ring":
			draw_arc(Vector2(cx, cy - r * 0.3), r * 0.42, PI, TAU, 14, ink, 1.8, true)
			draw_circle(Vector2(cx, cy + r * 0.25), r * 0.45, fill)
			draw_arc(Vector2(cx, cy + r * 0.25), r * 0.45, 0.0, TAU, 16, ink, 2.0, true)
		"potion", "consumable":
			# Cork seated inside a glass neck that joins straight into the flask bulb.
			var cork := Rect2(cx - r * 0.18, cy - r * 0.84, r * 0.36, r * 0.28)
			draw_rect(cork, Color("#8c6239", alpha))
			draw_rect(cork, ink, false, 1.6)
			var neck := Rect2(cx - r * 0.22, cy - r * 0.58, r * 0.44, r * 0.34)
			draw_rect(neck, Color("#e8dfd0", alpha))
			draw_line(Vector2(neck.position.x, neck.position.y), Vector2(neck.position.x, neck.end.y), ink, 1.8, true)
			draw_line(Vector2(neck.end.x, neck.position.y), Vector2(neck.end.x, neck.end.y), ink, 1.8, true)
			draw_line(Vector2(neck.position.x - r * 0.06, neck.position.y), Vector2(neck.end.x + r * 0.06, neck.position.y), ink, 2.0, true)
			draw_circle(Vector2(cx, cy + r * 0.22), r * 0.56, Color("#c94338", alpha))
			draw_arc(Vector2(cx, cy + r * 0.22), r * 0.56, 0.0, TAU, 18, ink, 2.0, true)
		_:
			var bag := PackedVector2Array([
				Vector2(cx - r * 0.3, cy - r * 0.65), Vector2(cx + r * 0.3, cy - r * 0.65),
				Vector2(cx + r * 0.65, cy + r * 0.1), Vector2(cx + r * 0.45, cy + r * 0.75),
				Vector2(cx - r * 0.45, cy + r * 0.75), Vector2(cx - r * 0.65, cy + r * 0.1),
			])
			draw_colored_polygon(bag, fill)
			draw_polyline(bag + PackedVector2Array([bag[0]]), ink, 1.8, true)
