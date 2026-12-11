extends SceneTree
## AI vs AI matches, headless:
##   godot --headless --path . -s scripts/tools/ai_match.gd -- --a=2 --b=1 --games=4 [--verbose]
## Prints the result of each game, average think time and nodes per move.

func _init() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var a := arg.trim_prefix("--")
		args[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	var la := int(args.get("a", "2"))
	var lb := int(args.get("b", "1"))
	var games := int(args.get("games", "2"))
	var verbose := args.has("verbose")
	var t0 := Time.get_ticks_msec()
	var b0 := Brain.new()
	print("tables built in %d ms (6561 patterns)" % (Time.get_ticks_msec() - t0))
	var score := {la: 0, lb: 0, "draw": 0}
	for g in games:
		var black := la if g % 2 == 0 else lb
		var white := lb if g % 2 == 0 else la
		var b := Brain.new()
		# vary the opening a little so games differ
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + g
		var times := {black: [], white: []}
		var nodes := {black: 0, white: 0}
		var winner := 0
		while not b.is_full():
			var side := b.side_to_move()
			var lvl: int = black if side == Brain.BLACK else white
			var m: Vector2i
			var tm := Time.get_ticks_msec()
			if b.move_count() < 2 and g >= 2:
				m = Vector2i(7 + rng.randi_range(-1, 1), 7 + rng.randi_range(-1, 1))
				if b.at(m) != Brain.EMPTY:
					m = Vector2i(8, 8)
			else:
				var r := Ai.choose(b, lvl)
				m = r["move"]
				nodes[lvl] += int(r.get("nodes", 0))
				if verbose:
					print("  %s L%d %s score=%d depth=%d nodes=%d %s %dms" % ["B" if side == 1 else "W", lvl, m, r.get("score", 0), r.get("depth", 0), r.get("nodes", 0), r.get("reason", ""), Time.get_ticks_msec() - tm])
			times[lvl].append(Time.get_ticks_msec() - tm)
			if b.at(m) != Brain.EMPTY:
				push_error("illegal move %s" % m)
				break
			b.play(Brain.idx(m), side)
			if not b.five_line(m).is_empty():
				winner = lvl
				break
		var desc := "draw"
		if winner != 0 or b.five_line(Brain.cell_of(b.history[b.history.size() - 1])).size() > 0:
			score[winner] += 1
			desc = "L%d wins (%s)" % [winner, "black" if winner == black else "white"]
		else:
			score["draw"] += 1
		var avg := func(arr: Array) -> int:
			var s := 0
			var mx := 0
			for x in arr:
				s += x
				mx = maxi(mx, x)
			return s / maxi(arr.size(), 1)
		var mx := func(arr: Array) -> int:
			var m2 := 0
			for x in arr:
				m2 = maxi(m2, x)
			return m2
		print("game %d: black L%d vs white L%d -> %s in %d moves | avg ms L%d=%d (max %d) L%d=%d (max %d)" % [g + 1, black, white, desc, b.move_count(), la, avg.call(times[la]), mx.call(times[la]), lb, avg.call(times[lb]), mx.call(times[lb])])
	print("TOTAL L%d %d : %d L%d, draws %d" % [la, score[la], score[lb], lb, score["draw"]])
	quit()
