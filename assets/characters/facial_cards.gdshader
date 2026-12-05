shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D fiber : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 pigment : source_color = vec3(.17,.10,.072);
uniform float opacity=.78;
void fragment(){
	vec4 tex=texture(fiber,UV);
	ALBEDO=mix(pigment,tex.rgb,.35);
	ALPHA=tex.a*opacity;
	ROUGHNESS=.78;
	SPECULAR=.12;
}
