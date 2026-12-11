extends Node3D
## Gomoku: game flow. Title (AI-vs-AI demo game on the board) → AI game | two players | online → game over.
## Every move goes through _commit(): the Brain (rules) is updated, the piece flies in from its bowl,
## then a win / draw / next turn follows. AI moves are searched on a worker thread.

enum State { TITLE, PLAYING, OVER }

const BLACK := Brain.BLACK
const WHITE := Brain.WHITE
const MOVE_CLOCK := 60

var state := State.TITLE
var mode := "title"            # ai | local | online
var world: World
var board: BoardView
var cam: CameraRig
var hud: Hud
var brain: Brain
var my_color := BLACK          # ai / online: the local player's colour
var ai_level := 1
var busy := false              # a move is being animated / committed
var paused := false
var start_ms := 0
var hints_used := 0
var autotest: Node

# AI worker
var _thread: Thread
var _job := 0
var _search_brain: Brain
var _thinking := false

# touch confirmation
var _armed := Vector2i(-1, -1)
var _press_pos := Vector2.ZERO
var _press_valid := false
var _touch_seen := false

# demo game on the title screen
var _demo_timer := 0.0
var _demo_over := false

# online
var opponent_id := 0
var opponent_name := ""
var _quick_room := ""
var _private_code := ""
var _creator := false
var _round := 0
var _rematch_me := false
var _rematch_them := false
var _clock := 0.0
var _clock_side := 0
var _last_tick := -1


func _ready() -> void:
	randomize()
	world = World.new()
	add_child(world)
	world.build(Game.room)
	cam = CameraRig.new()
	add_child(cam)
	cam.current = true
	board = BoardView.new()
	add_child(board)
	board.setup(world)
	board.set_name = Game.piece_set
	board.fill_bowls()
	board.show_coords(Game.coords)
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	Fx.low = Game.is_low_quality()
	brain = Brain.new()
	Net.message_received.connect(_on_net_message)
	Net.peer_left.connect(_on_peer_left)
	Net.peer_joined.connect(_on_peer_joined)
	Net.connection_changed.connect(_on_connection_changed)
	_enter_title(true)
	if Game.flag("autotest"):
		autotest = load("res://scripts/autotest.gd").new()
		autotest.main = self
		add_child(autotest)


func _exit_tree() -> void:
	_cancel_ai()


# ------------------------------------------------------------------ title
func _enter_title(first := false) -> void:
	state = State.TITLE
	mode = "title"
	paused = false
	cam.orbit_enabled = false
	_cancel_ai()
	board.clear_all(not first)
	brain = Brain.new()
	_demo_over = false
	_demo_timer = 1.2
	board.player_color = BLACK
	board.fill_bowls()
	cam.board_center = world.board_center
	cam.board_half = world.half
	_title_cam(0.0 if first else 1.8)
	cam.auto_orbit = 0.0
	Sfx.music("menu")
	hud.show_title()


## Title shot of the room; pulled back on tall (portrait) screens so the board fits above the menu.
func _title_cam(time: float) -> void:
	var p: Dictionary = world.layout["cameras"]["title"]
	var pos := Vector3(p["pos"][0], p["pos"][1], p["pos"][2])
	var tgt := Vector3(p["target"][0], p["target"][1], p["target"][2])
	if hud.is_portrait():
		tgt = world.board_center + Vector3(0, -4.0, 0)
		pos = tgt + (pos - tgt).normalized() * (pos - tgt).length() * 1.25
	cam.go(pos, tgt, time)


func to_title() -> void:
	if mode == "online":
		Net.send({"t": "bye"})
		Net.leave()
	hud.hide_overlay()
	_enter_title()


func _demo_step(delta: float) -> void:
	if busy or _thinking:
		return
	_demo_timer -= delta
	if _demo_timer > 0.0:
		return
	if _demo_over:
		board.clear_all()
		brain = Brain.new()
		_demo_over = false
		_demo_timer = 1.5
		return
	_demo_timer = 0.8
	_start_ai_search(1, true)


