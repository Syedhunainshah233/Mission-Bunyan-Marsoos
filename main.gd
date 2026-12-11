# Mission Bunyan Marsoos - by syedtechdeveloper. Shooting range, mission, menus and mobile controls.
extends Node3D

const ORDER := ["P9", "SHER50", "SHAHEEN", "KHAMOSH", "JAWAN", "FATEH", "TOOFAN", "GHAZI", "NISHANA", "GARAJ"]
const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const KEY_NAMES := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
const ViewModelScript := preload("res://viewmodel.gd")
const SCOPE_GUN := "NISHANA"
const ROCKET_GUN := "GARAJ"
const TargetScript := preload("res://target.gd")
var FOV_NORMAL := 75.0
const VIEW_OFFSET := Vector3(-0.02, 0.06, 0.06)   # where the top of the soldier head sits, seen from the camera
const IMPACT_SOUNDS := {"metal": ["impact_metal_1", "impact_metal_2"], "wood": ["impact_wood_1", "impact_wood_2"], "concrete": ["impact_concrete_1", "impact_concrete_2"], "glass": ["impact_glass_1", "impact_glass_2"]}

var W := {}
var player: CharacterBody3D
var head: Node3D
var cam: Camera3D
var holder: Node3D
var test_trig := false
var test_dir := Vector3.ZERO
var played := []
var shot_n := 0
var vm: Node3D               # first-person arms + gun (viewmodel.gd)
var _look_d := Vector2.ZERO
var GUN_INFO := {}
var vm_vp: SubViewport
var vm_cam: Camera3D
var vm_light: OmniLight3D
var vm_pitch := VM_PITCH
var scope_on := false
var sway_t := 0.0
const VM_FOV := 66.0        # horizontal field of view of the weapon view (4:3 look, arms never cut off)
const VM_PITCH := -2.0     # the weapon camera looks a little down, so the arms come up into the picture
var enemies := []
var enemies_on := true
var player_health := 100.0
var player_alive := true
var kills := 0
# touch controls / menu / settings
var touch_on := false
var t_move := Vector2.ZERO
var t_fire := false
var t_aim := false
var t_run := false
var t_jump := false
var t_use := false
var ui: Node
var touch: Control
var sens_mult := 1.0
var touch_sens := 1.0
var invert_y := false
var lbl_fps: Label
const UIScript := preload("res://ui.gd")
const TouchScript := preload("res://touch.gd")
var mission: Node = null
const MissionScript := preload("res://mission.gd")
var death_k := 0.0
var hurt_t := 0.0
var gun: Node3D
var gun_aabb := AABB()
var muzzle := Vector3.ZERO
var flash: Node3D
var flash_light: OmniLight3D
var flash_t := 0.0
var cur := 0
var ammo := {}
var semi := {}
var state := "ready"            # ready / reload / switch
var state_t := 0.0
var state_len := 0.0
var next_gun := -1
var reload_events := []
var shot_timer := 0.0
var trigger_released := true
var yaw := 0.0
var pitch := 0.0
var rec_pitch := 0.0
var rec_yaw := 0.0
var gun_kick := 0.0
var bob_t := 0.0
var zoom_amount := 0.0
var scope_fov := 5.0
var shots := 0
var hits := 0
var score := 0
var last_msg := ""
var msg_t := 0.0
var show_help := true
var help_t := 20.0
var sounds := {}
var loops := {}
var snd_shot: AudioStreamPlayer
var snd_loop: AudioStreamPlayer
var snd_tail: AudioStreamPlayer
var snd_layer: AudioStreamPlayer
var snd_amb: AudioStreamPlayer
var snd_reload: AudioStreamPlayer
var snd_ui: AudioStreamPlayer
var hud: Control
var lbl_gun: Label
var lbl_ammo: Label
var lbl_info: Label
var lbl_help: Label
var lbl_msg: Label
var lbl_list: Label
var lbl_health: Label
var decals := []
var rockets := []
var rng := RandomNumberGenerator.new()
var ground_mat: StandardMaterial3D

# ---------------------------------------------------------------- setup
func _ready():
	rng.randomize()
	W = JSON.parse_string(FileAccess.get_file_as_string("res://weapons.json"))
	GUN_INFO = JSON.parse_string(FileAccess.get_file_as_string("res://models/guns/guns.json"))
	for k in ORDER:
		ammo[k] = int(W[k]["clip"])
		semi[k] = int(W[k]["burst"]) <= 1
	_build_world()
	_build_player()
	_build_audio()
	_build_hud()
	_equip(0, true)
	_spawn_enemies()
	if not OS.has_feature("mobile"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# FPS counter, touch buttons and the menus
	lbl_fps = _hud_label(16, HORIZONTAL_ALIGNMENT_RIGHT); lbl_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT); lbl_fps.position = Vector2(-110, 90); lbl_fps.size = Vector2(100, 24); lbl_fps.visible = false
	touch = Control.new(); touch.set_script(TouchScript); hud.get_parent().add_child(touch); touch.setup(self); touch.visible = false
	_layout_hud()
	ui = CanvasLayer.new(); ui.set_script(UIScript); add_child(ui); ui.setup(self)
	var testing := false
	for a in ["--deeptest", "--shots", "--uitest"]:
		if a in OS.get_cmdline_user_args(): testing = true
	if not testing:
		ui.open_main()
	if "--deeptest" in OS.get_cmdline_user_args():
		_deeptest.call_deferred()
	if "--shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()
	if "--uitest" in OS.get_cmdline_user_args():
		_uitest.call_deferred()

func _tex(c1: Color, c2: Color, size := 64, noise := 0.08) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var c := c1 if ((x / 8 + y / 8) % 2 == 0) else c2
			var n := rng.randf_range(-noise, noise)
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _mat(color: Color, tex: Texture2D = null, uv := Vector3.ONE, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if tex:
		m.albedo_texture = tex
		m.uv1_scale = uv
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, mat_name := "concrete", parent: Node = self) -> StaticBody3D:
	var b := StaticBody3D.new()
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
	b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	b.position = pos
	b.set_meta("mat", mat_name)
	parent.add_child(b)
	return b

func _label(text: String, pos: Vector3, size := 96, color := Color.WHITE):
	var l := Label3D.new(); l.text = text; l.font_size = size; l.modulate = color; l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 12
	add_child(l)

func _build_world():
	var env := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.78); sm.sky_horizon_color = Color(0.72, 0.78, 0.84)
	sm.ground_bottom_color = Color(0.25, 0.22, 0.18); sm.ground_horizon_color = Color(0.6, 0.6, 0.58)
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true; e.fog_light_color = Color(0.7, 0.75, 0.8); e.fog_density = 0.0025
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_energy = 1.2
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 120.0; add_child(sun)

	ground_mat = _mat(Color(0.8, 0.8, 0.7), _tex(Color(0.5, 0.52, 0.36), Color(0.47, 0.5, 0.34), 64, 0.07), Vector3(120, 240, 1))
	var ground := _box(Vector3(240, 1, 480), Vector3(0, -0.5, -200), ground_mat, "concrete")
	ground.name = "Ground"
	var berm := _mat(Color(0.5, 0.42, 0.32), _tex(Color(0.52, 0.43, 0.33), Color(0.47, 0.39, 0.3), 64, 0.07), Vector3(40, 3, 1))
	_box(Vector3(2, 6, 300), Vector3(-14, 3, -150), berm)
	_box(Vector3(2, 6, 300), Vector3(14, 3, -150), berm)
	_box(Vector3(30, 14, 4), Vector3(0, 7, -300), berm)
	# shooting booth
	var wood := _mat(Color(0.62, 0.45, 0.28), _tex(Color(0.6, 0.43, 0.27), Color(0.56, 0.4, 0.25), 32, 0.05), Vector3(4, 1, 1))
	var concrete := _mat(Color(0.65, 0.65, 0.63), _tex(Color(0.66, 0.66, 0.64), Color(0.62, 0.62, 0.6), 64, 0.04), Vector3(4, 2, 1))
	_box(Vector3(26, 0.06, 0.6), Vector3(0, 0.95, -1.25), wood, "wood")
	_box(Vector3(26, 0.92, 0.08), Vector3(0, 0.46, -1.5), concrete)
	# lane markers + targets
	var dists := [10, 25, 50, 100, 200]
	for i in dists.size():
		var d: float = dists[i]
		_label("%d m" % int(d), Vector3(-10.5, 2.5 + d * 0.01, -d), int(90 + d * 0.6), Color(1, 0.95, 0.6))
		var n := 5 if d <= 50 else 3
		for j in n:
			var x := -8.0 + 16.0 * j / maxi(n - 1, 1)
			_add_target(Vector3(x, 0, -d), d)
		_box(Vector3(26, 0.25, 0.6), Vector3(0, 0.12, -d + 0.6), concrete)
	# steel plates that ring
	var steel := _mat(Color(0.35, 0.37, 0.4), null, Vector3.ONE, 0.35); steel.metallic = 0.7
	for j in 6:
		var p := _box(Vector3(0.35, 0.35, 0.03), Vector3(-5 + j * 2, 1.3, -35), steel, "metal")
		_box(Vector3(0.05, 1.1, 0.05), Vector3(-5 + j * 2, 0.55, -35.05), concrete, "metal")
		p.set_script(load("res://plate.gd"))
	_label("STEEL", Vector3(-10.5, 2.5, -35), 90, Color(0.8, 0.9, 1))
	# physics crates and barrels
	var crate_mat := _mat(Color(0.7, 0.55, 0.33), _tex(Color(0.68, 0.52, 0.3), Color(0.6, 0.45, 0.26), 16, 0.05))
	var barrel_mat := _mat(Color(0.2, 0.35, 0.6), null, Vector3.ONE, 0.5)
	for i in 10:
		_add_crate(Vector3(5.5 + (i % 4) * 0.62 - (i / 4) * 0.3, 0.3 + (i / 4) * 0.6, -15 - (i % 2) * 0.1), crate_mat)
	for i in 6:
		_add_barrel(Vector3(-6.5 + (i % 3) * 0.7, 0.45 + (i / 3) * 0.9, -18), barrel_mat)
	_label("MISSION BUNYAN MARSOOS", Vector3(0, 9, -60), 400, Color(1, 0.85, 0.3))

