shader_type canvas_item;
// Campo de estrelas procedural: uma celula da grade pode conter uma estrela (posicao, raio, fase e frequencia por hash),
// que cintila em intensidade E escala. Sem texturas, sem particulas, um unico quad. `clock` vem do script.
uniform float clock = 0.0;
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform float cell = 64.0;
uniform float density : hint_range(0.0, 1.0) = 0.42;
uniform vec3 tint : source_color = vec3(0.37, 0.78, 1.0);

float h11(float n) { return fract(sin(n * 127.1) * 43758.5453); }
vec2 h21(float n) { return vec2(h11(n), h11(n + 17.31)); }

void fragment() {
	vec2 p = UV * rect_size;
	vec2 g = floor(p / cell);
	float acc = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = g + vec2(float(i), float(j));
			float id = c.x * 57.0 + c.y * 311.0;
			if (h11(id) > density) continue;
			vec2 pos = (c + 0.15 + 0.7 * h21(id + 3.0)) * cell;
			float freq = 0.6 + 2.4 * h11(id + 9.0);
			float tw = 0.5 + 0.5 * sin(clock * freq + 6.2831 * h11(id + 5.0));
			float big = step(0.88, h11(id + 21.0));
			float r = (0.9 + 1.4 * big) * (0.75 + 0.5 * tw);
			float d = length(p - pos);
			acc += (1.0 - smoothstep(r * 0.4, r * 1.6, d)) * (0.12 + 0.34 * tw);
		}
	}
	COLOR = vec4(tint, clamp(acc, 0.0, 0.8));
}
