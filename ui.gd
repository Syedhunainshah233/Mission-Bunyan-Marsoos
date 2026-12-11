# Main menu, pause menu and settings (saved to user://settings.cfg).
# Works with mouse and with fingers; everything scales with the screen.
extends CanvasLayer

const DEFAULTS := {
	"mouse_sens": 1.0, "touch_sens": 1.0, "invert_y": false, "fov": 75.0,
	"vol_master": 1.0, "vol_guns": 1.0, "vol_amb": 1.0,
	"shadows": true, "render_scale": 1.0, "fullscreen": false, "show_fps": false,
	"touch_mode": "auto", "touch_size": 1.0, "touch_opacity": 0.5,
}
const CFG := "user://settings.cfg"
const SITE := "https://syedhunainshah233.github.io/Mission-Bunyan-Marsoos/"

var main: Node
var st := {}
var root: Control
var dim: ColorRect
var page := ""              # "", "main", "pause", "settings", "end"
var back_to := "main"
var box: VBoxContainer
var panel: PanelContainer
var title: Label
var theme_: Theme
var home: Control
var prof := {"name": "PLAYER", "xp": 0, "stars": 0}
var _seen_kills := 0
const HomeScript := preload("res://home.gd")

func setup(m: Node):
	main = m
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	theme_ = _make_theme()
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.theme = theme_; root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	dim = ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.02, 0.03, 0.02, 0.55); root.add_child(dim)
	panel = PanelContainer.new(); root.add_child(panel)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); panel.add_child(vb)
	title = Label.new(); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title.add_theme_font_size_override("font_size", 40)
	var ft := FontVariation.new(); ft.base_font = ThemeDB.fallback_font; ft.variation_embolden = 1.2
	ft.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	title.add_theme_font_override("font", ft); title.add_theme_color_override("font_outline_color", Color(0, 0, 0)); title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_color", Color(1, 0.82, 0.35)); vb.add_child(title)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	box = VBoxContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 10); sc.add_child(box)
	root.resized.connect(_fit)
	home = Control.new(); home.set_script(HomeScript); root.add_child(home); home.setup(self); home.visible = false
	root.move_child(home, 1)
	main.apply_settings(st)
	_hide()

func _make_theme() -> Theme:
	var t := Theme.new()
	var n := StyleBoxFlat.new(); n.bg_color = Color(0.06, 0.24, 0.1, 0.94); n.border_color = Color(0.95, 0.76, 0.25); n.set_border_width_all(2); n.set_corner_radius_all(4)
	n.skew = Vector2(0.18, 0); n.shadow_color = Color(0, 0, 0, 0.4); n.shadow_size = 3; n.shadow_offset = Vector2(3, 3)
	n.content_margin_left = 18; n.content_margin_right = 18; n.content_margin_top = 10; n.content_margin_bottom = 10
	var h := n.duplicate(); h.bg_color = Color(0.1, 0.34, 0.14, 0.97); h.border_color = Color(1, 0.9, 0.5)
	var p := n.duplicate(); p.bg_color = Color(0.98, 0.72, 0.1, 0.97)
	var fb := FontVariation.new(); fb.base_font = ThemeDB.fallback_font; fb.variation_embolden = 0.9
	t.default_font = fb
	t.set_color("font_pressed_color", "Button", Color(0.08, 0.05, 0.0))
	t.set_stylebox("normal", "Button", n); t.set_stylebox("hover", "Button", h); t.set_stylebox("pressed", "Button", p); t.set_stylebox("focus", "Button", h)
	t.set_font_size("font_size", "Button", 26); t.set_font_size("font_size", "Label", 22); t.set_font_size("font_size", "CheckButton", 22)
	t.set_font_size("font_size", "OptionButton", 22)
	t.set_stylebox("normal", "OptionButton", n); t.set_stylebox("hover", "OptionButton", h); t.set_stylebox("pressed", "OptionButton", p)
	var pn := StyleBoxFlat.new(); pn.bg_color = Color(0.02, 0.05, 0.04, 0.9); pn.border_color = Color(0.95, 0.76, 0.25); pn.set_border_width_all(3); pn.set_corner_radius_all(12)
	pn.content_margin_left = 26; pn.content_margin_right = 26; pn.content_margin_top = 18; pn.content_margin_bottom = 18
	t.set_stylebox("panel", "PanelContainer", pn)
	var gr := StyleBoxFlat.new(); gr.bg_color = Color(0.3, 0.3, 0.3); gr.content_margin_top = 4; gr.content_margin_bottom = 4
	var gf := StyleBoxFlat.new(); gf.bg_color = Color(0.85, 0.7, 0.3); gf.content_margin_top = 4; gf.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", gr); t.set_stylebox("grabber_area", "HSlider", gf); t.set_stylebox("grabber_area_highlight", "HSlider", gf)
	return t

