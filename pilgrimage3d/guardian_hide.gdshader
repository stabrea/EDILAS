shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Keep the material fixed to the limb under all poses. The two channels
// describe natural markings and a finer surface relief, respectively.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 glimmer;
uniform vec3 response;
uniform float lacquer;
uniform float scale;
varying vec3 local;
varying float height;

void vertex() {
	local = VERTEX;
	height = (MODEL_MATRIX * vec4(VERTEX,1.0)).y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * n;
	vec2 p = local.xy + local.z * vec2(0.539,-0.741);
	vec2 fleck = texture(grain, p * scale).rg;
	float mottle = fleck.x - 0.5;
	float pores = fleck.y - 0.5;
	float grazing = 1.0 - clamp(dot(VIEW,n),0.0,1.0);
	float edge = grazing*grazing*grazing;
	// A broad sky reflection above the pale, narrow horizon.
	vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float line = r.y + 0.31*r.x - 0.10*r.z + 0.061*mottle + 0.012*pores;
	float glint = 1.0 - smoothstep(0.02,0.15,abs(line-0.35));
	float face = smoothstep(-0.67,0.77,world_normal.y);
	float contact = mix(0.43,1.0,smoothstep(0.02,0.64,height));
	float patches = 1.0 + 0.48*mottle + 0.14*pores;
	float inlay = smoothstep(0.56,0.87,COLOR.r)*smoothstep(0.22,0.68,COLOR.g)*(1.0-smoothstep(0.41,0.68,COLOR.b));
	float gloss = mix(lacquer,0.79,inlay);
	vec3 dye = COLOR.rgb * mix(0.65,0.96,face) * patches * contact;
	vec3 shine = (0.13*edge + gloss*glint*0.20) * glimmer * contact;
	// The tell catches edges rather than adding a second full-bright pass
	// through the eye sockets, horns and overlapped sections of a limb.
	shine += response * (0.13 + 0.58*edge + 0.34*face);
	ALBEDO = OUTPUT_IS_SRGB ? dye : pow(dye,vec3(2.2));
	EMISSION = OUTPUT_IS_SRGB ? shine : shine * 0.42;
	ROUGHNESS = clamp(0.82 - gloss * 0.53 + 0.14*pores,0.29,0.96);
	METALLIC = 0.38*inlay;
	SPECULAR = 0.12 + 0.25*gloss;
}