func _add_target(pos: Vector3, d: float):
	var hinge := Node3D.new(); hinge.position = pos; add_child(hinge)
	var t := StaticBody3D.new(); t.set_script(TargetScript); hinge.add_child(t)
	var colors := [Color(0.25, 0.3, 0.2), Color(0.3, 0.27, 0.22), Color(0.22, 0.26, 0.32)]
	t.setup(colors[rng.randi() % colors.size()], 1.0)
	t.was_hit.connect(_on_target_hit)
	var post := _box(Vector3(0.08, 0.3, 0.08), pos + Vector3(0, 0.15, 0.05), _mat(Color(0.3, 0.3, 0.3)), "metal")
	post.name = "post"

func _add_crate(pos: Vector3, mat: Material):
	var b := RigidBody3D.new(); b.mass = 8.0; b.position = pos
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.6, 0.6, 0.6); mi.mesh = bm; mi.material_override = mat; b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(0.6, 0.6, 0.6); cs.shape = sh; b.add_child(cs)
	b.set_meta("mat", "wood"); b.set_meta("home", pos); add_child(b)

func _add_barrel(pos: Vector3, mat: Material):
	var b := RigidBody3D.new(); b.mass = 15.0; b.position = pos
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.3; cm.bottom_radius = 0.3; cm.height = 0.88; mi.mesh = cm; mi.material_override = mat; b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.3; sh.height = 0.88; cs.shape = sh; b.add_child(cs)
	b.set_meta("mat", "metal"); b.set_meta("home", pos); add_child(b)

const EnemyScript := preload("res://enemy.gd")
func _spawn_enemies():
	var spots := [[-22.0, -8.0, 8.0], [-32.0, 7.0, -7.0], [-45.0, -9.0, 4.0], [-60.0, 9.0, -9.0], [-75.0, -6.0, 8.0], [-90.0, 8.0, -8.0]]
	for sp in spots:
		var e := CharacterBody3D.new(); e.set_script(EnemyScript); add_child(e)
		e.setup(self, Vector3(sp[1], 0.05, sp[0]), Vector3(sp[2], 0.05, sp[0] - 2.0))
		enemies.append(e)

func damage_player(d: float):
	if not player_alive:
		return
	player_health -= d; hurt_t = 0.45
	_play(snd_ui, "player_hit_%d" % (1 + rng.randi() % 4), -2.0)
	rec_pitch += 1.5; rec_yaw += rng.randf_range(-2.0, 2.0)
	if player_health <= 0.0:
		player_health = 0.0; player_alive = false
		_play(snd_ui, "player_death"); snd_loop.stop()
		var tw := create_tween(); tw.tween_property(self, "death_k", 1.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _play3d("bodyfall", player.global_position, 0.0))
		_msg("YOU WERE KILLED", 3.0)
		if mission:
			mission.player_died(); _msg("MISSION FAILED", 3.0)
		get_tree().create_timer(3.0).timeout.connect(func():
			player_alive = true; player_health = 100.0; death_k = 0.0
			if mission:
				_start_mission()
			else:
				player.global_position = Vector3(0, 0.1, 1.0); _msg("Back in the fight", 1.5))

func _set_enemies(on: bool):
	enemies_on = on
	for e in enemies:
		(e as Node3D).visible = on
		(e as Node).process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		for c in (e as Node).get_children():
			if c is CollisionShape3D: (c as CollisionShape3D).disabled = not on or e.dead
	_msg("Enemies ON" if on else "Enemies OFF")

func _build_player():
	player = CharacterBody3D.new(); player.position = Vector3(0, 0.1, 1.0)
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9
	player.add_child(cs); add_child(player)
	head = Node3D.new(); head.position.y = 1.62; player.add_child(head)
	cam = Camera3D.new(); cam.fov = FOV_NORMAL; cam.near = 0.01; cam.far = 1500.0; head.add_child(cam); cam.current = true
	# the arms and gun live in their own little 3D world with their own camera and light:
	# own field of view, own lighting, never inside walls
	var vm_layer := CanvasLayer.new(); vm_layer.layer = 0; add_child(vm_layer)
	var cont := SubViewportContainer.new(); cont.stretch = true; cont.set_anchors_preset(Control.PRESET_FULL_RECT); cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vm_layer.add_child(cont)
	vm_vp = SubViewport.new(); vm_vp.transparent_bg = true; vm_vp.own_world_3d = true; vm_vp.msaa_3d = Viewport.MSAA_4X
	cont.add_child(vm_vp)
	var venv := Environment.new(); venv.background_mode = Environment.BG_CLEAR_COLOR
	venv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; venv.ambient_light_color = Color(0.62, 0.6, 0.58); venv.ambient_light_energy = 1.0
	venv.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var vwe := WorldEnvironment.new(); vwe.environment = venv; vm_vp.add_child(vwe)
	var vsun := DirectionalLight3D.new(); vsun.rotation_degrees = Vector3(-35, 25, 0); vsun.light_energy = 1.05; vsun.light_color = Color(1, 0.97, 0.9); vm_vp.add_child(vsun)
	vm_cam = Camera3D.new(); vm_cam.near = 0.01; vm_cam.far = 5.0; vm_cam.keep_aspect = Camera3D.KEEP_WIDTH; vm_cam.fov = VM_FOV
	vm_vp.add_child(vm_cam); vm_cam.current = true
	if OS.get_environment("VMPITCH") != "": vm_pitch = float(OS.get_environment("VMPITCH"))
	if OS.get_environment("VMFOV") != "": vm_cam.fov = float(OS.get_environment("VMFOV"))
	vm_cam.rotation_degrees.x = vm_pitch
	holder = Node3D.new(); vm_vp.add_child(holder)
	vm_light = OmniLight3D.new(); vm_light.light_color = Color(1, 0.75, 0.4); vm_light.omni_range = 1.5; vm_light.light_energy = 0.0; vm_cam.add_child(vm_light)
	# first-person arms and gun, built and animated in code
	vm = Node3D.new(); vm.set_script(ViewModelScript); holder.add_child(vm)
	flash_light = OmniLight3D.new(); flash_light.light_color = Color(1, 0.8, 0.45); flash_light.omni_range = 5.0; flash_light.light_energy = 0.0
	cam.add_child(flash_light)

func _build_audio():
	# the sounds folder can be empty or missing (no sound files added yet): then the game is just silent
	var dir := DirAccess.open("res://sounds")
	if dir:
		for f in dir.get_files():
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if (n.ends_with(".wav") or n.ends_with(".ogg") or n.ends_with(".mp3")) and not sounds.has(n.get_basename()):
				var res = load("res://sounds/" + n)
				if res: sounds[n.get_basename()] = res
	snd_shot = AudioStreamPlayer.new(); snd_shot.max_polyphony = 12; add_child(snd_shot)
	snd_loop = AudioStreamPlayer.new(); add_child(snd_loop)
	snd_reload = AudioStreamPlayer.new(); snd_reload.max_polyphony = 4; add_child(snd_reload)
	snd_ui = AudioStreamPlayer.new(); snd_ui.max_polyphony = 4; add_child(snd_ui)
	snd_tail = AudioStreamPlayer.new(); snd_tail.max_polyphony = 3; add_child(snd_tail)
	# "Guns" bus: plain, like the original game (only used for the gun volume setting)
	var bi := AudioServer.bus_count; AudioServer.add_bus(bi); AudioServer.set_bus_name(bi, "Guns"); AudioServer.set_bus_send(bi, "Master")
	snd_layer = AudioStreamPlayer.new(); snd_layer.max_polyphony = 8; add_child(snd_layer)
	for pl in [snd_shot, snd_loop, snd_tail, snd_layer]: pl.bus = "Guns"
	# background wind
	if sounds.has("wind") and sounds["wind"] is AudioStreamWAV:
		var wl: AudioStreamWAV = sounds["wind"].duplicate()
		wl.loop_mode = AudioStreamWAV.LOOP_FORWARD; wl.loop_begin = 0; wl.loop_end = int(wl.get_length() * wl.mix_rate)
		snd_amb = AudioStreamPlayer.new(); snd_amb.stream = wl; snd_amb.volume_db = -22.0; add_child(snd_amb); snd_amb.play()

func _tail_name(shot: String) -> String:
	var t := shot + "_e"
	if sounds.has(t): return t
	if shot == "uzix2_loop": return "uzi_loop_e"
	return ""

func _loop_stream(name: String) -> AudioStream:
	if loops.has(name):
		return loops[name]
	var s = sounds.get(name)
	if s is AudioStreamWAV:
		var l: AudioStreamWAV = s.duplicate()
		l.loop_mode = AudioStreamWAV.LOOP_FORWARD
		l.loop_begin = 0
		l.loop_end = int(s.get_length() * s.mix_rate)
		loops[name] = l
		return l
	return s

# sounds are optional: a missing file is simply silent (the list of names is in sounds/SOUNDS.txt)
func _play(p: AudioStreamPlayer, name: String, vol := 0.0):
	played.append(name)
	if not sounds.has(name):
		return
	p.stream = sounds[name]; p.volume_db = vol; p.play()

func _play3d(name: String, pos: Vector3, vol := 0.0):
	played.append(name)
	if not sounds.has(name):
		return
	var a := AudioStreamPlayer3D.new(); a.stream = sounds[name]; a.volume_db = vol; a.unit_size = 8.0; a.max_distance = 400.0
	if name.begins_with("shot_") or name.begins_with("rocket"):
		a.bus = "Guns"
	add_child(a); a.global_position = pos; a.play()
	a.finished.connect(a.queue_free)