# the panel always fits the screen, and on small phones the text gets a bit smaller
func _fit():
	var s := root.size
	var k := clampf(minf(s.x / 1280.0, s.y / 720.0), 0.55, 1.6)
	if OS.has_feature("mobile") or main.touch_on: k = maxf(k, 0.8)
	root.theme.set_font_size("font_size", "Button", int(26 * k)); root.theme.set_font_size("font_size", "Label", int(22 * k))
	root.theme.set_font_size("font_size", "CheckButton", int(22 * k)); root.theme.set_font_size("font_size", "OptionButton", int(22 * k))
	title.add_theme_font_size_override("font_size", int(40 * k))
	var w := minf(s.x * 0.92, (560.0 if page != "settings" else 780.0) * k)
	var h := s.y * 0.92 if page == "settings" else minf(s.y * 0.92, 600.0 * k)
	if page == "end": h = minf(s.y * 0.9, 470.0 * k)
	panel.size = Vector2(w, h); panel.position = (s - panel.size) * 0.5
	for c in box.get_children():
		if c is Button: (c as Button).custom_minimum_size.y = 54.0 * k

func _hide():
	page = ""; dim.visible = false; panel.visible = false; home.visible = false
	get_tree().paused = false

func menu_open() -> bool:
	return page != ""

func _clear():
	for c in box.get_children(): c.queue_free()

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new(); b.text = text; b.pressed.connect(func(): main._play(main.snd_ui, "ui_click", -4.0); cb.call())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_child(b); return b

func _show(p: String):
	page = p; dim.visible = true; panel.visible = true; home.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if main.touch: main.touch.release_all()
	main.snd_loop.stop()
	_clear()
	_fit.call_deferred()

# ---------------------------------------------------------------- pages
func open_main():
	_show("main"); back_to = "main"
	panel.visible = false; dim.visible = false
	home.sub = "main"; home.visible = true

func open_missions():
	open_main(); home.sub = "missions"

func play_mission():
	_hide(); main.ui_play_mission()

func play_range():
	_hide(); main.ui_play_range()

func toggle_sound():
	st["vol_master"] = 0.0 if float(st["vol_master"]) > 0.01 else 1.0; _changed()

func toggle_amb():
	st["vol_amb"] = 0.0 if float(st["vol_amb"]) > 0.01 else 1.0; _changed()

# player level from experience: kills and finished missions
func level() -> int:
	return 1 + int(prof["xp"]) / 500

func level_frac() -> float:
	return float(int(prof["xp"]) % 500) / 500.0

func add_xp(n: int):
	prof["xp"] = int(prof["xp"]) + n; _save()

func mission_stars(n: int):
	prof["stars"] = maxi(int(prof["stars"]), n); _save()

func open_pause():
	if page != "": return
	_show("pause"); back_to = "pause"
	title.text = "PAUSED"
	_button("RESUME", resume)
	if main.mission:
		_button("RESTART MISSION", func(): _hide(); main.mission_restart(); _capture())
		_button("BACK TO THE RANGE", func(): _hide(); main._end_mission(); _capture())
	else:
		_button("START MISSION", func(): _hide(); main.ui_play_mission())
	_button("SETTINGS", func(): open_settings("pause"))
	_button("CONTROLS", func(): _controls("pause"))
	_button("MAIN MENU", _to_main)
	_button("QUIT", func(): get_tree().quit())

func _to_main():
	if main.mission: main._end_mission()
	open_main()

func open_end():
	_show("end")
	title.text = "MISSION COMPLETE"
	var l := Label.new(); l.text = main.mission.result_text; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(l)
	_button("PLAY AGAIN", func(): _hide(); main.mission_restart(); _capture())
	_button("BACK TO THE RANGE", func(): _hide(); main._end_mission(); _capture())
	_button("MAIN MENU", _to_main)

func resume():
	_hide(); _capture()

func _capture():
	if not main.touch_on: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _back():
	if back_to == "pause": page = ""; open_pause()
	else: open_main()

func _controls(from: String):
	back_to = from
	_show("controls"); title.text = "CONTROLS"
	var l := Label.new(); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text = ("PHONE / TABLET\nLeft thumb: move (push to the edge to run)\nRight thumb: drag to look\nFIRE: shoot (hold and drag to aim while shooting)\nAIM: aim / Dragunov scope (+ and - zoom)\nR: reload   JUMP   RUN: keep running\nAUTO/SEMI: fire mode   < >: change gun   II: pause\nUSE: download data / plant C4 in the mission\n\n" +
		"KEYBOARD AND MOUSE\nMouse: aim   Left click: fire   Right click: aim / scope\nR reload   B single/auto   1-9, 0, -, =, Backspace or wheel: guns\nW A S D walk   Shift run   Space jump   E use\nT reset targets   N enemies on/off   M mission   Esc pause")
	box.add_child(l)
	_button("BACK", _back)

