class_name Hud
extends CanvasLayer
## All UI, built in code with UiKit: title menu, AI setup, online lobby, collection, settings,
## rules, in-game HUD (player cards, status, buttons, emotes), pause, game over, toasts.
## Lays itself out for landscape and portrait screens.

var main: Node
var root: Control
var _screen: Control          # current full-screen menu page
var _game: Control            # in-game layer
var _overlay: Control         # pause / game over
var _toast_box: VBoxContainer
var _status: Label
var _cards := {}              # 1/2 -> {panel, name, sub, dot, clock}
var _buttons: HBoxContainer
var _menu_btn: Button
var _undo_btn: Button
var _hint_btn: Button
var _view_btn: Button
var _emote_btn: Button
var _emote_row: HBoxContainer
var _online_status: Label
var _code_edit: LineEdit
var _title_page := ""
var _portrait := false


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_toast_box = UiKit.vbox(8)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_toast_box)
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


func _on_resize() -> void:
	var vs := get_viewport().get_visible_rect().size
	var p := vs.y > vs.x * 1.05
	var changed := p != _portrait
	_portrait = p
	# UI scale: keep things readable on phones and not huge on big monitors
	var short_side := minf(vs.x, vs.y)
	var sc := clampf(short_side / (600.0 if p else 720.0), 0.75, 1.6)
	if Game.is_mobile():
		sc *= 1.12
	root.scale = Vector2.ONE * sc
	root.size = vs / sc
	root.position = Vector2.ZERO
	_toast_box.position = Vector2(root.size.x * 0.5 - 300, root.size.y * (0.2 if _portrait else 0.13))
	_toast_box.size = Vector2(600, 0)
	if changed:
		if _game and _game.visible:
			_layout_game()
		elif _screen and _title_page != "":
			_show_page(_title_page)
	elif _game and _game.visible:
		_layout_game()


func is_portrait() -> bool:
	return _portrait


func ui_size() -> Vector2:
	return root.size


func _clear_screen() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null


func _clear_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(c)
	return cc


# ================================================================== title & menus
func show_title() -> void:
	_clear_overlay()
	if _game:
		_game.visible = false
	_show_page("title")


func _show_page(page: String) -> void:
	_title_page = page
	_clear_screen()
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_screen)
	match page:
		"title":
			_build_title()
		"ai":
			_build_ai_setup()
		"online":
			_build_online()
		"collection":
			_build_collection()
		"settings":
			_build_settings()
		"rules":
			_build_rules()


