class_name AnimLib
extends RefCounted
## Battle animation data (data/anims.json): keyframed clips, weapon families, and which clip and effect each skill
## uses. ArtFigure plays the clips; the battle screen sequences them with BattleFx effects.

const DATA_PATH := "res://data/anims.json"
const QUAD_RIGS := ["wolf", "jackal", "bear"]
## Clip names that are reactions rather than skills (see react()).
const REACTIONS := ["hit", "hit_heavy", "block", "evade", "charge", "victory"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("AnimLib: cannot read " + DATA_PATH)
			_data = {"clips": {}, "families": {}, "weapons": {}, "rigs": {}, "skills": {}, "fx": {}, "dots": {}}
	return _data


## The weapon family ("blade", "bow", "quad", ...) for a weapon kind and a rig.
static func family(weapon: String, rig: String = "humanoid") -> String:
	var rigs: Dictionary = data()["rigs"]
	if rigs.has(rig):
		return rigs[rig]
	return String(data()["weapons"].get(weapon, "fist"))


## A clip's name for this family: "@role" goes through the family table; four-legged rigs use name@quad when there is
## one, and their attack for clips made for two legs.
static func clip_name(role: String, fam: String) -> String:
	var fams: Dictionary = data()["families"]
	var name := role
	if role.begins_with("@"):
		name = String(fams.get(fam, fams["fist"]).get(role, fams["fist"].get(role, "slash")))
	var clips: Dictionary = data()["clips"]
	if fam == "quad":
		if clips.has(name + "@quad"):
			return name + "@quad"
		if name.ends_with("@quad"):
			return name
		return String(fams["quad"]["@attack"]) + "@quad"
	return name if clips.has(name) else "slash"


static func clip(name: String) -> Dictionary:
	return data()["clips"].get(name, {})


## The clip for a reaction (hit, hit_heavy, block, evade, charge, victory) on this family.
static func react(kind: String, fam: String) -> String:
	if fam == "quad" and data()["clips"].has(kind + "@quad"):
		return kind + "@quad"
	return kind


static func fx(name: String) -> Dictionary:
	var out: Dictionary = data()["fx"].get(name, {}).duplicate()
	out["name"] = name
	return out


## How a skill looks: {clip, fx (preset with its name), family, count (projectiles/hits), impact (a plain hit's mark),
## ranged}. A skill's own "anim" / "fx" fields (data/skills.json, data/specs.json) win over data/anims.json "skills".
static func for_skill(skill_id: String, skill: Dictionary, weapon: String, rig: String) -> Dictionary:
	var fam := family(weapon, rig)
	var fams: Dictionary = data()["families"]
	var fam_def: Dictionary = fams.get(fam, fams["fist"])
	var entry: Dictionary = data()["skills"].get(skill_id, {})
	var tags: Array = skill.get("tags", [])
	var self_target := String(skill.get("target", "enemy")) == "self"
	var count := 1
	var kind := ""
	for e: Dictionary in skill.get("effects", []):
		if e.get("type", "") == "damage":
			count = maxi(count, int(e.get("hits", 1)))
			kind = String(e.get("kind", "physical"))
	var anim := String(skill.get("anim", entry.get("anim", "")))
	var fx_name := String(skill.get("fx", entry.get("fx", "")))
	if anim == "":
		if "item" in tags:
			anim = "drink"
		elif self_target:
			anim = "heal" if "heal" in tags else ("guard" if "defensive" in tags else "buff")
		elif "attack" in tags:
			anim = "@multi" if count > 1 else "@attack"
		else:
			anim = "@cast"
	if fx_name == "":
		if "item" in tags:
			fx_name = "potion"
		elif self_target:
			fx_name = "heal" if "heal" in tags else ("guard" if "defensive" in tags else "buff")
		elif "attack" in tags and kind == "physical":
			fx_name = "arrow" if fam == "bow" else "melee"
		else:
			fx_name = "holy_bolt" if kind == "holy" else "arcane_bolt"
	var name := clip_name(anim, fam)
	# A bow's plain shots fly; so does a wand's poke.
	if bool(fam_def.get("ranged", false)) and fx_name in ["melee", "steel", "heavy"]:
		fx_name = "arrow" if fam == "bow" else "arcane_bolt"
	return {"clip": name, "fx": fx(fx_name), "family": fam, "count": count,
		"impact": String(fam_def.get("impact", "burst")), "ranged": bool(fam_def.get("ranged", false))}


## The ranged slot's Shot: a bow draws (or a crossbow aims), a sling or thrown axe is cast, a wand points; each with
## its own missile.
const SHOT_LOOKS := {
	"bow": ["shoot", "arrow"], "crossbow": ["shoot_aimed", "bolt"], "sling": ["cast_push", "sling_stone"],
	"thrown": ["cast_push", "thrown_axe"], "wand": ["point", "wand_bolt"],
}


static func shot_look(ranged_type: String, look: Dictionary) -> Dictionary:
	var pair: Array = SHOT_LOOKS.get(ranged_type, SHOT_LOOKS["sling"])
	var out := look.duplicate()
	out["clip"] = clip_name(String(pair[0]), String(look.get("family", "fist")))
	out["fx"] = fx(String(pair[1]))
	out["count"] = 1
	out["ranged"] = true
	return out


## The effect a damage-over-time tick shows, by status id ({} = none).
static func dot_fx(status: String) -> Dictionary:
	return data()["dots"].get(status, {})
