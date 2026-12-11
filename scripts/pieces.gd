class_name Pieces
extends RefCounted
## Piece sets: meshes come from assets/models/pieces.gltf (Blender), materials are made here.
##   stones   – slate black / clamshell white biconvex stones
##   hardware – blackened steel bolts (standing on their heads) / brass hex nuts
##   marbles  – glass marbles: midnight with a blue cat's eye / milky opal with a coral ribbon
##   gems     – amethyst / diamond in gold bezel cups

const BLACK := 1
const WHITE := 2

static var _meshes := {}
static var _mats := {}


static func _ensure() -> void:
	if not _meshes.is_empty():
		return
	var scene: PackedScene = load("res://assets/models/pieces.gltf")
	var inst := scene.instantiate()
	for n in ["stone", "nut", "bolt", "marble", "gem", "bezel"]:
		var mi := inst.find_child(n, true, false) as MeshInstance3D
		if mi:
			_meshes[n] = mi.mesh
	inst.free()


static func mesh(name: String) -> Mesh:
	_ensure()
	return _meshes.get(name)


static func material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"stone_b":
			var s := StandardMaterial3D.new()
			s.albedo_texture = load("res://assets/textures/slate.png")
			s.albedo_color = Color(0.75, 0.75, 0.8)
			s.roughness = 0.3
			s.metallic_specular = 0.6
			s.clearcoat_enabled = true
			s.clearcoat = 0.5
			s.clearcoat_roughness = 0.25
			m = s
		"stone_w":
			var s := StandardMaterial3D.new()
			s.albedo_texture = load("res://assets/textures/shell.png")
			s.albedo_color = Color(0.97, 0.96, 0.93)
			s.roughness = 0.24
			s.metallic_specular = 0.55
			s.clearcoat_enabled = true
			s.clearcoat = 0.6
			s.clearcoat_roughness = 0.2
			s.rim_enabled = true
			s.rim = 0.25
			s.rim_tint = 0.6
			m = s
		"bolt":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.16, 0.165, 0.18)
			s.metallic = 0.95
			s.roughness = 0.3
			m = s
		"nut":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.93, 0.7, 0.34)
			s.metallic = 1.0
			s.roughness = 0.22
			m = s
		"marble_b", "marble_w":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/glass.gdshader")
			if key == "marble_b":
				sm.set_shader_parameter("body", Color(0.02, 0.03, 0.07))
				sm.set_shader_parameter("ribbon", Color(0.15, 0.55, 1.0))
				sm.set_shader_parameter("rim", Color(0.45, 0.6, 1.0))
				sm.set_shader_parameter("ribbon_glow", 0.45)
			else:
				sm.set_shader_parameter("body", Color(0.9, 0.9, 0.93))
				sm.set_shader_parameter("ribbon", Color(1.0, 0.45, 0.3))
				sm.set_shader_parameter("rim", Color(1.0, 0.95, 0.9))
				sm.set_shader_parameter("ribbon_glow", 0.12)
			m = sm
		"gem_b", "gem_w":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/gem.gdshader")
			if key == "gem_b":
				sm.set_shader_parameter("color", Color(0.32, 0.06, 0.55))
				sm.set_shader_parameter("fire", Color(1.0, 0.6, 1.0))
			else:
				sm.set_shader_parameter("color", Color(0.86, 0.92, 1.0))
				sm.set_shader_parameter("fire", Color(0.8, 0.95, 1.0))
				sm.set_shader_parameter("brightness", 0.8)
			m = sm
		"gold":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(1.0, 0.76, 0.33)
			s.metallic = 1.0
			s.roughness = 0.25
			m = s
		"ghost_b", "ghost_w":
			var s := StandardMaterial3D.new()
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.albedo_color = Color(0.05, 0.05, 0.06, 0.45) if key == "ghost_b" else Color(1, 1, 1, 0.5)
			s.no_depth_test = false
			m = s
	_mats[key] = m
	return m


## Main mesh + material of a set/colour (also used for bowl heaps).
static func main_part(set_name: String, color: int) -> Array:
	_ensure()
	var b := color == BLACK
	match set_name:
		"hardware":
			return [_meshes["bolt"], material("bolt")] if b else [_meshes["nut"], material("nut")]
		"marbles":
			return [_meshes["marble"], material("marble_b" if b else "marble_w")]
		"gems":
			return [_meshes["gem"], material("gem_b" if b else "gem_w")]
		_:
			return [_meshes["stone"], material("stone_b" if b else "stone_w")]


## A piece node: pivot = contact point with the board.
static func make(set_name: String, color: int) -> Node3D:
	var root := Node3D.new()
	var part := main_part(set_name, color)
	var mi := MeshInstance3D.new()
	mi.mesh = part[0]
	mi.material_override = part[1]
	mi.name = "body"
	root.add_child(mi)
	if set_name == "gems":
		var bz := MeshInstance3D.new()
		bz.mesh = _meshes["bezel"]
		bz.material_override = material("gold")
		root.add_child(bz)
	elif set_name == "marbles":
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
		mi.position = Vector3(0, 0.43, 0) + mi.basis * Vector3(0, -0.43, 0)
	root.rotation.y = randf() * TAU
	return root


## Height of a piece (for stacking, hover, effects).
static func height(set_name: String, color: int) -> float:
	match set_name:
		"hardware":
			return 1.08 if color == BLACK else 0.34
		"marbles":
			return 0.86
		"gems":
			return 0.5
		_:
			return 0.4


## Fill a bowl: a mound of pieces inside radius r around centre (local), as one MultiMesh.
static func heap(set_name: String, color: int, r: float, h: float, count: int) -> MultiMeshInstance3D:
	var part := main_part(set_name, color)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part[0]
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(set_name) + color
	for i in count:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var mound := (1.0 - (d / r) * (d / r)) * h
		var y := rng.randf() * mound
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU),
			rng.randf_range(0.0, 0.7))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * d, y, sin(a) * d)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = part[1]
	return mmi
