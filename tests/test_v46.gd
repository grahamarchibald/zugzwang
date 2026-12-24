extends TestCase
## 0.46: limbs and grips seated into their parent's paint (the stopgap before the new rig), and the rig templates.


## One look per armour, with each weapon kind (moved here from the retired tests/render_closeup.gd in 0.53).
const LIBRARY_LOOKS := [
	{"armor": "homespun", "body": "#cdbf9e", "trim": "#8a5a3a", "helm": "none", "main": "club", "off": "none",
		"hair_style": "curly", "hair": "#6a4020", "beard": "short", "skin": "#e8c39e"},
	{"armor": "cloak", "body": "#cdbf9e", "trim": "#2a4a3a", "helm": "none", "main": "sword", "off": "none",
		"build": "f", "hair_style": "ponytail", "hair": "#d8b468", "skin": "#f1d2b6"},
	{"armor": "cloth", "tier": 1, "body": "#2e3f8a", "trim": "#d0a040", "helm": "hat", "main": "staff", "main_color": "#5aa0ff",
		"off": "none", "beard": "full", "hair": "#d8d0c0", "hair_style": "long", "skin": "#d9b08c"},
	{"armor": "leather", "tier": 1, "body": "#5a4a2a", "trim": "#4a6a3a", "helm": "hood", "main": "bow", "off": "none",
		"skin": "#9a6a46", "hair": "#2a1d14"},
	{"armor": "plate", "tier": 1, "body": "#9aa3ad", "trim": "#c05030", "helm": "helm", "main": "sword", "off": "shield",
		"off_color": "#2a4a8a", "off_tier": 1, "skin": "#c99872", "hair": "#2a1d14"},
	{"armor": "plate", "tier": 1, "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace",
		"main_color": "#c8ccd4", "off": "shield", "off_color": "#8a2020", "off_tier": 1, "build": "f", "hair_style": "braid",
		"hair": "#8a2a1e", "skin": "#e8c39e"},
]


func _looks() -> Array:
	return LIBRARY_LOOKS


func _check_seats(f: ArtFigure, label: String) -> void:
	var by_joint: Dictionary = {}
	for it: Dictionary in f._items:
		by_joint[String(it.get("name", ""))] = it
	for jn: String in ArtFigure.SEAT_LIMBS:
		if not by_joint.has(jn):
			continue
		var joint: Node2D = f._joints[jn]
		var parent := joint.get_parent() as Node2D
		if not by_joint.has(String(parent.name)):
			continue
		var depth := ArtFigure.solid_inset(String(by_joint[String(parent.name)]["part"]), joint.position)
		check(depth >= 3.0, "%s: %s sits %.1f inside %s (need 3)" % [label, jn, depth, parent.name])


func test_limbs_are_seated_in_painted_figures() -> void:
	for look: Dictionary in _looks():
		var f := ArtFigure.humanoid(look)
		f._build()
		_check_seats(f, "%s %s/%s" % ["painted", look.get("armor"), look.get("main")])
		f.free()


func test_grips_sit_on_the_hand() -> void:
	for look: Dictionary in _looks():
		var f := ArtFigure.humanoid(look)
		f._build()
		for it: Dictionary in f._items:
			if String(it.get("name", "")) != "weapon":
				continue
			var hand := (it["joint"] as Node2D).get_parent() as Node2D
			for h: Dictionary in f._items:
				if h["joint"] == hand:
					var d := ArtFigure.solid_distance(String(h["part"]), (it["joint"] as Node2D).position)
					check(d <= 1.0, "%s: the %s grip is on the hand (%.1f away)" % [look.get("armor"), look.get("main"), d])
		f.free()


func test_rig_templates() -> void:
	for build in ["m", "f"]:
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/rig/templates/base_%s.json" % build))
		check(meta is Dictionary, "base_%s.json reads" % build)
		var layers: Dictionary = meta.get("layers", {})
		for layer in ["back_arm", "back_leg", "body", "front_leg", "front_arm"]:
			check(layers.has(layer) and not (layers[layer]["bones"] as Array).is_empty(), "base_%s has %s bones" % [build, layer])
		check(int(meta.get("px_per_head", 0)) == 150, "150 px per head")
	var w: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/rig/templates/weapons.json"))
	check(w is Dictionary and (w["weapons"] as Dictionary).size() >= 8, "weapon sheet")
	check(FileAccess.file_exists("res://docs/art/CHARACTER_RIG.md"), "rig spec")
