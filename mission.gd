# Small mission: "Operation Red Dusk".
# A guarded radar outpost at sunset. Steal the data from the comms room, blow up the radar dish,
# then reach the helicopter. Soldiers do not come back when killed. Die and the mission restarts.
extends Node3D

const O := Vector3(600, 0, 0)            # the outpost is built away from the shooting range
const START := Vector3(0, 0.1, 46)
const EnemyScript := preload("res://enemy.gd")
const BarrelScript := preload("res://barrel.gd")

var main: Node
var enemies := []
var obj_data := false
var obj_radar := false
var c4_t := -1.0
var done := false
var end_ready := false
var result_text := ""
var failed := false
var alarm := false
var alarm_t := 0.0
var use_t := 0.0
var test_use := false
var time := 0.0
var kills0 := 0
var shots0 := 0
var hits0 := 0
var laptop_pos := Vector3.ZERO
var radar_pos := Vector3.ZERO
var pad_pos := Vector3.ZERO
var dish: Node3D
var spin: Tween
var heli: Node3D
var heli_snd: AudioStreamPlayer3D
var type_snd: AudioStreamPlayer3D
var smoke: CPUParticles3D
var markers := {}
var lbl_obj: Label
var lbl_use: Label
var lbl_end: Label
var mhud: Control
var banner_t := 0.0
var obj_lines := []
var tex_star: Texture2D
var tex_check: Texture2D
var font_b: FontVariation
var font_i: FontVariation
var env_save := {}
var sun_save := {}

