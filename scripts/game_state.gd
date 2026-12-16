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


func _ready() -> void:
	SaveSystem.migrate_old_folder()   # saves from when the game was called "Duel RPG"
	rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS


## F11 (or Cmd+Ctrl+F on a Mac) toggles fullscreen anywhere in the game.
func _input(event: InputEvent) -> void:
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


func start_battle(enemy_id: String, level: int = 0, quest_id: String = "", scene: String = "", roamer: String = "") -> void:
	duel = {}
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


## After a bout: back to the hall, with the ladder open.
func back_to_hall() -> void:
	duel = {}
	open_hall = "ladder"
	goto_world()


func retry_battle() -> void:
	character.hp_frac = _battle_start.x
	character.mana_frac = _battle_start.y
	if not duel.is_empty():
		start_duel(duel)
		return
	start_battle(current_enemy_id, current_enemy_level, current_quest_id, current_scene, current_roamer)


## Called by the battle scene when the fight ends. Returns the result summary.
## Winning a story battle advances that quest; result["story"] is then true. Health and mana carry over.
func finish_battle(won: bool, player_fighter: Fighter, fled: bool = false) -> Dictionary:
	if not duel.is_empty():
		var r := DuelHall.finish(character, duel, won)   # no XP, loot, wounds or death: it's a duel
		r["duel"] = true
		save()
		return r
	var result := character.apply_battle_result(current_enemy_id, won, player_fighter, rng, current_enemy_level)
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


## Back to the overworld, where the character was standing.
func goto_world() -> void:
	current_quest_id = ""
	current_roamer = ""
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