# ------------------------------------------------------------------ starting games
func _begin(new_mode: String, names: Dictionary, subs: Dictionary, opts: Dictionary) -> void:
	_cancel_ai()
	mode = new_mode
	state = State.PLAYING
	paused = false
	busy = false
	hints_used = 0
	_armed = Vector2i(-1, -1)
	board.clear_all(brain.move_count() > 0)
	brain = Brain.new()
	board.player_color = my_color if mode != "local" else BLACK
	board.fill_bowls()
	board.clear_marks()
	hud.show_game(names, subs, opts)
	var ins := hud.insets()
	cam.inset_top = ins.x
	cam.inset_bottom = ins.y
	cam.board_center = world.board_center
	cam.board_half = world.half
	cam.view_board(1.4)
	cam.orbit_enabled = true
	hud.update_view_button(cam.top_view)
	Sfx.music("game")
	start_ms = Time.get_ticks_msec()
	await get_tree().create_timer(0.9).timeout
	if state == State.PLAYING and brain.move_count() == 0:
		_next_turn()


func start_ai() -> void:
	ai_level = Game.level
	match Game.color_choice:
		"white":
			my_color = WHITE
		"random":
			my_color = [BLACK, WHITE].pick_random()
		_:
			my_color = BLACK
	var you := Game.player_name if Game.player_name != "" else Game.t("you")
	var names := {my_color: you, 3 - my_color: Game.level_name(ai_level)}
	var subs := {my_color: _side_name(my_color), 3 - my_color: Game.t("ai_name") + " · " + _side_name(3 - my_color)}
	_begin("ai", names, subs, {"undo": true, "hint": true})


func start_local() -> void:
	my_color = BLACK
	_begin("local", {BLACK: Game.t("black_side"), WHITE: Game.t("white_side")}, {BLACK: "1", WHITE: "2"},
		{"undo": true, "hint": false})


func _start_online_round() -> void:
	# colours alternate every round; round 0: the lower relay id plays black
	var i_am_low := Net.my_id < opponent_id
	my_color = BLACK if (i_am_low == (_round % 2 == 0)) else WHITE
	var you := Game.player_name if Game.player_name != "" else Game.t("you")
	_rematch_me = false
	_rematch_them = false
	_begin("online", {my_color: you, 3 - my_color: opponent_name}, {my_color: _side_name(my_color), 3 - my_color: _side_name(3 - my_color)},
		{"emotes": true})
	hud.toast(Game.t("opponent_found") % opponent_name, UiKit.GOLD_HI, 1.6)
	Sfx.play("found", 0.8)


# ------------------------------------------------------------------ turns
func is_human_turn() -> bool:
	if state != State.PLAYING or paused:
		return false
	var side := brain.side_to_move()
	match mode:
		"local":
			return true
		"ai", "online":
			return side == my_color
	return false


func _side_name(side: int) -> String:
	return Game.t("black_side") if side == BLACK else Game.t("white_side")


func _next_turn() -> void:
	if state != State.PLAYING:
		return
	var side := brain.side_to_move()
	board.show_hint(Vector2i(-1, -1))
	_update_threats()
	match mode:
		"ai":
			if side == my_color:
				hud.set_turn(side, Game.t("your_turn"))
			else:
				hud.set_turn(side, Game.t("their_turn") % Game.level_name(ai_level), true)
				_start_ai_search(ai_level, false)
		"local":
			hud.set_turn(side, Game.t("turn_of") % _side_name(side))
		"online":
			if side == my_color:
				hud.set_turn(side, Game.t("your_turn"))
			else:
				hud.set_turn(side, Game.t("their_turn") % opponent_name, true)
			_clock = MOVE_CLOCK
			_clock_side = side
			_last_tick = -1
	hud.set_buttons_enabled(_can_undo(), is_human_turn() and not _thinking)
	if is_human_turn() and Game.warnings:
		_warn_status()


func _update_threats() -> void:
	if state != State.PLAYING or not Game.warnings or not is_human_turn():
		board.show_threats([], [])
		return
	var opp := 3 - brain.side_to_move()
	var red: Array = []
	var amber: Array = []
	for y in Brain.N:
		for x in Brain.N:
			var c := Vector2i(x, y)
			var t := brain.threat(c, opp)
			if t == Brain.C_FIVE:
				red.append(c)
			elif t == Brain.C_FLEX4:
				amber.append(c)
	if not red.is_empty():
		amber.clear()
	board.show_threats(red, amber)


func _warn_status() -> void:
	var opp := 3 - brain.side_to_move()
	if brain._cnt(opp, Brain.C_FIVE) > 0:
		hud.set_status_line(Game.t("must_block"), Color(1.0, 0.55, 0.45))
		Sfx.play("alert", 0.5)
	elif brain._cnt(opp, Brain.C_FLEX4) > 0:
		hud.set_status_line(Game.t("open_three"), Color(1.0, 0.8, 0.45))


