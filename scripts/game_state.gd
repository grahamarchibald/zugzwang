extends Node
## Autoload "Game": holds the current character and moves between scenes.

const MENU_SCENE := "res://scenes/main_menu.tscn"
const HUB_SCENE := "res://scenes/hub.tscn"
const BATTLE_SCENE := "res://scenes/battle.tscn"

var character: CharacterData = null
var current_enemy_id: String = ""
var rng := RandomNumberGenerator.new()
## Tests set this to false so they never touch the real save file.
var persist := true


func _ready() -> void:
	rng.randomize()


func new_game(p_name: String, class_id: String) -> void:
	character = CharacterData.create(p_name, class_id)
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


func start_battle(enemy_id: String) -> void:
	current_enemy_id = enemy_id
	get_tree().change_scene_to_file(BATTLE_SCENE)


## Called by the battle scene when the fight ends. Returns the result summary.
func finish_battle(won: bool, player_fighter: Fighter) -> Dictionary:
	var result := character.apply_battle_result(current_enemy_id, won, player_fighter, rng)
	save()
	return result


func goto_hub() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)


func goto_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
