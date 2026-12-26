extends Node
## Autoload "Game": holds the current character and moves between scenes.

const MENU_SCENE := "res://scenes/main_menu.tscn"
const WORLD_SCENE := "res://scenes/world.tscn"
const BATTLE_SCENE := "res://scenes/battle.tscn"

var character: CharacterData = null
var current_enemy_id: String = ""
var current_enemy_level: int = 0
## Quest of the current battle, or "" for a roaming foe.
var current_quest_id: String = ""
## Roaming foe being fought ("screen#index"), or "".
var current_roamer: String = ""
## Roaming foes beaten: "screen#index" -> the time (seconds since start) they were beaten. Each comes back after
## its "respawn" seconds (data/maps.json).
var defeated_roamers: Dictionary = {}
## Health and mana when the current battle started, so Retry can start it again from the same state.
var _battle_start: Vector2 = Vector2.ONE
## Set when the player enters a screen (new game, continue, travel): the world shows the screen's name.
var arrived := false
## Backdrop for the next battle (a Scenery scene name); "" picks one from the quest or zone.
var current_scene: String = ""
var rng := RandomNumberGenerator.new()
## Tests set this to false so they never touch the real save file.
var persist := true
## Which save slot (1..SaveSystem.SLOTS) the current character lives in.
var slot := 1
## Playtest mode (F9 on the title screen): the hero is a test build saved in Playtest.SAVE_PATH, never in a slot.
var playtest := false
## The current battle was started from the playtest arena: afterwards go back to the playtest screen with a report.
var arena := false
var arena_report: Dictionary = {}
## Set when returning from the arena so the title screen opens the playtest screen again.
var open_playtest := false
## The Duel Hall bout being fought ({kind, id}, see DuelHall), or empty.
var duel: Dictionary = {}
## Set when coming back from a bout: the world opens the hall panel on this tab ("" = none).
var open_hall := ""
## Set by the title screen's Weltkarte ("map") and Rüstkammer ("bag"): the world opens it on arrival.
var open_first := ""
## More foes in the current battle besides current_enemy_id: [[enemy id, level], ...] (dungeon rooms).
var current_adds: Array = []
## The dungeon run in progress ({id, room}), or empty. Rooms are fought back to back; leaving ends the run.
var dungeon: Dictionary = {}


func _ready() -> void:
	SaveSystem.migrate_old_folder()   # saves from when the game was called "Duel RPG"
	rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS


## The play clock (0.48.1): counts real seconds in the world or a battle while the window has focus and the player
## has touched the mouse or keyboard in the last IDLE_AFTER seconds.
const IDLE_AFTER := 120.0
var _last_input_ms := 0
var _focused := true
var _tick_ms := 0


func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	var step := clampf(float(now_ms - _tick_ms) / 1000.0, 0.0, 1.0)
	_tick_ms = now_ms
	if character == null or playtest or not _focused:
		return
	if float(now_ms - _last_input_ms) / 1000.0 > IDLE_AFTER:
		return
	var scene := get_tree().current_scene
	if scene == null or not (scene.scene_file_path.ends_with("world.tscn") or scene.scene_file_path.ends_with("battle.tscn")):
		return
	character.add_play_time(step)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_last_input_ms = Time.get_ticks_msec()


## F11 (or Cmd+Ctrl+F on a Mac) toggles fullscreen anywhere in the game.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventMouseMotion:
		_last_input_ms = Time.get_ticks_msec()
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_F11 or (ke.keycode == KEY_F and ke.ctrl_pressed and ke.meta_pressed):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func new_game(p_name: String, class_id: String = CharacterData.WANDERER, look: Dictionary = {}, german: Dictionary = {}, p_slot: int = 0, p_difficulty: String = Difficulty.DEFAULT) -> void:
	if p_slot > 0:
		slot = p_slot
	playtest = false
	arena = false
	duel = {}
	defeated_roamers.clear()
	character = CharacterData.create(p_name, class_id)
	for k in look.keys():
		character.appearance[k] = look[k]
	for k in german.keys():
		character.german[k] = int(german[k])
	character.difficulty = p_difficulty
	save()
	arrived = true
	goto_world()


func continue_game(p_slot: int = 0) -> bool:
	if p_slot > 0:
		slot = p_slot
	playtest = false
	arena = false
	duel = {}
	character = SaveSystem.load_character(SaveSystem.slot_path(slot))
	if character == null or character.is_fallen():
		return false
	defeated_roamers.clear()
	arrived = true
	goto_world()
	return true


