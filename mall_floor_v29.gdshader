shader_type spatial;
render_mode cull_back;
#include "res://assets/v38/finish_field.gdshaderinc"
#include "res://assets/v41/surfaces/concourse.gdshaderinc"
uniform int wing=0;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=wp.xz;vec3 stone;vec4 surface;
 float scale=wing==0?2.35:(wing==1?2.7:3.4);
 finish_sample(wing,p/scale,stone,surface);
 float aa=max(.003,length(fwidth(p)));
 ALBEDO=concourse_floor(stone,wp,wing,aa);
 ROUGHNESS=clamp(surface.a*(wing==2?.86:.60)+.16,.29,.88);
 METALLIC=.035;NORMAL_MAP=surface.rgb;NORMAL_MAP_DEPTH=wing==2?.58:.27;
}
