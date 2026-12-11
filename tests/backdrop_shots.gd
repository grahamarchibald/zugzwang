extends SceneTree
## One battle screenshot per backdrop scene, each with a fitting enemy (needs a display; e.g. xvfb-run).
## Output dir: SHOT_DIR env or user://shots. SCENES env limits the scenes (comma-separated).

const BATTLE := "res://scenes/battle.tscn"
const SCENE_FOES := {
	"meadow": ["paladin", "bandit_thug"],
	"town": ["warrior", "bandit_captain"],
	"forest": ["mage", "grey_wolf"],
	"cave": ["warrior", "burrowkin_digger"],
	"fields": ["paladin", "dust_jackal"],
	"ruins": ["mage", "stone_golem"],
	"crypt": ["paladin", "grave_warden"],
}

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.persist = false
	var only := OS.get_environment("SCENES")
	for scene: String in SCENE_FOES:
		if only != "" and not only.split(",").has(scene):
			continue
		var c := CharacterData.create("Aldric", SCENE_FOES[scene][0])
		c.level = 8
		c.auto_allocate()
		game.character = c
		game.current_enemy_id = SCENE_FOES[scene][1]
		game.current_enemy_level = 8
		game.current_quest_id = ""
		game.current_scene = scene
		change_scene_to_file(BATTLE)
		await _frames(12)
		root.get_texture().get_image().save_png(out_dir.path_join("bd_%s.png" % scene))
		print("saved ", scene)
	quit(0)