func open_settings(from: String):
	back_to = from
	_show("settings"); title.text = "SETTINGS"
	_section("CONTROLS")
	_slider("Mouse sensitivity", "mouse_sens", 0.2, 3.0, 0.05)
	_slider("Touch look sensitivity", "touch_sens", 0.2, 3.0, 0.05)
	_check("Invert look up/down", "invert_y")
	_option("Touch buttons", "touch_mode", [["Auto", "auto"], ["Always on", "on"], ["Off", "off"]])
	_slider("Touch button size", "touch_size", 0.6, 1.6, 0.05, true)
	_slider("Touch button visibility", "touch_opacity", 0.15, 1.0, 0.05, true)
	_section("SOUND")
	_slider("Master volume", "vol_master", 0.0, 1.0, 0.05, true)
	_slider("Gun volume", "vol_guns", 0.0, 1.0, 0.05, true)
	_slider("Wind / ambience", "vol_amb", 0.0, 1.0, 0.05, true)
	_section("GRAPHICS")
	_slider("Field of view", "fov", 60.0, 100.0, 1.0)
	_slider("Render quality", "render_scale", 0.5, 1.0, 0.05, true)
	_check("Shadows", "shadows")
	if not OS.has_feature("mobile"): _check("Full screen", "fullscreen")
	_check("Show FPS", "show_fps")
	_section("ABOUT")
	var ab := Label.new(); ab.text = "Mission Bunyan Marsoos 1.0 - developed by syedtechdeveloper\nsyedhunainshah120@gmail.com"; ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ab)
	_button("PRIVACY POLICY", func(): OS.shell_open(SITE + "privacy-policy.html"))
	_button("TERMS OF USE", func(): OS.shell_open(SITE + "terms.html"))
	_button("RESET TO DEFAULT", func(): st = DEFAULTS.duplicate(); _changed(); open_settings(back_to))
	_button("BACK", _back)

func _section(t: String):
	var l := Label.new(); l.text = t; l.add_theme_color_override("font_color", Color(1, 0.82, 0.35)); box.add_child(l)

func _row(label: String) -> HBoxContainer:
	var hb := HBoxContainer.new(); hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_theme_constant_override("separation", 14)
	var l := Label.new(); l.text = label; l.custom_minimum_size.x = 260; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
	box.add_child(hb); return hb

func _slider(label: String, key: String, lo: float, hi: float, step: float, pct := false):
	var hb := _row(label)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = float(st[key])
	s.custom_minimum_size = Vector2(240, 40); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := Label.new(); v.custom_minimum_size.x = 80; v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var fmt := func(x: float) -> String: return ("%d%%" % int(round(x * 100))) if pct else ("%.2f" % x if step < 1.0 else "%d" % int(x))
	v.text = fmt.call(s.value)
	s.value_changed.connect(func(x: float): st[key] = x; v.text = fmt.call(x); _changed())
	hb.add_child(s); hb.add_child(v)

func _check(label: String, key: String):
	var hb := _row(label)
	var c := CheckButton.new(); c.button_pressed = bool(st[key]); c.toggled.connect(func(on: bool): st[key] = on; _changed())
	hb.add_child(c)

func _option(label: String, key: String, items: Array):
	var hb := _row(label)
	var o := OptionButton.new(); o.custom_minimum_size = Vector2(200, 48)
	for i in items.size():
		o.add_item(items[i][0], i)
		if items[i][1] == st[key]: o.select(i)
	o.item_selected.connect(func(i: int): st[key] = items[i][1]; _changed())
	hb.add_child(o)

func _changed():
	main.apply_settings(st); _save()

func _load():
	st = DEFAULTS.duplicate()
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in DEFAULTS:
			st[k] = c.get_value("settings", k, DEFAULTS[k])
		for k in prof:
			prof[k] = c.get_value("profile", k, prof[k])

func _save():
	var c := ConfigFile.new()
	for k in st: c.set_value("settings", k, st[k])
	for k in prof: c.set_value("profile", k, prof[k])
	c.save(CFG)

func _process(_d: float):
	var open := page != ""
	if main.touch: main.touch.visible = main.touch_on and not open
	main.hud.visible = not (page in ["main", "missions"])
	if main.kills > _seen_kills:
		add_xp((main.kills - _seen_kills) * 10)
	_seen_kills = main.kills
	if page == "" and main.mission and main.mission.done and main.mission.end_ready:
		main.mission.end_ready = false; open_end()

func _unhandled_input(e: InputEvent):
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and page != "":
		if page == "pause": resume()
		elif page in ["settings", "controls"]: _back()
		get_viewport().set_input_as_handled()
