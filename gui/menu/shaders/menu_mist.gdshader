shader_type canvas_item;
// Nevoa do menu: a MESMA textura (mist.png) lida duas vezes em escalas/direcoes opostas e movida devagar: o resultado
// "respira" sem repetir um padrao visivel. `clock` vem do script (parado = reducao de movimento). 2 leituras de textura/pixel.
uniform float clock = 0.0;
uniform float strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 a = UV + vec2(sin(clock * 0.07) * 0.018, cos(clock * 0.05) * 0.008);
	vec2 b = (UV - vec2(0.5)) * 1.12 + vec2(0.5) + vec2(cos(clock * 0.045) * 0.022, sin(clock * 0.06) * 0.010);
	vec4 m1 = texture(TEXTURE, a);
	vec4 m2 = texture(TEXTURE, b);
	float mix_k = 0.5 + 0.5 * sin(clock * 0.11);
	vec4 m = mix(m1, m2, 0.35 + 0.3 * mix_k);
	COLOR = vec4(m.rgb, m.a * strength);
}
