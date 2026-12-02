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
#include "res://assets/v41/motion/illustrated.gdshaderinc"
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
 wardrobe=vec4(commuter_ink(COLOR,UV2.y,outfits[int(mod(id,12.))].rgb),1.);
}
