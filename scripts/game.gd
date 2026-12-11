extends Node
## Autoload "Game": settings, strings (EN/RU), stats, unlocks, command-line flags.

const SAVE_PATH := "user://settings.cfg"
var version := str(ProjectSettings.get_setting("application/config/version", ""))

const SETS := ["stones", "hardware", "marbles", "gems"]
const ROOMS := ["tea_day", "tea_evening", "tea_night", "workshop"]
const LEVEL_KEYS := ["lvl_novice", "lvl_amateur", "lvl_master", "lvl_grand"]
## How a piece set is unlocked: wins needed (any opponent) or a win against level >= n
const UNLOCK := {"marbles": {"wins": 3}, "gems": {"beat": 2}}

var lang := "en"
var sfx_volume := 0.8
var music_volume := 0.5
var quality := "auto"          # auto | low | high
var level := 1                 # 0..3
var color_choice := "black"    # black | white | random
var piece_set := "stones"
var room := "tea_day"
var warnings := true           # show the opponent's threats on the board
var confirm := "auto"          # auto (touch only) | on | off
var coords := false
var player_name := ""
var stats := {"wins": 0, "losses": 0, "draws": 0, "games": 0, "online_wins": 0, "online_games": 0,
	"best_level": -1, "level_wins": [0, 0, 0, 0], "level_losses": [0, 0, 0, 0], "fastest": 0}
var unlocked := {"stones": true, "hardware": true}

var flags := {}