# ---------------------------------------------------------------- building
func build(m: Node):
	main = m
	position = O
	kills0 = main.kills; shots0 = main.shots; hits0 = main.hits
	_dusk(true)
	var sand: StandardMaterial3D = main._mat(Color(0.78, 0.72, 0.6), main._tex(Color(0.6, 0.55, 0.44), Color(0.54, 0.5, 0.4), 64, 0.09), Vector3(60, 60, 1))
	var wall: StandardMaterial3D = main._mat(Color(0.75, 0.72, 0.66), main._tex(Color(0.68, 0.65, 0.6), Color(0.6, 0.58, 0.53), 64, 0.06), Vector3(8, 1, 1))
	var dark: StandardMaterial3D = main._mat(Color(0.32, 0.33, 0.3), main._tex(Color(0.33, 0.34, 0.31), Color(0.29, 0.3, 0.27), 32, 0.05), Vector3(3, 1, 1))
	var roof: StandardMaterial3D = main._mat(Color(0.35, 0.3, 0.27), null, Vector3.ONE, 0.8)
	var wood: StandardMaterial3D = main._mat(Color(0.55, 0.4, 0.25), main._tex(Color(0.55, 0.4, 0.25), Color(0.5, 0.36, 0.22), 16, 0.05))
	var metal: StandardMaterial3D = main._mat(Color(0.42, 0.45, 0.43), null, Vector3.ONE, 0.45); metal.metallic = 0.6
	var olive: StandardMaterial3D = main._mat(Color(0.33, 0.36, 0.24), null, Vector3.ONE, 0.7)
	var bag: StandardMaterial3D = main._mat(Color(0.6, 0.55, 0.4), main._tex(Color(0.6, 0.55, 0.4), Color(0.52, 0.47, 0.34), 16, 0.1), Vector3(4, 1, 1))
	var red: StandardMaterial3D = main._mat(Color(0.65, 0.12, 0.08), null, Vector3.ONE, 0.5)
	var pad: StandardMaterial3D = main._mat(Color(0.25, 0.25, 0.25), null, Vector3.ONE, 0.9)

	_b(Vector3(180, 1, 200), Vector3(0, -0.5, -20), sand, "concrete")
	# hills around the valley
	for h in [[-60, -20, 30, 10], [60, -10, 34, 12], [-40, 40, 26, 7], [45, 45, 30, 8], [0, -95, 70, 16], [-70, -80, 30, 14], [70, -75, 30, 13]]:
		var hb := _b(Vector3(h[2], h[3], h[2] * 0.8), Vector3(h[0], h[3] * 0.5 - 1.0, h[1]), sand, "concrete")
		hb.rotation_degrees = Vector3(0, h[0] * 1.3 + h[1], 0)
	# rocks on the approach for cover
	for r in [[-6, 30, 2.2], [7, 26, 1.8], [-12, 18, 2.6], [13, 14, 2.0], [-3, 12, 1.4], [18, 34, 2.4], [-18, 36, 2.0]]:
		var rb := _b(Vector3(r[2], r[2] * 0.7, r[2] * 1.2), Vector3(r[0], r[2] * 0.3, r[1]), dark, "concrete")
		rb.rotation_degrees = Vector3(rad_to_deg(r[2]) * 0.1, r[0] * 7.0, 0)
	# compound walls (x -25..25, z -45..0), front gate in the middle, small back gate on the left
	var wh := 3.2
	_b(Vector3(22, wh, 0.6), Vector3(-14, wh * 0.5, 0), wall)
	_b(Vector3(22, wh, 0.6), Vector3(14, wh * 0.5, 0), wall)
	_b(Vector3(36, wh, 0.6), Vector3(7, wh * 0.5, -45), wall)
	_b(Vector3(10, wh, 0.6), Vector3(-20, wh * 0.5, -45), wall)
	_b(Vector3(0.6, wh, 45), Vector3(-25, wh * 0.5, -22.5), wall)
	_b(Vector3(0.6, wh, 45), Vector3(25, wh * 0.5, -22.5), wall)
	_b(Vector3(0.8, 4.2, 0.8), Vector3(-3.4, 2.1, 0), dark); _b(Vector3(0.8, 4.2, 0.8), Vector3(3.4, 2.1, 0), dark)
	_b(Vector3(7.6, 0.6, 0.8), Vector3(0, 4.3, 0), dark)
	_sign("OUTPOST 7", Vector3(0, 5.2, 0.5), 140, Color(1, 0.85, 0.5))
	# sandbag nests at the gate
	for sx in [-6.5, 6.5]:
		_b(Vector3(3, 1.1, 0.9), Vector3(sx, 0.55, 3.5), bag, "wood")
		_b(Vector3(0.9, 1.1, 2.2), Vector3(sx + (1.0 if sx > 0 else -1.0) * 1.5, 0.55, 2.6), bag, "wood")

	# comms building (data) - back left
	_house(Vector3(-15, 0, -32), Vector3(10, 3.4, 8), wall, roof, "east")
	_b(Vector3(2.2, 0.08, 1.0), Vector3(-17.5, 0.9, -34.5), wood, "wood")
	for lx in [-18.4, -16.6]:
		_b(Vector3(0.08, 0.9, 0.08), Vector3(lx, 0.45, -34.9), metal, "metal"); _b(Vector3(0.08, 0.9, 0.08), Vector3(lx, 0.45, -34.1), metal, "metal")
	_b(Vector3(0.55, 0.03, 0.4), Vector3(-17.5, 0.96, -34.5), dark, "metal")
	var scr := _b(Vector3(0.55, 0.38, 0.03), Vector3(-17.5, 1.16, -34.72), dark, "metal")
	var glow: StandardMaterial3D = main._mat(Color(0.3, 0.9, 0.5)); glow.emission_enabled = true; glow.emission = Color(0.2, 0.9, 0.4); glow.emission_energy_multiplier = 1.5
	_b(Vector3(0.48, 0.3, 0.01), Vector3(-17.5, 1.16, -34.7), glow, "metal")
	var ll := OmniLight3D.new(); ll.light_color = Color(0.4, 1, 0.6); ll.light_energy = 0.8; ll.omni_range = 3.0; ll.position = Vector3(-17.5, 1.4, -34.2); add_child(ll)
	for i in 3:
		_b(Vector3(0.8, 2.0, 0.6), Vector3(-12.2 + i * 0.9, 1.0, -35.5), metal, "metal")
	laptop_pos = Vector3(-17.5, 1.0, -34.2)
	type_snd = AudioStreamPlayer3D.new(); type_snd.unit_size = 4.0; add_child(type_snd); type_snd.position = laptop_pos

	# barracks - right side
	_house(Vector3(15, 0, -14), Vector3(12, 3.2, 6), wall, roof, "west")
	for i in 4:
		_b(Vector3(0.9, 0.5, 2.0), Vector3(11.0 + i * 2.6, 0.25, -15.6), olive, "wood")

	# watchtower - front right corner
	var tw := Vector3(21, 0, -4)
	for c in [Vector3(-1.2, 0, -1.2), Vector3(1.2, 0, -1.2), Vector3(-1.2, 0, 1.2), Vector3(1.2, 0, 1.2)]:
		_b(Vector3(0.25, 5.0, 0.25), tw + c + Vector3(0, 2.5, 0), wood, "wood")
	_b(Vector3(3.2, 0.2, 3.2), tw + Vector3(0, 5.0, 0), wood, "wood")
	for c in [Vector3(0, 5.55, -1.55), Vector3(0, 5.55, 1.55)]:
		_b(Vector3(3.2, 0.9, 0.12), tw + c, wood, "wood")
	for c in [Vector3(-1.55, 5.55, 0), Vector3(1.55, 5.55, 0)]:
		_b(Vector3(0.12, 0.9, 3.2), tw + c, wood, "wood")
	_b(Vector3(3.6, 0.15, 3.6), tw + Vector3(0, 7.2, 0), roof)
	for c in [Vector3(-1.5, 0, -1.5), Vector3(1.5, 0, -1.5), Vector3(-1.5, 0, 1.5), Vector3(1.5, 0, 1.5)]:
		_b(Vector3(0.1, 1.2, 0.1), tw + c + Vector3(0, 6.6, 0), wood, "wood")
	var spot := SpotLight3D.new(); spot.light_color = Color(1, 0.95, 0.8); spot.light_energy = 3.0; spot.spot_range = 40; spot.spot_angle = 18
	spot.position = tw + Vector3(0, 6.6, 1.4); spot.rotation_degrees = Vector3(-25, 200, 0); add_child(spot)
	var sw := create_tween().set_loops(); sw.tween_property(spot, "rotation_degrees:y", 150.0, 4.0); sw.tween_property(spot, "rotation_degrees:y", 230.0, 4.0)

	# radar dish (C4 target) - back right
	radar_pos = Vector3(12, 0, -36)
	_b(Vector3(3, 0.4, 3), radar_pos + Vector3(0, 0.2, 0), dark)
	_b(Vector3(0.5, 4.0, 0.5), radar_pos + Vector3(0, 2.2, 0), metal, "metal")
	dish = Node3D.new(); dish.position = radar_pos + Vector3(0, 4.3, 0); add_child(dish)
	var dm := MeshInstance3D.new(); var cyl := CylinderMesh.new(); cyl.top_radius = 2.4; cyl.bottom_radius = 0.6; cyl.height = 0.9; dm.mesh = cyl
	dm.material_override = metal; dm.rotation_degrees = Vector3(-65, 0, 0); dish.add_child(dm)
	var mast := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.1, 0.1, 2.0); mast.mesh = bm; mast.material_override = dark; mast.position = Vector3(0, 0.9, -0.4); mast.rotation_degrees = Vector3(-65, 0, 0); dish.add_child(mast)
	spin = create_tween().set_loops(); spin.tween_property(dish, "rotation_degrees:y", 360.0, 9.0).from(0.0)
	_b(Vector3(1.2, 1.4, 0.8), radar_pos + Vector3(2.2, 0.7, 0.8), metal, "metal")

	# yard: truck, crates, fuel barrels
	_truck(Vector3(-6, 0, -12), olive, dark)
	for c in [[4, -6], [4.7, -6], [4.35, -6.6], [-12, -6], [-12, -6.7], [-11.3, -6.35], [8, -27], [8.7, -27], [8.3, -27.7], [-4, -40], [-3.3, -40]]:
		var h := 0.6 if c.size() < 3 else 1.2
		_b(Vector3(0.65, 0.65, 0.65), Vector3(c[0], 0.33, c[1]), wood, "wood")
	_b(Vector3(0.65, 0.65, 0.65), Vector3(4.35, 0.98, -6.3), wood, "wood")
	_b(Vector3(0.65, 0.65, 0.65), Vector3(-11.6, 0.98, -6.35), wood, "wood")
	for bp in [Vector3(-9.5, 0, -2.5), Vector3(-8.8, 0, -2.2), Vector3(-9.2, 0, -1.6), Vector3(18, 0, -40), Vector3(18.7, 0, -40.3), Vector3(0, 0, -25)]:
		_fuel(bp, red)
	# generator with a lamp
	_b(Vector3(1.6, 1.2, 1.0), Vector3(-20, 0.6, -8), olive, "metal")
	for lp in [Vector3(-20, 0, -18), Vector3(0, 0, -20), Vector3(20, 0, -26)]:
		_b(Vector3(0.12, 4.0, 0.12), lp + Vector3(0, 2.0, 0), dark, "metal")
		var ol := OmniLight3D.new(); ol.light_color = Color(1, 0.8, 0.5); ol.light_energy = 1.6; ol.omni_range = 11.0; ol.position = lp + Vector3(0, 3.9, 0); add_child(ol)

	# helipad outside the back gate
	pad_pos = Vector3(-20, 0, -62)
	_b(Vector3(12, 0.1, 12), pad_pos + Vector3(0, 0.05, 0), pad, "concrete")
	var hmark := Label3D.new(); hmark.text = "H"; hmark.font_size = 900; hmark.modulate = Color(1, 1, 1, 0.9); hmark.rotation_degrees = Vector3(-90, 0, 0)
	hmark.position = pad_pos + Vector3(0, 0.12, 0); hmark.pixel_size = 0.006; add_child(hmark)
	smoke = CPUParticles3D.new(); smoke.amount = 60; smoke.lifetime = 5.0; smoke.emitting = false
	smoke.direction = Vector3.UP; smoke.spread = 12; smoke.initial_velocity_min = 1.0; smoke.initial_velocity_max = 2.0; smoke.gravity = Vector3(0.6, 0.3, 0)
	smoke.scale_amount_min = 3; smoke.scale_amount_max = 7
	var sm := SphereMesh.new(); sm.radius = 0.25; sm.height = 0.5
	var smm := StandardMaterial3D.new(); smm.albedo_color = Color(0.3, 0.9, 0.35, 0.35); smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smm; smoke.mesh = sm; smoke.position = pad_pos + Vector3(4, 0.2, 4); add_child(smoke)
	_build_heli(olive, dark)

	# soldiers: [from, to, height]
	var posts := [
		[Vector3(-5, 0, 4.5), Vector3(-5, 0, 4.5)],          # gate guards behind the sandbags
		[Vector3(5, 0, 4.5), Vector3(5, 0, 4.5)],
		[Vector3(21, 5.15, -4), Vector3(21, 5.15, -4)],      # tower
		[Vector3(-18, 0, -5), Vector3(-18, 0, -25)],         # yard patrols
		[Vector3(18, 0, -22), Vector3(2, 0, -22)],
		[Vector3(-2, 0, -8), Vector3(-2, 0, -30)],
		[Vector3(-14, 0, -31), Vector3(-12, 0, -29)],        # comms room
		[Vector3(13, 0, -14), Vector3(17, 0, -14)],          # barracks
		[Vector3(9, 0, -33), Vector3(15, 0, -39)],           # radar
		[Vector3(-22, 0, -50), Vector3(-15, 0, -55)],        # behind the back gate
	]
	for p in posts:
		var e := CharacterBody3D.new(); e.set_script(EnemyScript); add_child(e)
		e.respawns = false; e.mission = self; e.view_dist = 36.0
		e.setup(main, O + (p[0] as Vector3) + Vector3(0, 0.05, 0), O + (p[1] as Vector3) + Vector3(0, 0.05, 0))
		enemies.append(e)

	# objective markers that show through walls
	markers["data"] = _marker("DATA", laptop_pos + Vector3(0, 1.4, 0), Color(0.4, 1, 0.6))
	markers["radar"] = _marker("RADAR", radar_pos + Vector3(0, 6.5, 0), Color(1, 0.6, 0.3))
	markers["pad"] = _marker("EXTRACTION", pad_pos + Vector3(0, 3, 0), Color(0.5, 0.8, 1))
	markers["pad"].visible = false

	# HUD
	lbl_obj = main._hud_label(18, HORIZONTAL_ALIGNMENT_RIGHT); lbl_obj.position = Vector2(16, 120); lbl_obj.size = Vector2(520, 200)
	lbl_use = main._hud_label(24, HORIZONTAL_ALIGNMENT_CENTER)
	lbl_end = main._hud_label(34, HORIZONTAL_ALIGNMENT_CENTER); lbl_end.visible = false
	lbl_obj.visible = false          # kept only for its place on the screen; the panel is drawn below
	# drawn mission HUD: objectives box, mission banner, mini map
	tex_star = load("res://art/i_star_gold.png"); tex_check = load("res://art/i_check.png")
	font_b = FontVariation.new(); font_b.base_font = ThemeDB.fallback_font; font_b.variation_embolden = 1.0
	font_i = FontVariation.new(); font_i.base_font = ThemeDB.fallback_font; font_i.variation_embolden = 1.2
	font_i.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	mhud = Control.new(); mhud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mhud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.add_child(mhud); mhud.draw.connect(_draw_mhud)
	banner_t = 5.0

	main._play(main.snd_ui, "pickup", -4.0)

