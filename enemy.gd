# Enemy soldier (red uniform). The body is built from simple shapes and animated in code:
# walking, running, standing guard, shouldering the rifle, firing with flash and recoil, hit flinch, falling dead.
# Patrols, spots the player, aims, fires bursts, takes cover, dies.
extends CharacterBody3D

const GUNS := ["JAWAN", "FATEH", "SHAHEEN", "GHAZI", "JAWAN"]

var main: Node
var model: Node3D
var gun: Node3D
var gun_key := "JAWAN"
var muzzle := Vector3.ZERO
var gi := {}
var health := 1.0
var dead := false
var state := "patrol"
var a_pos := Vector3.ZERO
var b_pos := Vector3.ZERO
var going_b := true
var t := 0.0
var shots_left := 0
var shot_t := 0.0
var snd: AudioStreamPlayer3D
var rng := RandomNumberGenerator.new()
var cur_anim := ""          # which pose is playing: walk / idle / alert / aim / dead (for the tests and HUD)
var respawns := true        # range soldiers come back, mission soldiers do not
var mission: Node = null
var view_dist := 70.0
var flash: Node3D
var flash_light: OmniLight3D
var flash_t := 0.0

# body
var hips: Node3D
var spine: Node3D
var head: Node3D
var gun_mount: Node3D
var legs := []              # [hip joint, knee joint, side]
var arms := []              # [shoulder joint, elbow joint, side]
var walk_ph := 0.0
var aim_k := 0.0
var kick := 0.0
var flinch := 0.0
var death_k := 0.0
var death_kind := 0
var look_pitch := 0.0

const UPPER := 0.3
const LOWER := 0.29
const THIGH := 0.45
const SHIN := 0.45

static var _mats := {}

func setup(m: Node, pa: Vector3, pb: Vector3):
	main = m; a_pos = pa; b_pos = pb
	rng.randomize()
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.32; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9; add_child(cs)
	_build_body()
	gun_key = GUNS[rng.randi() % GUNS.size()]
	var w: Dictionary = main.W[gun_key]
	gun = load("res://models/guns/%s.glb" % w["model"]).instantiate(); gun_mount.add_child(gun)
	GunMat.dress(gun)
	gi = main.GUN_INFO.get(gun_key, {})
	var g := _gv("grip")
	gun.position = -g          # the mount point is the grip
	muzzle = _gv("muzzle")
	# muzzle flash (camera-facing star) and its light
	flash = Node3D.new(); gun.add_child(flash); flash.position = muzzle; flash.visible = false
	var bb := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.42, 0.42); bb.mesh = qm
	bb.material_override = FlashFX.billboard(); bb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(bb); bb.position = Vector3(0, 0, -0.08)
	flash_light = OmniLight3D.new(); flash_light.light_color = Color(1, 0.8, 0.45); flash_light.omni_range = 4.0; flash_light.light_energy = 0.0
	gun.add_child(flash_light); flash_light.position = muzzle
	snd = AudioStreamPlayer3D.new(); snd.unit_size = 12.0; snd.max_distance = 300.0; add_child(snd); snd.position.y = 1.4
	_anim("walk")
	global_position = pa

func _gv(k: String) -> Vector3:
	var a = gi.get(k)
	return Vector3.ZERO if a == null else Vector3(a[0], a[1], a[2])