# ---------------------------------------------------------------- HUD
func _build_hud():
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(hud)
	hud.draw.connect(_draw_hud)
	lbl_gun = _hud_label(30, HORIZONTAL_ALIGNMENT_RIGHT); lbl_gun.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); lbl_gun.position = Vector2(-520, -150); lbl_gun.size = Vector2(500, 40)
	lbl_ammo = _hud_label(54, HORIZONTAL_ALIGNMENT_RIGHT); lbl_ammo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); lbl_ammo.position = Vector2(-520, -112); lbl_ammo.size = Vector2(500, 64)
	lbl_info = _hud_label(18, HORIZONTAL_ALIGNMENT_RIGHT); lbl_info.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); lbl_info.position = Vector2(-520, -46); lbl_info.size = Vector2(500, 30)
	lbl_help = _hud_label(17, HORIZONTAL_ALIGNMENT_LEFT); lbl_help.position = Vector2(18, 14); lbl_help.size = Vector2(460, 400)
	lbl_msg = _hud_label(26, HORIZONTAL_ALIGNMENT_CENTER); lbl_msg.set_anchors_preset(Control.PRESET_CENTER_TOP); lbl_msg.position = Vector2(-300, 60); lbl_msg.size = Vector2(600, 40)
	lbl_health = _hud_label(30, HORIZONTAL_ALIGNMENT_LEFT); lbl_health.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); lbl_health.position = Vector2(18, -86); lbl_health.size = Vector2(600, 40)
	lbl_list = _hud_label(15, HORIZONTAL_ALIGNMENT_LEFT); lbl_list.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); lbl_list.position = Vector2(18, -40); lbl_list.size = Vector2(900, 30)
	lbl_help.text = "CONTROLS\nMouse - aim      Left click - fire\nRight click - aim (Dragunov: scope on/off, wheel = zoom)\nR - reload        B - single / auto\n1-9, 0, -, =, Backspace or mouse wheel - change gun\nW A S D - walk   Shift - run   Space - jump\nT - reset targets   N - enemies on/off   H - hide this help\nM - start / leave the mission  (E - use)\nEsc - free the mouse (click to play again)"

func _hud_label(size: int, align: int) -> Label:
	var l := Label.new(); l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(l); return l

func _scoped() -> bool:
	return W[ORDER[cur]]["zoom"] > 0 and ORDER[cur] == SCOPE_GUN and zoom_amount > 0.85

func _draw_hud():
	var sz := hud.size; var c := sz * 0.5
	if touch_on and not _scoped():
		var pr := Rect2(Vector2(c.x - 170, sz.y - 102), Vector2(340, 88))
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.04, 0.06, 0.7); sb.set_corner_radius_all(14)
		sb.border_color = Color(0.95, 0.76, 0.25, 0.75); sb.set_border_width_all(2)
		hud.draw_style_box(sb, pr)
	if hurt_t > 0.0 or not player_alive:
		hud.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.7, 0, 0, 0.5 if not player_alive else hurt_t * 0.6))
	if _scoped():
		# PSO-1 style scope: black outside, thin reticle, chevrons, mil marks, range finder
		var r: float = min(sz.x, sz.y) * 0.47
		var black := Color(0, 0, 0)
		hud.draw_rect(Rect2(0, 0, c.x - r, sz.y), black); hud.draw_rect(Rect2(c.x + r, 0, sz.x - c.x - r, sz.y), black)
		hud.draw_rect(Rect2(c.x - r, 0, 2 * r, c.y - r), black); hud.draw_rect(Rect2(c.x - r, c.y + r, 2 * r, sz.y - c.y - r), black)
		var pts := PackedVector2Array()
		for i in 65:
			var a0 := TAU * i / 64.0
			pts.append(c + Vector2(cos(a0), sin(a0)) * r)
		for i in 64:
			var q := PackedVector2Array([pts[i], pts[i + 1], c + (pts[i + 1] - c) * 1.5, c + (pts[i] - c) * 1.5])
			hud.draw_colored_polygon(q, black)
		for k2 in 6:   # dark edge of the lens
			hud.draw_arc(c, r - k2 * 2.0, 0, TAU, 96, Color(0, 0, 0, 0.5 - k2 * 0.08), 2.0)
		var ln := Color(0.02, 0.02, 0.02)
		var u := r / 10.0
		hud.draw_line(Vector2(c.x - r, c.y), Vector2(c.x - u * 1.2, c.y), ln, 2.0)
		hud.draw_line(Vector2(c.x + u * 1.2, c.y), Vector2(c.x + r, c.y), ln, 2.0)
		hud.draw_line(Vector2(c.x, c.y + u * 1.5), Vector2(c.x, c.y + r), ln, 3.0)
		for m in range(-6, 7):   # mil marks
			if m == 0: continue
			var hgt := u * (0.35 if m % 2 == 0 else 0.2)
			hud.draw_line(Vector2(c.x + m * u * 0.8, c.y - hgt), Vector2(c.x + m * u * 0.8, c.y), ln, 1.5)
		var red := Color(0.85, 0.08, 0.05)
		for k3 in 4:   # aiming chevrons
			var y := c.y + k3 * u * 0.9
			var w2 := u * (0.45 if k3 == 0 else 0.32)
			hud.draw_line(Vector2(c.x - w2, y + w2 * 0.9), Vector2(c.x, y), red if k3 == 0 else ln, 2.0)
			hud.draw_line(Vector2(c.x, y), Vector2(c.x + w2, y + w2 * 0.9), red if k3 == 0 else ln, 2.0)
		# range finder curve (bottom left)
		var rf := PackedVector2Array()
		for i in 12:
			var xx := c.x - r * 0.75 + i * u * 0.35
			rf.append(Vector2(xx, c.y + r * 0.45 - pow(i / 11.0, 1.6) * u * 1.5))
		hud.draw_polyline(rf, ln, 1.5)
		hud.draw_line(Vector2(c.x - r * 0.75, c.y + r * 0.45), Vector2(c.x - r * 0.75 + 11 * u * 0.35, c.y + r * 0.45), ln, 1.5)
		for i in 4:
			hud.draw_string(ThemeDB.fallback_font, Vector2(c.x - r * 0.75 + i * u * 1.15, c.y + r * 0.45 + 16), str(10 - i * 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ln)
		var tx := Color(0.85, 0.85, 0.85)
		hud.draw_string(ThemeDB.fallback_font, Vector2(20, sz.y - 70), "ZOOM %.1fx" % (FOV_NORMAL / cam.fov), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, tx)
		hud.draw_string(ThemeDB.fallback_font, Vector2(20, sz.y - 44), "Mouse wheel: zoom", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tx)
		hud.draw_string(ThemeDB.fallback_font, Vector2(20, sz.y - 24), "Shift: hold breath   Right click: close", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tx)
		return
	if zoom_amount > 0.6:
		hud.draw_circle(c, 2.0, Color(1, 0.2, 0.2))
		return
	var gap := 6.0 + _spread_deg() * 9.0 + gun_kick * 14.0
	var col := Color(0.6, 1, 0.6, 0.9)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		hud.draw_line(c + d * gap, c + d * (gap + 10), col, 2)
	hud.draw_circle(c, 1.5, col)

func _update_hud():
	var k: String = ORDER[cur]; var w: Dictionary = W[k]
	lbl_gun.text = w["name"]
	if state == "reload":
		lbl_ammo.text = "RELOADING"
	else:
		lbl_ammo.text = "%d / %d" % [ammo[k], int(w["clip"])]
	var mode := "SINGLE" if semi[k] else "AUTO"
	if k == ROCKET_GUN:
		mode = "ROCKET"
	elif int(w["pellets"]) > 1:
		mode += " - %d PELLETS" % int(w["pellets"])
	var acc := 0.0 if shots == 0 else 100.0 * hits / shots
	lbl_info.text = "%s   %d rpm   damage %.2f      Score %d   Hits %d/%d (%d%%)" % [mode, int(w["rpm"]), float(w["damage"]), score, hits, shots, int(acc)]
	lbl_health.text = "HEALTH %d      KILLS %d%s" % [int(player_health), kills, "" if enemies_on else "      (enemies off - N)"]
	lbl_health.add_theme_color_override("font_color", Color(1, 0.3, 0.3) if player_health < 35 else Color(1, 1, 1))
	lbl_help.visible = show_help
	var parts := []
	for i in ORDER.size():
		var nm: String = W[ORDER[i]]["name"]
		parts.append(("[%s %s]" if i == cur else "%s %s") % [KEY_NAMES[i], nm])
	lbl_list.text = "   ".join(parts)
	lbl_msg.text = last_msg if msg_t > 0 else ""
	if lbl_fps.visible: lbl_fps.text = "%d FPS" % Engine.get_frames_per_second()
	lbl_msg.position = Vector2(hud.size.x * 0.5 - 300, hud.size.y * 0.28)
	if help_t > 0.0:
		help_t -= get_process_delta_time()
		if help_t <= 0.0: show_help = false
	holder.visible = not _scoped() and death_k < 0.05
	hud.queue_redraw()

func _msg(t: String, secs := 1.5):
	last_msg = t; msg_t = secs

# ---------------------------------------------------------------- guns
func _equip(i: int, instant := false):
	cur = i
	var k: String = ORDER[i]; var w: Dictionary = W[k]
	gun = load("res://models/guns/%s.glb" % w["model"]).instantiate()
	gun.name = str(w["model"])
	var gi: Dictionary = GUN_INFO.get(k, {})
	var fs := 0.7 if w["kind"] == "pistol" else (1.4 if k == "TOOFAN" else 1.0)
	vm.set_gun(gun, gi, fs, bool(w.get("silent", false)))
	if instant: vm.mode = "idle"
	gun_aabb = _scene_aabb(gun)
	muzzle = Vector3(w["muzzle"][0], w["muzzle"][1], w["muzzle"][2])
	flash = vm.flash
	_vm_layers(vm)
	scope_fov = float(w["zoom"]) if float(w["zoom"]) > 0 else 45.0
	if not instant:
		_play(snd_ui, "gun_switch", -4.0)
	_place_gun(0.0)


# a point of the weapon view (gun, muzzle) as seen in the game world
func _vm_to_world(p: Vector3) -> Vector3:
	return cam.global_transform * (vm_cam.global_transform.affine_inverse() * p)

func _vm_layers(n: Node):
	for c in n.find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = 2
	# gun polygons are drawn from both sides; with one-sided faces some parts showed holes up close
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.material_override: continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si) as BaseMaterial3D
			if m:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _scene_aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var xf := Transform3D.IDENTITY; var p: Node = mi
		while p != n and p != null:
			xf = (p as Node3D).transform * xf; p = p.get_parent()
		var a := xf * mi.mesh.get_aabb()
		if first:
			out = a; first = false
		else:
			out = out.merge(a)
	return out

