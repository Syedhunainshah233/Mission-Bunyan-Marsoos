# Main menu and mission select in the "Mission Bunyan Marsoos" style:
# big gold PLAY button, green slanted buttons with icons, logo poster, waving flag, player card,
# and mission cards. Everything is laid out from the screen size, so it fits phones, tablets and PCs.
extends Control

var ui: Node
var main: Node
var sub := "main"            # main / missions
var t := 0.0
var font_b: FontVariation
var font_i: FontVariation
var tex := {}
var hit := []                # [Rect2, callable, id] for the buttons drawn this frame
var hover := ""
var pressed_id := ""
var flag_t := 0.0

func setup(u: Node):
	ui = u; main = u.main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font_b = FontVariation.new(); font_b.base_font = ThemeDB.fallback_font; font_b.variation_embolden = 1.1
	font_i = FontVariation.new(); font_i.base_font = ThemeDB.fallback_font; font_i.variation_embolden = 1.2
	font_i.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	for n in ["hero", "avatar", "flag", "card1", "card2", "card3", "card4", "card5", "i_play", "i_cross", "i_target", "i_gear", "i_pad", "i_exit",
			"i_star", "i_star_gold", "i_star_grey", "i_lock", "i_sound", "i_back", "i_info", "i_check"]:
		var p := "res://art/%s.png" % n
		if not ResourceLoader.exists(p): p = "res://art/%s.jpg" % n
		tex[n] = load(p)

func _k() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.6, 1.8)

func _process(delta: float):
	if not visible: return
	t += delta; flag_t += delta
	queue_redraw()

# ---------------------------------------------------------------- drawing helpers
func _txt(s: String, pos: Vector2, fs: int, col: Color, f: Font = null, outline := 0, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	var fo: Font = f if f else font_b
	if align == HORIZONTAL_ALIGNMENT_RIGHT and w <= 0.0:
		# right-aligned to the point given
		pos.x -= fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		align = HORIZONTAL_ALIGNMENT_LEFT; w = -1.0
	if outline > 0:
		draw_string_outline(fo, pos, s, align, w, fs, outline, Color(0, 0, 0, 0.85))
	draw_string(fo, pos, s, align, w, fs, col)

func _slant(r: Rect2, fill: Color, border: Color, bw: float, sk := 0.18):
	var o := r.size.y * sk
	var pts := PackedVector2Array([r.position + Vector2(o, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x - o, r.end.y), Vector2(r.position.x, r.end.y)])
	draw_colored_polygon(PackedVector2Array([p_add(pts[0], Vector2(4, 5)), p_add(pts[1], Vector2(4, 5)), p_add(pts[2], Vector2(4, 5)), p_add(pts[3], Vector2(4, 5))]), Color(0, 0, 0, 0.45))
	draw_colored_polygon(pts, fill)
	# light top half for a shiny look
	var mid := r.position.y + r.size.y * 0.48
	var o2 := o * 0.52
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(r.end.x - o2, mid), Vector2(r.position.x + o2, mid)]), Color(1, 1, 1, 0.09))
	var loop := pts.duplicate(); loop.append(pts[0])
	draw_polyline(loop, border, bw, true)

func p_add(a: Vector2, b: Vector2) -> Vector2:
	return a + b

func _btn(id: String, r: Rect2, cb: Callable):
	hit.append([r, cb, id])

