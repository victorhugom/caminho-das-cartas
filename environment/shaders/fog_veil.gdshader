shader_type canvas_item;
render_mode unshaded, blend_mix;
// Nevoa cosmica V02 (aprovada) adaptada ao jogo: veu 2D em CanvasLayer propria (abaixo da HUD), sem ler a tela.
// Posicao de mundo = origem + (UV * tamanho do retangulo) pelo canvas_transform inverso: independe do stretch da
// janela e do zoom/camera. Ruido e mascara vivem no ESPACO DO MUNDO (nada do veu depende do sprite do personagem).
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec2 rect_size = vec2(1152.0, 648.0);
uniform vec2 player_world = vec2(0.0);
uniform vec2 world_origin = vec2(0.0);
uniform vec2 world_step_x = vec2(1.0, 0.0);
uniform vec2 world_step_y = vec2(0.0, 1.0);
uniform float clear_radius : hint_range(16.0, 600.0) = 105.0;
uniform float outer_radius : hint_range(32.0, 900.0) = 300.0;
uniform float strength : hint_range(0.0, 1.0) = 0.82;
uniform float density : hint_range(0.0, 1.0) = 0.66;
uniform vec4 fog_dark : source_color = vec4(0.043, 0.055, 0.122, 1.0);
uniform vec4 fog_light : source_color = vec4(0.09, 0.114, 0.216, 1.0);

void fragment() {
	vec2 pix = UV * rect_size;
	vec2 world = world_origin + pix.x * world_step_x + pix.y * world_step_y;
	float q = texture(noise_tex, world * 1.4 / 512.0 + TIME * vec2(0.006, 0.004)).r;
	float q2 = texture(noise_tex, world * 0.73 / 512.0 + vec2(0.49, 0.215) + TIME * vec2(-0.003, 0.005)).r;
	float dist = length(world - player_world);
	float rim = smoothstep(clear_radius, max(outer_radius, clear_radius + 1.0), dist);
	float d = clamp(density + 0.08 * (q - 0.5) + 0.06 * (q2 - 0.5), 0.0, 1.0);
	vec3 mist = mix(fog_dark.rgb, fog_light.rgb, smoothstep(0.23, 0.79, q * 0.62 + q2 * 0.38));
	COLOR = vec4(mist, rim * d * strength);
}
