shader_type spatial;
render_mode cull_disabled;
#include "res://assets/characters/distance_skin.gdshaderinc"
#include "res://assets/gameplay/v40/travel.gdshaderinc"
uniform vec4 skin_tone : source_color=vec4(1.);
uniform vec4 hair_tone : source_color=vec4(1.);
uniform float face_width=1.;
uniform vec4 outfits[12];
uniform float motion_clock;
varying vec3 pigment;
void vertex(){
	float id=INSTANCE_CUSTOM.x+floor(INSTANCE_CUSTOM.y/4.)*1024.;
	vec4 lane=attendance(id,mod(INSTANCE_CUSTOM.y,4.),INSTANCE_CUSTOM.z,INSTANCE_CUSTOM.w,motion_clock);
	if(VERTEX.y>1.43){VERTEX.x*=mix(1.,face_width,smoothstep(1.43,1.54,VERTEX.y));}
	perform_distance(VERTEX,NORMAL,UV,UV2.x,int(round(lane.x)),lane.y);
	turn_and_advance(VERTEX,NORMAL,lane);
	pigment=pow(COLOR.rgb,vec3(2.2));
	if(UV2.y>.5&&UV2.y<1.5)pigment*=skin_tone.rgb;
	if(UV2.y>1.5&&UV2.y<2.5)pigment*=hair_tone.rgb;
	if(UV2.y>2.5)pigment*=outfits[int(mod(id,12.))].rgb;
}
void fragment(){ALBEDO=pigment;ROUGHNESS=.73;SPECULAR=.22;}
