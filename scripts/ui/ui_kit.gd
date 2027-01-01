class_name UiKit
extends RefCounted
## Shared colours, theme and small widget builders. All UI is built in code so scenes stay tiny.

const BG := Color("#3a2a1c")              # dark wood behind the book/panels
const PANEL := Color("#efe2c2")           # parchment
const PANEL_LIGHT := Color("#e2cfa3")     # darker parchment for cards and rows
const BORDER := Color("#5a4530")
const ACCENT := Color("#9c3f1c")          # terracotta ink: headings, highlights
const GOLD := Color("#e7c56f")            # gilded text on wood and dark backgrounds
const TEXT := Color("#2e2318")            # ink
const MUTED := Color("#6e5a42")           # sepia
const GOOD := Color("#3f6f2a")
const BAD := Color("#a3301f")
const WARN := Color("#a5621a")
const WOOD := Color("#6b4a2a")
const WOOD_DARK := Color("#3f2a17")
const BUTTON_TEXT := Color("#f6ead0")
const HP_COLOR := Color("#b5362c")
const MOMENTUM_COLOR := Color("#d9a441")
const RESOURCE_COLORS := {"rage": Color("#c4501c"), "mana": Color("#3a6fb0"), "energy": Color("#c9a227")}
const RARITY_COLORS := {"poor": Color("#7d756a"), "common": Color("#3d3226"), "uncommon": Color("#2f7a2a"), "rare": Color("#2a5e9e"), "epic": Color("#7a3a9e"), "legendary": Color("#c0661a")}
const STAT_INFO := {
	"iron": "Weapon damage, +0.5 armour per point, and it pierces enemy blocks.",
	"salt": "+3 max health per point, stronger heals, faster recovery; resists critical hits, poison and bleeding.",
	"flame": "Spell damage, +0.5 ward per point, critical strike chance, deflects enemy spells.",
	"tide": "Turn order, block chance and +1% Momentum gained per point.",
}

const PAPER_SHADER := """
shader_type canvas_item;
render_mode blend_mul;
uniform float grain = 0.035;
uniform float wash = 0.025;
uniform float vignette = 0.3;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 px = FRAGCOORD.xy;
	float n = noise(px * 0.7) * 0.45 + noise(px * 0.09) * 0.35 + noise(px * 0.018) * 0.2;
	float blot = noise(px * 0.0045 + vec2(3.7, 1.3)) * 0.6 + noise(px * 0.011) * 0.4;
	vec2 uv = SCREEN_UV - 0.5;
	float v = 1.0 - vignette * dot(uv, uv) * 1.5;
	COLOR = vec4(vec3((1.0 - grain * n - wash * blot) * v) * vec3(1.0, 0.985, 0.95), 1.0);
}
"""

static var _fonts: Dictionary = {}


