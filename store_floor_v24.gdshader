shader_type spatial;
render_mode cull_disabled;
#include "res://assets/v38/finish_field.gdshaderinc"
uniform sampler2D oak_texture : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 floor_tint : source_color=vec4(.7,.65,.55,1.);
uniform int finish_type=0;
uniform float finish_roughness=.5;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 int k=finish_type==0?3:(finish_type==1?0:(finish_type==2?1:(finish_type==3?2:4)));
 vec2 p=wp.xz;vec3 c;vec4 n;
 finish_sample(k,p/(k==3?3.0:2.1),c,n);
 ALBEDO=c*mix(vec3(1.),floor_tint.rgb*1.55,.24);
 NORMAL_MAP=n.rgb;NORMAL_MAP_DEPTH=k==2?.55:.24;
 ROUGHNESS=clamp(mix(n.a,finish_roughness,.45),.23,.88);
}