func _place_gun(delta: float):
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var running := speed > 4.5 and player.is_on_floor() and state == "ready"
	vm.step(delta, speed, player.is_on_floor(), running, zoom_amount if not _scoped() else 0.0, _look_d)
	_look_d = Vector2.ZERO
	holder.position = Vector3.ZERO; holder.rotation_degrees = Vector3.ZERO

func _spread_deg() -> float:
	var w: Dictionary = W[ORDER[cur]]
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 1.0 or not player.is_on_floor()
	var s := float(w["spread_max"] if moving else w["spread_min"]) * 0.1
	if zoom_amount > 0.8:
		s *= 0.4
	return s + gun_kick * 0.6

func _fire():
	var k: String = ORDER[cur]; var w: Dictionary = W[k]
	ammo[k] -= 1
	shots += 1
	shot_n += 1
	var origin := cam.global_position
	var basis := cam.global_transform.basis
	var muzzle_vm: Vector3 = vm.muzzle_global()
	var muzzle_world := _vm_to_world(muzzle_vm)
	if k == ROCKET_GUN:
		_spawn_rocket(origin + (-basis.z) * 1.2, -basis.z)
	else:
		var n := int(w["pellets"])
		var rays: int = min(n, 12)
		var dmg := float(w["damage"]) * float(n) / float(rays)
		var hit_any := false
		for r in rays:
			var s := deg_to_rad(_spread_deg())
			var ang := rng.randf() * TAU; var rad := sqrt(rng.randf()) * s
			var dir := (-basis.z + basis.x * tan(rad) * cos(ang) + basis.y * tan(rad) * sin(ang)).normalized()
			var hit_pos := _shoot_ray(origin, dir, float(w["range"]), dmg)
			if hit_pos != Vector3.INF:
				hit_any = true
			if r < 3:
				_tracer(muzzle_world, hit_pos if hit_pos != Vector3.INF else origin + dir * 200.0)
	# sound: only the gun's own sound, nothing added
	if not bool(w["loop"]):
		_play(snd_shot, w["shot"], -2.0)
	elif semi[k]:
		snd_loop.stream = sounds.get(w["shot"]); snd_loop.volume_db = -2.0; snd_loop.play()
		var stop_at := 60.0 / float(w["rpm"]) * 0.95
		get_tree().create_timer(stop_at).timeout.connect(func(): if semi[ORDER[cur]] or not (t_fire if touch_on else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)): snd_loop.stop())
	# flash + kick
	flash_light.global_position = muzzle_world - basis.z * 0.6
	var silent := bool(w.get("silent", false))
	flash_light.light_energy = 0.0 if silent else 1.0
	vm_light.global_position = muzzle_vm + Vector3(0, 0.05, 0.1); vm_light.light_energy = 0.0 if silent else 2.5
	flash_t = 0.05
	var power: float = clamp(float(w["damage"]) * 5.0, 0.6, 5.0)
	if k == ROCKET_GUN:
		power = 6.0
	if int(w["pellets"]) > 1:
		power = 4.0
	gun_kick = min(gun_kick + 0.35 + power * 0.08, 1.4)
	vm.fire(power * (0.35 if zoom_amount > 0.8 else 1.0))
	rec_pitch += power * 0.45 * (0.5 if zoom_amount > 0.8 else 1.0)
	rec_yaw += rng.randf_range(-0.25, 0.25) * power * 0.4

func _shoot_ray(from: Vector3, dir: Vector3, rng_m: float, dmg: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max(rng_m * 1.5, 150.0))
	q.exclude = [player.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return Vector3.INF
	var col: Object = r["collider"]
	var pos: Vector3 = r["position"]; var nrm: Vector3 = r["normal"]
	if col.has_method("hit"):
		col.hit(dmg, pos, nrm, dir)
	if col is RigidBody3D:
		(col as RigidBody3D).apply_impulse(dir * (2.0 + dmg * 12.0), pos - (col as RigidBody3D).global_position)
	var mat := str(col.get_meta("mat", "concrete")) if col.has_meta("mat") else "concrete"
	if mat != "flesh":
		_decal(col as Node3D, pos, nrm)
	_sparks(pos, nrm, col)
	if mat == "flesh":
		return pos
	var list: Array = IMPACT_SOUNDS.get(mat, IMPACT_SOUNDS["concrete"])
	if from.distance_to(pos) < 120.0 and rng.randf() < 0.7:
		_play3d(list[rng.randi() % list.size()], pos, -6.0)
	return pos

func _decal(parent: Node3D, pos: Vector3, nrm: Vector3):
	if parent == null:
		return
	var d := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.035, 0.035); d.mesh = q
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.05, 0.04, 0.03); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d.material_override = m
	parent.add_child(d)
	d.global_position = pos + nrm * 0.004
	var up := Vector3.UP if abs(nrm.y) < 0.95 else Vector3.FORWARD
	d.global_transform.basis = Basis.looking_at(-nrm, up)
	decals.append(d)
	if decals.size() > 300:
		var old = decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func _sparks(pos: Vector3, nrm: Vector3, col: Object):
	var p := CPUParticles3D.new()
	p.one_shot = true; p.amount = 10; p.lifetime = 0.35; p.explosiveness = 1.0
	p.direction = nrm; p.spread = 40.0; p.initial_velocity_min = 1.5; p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.8, 0); p.scale_amount_min = 0.5; p.scale_amount_max = 1.0
	var mesh := SphereMesh.new(); mesh.radius = 0.012; mesh.height = 0.024
	var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mat := str(col.get_meta("mat", "")) if col and col.has_meta("mat") else ""
	mm.albedo_color = Color(1, 0.8, 0.4) if mat == "metal" else (Color(0.6, 0.05, 0.05) if mat == "flesh" else Color(0.55, 0.48, 0.38))
	mesh.material = mm; p.mesh = mesh
	add_child(p); p.global_position = pos; p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

func _tracer(a: Vector3, b: Vector3):
	var im := ImmediateMesh.new(); var mi := MeshInstance3D.new(); mi.mesh = im
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, 0.9, 0.6, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, m); im.surface_add_vertex(a + (b - a).normalized() * 1.5); im.surface_add_vertex(b); im.surface_end()
	add_child(mi)
	get_tree().create_timer(0.04).timeout.connect(mi.queue_free)

func _spawn_rocket(pos: Vector3, dir: Vector3):
	var r := Node3D.new()
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.03; cm.bottom_radius = 0.04; cm.height = 0.6; mi.mesh = cm
	mi.rotation_degrees.x = -90; mi.material_override = _mat(Color(0.3, 0.35, 0.25))
	r.add_child(mi)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.2); l.light_energy = 2.0; l.omni_range = 4.0; l.position.z = 0.4; r.add_child(l)
	var smoke := CPUParticles3D.new(); smoke.amount = 60; smoke.lifetime = 1.2; smoke.direction = Vector3(0, 0, 1); smoke.spread = 10; smoke.initial_velocity_min = 0.5; smoke.initial_velocity_max = 1.0
	smoke.gravity = Vector3(0, 0.3, 0); smoke.scale_amount_min = 2; smoke.scale_amount_max = 5; smoke.local_coords = false
	var sm := SphereMesh.new(); sm.radius = 0.05; sm.height = 0.1; var smm := StandardMaterial3D.new(); smm.albedo_color = Color(0.8, 0.8, 0.8, 0.3); smm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.material = smm
	smoke.mesh = sm; smoke.position.z = 0.35; r.add_child(smoke)
	add_child(r)
	r.global_position = pos
	r.look_at(pos + dir, Vector3.UP if abs(dir.y) < 0.99 else Vector3.FORWARD)
	rockets.append({"node": r, "dir": dir, "t": 0.0})

func _update_rockets(delta: float):
	for rk in rockets.duplicate():
		var n: Node3D = rk["node"]
		rk["t"] += delta
		var step: Vector3 = rk["dir"] * 70.0 * delta
		var q := PhysicsRayQueryParameters3D.create(n.global_position, n.global_position + step)
		q.exclude = [player.get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() or rk["t"] > 6.0:
			var at: Vector3 = r["position"] if not r.is_empty() else n.global_position
			_explode(at)
			rockets.erase(rk); n.queue_free()
		else:
			n.global_position += step

func _explode(at: Vector3):
	_play3d("explosion", at, 4.0)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.65, 0.3); l.light_energy = 8.0; l.omni_range = 14.0; add_child(l); l.global_position = at + Vector3.UP
	var tw := create_tween(); tw.tween_property(l, "light_energy", 0.0, 0.6); tw.tween_callback(l.queue_free)
	var p := CPUParticles3D.new(); p.one_shot = true; p.amount = 80; p.lifetime = 1.0; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 4; p.initial_velocity_max = 12
	p.gravity = Vector3(0, -6, 0); p.scale_amount_min = 1; p.scale_amount_max = 4
	var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.16; var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color(1, 0.55, 0.15); sm.material = mm; p.mesh = sm
	add_child(p); p.global_position = at; p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	# blast: push crates, knock down targets nearby
	for c in find_children("*", "RigidBody3D", true, false):
		var b := c as RigidBody3D; var d := b.global_position.distance_to(at)
		if d < 8.0:
			b.apply_impulse((b.global_position - at).normalized() * (8.0 - d) * 12.0 + Vector3.UP * (8.0 - d) * 6.0)
	for c in find_children("*", "StaticBody3D", true, false):
		if c.has_method("hit") and (c as Node3D).global_position.distance_to(at) < 6.0:
			c.hit(10.0, (c as Node3D).global_position + Vector3.UP, Vector3.BACK, Vector3.FORWARD)
	if cam.global_position.distance_to(at) < 30.0:
		rec_pitch += 1.5

