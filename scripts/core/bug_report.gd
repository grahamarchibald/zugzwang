class_name BugReport
extends RefCounted
## 0.73.3: the text behind Settings → "Copy bug report": the version and the computer, the hero and where they stand,
## and the newest errors from Godot's own log (user://logs). It only goes to the clipboard; the game sends nothing.

const RELEASES := "https://github.com/grahamarchibald/zugzwang/releases/latest"
const LOG_PATH := "user://logs/godot.log"
const MAX_ERRORS := 10
const TAIL := 200000   # how much of a log's end is read, in bytes
## Harmless lines from machines without a German voice or a sound card.
const NOISE := ["\"synth\" is null", "status < 0", "still in use at exit"]


static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "?"))


static func text(c: CharacterData, playing := true) -> String:
	var win := DisplayServer.window_get_size()
	var out: Array = ["**Zugzwang bug report**", "What went wrong: ", "",
		"Version %s, %s %s, Godot %s" % [version(), OS.get_name(), OS.get_version(), Engine.get_version_info()["string"]],
		"%s, window %d x %d" % [RenderingServer.get_video_adapter_name(), win.x, win.y]]
	out.append_array(hero_lines(c, playing))
	var errs := recent_errors()
	out.append("Errors: none in the log" if errs.is_empty() else "Errors, newest last:")
	out.append_array(errs)
	return without_home("\n".join(out))


static func hero_lines(c: CharacterData, playing := true) -> Array:
	if c == null:
		return ["No hero yet"]
	var kind := c.class_id + ("" if c.spec_id == "" else " / " + c.spec_id + ("" if c.spec_path == "" else " / " + c.spec_path))
	var out: Array = ["%s: %s, level %d %s, %s, at %s (%d, %d)" % ["Hero" if playing else "Last hero", c.char_name, c.level, kind, c.difficulty,
		c.map_id, roundi(c.map_pos.x), roundi(c.map_pos.y)]]
	var quests: Array = []
	for q: Dictionary in c.db().quests:
		if c.quest_status(q["id"]) in ["available", "in_progress"]:
			quests.append("%s (step %d)" % [q["id"], int(c.quest_steps.get(q["id"], 0))])
	out.append("Quests: " + ("none" if quests.is_empty() else ", ".join(quests)))
	var gear: Array = c.equipped.values().filter(func(id: Variant) -> bool: return String(id) != "")
	out.append("Gear: " + ("none" if gear.is_empty() else ", ".join(gear)))
	return out


## The newest errors of this run and the one before it (a crash is in the older file), each with where it happened.
static func recent_errors() -> Array:
	var dir := LOG_PATH.get_base_dir()
	var old: Array = Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool:
		return f.ends_with(".log") and f != LOG_PATH.get_file()) if DirAccess.dir_exists_absolute(dir) else []
	old.sort()   # the names end in the date
	var out: Array = []
	if not old.is_empty():
		out.append_array(errors_in(_tail(dir.path_join(old.back()))))
	out.append_array(errors_in(_tail(LOG_PATH)))
	return out.slice(-MAX_ERRORS)


## The error lines of a log, each joined to its "at:" line; the same one again and again becomes one with a count.
static func errors_in(log_text: String) -> Array:
	var found: Array = []   # in order of last appearance
	var count := {}
	var lines := log_text.split("\n")
	for i in lines.size():
		var line := lines[i].strip_edges()
		if not (line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:") or line.begins_with("USER ERROR:")):
			continue
		if NOISE.any(func(n: String) -> bool: return line.contains(n)):
			continue
		var next := lines[i + 1].strip_edges() if i + 1 < lines.size() else ""
		if next.begins_with("at:"):
			line += " " + next
		found.erase(line)
		found.append(line)
		count[line] = int(count.get(line, 0)) + 1
	return found.map(func(l: String) -> String: return l + ("" if int(count[l]) == 1 else " (x%d)" % int(count[l])))


static func _tail(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	f.seek(maxi(0, f.get_length() - TAIL))
	return f.get_buffer(TAIL).get_string_from_utf8()


## Paths on the computer often hold the player's real name; the report leaves that part out.
static func without_home(s: String, home := "") -> String:
	if home == "":
		home = OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME")
	if home.length() < 4:
		return s
	return s.replace(home, "~").replace(home.replace("\\", "/"), "~")