func _build_title() -> void:
	var sz := root.size
	var title_box := UiKit.vbox(0)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiKit.heading(Game.t("title"), 84 if not _portrait else 80)
	t.add_theme_constant_override("outline_size", 14)
	title_box.add_child(t)
	var st := UiKit.label(Game.t("subtitle"), 30, UiKit.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	st.add_theme_font_override("font", UiKit.head_font)
	title_box.add_child(st)
	# a red seal under the title, like a hanko stamp
	var seal_row := CenterContainer.new()
	var seal := Label.new()
	seal.text = "5"
	seal.add_theme_font_override("font", UiKit.head_font)
	seal.add_theme_font_size_override("font_size", 34)
	seal.add_theme_color_override("font_color", Color(1, 0.93, 0.88))
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.RED
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	seal.add_theme_stylebox_override("normal", sb)
	seal_row.add_child(seal)
	title_box.add_child(seal_row)
	_screen.add_child(title_box)
	var menu := UiKit.vbox(12)
	menu.add_child(UiKit.button(Game.t("play_ai"), func(): _show_page("ai"), true, 330))
	menu.add_child(UiKit.button(Game.t("online"), func(): _show_page("online"), false, 330))
	menu.add_child(UiKit.button(Game.t("two_players"), func(): main.start_local(), false, 330))
	menu.add_child(UiKit.button(Game.t("collection"), func(): _show_page("collection"), false, 330))
	var row := UiKit.hbox(12)
	row.add_child(UiKit.button(Game.t("settings"), func(): _show_page("settings"), false, 159))
	row.add_child(UiKit.button(Game.t("rules"), func(): _show_page("rules"), false, 159))
	menu.add_child(row)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		menu.add_child(UiKit.button(Game.t("quit"), func(): get_tree().quit(), false, 330))
	var s: Dictionary = Game.stats
	var stats := UiKit.label(Game.t("stats_line") % [s["wins"], s["losses"], s["draws"]], 18, UiKit.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER)
	menu.add_child(stats)
	_screen.add_child(menu)
	var ver := UiKit.label("v" + Game.version, 15, Color(1, 1, 1, 0.45))
	_screen.add_child(ver)
	ver.position = Vector2(14, sz.y - 30)
	await get_tree().process_frame
	if not is_instance_valid(title_box):
		return
	if _portrait:
		title_box.position = Vector2((sz.x - title_box.size.x) * 0.5, sz.y * 0.07)
		menu.position = Vector2((sz.x - menu.size.x) * 0.5, sz.y - menu.size.y - sz.y * 0.07)
	else:
		title_box.position = Vector2(sz.x * 0.06, sz.y * 0.05)
		menu.position = Vector2(sz.x * 0.06 + (title_box.size.x - menu.size.x) * 0.5, sz.y * 0.05 + title_box.size.y + 16)


func _page_panel(title: String, width := 640) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(dim)
	var p := UiKit.panel(Vector2(minf(width, root.size.x - 30), 0))
	var v := UiKit.vbox(14)
	p.add_child(v)
	v.add_child(UiKit.heading(title, 38))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, minf(root.size.y - 230, 640))
	var inner := UiKit.vbox(14)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	v.add_child(scroll)
	_screen.add_child(_center(p))
	p.set_meta("footer", v)
	inner.set_meta("panel", p)
	return inner


func _footer(inner: VBoxContainer) -> VBoxContainer:
	return (inner.get_meta("panel") as Control).get_meta("footer")


func _build_ai_setup() -> void:
	var v := _page_panel(Game.t("play_ai"), 720)
	v.add_child(UiKit.label(Game.t("opponent"), 22, UiKit.GOLD))
	var cards: Array[Button] = []
	for l in 4:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, UiKit.button_box(state, false))
		for state in ["pressed", "hover_pressed"]:
			var sb := UiKit.button_box("normal", false)
			sb.border_color = UiKit.GOLD_HI
			sb.set_border_width_all(2)
			sb.bg_color = Color(0.3, 0.22, 0.12, 0.95)
			b.add_theme_stylebox_override(state, sb)
		var h := UiKit.hbox(14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -16
		var stars := Icon.make("dots", 16.0, UiKit.GOLD_HI)
		stars.filled = l + 1
		stars.custom_minimum_size = Vector2(80, 16)
		var sc := CenterContainer.new()
		sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sc.add_child(stars)
		h.add_child(sc)
		var tv := UiKit.vbox(0)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UiKit.label(Game.level_name(l), 24, UiKit.IVORY)
		nm.add_theme_font_override("font", UiKit.head_font)
		tv.add_child(nm)
		tv.add_child(UiKit.label(Game.t(Game.LEVEL_KEYS[l] + "_d"), 16, UiKit.MUTED))
		h.add_child(tv)
		var rec := UiKit.label("%d : %d" % [Game.stats["level_wins"][l], Game.stats["level_losses"][l]], 18, UiKit.MUTED)
		rec.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(rec)
		b.add_child(h)
		b.button_pressed = l == Game.level
		cards.append(b)
		v.add_child(b)
		b.pressed.connect(func():
			Sfx.play("toggle", 0.6)
			Game.level = l
			for o in cards:
				o.set_pressed_no_signal(o == b))
	v.add_child(UiKit.label(Game.t("you_play"), 22, UiKit.GOLD))
	v.add_child(UiKit.segmented([["black", Game.t("black")], ["white", Game.t("white")], ["random", Game.t("random")]],
		Game.color_choice, func(val): Game.color_choice = val, 190))
	var f := _footer(v)
	var row := UiKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.button(Game.t("back"), func(): _show_page("title"), false, 200))
	row.add_child(UiKit.button(Game.t("start"), func():
		Game.save()
		main.start_ai(), true, 260))
	f.add_child(row)


