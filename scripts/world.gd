class_name World
extends Node3D
## Builds the room around the board from Blender output (assets/models/<room>.gltf +
## assets/levels/<room>_layout.json), places the board and both bowls, and sets the mood
## (lights, glowing paper/lamps, ambient, environment) for the chosen room preset.

signal rebuilt

const MOODS := {
	"tea_day": {
		"layout": "tearoom",
		"sun": {"color": Color(1.0, 0.94, 0.84), "energy": 1.8, "shadow": true},
		"lights": {"LIGHT_andon": 0.0, "LIGHT_lantern": 0.0},
		"glow": {"shoji_paper": [Color(1.0, 0.97, 0.9), 1.25], "andon_paper": [Color(1, 0.9, 0.7), 0.0],
			"lantern_paper": [Color(1, 0.85, 0.6), 0.0]},
		"sky": {"top": Color(0.42, 0.38, 0.32), "horizon": Color(0.95, 0.88, 0.74), "bottom": Color(0.3, 0.24, 0.16),
			"window": Color(1.0, 0.97, 0.9), "power": 2.2},
		"ambient": 0.36, "exposure": 0.95, "glow_amt": 0.35, "fog": Color(0.85, 0.78, 0.66), "fog_d": 0.0,
	},
	"tea_evening": {
		"layout": "tearoom",
		"sun": {"color": Color(1.0, 0.66, 0.42), "energy": 1.35, "shadow": true},
		"lights": {"LIGHT_andon": 1.2, "LIGHT_lantern": 0.0},
		"glow": {"shoji_paper": [Color(1.0, 0.62, 0.32), 1.0], "andon_paper": [Color(1, 0.8, 0.5), 1.6],
			"lantern_paper": [Color(1, 0.8, 0.5), 0.0]},
		"sky": {"top": Color(0.3, 0.22, 0.2), "horizon": Color(0.85, 0.55, 0.35), "bottom": Color(0.2, 0.13, 0.08),
			"window": Color(1.0, 0.6, 0.3), "power": 2.0},
		"ambient": 0.32, "exposure": 0.95, "glow_amt": 0.45, "fog": Color(0.6, 0.4, 0.28), "fog_d": 0.0,
	},
	"tea_night": {
		"layout": "tearoom",
		"sun": {"color": Color(0.5, 0.62, 1.0), "energy": 0.35, "shadow": true},
		"lights": {"LIGHT_andon": 1.7, "LIGHT_lantern": 2.4},
		"glow": {"shoji_paper": [Color(0.4, 0.52, 0.9), 0.35], "andon_paper": [Color(1, 0.78, 0.45), 2.4],
			"lantern_paper": [Color(1, 0.7, 0.4), 3.0]},
		"sky": {"top": Color(0.06, 0.07, 0.12), "horizon": Color(0.2, 0.18, 0.2), "bottom": Color(0.06, 0.05, 0.05),
			"window": Color(0.4, 0.5, 0.9), "power": 0.8},
		"ambient": 0.35, "exposure": 1.05, "glow_amt": 0.7, "fog": Color(0.1, 0.1, 0.16), "fog_d": 0.0,
	},
	"workshop": {
		"layout": "workshop",
		"sun": {"color": Color(0.9, 0.95, 1.0), "energy": 0.9, "shadow": true},
		"lights": {"LIGHT_desk": 2.2, "LIGHT_pendant": 1.2},
		"glow": {"lamp_glass": [Color(1.0, 0.85, 0.6), 3.0]},
		"sky": {"top": Color(0.35, 0.37, 0.4), "horizon": Color(0.75, 0.72, 0.66), "bottom": Color(0.22, 0.2, 0.18),
			"window": Color(0.95, 0.97, 1.0), "power": 2.4},
		"ambient": 0.34, "exposure": 0.95, "glow_amt": 0.4, "fog": Color(0.5, 0.48, 0.45), "fog_d": 0.0,
	},
}

