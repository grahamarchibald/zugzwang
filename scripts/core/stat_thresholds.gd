class_name StatThresholds
extends RefCounted
## Stat thresholds (0.34): at 15, 30 and 45 points each core stat unlocks an effect on top of its usual per-point
## gains. They are what makes a hybrid build real (a Warrior who puts points into Tide for a bow) and they show on
## the character sheet. Computed from the final stats (gear and talents included); heroes only, not monsters.

const STEPS := [15, 30, 45]
const TABLE := {
	"iron": [
		{"at": 15, "name": "Heavy Hand", "desc": "Strike and Shot deal +12% damage.",
			"mods": [{"type": "skill_damage_pct", "skill": "strike", "value": 0.12}, {"type": "skill_damage_pct", "skill": "shot", "value": 0.12}]},
		{"at": 30, "name": "Sunder", "desc": "Physical critical hits crack the target's armour: -25% Armor for 2 turns.",
			"mods": [{"type": "sunder_on_crit", "value": 1}]},
		{"at": 45, "name": "Unstoppable", "desc": "Your physical hits ignore 20% of the target's Armor.",
			"mods": [{"type": "armor_pierce", "value": 0.2}]},
	],
	"salt": [
		{"at": 15, "name": "Brine-cured", "desc": "Defend also heals 5% of your max HP.",
			"mods": [{"type": "defend_heal", "value": 0.05}]},
		{"at": 30, "name": "Salt-crust", "desc": "Once a fight, dropping below 35% HP raises a shield of 15% of your max HP.",
			"mods": [{"type": "low_hp_shield", "value": 0.15}]},
		{"at": 45, "name": "Pillar of Salt", "desc": "Healing on you is 15% stronger; poison, bleeding and burns 15% weaker.",
			"mods": [{"type": "heal_taken_pct", "value": 0.15}, {"type": "dot_resist", "value": 0.15}]},
	],
	"flame": [
		{"at": 15, "name": "Kindled", "desc": "+3% critical hit chance.",
			"mods": [{"type": "crit", "value": 3}]},
		{"at": 30, "name": "Searing", "desc": "Your critical hits set the target burning for 3 turns (15% of the hit each turn).",
			"mods": [{"type": "burn_on_crit", "value": 0.15}]},
		{"at": 45, "name": "Wildfire", "desc": "Critical hits deal +25% damage.",
			"mods": [{"type": "crit_damage", "value": 0.25}]},
	],
	"tide": [
		{"at": 15, "name": "Quick Draw", "desc": "One more Shot per fight.",
			"mods": [{"type": "shots", "value": 1}]},
		{"at": 30, "name": "First Wave", "desc": "You always act first in the first round.",
			"mods": [{"type": "first_wave", "value": 1}]},
		{"at": 45, "name": "Riptide", "desc": "8% chance to dodge a direct hit outright.",
			"mods": [{"type": "evade", "value": 8}]},
	],
}


## The thresholds reached with these stats: [{stat, at, name, desc, mods}], in stat order.
static func reached(stats: Dictionary) -> Array:
	var out: Array = []
	for st: String in CharacterData.CORE_STATS:
		for t: Dictionary in TABLE[st]:
			if float(stats.get(st, 0.0)) >= float(t["at"]):
				var e := t.duplicate()
				e["stat"] = st
				out.append(e)
	return out


## The next threshold for one stat ({} when all three are reached).
static func next_for(stat: String, value: float) -> Dictionary:
	for t: Dictionary in TABLE[stat]:
		if value < float(t["at"]):
			return t
	return {}


## Adds the reached thresholds' modifiers to a fighter's modifier table.
static func apply(mods: Dictionary, stats: Dictionary) -> void:
	for t: Dictionary in reached(stats):
		for m: Dictionary in t["mods"]:
			CharacterData._add_mod(mods, m, float(m.get("value", 0)))


## "◆◆◇": thresholds reached for one stat, out of three.
static func pips(stat: String, value: float) -> String:
	var n := 0
	for t: Dictionary in TABLE[stat]:
		if value >= float(t["at"]):
			n += 1
	return "◆".repeat(n) + "◇".repeat(3 - n)


## Hover text: the three thresholds for one stat, reached ones marked ◆.
static func tip(stat: String, value: float) -> String:
	var out := "Thresholds (15 / 30 / 45):"
	for t: Dictionary in TABLE[stat]:
		out += "\n%s %d %s: %s" % ["◆" if value >= float(t["at"]) else "◇", int(t["at"]), t["name"], t["desc"]]
	return out