# ---------------------------------------------------------------- body
static func _mat(name: String) -> StandardMaterial3D:
	if _mats.has(name): return _mats[name]
	var m := StandardMaterial3D.new(); m.roughness = 0.85
	match name:
		"camo":
			var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
			var n := FastNoiseLite.new(); n.seed = 3; n.frequency = 0.07
			var n2 := FastNoiseLite.new(); n2.seed = 11; n2.frequency = 0.09
			for y in 64:
				for x in 64:
					var a := n.get_noise_2d(x, y); var b := n2.get_noise_2d(x, y)
					var c := Color(0.42, 0.1, 0.08)
					if a > 0.1: c = Color(0.28, 0.06, 0.05)
					if b > 0.25: c = Color(0.55, 0.2, 0.13)
					if a < -0.35: c = Color(0.12, 0.05, 0.04)
					img.set_pixel(x, y, c)
			m.albedo_texture = ImageTexture.create_from_image(img); m.uv1_triplanar = true; m.uv1_scale = Vector3(4, 4, 4)
		"vest": m.albedo_color = Color(0.09, 0.08, 0.08)
		"pouch": m.albedo_color = Color(0.16, 0.12, 0.1)
		"helmet": m.albedo_color = Color(0.3, 0.06, 0.05); m.roughness = 0.6
		"band": m.albedo_color = Color(0.85, 0.12, 0.08); m.emission_enabled = true; m.emission = Color(0.4, 0.03, 0.02)
		"skin": m.albedo_color = Color(0.62, 0.45, 0.34)
		"mask": m.albedo_color = Color(0.07, 0.07, 0.07)
		"boot": m.albedo_color = Color(0.06, 0.05, 0.05)
		"glove": m.albedo_color = Color(0.1, 0.09, 0.08)
	_mats[name] = m
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: String, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = _mat(mat)
	mi.position = pos; mi.rotation_degrees = rot; mi.scale = scl; parent.add_child(mi)
	return mi