## Place a stone for `side` at c (already validated). Animates, then decides what follows.
func _commit(c: Vector2i, side: int, send := true) -> void:
	busy = true
	_armed = Vector2i(-1, -1)
	board.show_armed(_armed)
	board.hover(Vector2i(-1, -1), 0)
	board.show_threats([], [])
	board.show_hint(Vector2i(-1, -1))
	brain.play(Brain.idx(c), side)
	if mode == "online" and send and side == my_color:
		Net.send({"t": "move", "c": [c.x, c.y], "n": brain.move_count()})
	await board.place(c, side)
	board.set_last(c)
	busy = false
	var line := brain.five_line(c)
	if state == State.TITLE:
		if not line.is_empty() or brain.is_full():
			board.show_win(line, side)
			_demo_over = true
			_demo_timer = 4.0
		return
	if state != State.PLAYING:
		return
	if not line.is_empty():
		_game_over(side, line)
	elif brain.is_full():
		_game_over(0, [])
	else:
		_next_turn()


# ------------------------------------------------------------------ AI
func _start_ai_search(level: int, demo: bool) -> void:
	_cancel_ai()
	_job += 1
	var job := _job
	_thinking = true
	_search_brain = brain.clone()
	var b := _search_brain
	var t0 := Time.get_ticks_msec()
	if Ai.threads_ok():
		_thread = Thread.new()
		_thread.start(func():
			var r := Ai.choose(b, level)
			_on_ai_done.call_deferred(r, job, demo, t0))
	else:
		await get_tree().process_frame
		await get_tree().process_frame
		if job != _job:
			return
		_on_ai_done(Ai.choose(b, level), job, demo, t0)


func _on_ai_done(r: Dictionary, job: int, demo: bool, t0: int) -> void:
	if _thread and not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null
	if job != _job:
		return
	# never answer instantly: a short pause reads as "thinking"
	var min_ms := 350 if demo else 550
	var left := min_ms - (Time.get_ticks_msec() - t0)
	if left > 0:
		await get_tree().create_timer(left / 1000.0).timeout
	if job != _job:
		return
	_thinking = false
	var m: Vector2i = r["move"]
	var side := brain.side_to_move()
	if brain.at(m) != Brain.EMPTY:
		push_warning("AI picked an occupied point %s" % m)
		return
	if demo and state != State.TITLE:
		return
	if not demo and (state != State.PLAYING or mode != "ai" or side == my_color):
		return
	_commit(m, side)


func _cancel_ai() -> void:
	_job += 1
	_thinking = false
	if _search_brain:
		_search_brain.stop_flag = true
	if _thread:
		_thread.wait_to_finish()
		_thread = null


# ------------------------------------------------------------------ input
func _process(delta: float) -> void:
	if state == State.TITLE:
		_demo_step(delta)
	elif state == State.PLAYING and mode == "online" and not paused and _clock_side != 0:
		_clock -= delta
		var s := maxi(0, ceili(_clock))
		hud.set_clock(_clock_side, s)
		if s <= 10 and s != _last_tick and _clock_side == my_color:
			_last_tick = s
			Sfx.play("tick", 0.5)
		if _clock <= 0.0 and _clock_side == my_color:
			_clock_side = 0
			Net.send({"t": "timeout"})
			_game_over(3 - my_color, [], Game.t("time_out"))
		elif _clock <= -8.0 and _clock_side != my_color:
			# the opponent's client didn't report its timeout (frozen / gone)
			_clock_side = 0
			_game_over(my_color, [], Game.t("time_out"))


func _use_confirm() -> bool:
	match Game.confirm:
		"on":
			return true
		"off":
			return false
	return _touch_seen or Game.is_mobile()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_seen = true
	if state != State.PLAYING or paused:
		return
	if event is InputEventMouseMotion and not _touch_seen:
		var c := _screen_cell((event as InputEventMouseMotion).position)
		if is_human_turn() and not busy and c.x >= 0 and brain.at(c) == Brain.EMPTY:
			board.hover(c, brain.side_to_move())
		else:
			board.hover(Vector2i(-1, -1), 0)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_press_pos = mb.position
			_press_valid = true
		elif _press_valid:
			_press_valid = false
			if cam.two_finger() or mb.position.distance_to(_press_pos) > 24.0:
				return
			_click(_screen_cell(mb.position))
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).index > 0:
		_press_valid = false
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			on_pause()
		elif k == KEY_U or (k == KEY_Z and (event as InputEventKey).ctrl_pressed):
			on_undo()
		elif k == KEY_H:
			on_hint()
		elif k == KEY_V:
			on_toggle_view()


