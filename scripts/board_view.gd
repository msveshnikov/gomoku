class_name BoardView
extends Node3D
## Everything on the board surface: pieces (flying in from the bowls), contact shadows, bowl heaps,
## hover ghost, last-move marker, hint, threat marks, the winning line and coordinates.

const N := 15
const BLACK := 1
const WHITE := 2
const GOLD := Color(1.0, 0.78, 0.35)

var world: World
var set_name := "stones"
var pieces := {}               # Vector2i -> Node3D
var colors := {}               # Vector2i -> int
var heaps: Array[Node] = []
var player_color := BLACK      # whose bowl is on the player's side
var _ghost: Node3D
var _ghost_cell := Vector2i(-1, -1)
var _last: MeshInstance3D
var _hint: MeshInstance3D
var _armed: MeshInstance3D
var _threats: Array[MeshInstance3D] = []
var _win_nodes: Array[Node] = []
var _labels: Node3D
var _flying := 0


func setup(w: World) -> void:
	world = w
	_last = Fx.ring(GOLD, 1.5, 0.72, 0.9, 0.0, 0.25)
	_last.visible = false
	add_child(_last)
	_hint = Fx.ring(Color(0.35, 1.0, 0.85, 1.0), 1.6, 0.5, 0.9, 0.35, 0.8)
	_hint.visible = false
	add_child(_hint)
	_armed = Fx.ring(Color(1.0, 0.9, 0.6, 1.0), 1.4, 0.6, 0.9, 0.15, 0.6)
	_armed.visible = false
	add_child(_armed)


func top_y() -> float:
	return world.board_center.y


func cell_pos(c: Vector2i) -> Vector3:
	return world.board_center + Vector3(c.x - 7, 0, c.y - 7)


## Nearest intersection to a point on the board plane, or (-1, -1).
func cell_at(p: Vector3) -> Vector2i:
	var l := p - world.board_center
	var c := Vector2i(roundi(l.x + 7), roundi(l.z + 7))
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return Vector2i(-1, -1)
	if Vector2(l.x + 7 - c.x, l.z + 7 - c.y).length() > 0.55:
		return Vector2i(-1, -1)
	return c


func is_busy() -> bool:
	return _flying > 0


# ------------------------------------------------------------------ bowls
func bowl_for(color: int) -> Node3D:
	return world.bowl_player if color == player_color else world.bowl_opponent


func fill_bowls() -> void:
	for h in heaps:
		if is_instance_valid(h):
			h.queue_free()
	heaps.clear()
	for color in [BLACK, WHITE]:
		var bowl := bowl_for(color)
		if bowl == null:
			continue
		var f := world.bowl_fill(bowl)
		var count := 34 if set_name != "hardware" else 26
		var hp := Pieces.heap(set_name, color, float(f["radius"]) * 0.82, float(f["height"]) * 0.5, count)
		(f["node"] as Node3D).add_child(hp)
		heaps.append(hp)


func _bowl_top(color: int) -> Vector3:
	var bowl := bowl_for(color)
	if bowl == null:
		return world.board_center + Vector3(10, 4, 0)
	var f := world.bowl_fill(bowl)
	return (f["pos"] as Vector3) + Vector3(0, float(f["height"]) * 0.5, 0)


# ------------------------------------------------------------------ pieces
func place(c: Vector2i, color: int, animate := true) -> void:
	if pieces.has(c):
		return
	var p := Pieces.make(set_name, color)
	var blob := Fx.blob(1.2, 0.5 if set_name != "marbles" else 0.6)
	blob.position = Vector3(0, 0.012, 0)
	p.add_child(blob)
	add_child(p)
	pieces[c] = p
	colors[c] = color
	var dst := cell_pos(c)
	if not animate:
		p.global_position = dst
		return
	_flying += 1
	var src := _bowl_top(color)
	p.global_position = src
	blob.visible = false
	var h := 4.0 + src.distance_to(dst) * 0.18
	var spin := randf_range(-1.5, 1.5)
	var r0 := p.rotation.y
	var dur := 0.42
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(p):
			return
		var e := t * t * (3.0 - 2.0 * t)
		p.global_position = src.lerp(dst, e) + Vector3(0, sin(PI * t) * h, 0)
		p.rotation.y = r0 + spin * (1.0 - t)
		p.rotation.x = sin(PI * t) * 0.5, 0.0, 1.0, dur)
	await tw.finished
	_flying -= 1
	if not is_instance_valid(p):
		return
	blob.visible = true
	p.global_position = dst
	p.rotation.x = 0.0
	_land_fx(p, dst, color)