func _build_online() -> void:
	var v := _page_panel(Game.t("online"), 640)
	var name_edit := LineEdit.new()
	name_edit.text = Game.player_name
	name_edit.placeholder_text = Game.t("guest")
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(300, 50)
	name_edit.text_changed.connect(func(tx: String): Game.player_name = tx.strip_edges())
	v.add_child(UiKit.row(Game.t("your_name"), name_edit, 200))
	var qm := UiKit.button(Game.t("quick_match"), func():
		Game.save()
		main.online_quick(), true, 300)
	qm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(qm)
	var cr := UiKit.button(Game.t("create_room"), func():
		Game.save()
		main.online_create(), false, 300)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(cr)
	var jr := UiKit.hbox(10)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = Game.t("room_code")
	_code_edit.max_length = 4
	_code_edit.custom_minimum_size = Vector2(200, 50)
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.text_changed.connect(func(tx: String):
		var up := tx.to_upper()
		if up != tx:
			var cp := _code_edit.caret_column
			_code_edit.text = up
			_code_edit.caret_column = cp)
	jr.add_child(_code_edit)
	jr.add_child(UiKit.button(Game.t("join_room"), func():
		Game.save()
		main.online_join(_code_edit.text.strip_edges().to_upper()), false, 160))
	v.add_child(jr)
	_online_status = UiKit.wrap_label(Game.t("online_tip"), 19, UiKit.MUTED)
	_online_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_online_status)
	var f := _footer(v)
	var back := UiKit.button(Game.t("back"), func():
		main.online_cancel()
		_show_page("title"), false, 220)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.add_child(back)


func set_status(text: String) -> void:
	if is_instance_valid(_online_status):
		_online_status.text = text
		_online_status.add_theme_color_override("font_color", UiKit.IVORY)


func _build_collection() -> void:
	var v := _page_panel(Game.t("collection"), 720)
	v.add_child(UiKit.label(Game.t("pieces"), 22, UiKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var cards: Array[Button] = []
	var sw := {"stones": [Color(0.1, 0.1, 0.11), Color(0.96, 0.95, 0.92)],
		"hardware": [Color(0.2, 0.21, 0.23), Color(0.93, 0.7, 0.34)],
		"marbles": [Color(0.1, 0.35, 0.8), Color(0.98, 0.7, 0.6)],
		"gems": [Color(0.45, 0.12, 0.7), Color(0.88, 0.95, 1.0)]}
	for s in Game.SETS:
		var ok := Game.is_unlocked(s)
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not ok
		b.custom_minimum_size = Vector2(320, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(state, UiKit.button_box(state, false))
		for state in ["pressed", "hover_pressed"]:
			var sb := UiKit.button_box("normal", false)
			sb.border_color = UiKit.GOLD_HI
			sb.set_border_width_all(2)
			sb.bg_color = Color(0.3, 0.22, 0.12, 0.95)
			b.add_theme_stylebox_override(state, sb)
		var h := UiKit.hbox(10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 14
		h.offset_right = -10
		var cols: Array = sw[s]
		var swc := CenterContainer.new()
		swc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := UiKit.hbox(-8)
		sh.add_child(UiKit.swatch(cols[0], Color(1, 1, 1, 0.3)))
		sh.add_child(UiKit.swatch(cols[1], Color(0, 0, 0, 0.4)))
		swc.add_child(sh)
		h.add_child(swc)
		var tv := UiKit.vbox(0)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UiKit.label(Game.t("set_" + s), 21, UiKit.IVORY if ok else UiKit.MUTED))
		if not ok:
			var lk := UiKit.label(Game.lock_text(s), 14, UiKit.MUTED)
			lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(lk)
		h.add_child(tv)
		b.add_child(h)
		b.button_pressed = s == Game.piece_set
		cards.append(b)
		grid.add_child(b)
		b.pressed.connect(func():
			Sfx.play("toggle", 0.6)
			for o in cards:
				o.set_pressed_no_signal(o == b)
			Game.piece_set = s
			Game.save()
			main.on_set_changed())
	v.add_child(grid)
	v.add_child(UiKit.label(Game.t("room"), 22, UiKit.GOLD))
	var rg := GridContainer.new()
	rg.columns = 2
	rg.add_theme_constant_override("h_separation", 10)
	rg.add_theme_constant_override("v_separation", 10)
	var rbtn: Array[Button] = []
	for r in Game.ROOMS:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = Game.t("room_" + r)
		b.custom_minimum_size = Vector2(320, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, UiKit.button_box(state, false))
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, UiKit.button_box("normal", true))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.06, 0.03))
		b.add_theme_color_override("font_hover_pressed_color", Color(0.1, 0.06, 0.03))
		b.button_pressed = r == Game.room
		rbtn.append(b)
		rg.add_child(b)
		b.pressed.connect(func():
			Sfx.play("toggle", 0.6)
			for o in rbtn:
				o.set_pressed_no_signal(o == b)
			Game.room = r
			Game.save()
			main.on_room_changed())
	v.add_child(rg)
	var f := _footer(v)
	var back := UiKit.button(Game.t("back"), func(): _show_page("title"), false, 220)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.add_child(back)