func _menu_button(id: String, r: Rect2, title: String, subtitle: String, icon: String, gold: bool, cb: Callable):
	var k := _k()
	var hov := hover == id; var prs := pressed_id == id
	var rr := r.grow(3.0 * k) if hov else r
	if prs: rr.position += Vector2(2, 2)
	if gold:
		_slant(rr, Color(0.98, 0.72, 0.1) if not hov else Color(1, 0.8, 0.2), Color(1, 0.95, 0.6), 3.0 * k)
	else:
		_slant(rr, Color(0.06, 0.24, 0.1, 0.94) if not hov else Color(0.1, 0.32, 0.13, 0.96), Color(0.95, 0.76, 0.25), 2.5 * k)
	var ic: Texture2D = tex[icon]
	var isz := rr.size.y * (0.52 if gold else 0.5)
	var ix := rr.position.x + rr.size.y * 0.45
	draw_texture_rect(ic, Rect2(Vector2(ix, rr.position.y + (rr.size.y - isz) * 0.5), Vector2(isz, isz)), false, Color(0.08, 0.06, 0.02) if gold else Color(1, 0.83, 0.3))
	var tx := ix + isz + 22 * k
	var tcol := Color(0.06, 0.05, 0.02) if gold else Color(1, 1, 1)
	var fs := int((44.0 if gold else 27.0) * k)
	_txt(title, Vector2(tx, rr.position.y + rr.size.y * (0.52 if gold else 0.5)), fs, tcol, font_b, 0 if gold else int(4 * k))
	_txt(subtitle, Vector2(tx, rr.position.y + rr.size.y * 0.8), int((19.0 if gold else 16.0) * k), Color(0.15, 0.1, 0.02) if gold else Color(0.85, 0.9, 0.82), font_b)
	# >> chevrons
	var cx := rr.end.x - rr.size.y * 0.75; var cy := rr.position.y + rr.size.y * 0.5; var s := rr.size.y * 0.13
	var cc := Color(0.25, 0.15, 0.0) if gold else Color(1, 0.83, 0.3)
	for j in 2:
		var x0 := cx + j * s * 1.1
		draw_polyline(PackedVector2Array([Vector2(x0 - s * 0.5, cy - s), Vector2(x0 + s * 0.4, cy), Vector2(x0 - s * 0.5, cy + s)]), cc, 4.0 * k, true)
	_btn(id, rr, cb)

func _flag(pos: Vector2, w: float, h: float):
	# pole + a waving flag (drawn in vertical strips that move like cloth)
	var k := _k()
	draw_rect(Rect2(pos + Vector2(-6 * k, -10 * k), Vector2(6 * k, h * 2.6)), Color(0.75, 0.75, 0.72))
	draw_circle(pos + Vector2(-3 * k, -12 * k), 6 * k, Color(0.9, 0.8, 0.4))
	var tx: Texture2D = tex["flag"]
	var n := 24
	for i in n:
		var u0 := float(i) / n; var u1 := float(i + 1) / n
		var a0 := sin(flag_t * 3.0 - u0 * 7.0) * h * 0.06 * u0; var a1 := sin(flag_t * 3.0 - u1 * 7.0) * h * 0.06 * u1
		var sh0 := 0.82 + 0.18 * cos(flag_t * 3.0 - u0 * 7.0); var sh1 := 0.82 + 0.18 * cos(flag_t * 3.0 - u1 * 7.0)
		var pts := PackedVector2Array([pos + Vector2(u0 * w, a0), pos + Vector2(u1 * w, a1), pos + Vector2(u1 * w, a1 + h), pos + Vector2(u0 * w, a0 + h)])
		var uvs := PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
		var cols := PackedColorArray([Color(sh0, sh0, sh0), Color(sh1, sh1, sh1), Color(sh1, sh1, sh1), Color(sh0, sh0, sh0)])
		draw_polygon(pts, cols, uvs, tx)

func _panel(r: Rect2, col := Color(0.03, 0.05, 0.03, 0.78), border := Color(0.95, 0.76, 0.25, 0.9), rad := 10.0):
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.border_color = border; sb.set_border_width_all(2); sb.set_corner_radius_all(int(rad))
	sb.shadow_color = Color(0, 0, 0, 0.4); sb.shadow_size = 6
	draw_style_box(sb, r)

func _player_card():
	var k := _k()
	var r := Rect2(Vector2(18, 14) * k, Vector2(330, 84) * k)
	_panel(r, Color(0.03, 0.06, 0.12, 0.78), Color(0.95, 0.76, 0.25, 0.9), 8)
	draw_texture_rect(tex["avatar"], Rect2(r.position + Vector2(8, 8) * k, Vector2(68, 68) * k), false)
	draw_rect(Rect2(r.position + Vector2(8, 8) * k, Vector2(68, 68) * k), Color(0.95, 0.76, 0.25), false, 2.0)
	var lv: int = ui.level(); var frac: float = ui.level_frac()
	_txt(str(ui.prof["name"]), r.position + Vector2(90, 34) * k, int(24 * k), Color.WHITE, font_b, int(3 * k))
	_txt("Level %d" % lv, r.position + Vector2(90, 58) * k, int(17 * k), Color(0.9, 0.9, 0.85), font_b)
	var bar := Rect2(r.position + Vector2(90, 66) * k, Vector2(225, 9) * k)
	draw_rect(bar, Color(0.1, 0.1, 0.1, 0.9)); draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(0.98, 0.78, 0.15))

