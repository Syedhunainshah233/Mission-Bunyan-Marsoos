# Pop-up target: a soldier silhouette that falls back when hit and stands up again after a few seconds.
extends StaticBody3D

signal was_hit(points, head)

var hinge: Node3D
var down := false
var health := 1.0
var max_health := 1.0
var bar: MeshInstance3D

func setup(color: Color, hp: float):
	max_health = hp
	health = hp
	hinge = get_parent()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	var body := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.55, 0.95, 0.04); body.mesh = bm; body.material_override = mat
	body.position = Vector3(0, 0.75, 0); add_child(body)
	var head := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(0.26, 0.3, 0.04); head.mesh = hm; head.material_override = mat
	head.position = Vector3(0, 1.43, 0); add_child(head)
	var ring := StandardMaterial3D.new(); ring.albedo_color = Color(1, 1, 1); ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for r in [0.2, 0.12, 0.05]:
		var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.005
		c.mesh = cm; c.rotation_degrees = Vector3(90, 0, 0); c.position = Vector3(0, 0.85, 0.021 + (0.2 - r) * 0.01)
		var m2 := ring.duplicate(); m2.albedo_color = Color(1, 1, 1) if r != 0.12 else Color(0.85, 0.1, 0.1); c.material_override = m2; add_child(c)
	var hb := MeshInstance3D.new(); var hbm := BoxMesh.new(); hbm.size = Vector3(0.5, 0.04, 0.01); hb.mesh = hbm
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color(0.1, 0.9, 0.2); bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hb.material_override = bmat
	hb.position = Vector3(0, 1.68, 0); add_child(hb); bar = hb
	var shape := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.55, 0.95, 0.06); shape.shape = bs; shape.position = Vector3(0, 0.75, 0); add_child(shape)
	var shape2 := CollisionShape3D.new(); var hs := BoxShape3D.new(); hs.size = Vector3(0.26, 0.3, 0.06); shape2.shape = hs; shape2.position = Vector3(0, 1.43, 0); add_child(shape2)
	set_meta("mat", "wood")

func hit(damage: float, point: Vector3, _normal: Vector3, _dir: Vector3):
	if down:
		return
	var local := to_local(point)
	var head := local.y > 1.25
	health -= damage * (2.5 if head else 1.0)
	_update_bar()
	var pts := 10
	if head:
		pts = 25
	elif Vector2(local.x, local.y - 0.85).length() < 0.05:
		pts = 20
	was_hit.emit(pts, head)
	if health <= 0.0:
		fall()

func fall():
	down = true
	var tw := create_tween()
	tw.tween_property(hinge, "rotation_degrees:x", -88.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(3.0)
	tw.tween_callback(stand_up)

func stand_up():
	var tw := create_tween()
	tw.tween_property(hinge, "rotation_degrees:x", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): down = false; health = max_health; _update_bar())

func _update_bar():
	var f: float = clamp(health / max_health, 0.0, 1.0)
	bar.scale.x = max(f, 0.001)
	bar.position.x = -0.25 * (1.0 - f)
	(bar.material_override as StandardMaterial3D).albedo_color = Color(1.0 - f, f, 0.15)