func _b(size: Vector3, pos: Vector3, mat: Material, mat_name := "concrete") -> StaticBody3D:
	return main._box(size, pos, mat, mat_name, self)

func _sign(t: String, pos: Vector3, size: int, col: Color):
	var l := Label3D.new(); l.text = t; l.font_size = size; l.modulate = col; l.position = pos; l.outline_size = 10; add_child(l)

func _marker(t: String, pos: Vector3, col: Color) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = 48; l.modulate = col; l.position = pos; l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; l.pixel_size = 0.0012
	add_child(l)
	return l

# box house with a door gap on one side and a flat roof
func _house(c: Vector3, s: Vector3, wall: Material, roof: Material, door: String):
	var t := 0.3; var dw := 1.6; var dh := 2.3
	var sides := {"north": [Vector3(s.x, s.y, t), Vector3(0, 0, -s.z * 0.5)], "south": [Vector3(s.x, s.y, t), Vector3(0, 0, s.z * 0.5)],
		"west": [Vector3(t, s.y, s.z), Vector3(-s.x * 0.5, 0, 0)], "east": [Vector3(t, s.y, s.z), Vector3(s.x * 0.5, 0, 0)]}
	for k in sides:
		var sz: Vector3 = sides[k][0]; var off: Vector3 = sides[k][1]
		if k != door:
			_b(sz, c + off + Vector3(0, s.y * 0.5, 0), wall)
			continue
		var along_x: bool = sz.x > sz.z
		var len := sz.x if along_x else sz.z
		var part := (len - dw) * 0.5
		for sgn in [-1.0, 1.0]:
			var o := Vector3((dw * 0.5 + part * 0.5) * sgn, 0, 0) if along_x else Vector3(0, 0, (dw * 0.5 + part * 0.5) * sgn)
			_b(Vector3(part, s.y, t) if along_x else Vector3(t, s.y, part), c + off + o + Vector3(0, s.y * 0.5, 0), wall)
		_b(Vector3(dw, s.y - dh, t) if along_x else Vector3(t, s.y - dh, dw), c + off + Vector3(0, dh + (s.y - dh) * 0.5, 0), wall)
	_b(Vector3(s.x + 0.4, 0.25, s.z + 0.4), c + Vector3(0, s.y + 0.12, 0), roof)
	var il := OmniLight3D.new(); il.light_color = Color(1, 0.85, 0.6); il.light_energy = 1.2; il.omni_range = maxf(s.x, s.z); il.position = c + Vector3(0, s.y - 0.4, 0); add_child(il)

