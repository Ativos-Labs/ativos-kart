shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pista do escritório: folhas de papel pautado gigantes emendadas com fita adesiva.
// Pauta azul atravessando a pista, a margem vermelha, rabiscos de lápis, marcas de
// pneu, a linha de chegada quadriculada, o grid de largada e o logo "at" a caneta.
// UV.x = 0..1 de uma borda à outra; UV.y = metros ao longo da pista.

#include "res://shaders/noise.gdshaderinc"

uniform vec3 paper_light : source_color = vec3(0.95, 0.94, 0.9);
uniform vec3 paper_dark : source_color = vec3(0.86, 0.85, 0.8);
uniform vec3 rule_color : source_color = vec3(0.45, 0.62, 0.9);
uniform vec3 margin_color : source_color = vec3(0.9, 0.3, 0.32);
uniform vec3 ink_color : source_color = vec3(0.1, 0.18, 0.55);
uniform vec3 paint_accent : source_color = vec3(1.0, 0.8, 0.1);
uniform vec3 tape_color : source_color = vec3(0.93, 0.86, 0.62);
uniform float road_width = 15.0;
uniform float track_length = 1000.0;
uniform float curb_min = 0.6;
uniform float grid_offset = 10.0;
// Comprimento de cada folha (m) e distância entre as linhas da pauta.
uniform float sheet_length = 18.0;
uniform float rule_spacing = 0.9;

uniform sampler2D logo_texture : source_color, hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float logo_start = 16.0;
uniform float logo_length = 12.0;
uniform float logo_width = 10.0;

float box(vec2 p, vec2 center, vec2 half_size, float aa) {
	vec2 d = abs(p - center) - half_size;
	float dist = max(d.x, d.y);
	return 1.0 - smoothstep(-aa, aa, dist);
}

float grid_slot(vec2 q, vec2 slot, float aa) {
	float k = 0.55;
	float w = 1.5 * k;
	float t = 0.08 * k;
	float m = box(q, slot + vec2(0.0, 1.75 * k), vec2(w, t), aa);
	m = max(m, box(q, slot + vec2(-w, 1.0 * k), vec2(t, 0.75 * k), aa));
	m = max(m, box(q, slot + vec2(w, 1.0 * k), vec2(t, 0.75 * k), aa));
	return m;
}

// Linha fina (1 = em cima dela) a `d` m do centro dela, com meia largura `w`.
float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

