shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform sampler2D finish_c3 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_c0 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D editions : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float material_type;
varying flat vec4 finish_pigment;
varying flat float surface_roughness;
void vertex(){
 material_type=UV2.x;
 surface_roughness=UV2.y;
 finish_pigment=COLOR;
}
void fragment(){
 vec3 pigment=pow(finish_pigment.rgb,vec3(2.2));
 ROUGHNESS=surface_roughness;
 METALLIC=finish_pigment.a;
 if(material_type>4.5){
  pigment=texture(editions,UV).rgb;
 }else if(material_type>3.5){
  EMISSION=pigment*0.84;
 }else if(material_type>2.5){
  float visibility=1.-smoothstep(0.0004,0.005,max(length(dFdx(UV)),length(dFdy(UV))));
  pigment*=1.+0.028*visibility*sin(UV.x*1600.)*sin(UV.y*1780.);
 }else if(material_type>1.5){
  vec3 wood=texture(finish_c3,UV*vec2(0.37,0.71)).rgb;
  pigment*=0.71+wood*0.82;
 }else if(material_type>0.5){
  pigment*=0.71+texture(finish_c0,UV*.51).rgb*.73;
 }
 ALBEDO=pigment;
}
