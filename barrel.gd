# Red fuel barrel: a few hits and it blows up, killing soldiers close to it.
extends StaticBody3D

var mission: Node
var hp := 3.0
var gone := false

func hit(damage: float, _point: Vector3, _normal: Vector3, _dir: Vector3):
	if gone: return
	hp -= maxf(damage, 0.4)
	if hp <= 0.0:
		blow()

func blow():
	if gone: return
	gone = true
	var at := global_position + Vector3.UP * 0.5
	visible = false
	for c in get_children():
		if c is CollisionShape3D: (c as CollisionShape3D).set_deferred("disabled", true)
	if mission: mission.blast(at, 6.0)
