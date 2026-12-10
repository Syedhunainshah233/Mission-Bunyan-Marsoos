# Steel plate: rings and swings when hit.
extends StaticBody3D

signal was_hit(points, head)
var tw: Tween

func hit(_damage: float, _point: Vector3, _normal: Vector3, dir: Vector3):
	var main = get_tree().current_scene
	if main and main.has_method("_on_target_hit"):
		main._on_target_hit(15, false)
	if tw:
		tw.kill()
	rotation_degrees.x = 0.0
	tw = create_tween()
	var s := -1.0 if dir.z < 0 else 1.0
	tw.tween_property(self, "rotation_degrees:x", 22.0 * s, 0.07)
	tw.tween_property(self, "rotation_degrees:x", -10.0 * s, 0.18)
	tw.tween_property(self, "rotation_degrees:x", 4.0 * s, 0.15)
	tw.tween_property(self, "rotation_degrees:x", 0.0, 0.15)
