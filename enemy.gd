# Enemy soldier with soldier animations. Patrols, spots the player, aims, fires bursts, dies.
extends CharacterBody3D

const TS := 6.0                       # animation time units -> seconds
const A_IDLE := "b000_id203"
const A_ALERT := "b000_id137"
const A_AIM := "b000_id141"
const A_WALK := "b000_id57"
const DEATHS := ["b000_id55", "b000_id102", "b000_id201", "b000_id202", "b000_id204", "b000_id215"]
const GUNS := ["AK47", "M16A2", "MP5SD", "UZI", "SPAS12"]

var main: Node
var model: Node3D
var ap: AnimationPlayer
var skel: Skeleton3D
var gun: Node3D
var gun_key := "AK47"
var muzzle := Vector3.ZERO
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
var cur_anim := ""
var respawns := true      # range soldiers come back, mission soldiers do not
var mission: Node = null
var view_dist := 70.0
var flash: Node3D
var flash_light: OmniLight3D
var flash_t := 0.0
var gun_rest := Transform3D.IDENTITY

func setup(m: Node, pa: Vector3, pb: Vector3):
	main = m; a_pos = pa; b_pos = pb
	rng.randomize()
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.32; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9; add_child(cs)
	model = load("res://models/soldier.glb").instantiate(); add_child(model)
	model.position.y = 0.95                        # hips height: the model's origin is at the hips
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ap.get_animation_list():
		var an: Animation = ap.get_animation(n)
		if not (n in DEATHS):
			for k in an.get_track_count():
				if an.track_get_type(k) == Animation.TYPE_POSITION_3D: an.track_set_enabled(k, false)
		if n in [A_IDLE, A_ALERT, A_AIM, A_WALK]:
			an.loop_mode = Animation.LOOP_LINEAR
	ap.speed_scale = TS
	var hand := BoneAttachment3D.new(); hand.bone_name = "bone17"; skel.add_child(hand)
	gun_key = GUNS[rng.randi() % GUNS.size()]
	gun = load("res://models/%s.glb" % gun_key).instantiate(); hand.add_child(gun)
	var w: Dictionary = main.W[gun_key]
	if w.get("muzzle") != null:
		muzzle = Vector3(w["muzzle"][0], w["muzzle"][1], w["muzzle"][2])
	else:
		muzzle = Vector3(0, 0, -0.5)
	# turn the gun in the hand so that in the aiming pose it points straight ahead (where the soldier looks)
	ap.play(A_AIM, 0.0); ap.seek(0.3, true)
	var bi := skel.find_bone("bone17")
	var hand_in_me: Transform3D = (global_transform.affine_inverse() * skel.global_transform) * skel.get_bone_global_pose(bi)
	var hb := hand_in_me.basis.orthonormalized()
	gun.basis = hb.inverse() * Basis.IDENTITY
	gun.scale = Vector3.ONE / hand_in_me.basis.get_scale()
	# muzzle flash like the player's gun
	var fname = w.get("flash")
	if fname != null and ResourceLoader.exists("res://models/flash_%s.glb" % fname):
		flash = load("res://models/flash_%s.glb" % fname).instantiate()
		gun.add_child(flash); flash.position = muzzle; flash.visible = false
		flash.scale = Vector3.ONE * 0.5
		for c in flash.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
			var fm := ShaderMaterial.new(); fm.shader = main._flash_shader()
			if src: fm.set_shader_parameter("tex", src.albedo_texture)
			mi.material_override = fm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# plus a flash that always faces the camera, so the shot is seen from the front too (seen from every side)
	if flash:
		var src_tex: Texture2D = null
		for c in flash.find_children("*", "MeshInstance3D", true, false):
			var sm := (c as MeshInstance3D).material_override as ShaderMaterial
			if sm: src_tex = sm.get_shader_parameter("tex"); break
		var bb := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.45, 0.45); bb.mesh = qm
		var bm := ShaderMaterial.new(); bm.shader = main._flash_bb_shader(); bm.set_shader_parameter("tex", src_tex)
		bb.material_override = bm; bb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.add_child(bb); bb.position = Vector3(0, 0, -0.12) / 0.5
	flash_light = OmniLight3D.new(); flash_light.light_color = Color(1, 0.8, 0.45); flash_light.omni_range = 4.0; flash_light.light_energy = 0.0
	gun.add_child(flash_light); flash_light.position = muzzle
	snd = AudioStreamPlayer3D.new(); snd.unit_size = 10.0; snd.max_distance = 300.0; add_child(snd)
	set_meta("mat", "flesh")
	global_position = a_pos
	_anim(A_WALK)

