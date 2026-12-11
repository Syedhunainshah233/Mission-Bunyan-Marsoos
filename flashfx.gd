# Muzzle flash drawn by a shader (no texture): a hot core with flame petals, see-through around it.
class_name FlashFX

static var _side: ShaderMaterial
static var _front: ShaderMaterial
static var _bb: ShaderMaterial

const SIDE := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float seed = 0.0;
void fragment() {
	// flame plume along the length of the quad (UV.y = 1 at the muzzle)
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float w = 0.5 * (1.0 - p.y) * (0.55 + 0.45 * sin(p.y * 18.0 + seed * 6.0 + TIME * 40.0));
	float body = smoothstep(w, w * 0.2, abs(p.x));
	float a = body * smoothstep(1.0, 0.25, p.y);
	vec3 hot = vec3(1.0, 0.97, 0.8), warm = vec3(1.0, 0.62, 0.18);
	ALBEDO = mix(warm, hot, smoothstep(0.6, 0.0, p.y) * body);
	ALPHA = clamp(a * 1.4, 0.0, 1.0);
}
"""
const FRONT := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float ang = atan(d.y, d.x);
	float petals = 0.55 + 0.45 * cos(ang * 5.0 + TIME * 30.0);
	float a = smoothstep(petals, petals * 0.3, r) + smoothstep(0.35, 0.0, r);
	ALBEDO = mix(vec3(1.0, 0.6, 0.15), vec3(1.0, 0.98, 0.88), smoothstep(0.5, 0.0, r));
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
const BB := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d) * 2.0;
	float ang = atan(d.y, d.x);
	float petals = 0.5 + 0.5 * cos(ang * 6.0 + TIME * 25.0);
	float a = smoothstep(petals, petals * 0.2, r) * 0.9 + smoothstep(0.4, 0.0, r);
	ALBEDO = mix(vec3(1.0, 0.6, 0.15), vec3(1.0, 0.97, 0.85), smoothstep(0.5, 0.0, r));
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

static func material(front: bool) -> ShaderMaterial:
	if front:
		if _front == null:
			_front = ShaderMaterial.new(); var s := Shader.new(); s.code = FRONT; _front.shader = s
		return _front
	if _side == null:
		_side = ShaderMaterial.new(); var s2 := Shader.new(); s2.code = SIDE; _side.shader = s2
	return _side

# camera-facing flash, for soldiers' guns
static func billboard() -> ShaderMaterial:
	if _bb == null:
		_bb = ShaderMaterial.new(); var s := Shader.new(); s.code = BB; _bb.shader = s
	return _bb
