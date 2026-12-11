# First-person arms and gun. Everything here is built and animated in code:
# camo sleeves and gloves follow the gun (right hand on the grip, left hand on the fore grip),
# and every gun type has its own draw, fire, reload, bolt / pump and run motion.
extends Node3D

var gun: Node3D
var info := {}
var kind := "rifle"
var parts := {}             # "mag" / "bolt" / "round" -> [MeshInstance3D]
var part_rest := {}         # MeshInstance3D -> rest transform
var flash: Node3D
var flash_light: OmniLight3D

# motion state
var mode := ""              # draw / idle / run / fire / reload / holster / cycle
var t := 0.0
var dur := 0.5
var kick := 0.0             # recoil spring
var kick_v := 0.0
var bolt_k := 0.0           # 0..1 how far the bolt / slide / pump is back
var cycle_t := -1.0         # bolt-action / pump after a shot
var run_k := 0.0
var aim_k := 0.0
var bob_t := 0.0
var sway := Vector2.ZERO
var shells := []
var rng := RandomNumberGenerator.new()

# arms
var r_hand: Node3D
var l_hand: Node3D
var r_arm: MeshInstance3D
var l_arm: MeshInstance3D
var r_cuff: MeshInstance3D
var l_cuff: MeshInstance3D
const R_ELBOW := Vector3(0.32, -0.46, 0.18)
const L_ELBOW := Vector3(-0.26, -0.5, 0.02)

var camo_mat: StandardMaterial3D
var glove_mat: StandardMaterial3D

func _ready():
	rng.randomize()
	camo_mat = StandardMaterial3D.new(); camo_mat.albedo_texture = _camo_tex(); camo_mat.roughness = 0.9; camo_mat.uv1_triplanar = true; camo_mat.uv1_scale = Vector3(9, 9, 9)
	glove_mat = StandardMaterial3D.new(); glove_mat.albedo_color = Color(0.09, 0.09, 0.08); glove_mat.roughness = 0.8
	r_arm = _sleeve(); l_arm = _sleeve()
	r_cuff = _cuff(); l_cuff = _cuff()
	r_hand = _hand(false); l_hand = _hand(true)
	# flag patch on the right sleeve
	var patch := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.055, 0.037); patch.mesh = q
	var pm := StandardMaterial3D.new(); pm.albedo_texture = load("res://art/flag.png"); pm.roughness = 0.9; pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch.material_override = pm; patch.name = "patch"; r_arm.add_child(patch)
	patch.position = Vector3(0.0, 0.3, 0.05); patch.rotation_degrees = Vector3(0, 0, 90)

# ---------------------------------------------------------------- building
func _camo_tex() -> ImageTexture:
	# woodland camo in Pakistan army colours, made from noise
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var n1 := FastNoiseLite.new(); n1.seed = 7; n1.frequency = 0.035
	var n2 := FastNoiseLite.new(); n2.seed = 21; n2.frequency = 0.05
	var cols := [Color(0.36, 0.38, 0.24), Color(0.22, 0.26, 0.15), Color(0.42, 0.33, 0.21), Color(0.13, 0.14, 0.1)]
	for y in 128:
		for x in 128:
			var a := n1.get_noise_2d(x, y); var b := n2.get_noise_2d(x + 300, y)
			var c: Color = cols[0]
			if a > 0.12: c = cols[1]
			if b > 0.2: c = cols[2]
			if a < -0.3 and b < 0.0: c = cols[3]
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _sleeve() -> MeshInstance3D:
	var m := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = 0.042; c.bottom_radius = 0.05; c.height = 1.0; c.radial_segments = 14; c.rings = 1
	m.mesh = c; m.material_override = camo_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m); return m

func _cuff() -> MeshInstance3D:
	var m := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = 0.045; c.bottom_radius = 0.046; c.height = 0.03; c.radial_segments = 14
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.17, 0.19, 0.12); mat.roughness = 0.9
	m.mesh = c; m.material_override = mat; add_child(m); return m

func _hand(left: bool) -> Node3D:
	# glove: palm, four bent fingers and a thumb. Local -Z points from the wrist to the knuckles.
	var h := Node3D.new(); add_child(h)
	var palm := _box(Vector3(0.075, 0.03, 0.085), Vector3(0, 0, -0.045)); h.add_child(palm)
	var fingers := _box(Vector3(0.072, 0.024, 0.06), Vector3(0, -0.03, -0.095)); fingers.rotation_degrees.x = 70; h.add_child(fingers)
	var tips := _box(Vector3(0.068, 0.02, 0.035), Vector3(0, -0.07, -0.085)); tips.rotation_degrees.x = 140; h.add_child(tips)
	var thumb := _box(Vector3(0.022, 0.022, 0.06), Vector3(-0.045 if not left else 0.045, 0.005, -0.06)); thumb.rotation_degrees.y = 25 if not left else -25; h.add_child(thumb)
	return h

