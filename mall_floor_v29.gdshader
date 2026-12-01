shader_type spatial;
render_mode cull_back;
uniform int wing = 0;
global uniform sampler2D quarry_0 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D quarry_1 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D quarry_2 : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 world_point;
varying float elevation;
void vertex() {
	vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_point=at.xz;
	elevation=at.y;
}
float line_mask(float center, float half_width, float pixel) {
	return 1.-smoothstep(half_width,half_width+pixel,abs(center));
}
void fragment() {
	float floor_index=floor((elevation+.30)/5.4);
	vec2 p=world_point;
	float aa=max(.004,length(fwidth(p)));
	vec4 swatch;
	float metal=0.;
	if (wing==0) {
		swatch=texture(quarry_0,p/4.8);
		float band=abs(mod(p.x+.18*p.y+floor_index*2.,18.)-9.);
		float brass=line_mask(band-.28,.026,aa);
		float edge=line_mask(band,.18,aa);
		swatch.rgb=mix(swatch.rgb,vec3(.19,.25,.25),edge*.68);
		swatch.rgb=mix(swatch.rgb,vec3(.54,.40,.21),brass*.86);
		metal=brass*.35;
	} else if (wing==1) {
		swatch=texture(quarry_1,p/2.8);
		float arc=abs(mod(length(p-vec2(5.5,9.3))+floor_index*.6,12.)-6.);
		float stone=line_mask(arc,.22,aa);
		swatch.rgb=mix(swatch.rgb,vec3(.19,.31,.29),stone*.78);
		swatch.rgb=mix(swatch.rgb,vec3(.57,.41,.27),line_mask(arc-.31,.032,aa));
	} else {
		swatch=texture(quarry_2,p/3.2);
		float span=mod(p.x-p.y*.16,19.)-9.5;
		swatch.rgb=mix(swatch.rgb,vec3(.27,.30,.25),line_mask(abs(span)-.22,.085,aa)*.62);
	}
	ALBEDO=swatch.rgb;
	ROUGHNESS=clamp(swatch.a,.28,.9);
	METALLIC=metal;
	SPECULAR=.36;
}