func _boxm(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = s; return b

func _capm(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = h; c.radial_segments = 10; c.rings = 3; return c

func _build_body():
	model = Node3D.new(); add_child(model)
	hips = Node3D.new(); hips.position.y = 0.95; model.add_child(hips)
	_mesh(hips, _boxm(Vector3(0.34, 0.18, 0.22)), "camo", Vector3(0, 0, 0))
	_mesh(hips, _boxm(Vector3(0.36, 0.05, 0.24)), "vest", Vector3(0, 0.07, 0))          # belt
	spine = Node3D.new(); spine.position.y = 0.08; hips.add_child(spine)
	_mesh(spine, _boxm(Vector3(0.38, 0.5, 0.23)), "camo", Vector3(0, 0.27, 0))
	_mesh(spine, _boxm(Vector3(0.41, 0.36, 0.28)), "vest", Vector3(0, 0.3, 0))
	for px in [-0.12, 0.0, 0.12]:
		_mesh(spine, _boxm(Vector3(0.09, 0.12, 0.05)), "pouch", Vector3(px, 0.2, -0.16))
	_mesh(spine, _boxm(Vector3(0.3, 0.34, 0.12)), "pouch", Vector3(0, 0.3, 0.19))        # back pack
	_mesh(spine, _boxm(Vector3(0.1, 0.06, 0.29)), "band", Vector3(0.21, 0.44, 0), Vector3(0, 0, 0))   # red shoulder mark
	head = Node3D.new(); head.position = Vector3(0, 0.6, 0); spine.add_child(head)
	var sph := SphereMesh.new(); sph.radius = 0.11; sph.height = 0.24
	_mesh(head, sph, "skin", Vector3(0, 0.08, 0))
	var mask := SphereMesh.new(); mask.radius = 0.112; mask.height = 0.15; mask.is_hemisphere = false
	_mesh(head, mask, "mask", Vector3(0, 0.02, -0.005), Vector3.ZERO, Vector3(1, 0.7, 1))
	var helm := SphereMesh.new(); helm.radius = 0.135; helm.height = 0.18; helm.is_hemisphere = true
	_mesh(head, helm, "helmet", Vector3(0, 0.12, 0.0))
	var band := CylinderMesh.new(); band.top_radius = 0.137; band.bottom_radius = 0.137; band.height = 0.025
	_mesh(head, band, "band", Vector3(0, 0.135, 0))
	_mesh(head, _boxm(Vector3(0.16, 0.035, 0.02)), "mask", Vector3(0, 0.1, -0.105))    # goggles strip
	# neck
	_mesh(spine, _capm(0.055, 0.14), "camo", Vector3(0, 0.56, 0))
	# arms
	for side in [-1.0, 1.0]:
		var sh := Node3D.new(); sh.position = Vector3(0.24 * side, 0.48, 0); spine.add_child(sh)
		_mesh(sh, _capm(0.058, UPPER + 0.06), "camo", Vector3(0, -UPPER * 0.5, 0))
		var el := Node3D.new(); el.position = Vector3(0, -UPPER, 0); sh.add_child(el)
		_mesh(el, _capm(0.05, LOWER + 0.04), "camo", Vector3(0, -LOWER * 0.5, 0))
		_mesh(el, _boxm(Vector3(0.07, 0.1, 0.05)), "glove", Vector3(0, -LOWER - 0.04, 0))
		arms.append([sh, el, side])
	# legs
	for side in [-1.0, 1.0]:
		var hp := Node3D.new(); hp.position = Vector3(0.1 * side, -0.05, 0); hips.add_child(hp)
		_mesh(hp, _capm(0.075, THIGH + 0.08), "camo", Vector3(0, -THIGH * 0.5, 0))
		var kn := Node3D.new(); kn.position = Vector3(0, -THIGH, 0); hp.add_child(kn)
		_mesh(kn, _capm(0.062, SHIN + 0.04), "camo", Vector3(0, -SHIN * 0.5, 0))
		_mesh(kn, _boxm(Vector3(0.11, 0.1, 0.26)), "boot", Vector3(0, -SHIN - 0.0, -0.05))
		legs.append([hp, kn, side])
	gun_mount = Node3D.new(); spine.add_child(gun_mount)

# two-bone arm: point the upper arm and forearm so the hand reaches the target (in spine space)
func _ik_arm(a: Array, target_spine: Vector3):
	var sh: Node3D = a[0]; var el: Node3D = a[1]; var side: float = a[2]
	var s0 := sh.position
	var d := target_spine - s0
	var L := clampf(d.length(), 0.05, UPPER + LOWER - 0.001)
	var cos_a := (UPPER * UPPER + L * L - LOWER * LOWER) / (2.0 * UPPER * L)
	var ang_a := acos(clampf(cos_a, -1.0, 1.0))
	var cos_b := (UPPER * UPPER + LOWER * LOWER - L * L) / (2.0 * UPPER * LOWER)
	var ang_b := acos(clampf(cos_b, -1.0, 1.0))
	var dir := d.normalized()
	# elbow points down and out
	var pole := (Vector3(side * 0.6, -1.0, 0.25)).normalized()
	var n := dir.cross(pole).normalized()
	if n.length() < 0.01: n = Vector3.RIGHT
	var upper_dir := dir.rotated(n, -ang_a) if side > 0 else dir.rotated(n, -ang_a)
	# local -Y of the shoulder points along the upper arm
	sh.basis = _basis_down(upper_dir)
	var elbow_world := s0 + upper_dir * UPPER
	var fore := (target_spine - elbow_world).normalized()
	el.basis = sh.basis.inverse() * _basis_down(fore)

func _basis_down(dir: Vector3) -> Basis:
	var y := -dir.normalized()
	var x := y.cross(Vector3.FORWARD) if absf(y.dot(Vector3.FORWARD)) < 0.95 else y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

# ---------------------------------------------------------------- animation (every frame)
func _anim(n: String):
	cur_anim = n

func _animate(delta: float, speed: float):
	var aiming := state in ["aim", "fire"]
	aim_k = move_toward(aim_k, 1.0 if aiming else 0.0, delta * 4.0)
	kick = move_toward(kick, 0.0, delta * 9.0)
	flinch = move_toward(flinch, 0.0, delta * 3.0)
	if dead:
		death_k = minf(death_k + delta * 1.6, 1.0)
		_pose_dead(delta)
		return
	walk_ph += delta * speed * 4.2
	var sw := sin(walk_ph) * clampf(speed / 1.4, 0.0, 1.6)
	# legs
	for l in legs:
		var hp: Node3D = l[0]; var kn: Node3D = l[1]; var side: float = l[2]
		var s := sw * side
		hp.rotation = Vector3(deg_to_rad(-28.0 * s), 0, 0)
		kn.rotation = Vector3(deg_to_rad(maxf(0.0, 35.0 * s) + 6.0 + 10.0 * aim_k), 0, 0)
	hips.position.y = 0.95 - absf(sin(walk_ph)) * 0.03 * clampf(speed, 0, 1) - aim_k * 0.04
	# torso: leans into the rifle when aiming, flinches when hit
	spine.rotation = Vector3(deg_to_rad(-4.0 * aim_k - 12.0 * flinch + 3.0 * kick), deg_to_rad(-20.0 * aim_k), deg_to_rad(sin(walk_ph) * 2.0))
	head.rotation = Vector3(deg_to_rad(look_pitch * aim_k * 57.0 * 0.5), deg_to_rad(20.0 * aim_k), 0)
	# rifle: low ready while walking, shouldered when aiming (stock at the right shoulder)
	var low := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-35), deg_to_rad(25), deg_to_rad(10))), Vector3(0.05, 0.12, -0.25))
	var up := Transform3D(Basis.from_euler(Vector3(look_pitch, deg_to_rad(20.0), 0)), Vector3(0.13, 0.4, -0.2))
	var gt := low.interpolate_with(up, aim_k)
	gt.origin += gt.basis.z * kick * 0.05
	gt.basis = gt.basis * Basis(Vector3.RIGHT, kick * 0.12)
	gun_mount.transform = gt
	# hands on the gun: right on the grip, left on the fore grip
	var grip := gun_mount.transform * Vector3.ZERO
	var fore := gun_mount.transform * (_gv("fore") - _gv("grip"))
	for a in arms:
		_ik_arm(a, grip if a[2] > 0 else fore)

