class_name SaveSystem
extends RefCounted
## Single-slot JSON save in user:// (macOS: ~/Library/Application Support/Godot/app_userdata/Duel RPG/).

const SAVE_PATH := "user://save_slot_1.json"


static func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


static func save(character: CharacterData, path: String = SAVE_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(character.to_dict(), "  "))
	return true


static func load_character(path: String = SAVE_PATH) -> CharacterData:
	if not has_save(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not (data is Dictionary):
		push_error("Save file is corrupted.")
		return null
	return CharacterData.from_dict(data)


static func delete_save(path: String = SAVE_PATH) -> void:
	if has_save(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
