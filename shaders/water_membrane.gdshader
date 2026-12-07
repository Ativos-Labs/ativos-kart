shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Parede de água na comporta de uma câmara aberta do aquário (track_aquarium.gd): a
// fronteira entre o túnel seco e o mar. Mostra o que está atrás distorcido (como a
// superfície da água vista de lado), puxado para o azul, com ondas em anéis, a luz do sol
// dançando e a borda acesa onde encosta no anel da comporta.
// UV = metros no plano da seção (x = lateral, y = altura acima do asfalto).

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 color : source_color = vec3(0.12, 0.62, 0.86);
uniform vec3 edge_color : source_color = vec3(0.65, 1.0, 1.0);
uniform float half_width = 13.0;
uniform float height = 9.0;
uniform float refraction = 0.03;

void fragment() {
	vec2 p = UV;
	float t = TIME;
	float n1 = vnoise(p * 0.32 + vec2(t * 0.45, -t * 0.3));
	float n2 = vnoise(p * 0.8 - vec2(t * 0.35, t * 0.55));
	vec2 off = (vec2(n1, n2) - 0.5) * refraction;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	float c = caustics(p * 0.45, t * 0.8);
	// Anéis de onda saindo do meio, devagar.
	float d = length(p - vec2(0.0, height * 0.4));
	float ring = smoothstep(0.8, 1.0, sin(d * 1.4 - t * 2.6)) * (1.0 - smoothstep(4.0, 14.0, d));
	// Borda: perto do contorno do túnel e rente ao chão.
	float e = length(vec2(p.x / half_width, p.y / height));
	float edge = smoothstep(0.84, 1.0, e) + (1.0 - smoothstep(0.0, 0.5, p.y)) * 0.6;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	vec3 col = mix(bg, color, 0.32) + color * c * 0.3 + edge_color * (ring * 0.18 + edge * 0.7 + rim * 0.2);
	ALBEDO = col;
	ALPHA = clamp(0.72 + edge * 0.25 + rim * 0.15, 0.0, 0.97);
}