func _screen_cell(pos: Vector2) -> Vector2i:
	var p: Variant = cam.plane_point(pos, board.top_y() + 0.2)
	if p == null:
		return Vector2i(-1, -1)
	return board.cell_at(p)


func _click(c: Vector2i) -> void:
	if not is_human_turn() or busy or c.x < 0:
		return
	if brain.at(c) != Brain.EMPTY:
		Sfx.play("error", 0.4)
		return
	if _use_confirm() and _armed != c:
		_armed = c
		board.show_armed(c)
		board.hover(c, brain.side_to_move())
		Sfx.play("hover", 0.5)
		hud.set_status_line(Game.t("tap_again"), UiKit.GOLD_HI)
		return
	_commit(c, brain.side_to_move())


## Called by the autotest: place for the side to move as if clicked twice.
func play_at(c: Vector2i) -> void:
	if is_human_turn() and not busy and brain.at(c) == Brain.EMPTY:
		_commit(c, brain.side_to_move())


# ------------------------------------------------------------------ buttons
func _can_undo() -> bool:
	if state != State.PLAYING or busy or mode == "online":
		return false
	if mode == "local":
		return brain.move_count() > 0
	# ai: there must be one of our own moves to take back
	var h := brain.history
	for i in h.size():
		if (BLACK if i % 2 == 0 else WHITE) == my_color:
			return true
	return false


func on_undo() -> void:
	if not _can_undo():
		return
	_cancel_ai()
	board.show_hint(Vector2i(-1, -1))
	if mode == "local":
		_undo_one()
	else:
		# take back until it is our move again, removing at least one of ours
		var removed_mine := false
		while brain.move_count() > 0 and (not removed_mine or brain.side_to_move() != my_color):
			var side := WHITE if brain.move_count() % 2 == 0 else BLACK
			if side == my_color:
				removed_mine = true
			_undo_one()
	var h := brain.history
	board.set_last(Brain.cell_of(h[h.size() - 1]) if h.size() > 0 else Vector2i(-1, -1))
	_next_turn()


func _undo_one() -> void:
	var p := brain.undo()
	board.remove(Brain.cell_of(p))


func on_hint() -> void:
	if not is_human_turn() or busy or mode == "online" or _thinking:
		return
	hints_used += 1
	hud.set_buttons_enabled(_can_undo(), false)
	var b := brain.clone()
	var job := _job
	var r: Dictionary
	if Ai.threads_ok():
		var th := Thread.new()
		th.start(func(): return Ai.hint(b))
		while th.is_alive():
			await get_tree().process_frame
		r = th.wait_to_finish()
	else:
		await get_tree().process_frame
		r = Ai.hint(b)
	hud.set_buttons_enabled(_can_undo(), true)
	if job != _job or state != State.PLAYING or not is_human_turn():
		return
	board.show_hint(r["move"])
	Sfx.play("confirm", 0.5)


func on_toggle_view() -> void:
	if state != State.PLAYING:
		return
	cam.toggle_top_view()
	hud.update_view_button(cam.top_view)


func on_pause() -> void:
	if state != State.PLAYING:
		return
	paused = true
	hud.show_pause(mode != "local" or brain.move_count() > 0)


func on_resume() -> void:
	paused = false
	hud.hide_overlay()


func on_resign() -> void:
	paused = false
	hud.hide_overlay()
	if state != State.PLAYING:
		return
	if mode == "online":
		Net.send({"t": "resign"})
	if mode == "local":
		_game_over(3 - brain.side_to_move(), [], Game.t("resigned") % _side_name(brain.side_to_move()))
	else:
		_game_over(3 - my_color, [], Game.t("resigned") % Game.t("you"))