func _build_settings(in_game := false) -> void:
	var v := _page_panel(Game.t("settings"), 720)
	_settings_rows(v)
	var f := _footer(v)
	var back := UiKit.button(Game.t("back"), func():
		Game.save()
		_show_page("title"), false, 220)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.add_child(back)


func _settings_rows(v: VBoxContainer) -> void:
	v.add_child(UiKit.row(Game.t("language"), UiKit.segmented([["en", "English"], ["ru", "Русский"]], Game.lang, func(val):
		Game.lang = val
		Game.save()
		main.on_language_changed(), 150)))
	v.add_child(UiKit.row(Game.t("sound"), UiKit.slider(Game.sfx_volume, func(x: float):
		Game.sfx_volume = x
		Sfx.apply_volume())))
	v.add_child(UiKit.row(Game.t("music"), UiKit.slider(Game.music_volume, func(x: float):
		Game.music_volume = x
		Sfx.apply_volume())))
	v.add_child(UiKit.row(Game.t("quality"), UiKit.segmented([["auto", Game.t("auto")], ["low", Game.t("low")], ["high", Game.t("high")]],
		Game.quality, func(val):
			Game.quality = val
			main.on_quality_changed(), 120)))
	v.add_child(UiKit.row(Game.t("warnings"), UiKit.segmented([[true, Game.t("on")], [false, Game.t("off")]], Game.warnings, func(val):
		Game.warnings = val
		main.on_warnings_changed(), 110)))
	v.add_child(UiKit.row(Game.t("confirm_move"), UiKit.segmented([["auto", Game.t("auto")], ["on", Game.t("on")], ["off", Game.t("off")]],
		Game.confirm, func(val): Game.confirm = val, 110)))
	v.add_child(UiKit.row(Game.t("coords"), UiKit.segmented([[true, Game.t("on")], [false, Game.t("off")]], Game.coords, func(val):
		Game.coords = val
		main.on_coords_changed(), 110)))


func _build_rules() -> void:
	var v := _page_panel(Game.t("rules"), 680)
	var l := UiKit.wrap_label(Game.t("rules_text"), 21, UiKit.IVORY)
	l.custom_minimum_size = Vector2(560, 0)
	v.add_child(l)
	var f := _footer(v)
	var back := UiKit.button(Game.t("back"), func(): _show_page(_rules_return), false, 220)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.add_child(back)


var _rules_return := "title"