func _truck(p: Vector3, body: Material, dark: Material):
	_b(Vector3(2.3, 1.0, 6.0), p + Vector3(0, 1.0, 0), body, "metal")
	_b(Vector3(2.3, 1.2, 1.8), p + Vector3(0, 2.0, 2.1), body, "metal")
	_b(Vector3(2.3, 0.9, 3.8), p + Vector3(0, 2.0, -1.0), main._mat(Color(0.38, 0.36, 0.25)), "wood")
	for w in [Vector3(-1.2, 0.45, 2.0), Vector3(1.2, 0.45, 2.0), Vector3(-1.2, 0.45, -1.8), Vector3(1.2, 0.45, -1.8)]:
		_b(Vector3(0.35, 0.9, 0.9), p + w, dark, "metal")

func _fuel(p: Vector3, mat: Material):
	var b := StaticBody3D.new(); b.set_script(BarrelScript); b.mission = self; b.position = p + Vector3(0, 0.45, 0)
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.3; cm.bottom_radius = 0.3; cm.height = 0.9; mi.mesh = cm; mi.material_override = mat; b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.3; sh.height = 0.9; cs.shape = sh; b.add_child(cs)
	b.set_meta("mat", "metal"); add_child(b)

func _build_heli(body: Material, dark: Material):
	heli = Node3D.new(); add_child(heli)
	var parts := [[Vector3(2.4, 2.0, 5.0), Vector3(0, 1.4, 0), body], [Vector3(0.6, 0.6, 5.5), Vector3(0, 1.9, -5.0), body],
		[Vector3(0.15, 1.6, 1.0), Vector3(0, 2.6, -7.5), body], [Vector3(0.12, 0.12, 3.0), Vector3(-1.0, 0.1, 0), dark], [Vector3(0.12, 0.12, 3.0), Vector3(1.0, 0.1, 0), dark]]
	for p in parts:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = p[0]; mi.mesh = bm; mi.material_override = p[2]; mi.position = p[1]; heli.add_child(mi)
	var glass := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3(2.2, 1.1, 1.2); glass.mesh = gm
	var gmat: StandardMaterial3D = main._mat(Color(0.15, 0.22, 0.28), null, Vector3.ONE, 0.1); glass.material_override = gmat; glass.position = Vector3(0, 1.8, 2.4); heli.add_child(glass)
	var rotor := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(11.0, 0.06, 0.35); rotor.mesh = rm; rotor.material_override = dark; rotor.position = Vector3(0, 2.7, 0); rotor.name = "rotor"; heli.add_child(rotor)
	var r2 := MeshInstance3D.new(); r2.mesh = rm; r2.material_override = dark; r2.rotation_degrees = Vector3(0, 90, 0); rotor.add_child(r2)
	heli.position = pad_pos + Vector3(60, 40, -40); heli.visible = false
	heli_snd = AudioStreamPlayer3D.new(); heli_snd.unit_size = 30.0; heli_snd.max_distance = 600.0; heli.add_child(heli_snd)