func save() -> void:
	if character != null and persist:
		SaveSystem.save(character, Playtest.SAVE_PATH if playtest else SaveSystem.slot_path(slot))
		saved.emit()


func start_battle(enemy_id: String, level: int = 0, quest_id: String = "", scene: String = "", roamer: String = "") -> void:
	duel = {}
	quick_win = false
	if dungeon.is_empty():
		current_adds = []
		if quest_id != "" and character != null:   # 0.70: a quest fight can bring more foes
			current_adds = character.quest_adds(quest_id, enemy_id)
	current_enemy_id = enemy_id
	current_enemy_level = level
	current_quest_id = quest_id
	current_scene = scene
	current_roamer = roamer
	_battle_start = Vector2(character.hp_frac, character.mana_frac)
	get_tree().change_scene_to_file(BATTLE_SCENE)


## A Duel Hall bout ({kind, id}): fought in the hall's ring; health and mana outside the ring are not touched.
func start_duel(bout: Dictionary) -> void:
	duel = bout.duplicate()
	current_enemy_id = ""
	current_enemy_level = 0
	current_quest_id = ""
	current_roamer = ""
	current_scene = "ef_hall"
	_battle_start = Vector2(character.hp_frac, character.mana_frac)
	get_tree().change_scene_to_file(BATTLE_SCENE)


## Enters a dungeon at its first room.
func start_dungeon(dungeon_id: String, tier: int = 0) -> void:
	dungeon = {"id": dungeon_id, "room": 0, "tier": clampi(tier, 0, Delve.unlocked(character, dungeon_id)) if character != null else 0}
	start_room()


## Between dungeon rooms you catch your breath: this share of health and mana comes back.
const BREATHER := 0.3


## Starts the battle of the dungeon's current room (after the first, with a breather).
func start_room() -> void:
	var tier := int(dungeon.get("tier", 0))
	if int(dungeon.get("room", 0)) > 0 and character != null:
		var b := Delve.breather(character, tier) if tier > 0 else Renown.breather(character)
		character.hp_frac = minf(1.0, character.hp_frac + b)
		character.mana_frac = minf(1.0, character.mana_frac + b)
	var foes := Delve.room_foes(String(dungeon["id"]), int(dungeon["room"]), tier, Delve.lift(character, tier))
	if foes.is_empty():
		dungeon = {}
		goto_world()
		return
	current_adds = foes.slice(1)
	var d := GameDB.get_db().get_dungeon(String(dungeon["id"]))
	start_battle(String(foes[0][0]), int(foes[0][1]), "", String(d.get("scene", "cave")))


## After a bout: back to the hall, with the ladder open.
func back_to_hall() -> void:
	duel = {}
	open_hall = "ladder"
	goto_world()


func retry_battle() -> void:
	var in_duel := not duel.is_empty()
	if not character.prepare_retry(_battle_start, in_duel, not dungeon.is_empty()):
		return
	if in_duel:
		start_duel(duel)
		return
	start_battle(current_enemy_id, current_enemy_level, current_quest_id, current_scene, current_roamer)


## Called by the battle scene when the fight ends. Returns the result summary.
## Winning a story battle advances that quest; result["story"] is then true. Health and mana carry over.
## Set by the battle when the hero made short work of it: no gear or junk is rolled (see apply_battle_result).
var quick_win := false
## Set by the battle just before finish_battle (0.49, for bounty rules): {foe_level, potions, hp_lost, rounds, roamer, quick}.
var last_fight: Dictionary = {}
## Emitted after every real save (the HUD shows "Saved" now and then).
signal saved