void fragment() {
	float across = UV.x * road_width;
	float along = UV.y;
	float lateral = across - road_width * 0.5;
	float edge = min(across, road_width - across);
	vec2 p = vec2(across, along);
	float lod = clamp(length(fwidth(p)) * 5.0, 0.0, 1.0);
	float aa = max(length(fwidth(p)) * 0.75, 0.01);
	float aa_x = max(fwidth(across) * 0.75, 0.004);
	float aa_y = max(fwidth(along) * 0.75, 0.004);

	// Fibras do papel (de longe só a variação grande).
	float n_big = vnoise(p * vec2(0.07, 0.03));
	float fiber = lod < 1.0 ? fbm(p * vec2(2.4, 0.7), 2) : 0.5;
	vec3 col = mix(paper_dark, paper_light, 0.55 + (n_big - 0.5) * 0.5 + (fiber - 0.5) * 0.25 * (1.0 - lod));

	// Folhas emendadas: cada uma um pouco mais clara ou amarelada que a vizinha, com a
	// sombra da sobreposição na emenda e um pedaço de fita adesiva em cima.
	float sheet = floor(along / sheet_length);
	float sx = along - sheet * sheet_length;
	float tone = hash12(vec2(sheet, 3.7));
	col *= 0.96 + 0.06 * tone;
	col = mix(col, col * vec3(1.0, 0.98, 0.9), step(0.75, tone) * 0.5);
	float seam = smoothstep(0.0, 0.25 + aa_y, sx);
	col *= mix(0.78, 1.0, seam);

	// Pauta azul atravessando a pista e a margem vermelha (dupla) perto da borda esquerda.
	float r = fract(along / rule_spacing) * rule_spacing;
	float rules = line(min(r, rule_spacing - r), 0.035, aa_y) * smoothstep(1.2, 2.6, sx) * (1.0 - lod * 0.6);
	col = mix(col, rule_color, rules * 0.55);
	float margin = max(line(lateral + road_width * 0.5 - 2.4, 0.05, aa_x), line(lateral + road_width * 0.5 - 2.65, 0.035, aa_x));
	col = mix(col, margin_color, margin * 0.75);
	// Furos de fichário do lado direito.
	float hole_y = fract(along / 4.5) * 4.5 - 2.25;
	float hole = 1.0 - smoothstep(0.32 - aa, 0.32 + aa, length(vec2(lateral - (road_width * 0.5 - 1.7), hole_y)));
	col = mix(col, col * 0.62, hole * 0.8);

	// Rabiscos de lápis aqui e ali (grafite brilhante).
	float doodle_cell = floor(along / 23.0);
	float has_doodle = step(0.55, hash12(vec2(doodle_cell, 11.0)));
	vec2 dc = vec2((hash12(vec2(doodle_cell, 5.0)) - 0.5) * (road_width - 6.0), doodle_cell * 23.0 + 11.5);
	vec2 dq = p - vec2(road_width * 0.5, 0.0) - dc;
	float spiral = abs(sin(length(dq) * 6.0 + atan(dq.y, dq.x)));
	float doodle = has_doodle * (1.0 - smoothstep(0.0, 0.18 + aa, spiral)) * (1.0 - smoothstep(1.4, 1.6, length(dq)));
	col = mix(col, vec3(0.42, 0.42, 0.45), doodle * 0.45 * (1.0 - lod));

	// Marcas de pneu (cinza de borracha) no trilho.
	float wear = exp(-pow((abs(lateral) - 1.7) / 1.4, 2.0)) * (0.6 + 0.4 * n_big);
	col *= 1.0 - wear * 0.1;
	float rough = 0.82 - wear * 0.1;

	// Faixas de caneta azul perto das bordas e tracejado no meio.
	float paint = 0.0;
	float line_pos = curb_min + 0.28;
	paint = max(paint, line(edge - line_pos, 0.1, aa_x));
	float t = fract(along / 6.0) * 6.0;
	float dash = clamp(smoothstep(-aa_y, aa_y, t) - smoothstep(2.7 - aa_y, 2.7 + aa_y, t)
			+ smoothstep(6.0 - aa_y, 6.0 + aa_y, t), 0.0, 1.0);
	paint = max(paint, dash * line(lateral, 0.1, aa_x) * 0.6);

	float s = along > track_length * 0.5 ? along - track_length : along;
	vec2 q = vec2(lateral, s);
	if (s < -grid_offset + 3.0 && s > -grid_offset - 38.0) {
		float slots = grid_slot(q, vec2(0.0, -grid_offset), aa);
		for (int k = 1; k < 6; k++) {
			float side = mod(float(k), 2.0) < 0.5 ? 1.0 : -1.0;
			slots = max(slots, grid_slot(q, vec2(3.6 * side, -grid_offset - 7.0 * float(k)), aa));
		}
		paint = max(paint, slots * 0.92);
	}
	vec3 paint_col = ink_color;
	if (s > logo_start && s < logo_start + logo_length && abs(lateral) < logo_width * 0.5) {
		vec2 luv = vec2((lateral + logo_width * 0.5) / logo_width, 1.0 - (s - logo_start) / logo_length);
		vec4 logo = texture(logo_texture, luv);
		float chevron = smoothstep(0.05, 0.09, logo.r);
		paint_col = mix(ink_color, paint_accent, chevron * step(0.01, logo.a));
		paint = max(paint, logo.a);
	}
	col = mix(col, paint_col, paint);
	rough = mix(rough, 0.45, paint);

	// Fita adesiva em cima da emenda (por cima de tudo, um pouco brilhante).
	float tape_lat = mod(floor(sheet * 0.5) * 3.7, road_width - 4.0) - (road_width - 4.0) * 0.5;
	float tape = box(vec2(lateral, sx), vec2(tape_lat, 0.0), vec2(1.3, 0.55), aa) * step(0.4, tone);
	col = mix(col, col * tape_color * 1.05, tape * 0.7);
	rough = mix(rough, 0.25, tape);

	// Linha de chegada quadriculada.
	if (abs(s) < 1.25 && edge > curb_min) {
		float sq = 0.62;
		float chk = mod(floor(lateral / sq) + floor((s + 0.93) / sq), 2.0);
		vec3 chk_col = chk < 0.5 ? vec3(0.04, 0.045, 0.06) : vec3(0.97);
		if (abs(s) > 0.93) {
			chk_col = vec3(0.97);
		}
		col = chk_col;
		rough = 0.5;
	}

	// Papel levemente ondulado (relevo fino só de perto).
	float k = 1.0 - lod;
	vec2 g = vec2(sin(along * 0.9 + across * 0.2), cos(across * 0.7)) * 0.03 * k;
	NORMAL_MAP = normalize(vec3(g, 1.0)) * 0.5 + 0.5;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