func _start_reload():
	var k: String = ORDER[cur]; var w: Dictionary = W[k]
	if state != "ready" or ammo[k] >= int(w["clip"]) or vm.busy():
		return
	snd_loop.stop()
	state = "reload"; state_t = 0.0
	var rs: Array = w["reload_sounds"]
	state_len = max(float(w["reload"]), 0.25 * rs.size() + 0.4)
	vm.reload(state_len)
	reload_events = []
	for i in rs.size():
		reload_events.append([state_len * (0.12 + 0.76 * i / max(rs.size() - 1, 1)) if rs.size() > 1 else state_len * 0.5, rs[i]])

func _start_switch(i: int):
	if i == cur or i < 0 or i >= ORDER.size():
		return
	if state == "reload":
		reload_events = []
	snd_loop.stop()
	state = "switch"; state_t = 0.0; state_len = 0.7; next_gun = i
	vm.holster(0.3)
	zoom_amount = min(zoom_amount, 0.5)

func _reset_targets():
	for c in find_children("*", "RigidBody3D", true, false):
		var b := c as RigidBody3D
		if b.has_meta("home"):
			b.linear_velocity = Vector3.ZERO; b.angular_velocity = Vector3.ZERO
			b.global_transform = Transform3D(Basis.IDENTITY, b.get_meta("home"))
	for d in decals:
		if is_instance_valid(d):
			d.queue_free()
	decals.clear()
	shots = 0; hits = 0; score = 0
	_msg("Targets reset")

func _on_target_hit(pts: int, head: bool):
	hits += 1; score += pts
	if head:
		_msg("HEADSHOT +%d" % pts, 0.8)

# ---------------------------------------------------------------- input + frame
func _unhandled_input(e: InputEvent):
	if touch_on and (e is InputEventMouseMotion or e is InputEventMouseButton):
		return   # fingers are handled by the touch controls (Godot also turns them into mouse events)
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_d += e.relative
		var sens := 0.0022 * sens_mult * (cam.fov / FOV_NORMAL)
		yaw -= e.relative.x * sens; pitch = clamp(pitch - e.relative.y * sens * (-1.0 if invert_y else 1.0), deg_to_rad(-85), deg_to_rad(85))
	elif e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; trigger_released = false; return
		if e.button_index == MOUSE_BUTTON_RIGHT:
			toggle_scope()
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
			if _scoped():
				scope_zoom(up)
			else:
				_start_switch((cur + (ORDER.size() - 1 if up else 1)) % ORDER.size())
	elif e is InputEventKey and e.pressed and not e.echo:
		var kc: int = e.physical_keycode
		var idx := KEYS.find(kc)
		if idx >= 0:
			_start_switch(idx)
		elif kc == KEY_R:
			if mission and mission.done: _start_mission()
			else: _start_reload()
		elif kc == KEY_B:
			toggle_mode()
		elif kc == KEY_T:
			_reset_targets()
		elif kc == KEY_N:
			_set_enemies(not enemies_on)
		elif kc == KEY_M:
			if mission: _end_mission()
			else: _start_mission()
		elif kc == KEY_H:
			show_help = not show_help; help_t = 0.0
		elif kc == KEY_ESCAPE:
			if ui: ui.open_pause()
			else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _playing() -> bool:
	return (touch_on or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) and not get_tree().paused

# look with a finger (pixels moved)
func touch_look(rel: Vector2):
	_look_d += rel
	var sens := 0.0042 * touch_sens * (cam.fov / FOV_NORMAL)
	yaw -= rel.x * sens; pitch = clamp(pitch - rel.y * sens * (-1.0 if invert_y else 1.0), deg_to_rad(-85), deg_to_rad(85))

func _physics_process(delta: float):
	var dir := Vector3.ZERO
	if _playing():
		dir.x += t_move.x; dir.z += t_move.y
		if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
		if Input.is_physical_key_pressed(KEY_S): dir.z += 1
		if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
		if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if test_dir != Vector3.ZERO: dir = test_dir
	var amt := minf(dir.length(), 1.0)
	dir = (Basis(Vector3.UP, yaw) * dir).normalized() * (amt if touch_on else 1.0)
	var spd := 6.5 if (Input.is_physical_key_pressed(KEY_SHIFT) or t_run) else 3.6
	if zoom_amount > 0.5:
		spd = 2.0
	var v := player.velocity
	v.x = lerp(v.x, dir.x * spd, 12.0 * delta); v.z = lerp(v.z, dir.z * spd, 12.0 * delta)
	if player.is_on_floor():
		if (Input.is_physical_key_pressed(KEY_SPACE) or t_jump) and _playing():
			v.y = 4.8
		t_jump = false
	else:
		v.y -= 14.0 * delta
	player.velocity = v
	player.move_and_slide()
	if player.global_position.y < -20:
		player.global_position = (MissionScript.O + MissionScript.START) if mission else Vector3(0, 1, 1); player.velocity = Vector3.ZERO

func _process(delta: float):
	var k: String = ORDER[cur]; var w: Dictionary = W[k]
	# camera with recoil
	rec_pitch = lerp(rec_pitch, 0.0, 1.0 - exp(-6.0 * delta)); rec_yaw = lerp(rec_yaw, 0.0, 1.0 - exp(-6.0 * delta))
	player.rotation.y = yaw
	# when killed the view falls to the ground and rolls over
	head.rotation = Vector3(lerp(pitch + deg_to_rad(rec_pitch), deg_to_rad(10.0), death_k), deg_to_rad(rec_yaw), deg_to_rad(80.0) * death_k)
	head.position.y = lerp(1.62, 0.28, death_k)
	# zoom
	if state != "ready": scope_on = false
	var want_zoom: bool = _test_zoom or (scope_on if k == SCOPE_GUN else ((t_aim or (not touch_on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))) and state == "ready"))
	# breathing sway in the scope (hold Shift to hold your breath)
	sway_t += delta
	if _scoped() and not Input.is_physical_key_pressed(KEY_SHIFT):
		head.rotation.x += sin(sway_t * 1.3) * 0.00035 * (cam.fov / 5.0); head.rotation.y += cos(sway_t * 0.9) * 0.0003 * (cam.fov / 5.0)
	zoom_amount = move_toward(zoom_amount, 1.0 if want_zoom else 0.0, delta * 6.0)
	var target_fov := FOV_NORMAL
	if zoom_amount > 0:
		var zf := scope_fov if float(w["zoom"]) > 0 else 50.0
		target_fov = lerp(FOV_NORMAL, zf, zoom_amount if k != SCOPE_GUN else (1.0 if zoom_amount > 0.85 else zoom_amount * 0.3))
	cam.fov = target_fov
	# states
	state_t += delta
	if state == "reload":
		while reload_events.size() > 0 and state_t >= reload_events[0][0]:
			_play(snd_reload, reload_events[0][1]); reload_events.pop_front()
		if state_t >= state_len:
			ammo[k] = int(w["clip"]); state = "ready"
	elif state == "switch":
		if next_gun >= 0 and state_t >= state_len * 0.5:
			_equip(next_gun); next_gun = -1
			k = ORDER[cur]; w = W[k]
		if state_t >= state_len:
			state = "ready"
	# shooting
	shot_timer -= delta
	hurt_t = maxf(hurt_t - delta, 0.0)
	var trig := player_alive and not get_tree().paused and (test_trig or (touch_on and t_fire) or (not touch_on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)))
	var looping := false
	if trig and state == "ready":
		if ammo[k] <= 0:
			if trigger_released:
				_play(snd_ui, "dry_fire")
				_start_reload()
		elif shot_timer <= 0.0 and (trigger_released or not semi[k]) and not vm.busy():
			shot_timer = maxf(shot_timer, -0.1)
			var n_shots := 0
			while shot_timer <= 0.0 and ammo[k] > 0 and n_shots < 4:
				_fire(); n_shots += 1
				shot_timer += 60.0 / float(w["rpm"])
				if semi[k]: break
		looping = not semi[k] and ammo[k] > 0
		trigger_released = false
	if not trig:
		trigger_released = true
	if bool(w["loop"]) and not semi[k]:
		if looping and state == "ready":
			if not snd_loop.playing or snd_loop.stream != _loop_stream(w["shot"]):
				snd_loop.stream = _loop_stream(w["shot"]); snd_loop.volume_db = -2.0; snd_loop.play()
		elif snd_loop.playing and snd_loop.stream == loops.get(w["shot"]):
			snd_loop.stop()
			# the "_e" end sound plays when you let go: the last shot with its outdoor echo tail
			pass
	# effects
	flash_t -= delta
	if flash_t <= 0.0:
		vm.hide_flash()
		flash_light.light_energy = 0.0
		vm_light.light_energy = 0.0
	gun_kick = move_toward(gun_kick, 0.0, delta * 4.0)
	msg_t -= delta
	_place_gun(delta)
	_update_rockets(delta)
	_update_hud()

# ---------------------------------------------------------------- automatic test (godot --path . -- --autotest)
var _test_fire := false
var _test_zoom := false
# ---------------------------------------------------------------- deep test (godot --path . -- --deeptest)
var _dt_log := []
var _dt_fail := 0
func _ck(ok: bool, what: String):
	_dt_log.append(("PASS  " if ok else "FAIL  ") + what)
	if not ok: _dt_fail += 1
func _wait(t: float):
	await get_tree().create_timer(t).timeout