# sunset light while the mission runs
func _dusk(on: bool):
	var we: WorldEnvironment = main.find_children("*", "WorldEnvironment", false, false)[0]
	var sun: DirectionalLight3D = main.find_children("*", "DirectionalLight3D", false, false)[0]
	var e := we.environment; var sm := e.sky.sky_material as ProceduralSkyMaterial
	if on:
		env_save = {"top": sm.sky_top_color, "hor": sm.sky_horizon_color, "fog": e.fog_light_color, "fd": e.fog_density, "amb": e.ambient_light_energy}
		sun_save = {"rot": sun.rotation_degrees, "col": sun.light_color, "en": sun.light_energy}
		sm.sky_top_color = Color(0.25, 0.32, 0.55); sm.sky_horizon_color = Color(0.9, 0.62, 0.45)
		e.fog_light_color = Color(0.72, 0.6, 0.55); e.fog_density = 0.003; e.ambient_light_energy = 0.75
		sun.rotation_degrees = Vector3(-16, 60, 0); sun.light_color = Color(1, 0.8, 0.62); sun.light_energy = 1.15
	elif not env_save.is_empty():
		sm.sky_top_color = env_save["top"]; sm.sky_horizon_color = env_save["hor"]
		e.fog_light_color = env_save["fog"]; e.fog_density = env_save["fd"]; e.ambient_light_energy = env_save["amb"]
		sun.rotation_degrees = sun_save["rot"]; sun.light_color = sun_save["col"]; sun.light_energy = sun_save["en"]

func _exit_tree():
	_dusk(false)
	if mhud: mhud.queue_free()
	for l in [lbl_obj, lbl_use, lbl_end]:
		if l: l.queue_free()

