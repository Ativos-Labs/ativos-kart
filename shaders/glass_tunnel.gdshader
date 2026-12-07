shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Vidro do aquário (track_aquarium.gd): túnel, cúpulas e tubos das cidades. Quase
// transparente de frente e mais claro de lado (fresnel), com as emendas das placas
// acesas de leve, um reflexo que corre devagar e a luz do sol dançando no vidro.
// UV.x = metros ao longo, UV.y = metros na volta (as emendas ficam a cada `panel`).

#include "res://shaders/noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.6, 0.88, 0.96);
uniform vec3 seam_color : source_color = vec3(0.55, 0.95, 1.0);
uniform vec2 panel = vec2(6.0, 3.2);
uniform float base_alpha = 0.04;
uniform float rim_alpha = 0.32;
uniform float seam_glow = 0.5;
uniform float shimmer = 0.35;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float rim = pow(1.0 - facing, 3.0);
	vec2 g = UV / panel;
	vec2 f = abs(fract(g) - 0.5);
	vec2 w = fwidth(g);
	// Emendas finas; de longe (grade menor que um pixel) elas somem em vez de piscar.
	float seam = max(smoothstep(0.5 - 0.018 - w.x, 0.5 - 0.018, f.x), smoothstep(0.5 - 0.03 - w.y, 0.5 - 0.03, f.y));
	seam *= 1.0 - smoothstep(0.08, 0.3, max(w.x, w.y));
	// Reflexo largo correndo ao longo do vidro.
	float streak = smoothstep(0.82, 1.0, sin(UV.x * 0.045 + UV.y * 0.35 - TIME * 0.7)) * 0.5;
	float c = caustics(wp.xz * 0.3 + vec2(wp.y * 0.07), TIME * 0.6) * shimmer;
	ALBEDO = tint * (0.3 + 0.4 * c);
	ALPHA = clamp(base_alpha + rim * rim_alpha + seam * 0.55 + streak * 0.12 + c * 0.04, 0.0, 0.92);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.85;
	EMISSION = seam_color * seam * seam_glow + tint * (streak * 0.12 + c * 0.06);
}