## Fonts: "body" (Alegreya), "bold", "italic", "title" (Cinzel), "black" (Manufacturing Consent, a Textura, 0.72.3:
## screen titles only; the logo is drawn). All SIL Open Font License, in assets/fonts.
static func font(kind: String = "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	if kind == "black":
		_fonts[kind] = load("res://assets/fonts/ManufacturingConsent.ttf")
		return _fonts[kind]
	var file: String = {"title": "Cinzel.ttf", "italic": "Alegreya-Italic.ttf"}.get(kind, "Alegreya.ttf")
	var weight: int = {"title": 700, "bold": 800, "italic": 500}.get(kind, 500)
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/" + file)
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_fonts[kind] = fv
	return fv


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 17
	t.set_color("font_color", "Label", TEXT)
	# Buttons are wooden plaques with parchment lettering.
	t.set_color("font_color", "Button", BUTTON_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", BUTTON_TEXT)
	t.set_color("font_disabled_color", "Button", Color("#cbbd9f"))
	t.set_stylebox("normal", "Button", _box(WOOD, WOOD_DARK, 3, 10, 2))
	t.set_stylebox("hover", "Button", _box(WOOD.lightened(0.12), GOLD.darkened(0.2), 3, 10, 2))
	t.set_stylebox("pressed", "Button", _box(WOOD_DARK, GOLD.darkened(0.2), 3, 10, 2))
	t.set_stylebox("disabled", "Button", _box(Color("#8c7a62"), Color("#6b5b46"), 3, 10, 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# 0.57: a check box looks the same ticked or not (only the tick changes), with light lettering on dark wood:
	# before, an unticked box took the light button plaque with the page's dark text and read as greyed out.
	var check_box := _box(WOOD_DARK, Color(GOLD.darkened(0.45), 0.9), 3, 8, 1)
	var check_hover := _box(WOOD_DARK.lightened(0.1), GOLD.darkened(0.2), 3, 8, 1)
	for st: String in ["normal", "pressed"]:
		t.set_stylebox(st, "CheckBox", check_box)
	for st: String in ["hover", "hover_pressed"]:
		t.set_stylebox(st, "CheckBox", check_hover)
	for col: String in ["font_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(col, "CheckBox", BUTTON_TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_icon("unchecked", "CheckBox", _unchecked_icon())
	t.set_icon("unchecked_disabled", "CheckBox", _unchecked_icon())
	t.set_stylebox("panel", "PanelContainer", _parchment(12))
	t.set_stylebox("panel", "TabContainer", _parchment(14))
	t.set_stylebox("tab_selected", "TabContainer", _tab(PANEL, BORDER))
	t.set_stylebox("tab_unselected", "TabContainer", _tab(Color("#c9b285"), Color(BORDER, 0.7)))
	t.set_stylebox("tab_hovered", "TabContainer", _tab(Color("#dcc89c"), BORDER))
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", Color("#4a3a28"))
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_font("font", "TabContainer", font("title"))
	t.set_font_size("font_size", "TabContainer", 16)
	t.set_stylebox("normal", "LineEdit", _box(Color("#f7eed8"), BORDER, 3, 8, 2))
	t.set_stylebox("focus", "LineEdit", _box(Color("#fbf4e2"), ACCENT, 3, 8, 2))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.7))
	t.set_color("caret_color", "LineEdit", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("italics_font", "RichTextLabel", font("italic"))
	t.set_stylebox("panel", "TooltipPanel", _box(PANEL, BORDER, 3, 8, 2))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font("font", "TooltipLabel", font("body"))
	return t


## An empty tick box with a light rim (Godot's own is dark grey and vanishes on the dark wood a check box sits on).
static func _unchecked_icon() -> ImageTexture:
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(1, 1, n - 2, n - 2), Color(BUTTON_TEXT, 0.85))
	img.fill_rect(Rect2i(3, 3, n - 6, n - 6), Color(0.08, 0.05, 0.03, 0.55))
	return ImageTexture.create_from_image(img)


static func _box(bg: Color, border: Color, radius: int, pad: int, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb


static func _parchment(pad: int, bg: Color = PANEL) -> StyleBoxFlat:
	var sb := _box(bg, BORDER, 4, pad, 2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	return sb


static func _tab(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := _box(bg, border, 0, 14, 2)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.border_width_bottom = 0
	return sb


## Full-screen paper grain + vignette, multiplied over everything below it. Add it last.
static func paper_overlay() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = PAPER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	r.material = mat
	return r


## A round gilt medallion with an initial (portraits until real art exists).
static func draw_medallion(ci: CanvasItem, center: Vector2, radius: float, letter: String, col: Color) -> void:
	ci.draw_circle(center, radius, TEXT)
	ci.draw_circle(center, radius - 3, Color("#c9a24f"))
	ci.draw_circle(center, radius * 0.86, TEXT)
	ci.draw_circle(center, radius * 0.82, col.darkened(0.25))
	ci.draw_circle(center + Vector2(-radius * 0.2, -radius * 0.25), radius * 0.38, Color(1, 1, 1, 0.12))
	var f := font("title")
	var fs := int(radius * 0.85)
	var sz := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var at := center + Vector2(-sz.x / 2.0, sz.y * 0.32)
	ci.draw_string_outline(f, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, TEXT)
	ci.draw_string(f, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f6ead0"))


## Small gilt-and-iron diamond crest with a gold "!" for roaming foes (beside name label) and battle nameplates.
static func draw_quest_foe_mark(ci: CanvasItem, center: Vector2, radius: float = 9.0) -> void:
	var r := radius
	var mk_diamond := func(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
		return PackedVector2Array([c + Vector2(0, -ry), c + Vector2(rx, 0), c + Vector2(0, ry), c + Vector2(-rx, 0)])
	ci.draw_colored_polygon(mk_diamond.call(center + Vector2(0.8, 1.4), r * 0.96, r * 1.12), Color(0, 0, 0, 0.48))
	ci.draw_colored_polygon(mk_diamond.call(center, r * 0.98, r * 1.14), Color("#140e09"))
	ci.draw_colored_polygon(mk_diamond.call(center, r * 0.84, r * 0.98), GOLD)
	ci.draw_colored_polygon(mk_diamond.call(center, r * 0.66, r * 0.78), Color("#2a1c10"))
	var bar_top := center.y - r * 0.48
	var bar_bot := center.y + r * 0.10
	var bar := PackedVector2Array([
		Vector2(center.x - r * 0.15, bar_top),
		Vector2(center.x + r * 0.15, bar_top),
		Vector2(center.x + r * 0.09, bar_bot),
		Vector2(center.x - r * 0.09, bar_bot),
	])
	ci.draw_colored_polygon(bar, Color("#ffe074"))
	ci.draw_circle(Vector2(center.x, center.y + r * 0.36), maxf(1.3, r * 0.13), Color("#ffe074"))


## Darkens a bright colour (e.g. a class colour) enough to read as ink on parchment.
static func ink_tone(c: Color) -> Color:
	var l := c.get_luminance()
	return c.darkened(clampf((l - 0.25) * 1.4, 0.0, 0.6)) if l > 0.3 else c


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	if size >= 22:
		l.add_theme_font_override("font", font("title"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap_label(text: String, size: int = 14, color: Color = MUTED) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 120
	return l


## Small wrapped text with its lines close together, for the pages that must fit one screen.
static func tight_label(text: String, size: int = 12, color: Color = MUTED) -> Label:
	var l := wrap_label(text, size, color)
	l.add_theme_constant_override("line_spacing", -3)
	return l


static func button(text: String, on_press: Callable, min_width: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = min_width
	b.pressed.connect(func(): Sfx.play("click", -4.0))
	b.pressed.connect(on_press)
	return b


static func panel(bg: Color = PANEL, pad: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _parchment(pad, bg) if bg == PANEL else _box(bg, Color(BORDER, 0.8), 3, pad, 1))
	return p


## A parchment panel with an inner ruled frame and corner diamonds.
static func framed_panel(pad: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _parchment(pad + 6))
	var c := Corners.new()
	p.add_child(c)
	return p


class WoodBackground:
	extends Control
	## Dark wooden planks (a desk under the journal). Full-rect, ignores the mouse.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		var y := 0.0
		while y < size.y:
			var hgt := rng.randf_range(70, 110)
			var col := Color("#4a3320").lerp(Color("#5c4029"), rng.randf())
			draw_rect(Rect2(0, y, size.x, hgt), col)
			for k in 7:
				var gy := y + rng.randf_range(6, hgt - 6)
				var x := rng.randf_range(-100, size.x * 0.5)
				draw_line(Vector2(x, gy), Vector2(x + rng.randf_range(200, 700), gy + rng.randf_range(-3, 3)), Color(0.12, 0.07, 0.03, 0.35), 1.0, true)
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.08, 0.05, 0.02, 0.9), 2.0)
			y += hgt


class Corners:
	extends Control
	## Decorative inner frame for framed_panel(); sits behind the panel's real content.
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = false
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(-10, -8), size + Vector2(20, 16))
		draw_rect(r, Color(0.35, 0.27, 0.19, 0.55), false, 1.0)
		for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var d := 6.0
			draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -d), corner + Vector2(d, 0), corner + Vector2(0, d),
				corner + Vector2(-d, 0)]), Color("#9c3f1c"))


static func vbox(sep: int = 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func hbox(sep: int = 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A progress bar with a centred text label (access the label with bar.get_child(0)).
static func bar(fill: Color, height: int = 18) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size.y = height
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#3a2e24")
	bg.border_color = TEXT
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.border_color = TEXT
	fg.set_border_width_all(2)
	fg.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	var l := label("", 13, Color("#fbf3df"))
	l.add_theme_font_override("font", font("bold"))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color("#1c140d"))
	l.add_theme_constant_override("outline_size", 4)
	pb.add_child(l)
	return pb


static func set_bar(pb: ProgressBar, value: float, max_value: float, text: String) -> void:
	pb.max_value = maxf(max_value, 1.0)
	pb.value = value
	(pb.get_child(0) as Label).text = text


static func rarity_color(item: Dictionary) -> Color:
	return RARITY_COLORS.get(item.get("rarity", "common"), TEXT)


static func item_summary(item: Dictionary) -> String:
	var parts: Array = []
	if item.has("damage"):
		parts.append("Damage %d (%s)" % [int(item["damage"]), CharacterData.stat_name(String(item.get("scaling", "iron")))])
	if int(item.get("armor", 0)) > 0:
		parts.append("Armor %d" % int(item["armor"]))
	if int(item.get("ward", 0)) > 0:
		parts.append("Ward %d" % int(item["ward"]))
	var stats: Dictionary = item.get("stats", {})
	var bonus: Dictionary = item.get("bonus", {})
	for k in stats.keys():
		var base := float(stats[k]) - float(bonus.get(k, 0))
		if absf(base) > 0.001:   # hall pieces trade: their minuses show too
			parts.append("%s%s %s" % ["+" if base > 0.0 else "−", num(absf(base)), stat_nice(k)])
	if int(item.get("pockets", 0)) > 0:
		parts.append("+%d potion per fight" % int(item["pockets"]))
	var out := " · ".join(parts)
	if not bonus.is_empty():
		out += "\nBonus: " + ", ".join(bonus.keys().map(func(k): return "+%s %s" % [num(float(bonus[k])), stat_nice(k)]))
	if item.has("effect"):
		out += "\n" + String(item["effect"])
	var grant := item_skill_text(item)
	if grant != "":
		out += ("\n" if out != "" else "") + grant
	if item.has("set"):   # 0.50 boss sets
		var tree := Engine.get_main_loop() as SceneTree
		var game: Node = tree.root.get_node_or_null("Game") if tree != null else null
		var who: CharacterData = game.get("character") if game != null else null
		out += ("\n" if out != "" else "") + GearSets.summary(item, who)
	if String(item.get("rarity", "")) == "legendary" and item.has("lore"):   # heirlooms carry a line of their own
		out += "\n“%s”" % String(item["lore"])
	return out


static func item_skill_text(item: Dictionary) -> String:
	var sid := String(item.get("skill", ""))
	if sid == "":
		return ""
	var sk := GameDB.get_db().get_skill(sid)
	if sk.is_empty():
		return ""
	var cd := int(sk.get("cooldown", 0))
	var cd_txt := " (CD %d)" % cd if cd > 0 else ""
	return "Grants: %s%s — %s" % [sk.get("name", sid), cd_txt, sk.get("desc", "")]


static func stat_nice(k: String) -> String:
	return {"max_hp": "Max HP", "crit": "% Crit", "block": "% Block", "deflect": "% Deflect",
		"resource_max": "Max Mana", "resource_regen": "Mana/turn"}.get(k, CharacterData.stat_name(k))


static func num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func item_requirements(item: Dictionary) -> String:
	if String(item.get("slot", "")) == "junk":
		return "Junk · sells for %d credits" % Loot.sell_value(item)
	if String(item.get("slot", "")) == "bag":
		return "Bag · %d slots" % int(item.get("bag_slots", 0))
	var classes: Array = item.get("classes", [])
	var who := "All classes" if classes.is_empty() else ", ".join(classes.map(func(c): return String(c).capitalize()))
	var il := Loot.item_level(item)
	return "%sLv %d · %s · %s %s" % ["iLvl %d · " % il if il > 0 else "", int(item.get("level", 1)), who, String(item.get("rarity", "common")).capitalize(),
		String(item.get("type", "")).capitalize()]


## A coloured comparison box (Loot.compare_bbcode) that wraps to its width; null when there is nothing to compare.
static func compare_label(c: CharacterData, item: Dictionary, size: int = 13) -> RichTextLabel:
	var code := Loot.compare_bbcode(c, item)
	if code == "":
		return null
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size.x = 200
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", TEXT)
	r.text = code
	return r


## ▲ / ▼ beside an item's name (Loot.upgrade_sign); null for neither.
static func upgrade_mark(c: CharacterData, item: Dictionary) -> Label:
	var sgn := Loot.upgrade_sign(c, item)
	if sgn == 0:
		return null
	var l := label("▲" if sgn > 0 else "▼", 20, GOOD if sgn > 0 else BAD)
	l.tooltip_text = "Higher item level than what you wear" if sgn > 0 else "Lower item level than what you wear"
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


static func skill_cost_text(skill: Dictionary, resource_name: String, charges_name: String) -> String:
	var parts: Array = []
	var cost: Dictionary = skill.get("cost", {})
	if cost.has("resource"):
		parts.append("%d %s" % [int(cost["resource"]), resource_name])
	if cost.has("charges"):
		parts.append("all %s" % charges_name if cost["charges"] is String else "%d %s" % [int(cost["charges"]), charges_name])
	if cost.has("shots"):
		var n_shots := int(cost["shots"])
		parts.append("%d Shot%s" % [n_shots, "" if n_shots == 1 else "s"])
	if skill.has("momentum_cost"):
		parts.append("%d Momentum" % int(skill["momentum_cost"]))
	if skill.has("consumable"):
		parts.append("1 potion")
	if parts.is_empty():
		parts.append("Free")
	if int(skill.get("cooldown", 0)) > 0:
		parts.append("CD %d" % int(skill["cooldown"]))
	if skill.get("wind_up", false):
		parts.append("wind-up")
	return " · ".join(parts)