func _small_button(id: String, r: Rect2, icon: String, label: String, cb: Callable, on := true):
	var k := _k()
	var hov := hover == id
	_panel(r.grow(2 if hov else 0), Color(0.03, 0.05, 0.03, 0.85), Color(0.95, 0.76, 0.25, 1.0 if hov else 0.8), 10)
	var isz := r.size.y * 0.55
	draw_texture_rect(tex[icon], Rect2(r.position + Vector2(r.size.y * 0.25, (r.size.y - isz) * 0.5), Vector2(isz, isz)), false, Color.WHITE if on else Color(0.5, 0.5, 0.5))
	if label != "":
		_txt(label, r.position + Vector2(r.size.y * 0.25 + isz + 10 * k, r.size.y * 0.64), int(20 * k), Color.WHITE if on else Color(0.6, 0.6, 0.6), font_b)
	_btn(id, r, cb)

func _toggle(id: String, r: Rect2, icon: String, label: String, on: bool, cb: Callable):
	var k := _k()
	_small_button(id, r, icon, label, cb, on)
	var sw := Rect2(Vector2(r.end.x - 70 * k, r.position.y + r.size.y * 0.25), Vector2(56, r.size.y * 0.5 / k) * k)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.1, 0.7, 0.25) if on else Color(0.35, 0.35, 0.35); sb.set_corner_radius_all(int(sw.size.y * 0.5))
	draw_style_box(sb, sw)
	draw_circle(Vector2(sw.end.x - sw.size.y * 0.5 if on else sw.position.x + sw.size.y * 0.5, sw.position.y + sw.size.y * 0.5), sw.size.y * 0.42, Color.WHITE)

func _stars(pos: Vector2, n: int, got: int, sz: float):
	for i in n:
		draw_texture_rect(tex["i_star_gold" if i < got else "i_star_grey"], Rect2(pos + Vector2(i * sz * 1.05, 0), Vector2(sz, sz)), false)

# ---------------------------------------------------------------- pages
func _draw():
	hit.clear()
	var k := _k(); var W := size.x; var H := size.y
	# darken the live 3D view behind, stronger on the left where the buttons are
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.04, 0.02, 0.35))
	var steps := 24
	for i in steps:
		var a := 0.55 * (1.0 - float(i) / steps)
		draw_rect(Rect2(Vector2(W * 0.6 * i / steps, 0), Vector2(W * 0.6 / steps + 1, H)), Color(0.0, 0.05, 0.02, a))
	if sub == "main": _draw_main(k, W, H)
	else: _draw_missions(k, W, H)