const STRINGS := {
	"title": ["GOMOKU", "ГОМОКУ"],
	"subtitle": ["Five in a row", "Пять в ряд"],
	"play_ai": ["Play vs AI", "Играть с ИИ"],
	"two_players": ["Two players", "Вдвоём"],
	"online": ["Online", "Онлайн"],
	"collection": ["Pieces & rooms", "Фишки и комнаты"],
	"settings": ["Settings", "Настройки"],
	"quit": ["Quit", "Выход"],
	"back": ["Back", "Назад"],
	"start": ["Start", "Начать"],
	"opponent": ["Opponent", "Соперник"],
	"lvl_novice": ["Novice", "Новичок"],
	"lvl_amateur": ["Amateur", "Любитель"],
	"lvl_master": ["Master", "Мастер"],
	"lvl_grand": ["Grandmaster", "Гроссмейстер"],
	"lvl_novice_d": ["Learns the rules with you. Misses threats.", "Учится вместе с вами. Пропускает угрозы."],
	"lvl_amateur_d": ["Plays sensibly, sees short tactics.", "Играет разумно, видит короткую тактику."],
	"lvl_master_d": ["Deep search, finds forced wins by fours.", "Глубокий расчёт, находит форсированные победы."],
	"lvl_grand_d": ["Thinks longest and defends every trap. Good luck.", "Думает дольше всех и чует любые ловушки. Удачи."],
	"you_play": ["You play", "Вы играете"],
	"black": ["Black (first)", "Чёрными (первый ход)"],
	"white": ["White", "Белыми"],
	"random": ["Random", "Случайно"],
	"pieces": ["Pieces", "Фишки"],
	"room": ["Room", "Комната"],
	"set_stones": ["Stones", "Камни"],
	"set_hardware": ["Nuts & bolts", "Гайки и болты"],
	"set_marbles": ["Glass marbles", "Стеклянные шарики"],
	"set_gems": ["Gems", "Самоцветы"],
	"room_tea_day": ["Tea house · day", "Чайный домик · день"],
	"room_tea_evening": ["Tea house · evening", "Чайный домик · вечер"],
	"room_tea_night": ["Tea house · night", "Чайный домик · ночь"],
	"room_workshop": ["Workshop", "Мастерская"],
	"locked_wins": ["Win %d games to unlock", "Победите %d раз(а), чтобы открыть"],
	"locked_beat": ["Beat the Master to unlock", "Победите Мастера, чтобы открыть"],
	"unlocked_new": ["New pieces unlocked: %s!", "Открыты новые фишки: %s!"],
	"language": ["Language", "Язык"],
	"sound": ["Sound", "Звук"],
	"music": ["Music", "Музыка"],
	"quality": ["Graphics", "Графика"],
	"auto": ["Auto", "Авто"],
	"low": ["Fast", "Быстро"],
	"high": ["Beautiful", "Красиво"],
	"warnings": ["Show threats", "Подсвечивать угрозы"],
	"confirm_move": ["Tap twice to place", "Ставить двойным касанием"],
	"coords": ["Board coordinates", "Координаты доски"],
	"on": ["On", "Вкл"],
	"off": ["Off", "Выкл"],
	"your_turn": ["Your move", "Ваш ход"],
	"their_turn": ["%s is thinking…", "%s думает…"],
	"turn_of": ["%s to move", "Ходят %s"],
	"black_side": ["Black", "Чёрные"],
	"white_side": ["White", "Белые"],
	"you": ["You", "Вы"],
	"victory": ["VICTORY", "ПОБЕДА"],
	"defeat": ["DEFEAT", "ПОРАЖЕНИЕ"],
	"draw": ["DRAW", "НИЧЬЯ"],
	"wins_side": ["%s WINS", "%s ПОБЕДИЛИ"],
	"victory_sub": ["Five in a row!", "Пять в ряд!"],
	"defeat_sub": ["Your opponent made five.", "Соперник собрал пятёрку."],
	"draw_sub": ["The board is full.", "Доска заполнена."],
	"moves": ["Moves", "Ходов"],
	"time_s": ["Time", "Время"],
	"play_again": ["Play again", "Ещё партию"],
	"menu": ["Main menu", "Главное меню"],
	"resume": ["Resume", "Продолжить"],
	"resign": ["Resign", "Сдаться"],
	"undo": ["Undo", "Отменить"],
	"hint": ["Hint", "Подсказка"],
	"tap_again": ["Tap again to place", "Коснитесь ещё раз, чтобы поставить"],
	"must_block": ["Block the four!", "Закройте четвёрку!"],
	"open_three": ["Watch out: open three", "Осторожно: открытая тройка"],
	"quick_match": ["Quick match", "Быстрая игра"],
	"create_room": ["Create room", "Создать комнату"],
	"join_room": ["Join", "Войти"],
	"room_code": ["Room code", "Код комнаты"],
	"your_name": ["Your name", "Ваше имя"],
	"searching": ["Searching for an opponent…", "Ищем соперника…"],
	"room_wait": ["Room %s — send the code to a friend", "Комната %s — отправьте код другу"],
	"connecting": ["Connecting…", "Подключение…"],
	"offline": ["No connection to the server", "Нет связи с сервером"],
	"opponent_found": ["Opponent: %s", "Соперник: %s"],
	"opponent_left": ["Your opponent left the game", "Соперник покинул игру"],
	"room_full": ["That room is full", "Комната заполнена"],
	"rematch": ["Rematch", "Реванш"],
	"rematch_wait": ["Rematch requested…", "Реванш запрошен…"],
	"rematch_offer": ["%s wants a rematch", "%s предлагает реванш"],
	"cancel": ["Cancel", "Отмена"],
	"time_out": ["Time is up", "Время вышло"],
	"resigned": ["%s resigned", "%s сдался"],
	"stats_line": ["Wins %d  •  Losses %d  •  Draws %d", "Победы %d  •  Поражения %d  •  Ничьи %d"],
	"record": ["Record vs AI", "Против ИИ"],
	"hint_none": ["No hint right now", "Подсказки нет"],
	"thinking": ["thinking", "думает"],
	"online_tip": ["Online games use a 60-second move clock.", "В онлайне на ход даётся 60 секунд."],
	"rules": ["How to play", "Правила"],
	"rules_text": ["Players take turns placing pieces on the intersections. Black moves first. The first to line up five or more in a row — horizontally, vertically or diagonally — wins.\n\nA four with both ends open cannot be stopped; an open three must be answered at once. Build two threats at the same time to win.",
		"Игроки по очереди ставят фишки на пересечения линий. Первыми ходят чёрные. Побеждает тот, кто первым выстроит пять или больше в ряд — по горизонтали, вертикали или диагонали.\n\nЧетвёрку, открытую с двух сторон, уже не остановить, а на открытую тройку нужно отвечать сразу. Создайте две угрозы одним ходом — и победа ваша."],
	"emote_gg": ["Good game!", "Хорошая игра!"],
	"emote_wow": ["Wow!", "Ого!"],
	"emote_hmm": ["Hmm…", "Хм…"],
	"emote_hi": ["Hello!", "Привет!"],
	"guest": ["Guest", "Гость"],
	"ai_name": ["AI", "ИИ"],
	"move_n": ["Move %d", "Ход %d"],
}


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		var a := arg.trim_prefix("--")
		if "=" in a:
			flags[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			flags[a] = true
	_load()
	if flags.has("lang"):
		lang = str(flags["lang"])
	if lang == "":
		lang = "ru" if OS.get_locale_language() in ["ru", "uk", "be", "kk"] else "en"
	if flags.has("room"):
		room = str(flags["room"])
	if flags.has("set"):
		piece_set = str(flags["set"])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func t(key: String) -> String:
	var row: Array = STRINGS.get(key, [key, key])
	return row[1] if lang == "ru" else row[0]


func flag(name: String) -> bool:
	return flags.has(name)


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or flags.has("touch")


func is_low_quality() -> bool:
	if quality == "low":
		return true
	if quality == "high":
		return false
	return OS.has_feature("web") or OS.has_feature("mobile")


func level_name(l: int) -> String:
	return t(LEVEL_KEYS[clampi(l, 0, 3)])


func is_unlocked(set_name: String) -> bool:
	return unlocked.get(set_name, false) or flags.has("unlock_all")


func lock_text(set_name: String) -> String:
	var u: Dictionary = UNLOCK.get(set_name, {})
	if u.has("wins"):
		return t("locked_wins") % int(u["wins"])
	return t("locked_beat")


## Record a finished game; returns the names of newly unlocked sets.
func record(result: String, vs_level: int, online: bool, seconds: int) -> Array[String]:
	stats["games"] += 1
	if online:
		stats["online_games"] += 1
	match result:
		"win":
			stats["wins"] += 1
			if online:
				stats["online_wins"] += 1
			if vs_level >= 0:
				stats["level_wins"][vs_level] += 1
				stats["best_level"] = maxi(int(stats["best_level"]), vs_level)
				if int(stats["fastest"]) == 0 or seconds < int(stats["fastest"]):
					stats["fastest"] = seconds
		"loss":
			stats["losses"] += 1
			if vs_level >= 0:
				stats["level_losses"][vs_level] += 1
		_:
			stats["draws"] += 1
	var fresh: Array[String] = []
	for s in UNLOCK:
		if unlocked.get(s, false):
			continue
		var u: Dictionary = UNLOCK[s]
		var ok := false
		if u.has("wins") and int(stats["wins"]) >= int(u["wins"]):
			ok = true
		if u.has("beat") and int(stats["best_level"]) >= int(u["beat"]):
			ok = true
		if ok:
			unlocked[s] = true
			fresh.append(s)
	save()
	return fresh


func _load() -> void:
	var c := ConfigFile.new()
	lang = ""
	if c.load(SAVE_PATH) != OK:
		return
	lang = str(c.get_value("s", "lang", ""))
	sfx_volume = float(c.get_value("s", "sfx", sfx_volume))
	music_volume = float(c.get_value("s", "music", music_volume))
	quality = str(c.get_value("s", "quality", quality))
	level = int(c.get_value("s", "level", level))
	color_choice = str(c.get_value("s", "color", color_choice))
	piece_set = str(c.get_value("s", "set", piece_set))
	room = str(c.get_value("s", "room", room))
	warnings = bool(c.get_value("s", "warnings", warnings))
	confirm = str(c.get_value("s", "confirm", confirm))
	coords = bool(c.get_value("s", "coords", coords))
	player_name = str(c.get_value("s", "name", ""))
	var st: Variant = c.get_value("s", "stats", stats)
	if st is Dictionary:
		for k in st:
			stats[k] = st[k]
	var un: Variant = c.get_value("s", "unlocked", unlocked)
	if un is Dictionary:
		for k in un:
			unlocked[k] = un[k]
	if not piece_set in SETS:
		piece_set = "stones"
	if not room in ROOMS:
		room = "tea_day"


func save() -> void:
	if flags.has("autotest"):
		return  # tests never touch the player's settings and stats
	var c := ConfigFile.new()
	c.set_value("s", "lang", lang)
	c.set_value("s", "sfx", sfx_volume)
	c.set_value("s", "music", music_volume)
	c.set_value("s", "quality", quality)
	c.set_value("s", "level", level)
	c.set_value("s", "color", color_choice)
	c.set_value("s", "set", piece_set)
	c.set_value("s", "room", room)
	c.set_value("s", "warnings", warnings)
	c.set_value("s", "confirm", confirm)
	c.set_value("s", "coords", coords)
	c.set_value("s", "name", player_name)
	c.set_value("s", "stats", stats)
	c.set_value("s", "unlocked", unlocked)
	c.save(SAVE_PATH)