func _box(sz: Vector3, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = sz; m.mesh = b; m.position = pos
	m.material_override = glove_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# ---------------------------------------------------------------- gun
func set_gun(g: Node3D, gi: Dictionary, flash_scale: float, silent: bool):
	if gun: gun.queue_free()
	gun = g; info = gi; kind = str(gi.get("kind", "rifle"))
	add_child(gun)
	parts = GunMat.dress(gun)
	part_rest.clear()
	for p in parts:
		for mi in parts[p]: part_rest[mi] = (mi as Node3D).transform
	for p in ["round"]:
		if parts.has(p):
			for mi in parts[p]: (mi as Node3D).visible = kind == "launcher"
	# muzzle flash: two crossed star planes and a front star, all made in a shader
	flash = Node3D.new(); gun.add_child(flash); flash.position = _v("muzzle"); flash.visible = false
	if not silent:
		for i in 3:
			var mi := MeshInstance3D.new(); var q := QuadMesh.new()
			q.size = Vector2(0.11, 0.11) * flash_scale if i == 2 else Vector2(0.09, 0.22) * flash_scale
			mi.mesh = q; mi.material_override = FlashFX.material(i == 2); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flash.add_child(mi)
			if i == 0: mi.rotation_degrees = Vector3(90, 0, 0); mi.position.z = -0.1 * flash_scale
			elif i == 1: mi.rotation_degrees = Vector3(90, 90, 0); mi.position.z = -0.1 * flash_scale; mi.rotation_degrees = Vector3(0, 90, 90)
	bolt_k = 0.0; kick = 0.0; cycle_t = -1.0
	for s in shells: s[0].queue_free()
	shells.clear()
	draw_gun()

func _v(key: String, def := Vector3.ZERO) -> Vector3:
	var a = info.get(key)
	if a == null: return def
	return Vector3(a[0], a[1], a[2])

func muzzle_global() -> Vector3:
	return gun.global_transform * _v("muzzle")

# ---------------------------------------------------------------- actions
func draw_gun(seconds := 0.45):
	mode = "draw"; t = 0.0; dur = seconds

func holster(seconds := 0.35):
	mode = "holster"; t = 0.0; dur = seconds

func reload(seconds: float):
	mode = "reload"; t = 0.0; dur = maxf(seconds, 0.6)
	cycle_t = -1.0

func fire(power: float):
	kick_v += 3.0 + power * 1.6
	if kind == "pistol" or kind == "smg" or gun.name == "jawan" or kind == "lmg":
		bolt_k = 1.0                 # slide / bolt slams back and springs forward
	if kind == "shotgun" or kind == "sniper":
		cycle_t = 0.0               # pump / work the bolt after the shot
	if mode in ["idle", "run", "fire"]:
		mode = "fire"; t = 0.0; dur = 0.12
	if flash and flash.get_child_count() > 0:
		flash.visible = true; flash.rotation.z = rng.randf() * TAU
	if kind != "launcher" and kind != "shotgun" and kind != "sniper":
		_eject(false)
	elif kind == "shotgun":
		pass

func hide_flash():
	if flash: flash.visible = false

func busy() -> bool:
	return mode in ["draw", "reload", "holster"] or cycle_t >= 0.0

func _eject(red: bool):
	var m := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = 0.006 if not red else 0.011; c.bottom_radius = c.top_radius; c.height = 0.028 if not red else 0.06; m.mesh = c
	m.material_override = GunMat.get_mat("brass") if not red else _red_mat()
	add_child(m)
	m.global_position = gun.global_transform * _v("eject")
	var v := gun.global_transform.basis * Vector3(rng.randf_range(1.2, 1.8), rng.randf_range(0.8, 1.3), rng.randf_range(-0.1, 0.4))
	shells.append([m, v, 0.0, Vector3(rng.randf_range(-20, 20), rng.randf_range(-20, 20), rng.randf_range(-20, 20))])

var _red: StandardMaterial3D
func _red_mat() -> StandardMaterial3D:
	if _red == null:
		_red = StandardMaterial3D.new(); _red.albedo_color = Color(0.65, 0.08, 0.06); _red.roughness = 0.5
	return _red

# ---------------------------------------------------------------- per frame
func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _seg(x: float, a: float, b: float) -> float:
	return _ease((x - a) / (b - a))

func step(delta: float, speed: float, on_floor: bool, running: bool, aim: float, look_d: Vector2):
	t += delta
	if mode in ["draw", "fire"] and t >= dur: mode = "idle"
	if mode == "reload" and t >= dur: mode = "idle"
	# recoil spring
	# recoil spring, in small steps so it stays stable at any frame rate
	var left := minf(delta, 0.25)
	while left > 0.0:
		var h := minf(left, 1.0 / 240.0)
		kick_v += (-kick * 220.0 - kick_v * 22.0) * h
		kick += kick_v * h
		left -= h
	kick = clampf(kick, -0.5, 1.5)
	bolt_k = maxf(0.0, bolt_k - delta * 14.0)
	run_k = move_toward(run_k, 1.0 if running and mode in ["idle", "fire"] else 0.0, delta * 5.0)
	aim_k = aim
	if on_floor and speed > 0.5: bob_t += delta * speed * 1.7
	sway = sway.lerp(look_d * -0.0009, clampf(delta * 8.0, 0, 1))
	_pose(delta)
	_shells(delta)

func _hip() -> Transform3D:
	# where the gun sits in front of the eye (camera at the origin, looking down -Z)
	var g := _v("grip")
	var spot := Vector3(0.19, -0.22, -0.22)
	if kind == "pistol": spot = Vector3(0.15, -0.17, -0.46)
	if kind == "smg": spot = Vector3(0.18, -0.21, -0.3)
	if kind == "launcher": spot = Vector3(0.22, -0.2, -0.12)
	var b := Basis.from_euler(Vector3(deg_to_rad(1.5), deg_to_rad(-1.0), deg_to_rad(-1.5)))
	return Transform3D(b, spot - b * g)

func _aim() -> Transform3D:
	var s := _v("sight")
	var d := -0.30 if kind == "pistol" else -0.16
	if kind == "sniper": d = -0.12
	return Transform3D(Basis.IDENTITY, Vector3(0, -0.012, d) - s)

func _pose(delta: float):
	if gun == null: return
	var x := clampf(t / dur, 0.0, 1.0)
	var tf := _hip().interpolate_with(_aim(), _ease(aim_k))
	var off := Vector3.ZERO; var rot := Vector3.ZERO     # degrees
	# idle breathing + walk bob
	var bob := sin(bob_t * 2.0) * 0.006 * (1.0 - aim_k * 0.8)
	off += Vector3(cos(bob_t) * 0.006 * (1.0 - aim_k * 0.8), bob - absf(sin(bob_t)) * 0.004, 0)
	off.y += sin(Time.get_ticks_msec() * 0.0017) * 0.0025
	off += Vector3(sway.x, sway.y, 0)
	# running: gun turned down and across
	rot += Vector3(-14, 28, 10) * run_k; off += Vector3(-0.04, -0.06, 0.04) * run_k
	# recoil
	off.z += kick * 0.05; rot.x += kick * 9.0
	var lhand := "fore"; var lpos_extra := Vector3.ZERO
	var mag_off := Vector3.ZERO; var mag_vis := true; var mag_on_hand := false
	var bolt_pull := bolt_k
	var round_vis := kind == "launcher"
	var r_on_bolt := 0.0
	match mode:
		"draw":
			var e := _ease(x)
			off += Vector3(0.05, -0.32, 0.12) * (1.0 - e); rot += Vector3(-50, 10, -20) * (1.0 - e)
		"holster":
			var e := _ease(x)
			off += Vector3(0.05, -0.32, 0.12) * e; rot += Vector3(-50, 10, -20) * e
		"reload":
			_reload_pose(x)
			off += _r_off; rot += _r_rot
			lhand = _r_l; lpos_extra = _r_lx; mag_off = _r_mag; mag_vis = _r_magvis; mag_on_hand = _r_maghand
			bolt_pull = maxf(bolt_pull, _r_bolt); round_vis = _r_round
	# bolt action / pump after a shot
	if cycle_t >= 0.0:
		cycle_t += delta
		var cl := 0.75 if kind == "sniper" else 0.45
		var c := cycle_t / cl
		if kind == "sniper":
			r_on_bolt = _seg(c, 0.0, 0.25) * (1.0 - _seg(c, 0.8, 1.0))
			bolt_pull = maxf(bolt_pull, _seg(c, 0.3, 0.5) * (1.0 - _seg(c, 0.6, 0.8)))
			rot += Vector3(4, 0, 8) * r_on_bolt
			if c > 0.45 and c - delta / cl <= 0.45: _eject(false)
		else:
			bolt_pull = maxf(bolt_pull, _seg(c, 0.1, 0.45) * (1.0 - _seg(c, 0.55, 0.9)))
			rot.x += 3.0 * sin(c * PI)
			if c > 0.45 and c - delta / cl <= 0.45: _eject(true)
		if c >= 1.0: cycle_t = -1.0
	var base := tf
	var b := Basis.from_euler(rot * (PI / 180.0))
	# turn around the magazine well, not the grip, so the long guns do not swing into the camera
	var piv := _mag_center() if kind != "launcher" else _v("fore")
	var turn := Transform3D(Basis.IDENTITY, piv) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -piv)
	var gt := Transform3D(base.basis, base.origin + off) * turn
	gun.transform = gt
	# moving parts
	for mi in parts.get("bolt", []):
		var rest: Transform3D = part_rest[mi]
		var dir := _v("bolt_dir", Vector3(0, 0, 1))
		mi.transform = Transform3D(rest.basis, rest.origin + dir * float(info.get("bolt_travel", 0.05)) * bolt_pull)
	for mi in parts.get("mag", []):
		var rest: Transform3D = part_rest[mi]
		mi.visible = mag_vis
		if mag_on_hand:
			# magazine follows the left hand: placed so its top is in the palm
			mi.transform = Transform3D(rest.basis, rest.origin + mag_off)
		else:
			mi.transform = Transform3D(rest.basis, rest.origin + mag_off)
	for mi in parts.get("round", []):
		var rest: Transform3D = part_rest[mi]
		mi.visible = round_vis
		mi.transform = Transform3D(rest.basis, rest.origin + _r_roundoff)
	# hands
	var grip := gt * _v("grip")
	var gb := gt.basis
	var r_target := grip
	if r_on_bolt > 0.0:
		r_target = grip.lerp(gt * (_v("bolt_hand") + _v("bolt_dir", Vector3(0, 0, 1)) * float(info.get("bolt_travel", 0.05)) * bolt_pull), r_on_bolt)
	_place_hand(r_hand, r_arm, r_cuff, R_ELBOW + Vector3(0, 0, kick * 0.03), r_target, gb, false)
	var l_target: Vector3
	match lhand:
		"fore": l_target = gt * _v("fore")
		"mag": l_target = gt * (_mag_center() + mag_off)
		"bolt": l_target = gt * (_v("bolt_hand", _v("fore")) + _v("bolt_dir", Vector3(0, 0, 1)) * float(info.get("bolt_travel", 0.05)) * bolt_pull)
		"low": l_target = Vector3(-0.15, -0.55, -0.25)
		"port": l_target = gt * (_v("eject") + Vector3(0.02, -0.03, 0.0))
		"pump": l_target = gt * (_v("fore") + _v("bolt_dir", Vector3(0, 0, 1)) * float(info.get("bolt_travel", 0.05)) * bolt_pull)
		_: l_target = gt * _v("fore")
	l_target += lpos_extra
	if kind == "shotgun" and lhand == "fore":
		l_target = gt * (_v("fore") + _v("bolt_dir", Vector3(0, 0, 1)) * float(info.get("bolt_travel", 0.05)) * bolt_pull)
	_place_hand(l_hand, l_arm, l_cuff, L_ELBOW, l_target, gb, true)