func finish_battle(won: bool, player_fighter: Fighter, fled: bool = false) -> Dictionary:
	if not duel.is_empty():
		var r := DuelHall.finish(character, duel, won)   # no XP, loot, wounds or death: it's a duel
		r["duel"] = true
		save()
		return r
	var quick := quick_win
	quick_win = false
	var result := character.apply_battle_result(current_enemy_id, won, player_fighter, rng, current_enemy_level, quick)
	result["quick"] = quick
	if won:
		# Every other foe in the fight pays out too; their loot lies with the first one's.
		for add: Array in current_adds:
			var pile := character.unclaimed.duplicate(true)
			character.unclaimed = {}
			var r2 := character.apply_battle_result(String(add[0]), true, player_fighter, rng, int(add[1]), quick)
			for k in ["xp", "credits", "levels_gained"]:
				result[k] = int(result[k]) + int(r2[k])
			result["new_level"] = r2["new_level"]
			(result["loot"] as Array).append_array(r2["loot"])
			(result["quest_notes"] as Array).append_array(r2.get("quest_notes", []))
			if r2.has("habits") and not result.has("habits"):
				result["habits"] = r2["habits"]
			character.unclaimed = {"coins": int(pile.get("coins", 0)) + int(character.unclaimed.get("coins", 0)),
				"items": (pile.get("items", []) as Array) + (character.unclaimed.get("items", []) as Array)}
	if won:
		var fight := last_fight.duplicate()
		fight["roamer"] = current_roamer
		fight["quick"] = quick
		(result["quest_notes"] as Array).append_array(Bounties.credit_fight(character, fight))
	result["renown_ranks"] = character.renown_gained
	last_fight = {}
	if not dungeon.is_empty() and won:
		result["dungeon"] = _dungeon_progress()
	if not won and not fled and Difficulty.permadeath(character.difficulty):
		var def := GameDB.get_db().get_enemy(current_enemy_id)
		character.fall(String(def.get("name", current_enemy_id)), current_enemy_level if current_enemy_level > 0 else int(def.get("level", 1)))
		result["fallen"] = true
	character.keep_after_battle(player_fighter, won)
	if won and current_quest_id != "":
		var step := character.current_step(current_quest_id)
		if step.get("type", "") == "battle" and step.get("enemy", "") == current_enemy_id:
			character.advance_quest(current_quest_id)
			result["story"] = true
	if won and current_roamer != "":
		defeated_roamers[current_roamer] = now()
	save()
	return result


## A room won: move the run on. On the last room, the first clear pays its reward. Returns what the results show.
func _dungeon_progress() -> Dictionary:
	var id := String(dungeon["id"])
	var d := GameDB.get_db().get_dungeon(id)
	var rooms: Array = d.get("rooms", [])
	var done := int(dungeon["room"]) + 1
	dungeon["room"] = done
	var out := {"name": d.get("name", id), "done": done, "rooms": rooms.size(), "cleared": done >= rooms.size()}
	if done < rooms.size():
		out["next"] = String(rooms[done].get("name", ""))
		out["next_text"] = String(rooms[done].get("text", ""))
		return out
	var tier := int(dungeon.get("tier", 0))
	out["tier"] = tier
	if tier > 0:
		out["tier_pay"] = Delve.reward_clear(character, id, tier, rng)
	var flag := "dungeon_%s_cleared" % id
	if not character.has_flag(flag):
		character.flags[flag] = true
		var fc: Dictionary = d.get("first_clear", {})
		character.credits += int(fc.get("credits", 0))
		for item_id in fc.get("items", []):
			character.add_item(String(item_id))
		out["first_clear"] = fc
	dungeon = {}
	return out


## Back to the overworld, where the character was standing. Leaving ends a dungeon run.
func goto_world() -> void:
	current_quest_id = ""
	current_roamer = ""
	dungeon = {}
	current_adds = []
	get_tree().change_scene_to_file(WORLD_SCENE)


## Seconds since the game started (for respawn timers).
func now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Moves the character to another screen, arriving at `arrive` (canvas pixels; the screen's middle if empty).
func travel(map_id: String, arrive: Array = []) -> void:
	var m := GameDB.get_db().get_map(map_id)
	if m.is_empty():
		return
	var fl: Array = m.get("floor", [40, 640, 1240, 790])
	var at: Array = arrive if arrive.size() == 2 else [(fl[0] + fl[2]) / 2, (fl[1] + fl[3]) / 2]
	character.map_id = map_id
	character.map_pos = Vector2(float(at[0]), float(at[1]))
	arrived = true
	save()
	goto_world()


## Playtest: explore the world with a test hero (saved apart from the three slots).
func start_playtest(c: CharacterData) -> void:
	character = c
	playtest = true
	arena = false
	defeated_roamers.clear()
	save()
	arrived = true
	goto_world()


## Playtest arena: one real fight against any enemy, then back to the playtest screen with a report.
func start_arena(c: CharacterData, enemy_id: String, level: int) -> void:
	character = c
	playtest = true
	arena = true
	arena_report = {}
	c.hp_frac = 1.0
	c.mana_frac = 1.0
	start_battle(enemy_id, level, "", "mb_road")


## Back from the arena (or the playtest world) to the playtest screen. A playtest hero never stays fallen.
func back_to_playtest() -> void:
	if character != null:
		character.fallen = {}
		character.restore()
		save()
	arena = false
	open_playtest = true
	goto_menu()


func goto_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
