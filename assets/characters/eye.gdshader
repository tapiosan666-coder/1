shader_type spatial;
render_mode cull_back;
uniform sampler2D eye_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The original CC0 double-shell model maps its transparent cornea to the
// little island at the bottom right. Keep the textured inner sphere visible.
void fragment(){
	vec4 tex=texture(eye_map,UV);
	if(UV.x>.879 && UV.y>.876 || tex.a<.24){discard;}
	vec2 left=UV-vec2(.295,.706),right=UV-vec2(.707,.294);
	vec2 relative=dot(left,left)<dot(right,right)?left:right;
	float iris=1.-smoothstep(.084,.117,length(relative));
	// Soft window reflection in the dark central iris; wet specular also follows scene lights.
	vec2 glint=(relative-vec2(-.031,-.040))/vec2(.017,.012);
	float catchlight=1.-smoothstep(.30,1.,length(glint));
	ALBEDO=mix(tex.rgb,mix(tex.rgb,vec3(.42,.39,.36),.18),1.-iris);
	ROUGHNESS=mix(.33,.19,iris);SPECULAR=.48;
	EMISSION=vec3(.74,.80,.85)*catchlight*iris;
}
