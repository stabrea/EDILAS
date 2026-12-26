shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// The same prefiltered grain as Haven. The ribs stay still when the camera moves.
uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}
void fragment() {
	vec2 p = local_point.xz;
	vec3 broad = texture(fleck, p * 0.048).rgb - 0.5;
	vec3 sand = texture(fleck, p * 0.68).rgb - 0.5;
	vec2 line = p + 0.33 * broad.gb + 0.021 * sand.gb;
	float tide = dot(line, vec2(4.1, 1.5)) + sin(line.y * 1.6);
	float ribs = abs(fract(tide * 0.16) - 0.5);
	float grain = 0.21 * sand.r + 0.39 * broad.g;
	float crack = (1.0-smoothstep(0.0, 0.006 + fwidth(tide)*0.138, ribs)) * smoothstep(-0.11,0.14,broad.b);
	// Snow gathers on the landing shelf. The cliff strata and deep cracks
	// below the ice retain their own turquoise, shale and violet colors.
	float top = (1.0 - smoothstep(-0.05, 0.05, local_point.y)) * smoothstep(-0.37, -0.07, local_point.y);
	float depth = smoothstep(.21,1.7,-local_point.y);
	float haze = smoothstep(12.0,32.0,length(p));
	float frost = smoothstep(-0.14,0.32,grain+smoothstep(2.1,7.0,length(p))*.21);
	vec3 tint = COLOR.rgb * (0.77 + 0.064*sand.r + 0.16*broad.g);
	tint = mix(tint,vec3(.64,.79,.94),.41*frost*top);
	tint = mix(tint,vec3(.095,.247,.46),top*crack*.37);
	float layer = .5 + .5*sin(local_point.y*42.0 + broad.g*2.1 + p.x*.64);
	tint *= 1.0 - .18*layer*depth*(1.0-haze);
	tint = mix(tint, vec3(.29,.34,.54), haze*.66);
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(normal + mat3(VIEW_MATRIX) * vec3(sand.r,0.,sand.g)*.055);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(max(tint,vec3(0.0)),vec3(2.2));
	EMISSION = haze * vec3(.054,.066,.125) + vec3(.018,.095,.13)*depth*(1.0-haze)*smoothstep(.32,.61,COLOR.g);
	ROUGHNESS = .51 + frost*.28;
	SPECULAR = .27;
}
