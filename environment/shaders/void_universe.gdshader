shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Universo do Vazio V0.4 (pacote OMDC_Universo_V04, sky.gdshader). Um retangulo opaco: 2/3/4 leituras de textura por pixel.
// Mesma matematica do prototipo aprovado. Mudancas de integracao, nenhuma visual a 1152x648:
//  - as coordenadas saem de UV x rect_size (pixels de DESIGN, como o ceu antigo) em vez de SCREEN_PIXEL_SIZE (pixels fisicos):
//    o aspecto do fundo nao depende da resolucao da tela nem do modo de stretch;
//  - a cintilacao recebe a FASE pronta (twinkle_phase = clock*1.4 modulo TAU, calculada no script): seno de argumento pequeno
//    em qualquer duracao de jogo, sem perda de precisao no aparelho.
// quality: 0 Economico (distante + nevoa) | 1 Equilibrado (+ estrelas proximas) | 2 Alto (+ poeira e cintilacao) | -1 liso.
uniform sampler2D distant : repeat_enable, filter_nearest;
uniform sampler2D mist : repeat_enable, filter_linear;
uniform sampler2D stars : repeat_enable, filter_nearest;
uniform sampler2D dust : repeat_enable, filter_nearest;
uniform vec2 rect_size = vec2(1152.0, 648.0);
uniform vec2 travel;
uniform vec3 tint;
uniform int quality = 1;
uniform float twinkle_phase;
uniform float scale_px = 2.0;

void fragment() {
	if (quality < 0) {
		COLOR = vec4(0.024, 0.028, 0.072, 1.0);
	} else {
		vec2 p = floor((UV - vec2(0.5)) * rect_size) / scale_px;
		float f = texture(distant, (p + travel * 0.04) / 512.0).r;
		float m = texture(mist, (p + travel * 0.1) / 1024.0).r;
		float s = 0.0;
		if (quality > 0) {
			vec2 u = (p + travel * 0.18) / 512.0;
			s = texture(stars, u).r;
			if (quality == 2) {
				s *= 0.92 + 0.08 * sin(twinkle_phase + floor(fract(u.x) * 32.0));
				s += texture(dust, (p + travel * 0.32) / 512.0).r;
			}
		}
		COLOR = vec4(vec3(0.024, 0.028, 0.072) + m * tint + f * vec3(0.43, 0.55, 0.85) + s * vec3(0.78, 0.78, 1.0), 1.0);
	}
}