# ---------------------------------------------------------------- events
func enemy_spotted(_e: Node):
	if alarm: return
	alarm = true; alarm_t = 0.0
	main._msg("ALARM! They know you are here", 2.0)
	for o in enemies:
		if not o.dead and (o as Node3D).global_position.distance_to((_e as Node3D).global_position) < 35.0:
			o.alert()

func blast(at: Vector3, radius: float):
	main._explode(at)
	for o in enemies:
		if not o.dead and (o as Node3D).global_position.distance_to(at) < radius:
			o.health = 0.0; o.die()
	for c in find_children("*", "StaticBody3D", true, false):
		if c.has_method("blow") and not c.gone and (c as Node3D).global_position.distance_to(at) < 3.0:
			get_tree().create_timer(0.25).timeout.connect(c.blow)
	var pd: float = main.player.global_position.distance_to(at)
	if pd < radius: main.damage_player((radius - pd) * 22.0)

func _radar_boom():
	obj_radar = true
	var at := O + radar_pos + Vector3(0, 2.5, 0)
	blast(at, 7.0)
	main._play3d("explo_04_xl", at, 6.0)
	if spin: spin.kill()
	var tw := create_tween()
	tw.tween_property(dish, "rotation_degrees:x", 80.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(dish, "position:y", 1.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var fire := CPUParticles3D.new(); fire.amount = 50; fire.lifetime = 1.6; fire.direction = Vector3.UP; fire.spread = 20
	fire.initial_velocity_min = 1.5; fire.initial_velocity_max = 3.5; fire.gravity = Vector3(0, 1.0, 0); fire.scale_amount_min = 2; fire.scale_amount_max = 5
	var fm := SphereMesh.new(); fm.radius = 0.2; fm.height = 0.4
	var fmat := StandardMaterial3D.new(); fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fmat.albedo_color = Color(1, 0.45, 0.1, 0.6); fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.material = fmat; fire.mesh = fm; fire.position = radar_pos + Vector3(0, 1.2, 0); add_child(fire)
	main._msg("Radar destroyed", 2.0)
	_check_extract()

func _check_extract():
	if obj_data and obj_radar:
		markers["pad"].visible = true; smoke.emitting = true
		main._msg("Go to the helicopter (back gate)", 3.0)
		heli.visible = true; heli_snd.stream = main._loop_stream("helicopter_1"); heli_snd.play()
		var tw := create_tween()
		tw.tween_property(heli, "position", pad_pos + Vector3(0, 0.25, 0), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func player_died():
	failed = true

# ---------------------------------------------------------------- frame
func _process(delta: float):
	if main == null: return
	if not done and not failed: time += delta
	var p: Vector3 = main.player.global_position - O
	if heli and heli.visible:
		(heli.get_node("rotor") as Node3D).rotate_y(delta * 30.0)
	if alarm:
		alarm_t -= delta
		if alarm_t <= 0.0 and not done:
			alarm_t = 2.2; main._play3d("alarm_1", O + Vector3(0, 4, -20), -2.0)
	# hold E to use
	var using: bool = (Input.is_physical_key_pressed(KEY_E) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or test_use or main.t_use
	var prompt := ""
	if not done and main.player_alive:
		if not obj_data and p.distance_to(laptop_pos) < 2.2:
			prompt = ("Hold USE" if main.touch_on else "Hold E") + " - download the data"
			if using:
				if use_t == 0.0: type_snd.stream = main._loop_stream("typecomp_loop"); type_snd.play()
				use_t += delta; prompt = "Downloading data... %d%%" % int(use_t / 4.0 * 100.0)
				if use_t >= 4.0:
					obj_data = true; use_t = 0.0; type_snd.stop(); main._play3d("typecomp_end", O + laptop_pos, 0.0)
					main._play(main.snd_ui, "pickup", -2.0); main._msg("Data downloaded", 2.0)
					markers["data"].visible = false; _check_extract()
			elif use_t > 0.0:
				use_t = 0.0; type_snd.stop()
		elif not obj_radar and c4_t < 0.0 and Vector2(p.x - radar_pos.x, p.z - radar_pos.z).length() < 2.8 and p.y < 2.0:
			prompt = ("Hold USE" if main.touch_on else "Hold E") + " - plant C4 on the radar"
			if using:
				use_t += delta; prompt = "Planting C4... %d%%" % int(use_t / 2.0 * 100.0)
				if use_t >= 2.0:
					use_t = 0.0; c4_t = 6.0; markers["radar"].text = "C4"
					main._play(main.snd_ui, "camera_beep_l", 0.0); main._msg("C4 planted - get away! 6 seconds", 2.5)
			else:
				use_t = 0.0
		else:
			if use_t > 0.0 and type_snd.playing: type_snd.stop()
			use_t = 0.0
	if c4_t >= 0.0:
		var before := c4_t
		c4_t -= delta
		if floor(before * 2.0) != floor(c4_t * 2.0): main._play3d("camera_beep", O + radar_pos + Vector3(0, 0.6, 0), 4.0)
		prompt = "C4: %.1f" % maxf(c4_t, 0.0)
		if c4_t <= 0.0:
			c4_t = -1.0; markers["radar"].visible = false; _radar_boom()
	# extraction
	if obj_data and obj_radar and not done and main.player_alive and heli.position.distance_to(pad_pos) < 1.5 and Vector2(p.x - pad_pos.x, p.z - pad_pos.z).length() < 6.5:
		_finish()
	lbl_use.text = prompt
	lbl_use.position = Vector2(main.hud.size.x * 0.5 - 300, main.hud.size.y * 0.62); lbl_use.size = Vector2(600, 40)
	# objectives
	var alive := 0
	for o in enemies:
		if not o.dead: alive += 1
	obj_lines = [[obj_data, "Steal the data from the comms room"], [obj_radar, "Destroy the radar dish with C4"], [done, "Reach the helicopter"]]
	lbl_obj.text = "Enemies left: %d / %d" % [alive, enemies.size()]
	lbl_obj.position = _obj_rect().position; lbl_obj.size = _obj_rect().size
	banner_t -= delta
	mhud.queue_redraw()
	for k in markers:
		var mk: Label3D = markers[k]
		if mk.visible:
			var base := mk.text.split("\n")[0]
			mk.text = "%s\n%d m" % [base, int(main.cam.global_position.distance_to(mk.global_position))]

func _finish():
	done = true
	if main.ui:
		main.ui.add_xp(250)
		main.ui.mission_stars(3 if not alarm else (2 if main.player_health > 50.0 else 1))
	main._play(main.snd_ui, "pickup", 0.0)
	var shots: int = main.shots - shots0; var hits: int = main.hits - hits0
	var acc := 0 if shots == 0 else int(100.0 * hits / shots)
	var k: int = main.kills - kills0
	var rank := "SILENT GHOST" if not alarm else ("COMMANDO" if acc >= 35 else "SOLDIER")
	result_text = "Time %d:%02d     Kills %d     Accuracy %d%%\nRank: %s" % [int(time) / 60, int(time) % 60, k, acc, rank]
	lbl_end.text = "MISSION COMPLETE"
	lbl_end.position = Vector2(main.hud.size.x * 0.5 - 450, main.hud.size.y * 0.25); lbl_end.size = Vector2(900, 300); lbl_end.visible = true
	get_tree().create_timer(3.0).timeout.connect(func(): end_ready = true; lbl_end.visible = false)
	var tw := create_tween(); tw.tween_interval(2.0)
	tw.tween_property(heli, "position", heli.position + Vector3(-30, 45, -60), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


# ---------------------------------------------------------------- drawn HUD
func _hk() -> float:
	return clampf(minf(mhud.size.x / 1280.0, mhud.size.y / 720.0), 0.7, 1.6)

func _obj_rect() -> Rect2:
	var k := _hk()
	return Rect2(Vector2(16, 44 if main.touch_on else 16) * Vector2(1, 1) * k, Vector2(400, 150) * k)

func _draw_mhud():
	var k := _hk(); var W := mhud.size.x; var H := mhud.size.y
	# objectives
	var r := _obj_rect()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.04, 0.08, 0.72); sb.set_corner_radius_all(int(8 * k))
	sb.border_color = Color(0.95, 0.76, 0.25, 0.7); sb.border_width_left = int(4 * k)
	mhud.draw_style_box(sb, r)
	mhud.draw_string(font_i, r.position + Vector2(14, 28) * k, "OBJECTIVES:", HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * k), Color(1, 0.8, 0.2))
	mhud.draw_string(font_b, r.position + Vector2(r.size.x - 14 * k, 28 * k), "%d:%02d" % [int(time) / 60, int(time) % 60], HORIZONTAL_ALIGNMENT_RIGHT, 0, int(18 * k), Color(1, 1, 1, 0.9))
	var y := r.position.y + 54 * k
	for ln in obj_lines:
		var ok: bool = ln[0]
		mhud.draw_texture_rect(tex_check if ok else tex_star, Rect2(Vector2(r.position.x + 14 * k, y - 18 * k), Vector2(22, 22) * k), false)
		mhud.draw_string(font_b, Vector2(r.position.x + 46 * k, y), ln[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * k), Color(0.7, 0.95, 0.7) if ok else Color.WHITE)
		y += 28 * k
	var alive := 0
	for o in enemies:
		if not o.dead: alive += 1
	mhud.draw_string(font_b, Vector2(r.position.x + 14 * k, y + 2 * k), "Enemies left: %d / %d" % [alive, enemies.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), Color(0.85, 0.85, 0.85))
	if alarm and int(time * 3.0) % 2 == 0:
		mhud.draw_string(font_i, Vector2(r.end.x - 14 * k, y + 2 * k), "ALARM!", HORIZONTAL_ALIGNMENT_RIGHT, 0, int(17 * k), Color(1, 0.25, 0.2))
	# mission banner at the start
	if banner_t > 0.0:
		var a := clampf(banner_t, 0.0, 1.0)
		var bw := 620 * k; var bh := 120 * k
		var bp := Vector2((W - bw) * 0.5, H * 0.14)
		var o := bh * 0.25
		var pts := PackedVector2Array([bp + Vector2(o, 0), bp + Vector2(bw, 0), bp + Vector2(bw - o, bh), bp + Vector2(0, bh)])
		mhud.draw_colored_polygon(pts, Color(0.02, 0.03, 0.02, 0.85 * a))
		mhud.draw_line(pts[0] + Vector2(-o * 0.2, -4 * k), pts[1] + Vector2(30 * k, -4 * k), Color(0.98, 0.75, 0.1, a), 5 * k)
		mhud.draw_line(pts[3] + Vector2(-30 * k, 4 * k), pts[2] + Vector2(o * 0.2, 4 * k), Color(0.98, 0.75, 0.1, a), 5 * k)
		mhud.draw_string_outline(font_i, bp + Vector2(0, bh * 0.42), "MISSION 1", HORIZONTAL_ALIGNMENT_CENTER, bw, int(40 * k), int(6 * k), Color(0, 0, 0, a))
		mhud.draw_string(font_i, bp + Vector2(0, bh * 0.42), "MISSION 1", HORIZONTAL_ALIGNMENT_CENTER, bw, int(40 * k), Color(1, 1, 1, a))
		mhud.draw_string_outline(font_i, bp + Vector2(0, bh * 0.84), "Operation Red Dusk", HORIZONTAL_ALIGNMENT_CENTER, bw, int(46 * k), int(6 * k), Color(0, 0, 0, a))
		mhud.draw_string(font_i, bp + Vector2(0, bh * 0.84), "Operation Red Dusk", HORIZONTAL_ALIGNMENT_CENTER, bw, int(46 * k), Color(1, 0.82, 0.15, a))
	# mini map (top right, turns with the player, 60 m around)
	var R := 78 * k
	var c := Vector2(W - R - 18 * k, R + 18 * k)
	mhud.draw_circle(c, R + 4 * k, Color(0.95, 0.76, 0.25, 0.8))
	mhud.draw_circle(c, R, Color(0.05, 0.09, 0.06, 0.82))
	mhud.draw_arc(c, R * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.12), 1.5)
	var pp: Vector3 = main.player.global_position
	var yaw: float = main.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw)); var right := Vector2(cos(yaw), -sin(yaw))
	var sc := R / 60.0
	var to_map := func(w: Vector3) -> Vector2:
		var d := Vector2(w.x - pp.x, w.z - pp.z)
		var m := Vector2(d.dot(right), -d.dot(fwd)) * sc
		if m.length() > R - 4 * k: m = m.normalized() * (R - 4 * k)
		return c + m
	var wall := PackedVector2Array()
	for q in [Vector3(-25, 0, 0), Vector3(25, 0, 0), Vector3(25, 0, -45), Vector3(-25, 0, -45), Vector3(-25, 0, 0)]:
		var d := Vector2(O.x + q.x - pp.x, O.z + q.z - pp.z)
		wall.append(c + Vector2(d.dot(right), -d.dot(fwd)) * sc)
	# walls only inside the circle: draw segment by segment, clipped by skipping far points
	for i in 4:
		if wall[i].distance_to(c) < R * 1.6 or wall[i + 1].distance_to(c) < R * 1.6:
			var a0: Vector2 = wall[i]; var a1: Vector2 = wall[i + 1]
			var n := 20
			for j in n:
				var p0 := a0.lerp(a1, float(j) / n); var p1 := a0.lerp(a1, float(j + 1) / n)
				if p0.distance_to(c) < R and p1.distance_to(c) < R:
					mhud.draw_line(p0, p1, Color(0.8, 0.8, 0.75, 0.6), 2.0)
	for o in enemies:
		if o.dead: continue
		var ep: Vector3 = (o as Node3D).global_position
		if Vector2(ep.x - pp.x, ep.z - pp.z).length() < 60.0:
			mhud.draw_circle(to_map.call(ep), 4.5 * k, Color(1, 0.15, 0.1))
	var goal := Vector3.INF
	if not obj_data: goal = O + laptop_pos
	elif not obj_radar: goal = O + radar_pos
	elif not done: goal = O + pad_pos
	if goal != Vector3.INF:
		var gp: Vector2 = to_map.call(goal)
		mhud.draw_colored_polygon(PackedVector2Array([gp + Vector2(0, -7) * k, gp + Vector2(7, 0) * k, gp + Vector2(0, 7) * k, gp + Vector2(-7, 0) * k]), Color(1, 0.85, 0.2))
	mhud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10) * k, c + Vector2(7, 8) * k, c + Vector2(0, 4) * k, c + Vector2(-7, 8) * k]), Color(0.3, 1, 0.4))
	var nd := Vector2(Vector2(0, -1).dot(right), -Vector2(0, -1).dot(fwd)).normalized()
	var np := c + nd * (R - 1 * k)
	mhud.draw_circle(np, 11 * k, Color(0.05, 0.05, 0.05, 0.95))
	mhud.draw_string(font_b, np + Vector2(-6, 6) * k, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), Color.WHITE)