func _pose_dead(_delta: float):
	var e := 1.0 - pow(1.0 - death_k, 3.0)
	var fall_dir: float = [-1.0, 1.0, -1.0][death_kind]           # backwards / forwards / backwards twisting
	model.rotation = Vector3(deg_to_rad(88.0 * e * fall_dir), deg_to_rad(25.0 * e if death_kind == 2 else 0.0), deg_to_rad(10.0 * e))
	model.position.y = 0.12 * e
	model.position.z = 0.45 * e * fall_dir
	for l in legs:
		var hp: Node3D = l[0]; var kn: Node3D = l[1]
		hp.rotation = Vector3(deg_to_rad(-20.0 * e * l[2]), 0, deg_to_rad(8.0 * l[2] * e))
		kn.rotation = Vector3(deg_to_rad(40.0 * e), 0, 0)
	spine.rotation = Vector3(deg_to_rad(10.0 * e * fall_dir), 0, 0)
	for a in arms:
		var sh: Node3D = a[0]; var el: Node3D = a[1]
		sh.rotation = Vector3(deg_to_rad(-60.0 * e), 0, deg_to_rad(70.0 * e * a[2]))
		el.rotation = Vector3(deg_to_rad(-30.0 * e), 0, 0)
	if gun.get_parent() == gun_mount:
		gun_mount.transform = gun_mount.transform.interpolate_with(Transform3D(Basis.from_euler(Vector3(0, 0, 1.4)), Vector3(0.45, -0.6, 0.0)), 0.1)

# ---------------------------------------------------------------- AI
func _player_visible() -> bool:
	var p: Vector3 = main.cam.global_position
	var from := global_position + Vector3(0, 1.6, 0)
	if from.distance_to(p) > view_dist:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, p)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or r["collider"] == main.player

func _face(p: Vector3, delta: float):
	var d := p - global_position; d.y = 0
	if d.length() < 0.01:
		return
	var target := atan2(-d.x, -d.z) + deg_to_rad(20.0) * aim_k     # body turns a little side-on to shoulder the rifle
	rotation.y = lerp_angle(rotation.y, target, clampf(delta * 6.0, 0.0, 1.0))
	var h: float = main.cam.global_position.y - (global_position.y + 1.45)
	look_pitch = clampf(atan2(h, Vector2(d.x, d.z).length()), -0.8, 0.8)

func _process(delta: float):
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash.visible = false
			flash_light.light_energy = 0.0
	if model and (dead or main != null):
		var sp := Vector2(velocity.x, velocity.z).length()
		_animate(delta, sp)

