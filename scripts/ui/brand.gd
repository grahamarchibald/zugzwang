class_name Brand
extends RefCounted
## The brand kit (0.72, "Broadsheet & Atlas"): one place for the woodcut look, so screens can move over to it one at a
## time. A screen joins by using Brand.make_theme() instead of UiKit.make_theme(): its panels, buttons, tabs and
## tooltips change, its layout and code do not. The pictures are drawn by tools/make_brand.py into
## assets/art/ui/brand/; the colours below are the same as the script's.
##
## Buttons: plain ones are dark plaques; set `theme_type_variation` to "RedButton" (the one main action on a screen)
## or "PineButton" for the others. Blackletter (UiKit.font("black")) is for screen titles only.

const RAG := Color("#efe3c8")          # rag paper: panels
const VELLUM := Color("#e5d7b8")       # map vellum: backgrounds, cards
const SOOT := Color("#1b1815")         # ink: outlines, text
const VERMILION := Color("#c83e2b")    # the one main action, rubrics
const COBALT := Color("#2c4b7e")
const PINE := Color("#2e4a36")
const BRASS := Color("#b88e44")
const SLATE := Color("#59616b")
const STAT_COLORS := {"iron": SLATE, "salt": BRASS, "flame": VERMILION, "tide": COBALT}
## Stat colours dark enough for text on paper.
const STAT_INK := {"iron": Color("#3f464e"), "salt": Color("#7a5a1c"), "flame": Color("#a82f1e"), "tide": Color("#2c4b7e")}
const DIR := "res://assets/art/ui/brand/"
## name -> [texture margins l, t, r, b, content margins l, t, r, b, tiled], in screen units (half the picture's pixels).
const SLICES := {
	"panel": [40, 40, 40, 40, 34, 20, 34, 24, false],
	"sheet": [40, 40, 40, 40, 22, 18, 22, 32, false],
	"page": [16, 16, 16, 16, 14, 12, 12, 12, false],
	"frame": [48, 48, 48, 48, 46, 44, 46, 44, true],
	"card": [16, 16, 16, 16, 12, 9, 12, 9, false],
	"ribbon": [72, 12, 72, 24, 84, 4, 84, 20, false],
	"tab_on": [16, 16, 16, 4, 18, 8, 18, 5, false],
	"tab_off": [16, 16, 16, 4, 18, 8, 18, 5, false],
}

static var _tex: Dictionary = {}


## A brand picture at half its pixel size (they are drawn at 2x, so they stay sharp on dense screens).
static func texture(name: String, density: float = 2.0) -> Texture2D:
	var key := "%s@%s" % [name, density]
	if not _tex.has(key):
		var src: Texture2D = load(DIR + name + ".png") as Texture2D
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		var t := ImageTexture.create_from_image(img)
		t.set_size_override(Vector2i(Vector2(img.get_size()) / density))
		_tex[key] = t
	return _tex[key]


static func box(name: String) -> StyleBoxTexture:
	var s: Array = SLICES.get(name, [16, 16, 16, 16, 14, 7, 14, 8, false])
	var sb := StyleBoxTexture.new()
	sb.texture = texture("panel" if name == "sheet" else name)   # a sheet is a panel for narrow columns
	sb.texture_margin_left = s[0]
	sb.texture_margin_top = s[1]
	sb.texture_margin_right = s[2]
	sb.texture_margin_bottom = s[3]
	sb.content_margin_left = s[4]
	sb.content_margin_top = s[5]
	sb.content_margin_right = s[6]
	sb.content_margin_bottom = s[7]
	if s[8]:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb


