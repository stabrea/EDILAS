shader_type spatial;
render_mode unshaded, fog_disabled;
uniform bool house = true;
varying vec2 position;

void vertex() {
	position = VERTEX.xz;
}

float seed(vec2 p) {
	return fract(sin(dot(p,vec2(12.542,14.309)))*2621.12);
}

float fog(vec2 p) {
	vec2 h = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(seed(h),seed(h+vec2(1.0,0.0)),u.x),
	           mix(seed(h+vec2(0.0,1.0)),seed(h+vec2(1.0)),u.x),u.y);
}

void fragment() {
	// Low, layered blue haze beneath the outdoor edge of a cutaway.
	vec2 p = position;
	float distance_to_base = length(max(abs(p)-vec2(6.9,5.45),vec2(0.0)));
	float edge = house ? smoothstep(0.0,2.1,distance_to_base) : 0.64;
	float haze = fog(p*0.51)*0.47+fog(p*1.63)*0.27+fog(p*4.1)*0.15+0.1;
	vec3 c = mix(vec3(0.036,0.044,0.076),vec3(0.17,0.225,0.272),haze*edge);
	if (house) c += vec3(0.035,0.021,0.009)*exp(-distance_to_base);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
