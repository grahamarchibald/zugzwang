class_name UiKit
extends RefCounted
## Shared colours, theme and small widget builders. All UI is built in code so scenes stay tiny.

const BG := Color("#12121a")
const PANEL := Color("#1d1e2a")
const PANEL_LIGHT := Color("#282a3a")
const BORDER := Color("#3a3d55")
const ACCENT := Color("#e0b85a")
const TEXT := Color("#e6e6ee")
const MUTED := Color("#8e90a6")
const GOOD := Color("#5fbf6a")
const BAD := Color("#e05a4f")
const WARN := Color("#f0a030")
const HP_COLOR := Color("#c63c3c")
const MOMENTUM_COLOR := Color("#e0b85a")
const RESOURCE_COLORS := {"rage": Color("#d4541c"), "mana": Color("#3b82d6"), "energy": Color("#d9c23a")}
const RARITY_COLORS := {"common": Color("#d0d0d6"), "rare": Color("#4a9df0"), "epic": Color("#b56cf0")}
const STAT_INFO := {
	"might": "Melee and weapon damage. +2 max HP per point. Pierces enemy block.",
	"finesse": "Turn order and block chance.",
	"arcana": "Spell damage. +0.5 Ward per point. Deflects enemy spells.",
	"focus": "Critical strike chance and healing. Resists enemy crits.",
}


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.7))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_stylebox("normal", "Button", _box(PANEL_LIGHT, BORDER, 6, 10))
	t.set_stylebox("hover", "Button", _box(PANEL_LIGHT.lightened(0.12), ACCENT, 6, 10))
	t.set_stylebox("pressed", "Button", _box(PANEL_LIGHT.darkened(0.2), ACCENT, 6, 10))
	t.set_stylebox("disabled", "Button", _box(Color(PANEL_LIGHT, 0.5), Color(BORDER, 0.5), 6, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, BORDER, 8, 12))
	t.set_stylebox("panel", "TabContainer", _box(PANEL, BORDER, 8, 12))
	t.set_stylebox("normal", "LineEdit", _box(PANEL_LIGHT, BORDER, 6, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_stylebox("panel", "TooltipPanel", _box(Color("#0e0e14"), ACCENT, 4, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


static func _box(bg: Color, border: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap_label(text: String, size: int = 14, color: Color = MUTED) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 120
	return l


static func button(text: String, on_press: Callable, min_width: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = min_width
	b.pressed.connect(on_press)
	return b


static func panel(bg: Color = PANEL, pad: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(bg, BORDER, 8, pad))
	return p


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
	bg.bg_color = Color("#0c0c12")
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	var l := label("", 13)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color.BLACK)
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
		parts.append("Damage %d (%s)" % [int(item["damage"]), String(item.get("scaling", "might")).capitalize()])
	if int(item.get("armor", 0)) > 0:
		parts.append("Armor %d" % int(item["armor"]))
	if int(item.get("ward", 0)) > 0:
		parts.append("Ward %d" % int(item["ward"]))
	var stats: Dictionary = item.get("stats", {})
	for k in stats.keys():
		var nice: String = {"max_hp": "Max HP", "crit": "% Crit", "block": "% Block", "deflect": "% Deflect",
			"resource_max": "Max Mana", "resource_regen": "Mana/turn"}.get(k, String(k).capitalize())
		parts.append("+%s %s" % [num(float(stats[k])), nice])
	return " · ".join(parts)


static func num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func item_requirements(item: Dictionary) -> String:
	var classes: Array = item.get("classes", [])
	var who := "All classes" if classes.is_empty() else ", ".join(classes.map(func(c): return String(c).capitalize()))
	return "Lv %d · %s · %s %s" % [int(item.get("level", 1)), who, String(item.get("rarity", "common")).capitalize(),
		String(item.get("type", "")).capitalize()]


static func skill_cost_text(skill: Dictionary, resource_name: String, charges_name: String) -> String:
	var parts: Array = []
	var cost: Dictionary = skill.get("cost", {})
	if cost.has("resource"):
		parts.append("%d %s" % [int(cost["resource"]), resource_name])
	if cost.has("charges"):
		parts.append("all %s" % charges_name if cost["charges"] is String else "%d %s" % [int(cost["charges"]), charges_name])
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
