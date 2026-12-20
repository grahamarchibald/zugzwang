class_name Difficulty
extends RefCounted
## Story / Normal / Hardcore. Chosen when a hero is made (saved on the character).
## - Story: gentler enemies (less health, softer hits) that also play a little carelessly. For reading the story and
##   practising German.
## - Normal: the intended challenge (most fights won, bosses a real test) with enemies that play well (EnemyAI
##   `smart`: they take a kill when they see one, wind up big moves when your interrupt is spent, and wait out your
##   defensive walls instead of hitting into them).
## - Hardcore: Normal's numbers, but death is permanent: losing a fight ends the hero (CharacterData.fallen), who stays
##   on the title screen as a memorial until deleted. No Retry. Fleeing still works. (Later chapters may add a way
##   back: a revival ability, or a story NPC who can bring you back once before a brutal boss. Not built yet.)
## Tuned with tests/sim_balance.gd (SIM_DIFFICULTY=story|normal|hardcore).

const IDS := ["story", "normal", "hardcore"]
const DEFAULT := "normal"
const DEFS := {
	"story": {"name": "Story", "hp": 0.8, "damage": 0.75, "smart": false, "careless": 0.3, "permadeath": false,
		"blurb": "Gentler fights for enjoying the story and the German. Enemies have less health and hit softer."},
	"normal": {"name": "Normal", "hp": 1.1, "damage": 1.5, "smart": true, "careless": 0.0, "permadeath": false,
		"blurb": "The intended challenge. Enemies play smart; most fights are won, bosses are a real test. Lose and you can try again."},
	"hardcore": {"name": "Hardcore", "hp": 1.1, "damage": 1.5, "smart": true, "careless": 0.0, "permadeath": true,
		"blurb": "Normal's fights, but death is permanent. Lose once and the hero's story ends. Fleeing still saves you."},
}
## Early-game ramp for Normal and Hardcore non-boss foes (and early mini-bosses) at levels 1-4, easing smoothly to
## full Normal numbers at level 5+. Story stays at least as gentle; real bosses, dungeons and the Duel Hall do not ramp.
const EARLY_RAMP := {
	1: {"hp": 0.84, "damage": 0.82},
	2: {"hp": 0.88, "damage": 0.88},
	3: {"hp": 0.92, "damage": 0.94},
	4: {"hp": 1.01, "damage": 1.22},
}


static func def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS[DEFAULT])


static func display_name(id: String) -> String:
	return String(def(id)["name"])


static func permadeath(id: String) -> bool:
	return bool(def(id)["permadeath"])


## Effective {hp, damage} multipliers for a foe of `level` on difficulty `id`.
static func multipliers(id: String, level: int, early_ramp: bool = true, in_dungeon: bool = false) -> Dictionary:
	var d := def(id)
	var hp_mult := float(d["hp"])
	var dmg_mult := float(d["damage"])
	if id != "story" and early_ramp and not in_dungeon:
		var clamped := clampi(level, 1, 5)
		if EARLY_RAMP.has(clamped):
			var r: Dictionary = EARLY_RAMP[clamped]
			hp_mult = float(r["hp"])
			dmg_mult = float(r["damage"])
	return {"hp": hp_mult, "damage": dmg_mult}


## Makes an enemy fit the difficulty: health, damage and how well it plays.
static func apply(f: Fighter, id: String, in_dungeon: bool = false) -> void:
	var d := def(id)
	var m := multipliers(id, f.level, f.early_ramp, in_dungeon)
	f.max_hp = maxi(1, roundi(f.max_hp * float(m["hp"])))
	f.hp = f.max_hp
	f.mods["difficulty_damage_pct"] = float(m["damage"]) - 1.0
	f.ai_smart = bool(d["smart"])
	f.ai_careless = float(d["careless"])