func _mag_center() -> Vector3:
	var ms: Array = parts.get("mag", [])
	if ms.is_empty(): return _v("fore")
	var mi: MeshInstance3D = ms[0]
	return part_rest[mi] * mi.get_aabb().get_center()

func _place_hand(h: Node3D, arm: MeshInstance3D, cuff: MeshInstance3D, elbow: Vector3, target: Vector3, gb: Basis, left: bool):
	# the wrist sits a little behind the grip point, the palm wraps around it
	var fwd := (target - elbow).normalized()
	var up := gb.y
	if absf(fwd.dot(up)) > 0.95: up = gb.z
	var side := fwd.cross(up).normalized()
	up = side.cross(fwd).normalized()
	var hb := Basis(side, up, -fwd)
	# palm faces the grip: turn the hand so fingers wrap from the side
	hb = hb * Basis(Vector3(0, 0, 1), deg_to_rad(70.0 if not left else -70.0))
	var wrist := target - fwd * 0.06 + up * 0.01
	h.transform = Transform3D(hb, wrist)
	var d := wrist - elbow
	var len := d.length()
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	arm.transform = Transform3D(Basis(x, y * len, z), elbow + d * 0.5)
	cuff.transform = Transform3D(Basis(x, y, z), wrist - y * 0.03)

