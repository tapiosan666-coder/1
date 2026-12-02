shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

varying float soft_tissue;

void vertex(){
	soft_tissue = UV.x;
	// Use the planted world's coordinates as the phase so neighbouring crowns
	// move independently. Stems and roots have zero bend.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz,vec2(0.112,0.074)) + TIME*1.38;
	float gust = sin(phase + VERTEX.y*2.1) + 0.36*sin(phase*1.73 + VERTEX.z*7.0);
	VERTEX.xz += vec2(0.0036,0.0017)*gust*UV.x*VERTEX.y;
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=mix(.89,.78,soft_tissue);
	// Lift light through the thin shoulders while retaining dark interior boughs.
	BACKLIGHT=COLOR.rgb*soft_tissue*.20;
}
