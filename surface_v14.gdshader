shader_type spatial;
render_mode cull_disabled;
#include "res://assets/v41/surfaces/concourse.gdshaderinc"
varying vec3 surface_position;
varying vec3 surface_normal;
void vertex(){
 surface_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 surface_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
uniform sampler2D colour_map : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint : source_color=vec4(1.0);
uniform vec2 modules=vec2(1.2,0.6);
uniform float joint_m=0.002;
uniform float texture_repeat=1.5;
uniform float stagger=0.0;
uniform float roughness_value=0.45;
uniform float bump=0.18;
uniform bool panel=false;
void fragment(){
 vec2 p=UV/modules;p.x+=mod(floor(p.y),2.0)*stagger;
 vec2 f=fract(p);vec2 edge=min(f,1.0-f)*modules;
 float a=max(0.00005,max(fwidth(UV.x),fwidth(UV.y)));
 float grout=0.0;
 if(joint_m>0.00001){grout=1.0-smoothstep(joint_m-a,joint_m+a,min(edge.x,edge.y));}
 float id=fract(sin(dot(floor(p),vec2(12.842,78.233)))*43758.5453);
 vec2 q=UV/texture_repeat;
 float variation=joint_m<0.00001?1.0:(panel?(0.997+id*.006):(0.985+id*.03));
 vec3 col=texture(colour_map,q).rgb*tint.rgb*variation;
 int wing=concourse_wing(surface_position.xz);
 float span=max(.0003,length(fwidth(surface_position)));
 float floor_height=round(surface_position.y/5.46)*5.46;
 bool floor_finish=joint_m>.0018 && modules.x>.55 && !panel;
 bool plaster=joint_m<.00001 && texture_repeat<1.0;
 if(floor_finish && surface_normal.y>.72 && abs(surface_position.y-floor_height)<.19){
  col=concourse_floor(col,surface_position,wing,span);
 }else if(panel && abs(surface_normal.y)>.76){
  col=concourse_soffit(col,surface_position,wing,span);
 }else if(plaster && abs(surface_normal.y)<.32){
  col=concourse_wall(col,surface_position,surface_normal,wing,span);
 }
 ALBEDO=mix(col,col*(panel?0.81:0.79),grout);
 NORMAL_MAP=texture(normal_map,q).rgb;NORMAL_MAP_DEPTH=bump;
 ROUGHNESS=clamp(roughness_value+(texture(rough_map,q).r-.5)*.10+grout*.15,.28,.98);
 METALLIC=0.;SPECULAR=.36;AO=clamp(COLOR.r,.35,1.);AO_LIGHT_AFFECT=.20;
}
