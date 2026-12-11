extends Node
## --autotest: plays through the game and writes screenshots + a log to renders/game/.
##   --shots-only   skip the long AI game
##   --online       two copies run this side by side: quick match → a few moves → resign
##   --portrait     run in a 720×1280 window

var main: Node
var out := ""
var log_lines: PackedStringArray = []
var errors := 0
var t0 := 0


func _ready() -> void:
	out = ProjectSettings.globalize_path("res://renders/game/")
	DirAccess.make_dir_recursive_absolute(out)
	t0 = Time.get_ticks_msec()
	_run.call_deferred()


func say(s: String) -> void:
	var line := "[%6.1f] %s" % [(Time.get_ticks_msec() - t0) / 1000.0, s]
	print(line)
	log_lines.append(line)


func check(ok: bool, what: String) -> void:
	if ok:
		say("ok   " + what)
	else:
		errors += 1
		say("FAIL " + what)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out + name + ".png")
	say("shot " + name)


func until(cond: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _finish() -> void:
	say("DONE errors=%d" % errors)
	var f := FileAccess.open(out + ("autotest_online_%d.log" % Net.my_id if Game.flag("online") else "autotest.log"), FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	get_tree().quit(1 if errors > 0 else 0)


func _run() -> void:
	var prefix := ""
	if Game.flag("portrait"):
		DisplayServer.window_set_size(Vector2i(540, 1080))
		prefix = "p_"
		await wait(0.5)
	if Game.flag("online"):
		await _online()
		_finish()
		return
	if Game.flag("card"):
		await _card()
		_finish()
		return
	await wait(2.5)
	await shot(prefix + "01_title")
	# title demo game should be running
	await wait(6.0)
	check(main.brain.move_count() > 0, "title demo game plays (%d moves)" % main.brain.move_count())
	await shot(prefix + "02_title_demo")
	if not Game.flag("portrait"):
		for r in Game.ROOMS:
			Game.room = r
			main.on_room_changed()
			await wait(2.2)
			await shot(prefix + "03_room_" + r)
		Game.room = "tea_day"
		main.on_room_changed()
		await wait(1.0)
	# menu pages
	for page in ["ai", "online", "collection", "settings", "rules"]:
		main.hud._show_page(page)
		await wait(0.6)
		await shot(prefix + "04_page_" + page)
	main.hud.show_title()
	await wait(0.4)

	# ---- local game: black wins with a row of five
	Game.warnings = true
	main.start_local()
	await until(func(): return main.state == 1 and not main.busy and main.is_human_turn(), 5.0)
	await wait(1.0)
	var moves := [Vector2i(7, 7), Vector2i(8, 6), Vector2i(6, 7), Vector2i(8, 8), Vector2i(5, 7), Vector2i(9, 9)]
	for c in moves:
		await until(func(): return not main.busy and main.is_human_turn(), 5.0)
		main.play_at(c)
	await until(func(): return not main.busy, 5.0)
	await wait(0.8)
	await shot(prefix + "05_threat_open_three")
	check(main.board.pieces.size() == 6, "six pieces on the board")
	main.play_at(Vector2i(4, 7))
	await until(func(): return not main.busy, 5.0)
	await wait(0.6)
	await shot(prefix + "06_threat_four")
	main.play_at(Vector2i(3, 7))   # white blocks one end
	await until(func(): return not main.busy, 5.0)
	main.play_at(Vector2i(8, 7))   # black completes five
	await wait(1.0)
	await shot(prefix + "07_win_line")
	check(main.state == 2, "local game over after five in a row")
	await wait(2.0)
	await shot(prefix + "08_over_overlay")

	# ---- undo in local game
	main.on_play_again()
	await until(func(): return main.state == 1 and main.is_human_turn() and not main.busy, 5.0)
	await wait(1.0)
	main.play_at(Vector2i(7, 7))
	await until(func(): return not main.busy, 5.0)
	main.on_undo()
	await wait(0.6)
	check(main.brain.move_count() == 0, "undo takes the stone back")

	# ---- AI game against each set
	for s in (["stones"] if Game.flag("portrait") else Game.SETS):
		Game.piece_set = s
		main.on_set_changed()
		Game.level = 2
		Game.color_choice = "black"
		main.start_ai()
		await until(func(): return main.state == 1 and main.is_human_turn() and not main.busy, 6.0)
		var n_moves := 4 if Game.flag("shots-only") else 7
		for i in n_moves:
			if not await until(func(): return main.state != 1 or (main.is_human_turn() and not main.busy), 12.0):
				check(false, "AI answered in time")
				break
			if main.state != 1:
				break
			var r: Dictionary = main.brain.clone().think({"depth": 3, "time_ms": 200, "vcf": 0})
			main.play_at(r["move"])
		await until(func(): return main.state != 1 or (main.is_human_turn() and not main.busy), 12.0)
		await wait(0.5)
		check(main.brain.move_count() >= 6, "AI game with %s: %d moves" % [s, main.brain.move_count()])
		await shot(prefix + "09_game_" + s)
		if s == "stones":
			main.on_hint()
			await wait(1.5)
			await shot(prefix + "10_hint")
			main.on_toggle_view()
			await wait(1.2)
			await shot(prefix + "11_top_view")
			main.on_toggle_view()
			main.on_pause()
			await wait(0.5)
			await shot(prefix + "12_pause")
			main.on_resume()
		if s == "hardware" and not Game.flag("portrait"):
			Game.room = "workshop"
			main.on_room_changed()
			await wait(1.8)
			await shot(prefix + "13_workshop_game")
			Game.room = "tea_evening"
			main.on_room_changed()
			await wait(1.5)
			await shot(prefix + "14_evening_game")
			Game.room = "tea_day"
			main.on_room_changed()
	Game.piece_set = "stones"
	main.on_set_changed()
	main.to_title()
	await wait(2.0)
	await shot(prefix + "15_back_to_title")
	check(main.state == 0, "back on the title screen")
	_finish()


# ------------------------------------------------------------------ two clients
func _online() -> void:
	await wait(1.5)
	main.online_quick()
	var ok: bool = await until(func(): return main.state == 1 and main.mode == "online", 25.0)
	check(ok, "quick match paired (me %d vs %d)" % [Net.my_id, main.opponent_id])
	if not ok:
		return
	await wait(1.5)
	var tag := "b" if main.my_color == 1 else "w"
	# play eight moves each side from a simple engine
	for i in 6:
		var mine: bool = await until(func(): return main.state != 1 or (main.is_human_turn() and not main.busy), 70.0)
		if not mine or main.state != 1:
			break
		var r: Dictionary = main.brain.clone().think({"depth": 2, "time_ms": 120, "vcf": 0})
		await wait(0.3)
		main.play_at(r["move"])
	await wait(1.0)
	await shot("16_online_" + tag)
	check(main.brain.move_count() >= 10, "online moves exchanged (%d)" % main.brain.move_count())
	main.send_emote("gg")
	await wait(1.0)
	if main.my_color == 1:
		main.on_resign()
	ok = await until(func(): return main.state == 2, 10.0)
	check(ok, "online game ended by resignation")
	await wait(2.5)
	await shot("17_online_over_" + tag)


# ------------------------------------------------------------------ portal card picture
func _card() -> void:
	say("music tracks: menu %d, game %d" % [Sfx._tracks["menu"].size(), Sfx._tracks["game"].size()])
	check(Sfx._tracks["menu"].size() > 0 and Sfx._tracks["game"].size() > 0, "music found")
	Game.room = str(Game.flags.get("room", "tea_day"))
	main.on_room_changed()
	main.hud.visible = false
	main.start_local()
	await until(func(): return main.state == 1 and main.is_human_turn() and not main.busy, 6.0)
	# a lively middle game; black finishes a diagonal five with the last move
	var moves := [Vector2i(7, 7), Vector2i(8, 7), Vector2i(6, 8), Vector2i(6, 7), Vector2i(8, 6), Vector2i(9, 7),
		Vector2i(7, 9), Vector2i(8, 8), Vector2i(9, 8), Vector2i(7, 6), Vector2i(6, 6), Vector2i(10, 7),
		Vector2i(11, 7), Vector2i(8, 9), Vector2i(5, 9), Vector2i(4, 10)]
	for c in moves:
		await until(func(): return not main.busy and main.is_human_turn(), 5.0)
		main.play_at(c)
	await until(func(): return not main.busy and main.is_human_turn(), 5.0)
	main.cam.orbit_enabled = false
	var bc: Vector3 = main.world.board_center
	main.cam.go(bc + Vector3(float(Game.flags.get("cx", -7)), float(Game.flags.get("cy", 13)), float(Game.flags.get("cz", 23))), bc + Vector3(float(Game.flags.get("tx", 2)), -2.5, float(Game.flags.get("tz", -1))), 0.01)
	await wait(0.6)
	main.play_at(Vector2i(9, 5))    # (5,9) (6,8) (7,7) (8,6) (9,5)
	await wait(1.15)
	await shot("card")
	check(main.state == 2, "card game ended with five")
