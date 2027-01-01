shader_type spatial;
render_mode specular_disabled;

uniform sampler2D atlas : source_color, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 city_position;

void vertex() {
	city_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = texture(atlas, UV).rgb;
	// Deepen the shaded lower storeys. Keep the palette legible in fog.
	float bounce = mix(0.73, 1.0, smoothstep(0.0, 11.0, city_position.y));
	vec2 uv = city_position.xz + city_position.y * vec2(0.74, -0.81);
	float paint = texture(grain, uv * 0.125).r;
	float grit = texture(grain, uv * 0.81).r;
	float fade = smoothstep(0.49, 0.53, paint + 0.04 * grit);
	ALBEDO = color * bounce * (0.96 + 0.041 * fade + 0.056 * grit);
}

void light() {
	float sun = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.04, 0.09, sun);
	float ink = mix(0.32, 0.94, smoothstep(0.32, 0.75, sun));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band * ink / PI;
}