func _physics_process(delta: float):
	if dead or main == null:
		return
	t += delta
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	else:
		velocity.y = 0.0
	var sees: bool = main.enemies_on and main.player_alive and _player_visible()
	match state:
		"patrol":
			var goal := b_pos if going_b else a_pos
			var d := goal - global_position; d.y = 0
			if d.length() < 0.4:
				going_b = not going_b
				state = "wait"; t = 0.0; _anim("idle")
			else:
				var v := d.normalized() * 1.4
				velocity.x = v.x; velocity.z = v.z
				_face(goal, delta); _anim("walk")
			if sees and rng.randf() < delta * 1.5:
				_spot()
		"wait":
			velocity.x = 0; velocity.z = 0
			if t > 2.0:
				state = "patrol"
			if sees and rng.randf() < delta * 2.0:
				_spot()
		"aim":
			velocity.x = 0; velocity.z = 0
			_face(main.cam.global_position, delta)
			if t > 0.7:
				state = "fire"; t = 0.0; shots_left = rng.randi_range(3, 8); shot_t = 0.0
		"fire":
			velocity.x = 0; velocity.z = 0
			_face(main.cam.global_position, delta)
			shot_t -= delta
			if shot_t <= 0.0 and shots_left > 0:
				shots_left -= 1
				shot_t = 60.0 / float(main.W[gun_key]["rpm"]) * (1.3 if int(main.W[gun_key]["burst"]) > 1 else 2.5)
				_shoot()
			if shots_left <= 0:
				state = "cover"; t = 0.0; _anim("alert")
		"cover":
			velocity.x = 0; velocity.z = 0
			_face(main.cam.global_position, delta)
			if t > rng.randf_range(0.8, 2.0):
				if sees:
					state = "aim"; t = 0.0; _anim("aim")
				else:
					state = "patrol"
	move_and_slide()

func _spot():
	state = "aim"; t = 0.0; _anim("aim")
	main._play3d("enemy_spot_%d" % (1 + rng.randi() % 3), global_position, -6.0)
	if mission: mission.enemy_spotted(self)

# heard the alarm: turn towards the player and get ready
func alert():
	if dead or state in ["aim", "fire", "cover"]: return
	state = "cover"; t = 0.0; _anim("alert")

func _shoot():
	var w: Dictionary = main.W[gun_key]
	var from := gun.global_transform * muzzle
	var target: Vector3 = main.cam.global_position + Vector3(0, -0.3, 0)
	var dist := from.distance_to(target)
	# enemies miss more far away
	var hit_chance := clampf(0.42 - dist * 0.006, 0.1, 0.42)
	var pellets := int(w["pellets"])
	for p in maxi(1, mini(pellets, 3)):
		var aim := target
		if rng.randf() > hit_chance:
			aim += Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.6, 2.0)
		var dir := (aim - from).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 200.0)
		q.exclude = [get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		var end := from + dir * 200.0
		if not r.is_empty():
			end = r["position"]
			if r["collider"] == main.player:
				main.damage_player(float(w["damage"]) * float(pellets) / float(maxi(1, mini(pellets, 3))) * 15.0)
			else:
				main._decal(r["collider"] as Node3D, r["position"], r["normal"])
		main._tracer(from, end)
	flash.visible = true; flash.rotation.z = rng.randf() * TAU
	flash_light.light_energy = 2.0; flash_t = 0.07
	kick = 1.0
	main._play3d(str(w["shot"]), from, -2.0)

func hit(damage: float, point: Vector3, _normal: Vector3, _dir: Vector3):
	if dead:
		return
	var head_hit := point.y - global_position.y > 1.5
	health -= damage * (3.0 if head_hit else 1.0)
	flinch = 1.0
	main._play3d("enemy_hit_%d" % (1 + rng.randi() % 3), point, -4.0)
	main._on_target_hit(25 if head_hit else 10, head_hit)
	if health <= 0.0:
		die()
	elif state == "patrol" or state == "wait":
		_spot()

func die():
	dead = true
	velocity = Vector3.ZERO
	death_k = 0.0; death_kind = rng.randi() % 3
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).disabled = true
	_anim("dead")
	flash.visible = false; flash_light.light_energy = 0.0
	main._play3d("enemy_death_%d" % (1 + rng.randi() % 3), global_position + Vector3.UP, -2.0)
	get_tree().create_timer(0.7).timeout.connect(func(): main._play3d("bodyfall", global_position, -4.0))
	main.kills += 1
	if respawns:
		get_tree().create_timer(7.0).timeout.connect(respawn)

func respawn():
	dead = false; health = 1.0; state = "patrol"; going_b = true; death_k = 0.0
	model.rotation = Vector3.ZERO; model.position = Vector3.ZERO
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).disabled = false
	global_position = a_pos
	_anim("walk")