# ------------------------------------------------------------------ game over
func _game_over(winner: int, line: Array, reason := "") -> void:
	if state != State.PLAYING:
		return
	state = State.OVER
	_cancel_ai()
	_clock_side = 0
	hud.set_clock(0, -1)
	board.show_threats([], [])
	board.hover(Vector2i(-1, -1), 0)
	board.show_armed(Vector2i(-1, -1))
	var secs := int((Time.get_ticks_msec() - start_ms) / 1000)
	var result := "draw"
	if winner != 0:
		if mode == "local":
			result = "black" if winner == BLACK else "white"
		else:
			result = "win" if winner == my_color else "loss"
	if not line.is_empty():
		board.show_win(line, winner)
		cam.shake(0.6)
	match result:
		"win", "black", "white":
			Sfx.play("victory", 0.9)
		"loss":
			Sfx.play("defeat", 0.9)
		_:
			Sfx.play("draw", 0.9)
	var fresh: Array[String] = []
	if mode != "local":
		fresh = Game.record(result, ai_level if mode == "ai" else -1, mode == "online", secs)
	hud.set_turn(winner, "")
	await get_tree().create_timer(1.8 if not line.is_empty() else 0.6).timeout
	if state != State.OVER:
		return
	var sub := reason
	if sub == "":
		match result:
			"win":
				sub = Game.t("victory_sub")
			"loss":
				sub = Game.t("defeat_sub")
			"draw":
				sub = Game.t("draw_sub")
			_:
				sub = Game.t("victory_sub")
	var stats := {Game.t("moves"): brain.move_count(), Game.t("time_s"): "%d:%02d" % [secs / 60, secs % 60]}
	hud.show_over(result, sub, stats, Game.t("rematch") if mode == "online" else Game.t("play_again"))
	if mode == "online" and opponent_id == 0:
		hud.set_again_text(Game.t("opponent_left"), false)
	for s in fresh:
		hud.toast(Game.t("unlocked_new") % Game.t("set_" + s), UiKit.GOLD_HI, 3.5)
		Sfx.play("unlock", 0.8)


func on_play_again() -> void:
	match mode:
		"ai":
			hud.hide_overlay()
			start_ai()
		"local":
			hud.hide_overlay()
			start_local()
		"online":
			if opponent_id == 0:
				return
			_rematch_me = true
			Net.send({"t": "rematch"})
			if _rematch_them:
				hud.hide_overlay()
				_round += 1
				_start_online_round()
			else:
				# keep the result panel (victory / defeat) and only turn the button into "waiting"
				hud.set_again_text(Game.t("rematch_wait"), false)


# ------------------------------------------------------------------ settings hooks
func on_set_changed() -> void:
	board.change_set(Game.piece_set)


func on_room_changed() -> void:
	world.build(Game.room)
	board.relayout()
	var h := brain.history
	if h.size() > 0 and state != State.TITLE:
		board.set_last(Brain.cell_of(h[h.size() - 1]))
	cam.board_center = world.board_center
	cam.board_half = world.half
	if state == State.TITLE:
		_title_cam(1.2)
	else:
		cam.view_board(0.8, false)


func on_language_changed() -> void:
	hud.relabel()


func on_quality_changed() -> void:
	Fx.low = Game.is_low_quality()
	world.apply_quality()


func on_warnings_changed() -> void:
	_update_threats()


func on_coords_changed() -> void:
	board.show_coords(Game.coords)


# ------------------------------------------------------------------ online
func online_cancel() -> void:
	Net.leave()
	if mode != "online":
		mode = "title"


func _online_prepare() -> void:
	opponent_id = 0
	opponent_name = ""
	_round = 0
	mode = "online_lobby"
	hud.set_status(Game.t("connecting"))


func online_quick() -> void:
	_online_prepare()
	_quick_room = "quick" + str(Game.flags.get("qroom", ""))
	_private_code = ""
	_creator = false
	Net.join(_quick_room)


func online_create() -> void:
	_online_prepare()
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	_private_code = ""
	for i in 4:
		_private_code += letters[randi() % letters.length()]
	_quick_room = ""
	_creator = true
	Net.join("room-" + _private_code)


func online_join(code: String) -> void:
	if code.length() < 4:
		hud.set_status(Game.t("room_code") + "?")
		Sfx.play("error", 0.5)
		return
	_online_prepare()
	_private_code = code
	_quick_room = ""
	_creator = false
	Net.join("room-" + code)


func _in_online() -> bool:
	return mode == "online" or mode == "online_lobby"


