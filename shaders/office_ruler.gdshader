shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Muretas do escritório: réguas gigantes deitadas de lado, uma atrás da outra (madeira,
// plástico amarelo, alumínio e acrílico azul), com a escala em centímetros, a marca da
// Ativos no meio de cada régua e o friso de metal em cima.
// UV.x = altura em metros; UV.y = metros ao longo da pista (como o wall.gdshader).

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D wordmark_light : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wordmark_aspect = 3.6;
uniform float wall_height = 1.1;
uniform float mirror = 1.0;
uniform bool outer_side = false;
// Comprimento de cada régua (m) e da divisão de 1 "cm".
uniform float ruler_length = 12.6;
uniform float unit = 0.4;

vec3 ruler_color(float id) {
	float h = hash12(vec2(id, 1.3));
	if (h < 0.35) {
		return vec3(0.83, 0.64, 0.38);
	} else if (h < 0.6) {
		return vec3(0.98, 0.8, 0.16);
	} else if (h < 0.82) {
		return vec3(0.74, 0.77, 0.8);
	}
	return vec3(0.42, 0.64, 0.92);
}

void fragment() {
	float h = UV.x;
	float along = UV.y;
	float u = along * mirror;
	float id = floor(along / ruler_length);
	float x = along - id * ruler_length;
	float lx = mod(u, ruler_length);
	vec3 base = ruler_color(id);
	float metal = step(0.6, hash12(vec2(id, 1.3))) * step(hash12(vec2(id, 1.3)), 0.82);
	float aa = max(fwidth(along) * 1.2, 0.006);
	float aah = max(fwidth(h) * 1.2, 0.004);
	float n = vnoise(vec2(along * 1.5, h * 9.0));
	// Veios da madeira (só nas réguas de madeira) e riscos finos nas outras.
	float grain = sin(along * 3.0 + vnoise(vec2(along * 0.3, h * 4.0)) * 7.0) * 0.5 + 0.5;
	vec3 col = base * (0.9 + 0.1 * n);
	col *= mix(1.0, 0.9 + 0.1 * grain, step(hash12(vec2(id, 1.3)), 0.35));
	float rough = mix(0.55, 0.3, metal);

	if (!outer_side) {
		float top = wall_height;
		// Escala: tracinhos a cada "mm" (de perto), maiores a cada cm, a cada 5 e a cada 10.
		float cm = lx / unit;
		float f = fract(cm);
		float tick_cm = 1.0 - smoothstep(0.035, 0.035 + aa / unit, min(f, 1.0 - f));
		float five = step(fract(cm / 5.0 + 0.01), 0.02 + aa / unit / 5.0);
		float ten = step(fract(cm / 10.0 + 0.005), 0.01 + aa / unit / 10.0);
		float len = mix(0.18, 0.3, five);
		len = mix(len, 0.42, ten);
		float tick = tick_cm * step(top - len, h);
		float fm = fract(cm * 10.0);
		float mm = (1.0 - smoothstep(0.1, 0.1 + aa / unit * 10.0, min(fm, 1.0 - fm))) * step(top - 0.09, h)
				* (1.0 - smoothstep(0.02, 0.05, aa));
		col = mix(col, vec3(0.05, 0.05, 0.07), max(tick, mm * 0.7));
		// Marca da Ativos no meio da régua.
		float lh = 0.34;
		float lw = lh * wordmark_aspect;
		float hc = top * 0.38;
		vec2 luv = vec2((lx - ruler_length * 0.5) / lw + 0.5, 0.5 - (h - hc) / lh);
		if (luv.x > 0.0 && luv.x < 1.0 && luv.y > 0.0 && luv.y < 1.0) {
			vec4 l = texture(wordmark_light, luv);
			col = mix(col, vec3(0.08, 0.14, 0.45), l.a * 0.9);
		}
		// Chanfro de metal em cima.
		col = mix(col, vec3(0.8, 0.82, 0.85), smoothstep(top - 0.06 - aah, top - 0.06 + aah, h) * (1.0 - metal));
	}
	// Fresta entre uma régua e a outra.
	float seam = min(x, ruler_length - x);
	col *= mix(0.3, 1.0, smoothstep(0.04, 0.04 + aa, seam));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal * 0.6;
	SPECULAR = 0.45;
}
