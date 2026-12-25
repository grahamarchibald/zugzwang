extends TestCase
## 0.62: Windows and Mac apps built by GitHub Actions; the version shows on the title screen.


func test_version_matches_the_newest_devnotes_heading() -> void:
	var ver := String(ProjectSettings.get_setting("application/config/version", ""))
	var notes := FileAccess.get_file_as_string("res://docs/DEVNOTES.md")
	var re := RegEx.create_from_string("(?m)^## (\\d+\\.\\d+(?:\\.\\d+)?) ")
	var last := ""
	for m: RegExMatch in re.search_all(notes):
		last = m.get_string(1)
	check(ver != "" and ver == last, "project.godot's version (%s) is the newest DEVNOTES heading (%s), so each release is named right" % [ver, last])


func test_the_title_screen_shows_it() -> void:
	var menu: GDScript = load("res://scripts/ui/main_menu.gd")
	check(String(menu.call("version_text")).begins_with("Version 0."), "a 'Version 0.xx' label")
	check(FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd").contains('ver.name = "Version"'), "in the corner")


func test_windows_and_mac_presets_ship_the_game_without_the_workshop() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export presets load")
	var names: Array = []
	for sec: String in cfg.get_sections():
		if cfg.has_section_key(sec, "name"):
			names.append(cfg.get_value(sec, "name"))
			var ex := String(cfg.get_value(sec, "exclude_filter", ""))
			check(ex.contains("tests/*") and ex.contains("art/*") and ex.contains("tools/*"), "%s leaves out tests, art sources and tools" % cfg.get_value(sec, "name"))
			check(String(cfg.get_value(sec, "include_filter", "")).contains("*.json"), "%s carries the JSON data" % cfg.get_value(sec, "name"))
	check(names.has("Windows Desktop") and names.has("macOS"), "a Windows and a Mac preset")
	check(cfg.get_value("preset.1.options", "binary_format/embed_pck", false) == true, "Windows is one exe")
	check(String(cfg.get_value("preset.0.options", "binary_format/architecture", "")) == "universal", "Mac runs on Intel and Apple Silicon")


func test_the_release_workflow_builds_both() -> void:
	var wf := FileAccess.get_file_as_string("res://.github/workflows/release.yml")
	check(wf.contains('--export-release "Windows Desktop"') and wf.contains('--export-release "macOS"'), "both exports")
	check(wf.contains("GODOT_VERSION: 4.5.1"), "the Godot the tests run on")
	check(wf.contains('grep -q " 0 failure(s)" tests.log'), "tests must pass before a release")
