# On-screen controls for phones and tablets.
# Left thumb: move (joystick appears where you touch, push to the edge to run).
# Right thumb: drag anywhere to look; FIRE can be held and dragged to aim while shooting.
# Buttons sit in the corners and along the edges so the middle of the screen stays clear.
extends Control

var main: Node
var seen_touch := false
var size_mul := 1.0
var opacity := 0.5
var buttons := []          # [{id, label, pos (relative), r, toggle, held_by, on}]
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var look_ids := {}         # touch index -> last position
var fire_id := -1

func setup(m: Node):
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	get_viewport().size_changed.connect(func(): set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT))
	_layout()

func apply(sz: float, op: float):
	size_mul = clampf(sz, 0.6, 1.6); opacity = clampf(op, 0.15, 1.0)
	_layout(); queue_redraw()

func _u() -> float:
	# one "unit" of button size: follows the shorter side of the screen,
	# but never so big that the buttons leave the screen or reach into the middle of the view
	var u := minf(size.x, size.y) / 720.0 * size_mul
	u = minf(u, size.x * 0.29 / 435.0)          # right cluster stays in the right 30 %
	u = minf(u, (size.y - 110.0) / 455.0)       # and below the top bar
	return maxf(u, 0.35)

func _layout():
	var u := _u(); var W := size.x; var H := size.y
	var keep := {}
	for b in buttons: keep[b["id"]] = b["on"]
	buttons = []
	# right thumb cluster (bottom right)
	_add("fire", "FIRE", Vector2(W - 125 * u, H - 135 * u), 72 * u)
	_add("aim", "AIM", Vector2(W - 285 * u, H - 95 * u), 50 * u)
	_add("jump", "JUMP", Vector2(W - 100 * u, H - 300 * u), 44 * u)
	_add("reload", "R", Vector2(W - 255 * u, H - 245 * u), 44 * u)
	_add("use", "USE", Vector2(W - 395 * u, H - 120 * u), 44 * u)
	# small buttons on the right edge, above the cluster
	_add("mode", "AUTO", Vector2(W - 60 * u, H - 420 * u), 34 * u)
	_add("zin", "+", Vector2(W - 400 * u, H - 250 * u), 34 * u)
	_add("zout", "-", Vector2(W - 400 * u, H - 330 * u), 34 * u)
	# top middle: change gun and pause
	_add("prev", "<", Vector2(W * 0.5 - 150 * u, 46 * u), 32 * u)
	_add("next", ">", Vector2(W * 0.5 + 150 * u, 46 * u), 32 * u)
	_add("pause", "II", Vector2(W * 0.5, 46 * u), 30 * u)
	# left edge: run lock
	_add("run", "RUN", Vector2(70 * u, H - 330 * u), 36 * u, true)
	for b in buttons:
		if keep.has(b["id"]): b["on"] = keep[b["id"]]
	queue_redraw()

func _add(id: String, label: String, pos: Vector2, r: float, toggle := false):
	buttons.append({"id": id, "label": label, "pos": pos, "r": r, "toggle": toggle, "held_by": -1, "on": false})

func _btn(id: String) -> Dictionary:
	for b in buttons:
		if b["id"] == id: return b
	return {}

func _visible_btn(b: Dictionary) -> bool:
	var id: String = b["id"]
	if id == "use": return main.mission != null and main.mission.lbl_use != null and main.mission.lbl_use.text.begins_with("Hold")
	if id == "zin" or id == "zout": return main._scoped()
	return true

func _hit(p: Vector2) -> Dictionary:
	for b in buttons:
		if _visible_btn(b) and p.distance_to(b["pos"]) <= (b["r"] as float) * 1.15:
			return b
	return {}

