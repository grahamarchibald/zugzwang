extends TestCase
## 0.72: the brand kit, the compass rose, item icons and their Gemini sheets, the title screen's Chronik, app icons.

const BRAND := "res://assets/art/ui/brand/"
var db := GameDB.get_db()


func _version() -> String:
	return String(ProjectSettings.get_setting("application/config/version"))


func test_the_brand_kit_is_complete() -> void:
	for n: String in Brand.SLICES:
		var sb := Brand.box(n)
		check(sb.texture != null, "%s has its picture" % n)
		var px := sb.texture.get_size()
		check(sb.texture_margin_left + sb.texture_margin_right <= px.x and sb.texture_margin_top + sb.texture_margin_bottom <= px.y,
			"%s: the margins fit the picture" % n)
	for st: String in ["iron", "salt", "flame", "tide"]:
		check(ResourceLoader.exists(BRAND + "seal_%s.png" % st) and ResourceLoader.exists(BRAND + "emblem_%s.png" % st), "%s has a seal" % st)
	var t := Brand.make_theme()
	for ty: String in ["Button", "RedButton", "PineButton"]:
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			check(t.get_stylebox(s, ty) is StyleBoxTexture, "%s %s is a woodcut plaque" % [ty, s])
	check_eq(t.get_type_variation_base("RedButton"), &"Button", "the red button is a button")


func test_the_rose_puts_milestones_on_its_rings() -> void:
	var rose: GDScript = load("res://scripts/ui/stat_rose.gd")
	var last := -1.0
	for v in range(0, 121):
		var r: float = rose.radius_of(float(v))
		check(r >= last, "more points never shorten the arm (%d)" % v)
		check(r <= 1.0, "it stays on the dial (%d)" % v)
		last = r
	for pair: Array in [[15, 0.30], [30, 0.55], [45, 0.80]]:
		check(absf(float(rose.radius_of(float(pair[0]))) - float(pair[1])) < 0.001, "%d points reach the ring at %s" % pair)


func test_the_page_seals_a_plan() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/journal.gd")
	check(src.contains("Besiegeln"), "the seal button")
	for f: String in ["_on_allocate", "_on_unallocate", "_on_undo_stats", "_on_confirm_stats", "_on_reset_stats"]:
		check(src.contains("func %s(" % f), f)
	var c := CharacterData.create("Rose", "warrior")
	c.level = 10
	var n := c.stat_points_unspent()
	check(n > 0, "points to place")
	c.allocate_stat("iron")
	check_eq(c.stat_points_unspent(), n - 1, "a sealed point is spent")


func test_every_item_has_a_line_on_a_gemini_sheet() -> void:
	var md := FileAccess.get_file_as_string("res://docs/art/GEMINI_ICONS.md")
	if md == "":
		return   # docs are not in an exported build
	var seen := {}
	var re := RegEx.create_from_string("(?m)^- `([a-z_]+)`: .{12,}$")
	for m in re.search_all(md):
		check(not seen.has(m.get_string(1)), "%s is asked for once" % m.get_string(1))
		seen[m.get_string(1)] = true
	for id: String in db.items:
		if Loot.base_of(id) == id:   # not the rolled copies other suites made
			check(seen.has(id), "%s is on a sheet of docs/art/GEMINI_ICONS.md" % id)


func test_item_icons_fall_back_in_order() -> void:
	check(ItemIcon.source_of("ironbark_blade") != "", "a sword has a picture")
	check_eq(ItemIcon.source_of("no_such_thing"), "", "unknown things have none")
	var pictures := 0
	for id: String in db.items:
		var src := ItemIcon.source_of(id)
		if src == "":
			continue
		pictures += 1
		var tex := ItemIcon.texture_for(id)
		check(tex != null and tex.get_width() == tex.get_height(), "%s: a square picture" % id)
	# 0.72.2: the woodcuts are painted. A new item may wait with a draft (tools/bake_item_icons.gd) or an inked shape.
	check(pictures >= 151, "the items have pictures (%d)" % pictures)
	for id: String in ["ironbark_blade", "health_potion", "torn_pelt", "coins", "keyring"]:
		check_eq(ItemIcon.source_of(id), "painted", "%s is painted" % id)
	var worn := ItemIcon.new("ironbark_blade")
	check_eq(worn.slot, "main_hand", "it knows its slot")
	worn.free()
	var empty := ItemIcon.new("", true, false, "head")
	check(empty.ghost and empty.slot == "head", "an empty slot shows its ghost")
	empty.free()


func test_rolled_items_find_their_picture() -> void:
	# A shop special or a drop "of the Knight" has its own id; it is still the same blade.
	var inst := Loot.roll("ironbark_blade", RandomNumberGenerator.new())
	var id := String(inst.get("id", Loot.new_id("ironbark_blade", RandomNumberGenerator.new())))
	check(id != "ironbark_blade", "a roll has its own id")
	check_eq(ItemIcon.source_of(id), ItemIcon.source_of("ironbark_blade"), "%s shows the blade" % id)


func test_the_chronik_is_this_version() -> void:
	var menu: GDScript = load("res://scripts/ui/main_menu.gd")
	var d: Dictionary = menu.chronik()
	check_eq(String(d.get("version", "")), _version(), "run tools/make_chronik.py after writing DEVNOTES")
	check(String(d.get("title", "")) != "", "a headline")
	var items: Array = d.get("items", [])
	check(items.size() >= 1 and items.size() <= 4, "one to four things")
	for it: Array in items:
		check(String(it[1]).length() <= 130, "%s is short enough for the card" % it[0])
	var card: Control = menu.chronik_card(d)
	check(card != null, "the card builds")
	card.free()


func test_the_app_has_its_icons() -> void:
	for f: String in ["icon.png", "icon.ico", "icon.icns"]:
		check(FileAccess.file_exists("res://assets/icon/" + f), f)
	check_eq(String(ProjectSettings.get_setting("application/config/icon")), "res://assets/icon/icon.png", "the project's icon")
	var ex := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(ex.contains('application/icon="res://assets/icon/icon.icns"'), "Mac")
	check(ex.contains('application/icon="res://assets/icon/icon.ico"'), "Windows")


func test_the_title_screen_is_bare() -> void:
	# 0.72.1: map, crest, seal and the other heroes. The Chronik waits behind its button.
	var menu := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	for gone: String in ["Weltkarte", "Rüstkammer"]:
		check(not menu.contains(gone), "no %s" % gone)
	check(menu.contains("_chronik_panel.visible = false"), "the Chronik starts closed")
	check(menu.contains('UiKit.button("Die Chronik", func(): _show_chronik(true)'), "and has a button")
	check(menu.contains("KEY_ESCAPE and _chronik_panel.visible"), "Esc closes it")


func test_a_hit_after_leaving_the_battle_keeps_the_games_speed() -> void:
	# 0.72.2: fleeing as a heavy blow landed left the whole game in slow motion.
	var b: Node = (load("res://scripts/ui/battle.gd") as GDScript).new()   # not in the tree, as after leaving
	b.call("_hit_stop", 0.05)
	check_eq(Engine.time_scale, 1.0, "no slow motion without a battle on screen")
	Engine.time_scale = 1.0
	b.free()