func _land_fx(p: Node3D, dst: Vector3, color: int) -> void:
	Sfx.place(set_name)
	var col := Color(0.85, 0.75, 0.55) if not world.steel else Color(0.75, 0.78, 0.82)
	Fx.dust(self, dst, col)
	Fx.ripple(self, dst, GOLD if color == BLACK else Color(1, 1, 1))
	match set_name:
		"hardware":
			if world.steel:
				Fx.sparks(self, dst)
			# nuts spin down as if screwed in, bolts wobble
			var tw := create_tween()
			if color == WHITE:
				tw.tween_property(p, "rotation:y", p.rotation.y + PI * 0.66, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			else:
				tw.tween_property(p, "rotation:z", 0.12, 0.07)
				tw.tween_property(p, "rotation:z", -0.07, 0.09)
				tw.tween_property(p, "rotation:z", 0.0, 0.1)
		"gems":
			Fx.sparkle(self, dst + Vector3(0, 0.5, 0), Color(0.9, 0.7, 1.0) if color == BLACK else Color(0.85, 0.95, 1.0))
		_:
			var tw := create_tween()
			tw.tween_property(p, "scale", Vector3(1.1, 0.82, 1.1), 0.06)
			tw.tween_property(p, "scale", Vector3(0.97, 1.05, 0.97), 0.08)
			tw.tween_property(p, "scale", Vector3.ONE, 0.1)


## Take a piece off the board (undo): it flies back to its bowl.
func remove(c: Vector2i, animate := true) -> void:
	if not pieces.has(c):
		return
	var p: Node3D = pieces[c]
	var color: int = colors[c]
	pieces.erase(c)
	colors.erase(c)
	if not animate:
		p.queue_free()
		return
	var src := p.global_position
	var dst := _bowl_top(color)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(p):
			p.global_position = src.lerp(dst, t) + Vector3(0, sin(PI * t) * 4.0, 0), 0.0, 1.0, 0.35)
	tw.tween_callback(p.queue_free)
	Sfx.play("undo", 0.6)


## Sweep the board: pieces fly back into the bowls.
func clear_all(animate := true) -> void:
	clear_marks()
	var i := 0
	for c in pieces.keys():
		var p: Node3D = pieces[c]
		if not animate:
			p.queue_free()
			continue
		var dst := _bowl_top(colors[c])
		var src := p.global_position
		var tw := create_tween()
		tw.tween_interval(i * 0.012)
		tw.tween_method(func(t: float):
			if is_instance_valid(p):
				p.global_position = src.lerp(dst, t) + Vector3(0, sin(PI * t) * 5.0, 0)
				p.scale = Vector3.ONE * (1.0 - t * 0.4), 0.0, 1.0, 0.4)
		tw.tween_callback(p.queue_free)
		i += 1
	pieces.clear()
	colors.clear()
	if animate and i > 0:
		Sfx.play("soft", 0.5)


## Swap every piece (and the bowl heaps) to another set in place.
func change_set(new_set: String) -> void:
	set_name = new_set
	var old := pieces.duplicate()
	pieces.clear()
	for c in old:
		(old[c] as Node).queue_free()
		var col: int = colors[c]
		colors.erase(c)
		place(c, col, false)
	fill_bowls()
	if _ghost:
		_ghost.queue_free()
		_ghost = null


## After the World switched rooms: move pieces and markers onto the new board, refill the new bowls.
func relayout() -> void:
	for c in pieces:
		var p: Node3D = pieces[c]
		if is_instance_valid(p):
			p.global_position = cell_pos(c)
	if _last.visible:
		_last.visible = false
	_hint.visible = false
	_armed.visible = false
	hover(Vector2i(-1, -1), 0)
	show_threats([], [])
	for n in _win_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_win_nodes.clear()
	fill_bowls()
	show_coords(_labels != null)


# ------------------------------------------------------------------ markers
func clear_marks() -> void:
	_last.visible = false
	_hint.visible = false
	_armed.visible = false
	hover(Vector2i(-1, -1), 0)
	show_threats([], [])
	for n in _win_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_win_nodes.clear()


func set_last(c: Vector2i) -> void:
	if c.x < 0:
		_last.visible = false
		return
	_last.visible = true
	_last.global_position = cell_pos(c) + Vector3(0, 0.02, 0)


func show_hint(c: Vector2i) -> void:
	if c.x < 0:
		_hint.visible = false
		return
	_hint.visible = true
	_hint.global_position = cell_pos(c) + Vector3(0, 0.03, 0)
	Fx.sparkle(self, cell_pos(c) + Vector3(0, 0.3, 0), Color(0.5, 1.0, 0.9), 12, 0.4)


func show_armed(c: Vector2i) -> void:
	_armed.visible = c.x >= 0
	if c.x >= 0:
		_armed.global_position = cell_pos(c) + Vector3(0, 0.025, 0)


