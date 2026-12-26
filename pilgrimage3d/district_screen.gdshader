shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

// Keep the curved sightline to the traveller open when a free orbit crosses
// the apartments or the station. Ground-level footings stay in place.
uniform bool luminous = false;
uniform vec2 walker;
uniform float floor_top = .22;
varying vec3 district_pos;

void vertex() {
	district_pos=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 boom = INV_VIEW_MATRIX[3].xz - walker;
	vec2 delta = district_pos.xz - walker;
	float u = dot(delta,boom) / max(.001,dot(boom,boom));
	if (u > .02 && u < 1.01 && district_pos.y > floor_top &&
		length(delta-u*boom)<mix(.79,.34,u)) discard;
	ALBEDO = luminous ? vec3(0.0) : COLOR.rgb;
	EMISSION = luminous ? COLOR.rgb : vec3(0.0);
	ROUGHNESS = .78;
	SPECULAR = .32;
}
