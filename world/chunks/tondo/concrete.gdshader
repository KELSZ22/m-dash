shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap;
uniform vec4 plaster : source_color = vec4(0.88, 0.85, 0.8, 1.0);
varying vec2 plan;

void vertex() {
	// World projection keeps patched cement continuous across trimmed roofs.
	// Both frequencies tile through the 1,000 m origin shift.
	plan = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float wear = texture(aggregate, plan * 0.08).r;
	float grit = texture(aggregate, plan * 0.47).r;
	float tone = 0.97 + 0.07 * (wear - 0.5) + 0.05 * (grit - 0.5);
	float repair = texture(aggregate, plan * 0.017).r + grit * 0.04;
	vec3 cement = vec3(0.53, 0.53, 0.55) * plaster.rgb * 1.26;
	cement += vec3(0.035, 0.024, 0.014) * smoothstep(0.49, 0.51, repair);
	ALBEDO = (OUTPUT_IS_SRGB ? cement : pow(cement, vec3(2.2))) * tone;
	ROUGHNESS = 1.0;
}