# ================================================================== in-game HUD
## names: {1: "...", 2: "..."}, subs: {1: "...", 2: "..."}; buttons: which are shown
func show_game(names: Dictionary, subs: Dictionary, opts: Dictionary) -> void:
	_clear_screen()
	_clear_overlay()
	_title_page = ""
	if _game:
		_game.queue_free()
	_game = Control.new()
	_game.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_game)
	root.move_child(_toast_box, -1)
	_cards.clear()
	for side in [1, 2]:
		var p := PanelContainer.new()
		var sb := UiKit.panel_box(0.8, 16)
		sb.content_margin_left = 14
		sb.content_margin_right = 16
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := UiKit.hbox(12)
		var dot := UiKit.swatch(Color(0.08, 0.08, 0.09) if side == 1 else Color(0.97, 0.96, 0.93),
			Color(1, 1, 1, 0.35) if side == 1 else Color(0, 0, 0, 0.35), 34)
		var dc := CenterContainer.new()
		dc.add_child(dot)
		h.add_child(dc)
		var tv := UiKit.vbox(0)
		var nm := UiKit.label(str(names.get(side, "")), 22, UiKit.IVORY)
		nm.add_theme_font_override("font", UiKit.bold_font)
		tv.add_child(nm)
		var sub := UiKit.label(str(subs.get(side, "")), 16, UiKit.MUTED)
		tv.add_child(sub)
		h.add_child(tv)
		var clock := UiKit.label("", 22, UiKit.GOLD_HI)
		clock.visible = false
		clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(clock)
		p.add_child(h)
		_game.add_child(p)
		_cards[side] = {"panel": p, "name": nm, "sub": sub, "dot": dot, "clock": clock, "style": sb,
			"base_sub": str(subs.get(side, ""))}
	_status = UiKit.label("", 24, UiKit.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_status.add_theme_font_override("font", UiKit.head_font)
	_status.add_theme_constant_override("outline_size", 8)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_status)
	_menu_btn = UiKit.icon_button("", func(): main.on_pause(), 62)
	var mi := Icon.make("menu", 34.0)
	mi.position = Vector2(14, 14)
	_menu_btn.add_child(mi)
	_game.add_child(_menu_btn)
	_buttons = UiKit.hbox(10)
	_undo_btn = UiKit.button(Game.t("undo"), func(): main.on_undo(), false, 120)
	_hint_btn = UiKit.button(Game.t("hint"), func(): main.on_hint(), false, 120)
	_view_btn = UiKit.button("3D", func(): main.on_toggle_view(), false, 78)
	_emote_btn = UiKit.icon_button("", func(): _toggle_emotes(), 62)
	var ci := Icon.make("chat", 34.0)
	ci.position = Vector2(14, 14)
	_emote_btn.add_child(ci)
	_undo_btn.visible = bool(opts.get("undo", false))
	_hint_btn.visible = bool(opts.get("hint", false))
	_emote_btn.visible = bool(opts.get("emotes", false))
	for b in [_emote_btn, _undo_btn, _hint_btn, _view_btn]:
		_buttons.add_child(b)
	_game.add_child(_buttons)
	_emote_row = UiKit.hbox(8)
	_emote_row.visible = false
	for k in ["gg", "wow", "hmm", "hi"]:
		_emote_row.add_child(UiKit.button(Game.t("emote_" + k), func():
			_emote_row.visible = false
			main.send_emote(k), false, 120))
	_game.add_child(_emote_row)
	_game.visible = true
	update_view_button(false)
	_layout_game()


func _toggle_emotes() -> void:
	_emote_row.visible = not _emote_row.visible


func update_view_button(top: bool) -> void:
	if is_instance_valid(_view_btn):
		_view_btn.text = "2D" if not top else "3D"


