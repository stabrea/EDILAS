shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D fleck : filter_linear_mipmap, repeat_enable;
uniform vec2 walker;
uniform float wet;
uniform float snow;
varying vec3 point;

void vertex() {
	// Pine vertices share their ground sample's weight. The plain overlaps
	// below the local water surface, even on a diagonal chunk boundary.
	vec2 root = round(VERTEX.xz*.5)*2.;
	float d = length(root-walker);
	float far_bank = 1.-smoothstep(57.,69.,d);
	float hills = smoothstep(20.,43.,d)*far_bank;
	float canopy = smoothstep(17.,25.,d)*far_bank;
	VERTEX.xz = mix(root,VERTEX.xz,canopy);
	VERTEX.y = -.13 + (VERTEX.y-UV.x)*hills + UV.x*canopy;
	point = VERTEX;
}

void fragment() {
	// The close-range terrain above this distant underlay has an
	// opening into the gallery. Both layers must leave it clear.
	if (abs(point.x-14.)<1.6 && point.z < -7.5 && point.z > -16.55
			&& distance(walker,vec2(14.,-6.))<15.) discard;
	// Lit by the scene sun and rim. Derivatives include the actual slopes
	// after the transition, including the steep faces on each tree crown.
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	NORMAL = dot(n,VIEW)<0. ? -n : n;
	float up = max(0.,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
	// Break up the grassy slopes with the same grain as the foreground.
	vec2 uv = point.xz + point.y*vec2(.19,.57);
	vec3 grain = texture(fleck,uv*.067).rgb-.5;
	float patchy = texture(fleck,uv*.018).g-.5;
	float cliff = (1.-smoothstep(.48,.92,up))*(1.-UV.y);
	vec3 tint = mix(COLOR.rgb,vec3(.33,.35,.4),cliff*.67);
	tint *= (1.-wet*.18)*(.88+.34*grain.g+.27*grain.r+.48*patchy);
	float frost = max(snow,smoothstep(6.4,10.4,point.y+1.8*grain.g+patchy));
	tint = mix(tint,vec3(.81,.86,.88),frost*smoothstep(.31,.89,up)*.83);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ROUGHNESS = .96;
}
