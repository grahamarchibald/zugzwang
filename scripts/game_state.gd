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
## Roaming foe being fought ("map#index"), or "".
var current_roamer: String = ""
## Roamers beaten since the player last changed map; they come back when the map is re-entered.
var defeated_roamers: Dictionary = {}
## Set after a lost or fled battle: roamers leave the player alone for a few seconds.
var grace := false
## Set when the player enters a map (new game, continue, travel): the world shows the map's name.
var arrived := false
## Backdrop for the next battle (a Scenery scene name); "" picks one from the quest or zone.
var current_scene: String = ""
var rng := RandomNumberGenerator.new()
## Tests set this to false so they never touch the real save file.
var persist := true
## Overworld camera zoom (below 1 shows more of the map); the mouse wheel changes it.
var map_zoom := 0.8


func _ready() -> void:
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


func new_game(p_name: String, class_id: String, look: Dictionary = {}) -> void:
	character = CharacterData.create(p_name, class_id)
	for k in look.keys():
		character.appearance[k] = look[k]
	save()
	arrived = true
	goto_world()


func continue_game() -> bool:
	character = SaveSystem.load_character()
	if character == null:
		return false
	defeated_roamers.clear()
	arrived = true
	goto_world()
	return true


func save() -> void:
	if character != null and persist:
		SaveSystem.save(character)


func start_battle(enemy_id: String, level: int = 0, quest_id: String = "", scene: String = "", roamer: String = "") -> void:
	current_enemy_id = enemy_id
	current_enemy_level = level
	current_quest_id = quest_id
	current_scene = scene
	current_roamer = roamer
	get_tree().change_scene_to_file(BATTLE_SCENE)


func retry_battle() -> void:
	start_battle(current_enemy_id, current_enemy_level, current_quest_id, current_scene, current_roamer)


## Called by the battle scene when the fight ends. Returns the result summary.
## Winning a story battle advances that quest; result["story"] is then true.
func finish_battle(won: bool, player_fighter: Fighter) -> Dictionary:
	var result := character.apply_battle_result(current_enemy_id, won, player_fighter, rng, current_enemy_level)
	if won and current_quest_id != "":
		var step := character.current_step(current_quest_id)
		if step.get("type", "") == "battle" and step.get("enemy", "") == current_enemy_id:
			character.advance_quest(current_quest_id)
			result["story"] = true
	if won and current_roamer != "":
		defeated_roamers[current_roamer] = true
	grace = not won
	save()
	return result


## Back to the overworld, where the character was standing.
func goto_world() -> void:
	current_quest_id = ""
	current_roamer = ""
	get_tree().change_scene_to_file(WORLD_SCENE)


## Moves the character to another map, arriving on tile `arrive` (the map's spawn if empty).
func travel(map_id: String, arrive: Array = []) -> void:
	var m := GameDB.get_db().get_map(map_id)
	if m.is_empty():
		return
	var at: Array = arrive if arrive.size() == 2 else m.get("spawn", [1, 1])
	character.map_id = map_id
	character.map_pos = WorldActor.feet(Vector2i(int(at[0]), int(at[1])), GameDB.get_db().tile_size) / float(GameDB.get_db().tile_size)
	defeated_roamers.clear()
	grace = false
	arrived = true
	save()
	goto_world()


func goto_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