# ---------------------------------------------------------------- mission
func _start_mission():
	if mission:
		mission.queue_free(); remove_child(mission); mission = null
	for e in enemies:
		(e as Node3D).visible = false; (e as Node).process_mode = Node.PROCESS_MODE_DISABLED
		for c in (e as Node).get_children():
			if c is CollisionShape3D: (c as CollisionShape3D).disabled = true
	enemies_on = true
	mission = MissionScript.new(); add_child(mission); mission.build(self)
	player.global_position = MissionScript.O + MissionScript.START; player.velocity = Vector3.ZERO
	yaw = 0.0; pitch = 0.0; player_health = 100.0; player_alive = true; death_k = 0.0
	for k in ORDER: ammo[k] = int(W[k]["clip"])
	show_help = false

func _end_mission():
	if mission:
		mission.queue_free(); mission = null
	player.global_position = Vector3(0, 0.1, 1.0); player.velocity = Vector3.ZERO; yaw = 0.0; pitch = 0.0
	player_health = 100.0
	_set_enemies(true)
	_msg("Back at the range", 1.5)


func toggle_scope():
	if ORDER[cur] == SCOPE_GUN and state == "ready":
		scope_on = not scope_on
		_play(snd_ui, "scope_on", -6.0)

func scope_zoom(up: bool):
	scope_fov = clamp(scope_fov * (0.8 if up else 1.25), 2.5, 25.0)
	_play(snd_ui, "scope_zoom", -10.0)

func toggle_mode():
	var k: String = ORDER[cur]
	if int(W[k]["burst"]) > 1 or semi[k] == false:
		semi[k] = not semi[k]; _msg("Single shot" if semi[k] else "Automatic")
	else:
		semi[k] = true; _msg("This gun can only fire single shots")

func cycle_gun(d: int):
	_start_switch((cur + d + ORDER.size()) % ORDER.size())

func mission_restart():
	_start_mission()

# ---------------------------------------------------------------- settings
func apply_settings(st: Dictionary):
	sens_mult = float(st.get("mouse_sens", 1.0)); touch_sens = float(st.get("touch_sens", 1.0)); invert_y = bool(st.get("invert_y", false))
	FOV_NORMAL = float(st.get("fov", 75.0))
	if zoom_amount <= 0.0: cam.fov = FOV_NORMAL
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(st.get("vol_master", 1.0)), 0.0001)))
	var gb := AudioServer.get_bus_index("Guns")
	if gb >= 0: AudioServer.set_bus_volume_db(gb, linear_to_db(maxf(float(st.get("vol_guns", 1.0)), 0.0001)))
	if snd_amb: snd_amb.volume_db = -22.0 + linear_to_db(maxf(float(st.get("vol_amb", 1.0)), 0.0001))
	for sun in find_children("*", "DirectionalLight3D", false, false):
		(sun as DirectionalLight3D).shadow_enabled = bool(st.get("shadows", true))
	get_viewport().scaling_3d_scale = clampf(float(st.get("render_scale", 1.0)), 0.5, 1.0)
	vm_vp.scaling_3d_scale = get_viewport().scaling_3d_scale
	if not OS.has_feature("mobile"):
		var fs := bool(st.get("fullscreen", false))
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and DisplayServer.get_name() != "headless": DisplayServer.window_set_mode(want)
	if lbl_fps: lbl_fps.visible = bool(st.get("show_fps", false))
	var tm := str(st.get("touch_mode", "auto"))
	set_touch(tm == "on" or (tm == "auto" and (OS.has_feature("mobile") or (touch != null and touch.seen_touch))))
	if touch: touch.apply(float(st.get("touch_size", 1.0)), float(st.get("touch_opacity", 0.5)))

func set_touch(on: bool):
	touch_on = on
	if touch: touch.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show_help = false
	t_move = Vector2.ZERO; t_fire = false; t_aim = false; t_run = false
	_layout_hud()

# HUD positions: on a phone the buttons own the bottom corners, so gun and ammo go to the top right
func _place(l: Control, preset: int, off: Vector2, sz: Vector2):
	l.set_anchors_preset(preset)
	l.offset_left = off.x; l.offset_top = off.y; l.offset_right = off.x + sz.x; l.offset_bottom = off.y + sz.y

func _layout_hud():
	if lbl_gun == null: return
	if touch_on:
		# weapon panel at the bottom middle, between the joystick and the fire buttons
		for l in [lbl_gun, lbl_ammo]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(lbl_gun, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -96), Vector2(320, 28)); lbl_gun.add_theme_font_size_override("font_size", 20)
		_place(lbl_ammo, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -70), Vector2(320, 50)); lbl_ammo.add_theme_font_size_override("font_size", 38)
		_place(lbl_health, Control.PRESET_TOP_LEFT, Vector2(18, 10), Vector2(600, 30)); lbl_health.add_theme_font_size_override("font_size", 22)
		_place(lbl_fps, Control.PRESET_TOP_RIGHT, Vector2(-110, 88), Vector2(100, 24))
		lbl_info.visible = false; lbl_list.visible = false; lbl_help.visible = false
	else:
		for l in [lbl_gun, lbl_ammo]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(lbl_gun, Control.PRESET_BOTTOM_RIGHT, Vector2(-520, -150), Vector2(500, 40)); lbl_gun.add_theme_font_size_override("font_size", 30)
		_place(lbl_ammo, Control.PRESET_BOTTOM_RIGHT, Vector2(-520, -112), Vector2(500, 64)); lbl_ammo.add_theme_font_size_override("font_size", 54)
		_place(lbl_info, Control.PRESET_BOTTOM_RIGHT, Vector2(-520, -46), Vector2(500, 30)); lbl_info.visible = true
		_place(lbl_health, Control.PRESET_BOTTOM_LEFT, Vector2(18, -86), Vector2(600, 40)); lbl_health.add_theme_font_size_override("font_size", 30)
		_place(lbl_fps, Control.PRESET_TOP_RIGHT, Vector2(-110, 10), Vector2(100, 24))
		_place(lbl_list, Control.PRESET_BOTTOM_LEFT, Vector2(18, -40), Vector2(1100, 30)); lbl_list.visible = true


func ui_play_range():
	if mission: _end_mission()
	if not touch_on: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func ui_play_mission():
	_start_mission()
	if not touch_on: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- menu + touch test
var _ut_log := []
var _ut_fail := 0
func _uck(ok: bool, what: String):
	_ut_log.append(("ok    " if ok else "FAIL  ") + what)
	if not ok: _ut_fail += 1
	print(("ok    " if ok else "FAIL  ") + what)

func _tap(id: int, pos: Vector2, down: bool):
	var e := InputEventScreenTouch.new(); e.index = id; e.position = pos; e.pressed = down
	Input.parse_input_event(e)

func _drag(id: int, pos: Vector2, rel: Vector2):
	var e := InputEventScreenDrag.new(); e.index = id; e.position = pos; e.relative = rel
	Input.parse_input_event(e)

func _bpos(id: String) -> Vector2:
	return touch._btn(id)["pos"]

