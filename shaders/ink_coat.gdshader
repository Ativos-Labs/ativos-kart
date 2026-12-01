shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
// Juridiquês (ItemEffects.ink_mark): o kart e o piloto banhados de tinta preta, como
// material_overlay. Tinta lisa e brilhante (molhada) cobrindo quase tudo, com escorridos
// descendo devagar; com `amount` caindo ela some em manchas (secando aos pedaços).

#include "res://shaders/noise.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 ink : source_color = vec3(0.02, 0.018, 0.03);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	// Manchas grandes (por onde a tinta some primeiro) e escorridos verticais.
	float blot = vnoise(lp.xz * 2.2 + vec2(lp.y * 1.7, 0.0));
	float column = vnoise(vec2((lp.x + lp.z) * 7.0, 3.1));
	float drip = smoothstep(0.55, 0.8, vnoise(vec2((lp.x - lp.z) * 6.5, lp.y * 1.3 + TIME * 0.35 * (0.5 + column))));
	float cover = amount * 1.3 - blot * 0.45 + drip * 0.3;
	float a = smoothstep(0.3, 0.55, cover);
	ALBEDO = ink;
	ROUGHNESS = mix(0.08, 0.25, blot);
	SPECULAR = 0.9;
	ALPHA = a * 0.97;
}