func _layout_game() -> void:
	if _cards.is_empty():
		return
	await get_tree().process_frame
	if _cards.is_empty() or not is_instance_valid(_status):
		return
	var sz := root.size
	var m := 14.0
	var c1: Control = _cards[1]["panel"]
	var c2: Control = _cards[2]["panel"]
	c1.position = Vector2(m, m)
	c2.position = Vector2(sz.x - c2.size.x - m, m)
	_status.size = Vector2(sz.x, 40)
	if _portrait:
		_status.position = Vector2(0, maxf(c1.size.y, c2.size.y) + m + 6)
	else:
		_status.position = Vector2(0, m + 8)
		var free_w := sz.x - c1.size.x - c2.size.x - 4 * m
		if free_w < 360:
			_status.position.y = maxf(c1.size.y, c2.size.y) + m + 4
	_menu_btn.position = Vector2(m, sz.y - _menu_btn.size.y - m)
	_buttons.position = Vector2(sz.x - _buttons.size.x - m, sz.y - _buttons.size.y - m)
	_emote_row.position = Vector2(sz.x - _emote_row.size.x - m, _buttons.position.y - _emote_row.size.y - 10)


## Fractions of the screen height the HUD covers (for the camera fit).
func insets() -> Vector2:
	if _portrait:
		return Vector2(0.15, 0.1)
	return Vector2(0.03, 0.03)


func set_turn(side: int, text: String, thinking := false) -> void:
	if _cards.is_empty():
		return
	for s in [1, 2]:
		var c: Dictionary = _cards[s]
		var sb: StyleBoxFlat = c["style"]
		var active: bool = s == side
		sb.border_color = UiKit.GOLD_HI if active else Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.35)
		sb.set_border_width_all(2 if active else 1)
		sb.bg_color = Color(0.2, 0.14, 0.08, 0.9) if active else Color(UiKit.INK.r, UiKit.INK.g, UiKit.INK.b, 0.7)
		(c["panel"] as Control).modulate = Color(1, 1, 1, 1.0 if active else 0.75)
		var sub: Label = c["sub"]
		sub.text = (Game.t("thinking") + "…") if (active and thinking) else str(c["base_sub"])
		sub.add_theme_color_override("font_color", UiKit.GOLD_HI if (active and thinking) else UiKit.MUTED)
	set_status_line(text)


func set_status_line(text: String, color := UiKit.IVORY) -> void:
	if is_instance_valid(_status):
		_status.text = text
		_status.add_theme_color_override("font_color", color)


func set_clock(side: int, seconds: int) -> void:
	if _cards.is_empty():
		return
	for s in [1, 2]:
		var cl: Label = _cards[s]["clock"]
		cl.visible = s == side and seconds >= 0
		if s == side and seconds >= 0:
			cl.text = "%d" % seconds
			cl.add_theme_color_override("font_color", UiKit.RED if seconds <= 10 else UiKit.GOLD_HI)


func set_buttons_enabled(undo: bool, hint: bool) -> void:
	if is_instance_valid(_undo_btn):
		_undo_btn.disabled = not undo
	if is_instance_valid(_hint_btn):
		_hint_btn.disabled = not hint


## Speech bubble with an emote next to a player's card.
func emote(side: int, text: String) -> void:
	if _cards.is_empty():
		return
	var p: Control = _cards[side]["panel"]
	var bubble := PanelContainer.new()
	var sb := UiKit.panel_box(0.95, 14)
	sb.bg_color = Color(0.97, 0.94, 0.87)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bubble.add_theme_stylebox_override("panel", sb)
	var l := UiKit.label(text, 22, Color(0.15, 0.1, 0.05))
	l.add_theme_constant_override("outline_size", 0)
	bubble.add_child(l)
	_game.add_child(bubble)
	bubble.position = p.position + Vector2(10, p.size.y + 8)
	Sfx.play("emote", 0.8)
	var tw := bubble.create_tween()
	bubble.modulate.a = 0.0
	tw.tween_property(bubble, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(bubble, "modulate:a", 0.0, 0.4)
	tw.tween_callback(bubble.queue_free)


# ================================================================== overlays
func _overlay_panel(title: String, color := UiKit.GOLD_HI, title_size := 46) -> VBoxContainer:
	_clear_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_overlay)
	root.move_child(_toast_box, -1)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var p := UiKit.panel(Vector2(minf(520, root.size.x - 30), 0))
	var v := UiKit.vbox(14)
	p.add_child(v)
	v.add_child(UiKit.heading(title, title_size, color))
	_overlay.add_child(_center(p))
	return v


