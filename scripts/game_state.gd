extends Node
## Autoload "Game": holds the current character and moves between scenes.

const MENU_SCENE := "res://scenes/main_menu.tscn"
const HUB_SCENE := "res://scenes/hub.tscn"
const BATTLE_SCENE := "res://scenes/battle.tscn"
const STORY_SCENE := "res://scenes/story.tscn"

var character: CharacterData = null
var current_enemy_id: String = ""
var current_enemy_level: int = 0
## Quest being played, or "" for patrols.
var current_quest_id: String = ""
## Backdrop for the next battle (a Scenery scene name); "" picks one from the quest or zone.
var current_scene: String = ""
var rng := RandomNumberGenerator.new()
## Tests set this to false so they never touch the real save file.
var persist := true


func _ready() -> void:
	rng.randomize()


func new_game(p_name: String, class_id: String, look: Dictionary = {}) -> void:
	character = CharacterData.create(p_name, class_id)
	for k in look.keys():
		character.appearance[k] = look[k]
	save()
	goto_hub()


func continue_game() -> bool:
	character = SaveSystem.load_character()
	if character == null:
		return false
	goto_hub()
	return true


func save() -> void:
	if character != null and persist:
		SaveSystem.save(character)


func start_quest(quest_id: String) -> void:
	current_quest_id = quest_id
	get_tree().change_scene_to_file(STORY_SCENE)


func resume_story() -> void:
	if current_quest_id == "" or character.quest_status(current_quest_id) == "done":
		goto_hub()
	else:
		get_tree().change_scene_to_file(STORY_SCENE)


func start_battle(enemy_id: String, level: int = 0, quest_id: String = "", scene: String = "") -> void:
	current_enemy_id = enemy_id
	current_enemy_level = level
	current_quest_id = quest_id
	current_scene = scene
	get_tree().change_scene_to_file(BATTLE_SCENE)


func retry_battle() -> void:
	start_battle(current_enemy_id, current_enemy_level, current_quest_id, current_scene)


## Called by the battle scene when the fight ends. Returns the result summary.
## Winning a story battle advances that quest; result["story"] is then true.
func finish_battle(won: bool, player_fighter: Fighter) -> Dictionary:
	var result := character.apply_battle_result(current_enemy_id, won, player_fighter, rng, current_enemy_level)
	if won and current_quest_id != "":
		var step := character.current_step(current_quest_id)
		if step.get("type", "") == "battle" and step.get("enemy", "") == current_enemy_id:
			character.advance_quest(current_quest_id)
			result["story"] = true
	save()
	return result


func goto_hub() -> void:
	current_quest_id = ""
	get_tree().change_scene_to_file(HUB_SCENE)


func goto_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
