class_name SaveSystem
extends RefCounted
## Up to SLOTS characters, one JSON file each in user:// (macOS: ~/Library/Application Support/Godot/app_userdata/
## Zugzwang/). Slot 1 is the file the single-slot game used, so an old save shows up as the first character.

const SLOTS := 3
const SAVE_PATH := "user://save_slot_1.json"
## Where the slot files live (tests point this elsewhere so they never touch real saves).
static var slot_dir := "user://"


static func slot_path(slot: int) -> String:
	return slot_dir.path_join("save_slot_%d.json" % clampi(slot, 1, SLOTS))


static func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


## True when the last load_character had to fall back on the backup (the main file was missing its end or broken).
static var restored_from_backup := false


## 0.48 safe saves: the new save is written to "<path>.tmp" and only then put in place; the save it replaces is kept
## as "<path>.bak". A crash mid-write leaves the old save whole, and a broken save falls back on the backup.
static func save(character: CharacterData, path: String = SAVE_PATH) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(character.to_dict(), "  "))
	file.close()
	var g_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) and _read(path) is Dictionary:
		DirAccess.copy_absolute(g_path, g_path + ".bak")   # keep the last good save
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g_path) != OK:
		push_error("Could not put the save in place: %s" % path)
		return false
	return true


static func _read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	return JSON.parse_string(file.get_as_text())


static func load_character(path: String = SAVE_PATH) -> CharacterData:
	restored_from_backup = false
	var data: Variant = _read(path) if has_save(path) else null
	if not (data is Dictionary) and FileAccess.file_exists(path + ".bak"):
		data = _read(path + ".bak")
		if data is Dictionary:
			restored_from_backup = true
			push_warning("Save %s could not be read; loaded its backup." % path)
	if not (data is Dictionary):
		if has_save(path):
			push_error("Save file is corrupted.")
		return null
	return CharacterData.from_dict(data)


static func delete_save(path: String = SAVE_PATH) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The game was called "Duel RPG" until 0.27, and Godot keeps user:// in a folder named after the game. The first time
## Zugzwang starts with no saves of its own, it copies the saves and settings from the old folder (the old files stay
## where they were). Returns how many files were copied.
static func migrate_old_folder(old_name: String = "Duel RPG", here: String = "") -> int:
	if here == "":
		here = OS.get_user_data_dir()
	var old := here.get_base_dir().path_join(old_name)
	if here.get_file() == old_name or not DirAccess.dir_exists_absolute(old):
		return 0
	for s in range(1, SLOTS + 1):
		if FileAccess.file_exists(here.path_join("save_slot_%d.json" % s)):
			return 0   # already has its own characters
	DirAccess.make_dir_recursive_absolute(here)
	var copied := 0
	for f in DirAccess.get_files_at(old):
		if (f.begins_with("save_slot_") and f.ends_with(".json")) or f == "settings.cfg":
			if not FileAccess.file_exists(here.path_join(f)) and DirAccess.copy_absolute(old.path_join(f), here.path_join(f)) == OK:
				copied += 1
	return copied


## The slots in use, as {slot: character}.
static func characters() -> Dictionary:
	var out := {}
	for s in range(1, SLOTS + 1):
		var c := load_character(slot_path(s))
		if c != null:
			out[s] = c
	return out


## The first slot with no character, or 0 when all are taken.
static func first_empty_slot() -> int:
	for s in range(1, SLOTS + 1):
		if not has_save(slot_path(s)):
			return s
	return 0


## The slot saved most recently (the one Continue opens), or 0 when there are none. Fallen heroes are skipped.
static func last_played_slot() -> int:
	var best := 0
	var best_time := -1
	for s in range(1, SLOTS + 1):
		var p := slot_path(s)
		if has_save(p):
			var c := load_character(p)
			if c == null or c.is_fallen():
				continue
			var t := FileAccess.get_modified_time(p)
			if t > best_time:
				best_time = t
				best = s
	return best


## One line about a saved character for the title screen: "Level 6 Warrior (Hunter) · Mühlbach Quay · Normal",
## or for a fallen Hardcore hero "Fell at level 4 to "Two-Knife" Jörg · Eichwald Path · 2026-12-16".
static func describe(c: CharacterData) -> String:
	if c.is_fallen():
		var f := c.fallen
		return "Fell at level %d to %s%s · %s" % [int(f.get("level", c.level)), String(f.get("enemy", "?")),
			(" · " + String(f["place"])) if String(f.get("place", "")) != "" else "", String(f.get("date", ""))]
	var cls := String(c.class_def().get("name", "Wanderer"))
	if c.spec_id != "":
		cls += " (%s)" % String(c.spec_def().get("name", ""))
	var where := String(GameDB.get_db().get_map(c.map_id).get("name", ""))
	var hall := DuelHall.title(c)
	return "Level %d %s%s%s · %s" % [c.level, cls, (" · " + hall) if hall != "" else "", (" · " + where) if where != "" else "",
		Difficulty.display_name(c.difficulty)]
