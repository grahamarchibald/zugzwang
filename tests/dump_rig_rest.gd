extends SceneTree
## Writes art/rig/src/library_rest.json for tools/cut_rig.py --library: for every armour and build, where each painted
## part of the drawn figure sits at rest (part, joint transform, rect, scale, warp), and every joint's transform, all in
## rig units. Run headless: godot --headless --path . -s res://tests/dump_rig_rest.gd

const ARMORS := ["homespun", "cloak", "cloth", "leather", "plate"]


func _xf(t: Transform2D) -> Array:
	return [t.x.x, t.x.y, t.y.x, t.y.y, t.origin.x, t.origin.y]


func _init() -> void:
	ArtFigure.skins_setting = false
	var out := {}
	for armor: String in ARMORS:
		for build: String in ["m", "f"]:
			var look := {"armor": armor, "build": build, "helm": "none", "main": "none", "off": "none", "cape": "none",
				"pauldron": "none", "beard": "none", "tier": 1}
			var f := ArtFigure.humanoid(look)
			f._build()
			var rig: Node2D = f._rig
			var items: Array = []
			for it: Dictionary in f._items:
				var j: Node2D = it["joint"]
				var part := String(it["part"])
				var e := ArtFigure._painted_entry(part) if ArtFigure._is_painted(part) else {}
				items.append({"name": it["name"], "part": part, "joint": String(j.name), "back": it["back"],
					"xf": _xf(j.get_relative_transform_to_parent(rig)), "rect": e.get("rect", []), "png": e.get("png", ""),
					"layers": e.get("layers", {}), "scale": [(it["scale"] as Vector2).x, (it["scale"] as Vector2).y],
					"warp": it.get("warp", {})})
			var joints := {}
			for jn: String in f._joints:
				var j: Node2D = f._joints[jn]
				joints[jn] = {"xf": _xf(j.get_relative_transform_to_parent(rig)), "rest": f._rest[jn], "at": [j.position.x, j.position.y]}
			out["%s_%s" % [armor, build]] = {"armor": armor, "build": build, "items": items, "joints": joints}
			f.free()
	var fa := FileAccess.open("res://art/rig/src/library_rest.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, " ", false))
	fa.close()
	print("wrote art/rig/src/library_rest.json: %d sets" % out.size())
	quit()
