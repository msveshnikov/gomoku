extends Node
## Autoload "Sfx": one-shot sounds (CC0, Kenney packs — see assets/CREDITS.md) and music.
## Music: drop tracks into assets/music/ named menu_*.ogg|mp3 (title, menus) and game_*.ogg|mp3
## (during play). They are discovered at start-up; game tracks play as a shuffled playlist and
## switching between menu and game crossfades. No tracks = silence, nothing breaks.

const ONE_SHOTS := ["victory", "defeat", "draw", "alert", "unlock", "click", "hover", "back", "toggle", "error",
	"confirm", "found", "emote", "tick", "soft", "undo"]
const VARIANTS := ["wood", "glass", "metal", "plate"]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _kind := "menu"
var _tracks := {"menu": [], "game": []}
var _order: Array = []
var _fade: Tween
var _unlocked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ONE_SHOTS:
		var s: AudioStream = load("res://assets/audio/%s.ogg" % n)
		if s:
			_streams[n] = [s]
	for v in VARIANTS:
		var arr := []
		for i in 5:
			var s: AudioStream = load("res://assets/audio/%s_%d.ogg" % [v, i])
			if s:
				arr.append(s)
		_streams[v] = arr
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_music_b)
	for p in [_music, _music_b]:
		p.finished.connect(_on_music_finished.bind(p))
	_scan_music()
	apply_volume()
	if not OS.has_feature("web"):
		start_music()


func _scan_music() -> void:
	var d := DirAccess.open("res://assets/music")
	if d == null:
		return
	for f in d.get_files():
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if not (name.ends_with(".ogg") or name.ends_with(".mp3")):
			continue
		var path := "res://assets/music/" + name
		if name.begins_with("menu") and not _tracks["menu"].has(path):
			_tracks["menu"].append(path)
		elif name.begins_with("game") and not _tracks["game"].has(path):
			_tracks["game"].append(path)
	# with only one kind present, use it everywhere
	if _tracks["menu"].is_empty():
		_tracks["menu"] = _tracks["game"].duplicate()
	if _tracks["game"].is_empty():
		_tracks["game"] = _tracks["menu"].duplicate()


## Web browsers only allow audio after the first user gesture.
func _input(event: InputEvent) -> void:
	if not _unlocked and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		_unlocked = true
		start_music()


func start_music() -> void:
	if Game.flag("autotest") or Game.flag("mute"):
		return
	if not _music.playing and not _music_b.playing:
		_start_track(_music, _next_track(), 0.0)


func apply_volume() -> void:
	if _fade == null or not _fade.is_running():
		for p in [_music, _music_b]:
			if p.playing:
				p.volume_db = _music_db()
	_music.stream_paused = Game.music_volume <= 0.01
	_music_b.stream_paused = Game.music_volume <= 0.01


func _music_db() -> float:
	return linear_to_db(maxf(Game.music_volume, 0.0001) * 0.8)


func _next_track() -> String:
	var list: Array = _tracks[_kind]
	if list.is_empty():
		return ""
	if _order.is_empty():
		_order = list.duplicate()
		_order.shuffle()
	return _order.pop_back()


## "menu" or "game": crossfade to that kind of music.
func music(kind: String) -> void:
	if kind == _kind and (_music.playing or _music_b.playing):
		return
	_kind = kind
	_order.clear()
	if Game.flag("autotest") or Game.flag("mute") or (OS.has_feature("web") and not _unlocked):
		return
	var old := _music if _music.playing else _music_b
	var new := _music_b if old == _music else _music
	_start_track(new, _next_track(), 1.8, old)


func _start_track(p: AudioStreamPlayer, path: String, fade: float, old: AudioStreamPlayer = null) -> void:
	if path == "":
		return
	var st: AudioStream = load(path)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = false
	p.stream = st
	p.volume_db = -40.0 if fade > 0.0 else _music_db()
	p.play()
	if fade > 0.0:
		if _fade:
			_fade.kill()
		_fade = create_tween().set_parallel(true)
		_fade.tween_property(p, "volume_db", _music_db(), fade)
		if old and old.playing:
			_fade.tween_property(old, "volume_db", -40.0, fade)
			_fade.chain().tween_callback(old.stop)


func _on_music_finished(p: AudioStreamPlayer) -> void:
	_start_track(p, _next_track(), 0.0)


func play(name: String, volume := 1.0, pitch := 1.0) -> void:
	var arr: Array = _streams.get(name, [])
	if arr.is_empty() or Game.sfx_volume <= 0.01:
		return
	for p in _pool:
		if not p.playing:
			p.stream = arr.pick_random()
			p.volume_db = linear_to_db(volume * Game.sfx_volume)
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.play()
			return


## Placement sound of a piece set on its board material.
func place(set_name: String, volume := 1.0) -> void:
	match set_name:
		"stones":
			play("wood", volume * 1.1, 1.15)
		"hardware":
			play("metal", volume * 0.9, 1.05)
		"marbles", "gems":
			play("glass", volume * 0.8, 1.1)
		_:
			play("wood", volume)