## Hover ghost (translucent piece) for mouse users.
func hover(c: Vector2i, color: int) -> void:
	if c == _ghost_cell and _ghost and _ghost.visible:
		return
	_ghost_cell = c
	if c.x < 0 or pieces.has(c) or color == 0:
		if _ghost:
			_ghost.visible = false
		return
	if _ghost == null or int(_ghost.get_meta("color", 0)) != color:
		if _ghost:
			_ghost.queue_free()
		_ghost = Node3D.new()
		var part := Pieces.main_part(set_name, color)
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = Pieces.material("ghost_b" if color == BLACK else "ghost_w")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghost.add_child(mi)
		_ghost.set_meta("color", color)
		add_child(_ghost)
	_ghost.visible = true
	_ghost.global_position = cell_pos(c)


## Red marks: points where the opponent completes five; amber: where they make an open four.
func show_threats(red: Array, amber: Array) -> void:
	var need := red.size() + amber.size()
	while _threats.size() < need:
		var r := Fx.ring(Color(1, 0.3, 0.2, 1), 1.3, 0.0, 0.75, 0.55, 0.7)
		add_child(r)
		_threats.append(r)
	var i := 0
	for list in [red, amber]:
		for c in list:
			var r := _threats[i]
			r.visible = true
			r.global_position = cell_pos(c) + Vector3(0, 0.015, 0)
			var col := Color(1.0, 0.25, 0.18, 0.95) if list == red else Color(1.0, 0.65, 0.15, 0.7)
			(r.material_override as ShaderMaterial).set_shader_parameter("color", col)
			i += 1
	for k in range(i, _threats.size()):
		_threats[k].visible = false


## The winning five: a glowing beam through them, rings, and a little hop of each piece.
func show_win(cells: Array, color: int) -> void:
	if cells.is_empty():
		return
	var a := cell_pos(cells[0])
	var b := cell_pos(cells[cells.size() - 1])
	var glow := Color(1.0, 0.82, 0.4) if color == BLACK else Color(0.75, 0.9, 1.0)
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.16, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = glow
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 3.0
	bm.material = m
	beam.mesh = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_win_nodes.append(beam)
	var h := Pieces.height(set_name, color) + 0.35
	beam.global_position = (a + b) * 0.5 + Vector3(0, h, 0)
	beam.look_at(b + Vector3(0, h, 0), Vector3.UP)
	var length := a.distance_to(b) + 1.0
	beam.scale = Vector3(1, 1, 0.01)
	var tw := create_tween()
	tw.tween_property(beam, "scale", Vector3(1, 1, length), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for i in cells.size():
		var c: Vector2i = cells[i]
		var r := Fx.ring(glow, 1.8, 0.45, 0.9, 0.4, 0.5)
		add_child(r)
		r.global_position = cell_pos(c) + Vector3(0, 0.03, 0)
		_win_nodes.append(r)
		if pieces.has(c):
			var p: Node3D = pieces[c]
			var pt := create_tween()
			pt.tween_interval(0.1 * i)
			pt.tween_property(p, "position:y", p.position.y + 0.9, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			pt.tween_property(p, "position:y", p.position.y, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	Fx.celebrate(self, world.board_center, [glow, Color(1, 0.4, 0.35), Color(0.4, 0.9, 0.6), Color(0.45, 0.65, 1.0)])


# ------------------------------------------------------------------ coordinates
func show_coords(on: bool) -> void:
	if _labels:
		_labels.queue_free()
		_labels = null
	if not on:
		return
	_labels = Node3D.new()
	add_child(_labels)
	var col := Color(0.15, 0.1, 0.06, 0.85) if not world.steel else Color(0.1, 0.1, 0.11, 0.9)
	var letters := "ABCDEFGHIJKLMNO"
	for i in N:
		for side in [-1, 1]:
			var l := Label3D.new()
			l.text = letters[i]
			l.pixel_size = 0.0045
			l.font_size = 96
			l.modulate = col
			l.outline_size = 0
			l.shaded = false
			l.double_sided = false
			l.rotation = Vector3(-PI / 2, 0, 0)
			_labels.add_child(l)
			l.global_position = cell_pos(Vector2i(i, 0)) + Vector3(0, 0.02, 0) + Vector3(0, 0, -0.95 if side < 0 else 14.95)
			var n := Label3D.new()
			n.text = str(N - i)
			n.pixel_size = 0.0045
			n.font_size = 96
			n.modulate = col
			n.outline_size = 0
			n.shaded = false
			n.rotation = Vector3(-PI / 2, 0, 0)
			_labels.add_child(n)
			n.global_position = cell_pos(Vector2i(0, i)) + Vector3(0, 0.02, 0) + Vector3(-1.0 if side < 0 else 15.0, 0, 0)
