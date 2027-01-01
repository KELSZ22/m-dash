shader_type sky;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
void sky() {
	float h = max(0.0, EYEDIR.y);
	vec2 uv = EYEDIR.xz / (h + 0.15);
	float field = texture(cloud, uv * 0.184).r * 0.76 + texture(cloud, uv * 0.57).r * 0.24;
	vec3 haze = vec3(0.81, 0.895, 0.99);
	vec3 blue = mix(haze,vec3(0.115,0.45,0.94), smoothstep(-0.08,0.48,h));
	vec3 clouds = mix(vec3(0.72,0.8,0.95),vec3(1.0,0.98,0.95), smoothstep(0.545,0.63,field));
	COLOR = mix(blue, clouds, smoothstep(0.54,0.575,field) * smoothstep(0.02,0.14,h));
}
