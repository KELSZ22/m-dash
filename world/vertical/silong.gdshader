shader_type spatial;
render_mode specular_disabled;
uniform sampler2D atlas : source_color, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 city_position;
varying float horizontal;

void vertex() {
	city_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	horizontal = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec3 color = texture(atlas, UV).rgb;
	float bounce = mix(0.67, 1.0, smoothstep(0.0, 9.0, city_position.y));
	vec2 uv = city_position.xz + city_position.y * vec2(0.74, -0.81);
	float paint = texture(grain, uv * 0.143).r;
	float grit = texture(grain, uv * 1.77).r;
	float marks = texture(grain, uv * vec2(.57,.23)).r;
	float patina = smoothstep(.48,.514, paint + .068*grit);
	color *= bounce * (0.806 + .075 * patina + .14*marks + .11*grit);
	// Sky tint on scattered damp patches, without a second scene render.
	float wet = smoothstep(.667,.692,texture(grain,uv*.095).r*.88 + marks*.12) * step(.98,horizontal);
	float gloss = pow(1.0 - max(0.0,dot(VIEW,NORMAL)),2.0);
	color = mix(color,vec3(.23,.28,.39),wet*.54);
	EMISSION = wet*(.25+.64*gloss)*vec3(.32,.52,.77);
	float rim = 1.0 - smoothstep(.04,.14,abs(dot(NORMAL,VIEW)));
	ALBEDO = color*(1.0-.24*rim);
}

void light() {
	float sun = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.04, 0.09, sun);
	float ink = mix(0.26, 1.0, smoothstep(0.31, 0.74, sun));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band * ink / PI;
}
