extends SceneTree
## Bakes the stand-in item icons (0.72): each piece of gear as the painted figures wear it, on its own, into
## assets/art/items/draft/<id>.png. A Gemini icon (assets/art/items/<id>.png) always wins over its draft. Items with
## no painted twin (crossbows, slings, trinkets, junk) get no draft and keep the inked shape. Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/bake_item_icons.gd

const OUT := "res://assets/art/items/draft/"
const BIG := 640
const SIDE := 192
## slot or type -> [figure joints to keep, turn in degrees after cutting]
const KEEP := {"main_hand": [["weapon"], 45.0], "off_hand": [["offhand"], 0.0], "head": [["headgear"], 0.0],
	"shoulder": [["pauldron"], 0.0], "back": [["cape"], 0.0], "chest": [["skin_torso", "skin_pelvis", "skin_tabard", "torso", "tabard"], 0.0]}
## Ranged weapons and others whose painted twin has another name.
const STAND_IN := {"bow": "bow", "wand": "wand", "thrown": "axe", "club": "club"}
const TURN := {"bow": 20.0, "javelin": 45.0}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var db := GameDB.get_db()
	var vp := SubViewport.new()
	vp.size = Vector2i(BIG, BIG)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var made := 0
	for id: String in db.items:
		var item: Dictionary = db.items[id]
		var slot := String(item.get("slot", ""))
		var type := String(item.get("type", ""))
		var keep_slot := "main_hand" if slot == "ranged" else slot
		if not KEEP.has(keep_slot) or id in ["ash_javelins", "bog_orb", "nixes_mirror"] or (slot == "ranged" and not STAND_IN.has(type)):
			continue
		var c := CharacterData.create("Bake", "mage" if type in ["cloth", "tome", "staff", "wand"] else "warrior")
		c.level = 15
		c.equipped = {}
		var look := c.doll_appearance()
		if slot == "ranged":
			look["main"] = STAND_IN[type]
			look["main_color"] = item.get("color", "#8a6a44")
			look["main_tier"] = ArtFigure.gear_tier(item)
		else:
			c.equipped[slot] = id
			look = c.doll_appearance()
		look["main_rarity"] = "common"   # no glow
		if int(item.get("level", 1)) >= 11 or type in ["brazier", "censer", "root", "snowglass"]:
			look["kit"] = "ch2"
		var fig := ArtFigure.humanoid(look)
		fig.show_shadow = false
		fig.position = Vector2(BIG * 0.5, BIG * 0.8)
		fig.scale = Vector2(3.4, 3.4)
		if type in ["cloak", "hat"] or slot == "shoulder":   # one painting serves many: tell them apart by colour
			fig.modulate = Color.WHITE.lerp(Color(String(item.get("color", "#ffffff"))).lightened(0.25), 0.6)
		vp.add_child(fig)
		fig.set_process(false)
		var want: Array = KEEP[keep_slot][0]
		var kept: Array = fig._items.filter(func(it: Dictionary) -> bool:
			return String(it["name"]) in want or (slot == "chest" and String(it.get("mesh", "")) == "body"))
		if kept.is_empty():
			print("no twin  ", id)
			fig.free()
			continue
		fig._items = kept
		if kept.size() == 1 and not kept[0].has("mesh"):   # upright and centred, whatever the pose
			var j: Node2D = kept[0]["joint"]
			var turn := float(TURN.get(type, KEEP[keep_slot][1]))
			fig.scale = Vector2(2.6, 2.6)
			j.global_rotation = deg_to_rad(turn)
			var r := ArtFigure.part_box(String(kept[0]["part"]))
			fig.position += Vector2(BIG, BIG) * 0.5 - j.global_transform * r.get_center()
		fig._ensure_textures()
		fig.queue_redraw()
		await process_frame
		await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var used := img.get_used_rect()
		if used.size.x < 6:
			print("empty    ", id)
			fig.free()
			continue
		var cut := img.get_region(used)
		var k := float(SIDE - 10) / float(maxi(used.size.x, used.size.y))
		cut.resize(maxi(1, roundi(used.size.x * k)), maxi(1, roundi(used.size.y * k)), Image.INTERPOLATE_LANCZOS)
		var out := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		out.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), (Vector2i(SIDE, SIDE) - cut.get_size()) / 2)
		out.save_png(ProjectSettings.globalize_path(OUT + id + ".png"))
		made += 1
		fig.free()
	print("baked %d of %d" % [made, db.items.size()])
	quit()