func _draw_main(k: float, W: float, H: float):
	_player_card()
	# settings gear top right
	_small_button("gear", Rect2(Vector2(W - 82 * k, 16 * k), Vector2(64, 64) * k), "i_gear", "", func(): ui.open_settings("main"))
	# logo poster on the right, floating a little
	var ps := minf(H * 0.78, W * 0.44)
	var pp := Vector2(W - ps - W * 0.05, H * 0.15 + sin(t * 1.2) * 4.0 * k)
	draw_rect(Rect2(pp + Vector2(8, 10) * k, Vector2(ps, ps)), Color(0, 0, 0, 0.45))
	draw_texture_rect(tex["hero"], Rect2(pp, Vector2(ps, ps)), false)
	# buttons column
	var x := 30.0 * k; var w := minf(470.0 * k, W * 0.40)
	# waving flag between the buttons and the poster, when there is room
	var fx := x + w + 40 * k
	var fw := minf(170 * k, pp.x - fx - 20 * k)
	if fw > 90 * k: _flag(Vector2(fx, 112 * k), fw, fw * 0.66)
	var y := 128.0 * k
	_menu_button("play", Rect2(Vector2(x, y), Vector2(w, 96 * k)), "PLAY", "Start Mission", "i_play", true, func(): ui.play_mission())
	y += 110 * k
	var items := [["missions", "MISSIONS", "Mission select", "i_target", func(): sub = "missions"],
		["training", "TRAINING GROUND", "Shooting range - 13 guns", "i_cross", func(): ui.play_range()],
		["settings", "SETTINGS", "Controls, sound, graphics", "i_gear", func(): ui.open_settings("main")],
		["controls", "CONTROLS", "Keyboard and touch", "i_pad", func(): ui._controls("main")],
		["exit", "EXIT", "Close the game", "i_exit", func(): get_tree().quit()]]
	var bh := minf(68.0 * k, (H - y - 80 * k) / items.size() - 10 * k)
	for it in items:
		_menu_button(it[0], Rect2(Vector2(x, y), Vector2(w, bh)), it[1], it[2], it[3], false, it[4])
		y += bh + 10 * k
	# bottom bar
	var by := H - 62 * k
	_toggle("snd", Rect2(Vector2(x, by), Vector2(200, 50) * k), "i_sound", "SOUND", ui.st["vol_master"] > 0.01, func(): ui.toggle_sound())
	_toggle("amb", Rect2(Vector2(x + 215 * k, by), Vector2(220, 50) * k), "i_sound", "AMBIENCE", ui.st["vol_amb"] > 0.01, func(): ui.toggle_amb())
	_txt("Developed by syedtechdeveloper", Vector2(W - 20 * k, H - 22 * k), int(17 * k), Color(0.9, 0.9, 0.85, 0.85), font_b, int(3 * k), HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

func _banner(text: String, center: Vector2, k: float):
	var w := 560 * k; var h := 74 * k
	var r := Rect2(center - Vector2(w, h) * 0.5, Vector2(w, h))
	# wings
	for sgn in [-1.0, 1.0]:
		for j in 3:
			var yy := r.position.y + h * (0.3 + j * 0.18)
			var x0: float = center.x + sgn * w * 0.5; var x1: float = x0 + sgn * (120 - j * 28) * k
			draw_line(Vector2(x0, yy), Vector2(x1, yy), Color(0.95, 0.72, 0.15), 6 * k)
	_slant(r, Color(0.03, 0.12, 0.05, 0.95), Color(0.95, 0.76, 0.25), 3 * k, 0.0)
	_txt(text, Vector2(r.position.x, r.position.y + h * 0.7), int(46 * k), Color.WHITE, font_i, int(5 * k), HORIZONTAL_ALIGNMENT_CENTER, w)

func _draw_missions(k: float, W: float, H: float):
	_small_button("back", Rect2(Vector2(20, 18) * k, Vector2(150, 58) * k), "i_back", "BACK", func(): sub = "main")
	_banner("MISSION SELECT", Vector2(W * 0.5, 58 * k), k)
	_stars(Vector2(W * 0.5 - 60 * k, 98 * k), 3, ui.prof["stars"], 38 * k)
	_flag(Vector2(W - 210 * k, 30 * k), 150 * k, 100 * k)
	var cards := [
		{"id": "m1", "title": "MISSION 1", "sub": "Operation Red Dusk", "art": "card1", "open": true, "stars": int(ui.prof["stars"]), "cb": func(): ui.play_mission()},
		{"id": "tr", "title": "TRAINING", "sub": "Shooting Range", "art": "card3", "open": true, "stars": -1, "cb": func(): ui.play_range()},
		{"id": "m2", "title": "MISSION 2", "sub": "Defend the City", "art": "card2", "open": false},
		{"id": "m3", "title": "MISSION 3", "sub": "Rescue Hostages", "art": "card4", "open": false},
		{"id": "m4", "title": "MISSION 4", "sub": "Final Battle", "art": "card5", "open": false},
	]
	var n := cards.size()
	var gap := 18 * k
	var cw := minf((W - 60 * k - gap * (n - 1)) / n, 300 * k)
	var ch := minf(H - 230 * k, cw * 1.55)
	var x0 := (W - (cw * n + gap * (n - 1))) * 0.5
	var y0 := 150 * k
	for i in n:
		var c: Dictionary = cards[i]
		var r := Rect2(Vector2(x0 + i * (cw + gap), y0), Vector2(cw, ch))
		var hov: bool = hover == c["id"]
		if hov and c["open"]: r = r.grow(4 * k)
		_panel(r, Color(0.04, 0.06, 0.1, 0.92), Color(1, 0.8, 0.25) if c["open"] else Color(0.4, 0.4, 0.4), 12)
		var art: Texture2D = tex[c["art"]]
		var ar := Rect2(r.position + Vector2(6, ch * 0.24) * Vector2(k, 1), Vector2(r.size.x - 12 * k, ch * 0.5))
		var src := Rect2(Vector2.ZERO, art.get_size())
		var want := ar.size.x / ar.size.y
		if src.size.x / src.size.y > want:
			var nw := src.size.y * want; src.position.x = (src.size.x - nw) * 0.5; src.size.x = nw
		else:
			var nh := src.size.x / want; src.position.y = (src.size.y - nh) * 0.5; src.size.y = nh
		draw_texture_rect_region(art, ar, src, Color(1, 1, 1) if c["open"] else Color(0.45, 0.45, 0.48))
		var fs := int(clampf(cw / 9.5, 14, 34))
		_txt(c["title"], Vector2(r.position.x, r.position.y + ch * 0.1), fs, Color.WHITE, font_i, int(4 * k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_txt(c["sub"], Vector2(r.position.x, r.position.y + ch * 0.18), int(fs * 0.62), Color(1, 0.82, 0.3) if c["open"] else Color(0.8, 0.8, 0.8), font_b, int(3 * k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if c["open"]:
			if int(c["stars"]) >= 0:
				_stars(Vector2(r.position.x + r.size.x * 0.5 - cw * 0.17, r.position.y - cw * 0.06), 3, int(c["stars"]), cw * 0.11)
			var pb := Rect2(Vector2(r.position.x + r.size.x * 0.12, r.end.y - ch * 0.2), Vector2(r.size.x * 0.76, ch * 0.14))
			_slant(pb, Color(0.98, 0.72, 0.1), Color(1, 0.95, 0.6), 3 * k, 0.12)
			_txt("PLAY", Vector2(pb.position.x, pb.position.y + pb.size.y * 0.72), int(pb.size.y * 0.55), Color(0.08, 0.05, 0.0), font_i, 0, HORIZONTAL_ALIGNMENT_CENTER, pb.size.x)
			_btn(c["id"], r, c["cb"])
		else:
			var ls := cw * 0.22
			draw_texture_rect(tex["i_lock"], Rect2(Vector2(r.position.x + (r.size.x - ls) * 0.5, ar.position.y + (ar.size.y - ls) * 0.5), Vector2(ls, ls)), false, Color(1, 1, 1, 0.9))
			_txt("COMING SOON", Vector2(r.position.x, r.end.y - ch * 0.1), int(fs * 0.6), Color(0.85, 0.85, 0.85), font_b, int(3 * k), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_txt("DEFEND OUR NATION", Vector2(W - 24 * k, H - 26 * k), int(30 * k), Color(1, 1, 1), font_i, int(5 * k), HORIZONTAL_ALIGNMENT_RIGHT, 0.0)

# ---------------------------------------------------------------- input
func _gui_input(e: InputEvent):
	if e is InputEventMouseMotion:
		var hv := ""
		for h in hit:
			if (h[0] as Rect2).has_point(e.position): hv = h[2]
		if hv != hover: hover = hv
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			pressed_id = ""
			for h in hit:
				if (h[0] as Rect2).has_point(e.position): pressed_id = h[2]
		else:
			var id := pressed_id; pressed_id = ""
			for h in hit:
				if h[2] == id and (h[0] as Rect2).has_point(e.position):
					main._play(main.snd_ui, "mapcomp_01", -4.0)
					(h[1] as Callable).call(); break
		accept_event()

# used by the tests: press a button by id
func press(id: String) -> bool:
	for h in hit:
		if h[2] == id:
			(h[1] as Callable).call(); return true
	return false