func _anim(n: String, blend := 0.2):
	if cur_anim == n:
		return
	cur_anim = n
	ap.play(n, blend)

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
	var target := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(delta * 6.0, 0.0, 1.0))

func _process(delta: float):
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			if flash: flash.visible = false
			flash_light.light_energy = 0.0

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
				state = "wait"; t = 0.0; _anim(A_IDLE)
			else:
				var v := d.normalized() * 1.4
				velocity.x = v.x; velocity.z = v.z
				_face(goal, delta); _anim(A_WALK)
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
				_burst_sound(true)
		"fire":
			velocity.x = 0; velocity.z = 0
			_face(main.cam.global_position, delta)
			shot_t -= delta
			if shot_t <= 0.0 and shots_left > 0:
				shots_left -= 1
				shot_t = 60.0 / float(main.W[gun_key]["rpm"]) * 1.3
				_shoot()
			if shots_left <= 0:
				_burst_sound(false)
				state = "cover"; t = 0.0; _anim(A_ALERT)
		"cover":
			velocity.x = 0; velocity.z = 0
			_face(main.cam.global_position, delta)
			if t > rng.randf_range(0.8, 2.0):
				if sees:
					state = "aim"; t = 0.0; _anim(A_AIM)
				else:
					state = "patrol"
	move_and_slide()

func _spot():
	state = "aim"; t = 0.0; _anim(A_AIM)
	main._play3d(["detected_01", "detected_02", "detected_03"][rng.randi() % 3], global_position, -6.0)
	if mission: mission.enemy_spotted(self)

# heard the alarm: turn towards the player and get ready
func alert():
	if dead or state in ["aim", "fire", "cover"]: return
	state = "cover"; t = 0.0; _anim(A_ALERT)

func _burst_sound(on: bool):
	var w: Dictionary = main.W[gun_key]
	if bool(w["loop"]):
		if on:
			snd.stream = main._loop_stream(str(w["shot"])); snd.play()
		elif snd.playing:
			snd.stop()
			var e: String = main._tail_name(str(w["shot"]))
			if e != "": main._play3d(e, global_position + Vector3.UP * 1.4, 0.0)

func _shoot():
	var w: Dictionary = main.W[gun_key]
	var from := gun.global_transform * muzzle
	var target: Vector3 = main.cam.global_position + Vector3(0, -0.3, 0)
	var dist := from.distance_to(target)
	# enemies miss more far away
	var hit_chance := clampf(0.42 - dist * 0.006, 0.1, 0.42)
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
			main.damage_player(float(w["damage"]) * 15.0)
		else:
			main._decal(r["collider"] as Node3D, r["position"], r["normal"])
	main._tracer(from, end)
	if flash:
		flash.visible = true; flash.rotation.z = rng.randf() * TAU
	flash_light.light_energy = 2.0; flash_t = 0.07
	# the gun kicks back in his hands with every shot
	if gun_rest == Transform3D.IDENTITY: gun_rest = gun.transform
	var tw := create_tween()
	tw.tween_property(gun, "transform", gun_rest.translated_local(Vector3(0, 0.012, 0.035)).rotated_local(Vector3.RIGHT, 0.08), 0.03)
	tw.tween_property(gun, "transform", gun_rest, 0.07)
	if not bool(w["loop"]):
		main._play3d(str(w["shot"]), from, -2.0)

func hit(damage: float, point: Vector3, _normal: Vector3, _dir: Vector3):
	if dead:
		return
	var head := point.y - global_position.y > 1.5
	health -= damage * (3.0 if head else 1.0)
	main._play3d(["ai_hit_01", "ai_hit_02", "ai_hit_03"][rng.randi() % 3], point, -4.0)
	main._on_target_hit(25 if head else 10, head)
	if health <= 0.0:
		die()
	elif state == "patrol" or state == "wait":
		_spot()

func die():
	dead = true
	_burst_sound(false)
	velocity = Vector3.ZERO
	model.position.y = 0.0                 # the death animations move the hips themselves
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).disabled = true
	cur_anim = ""
	_anim(DEATHS[rng.randi() % DEATHS.size()], 0.1)
	main._play3d(["ai_death_01", "ai_death_02", "ai_death_03", "ai_death_04"][rng.randi() % 4], global_position + Vector3.UP, -2.0)
	get_tree().create_timer(1.2).timeout.connect(func(): main._play3d("bodyfall_%d" % (1 + rng.randi() % 3), global_position, -4.0))
	main.kills += 1
	if respawns:
		get_tree().create_timer(7.0).timeout.connect(respawn)

func respawn():
	dead = false; health = 1.0; state = "patrol"; going_b = true
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).disabled = false
	global_position = a_pos
	model.position.y = 0.95
	cur_anim = ""; _anim(A_WALK, 0.0)
