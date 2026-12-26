shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
varying vec3 terrain;
varying float distance_from_eye;
void vertex() {
	terrain = VERTEX;
	distance_from_eye = length(CAMERA_POSITION_WORLD.xz - VERTEX.xz);
	// Curve away behind the far ridgeline before a grid edge can appear.
	VERTEX.y -= 11. * smoothstep(41., 54., distance_from_eye);
}
void fragment(){
	vec2 p = terrain.xz;
	vec3 ice = texture(fleck,p*.049).rgb-.5;
	vec3 grit = texture(fleck,p*.77).rgb-.5;
	vec2 fault = p + .54*ice.gb + .033*grit.gb;
	float line = dot(fault,vec2(.38,.23)) + .26*sin(fault.y*1.39);
	float crack = (1.-smoothstep(.0,.004+fwidth(line)*.22,abs(fract(line)-.5))) * smoothstep(-.14,.14,ice.g);
	float dust = smoothstep(-.09,.23,.53*ice.r+.19*grit.g+.12*terrain.y);
	vec3 snow = mix(COLOR.rgb,vec3(.80,.88,.98),dust*.47);
	snow *= .96+.22*ice.g+.073*grit.r;
	snow = mix(snow,vec3(.16,.31,.55),crack*.58);
	float haze = smoothstep(16.,49.,distance_from_eye);
	vec3 dusk = vec3(.21,.30,.50);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grit.r,0.,grit.b)*.073);
	ALBEDO = (OUTPUT_IS_SRGB ? snow : pow(snow,vec3(2.2))) * (1.-haze*.94);
	EMISSION = dusk*haze + vec3(.01,.06,.08)*crack*(1.-haze);
	ROUGHNESS = .49 + dust*.36;
	SPECULAR = .26;
}
