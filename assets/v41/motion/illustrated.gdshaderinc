// Shared inks and soft stepped direct light for the body, bags and both distance meshes.
// skin_tone, hair_tone and face_width continue to come from the player's appearance editor.
vec3 commuter_ink(vec4 vertex_ink,float region,vec3 outfit){
 if(region>.5 && region<1.5){return skin_tone.rgb;}
 if(region>=1.5 && region<2.5){
  float brush=mix(.64,1.65,smoothstep(.49,.96,vertex_ink.r));
  return hair_tone.rgb*brush+vec3(.009,.005,.006);
 }
 vec3 pigment=pow(vertex_ink.rgb,vec3(2.2));
 return pigment*mix(vec3(1.),outfit,vertex_ink.a);
}
void fragment(){
 vec3 p=local_coord;
 vec3 surface=wardrobe.rgb;
 float rough=.86;
 if(part>.5 && part<1.5){
  vec2 cheek_uv=vec2((abs(p.x)-.062)/.032,(p.y-1.654)/.023);
  float blush=exp(-dot(cheek_uv,cheek_uv))*smoothstep(.022,.081,-p.z);
  float fringe=smoothstep(1.704,1.765,p.y)*smoothstep(.027,.091,-p.z);
  surface*=mix(vec3(1.),vec3(1.055,.87,.85),blush)*(1.-.095*fringe);
  rough=.78;
 }else if(part>=1.5 && part<2.5){
  rough=.64;
 }else if(garment>.1){
  vec2 cloth=p.xy+p.zy*.42;
  float weave=sin(cloth.x*2100.)*sin(cloth.y*2800.);
  surface*=1.+weave*.031*(1.-smoothstep(.00025,.0016,max(fwidth(cloth.x),fwidth(cloth.y))));
 }
 ALBEDO=surface;ROUGHNESS=rough;SPECULAR=.17;
}
void light(){
 float d=dot(normalize(NORMAL),normalize(LIGHT));
 float band=smoothstep(-.17,.34,d);
 float soft=.12+.45*max(d,0.)+.43*band;
 vec3 cool=mix(vec3(.78,.83,.93),vec3(1.),band);
 DIFFUSE_LIGHT+=soft*cool*ATTENUATION*LIGHT_COLOR/PI;
}
