shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D editions : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mastheads : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D addresses : filter_nearest, repeat_disable;
varying flat int tenant;
void vertex(){
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 int floor_id=int(step(-0.2,world.y)+step(5.30,world.y)+step(10.65,world.y)+step(16.20,world.y));
 ivec2 p=ivec2(int(floor(world.x+320.5)),int(floor(world.z+424.5))+592*floor_id);
 ivec2 limits=textureSize(addresses,0);
 if(any(lessThan(p,ivec2(0))) || any(greaterThanEqual(p,limits))){tenant=-1;}
 else{
  vec2 cell=texelFetch(addresses,p,0).rg;
  tenant=int(round(cell.r*255.0))+int(round(cell.g*255.0))*256-1;
 }
}
void fragment(){
 vec3 ink=texture(editions,UV).rgb;
 vec2 sheet=fract(UV*vec2(8.0,9.0));
 if(tenant>=0 && sheet.y<0.142){
  vec2 tile=vec2(float(tenant%16),float(tenant/16));
  vec2 local=clamp(vec2(sheet.x,sheet.y/.142),vec2(.004,.026),vec2(.996,.974));
  ink=texture(mastheads,(tile+local)/vec2(16.0,30.0)).rgb;
 }
 ALBEDO=ink;
 ROUGHNESS=.72;
 SPECULAR=.28;
}
