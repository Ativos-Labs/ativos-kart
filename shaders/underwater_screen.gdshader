shader_type canvas_item;
render_mode unshaded;
// Tela da água (Hud.set_underwater). Debaixo d'água (`underwater`): a imagem perde o
// vermelho (a água absorve), puxa para a cor da água e escurece nas bordas (vinheta).
// Ao mergulhar (`splash`, 1 → 0): uma onda forte que acalma até quase parar. Ao sair
// (`wet`, 1 → 0): a água escorrendo da tela e gotas na "lente" (distorcem a imagem,
// descem e vão secando).

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 water_color : source_color = vec3(0.06, 0.52, 0.66);
// Quanto a imagem vira a cor da água (0 = só a absorção do vermelho).
uniform float tint_amount = 0.42;
uniform float vignette = 0.9;
// Ondulação de sempre debaixo d'água (depois que a onda do mergulho acalma).
uniform float wobble = 0.0026;
uniform float underwater = 1.0;
uniform float splash = 0.0;
uniform float wet = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Gotas numa grade `scale` (células por altura da tela), descendo `fall` vezes a
// velocidade de cada coluna. Devolve o desvio da imagem (xy) e a máscara da gota (z).
// `amount`: fração das células com gota; `size` (0..1) encolhe as gotas (a tela secando).
vec3 drops(vec2 uv, float aspect, float scale, float fall, float amount, float size) {
	vec2 p = uv * vec2(aspect, 1.0) * scale;
	float column = floor(p.x);
	p.y -= TIME * fall * mix(0.04, 0.3, hash(vec2(column, scale)));
	vec2 id = floor(p);
	if (hash(id + scale * 3.1) > amount) {
		return vec3(0.0);
	}
	vec2 center = (vec2(hash(id + 1.7), hash(id + 5.3)) - 0.5) * 0.55;
	vec2 q = (fract(p) - 0.5 - center) * vec2(1.0, 0.85);
	float r = mix(0.1, 0.27, hash(id + 9.1)) * (0.45 + 0.55 * size);
	float m = smoothstep(r, r * 0.7, length(q));
	// Uma gota é uma lente: a imagem dentro dela aparece invertida.
	return vec3(-q / r * m * 0.035 * scale / 6.0, m);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	// Ondulação: a de sempre (debaixo d'água) e a do mergulho, maior e mais lenta.
	// Balanço lento e largo + um tremor fino, mais fraco.
	uv += vec2(sin(uv.y * 9.0 + TIME * 1.1), cos(uv.x * 7.0 + TIME * 0.9)) * wobble * underwater;
	uv += vec2(sin(uv.y * 23.0 + TIME * 1.7), cos(uv.x * 17.0 + TIME * 1.3)) * (wobble * 0.35 * underwater + splash * 0.006);
	uv += vec2(sin(uv.y * 6.0 + TIME * 4.5), cos(uv.x * 5.0 + TIME * 3.7)) * splash * splash * 0.018;
	// Saindo da água: a lâmina d'água escorrendo da tela e as gotas.
	float shine = 0.0;
	if (wet > 0.001) {
		float sheet = smoothstep(0.75, 1.0, wet);
		uv += vec2(sin(uv.y * 9.0 - TIME * 7.0) * 0.007, sin(uv.x * 4.0 + TIME * 3.0) * 0.004) * sheet;
		vec3 big = drops(SCREEN_UV, aspect, 6.0, 1.0, wet * 0.38, wet);
		vec3 small = drops(SCREEN_UV + 0.37, aspect, 14.0, 0.15, wet * 0.15, wet);
		uv += big.xy + small.xy;
		shine = max(big.z, small.z);
	}
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	c += shine * wet * 0.06;
	if (underwater > 0.001) {
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		vec3 absorbed = c * vec3(0.7, 0.93, 1.02);
		vec3 bright = mix(water_color, vec3(0.82, 1.0, 1.0), 0.6);
		vec3 duo = mix(water_color * 0.3, bright, smoothstep(0.0, 1.0, l));
		vec3 graded = mix(absorbed, duo, tint_amount);
		// Vinheta: borda funda e escura, mais forte nos cantos.
		vec2 d = (SCREEN_UV - 0.5) * vec2(1.2, 1.0);
		float v = smoothstep(0.24, 0.85, length(d));
		graded = mix(graded, water_color * 0.1, v * vignette);
		c = mix(c, graded, underwater);
	}
	COLOR = vec4(c, 1.0);
}
