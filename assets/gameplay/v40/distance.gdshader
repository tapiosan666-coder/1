shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D baked_vertices : filter_nearest,repeat_disable;
uniform vec4 skin_tone : source_color = vec4(0.79,0.64,0.56,1.0);
uniform vec4 hair_tone : source_color = vec4(.23,.19,.18,1.0);
uniform float face_width=1.0;
uniform bool distant_pose_steps = false;
uniform float motion_clock = 0.0;
varying vec4 wardrobe;
varying float part;
varying float garment;
varying vec3 local_coord;
uniform vec4 outfits[12];
#include "res://assets/gameplay/v40/travel.gdshaderinc"
void vertex(){
 local_coord=VERTEX;
 garment=COLOR.a;
 part=UV2.y;
 float id=INSTANCE_CUSTOM.x+floor(INSTANCE_CUSTOM.y/4.)*1024.;
 vec4 lane=attendance(id,mod(INSTANCE_CUSTOM.y,4.),INSTANCE_CUSTOM.z,INSTANCE_CUSTOM.w,motion_clock);
 float phase=lane.y;
 int first=int(floor(phase));int clip=int(lane.x)*16;
 int f0=clip+first;int f1=clip+(first+1)%16;
 int slot=int(round(UV.x));float f=fract(phase);
 vec3 p=texelFetch(baked_vertices,ivec2(slot,3*f0),0).xyz;
 vec3 n=texelFetch(baked_vertices,ivec2(slot,3*f0+1),0).xyz;
 if(!distant_pose_steps){
  p=mix(p,texelFetch(baked_vertices,ivec2(slot,3*f1),0).xyz,f);
  n=mix(n,texelFetch(baked_vertices,ivec2(slot,3*f1+1),0).xyz,f);
 }
 if(UV.y>.5 && face_width!=1.) {
  vec3 axis=texelFetch(baked_vertices,ivec2(slot,3*f0+2),0).xyz;
  if(!distant_pose_steps){axis=mix(axis,texelFetch(baked_vertices,ivec2(slot,3*f1+2),0).xyz,f);}
  p+=axis*VERTEX.x*(face_width-1.);
  n+=axis*NORMAL.x*(1./face_width-1.);
 }
 VERTEX=p;NORMAL=normalize(n);
 turn_and_advance(VERTEX,NORMAL,lane);
 vec3 pigment=UV2.y>.5 && UV2.y<1.5 ? skin_tone.rgb : UV2.y>=1.5 ? hair_tone.rgb : mix(COLOR.rgb,pow(COLOR.rgb,vec3(2.2)),float(COLOR.a<.01));
 wardrobe=vec4(pigment*mix(vec3(1.),outfits[int(mod(id,12.))].rgb,COLOR.a),1.);
}
void fragment(){
 vec3 surface=wardrobe.rgb;
 float rough=.82;
 if(part>.5 && part<1.5){
  // Warmth on the cheeks, shade under the fringe and the lower lip.
  vec3 p=local_coord;
  vec2 cheek_coord=vec2((abs(p.x)-.072)/.032,(p.y-1.64)/.033);
  float cheek=exp(-dot(cheek_coord,cheek_coord))*smoothstep(.005,.065,-p.z);
  float fringe=smoothstep(1.70,1.79,p.y)*smoothstep(.004,.075,-p.z);
  surface*=mix(vec3(1.),vec3(1.03,.93,.9),cheek)*(1.-.14*fringe);
  rough=.66;
 } else if(part>=1.5){
  float fleck=sin(local_coord.x*410.+local_coord.z*180.+local_coord.y*29.)*.018;
  surface*=1.+fleck;
  rough=.64;
 } else if(garment>.06){
  vec2 uv=local_coord.xy+local_coord.zy*.42;
  float pixels=max(fwidth(uv.x),fwidth(uv.y));
  float weave=sin(uv.x*2100.)*sin(uv.y*2800.);
  surface*=1.+weave*.037*(1.-smoothstep(.00025,.0016,pixels));
 }
 ALBEDO=surface;
 ROUGHNESS=rough;
 SPECULAR=part>=1.5 ? .33 : .24;
}
