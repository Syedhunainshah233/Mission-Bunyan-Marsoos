# Materials for the gun models. A model node is named <part>__<material>; this gives each material
# a look (procedural textures with triplanar mapping, so the models need no UVs).
class_name GunMat

static var _cache := {}

static func _noise_tex(base: Color, var_amt: float, freq: float, stripes := false) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	if stripes:
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var t := NoiseTexture2D.new(); t.width = 256; t.height = 256; t.seamless = true; t.noise = n
	var g := Gradient.new()
	g.set_color(0, base.darkened(var_amt)); g.set_color(1, base.lightened(var_amt * 0.6))
	t.color_ramp = g
	return t

static func get_mat(name: String) -> StandardMaterial3D:
	if _cache.has(name): return _cache[name]
	var m := StandardMaterial3D.new()
	m.uv1_triplanar = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match name:
		"metal_dark":
			m.albedo_texture = _noise_tex(Color(0.13, 0.135, 0.14), 0.35, 0.05); m.metallic = 0.55; m.roughness = 0.42; m.uv1_scale = Vector3(6, 6, 6)
		"metal":
			m.albedo_texture = _noise_tex(Color(0.3, 0.31, 0.32), 0.25, 0.06); m.metallic = 0.75; m.roughness = 0.32; m.uv1_scale = Vector3(6, 6, 6)
		"polymer":
			m.albedo_texture = _noise_tex(Color(0.075, 0.075, 0.075), 0.3, 0.2); m.metallic = 0.0; m.roughness = 0.78; m.uv1_scale = Vector3(8, 8, 8)
		"wood":
			m.albedo_texture = _noise_tex(Color(0.42, 0.24, 0.11), 0.45, 0.02, true); m.roughness = 0.6; m.uv1_scale = Vector3(1.5, 12, 1.5)
		"olive":
			m.albedo_texture = _noise_tex(Color(0.27, 0.3, 0.19), 0.3, 0.1); m.roughness = 0.7; m.uv1_scale = Vector3(6, 6, 6)
		"olive_light":
			m.albedo_texture = _noise_tex(Color(0.36, 0.4, 0.27), 0.25, 0.1); m.roughness = 0.6; m.uv1_scale = Vector3(6, 6, 6)
		"brass":
			m.albedo_color = Color(0.78, 0.6, 0.25); m.metallic = 0.9; m.roughness = 0.3
		"glass":
			m.albedo_color = Color(0.12, 0.2, 0.3); m.metallic = 0.4; m.roughness = 0.05
		"black":
			m.albedo_color = Color(0.01, 0.01, 0.01); m.roughness = 1.0
		_:
			m.albedo_color = Color(0.5, 0.5, 0.5)
	_cache[name] = m
	return m

# give every mesh of a gun scene its material and return the moving parts by name
static func dress(gun: Node) -> Dictionary:
	var parts := {}
	for c in gun.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var nm := str(mi.name)
		var bits := nm.split("__")
		if bits.size() < 2: continue
		mi.material_override = get_mat(bits[1])
		var part := bits[0]
		if not parts.has(part): parts[part] = []
		parts[part].append(mi)
	return parts