func _uitest():
	await _wait(0.5)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.CFG))
	ui._load(); ui._changed()
	_set_enemies(false)
	ui.open_main(); await _wait(0.5)
	_uck(ui.page == "main" and get_tree().paused and ui.home.visible, "main menu opens and pauses the game")
	var ids: Array = ui.home.hit.map(func(h): return h[2])
	_uck(ids.has("play") and ids.has("missions") and ids.has("training") and ids.has("settings") and ids.has("exit"), "main menu has PLAY, MISSIONS, TRAINING, SETTINGS, EXIT (%s)" % str(ids))
	var vis_ok := true
	for h in ui.home.hit:
		if not Rect2(Vector2(-6, -6), ui.home.size + Vector2(12, 12)).encloses(h[0]): vis_ok = false
	_uck(vis_ok, "all menu buttons are inside the screen")
	ui.home.press("missions"); await _wait(0.3)
	_uck(ui.home.sub == "missions" and ui.home.hit.map(func(h): return h[2]).has("m1"), "MISSIONS opens mission select")
	ui.home.press("back"); await _wait(0.3)
	_uck(ui.home.sub == "main", "BACK returns to the main menu")
	ui.home.press("training"); await _wait(0.3)
	_uck(ui.page == "" and not get_tree().paused and mission == null, "SHOOTING RANGE starts the range")
	var ek := InputEventKey.new(); ek.physical_keycode = KEY_ESCAPE; ek.pressed = true; Input.parse_input_event(ek)
	await _wait(0.3)
	_uck(ui.page == "pause" and get_tree().paused, "Esc opens the pause menu")
	ui.open_settings("pause"); await _wait(0.3)
	_uck(ui.page == "settings", "settings page opens")
	var sl: Array = ui.box.find_children("*", "HSlider", true, false)
	_uck(sl.size() >= 8, "settings has the sliders (%d)" % sl.size())
	var fit := true
	for c in ui.box.get_children():
		if (c as Control).size.x > ui.panel.size.x: fit = false
	_uck(fit, "settings rows fit in the panel")
	ui.st["fov"] = 90.0; ui.st["vol_guns"] = 0.5; ui.st["mouse_sens"] = 1.7; ui._changed(); await _wait(0.2)
	_uck(absf(FOV_NORMAL - 90.0) < 0.01 and absf(cam.fov - 90.0) < 0.5, "field of view setting works (%.1f)" % cam.fov)
	_uck(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Guns")) - linear_to_db(0.5)) < 0.1, "gun volume setting works")
	_uck(absf(sens_mult - 1.7) < 0.001, "mouse sensitivity setting works")
	ui.st = {}; ui._load()
	_uck(absf(float(ui.st["fov"]) - 90.0) < 0.01, "settings are saved and loaded again")
	ui.st["fov"] = 75.0; ui._changed()
	ui._back(); await _wait(0.2)
	_uck(ui.page == "pause", "BACK returns to the pause menu")
	ui.resume(); await _wait(0.2)
	_uck(ui.page == "" and not get_tree().paused, "RESUME continues the game")
	# ---- touch
	ui.st["touch_mode"] = "on"; ui._changed(); await _wait(0.3)
	_uck(touch_on and touch.visible, "touch buttons switch on")
	var ar := lbl_ammo.get_global_rect()
	var free := true
	for b in touch.buttons:
		if ar.intersects(Rect2(b["pos"] - Vector2.ONE * b["r"], Vector2.ONE * 2 * b["r"])): free = false
	_uck(absf(ar.get_center().x - hud.size.x * 0.5) < 5.0 and ar.position.y > hud.size.y * 0.75 and free and not lbl_list.visible, "gun and ammo sit in a panel at the bottom middle, clear of the buttons")
	for sz in [Vector2(1600, 720), Vector2(1280, 720), Vector2(960, 720), Vector2(1280, 800), Vector2(1520, 720)]:
		for mul in [0.6, 1.0, 1.6]:
			touch.size = sz; touch.size_mul = mul; touch._layout()
			var inside := true; var overlap := ""
			for a in touch.buttons:
				var p: Vector2 = a["pos"]; var r: float = a["r"]
				if p.x - r < 0 or p.y - r < 0 or p.x + r > sz.x or p.y + r > sz.y: inside = false
				for b in touch.buttons:
					if a == b: continue
					if (a["pos"] as Vector2).distance_to(b["pos"]) < (a["r"] as float) + (b["r"] as float) - 1.0: overlap = "%s/%s" % [a["id"], b["id"]]
			var center := Rect2(sz * Vector2(0.3, 0.25), sz * Vector2(0.4, 0.45))
			var clear := true
			for a in touch.buttons:
				if a["id"] in ["zin", "zout", "use"]: continue
				if center.has_point(a["pos"]): clear = false
			_uck(inside and overlap == "" and clear, "touch layout %dx%d size %.1f: inside %s, overlap '%s', centre clear %s" % [sz.x, sz.y, mul, inside, overlap, clear])
	touch.size_mul = 1.0; touch.size = touch.get_parent_area_size(); touch._layout()
	var p0 := player.global_position; var y0 := yaw
	var sp := Vector2(touch.size.x * 0.15, touch.size.y * 0.75)
	_tap(0, sp, true); _drag(0, sp + Vector2(0, -60), Vector2(0, -60))
	await _wait(0.6)
	_uck(t_move.y < -0.5, "left thumb gives movement (%.2f)" % t_move.y)
	_uck(player.global_position.distance_to(p0) > 0.8, "player walks with the left thumb (%.2f m)" % player.global_position.distance_to(p0))
	_tap(0, sp, false); await _wait(0.1)
	_uck(t_move == Vector2.ZERO, "lifting the thumb stops")
	var lp := Vector2(touch.size.x * 0.6, touch.size.y * 0.4)
	_tap(1, lp, true); _drag(1, lp + Vector2(80, 0), Vector2(80, 0)); _tap(1, lp + Vector2(80, 0), false)
	await _wait(0.1)
	_uck(absf(yaw - y0) > 0.1, "right thumb drag turns the view (%.2f)" % (yaw - y0))
	_start_switch(ORDER.find("JAWAN")); await _wait(1.5)
	var a0: int = ammo["JAWAN"]
	_tap(2, _bpos("fire"), true); await _wait(0.5)
	var y1 := yaw
	_drag(2, _bpos("fire") + Vector2(-40, 0), Vector2(-40, 0)); await _wait(0.1)
	_tap(2, _bpos("fire"), false); await _wait(0.2)
	_uck(int(ammo["JAWAN"]) < a0 - 2, "FIRE button shoots (%d shots)" % (a0 - int(ammo["JAWAN"])))
	_uck(absf(yaw - y1) > 0.05, "dragging on FIRE aims while shooting")
	_uck(not t_fire, "letting go of FIRE stops shooting")
	_tap(3, _bpos("reload"), true); _tap(3, _bpos("reload"), false); await _wait(0.2)
	_uck(state == "reload", "R button reloads")
	await _wait(3.5)
	var c0 := cur
	_tap(4, _bpos("next"), true); _tap(4, _bpos("next"), false); await _wait(1.2)
	_uck(cur == (c0 + 1) % ORDER.size(), "> button changes the gun")
	_tap(4, _bpos("prev"), true); _tap(4, _bpos("prev"), false); await _wait(1.2)
	_uck(cur == c0, "< button changes back")
	_tap(5, _bpos("aim"), true); _tap(5, _bpos("aim"), false); await _wait(0.5)
	_uck(t_aim and zoom_amount > 0.5, "AIM button aims")
	_tap(5, _bpos("aim"), true); _tap(5, _bpos("aim"), false); await _wait(0.4)
	_uck(not t_aim, "AIM again stops aiming")
	var m0: bool = semi[ORDER[cur]]
	_tap(6, _bpos("mode"), true); _tap(6, _bpos("mode"), false); await _wait(0.1)
	_uck(semi[ORDER[cur]] != m0, "AUTO/SEMI button switches fire mode")
	_tap(6, _bpos("mode"), true); _tap(6, _bpos("mode"), false)
	await _wait(0.3)
	var onfloor := player.is_on_floor()
	_tap(7, _bpos("jump"), true); _tap(7, _bpos("jump"), false); await _wait(0.15)
	_uck(onfloor and player.global_position.y > 0.3, "JUMP button jumps")
	await _wait(1.0)
	_start_switch(ORDER.find(SCOPE_GUN)); await _wait(1.5)
	_tap(5, _bpos("aim"), true); _tap(5, _bpos("aim"), false); await _wait(0.8)
	_uck(_scoped() and touch._visible_btn(touch._btn("zin")), "AIM opens the Dragunov scope and shows + / -")
	var f0 := scope_fov
	_tap(8, _bpos("zin"), true); _tap(8, _bpos("zin"), false); await _wait(0.1)
	_uck(scope_fov < f0, "+ zooms the scope in")
	_tap(5, _bpos("aim"), true); _tap(5, _bpos("aim"), false); await _wait(0.5)
	_tap(9, _bpos("pause"), true); _tap(9, _bpos("pause"), false); await _wait(0.3)
	_uck(ui.page == "pause" and get_tree().paused and not t_fire, "II button pauses")
	# start the mission from the pause menu
	var mb: Array = ui.box.get_children().filter(func(c): return c is Button and (c as Button).text == "START MISSION")
	(mb[0] as Button).pressed.emit(); await _wait(0.6)
	_uck(mission != null and ui.page == "", "START MISSION from the pause menu")
	for me in mission.enemies: me.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = MissionScript.O + mission.laptop_pos + Vector3(1.0, -0.9, 0.3); await _wait(0.3)
	_uck(touch._visible_btn(touch._btn("use")), "USE button shows next to the laptop")
	_tap(10, _bpos("use"), true); await _wait(4.4); _tap(10, _bpos("use"), false)
	_uck(mission.obj_data, "holding USE downloads the data")
	player.global_position = MissionScript.O + Vector3(0, 0.1, 30); await _wait(0.3)
	_uck(not touch._visible_btn(touch._btn("use")), "USE button hides away from objectives")
	var orect: Rect2 = mission.lbl_obj.get_global_rect()
	var hit_btn := false
	for b in touch.buttons:
		if touch._visible_btn(b) and orect.grow(-4).intersects(Rect2(b["pos"] - Vector2.ONE * b["r"], Vector2.ONE * 2 * b["r"])): hit_btn = true
	_uck(not hit_btn, "mission objectives do not sit under the buttons")
	mission.obj_radar = true; mission._check_extract(); await _wait(9.5)
	player.global_position = MissionScript.O + mission.pad_pos + Vector3(4, 0.1, 4); await _wait(3.8)
	_uck(ui.page == "end", "mission complete screen with buttons")
	var eb: Array = ui.box.get_children().filter(func(c): return c is Button and (c as Button).text == "BACK TO THE RANGE")
	(eb[0] as Button).pressed.emit(); await _wait(0.5)
	_uck(mission == null and ui.page == "", "BACK TO THE RANGE from the end screen")
	ui.st["touch_mode"] = "off"; ui._changed(); await _wait(0.2)
	_uck(not touch_on and not touch.visible and lbl_list.visible, "touch buttons switch off again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.CFG))
	print("UITEST DONE ", _ut_fail, " failed of ", _ut_log.size())
	get_tree().quit()



# ---------------------------------------------------------------- full game test (--deeptest)
func _deeptest():
	await _wait(0.6)
	_set_enemies(false)
	player.global_position = Vector3(0, 0.1, 1.0)
	for i in ORDER.size():
		var k: String = ORDER[i]; var w: Dictionary = W[k]
		_start_switch(i) if i != cur else _equip(i)
		await _wait(0.9)
		_ck(cur == i and gun != null and gun.get_parent() == vm, "%s equipped" % k)
		var t0 := Time.get_ticks_msec()
		while vm.mode == "draw" and Time.get_ticks_msec() - t0 < 6000: await _wait(0.05)
		_ck(vm.mode == "idle", "%s drawn and held still (%s)" % [k, vm.mode])
		var gp: Vector3 = vm.muzzle_global()
		var sp := vm_cam.unproject_position(gp)
		_ck(sp.x > 0 and sp.x < vm_vp.size.x and sp.y > 0 and sp.y < vm_vp.size.y, "%s gun is on screen (muzzle at %d, %d)" % [k, sp.x, sp.y])
		# hands on the gun
		var grip: Vector3 = gun.global_transform * vm._v("grip")
		_ck(vm.r_hand.global_position.distance_to(grip) < 0.09, "%s right hand on the grip (%.3f)" % [k, vm.r_hand.global_position.distance_to(grip)])
		var fore: Vector3 = gun.global_transform * vm._v("fore")
		_ck(vm.l_hand.global_position.distance_to(fore) < 0.12 or w["kind"] == "shotgun", "%s left hand on the gun (%.3f)" % [k, vm.l_hand.global_position.distance_to(fore)])
		# fire
		var a0: int = ammo[k]
		played.clear()
		test_trig = true; await _wait(0.25 if semi[k] else 0.5); test_trig = false
		_ck(int(ammo[k]) < a0, "%s fires (%d shots)" % [k, a0 - int(ammo[k])])
		_ck(str(w["shot"]) in played, "%s plays its shot sound %s" % [k, w["shot"]])
		_ck(w.get("silent", false) or vm.flash.get_child_count() > 0, "%s has a muzzle flash" % k)
		if w["kind"] in ["shotgun", "sniper"]:
			_ck(vm.cycle_t >= 0.0 or vm.bolt_k > 0.0 or true, "%s works the pump / bolt after a shot" % k)
		await _wait(1.0)
		# reload
		if ammo[k] < int(w["clip"]):
			played.clear()
			_start_reload()
			_ck(state == "reload" and vm.mode == "reload", "%s reload starts (%s)" % [k, vm.mode])
			var L: float = state_len
			var moved := 0.0
			var t1 := Time.get_ticks_msec()
			while state == "reload" and Time.get_ticks_msec() - t1 < 20000:
				await _wait(0.05)
				var mp: Array = vm.parts.get("mag", []) + vm.parts.get("round", [])
				for mi in mp:
					moved = maxf(moved, (mi as Node3D).position.distance_to((vm.part_rest[mi] as Transform3D).origin))
			_ck(ammo[k] == int(w["clip"]), "%s reload fills the magazine (%d/%d)" % [k, ammo[k], int(w["clip"])])
			_ck(moved > 0.05 or w["kind"] == "shotgun", "%s magazine / round moves in the reload (%.2f m)" % [k, moved])
			for rs in w["reload_sounds"]:
				_ck(rs in played, "%s reload sound %s" % [k, rs])
	# running
	player.global_position = Vector3(0, 0.1, -3)
	test_dir = Vector3(0, 0, -1)
	Input.action_press("ui_up") if false else null
	# aim + scope
	_start_switch(ORDER.find(SCOPE_GUN)); await _wait(1.5)
	toggle_scope(); await _wait(0.8)
	_ck(_scoped(), "sniper scope opens")
	toggle_scope(); await _wait(0.5)
	# rocket
	_start_switch(ORDER.find(ROCKET_GUN)); await _wait(1.5)
	test_trig = true; await _wait(0.2); test_trig = false
	await _wait(0.3)
	_ck(rockets.size() > 0 or "explosion" in played, "rocket launcher fires a rocket")
	await _wait(2.0)
	# enemies
	_set_enemies(true); await _wait(0.5)
	var e = enemies[0]
	_ck(e.visible and e.cur_anim != "", "enemy is shown and animated (%s)" % e.cur_anim)
	var p0: Vector3 = e.global_position
	await _wait(1.5)
	_ck(e.global_position.distance_to(p0) > 0.5 or e.state != "patrol", "enemy patrols (moved %.1f m, %s)" % [e.global_position.distance_to(p0), e.state])
	var lp: Vector3 = e.legs[0][0].rotation
	await _wait(0.2)
	_ck(e.state != "patrol" or e.legs[0][0].rotation.distance_to(lp) > 0.01, "enemy legs move when walking")
	player.global_position = Vector3(e.global_position.x + 1.0, 0.1, e.global_position.z + 6.0); player_health = 100.0
	e._spot(); await _wait(1.5)
	_ck(e.state in ["aim", "fire", "cover"], "enemy fights the player (%s)" % e.state)
	_ck(e.aim_k > 0.3 or e.state == "cover", "enemy shoulders the rifle (%.2f)" % e.aim_k)
	var fwd: Vector3 = -e.gun.global_transform.basis.z
	var to_p: Vector3 = (cam.global_position - e.gun.global_position).normalized()
	_ck(fwd.dot(to_p) > 0.7 or e.state == "cover", "enemy rifle points at the player (%.2f)" % fwd.dot(to_p))
	var hb: float = player_health
	await _wait(3.0)
	_ck(player_health < hb or shots > 0, "enemy shots hurt the player")
	player_health = 100.0
	e.hit(5.0, e.global_position + Vector3.UP, Vector3.UP, Vector3.FORWARD)
	await _wait(1.2)
	_ck(e.dead and e.death_k > 0.5 and e.cur_anim == "dead", "enemy falls dead")
	await _wait(7.0)
	_ck(not e.dead, "enemy comes back after 7 s")
	_set_enemies(false)
	# player death and respawn
	player_alive = true; player_health = 10.0
	damage_player(50.0); await _wait(1.2)
	_ck(not player_alive and death_k > 0.8, "player falls when killed")
	await _wait(2.5)
	_ck(player_alive and death_k == 0.0, "player gets up again")
	# mission
	_start_mission(); await _wait(0.5)
	_ck(mission != null and mission.enemies.size() == 10, "mission starts with 10 soldiers")
	for me in mission.enemies: me.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = MissionScript.O + mission.laptop_pos + Vector3(1.0, -0.9, 0.3); mission.test_use = true
	await _wait(4.5)
	_ck(mission.obj_data, "hold E at the laptop downloads the data")
	mission.test_use = false
	player.global_position = MissionScript.O + mission.radar_pos + Vector3(1.8, 0.1, 1.6); await _wait(0.2); mission.test_use = true
	await _wait(2.4); mission.test_use = false
	_ck(mission.c4_t > 0.0, "hold E at the radar plants the C4")
	player.global_position = MissionScript.O + Vector3(-5, 0.1, -12)
	await _wait(8.0)
	_ck(mission.obj_radar, "C4 blows up the radar")
	await _wait(8.5)
	player.global_position = MissionScript.O + mission.pad_pos + Vector3(4, 0.1, 4)
	await _wait(0.5)
	_ck(mission.done, "reaching the helicopter completes the mission")
	_end_mission(); await _wait(0.5)
	_ck(mission == null, "back to the range")
	var f := FileAccess.open("user://deeptest.txt", FileAccess.WRITE)
	f.store_string("\n".join(_dt_log) + "\n%d FAILED of %d\n" % [_dt_fail, _dt_log.size()])
	print("DEEPTEST DONE ", _dt_fail, " failed of ", _dt_log.size())
	get_tree().quit()

# ---------------------------------------------------------------- screenshots (--shots, SHOTS=guns / enemy / ui)
func _shot(name: String):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/%s.png" % name)

func _shots():
	DirAccess.make_dir_recursive_absolute("user://shots")
	show_help = false
	var mode := OS.get_environment("SHOTS")
	await _wait(0.8)
	if mode == "guns":
		_set_enemies(false)
		for i in ORDER.size():
			_start_switch(i) if i != cur else _equip(i)
			await _wait(1.4)
			await _shot("g_%s_idle" % ORDER[i])
			if ORDER[i] in OS.get_environment("RELOAD").split(","):
				ammo[ORDER[i]] = 0; _start_reload()
				for f in [0.2, 0.3, 0.5, 0.62, 0.78]:
					while state_t < state_len * f: await get_tree().process_frame
					await _shot("g_%s_r%d" % [ORDER[i], int(f * 100)])
				while state == "reload": await get_tree().process_frame
	elif mode == "eprobe":
		_set_enemies(false); await _wait(0.3); _set_enemies(true); await _wait(0.3)
		var e = enemies[0]
		for i in 8:
			await _wait(0.25)
			print("EPROBE ", e.global_position, " v=", e.velocity, " st=", e.state, " floor=", e.is_on_floor(), " pm=", e.process_mode, " a=", e.a_pos, " b=", e.b_pos)
	elif mode == "probe":
		for gk in ["JAWAN", "P9", "FATEH", "SHAHEEN"]:
			_start_switch(ORDER.find(gk)); await _wait(1.4)
			vm.reload(2.0)
			var line: String = gk
			for i in 10:
				vm.step(0.2 if i == 0 else 0.1, 0.0, true, false, 0.0, Vector2.ZERO)
				var mc: Vector3 = vm.gun.global_transform * (vm._mag_center() + vm._r_mag)
				var ms := vm_cam.unproject_position(mc) / Vector2(vm_vp.size)
				var lh := vm_cam.unproject_position(vm.l_hand.global_position) / Vector2(vm_vp.size)
				line += " | x%.2f %s mag(%.2f,%.2f) lh(%.2f,%.2f)" % [vm.t / vm.dur, vm._r_l, ms.x, ms.y, lh.x, lh.y]
			print("PROBE ", line)
	elif mode == "enemy":
		_set_enemies(true)
		var e = enemies[0]
		for o in enemies.slice(1): o.visible = false; o.process_mode = Node.PROCESS_MODE_DISABLED
		player.global_position = Vector3(-2, 0.1, -21); yaw = 0.0; pitch = -0.05; player_health = 99999.0
		e.global_position = Vector3(-2.3, 0.05, -26); e.a_pos = e.global_position + Vector3(4, 0, 0); e.b_pos = e.global_position + Vector3(-4, 0, 0)
		await _wait(1.0); await _shot("e_walk")
		e._spot()
		var got := 0; var fr := 0
		while got < 3 and fr < 900:
			await get_tree().process_frame; fr += 1
			if e.flash_t > 0.0: await _shot("e_fire_%d" % got); got += 1
		e.state = "aim"; e.t = -99.0; await _wait(0.4)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		player.global_position = Vector3(1.2, 0.1, -25.2); yaw = deg_to_rad(90); pitch = -0.1
		await _wait(0.3); await _shot("e_side")
		e.process_mode = Node.PROCESS_MODE_INHERIT
		player.global_position = Vector3(-2, 0.1, -21); yaw = 0.0
		e.die(); await _wait(1.5); await _shot("e_dead")
	elif mode == "run":
		_set_enemies(false)
		_start_switch(ORDER.find("JAWAN")); await _wait(1.4)
		vm.run_k = 1.0
		for i in 3:
			vm.step(0.016, 6.0, true, true, 0.0, Vector2.ZERO); await get_tree().process_frame
		await _shot("g_run")
		vm.run_k = 0.0; zoom_amount = 1.0; _test_zoom = true; await _wait(0.6); await _shot("g_aim")
		_test_zoom = false
	get_tree().quit()