func _on_connection_changed(is_online: bool) -> void:
	if not _in_online():
		return
	if is_online:
		if _quick_room != "":
			hud.set_status(Game.t("searching"))
			_try_pair()
		else:
			if _creator:
				hud.set_status(Game.t("room_wait") % _private_code)
			if Net.peers.size() > 1:
				hud.set_status(Game.t("room_full"))
				Net.leave()
				return
			_send_hello()
	else:
		if state == State.TITLE:
			hud.set_status(Game.t("offline"))
		elif state == State.PLAYING and mode == "online":
			_game_over(0, [], Game.t("offline"))


func _on_peer_joined(_id: int) -> void:
	if not _in_online():
		return
	if _quick_room != "":
		_try_pair()
	elif opponent_id == 0:
		_send_hello()


## Quick match lobby: the two lowest ids pair up; the lowest invents a private room and both move there.
func _try_pair() -> void:
	var all: Array[int] = [Net.my_id]
	all.append_array(Net.peers)
	all.sort()
	if all.size() >= 2 and all[0] == Net.my_id and not has_meta("pairing"):
		set_meta("pairing", true)
		var code := "q%d%d" % [all[0], randi() % 100000]
		Net.send({"t": "pair", "a": all[0], "b": all[1], "room": code})
		get_tree().create_timer(0.5).timeout.connect(func():
			remove_meta("pairing")
			_move_to_room(code, true))


func _move_to_room(code: String, creator: bool) -> void:
	_quick_room = ""
	_private_code = code
	_creator = creator
	Net.join("room-" + code)


func _send_hello() -> void:
	var nm := Game.player_name if Game.player_name != "" else Game.t("guest")
	Net.send({"t": "hello", "name": nm, "creator": _creator})


func _on_peer_left(id: int) -> void:
	if not _in_online() or id != opponent_id:
		return
	opponent_id = 0
	if state == State.PLAYING and mode == "online":
		_game_over(my_color, [], Game.t("opponent_left"))
	elif state == State.OVER:
		hud.set_again_text(Game.t("opponent_left"), false)


func _on_net_message(from: int, d: Dictionary) -> void:
	if not _in_online():
		return
	match str(d.get("t", "")):
		"pair":
			if int(d.get("b", 0)) == Net.my_id:
				_move_to_room(str(d["room"]), false)
		"hello":
			if opponent_id != 0 and from != opponent_id:
				return
			var first := opponent_id == 0
			opponent_id = from
			opponent_name = str(d.get("name", "?")).left(16)
			if first:
				_send_hello()
				if state == State.TITLE:
					_round = 0
					_start_online_round()
		"move":
			if from != opponent_id or state != State.PLAYING or mode != "online":
				return
			var a: Array = d.get("c", [])
			if a.size() != 2:
				return
			var c := Vector2i(int(a[0]), int(a[1]))
			if not Brain.inside(c) or brain.at(c) != Brain.EMPTY or brain.side_to_move() == my_color:
				return
			if int(d.get("n", 0)) != brain.move_count() + 1:
				return
			_await_commit_remote(c)
		"resign":
			if from == opponent_id and state == State.PLAYING:
				_game_over(my_color, [], Game.t("resigned") % opponent_name)
		"timeout":
			if from == opponent_id and state == State.PLAYING:
				_game_over(my_color, [], Game.t("time_out"))
		"emote":
			if from == opponent_id and state != State.TITLE:
				var k := str(d.get("k", "gg"))
				if k in ["gg", "wow", "hmm", "hi"]:
					hud.emote(3 - my_color, Game.t("emote_" + k))
		"bye":
			if from == opponent_id:
				_on_peer_left(from)
		"rematch":
			if from == opponent_id:
				_rematch_them = true
				if _rematch_me:
					_round += 1
					_start_online_round()
				elif state == State.OVER:
					hud.toast(Game.t("rematch_offer") % opponent_name, UiKit.GOLD_HI, 2.5)


func _await_commit_remote(c: Vector2i) -> void:
	while busy:
		await get_tree().process_frame
	if state == State.PLAYING and brain.at(c) == Brain.EMPTY and brain.side_to_move() != my_color:
		_commit(c, 3 - my_color, false)


func send_emote(k: String) -> void:
	if mode == "online" and opponent_id != 0:
		Net.send({"t": "emote", "k": k})
		hud.emote(my_color, Game.t("emote_" + k))
