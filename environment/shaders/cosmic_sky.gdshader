shader_type canvas_item;
render_mode unshaded;
// Fundo cosmico V02 (aprovado): CanvasLayer ATRAS do mundo. Ruido em baixa frequencia + estrelas nearest, com leve
// deslocamento pela camera (0.09 / 0.24 / 0.34) e deriva lenta no tempo.
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D star_tex : repeat_enable, filter_nearest;
uniform vec2 rect_size = vec2(1152.0, 648.0);
uniform vec2 camera_offset = vec2(0.0);
uniform vec4 space_color : source_color = vec4(0.035, 0.043, 0.098, 1.0);
uniform vec4 nebula_color : source_color = vec4(0.176, 0.141, 0.337, 1.0);
uniform vec4 nebula_high : source_color = vec4(0.263, 0.271, 0.533, 1.0);

void fragment() {
	vec2 p = floor(UV * rect_size);
	float a = texture(noise_tex, (p * 0.66 + camera_offset * 0.24) / 512.0 + TIME * vec2(0.0012, 0.0008)).r;
	float b = texture(noise_tex, (p * 1.05 + camera_offset * 0.34 + vec2(133.0, 81.0)) / 512.0 + TIME * vec2(-0.001, 0.0007)).r;
	float cloud = smoothstep(0.32, 0.85, 0.72 * a + 0.28 * b);
	float filament = smoothstep(0.44, 0.78, b) * cloud;
	vec3 col = mix(space_color.rgb, nebula_color.rgb, cloud);
	col = mix(col, nebula_high.rgb, filament * 0.55);
	vec4 stars = texture(star_tex, (p + floor(camera_offset * 0.09)) / 512.0);
	COLOR = vec4(min(col + stars.rgb * stars.a * 0.57, vec3(1.0)), 1.0);
}
