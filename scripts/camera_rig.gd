class_name CameraRig
extends Camera3D
## Camera around a target: yaw / pitch / distance, smoothly tweened. Two modes:
##  * preset: glide to a position + target (title shots of the room), optional slow orbit
##  * board: look at the board from the player's side, distance fitted to the viewport so the
##    whole board is visible in landscape and portrait; the player may orbit (right drag / two
##    fingers), zoom (wheel / pinch) and switch between the 3D view and a top-down view.

var target := Vector3.ZERO
var yaw := 0.0
var pitch := deg_to_rad(55.0)
var dist := 40.0
var user_yaw := 0.0
var user_pitch := 0.0
var user_zoom := 1.0
var auto_orbit := 0.0          # rad/s for the title screen
var orbit_enabled := false
var top_view := false
var board_mode := false
var board_center := Vector3.ZERO
var board_half := 8.6
var inset_top := 0.0           # fraction of the screen height covered by HUD at the top / bottom
var inset_bottom := 0.0
var _tween: Tween
var _shake := 0.0
var _dragging := false
var _touches := {}
var _pinch_d := 0.0


func _ready() -> void:
	fov = 42.0
	near = 0.5
	far = 1200.0
	get_viewport().size_changed.connect(_on_resize)


func _on_resize() -> void:
	if board_mode:
		view_board(0.35, false)


func _tween_to(t: Vector3, y: float, p: float, d: float, time: float) -> void:
	if _tween:
		_tween.kill()
	# shortest way round for yaw
	while y - yaw > PI:
		y -= TAU
	while yaw - y > PI:
		y += TAU
	if time <= 0.0:
		target = t
		yaw = y
		pitch = p
		dist = d
		_apply()
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "target", t, time)
	_tween.tween_property(self, "yaw", y, time)
	_tween.tween_property(self, "pitch", p, time)
	_tween.tween_property(self, "dist", d, time)


## Glide to a camera position looking at a target (title shots).
func go(pos: Vector3, tgt: Vector3, time := 1.6) -> void:
	board_mode = false
	var off := pos - tgt
	var d := off.length()
	var y := atan2(off.x, off.z)
	var p := asin(clampf(off.y / maxf(d, 0.001), -1.0, 1.0))
	user_yaw = 0.0
	user_pitch = 0.0
	user_zoom = 1.0
	_tween_to(tgt, y, p, d, time)


func go_preset(p: Dictionary, time := 1.6) -> void:
	go(Vector3(p["pos"][0], p["pos"][1], p["pos"][2]), Vector3(p["target"][0], p["target"][1], p["target"][2]), time)


## Look at the board from the player's side (+Z), fitted to the viewport.
func view_board(time := 1.2, reset_user := true) -> void:
	board_mode = true
	auto_orbit = 0.0
	if reset_user:
		user_yaw = 0.0
		user_pitch = 0.0
		user_zoom = 1.0
	var p := deg_to_rad(86.0 if top_view else 56.0)
	var d := fit_distance(p)
	# move the look-at point a little towards the player so the far edge isn't cramped
	var t := board_center + Vector3(0, 0, 0.6 if not top_view else 0.0)
	_tween_to(t, 0.0, p, d, time)


func fit_distance(p: float) -> float:
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	var vfov := deg_to_rad(fov)
	var usable := clampf(1.0 - inset_top - inset_bottom, 0.5, 1.0)
	var hfov := 2.0 * atan(tan(vfov * 0.5) * aspect)
	var r := board_half + 0.6
	# width: the near edge is the widest (perspective); depth: the board's projected height
	var d_w := r / tan(hfov * 0.5) * 1.06 + r * cos(p) * 0.6
	var d_h := (r * sin(p) + 1.2 * cos(p)) / tan(vfov * 0.5 * usable) * 1.08 + r * cos(p) * 0.5
	return maxf(d_w, d_h)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if auto_orbit != 0.0 and (_tween == null or not _tween.is_running()):
		yaw += auto_orbit * delta
	_shake = move_toward(_shake, 0.0, delta * 2.0)
	_apply()


func _apply() -> void:
	var y := yaw + user_yaw
	var p := clampf(pitch + user_pitch, deg_to_rad(18.0), deg_to_rad(88.5))
	var d := dist * user_zoom
	var off := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * d
	var pos := target + off
	if _shake > 0.0:
		pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.25
	global_position = pos
	var up := Vector3.UP if p < deg_to_rad(88.9) else Vector3(-sin(y), 0, -cos(y))
	look_at(target, up)


func toggle_top_view() -> void:
	top_view = not top_view
	view_board(0.7)


func _unhandled_input(event: InputEvent) -> void:
	if not orbit_enabled:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			user_zoom = clampf(user_zoom * 0.92, 0.55, 1.35)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			user_zoom = clampf(user_zoom * 1.08, 0.55, 1.35)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		_orbit((event as InputEventMouseMotion).relative)
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		_pinch_d = 0.0
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch_d > 0.0:
				user_zoom = clampf(user_zoom * _pinch_d / maxf(d, 1.0), 0.55, 1.35)
			_pinch_d = d
			_orbit(sd.relative * 0.5)


func two_finger() -> bool:
	return _touches.size() >= 2


func _orbit(rel: Vector2) -> void:
	user_yaw = clampf(user_yaw - rel.x * 0.005, -0.9, 0.9)
	user_pitch = clampf(user_pitch + rel.y * 0.004, -0.6, 0.6)


func reset_user_view() -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "user_yaw", 0.0, 0.5)
	tw.tween_property(self, "user_pitch", 0.0, 0.5)
	tw.tween_property(self, "user_zoom", 1.0, 0.5)


## Ray from a screen point onto the horizontal plane y = h.
func plane_point(screen: Vector2, h: float) -> Variant:
	var o := project_ray_origin(screen)
	var d := project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return null
	var t := (h - o.y) / d.y
	if t < 0:
		return null
	return o + d * t