var preset := ""
var layout := {}
var info := {}                 # assets/levels/set.json
var room_node: Node3D
var board_node: Node3D
var bowl_player: Node3D
var bowl_opponent: Node3D
var board_center := Vector3.ZERO   # global centre of the board top
var half := 8.6
var steel := false
var sun: DirectionalLight3D
var env: Environment
var lights := {}               # LIGHT_name -> Light3D
var glow_mats := {}            # material name -> [materials]
var _sky_mat: ShaderMaterial
var _scenes := {}


func _ready() -> void:
	var f := FileAccess.open("res://assets/levels/set.json", FileAccess.READ)
	info = JSON.parse_string(f.get_as_text())
	half = float(info["half"])
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.6)
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


## Build (or switch to) a room preset: tea_day | tea_evening | tea_night | workshop.
func build(p: String) -> void:
	if not MOODS.has(p):
		p = "tea_day"
	var m: Dictionary = MOODS[p]
	var lname: String = m["layout"]
	if layout.get("room", "") != lname:
		_build_layout(lname)
	preset = p
	_apply_mood(m)
	rebuilt.emit()


func _build_layout(lname: String) -> void:
	for n in [room_node, board_node, bowl_player, bowl_opponent]:
		if is_instance_valid(n):
			n.queue_free()
	for l in lights.values():
		if is_instance_valid(l):
			l.queue_free()
	lights.clear()
	glow_mats.clear()
	var f := FileAccess.open("res://assets/levels/%s_layout.json" % lname, FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text())
	room_node = _scene("res://assets/models/%s.gltf" % lname).instantiate()
	add_child(room_node)
	_collect_materials(room_node)
	var markers: Dictionary = layout["markers"]
	steel = layout["board"] == "steel_board"
	var bpos := _v(markers["MARK_board"]["pos"])
	board_node = _scene("res://assets/models/%s.gltf" % layout["board"]).instantiate()
	add_child(board_node)
	board_node.position = bpos
	var top := float(info["steel_top"] if steel else info["goban_top"])
	board_center = bpos + Vector3(0, top, 0)
	_setup_board_material()
	bowl_player = _make_bowl(markers["MARK_bowl_player"])
	bowl_opponent = _make_bowl(markers["MARK_bowl_opponent"])
	# lights from markers
	for key in markers:
		if not key.begins_with("LIGHT_"):
			continue
		var d: Dictionary = markers[key]
		var kind := str(d.get("kind", "omni"))
		if kind == "sun":
			sun.look_at_from_position(Vector3.ZERO, _v(d["dir"]), Vector3.UP if absf(_v(d["dir"]).y) < 0.95 else Vector3.FORWARD)
			continue
		var l: Light3D
		if kind == "spot":
			var s := SpotLight3D.new()
			s.spot_range = float(d.get("range", 100.0))
			s.spot_angle = float(d.get("angle", 45.0)) * 0.5
			s.spot_attenuation = 0.8
			l = s
		else:
			var o := OmniLight3D.new()
			o.omni_range = float(d.get("range", 100.0))
			o.omni_attenuation = 1.2
			l = o
		l.light_color = Color(1.0, 0.78, 0.5)
		l.shadow_enabled = false
		add_child(l)
		l.position = _v(d["pos"])
		if kind == "spot":
			var dir := _v(d["dir"])
			l.look_at(l.position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
		lights[key] = l


func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _make_bowl(marker: Dictionary) -> Node3D:
	var b: Node3D = _scene("res://assets/models/%s.gltf" % layout["bowl"]).instantiate()
	add_child(b)
	b.position = _v(marker["pos"])
	b.rotation.y = randf() * TAU
	return b


## Centre of the heap inside a bowl (global) and its radius.
func bowl_fill(bowl: Node3D) -> Dictionary:
	var f := bowl.find_child("FILL", true, false) as Node3D
	var r := 2.5
	var h := 2.0
	if f and f.has_meta("extras"):
		var ex: Dictionary = f.get_meta("extras")
		r = float(ex.get("radius", r))
		h = float(ex.get("height", h))
	var pos := f.global_position if f else bowl.global_position + Vector3(0, 1.2, 0)
	return {"pos": pos, "radius": r, "height": h, "node": f if f else bowl}


func _collect_materials(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				if mat == null:
					continue
				var nm := mat.resource_name
				if not glow_mats.has(nm):
					glow_mats[nm] = []
				if not glow_mats[nm].has(mat):
					glow_mats[nm].append(mat)
	for c in n.get_children():
		_collect_materials(c)


func _setup_board_material() -> void:
	var top := board_node.find_child("board_top", true, false) as MeshInstance3D
	if top == null:
		push_warning("board_top not found")
		return
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/board.gdshader")
	sm.set_shader_parameter("half_size", half)
	sm.set_shader_parameter("grid", float(info["grid"]))
	if steel:
		sm.set_shader_parameter("albedo_tex", load("res://assets/textures/steel.png"))
		sm.set_shader_parameter("normal_tex", load("res://assets/textures/steel_n.png"))
		sm.set_shader_parameter("tint", Color(0.85, 0.87, 0.9))
		sm.set_shader_parameter("line_color", Color(0.08, 0.085, 0.09))
		sm.set_shader_parameter("engraved", 1.0)
		sm.set_shader_parameter("rough", 0.38)
		sm.set_shader_parameter("metal", 0.85)
		sm.set_shader_parameter("line_w", 0.06)
		sm.set_shader_parameter("normal_strength", 0.3)
	else:
		sm.set_shader_parameter("albedo_tex", load("res://assets/textures/kaya.png"))
		sm.set_shader_parameter("normal_tex", load("res://assets/textures/kaya_n.png"))
		sm.set_shader_parameter("tint", Color(1.0, 0.97, 0.92))
		sm.set_shader_parameter("rough", 0.42)
	top.material_override = sm


func _apply_mood(m: Dictionary) -> void:
	var s: Dictionary = m["sun"]
	sun.light_color = s["color"]
	sun.light_energy = s["energy"]
	sun.shadow_enabled = bool(s["shadow"])
	for k in lights:
		var e: float = m["lights"].get(k, 0.0)
		lights[k].light_energy = e
		lights[k].visible = e > 0.0
	for nm in m["glow"]:
		var g: Array = m["glow"][nm]
		for mat in glow_mats.get(nm, []):
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				sm.emission_enabled = g[1] > 0.0
				sm.emission = g[0]
				sm.emission_energy_multiplier = g[1]
	var sk: Dictionary = m["sky"]
	_sky_mat.set_shader_parameter("top", sk["top"])
	_sky_mat.set_shader_parameter("horizon", sk["horizon"])
	_sky_mat.set_shader_parameter("bottom", sk["bottom"])
	_sky_mat.set_shader_parameter("window_color", sk["window"])
	_sky_mat.set_shader_parameter("window_power", sk["power"])
	_sky_mat.set_shader_parameter("window_dir", sun.global_transform.basis.z)
	env.ambient_light_energy = m["ambient"]
	env.ambient_light_sky_contribution = 1.0
	env.tonemap_exposure = m["exposure"]
	env.glow_intensity = m["glow_amt"]
	apply_quality()


func apply_quality() -> void:
	var low := Game.is_low_quality()
	sun.shadow_enabled = MOODS.get(preset, MOODS["tea_day"])["sun"]["shadow"]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.glow_enabled = not low or not OS.has_feature("web")
	var vp := get_viewport()
	if vp:
		# MSAA off on Android only (Mali leaks/crashes with MSAA in Godot 4.7); 2x elsewhere
		vp.msaa_3d = Viewport.MSAA_DISABLED if OS.get_name() == "Android" else Viewport.MSAA_2X
		vp.scaling_3d_scale = 1.0
