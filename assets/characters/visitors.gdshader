shader_type spatial;
render_mode cull_disabled;
#include "res://assets/characters/distance_skin.gdshaderinc"
uniform float mall_time;
void vertex(){
	int role=int(round(INSTANCE_CUSTOM.x));
	int clip=role==1?1:(role==2||role==10?2:(role==3||role==12?3:(role==6||role==9||role==11?6:(role==8?8:0))));
	float phase=fract(INSTANCE_CUSTOM.y+mall_time*INSTANCE_CUSTOM.z)*16.;
	perform_distance(VERTEX,NORMAL,UV,UV2.x,clip,phase);
}
void fragment(){
	ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
	ROUGHNESS=.73;
	SPECULAR=.22;
}