## UiKit's theme with the woodcut kit laid over it.
static func make_theme() -> Theme:
	var t := UiKit.make_theme()
	for kind: Array in [["Button", "ink"], ["RedButton", "red"], ["PineButton", "pine"]]:
		var ty: String = kind[0]
		if ty != "Button":
			t.set_type_variation(ty, "Button")
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			t.set_stylebox(st, ty, box("btn_%s_%s" % [kind[1], st]))
		t.set_stylebox("hover_pressed", ty, box("btn_%s_pressed" % kind[1]))
		t.set_color("font_color", ty, RAG)
		t.set_color("font_hover_color", ty, Color.WHITE)
		t.set_color("font_focus_color", ty, RAG)
		t.set_color("font_pressed_color", ty, UiKit.GOLD)
		t.set_color("font_hover_pressed_color", ty, UiKit.GOLD)
		t.set_color("font_disabled_color", ty, Color("#f3ead2", 0.85))
		var focus := UiKit._box(Color(0, 0, 0, 0), Color(UiKit.GOLD, 0.9), 4, 0, 1)
		t.set_stylebox("focus", ty, focus)
	t.set_stylebox("panel", "PanelContainer", box("panel"))
	t.set_stylebox("panel", "TabContainer", box("page"))
	t.set_stylebox("tab_selected", "TabContainer", box("tab_on"))
	t.set_stylebox("tab_unselected", "TabContainer", box("tab_off"))
	t.set_stylebox("tab_hovered", "TabContainer", box("tab_on"))
	t.set_color("font_selected_color", "TabContainer", VERMILION.darkened(0.12))
	t.set_stylebox("panel", "TooltipPanel", box("card"))
	# Scrollbars: a brass runner in a vellum groove. The clear border keeps what scrolls off the bar.
	for bar: Array in [["scroll", Color(BRASS, 0.28)], ["scroll_focus", Color(BRASS, 0.28)], ["grabber", BRASS],
			["grabber_highlight", BRASS.lightened(0.2)], ["grabber_pressed", BRASS.darkened(0.2)]]:
		var sb := UiKit._box(bar[1], Color(0, 0, 0, 0), 4, 0, 0)
		sb.border_width_left = 8
		sb.content_margin_left = 17
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		t.set_stylebox(bar[0], "VScrollBar", sb)
	return t


static func panel(kind: String = "panel") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(kind))
	return p


## A blackletter title (the logo, screen titles, stat names; never body text or numbers).
static func title(text: String, size: int = 34, color: Color = SOOT) -> Label:
	var l := UiKit.label(text, size, color)
	l.add_theme_font_override("font", UiKit.font("black"))
	return l


## Marks a button as the screen's main action (red) or a quieter one (pine).
static func dress(b: Button, kind: String = "RedButton") -> Button:
	b.theme_type_variation = kind
	return b


## A stat's chessman (0.73.1: rook, king, bishop, knight), inked in its colour, to stand beside its name.
static func stat_mark(stat: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture("emblem_" + stat)
	t.modulate = STAT_INK[stat]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A wax seal in a stat's colour with its emblem pressed in; not yet earned: an inked ring with the emblem in outline.
static func draw_seal(ci: CanvasItem, at: Vector2, radius: float, stat: String, earned: bool, fade: float = 1.0) -> void:
	var r := Vector2(radius, radius)
	if earned:
		ci.draw_texture_rect(texture("seal_" + stat), Rect2(at - r * 1.18, r * 2.36), false, Color(1, 1, 1, fade))
		var dark := (STAT_COLORS[stat] as Color).darkened(0.62)
		var lite := (STAT_COLORS[stat] as Color).lightened(0.62)
		ci.draw_texture_rect(texture("emblem_" + stat), Rect2(at - r * 0.64 + Vector2(1, 1) * radius * 0.05, r * 1.28), false, Color(lite, 0.75 * fade))
		ci.draw_texture_rect(texture("emblem_" + stat), Rect2(at - r * 0.64, r * 1.28), false, Color(dark, fade))
		return
	ci.draw_circle(at, radius, Color(RAG, fade), true, -1.0, true)
	ci.draw_arc(at, radius, 0, TAU, 40, Color(SOOT, 0.75 * fade), 1.5, true)
	ci.draw_arc(at, radius * 0.8, 0, TAU, 40, Color(SOOT, 0.35 * fade), 1.0, true)
	ci.draw_texture_rect(texture("emblem_" + stat), Rect2(at - r * 0.62, r * 1.24), false, Color(SOOT, 0.34 * fade))


## The printer's rule: a line that swells to a diamond in the middle. Give it a width; it draws itself centred.
class Rule:
	extends Control
	var ink := SOOT

	func _init(min_width: float = 80.0, color: Color = SOOT) -> void:
		ink = color
		custom_minimum_size = Vector2(min_width, 12)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var y := size.y * 0.5
		var m := size.x * 0.5
		for s: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(m + s * m, y), Vector2(m + s * 12.0, y - 1.7), Vector2(m + s * 12.0, y + 1.7)]), ink)
			draw_circle(Vector2(m + s * 11.0, y), 2.2, ink, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(m, y - 5), Vector2(m + 6, y), Vector2(m, y + 5), Vector2(m - 6, y)]), VERMILION)
		draw_polyline(PackedVector2Array([Vector2(m, y - 5), Vector2(m + 6, y), Vector2(m, y + 5), Vector2(m - 6, y), Vector2(m, y - 5)]), ink, 1.2, true)