func show_pause(can_resign: bool) -> void:
	var v := _overlay_panel(Game.t("settings"), UiKit.GOLD_HI, 36)
	v.add_child(UiKit.row(Game.t("sound"), UiKit.slider(Game.sfx_volume, func(x: float):
		Game.sfx_volume = x
		Sfx.apply_volume()), 150))
	v.add_child(UiKit.row(Game.t("music"), UiKit.slider(Game.music_volume, func(x: float):
		Game.music_volume = x
		Sfx.apply_volume()), 150))
	v.add_child(UiKit.row(Game.t("warnings"), UiKit.segmented([[true, Game.t("on")], [false, Game.t("off")]], Game.warnings, func(val):
		Game.warnings = val
		main.on_warnings_changed(), 100), 150))
	v.add_child(UiKit.row(Game.t("coords"), UiKit.segmented([[true, Game.t("on")], [false, Game.t("off")]], Game.coords, func(val):
		Game.coords = val
		main.on_coords_changed(), 100), 150))
	var b := UiKit.button(Game.t("resume"), func():
		Game.save()
		main.on_resume(), true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	if can_resign:
		var r := UiKit.button(Game.t("resign"), func(): main.on_resign())
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(r)
	var m := UiKit.button(Game.t("menu"), func():
		Game.save()
		main.to_title())
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(m)


func hide_overlay() -> void:
	_clear_overlay()


## result: win | loss | draw | side_black | side_white (local games)
func show_over(result: String, sub: String, stats: Dictionary, rematch_label: String) -> void:
	var title := Game.t("draw")
	var col := UiKit.IVORY
	match result:
		"win":
			title = Game.t("victory")
			col = UiKit.GOLD_HI
		"loss":
			title = Game.t("defeat")
			col = Color(0.85, 0.55, 0.5)
		"black":
			title = Game.t("wins_side") % Game.t("black_side").to_upper()
			col = UiKit.GOLD_HI
		"white":
			title = Game.t("wins_side") % Game.t("white_side").to_upper()
			col = UiKit.GOLD_HI
	var v := _overlay_panel(title, col, 54)
	(_overlay.get_child(0) as ColorRect).color = Color(0, 0, 0, 0.15)
	var s := UiKit.label(sub, 22, UiKit.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)
	var st := UiKit.hbox(30)
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in stats:
		var c := UiKit.vbox(0)
		c.add_child(UiKit.label(str(stats[k]), 30, UiKit.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER))
		c.add_child(UiKit.label(k, 16, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		st.add_child(c)
	v.add_child(st)
	var b := UiKit.button(rematch_label, func(): main.on_play_again(), true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = "again"
	v.add_child(b)
	var m := UiKit.button(Game.t("menu"), func(): main.to_title())
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	# slide in
	var pn: Control = (_overlay.get_child(1) as CenterContainer).get_child(0)
	pn.modulate.a = 0.0
	var tw := pn.create_tween()
	tw.tween_property(pn, "modulate:a", 1.0, 0.35)


func set_again_text(text: String, enabled := true) -> void:
	if _overlay == null:
		return
	var b := _overlay.find_child("again", true, false) as Button
	if b:
		b.text = text
		b.disabled = not enabled


func toast(text: String, color := UiKit.IVORY, time := 2.2) -> void:
	var p := PanelContainer.new()
	var sb := UiKit.panel_box(0.9, 14)
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label(text, 22, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	p.add_child(l)
	_toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(time)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func relabel() -> void:
	if _game and _game.visible:
		if is_instance_valid(_undo_btn):
			_undo_btn.text = Game.t("undo")
			_hint_btn.text = Game.t("hint")
	elif _title_page != "":
		_show_page(_title_page)