func _input(e: InputEvent):
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if not seen_touch:
			seen_touch = true
			if not main.touch_on and main.ui and main.ui.st.get("touch_mode", "auto") == "auto":
				main.set_touch(true)
	if not visible or get_tree().paused or main.ui == null or main.ui.menu_open():
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			var b := _hit(t.position)
			if not b.is_empty():
				_press(b, t.index); get_viewport().set_input_as_handled(); return
			if t.position.x < size.x * 0.42 and t.position.y > size.y * 0.3 and stick_id < 0:
				stick_id = t.index; stick_origin = t.position; stick_pos = t.position
			else:
				look_ids[t.index] = t.position
			get_viewport().set_input_as_handled()
		else:
			_release(t.index)
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == stick_id:
			stick_pos = d.position
			var r := 70.0 * _u()
			var v := (stick_pos - stick_origin) / r
			main.t_run = v.length() > 1.25 or _btn("run").get("on", false)
			if v.length() > 1.0: v = v.normalized()
			main.t_move = v
		elif look_ids.has(d.index) or d.index == fire_id:
			main.touch_look(d.relative)
		get_viewport().set_input_as_handled()
		queue_redraw()

func _press(b: Dictionary, idx: int):
	var id: String = b["id"]
	b["held_by"] = idx
	match id:
		"fire": main.t_fire = true; fire_id = idx
		"aim":
			if main.ORDER[main.cur] == main.SCOPE_GUN: main.toggle_scope()
			else: main.t_aim = not main.t_aim
		"jump": main.t_jump = true
		"reload": main._start_reload()
		"use": main.t_use = true
		"mode": main.toggle_mode()
		"zin": main.scope_zoom(true)
		"zout": main.scope_zoom(false)
		"prev": main.cycle_gun(-1)
		"next": main.cycle_gun(1)
		"pause": main.ui.open_pause()
		"run":
			b["on"] = not b["on"]; main.t_run = b["on"]

func _release(idx: int):
	if idx == stick_id:
		stick_id = -1; main.t_move = Vector2.ZERO
		main.t_run = _btn("run").get("on", false)
	look_ids.erase(idx)
	if idx == fire_id:
		fire_id = -1; main.t_fire = false
	for b in buttons:
		if b["held_by"] == idx:
			b["held_by"] = -1
			if b["id"] == "use": main.t_use = false

func release_all():
	stick_id = -1; fire_id = -1; look_ids.clear()
	for b in buttons: b["held_by"] = -1
	main.t_move = Vector2.ZERO; main.t_fire = false; main.t_use = false
	queue_redraw()

func _process(_d: float):
	if visible: queue_redraw()

func _draw():
	var u := _u()
	var font := ThemeDB.fallback_font
	for b in buttons:
		if not _visible_btn(b): continue
		var p: Vector2 = b["pos"]; var r: float = b["r"]
		var lit: bool = b["held_by"] >= 0 or b["on"] or (b["id"] == "aim" and (main.t_aim or main.scope_on))
		var fill := Color(1, 1, 1, opacity * (0.45 if lit else 0.18))
		if b["id"] == "fire": fill = Color(1, 0.35, 0.25, opacity * (0.7 if lit else 0.35))
		draw_circle(p, r, fill)
		draw_arc(p, r, 0, TAU, 48, Color(1, 1, 1, opacity * 0.9), maxf(2.0, 2.5 * u), true)
		var label: String = b["label"]
		if b["id"] == "mode": label = "SEMI" if main.semi[main.ORDER[main.cur]] else "AUTO"
		var fs := int(maxf(12.0, r * (0.42 if label.length() > 2 else 0.7)))
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, p + Vector2(-tw * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, minf(1.0, opacity + 0.35)))
	# joystick
	if stick_id >= 0:
		var r := 70.0 * u
		draw_circle(stick_origin, r, Color(1, 1, 1, opacity * 0.15))
		draw_arc(stick_origin, r, 0, TAU, 48, Color(1, 1, 1, opacity * 0.8), 2.0, true)
		var k := stick_pos - stick_origin
		if k.length() > r: k = k.normalized() * r
		draw_circle(stick_origin + k, r * 0.42, Color(1, 1, 1, opacity * 0.55))
	else:
		# hint where the stick lives
		var hp := Vector2(150 * u, size.y - 150 * u)
		draw_arc(hp, 70 * u, 0, TAU, 48, Color(1, 1, 1, opacity * 0.35), 2.0, true)
		draw_circle(hp, 26 * u, Color(1, 1, 1, opacity * 0.2))
