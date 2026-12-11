class_name Fx
extends RefCounted
## Particle effects and board decals (CPU particles: identical on desktop, web and Android).

static var low := false
static var _ring_shader: Shader
static var _blob_shader: Shader
static var _quad: QuadMesh
static var _soft_tex: Texture2D


static func _soft() -> Texture2D:
	if _soft_tex:
		return _soft_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


static func _particle_mat(color: Color, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = _soft()
	return m


static func _burst(parent: Node, pos: Vector3, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(4, amount / 2 if low else amount)
	p.lifetime = life
	p.explosiveness = 0.95
	p.local_coords = false
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	return p


## Little puff of dust/sawdust where a piece lands.
static func dust(parent: Node, pos: Vector3, color: Color) -> void:
	var p := _burst(parent, pos + Vector3(0, 0.05, 0), 14, 0.7)
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	q.material = _particle_mat(Color(color.r, color.g, color.b, 0.45))
	p.mesh = q
	p.direction = Vector3(0, 1, 0)
	p.spread = 85.0
	p.flatness = 0.7
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.emitting = true


## Twinkling stars (gems, marbles, hints).
static func sparkle(parent: Node, pos: Vector3, color: Color, amount := 16, radius := 0.6) -> void:
	var p := _burst(parent, pos, amount, 0.9)
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	q.material = _particle_mat(color, true)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.4
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var c := Curve.new()
	c.add_point(Vector2(0, 0))
	c.add_point(Vector2(0.2, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.emitting = true


## Metal sparks (nuts and bolts on steel).
static func sparks(parent: Node, pos: Vector3) -> void:
	var p := _burst(parent, pos + Vector3(0, 0.1, 0), 18, 0.5)
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	q.material = _particle_mat(Color(1.0, 0.75, 0.35), true)
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -22, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.emitting = true


## Fireworks and confetti over the board after a win.
static func celebrate(parent: Node, center: Vector3, colors: Array) -> void:
	for i in (3 if low else 5):
		var c: Color = colors[i % colors.size()]
		var pos := center + Vector3(randf_range(-7, 7), randf_range(9, 15), randf_range(-6, 4))
		var t := parent.get_tree().create_timer(0.15 + i * 0.35)
		t.timeout.connect(func():
			if not is_instance_valid(parent):
				return
			var p := _burst(parent, pos, 60, 1.6)
			var q := QuadMesh.new()
			q.size = Vector2(0.35, 0.35)
			q.material = _particle_mat(c, true)
			p.mesh = q
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 7.0
			p.initial_velocity_max = 10.0
			p.gravity = Vector3(0, -6, 0)
			p.damping_min = 2.5
			p.damping_max = 3.5
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 1))
			g.set_color(1, Color(1, 1, 1, 0))
			p.color_ramp = g
			p.emitting = true
			Sfx.play("soft", 0.5, 1.6))
	# confetti
	var cf := _burst(parent, center + Vector3(0, 18, -2), 90 if not low else 40, 4.0)
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.02, 0.16)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	box.material = m
	cf.mesh = box
	cf.explosiveness = 0.6
	cf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cf.emission_box_extents = Vector3(9, 0.5, 7)
	cf.direction = Vector3.DOWN
	cf.spread = 25.0
	cf.initial_velocity_min = 1.0
	cf.initial_velocity_max = 3.0
	cf.gravity = Vector3(0, -4.5, 0)
	cf.damping_min = 0.5
	cf.damping_max = 1.0
	cf.angular_velocity_min = -360
	cf.angular_velocity_max = 360
	cf.particle_flag_rotate_y = true
	cf.angle_min = -180
	cf.angle_max = 180
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g2.colors = PackedColorArray([Color(1, 0.35, 0.3), Color(1, 0.85, 0.3), Color(0.35, 0.85, 0.5), Color(0.35, 0.6, 1), Color(0.9, 0.45, 1)])
	cf.color_initial_ramp = g2
	cf.emitting = true


## A flat marker on the board (ring/disc), additive.
static func ring(color: Color, size := 1.0, inner := 0.55, outer := 0.85, fill := 0.0, pulse := 0.0) -> MeshInstance3D:
	if _ring_shader == null:
		_ring_shader = load("res://shaders/ring.gdshader")
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _ring_shader
	sm.set_shader_parameter("color", color)
	sm.set_shader_parameter("inner", inner)
	sm.set_shader_parameter("outer", outer)
	sm.set_shader_parameter("fill", fill)
	sm.set_shader_parameter("pulse", pulse)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Soft contact shadow under a piece.
static func blob(size := 1.15, strength := 0.5) -> MeshInstance3D:
	if _blob_shader == null:
		_blob_shader = load("res://shaders/blob.gdshader")
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _blob_shader
	sm.set_shader_parameter("strength", strength)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Expanding ring where a piece lands.
static func ripple(parent: Node, pos: Vector3, color: Color) -> void:
	var r := ring(Color(color.r, color.g, color.b, 0.7), 1.0, 0.7, 0.85)
	parent.add_child(r)
	r.global_position = pos + Vector3(0, 0.03, 0)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "scale", Vector3.ONE * 3.2, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(a: float): (r.material_override as ShaderMaterial).set_shader_parameter("color", Color(color.r, color.g, color.b, a)), 0.7, 0.0, 0.55)
	tw.chain().tween_callback(r.queue_free)