# ---------------------------------------------------------------- reload choreography
var _r_off := Vector3.ZERO
var _r_rot := Vector3.ZERO
var _r_l := "fore"
var _r_lx := Vector3.ZERO
var _r_mag := Vector3.ZERO
var _r_magvis := true
var _r_maghand := false
var _r_bolt := 0.0
var _r_round := false
var _r_roundoff := Vector3.ZERO

func _reload_pose(x: float):
	_r_off = Vector3.ZERO; _r_rot = Vector3.ZERO; _r_l = "fore"; _r_lx = Vector3.ZERO; _r_mag = Vector3.ZERO
	_r_magvis = true; _r_maghand = false; _r_bolt = 0.0; _r_round = kind == "launcher"; _r_roundoff = Vector3.ZERO
	var md := _v("mag_dir", Vector3(0, -1, 0)).normalized()
	# the gun tips over so the magazine well faces the left hand
	var tilt := _seg(x, 0.0, 0.12) * (1.0 - _seg(x, 0.85, 1.0))
	match kind:
		"shotgun":
			_r_rot = Vector3(6, -2, 36) * tilt; _r_off = Vector3(-0.03, 0.08, -0.05) * tilt
			var n := 4
			var span := 0.75 / n
			var k := 0
			for i in n:
				if x >= 0.1 + i * span: k = i
			var lx := (x - 0.1 - k * span) / span
			if x < 0.1 or x > 0.85:
				_r_l = "fore"
			else:
				_r_l = "port"; _r_round = true
				_r_lx = Vector3(-0.02, -0.12, 0.06) * (1.0 - _seg(lx, 0.25, 0.7)) + Vector3(0, 0, 0) * _seg(lx, 0.7, 1.0)
				_r_roundoff = Vector3(0, -0.09, 0.05) * (1.0 - _seg(lx, 0.25, 0.75))
				if lx > 0.75: _r_round = false
			if x > 0.85:
				_r_bolt = _seg(x, 0.87, 0.93) * (1.0 - _seg(x, 0.94, 0.99))
		"launcher":
			_r_rot = Vector3(-12, 10, 10) * tilt; _r_off = Vector3(0.0, -0.08, 0.08) * tilt
			var bring := _seg(x, 0.15, 0.55)
			_r_round = x > 0.12
			_r_l = "mag"
			_r_roundoff = Vector3(-0.05, -0.35, 0.25) * (1.0 - bring)
			_r_mag = _r_roundoff
			if x > 0.65: _r_l = "fore"
		_:
			var pistol := kind == "pistol"
			# gun comes up, in towards the middle and rolls so the magazine well faces the left hand
			_r_rot = (Vector3(6, -2, 38) if not pistol else Vector3(10, -6, 26)) * tilt
			_r_off = (Vector3(-0.03, 0.09, -0.05) if not pistol else Vector3(-0.06, 0.11, 0.0)) * tilt
			# 0.12-0.30 left hand to the magazine and pulls it out; it drops away
			if x < 0.12:
				_r_l = "fore"
			elif x < 0.22:
				_r_l = "mag"
			elif x < 0.32:
				_r_l = "mag"; _r_maghand = true
				_r_mag = md * 0.11 * _seg(x, 0.22, 0.32)
			elif x < 0.42:
				_r_l = "low"; _r_magvis = false
			elif x < 0.58:
				# new magazine comes up from below, in the hand
				var u := _seg(x, 0.42, 0.58)
				_r_l = "mag"; _r_maghand = true
				_r_mag = md * 0.11 + Vector3(-0.05, -0.16, 0.06) * (1.0 - u)
			elif x < 0.68:
				_r_l = "mag"; _r_maghand = true
				_r_mag = md * 0.11 * (1.0 - _seg(x, 0.58, 0.66))
				_r_rot += Vector3(-3, 0, 0) * _seg(x, 0.64, 0.68)
			elif x < 0.88:
				if pistol:
					# slide release: pull the slide back and let it go
					_r_l = "fore"
					_r_bolt = _seg(x, 0.7, 0.78) * (1.0 - _seg(x, 0.8, 0.84))
				elif info.has("bolt_hand"):
					_r_l = "bolt"
					_r_bolt = _seg(x, 0.74, 0.8) * (1.0 - _seg(x, 0.82, 0.86))
				else:
					_r_l = "fore"
			else:
				_r_l = "fore"

func _shells(delta: float):
	var keep := []
	for s in shells:
		s[2] += delta
		s[1] += Vector3(0, -9.0, 0) * delta
		(s[0] as Node3D).position += s[1] * delta
		(s[0] as Node3D).rotation_degrees += s[3] * delta * 30.0
		if s[2] < 0.7: keep.append(s)
		else: (s[0] as Node3D).queue_free()
	shells = keep
