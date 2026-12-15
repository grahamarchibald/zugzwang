extends TestCase
## Music and ambience (scripts/ui/music.gd, assets/music, tools/make_music.py).


func test_every_screen_has_a_tune() -> void:
	for map_id in GameDB.get_db().maps:
		check(Music.MAPS.has(map_id), "%s has music" % map_id)
	for entry: Array in Music.MAPS.values():
		check(entry[0] in Music.TRACKS, "known tune %s" % entry[0])
		check(entry[1] == "" or entry[1] in Music.AMBIENCES, "known ambience %s" % entry[1])


func test_loops_exist_and_loop() -> void:
	for name: String in Music.TRACKS + Music.AMBIENCES:
		var path := Music.DIR + name + ".ogg"
		check(ResourceLoader.exists(path), "%s exists" % path)
		var s := load(path) as AudioStreamOggVorbis
		check(s != null, "%s is Ogg Vorbis" % name)
		if s != null:
			check(s.get_length() >= 20.0, "%s is a real loop (%.0fs)" % [name, s.get_length()])


func test_battle_choice() -> void:
	check_eq(Music.tune_for_map("mb_quay"), ["town", "surf", 1.0], "the quay: town tune, surf")
	check_eq(Music.tune_for_map("nowhere")[0], "wilds", "unknown screens get the wilds tune")


func test_volumes() -> void:
	var before := [Music.music_volume, Music.ambience_volume, Music.effects_volume]
	check(Music.db(0.2) < Music.db(0.6) and Music.db(0.6) < Music.db(1.0), "louder slider, louder sound")
	Music.set_volume("effects", 0.0)
	check(not Sfx.enabled, "effects at zero: no effects")
	Music.set_volume("effects", 0.8)
	check(Sfx.enabled, "effects back on")
	check_near(Sfx.volume_db, -6.0, 0.01, "default effects loudness unchanged")
	Music.set_volume("music", 2.0)
	check_eq(Music.music_volume, 1.0, "volumes clamp")
	Music.set_volume("music", before[0])
	Music.set_volume("ambience", before[1])
	Music.set_volume("effects", before[2])
