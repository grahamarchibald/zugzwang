class_name SupportRow
extends VBoxContainer
## Settings → "Updates and bugs" (0.73.3): copy a bug report, look for a newer version, open the folder with the saves.

var note: Label


func _init() -> void:
	name = "Support"
	add_theme_constant_override("separation", 6)
	add_child(UiKit.label("Updates and bugs", 18, UiKit.ACCENT))
	var row := UiKit.hbox(8)
	add_child(row)
	for b: Array in [["Copy bug report", copy_report, "Copies your version, your hero, where you are and the latest errors, ready to paste into a message. Nothing is sent by itself."],
			["Look for update", look_for_update, "Opens the download page in your browser. GitHub may ask you to sign in."],
			["Save folder", open_saves, "Opens the folder with your heroes' save files."]]:
		var btn := UiKit.button(String(b[0]), b[1], 100)
		btn.name = String(b[0]).to_pascal_case()
		btn.add_theme_font_size_override("font_size", 14)
		btn.tooltip_text = String(b[2])
		row.add_child(btn)
	note = UiKit.wrap_label("You have version %s." % BugReport.version(), 13, UiKit.MUTED)
	note.custom_minimum_size = Vector2(300, 40)   # two lines, so nothing moves when the words change
	add_child(note)


func copy_report() -> void:
	var c := Game.character
	var playing := c != null and get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.ends_with("main_menu.tscn")
	if not playing:
		c = SaveSystem.load_character(SaveSystem.slot_path(SaveSystem.last_played_slot())) if SaveSystem.last_played_slot() > 0 else null
	DisplayServer.clipboard_set(BugReport.text(c, playing))
	note.text = "Copied. Paste it into a message to whoever gave you the game, and say what went wrong."


func look_for_update() -> void:
	note.text = "You have version %s. If the page that just opened shows a higher number, download that one. Your heroes are kept." % BugReport.version()
	_open(BugReport.RELEASES)


func open_saves() -> void:
	note.text = "Your heroes are the files called save_slot."
	_open(ProjectSettings.globalize_path(SaveSystem.slot_dir))


func _open(what: String) -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(what)
