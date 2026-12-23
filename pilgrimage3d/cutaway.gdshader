shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

// Keep the actual footprint and low masonry. The depth-tested floor and
// actors beyond it stay sharp, even on small screens without antialiasing.
varying float elevation;
void vertex() {
	elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (elevation > 0.49) discard;
	ALBEDO = mix(COLOR.rgb,vec3(0.06,0.10,0.14),0.15);
	ROUGHNESS = 1.0;
}
